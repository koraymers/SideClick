import Foundation

/// Reads, updates, and restores Control Center's `trackedApplications` allowlist and
/// `AXVisualSupportAgent`'s `NSStatusItem VisibleCC Item-0` preference (ported from Disbar, MIT).
/// All backup keys are namespaced under `SideClick.Disbar.*` so restoring never collides with SideClick's own keys.
public enum ControlCenterAllowlistCodec {
    public static let defaultTargetBundleID = "com.apple.accessibility.AXVisualSupportAgent"
    public static let defaultStatusItemKey = "NSStatusItem VisibleCC Item-0"

    private static let anyHostBackupKey = "SideClick.Disbar.originalMenuVisibilityAnyHost"
    private static let currentHostBackupKey = "SideClick.Disbar.originalMenuVisibilityCurrentHost"
    private static let trackedBackupKey = "SideClick.Disbar.originalTrackedEntry"

    public enum ApplyResult: Equatable, Sendable {
        case alreadyApplied
        case applied
        case failed(String)
        case unsupported(String)

        public var changed: Bool {
            self == .applied
        }
    }

    private enum VisibilityScope: CaseIterable {
        case current, any

        var host: CFString {
            self == .current ? kCFPreferencesCurrentHost : kCFPreferencesAnyHost
        }

        var backupKey: String {
            self == .current ? currentHostBackupKey : anyHostBackupKey
        }
    }

    public enum ReadError: Error {
        case unavailable
        case malformed
    }

    // MARK: - Pure Testable Array Helpers

    /// Finds the index of the key entry in a flat key/value plist array matching `target` bundle ID.
    public static func entryIndex(_ entries: [Any], target: String) -> Int? {
        guard entries.count.isMultiple(of: 2) else { return nil }
        return stride(from: 0, to: entries.count, by: 2).first { index in
            bundleID(fromKey: entries[index]) == target
        }
    }

    /// Returns a new `trackedApplications` key/value array with `target`'s `isAllowed` flag updated,
    /// preserving all unknown fields in existing entries and inserting at the front if absent.
    public static func updatingTrackedArray(
        _ entries: [Any],
        target: String,
        allowed: Bool
    ) -> [Any] {
        var updated = entries
        if let index = entryIndex(updated, target: target),
           var value = updated[index + 1] as? [String: Any] {
            value["isAllowed"] = allowed
            updated[index + 1] = value
        } else {
            let key: [String: Any] = ["bundle": ["_0": target]]
            let value: [String: Any] = ["isAllowed": allowed]
            updated.insert(contentsOf: [key, value], at: 0)
        }
        return updated
    }

    public static func bundleID(fromKey key: Any) -> String? {
        guard let dict = key as? [String: Any],
              let bundle = dict["bundle"] as? [String: Any],
              let id = bundle["_0"] as? String else {
            return nil
        }
        return id
    }

    // MARK: - Live CFPreferences Operations (called only when feature is enabled)

    public static var hasSavedOriginals: Bool {
        let defaults = UserDefaults.standard
        return [currentHostBackupKey, anyHostBackupKey, trackedBackupKey].contains {
            defaults.object(forKey: $0) != nil
        }
    }

    public static func readTrackedArray(domainPath: String) throws -> [Any] {
        let domain = domainPath as CFString
        guard CFPreferencesSynchronize(domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost) else {
            throw ReadError.unavailable
        }
        guard let raw = CFPreferencesCopyValue(
            "trackedApplications" as CFString,
            domain,
            kCFPreferencesCurrentUser,
            kCFPreferencesAnyHost
        ) else {
            guard let keys = CFPreferencesCopyKeyList(domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost),
                  CFArrayGetCount(keys) > 0 else {
                throw ReadError.unavailable
            }
            return []
        }
        guard let data = raw as? Data,
              let entries = (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [Any],
              entries.count.isMultiple(of: 2) else {
            throw ReadError.malformed
        }
        return entries
    }

    public static func applyIfNeeded(
        domainPath: String,
        targetBundleID: String = defaultTargetBundleID,
        statusItemKey: String = defaultStatusItemKey
    ) -> ApplyResult {
        let entries: [Any]
        do {
            entries = try readTrackedArray(domainPath: domainPath)
        } catch ReadError.unavailable {
            return .failed("Could not read Control Center preferences. Check access to the settings folder.")
        } catch {
            return .unsupported("Could not parse trackedApplications format.")
        }

        var didChange = false
        let defaults = UserDefaults.standard
        for scope in VisibilityScope.allCases {
            let host = scope.host
            guard CFPreferencesSynchronize(targetBundleID as CFString, kCFPreferencesCurrentUser, host) else {
                return .failed("Could not read AXVisualSupportAgent preferences.")
            }
            let raw = CFPreferencesCopyValue(
                statusItemKey as CFString,
                targetBundleID as CFString,
                kCFPreferencesCurrentUser,
                host
            )
            guard raw == nil || raw is Bool else {
                return .unsupported("Unknown menu visibility value type.")
            }
            if raw as? Bool == false { continue }
            if defaults.object(forKey: scope.backupKey) == nil {
                defaults.set(raw == nil ? "missing" : "1", forKey: scope.backupKey)
            }
            guard writePreference(false, key: statusItemKey, domain: targetBundleID, host: host) else {
                return .failed("Could not write AXVisualSupportAgent preferences.")
            }
            didChange = true
        }

        if let index = entryIndex(entries, target: targetBundleID),
           let value = entries[index + 1] as? [String: Any],
           value["isAllowed"] as? Bool == false {
            return didChange ? .applied : .alreadyApplied
        }

        saveTrackedEntryBackupIfNeeded(entries, target: targetBundleID)
        let updated = updatingTrackedArray(entries, target: targetBundleID, allowed: false)
        guard writeTrackedArray(updated, domain: domainPath) else {
            return .failed("Could not update Control Center allowlist.")
        }
        return .applied
    }

    public static func restore(
        domain: String,
        target: String = defaultTargetBundleID,
        key: String = defaultStatusItemKey
    ) -> Bool {
        let defaults = UserDefaults.standard
        if let pair = defaults.array(forKey: trackedBackupKey) {
            guard var entries = try? readTrackedArray(domainPath: domain),
                  pair.isEmpty || pair.count == 2 else {
                return false
            }
            if let index = entryIndex(entries, target: target) {
                entries.replaceSubrange(index..<(index + 2), with: pair)
            } else if !pair.isEmpty {
                entries.insert(contentsOf: pair, at: 0)
            }
            guard writeTrackedArray(entries, domain: domain) else {
                return false
            }
            defaults.removeObject(forKey: trackedBackupKey)
        }
        for scope in VisibilityScope.allCases {
            guard let original = defaults.string(forKey: scope.backupKey) else { continue }
            let value: Bool? = (original == "missing") ? nil : (original == "1")
            guard writePreference(value, key: key, domain: target, host: scope.host) else {
                return false
            }
            defaults.removeObject(forKey: scope.backupKey)
        }
        return true
    }

    // MARK: - Private Plist Helpers

    private static func saveTrackedEntryBackupIfNeeded(_ entries: [Any], target: String) {
        let defaults = UserDefaults.standard
        guard defaults.object(forKey: trackedBackupKey) == nil else { return }
        let index = entryIndex(entries, target: target)
        let pair: [Any] = index.map { [entries[$0], entries[$0 + 1]] } ?? []
        defaults.set(pair, forKey: trackedBackupKey)
    }

    private static func writeTrackedArray(_ entries: [Any], domain: String) -> Bool {
        guard let data = try? PropertyListSerialization.data(fromPropertyList: entries, format: .binary, options: 0) else {
            return false
        }
        return writePreference(data, key: "trackedApplications", domain: domain, host: kCFPreferencesAnyHost)
    }

    private static func writePreference(_ value: Any?, key: String, domain: String, host: CFString) -> Bool {
        CFPreferencesSetValue(
            key as CFString,
            value as CFPropertyList?,
            domain as CFString,
            kCFPreferencesCurrentUser,
            host
        )
        return CFPreferencesSynchronize(domain as CFString, kCFPreferencesCurrentUser, host)
    }
}
