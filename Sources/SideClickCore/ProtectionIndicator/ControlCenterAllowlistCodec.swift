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

    public enum ApplyErrorKind: Equatable, Sendable {
        case accessUnavailable
        case writeFailed
        case unsupportedFormat

        public func localizedMessage(language: AppLanguage = AppLanguage.current) -> String {
            switch self {
            case .accessUnavailable:
                return ProtectionIndicatorStrings.text(.errorAccessControlCenter, language: language)
            case .writeFailed:
                return ProtectionIndicatorStrings.text(.errorWriteSettings, language: language)
            case .unsupportedFormat:
                return ProtectionIndicatorStrings.text(.errorUnsupportedFormat, language: language)
            }
        }
    }

    public enum ApplyResult: Equatable, Sendable {
        case alreadyApplied
        case applied
        case failed(ApplyErrorKind)
        case unsupported(ApplyErrorKind)

        public var changed: Bool {
            self == .applied
        }

        public var errorKind: ApplyErrorKind? {
            switch self {
            case .alreadyApplied, .applied: return nil
            case .failed(let kind), .unsupported(let kind): return kind
            }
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

    public enum ReadError: Error, Equatable {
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
    /// preserving all unknown fields in existing entries and matching macOS 27.4's schema when inserting.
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
            let value: [String: Any] = [
                "isAllowed": allowed,
                "location": key,
                "menuItemLocations": [key]
            ]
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

    // MARK: - Single Source of Truth Read Check

    /// Single source of truth shared by UI permission badges and allowlist writes.
    public static func canReadTrackedArray(domainPath: String) -> Bool {
        (try? readTrackedArray(domainPath: domainPath)) != nil
    }

    /// Resolves the plist file URL for a preferences domain path (e.g. `.../group.com.apple.controlcenter` -> `.plist`).
    public static func plistFileURL(forDomainPath domainPath: String) -> URL {
        if domainPath.hasSuffix(".plist") {
            return URL(fileURLWithPath: domainPath)
        }
        return URL(fileURLWithPath: domainPath + ".plist")
    }

    // MARK: - Live CFPreferences + Scoped File Operations

    public static func hasSavedOriginals(userDefaults: UserDefaults = .standard) -> Bool {
        [currentHostBackupKey, anyHostBackupKey, trackedBackupKey].contains {
            userDefaults.object(forKey: $0) != nil
        }
    }

    public static func readTrackedArray(domainPath: String) throws -> [Any] {
        let domain = domainPath as CFString
        let syncOK = CFPreferencesSynchronize(domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        if syncOK,
           let raw = CFPreferencesCopyValue(
               "trackedApplications" as CFString,
               domain,
               kCFPreferencesCurrentUser,
               kCFPreferencesAnyHost
           ) {
            guard let data = raw as? Data,
                  let entries = (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [Any],
                  entries.count.isMultiple(of: 2) else {
                throw ReadError.malformed
            }
            return entries
        }

        // Fall back to direct security-scoped file read when cfprefsd cannot surface the container domain.
        let fileURL = plistFileURL(forDomainPath: domainPath)
        guard let fileData = try? Data(contentsOf: fileURL),
              let plistObj = try? PropertyListSerialization.propertyList(from: fileData, format: nil),
              let dict = plistObj as? [String: Any] else {
            // Only accept an empty allowlist from CFPreferences if the domain actually reports keys.
            if syncOK,
               let keys = CFPreferencesCopyKeyList(domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost),
               CFArrayGetCount(keys) > 0 {
                return []
            }
            throw ReadError.unavailable
        }

        if let raw = dict["trackedApplications"] {
            guard let data = raw as? Data,
                  let entries = (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [Any],
                  entries.count.isMultiple(of: 2) else {
                throw ReadError.malformed
            }
            return entries
        }
        guard !dict.isEmpty else {
            throw ReadError.unavailable
        }
        return []
    }

    public static func writeTrackedEntry(
        domainPath: String,
        targetBundleID: String = defaultTargetBundleID,
        allowed: Bool,
        userDefaults: UserDefaults = .standard
    ) -> Bool {
        guard let entries = try? readTrackedArray(domainPath: domainPath) else {
            return false
        }
        saveTrackedEntryBackupIfNeeded(entries, target: targetBundleID, userDefaults: userDefaults)
        let updated = updatingTrackedArray(entries, target: targetBundleID, allowed: allowed)
        return writeTrackedArray(updated, domainPath: domainPath)
    }

    public static func applyIfNeeded(
        domainPath: String,
        targetBundleID: String = defaultTargetBundleID,
        statusItemKey: String = defaultStatusItemKey,
        userDefaults: UserDefaults = .standard
    ) -> ApplyResult {
        let entries: [Any]
        do {
            entries = try readTrackedArray(domainPath: domainPath)
        } catch ReadError.unavailable {
            return .failed(.accessUnavailable)
        } catch {
            return .unsupported(.unsupportedFormat)
        }

        var didChange = false
        for scope in VisibilityScope.allCases {
            let host = scope.host
            guard CFPreferencesSynchronize(targetBundleID as CFString, kCFPreferencesCurrentUser, host) else {
                return .failed(.writeFailed)
            }
            let raw = CFPreferencesCopyValue(
                statusItemKey as CFString,
                targetBundleID as CFString,
                kCFPreferencesCurrentUser,
                host
            )
            guard raw == nil || raw is Bool else {
                return .unsupported(.unsupportedFormat)
            }
            if raw as? Bool == false { continue }
            if userDefaults.object(forKey: scope.backupKey) == nil {
                userDefaults.set(raw == nil ? "missing" : "1", forKey: scope.backupKey)
            }
            guard writePreference(false, key: statusItemKey, domain: targetBundleID, host: host) else {
                return .failed(.writeFailed)
            }
            didChange = true
        }

        if let index = entryIndex(entries, target: targetBundleID),
           let value = entries[index + 1] as? [String: Any],
           value["isAllowed"] as? Bool == false {
            return didChange ? .applied : .alreadyApplied
        }

        saveTrackedEntryBackupIfNeeded(entries, target: targetBundleID, userDefaults: userDefaults)
        let updated = updatingTrackedArray(entries, target: targetBundleID, allowed: false)
        guard writeTrackedArray(updated, domainPath: domainPath) else {
            return .failed(.writeFailed)
        }
        return .applied
    }

    public static func restore(
        domain: String,
        target: String = defaultTargetBundleID,
        key: String = defaultStatusItemKey,
        userDefaults: UserDefaults = .standard
    ) -> Bool {
        if let pair = userDefaults.array(forKey: trackedBackupKey) {
            guard var entries = try? readTrackedArray(domainPath: domain),
                  pair.isEmpty || pair.count == 2 else {
                return false
            }
            if let index = entryIndex(entries, target: target) {
                entries.replaceSubrange(index..<(index + 2), with: pair)
            } else if !pair.isEmpty {
                entries.insert(contentsOf: pair, at: 0)
            }
            guard writeTrackedArray(entries, domainPath: domain) else {
                return false
            }
            userDefaults.removeObject(forKey: trackedBackupKey)
        }
        for scope in VisibilityScope.allCases {
            guard let original = userDefaults.string(forKey: scope.backupKey) else { continue }
            let value: Bool? = (original == "missing") ? nil : (original == "1")
            guard writePreference(value, key: key, domain: target, host: scope.host) else {
                return false
            }
            userDefaults.removeObject(forKey: scope.backupKey)
        }
        return true
    }

    // MARK: - Private Plist Helpers

    private static func saveTrackedEntryBackupIfNeeded(
        _ entries: [Any],
        target: String,
        userDefaults: UserDefaults
    ) {
        guard userDefaults.object(forKey: trackedBackupKey) == nil else { return }
        let index = entryIndex(entries, target: target)
        let pair: [Any] = index.map { [entries[$0], entries[$0 + 1]] } ?? []
        userDefaults.set(pair, forKey: trackedBackupKey)
    }

    private static func writeTrackedArray(_ entries: [Any], domainPath: String) -> Bool {
        guard let data = try? PropertyListSerialization.data(fromPropertyList: entries, format: .binary, options: 0) else {
            return false
        }
        let cfOK = writePreference(data, key: "trackedApplications", domain: domainPath, host: kCFPreferencesAnyHost)

        // Verify CFPreferences reflected the write; otherwise update the security-scoped plist atomically.
        let fileURL = plistFileURL(forDomainPath: domainPath)
        if cfOK,
           let verifiedRaw = CFPreferencesCopyValue(
               "trackedApplications" as CFString,
               domainPath as CFString,
               kCFPreferencesCurrentUser,
               kCFPreferencesAnyHost
           ) as? Data,
           verifiedRaw == data {
            return true
        }

        if let existingData = try? Data(contentsOf: fileURL),
           var dict = (try? PropertyListSerialization.propertyList(from: existingData, format: nil)) as? [String: Any] {
            dict["trackedApplications"] = data
            if let outData = try? PropertyListSerialization.data(fromPropertyList: dict, format: .binary, options: 0),
               (try? outData.write(to: fileURL, options: [.atomic])) != nil {
                _ = CFPreferencesSynchronize(domainPath as CFString, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
                return true
            }
        }
        return false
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
