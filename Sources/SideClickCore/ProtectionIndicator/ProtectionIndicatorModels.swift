import Foundation

/// What macOS displays while an app uses Protection Override (inspired by Disbar, MIT).
public enum ProtectionIndicatorChoice: String, CaseIterable, Codable, Identifiable, Equatable, Sendable {
    /// Both the Live Activity pill and fallback menu bar icon are hidden.
    case none
    /// Live Activities are hidden so macOS shows only the compact menu bar icon.
    case menuBarIcon
    /// Default macOS Live Activity pill is shown.
    case liveActivity

    public var id: String { rawValue }

    public func localizedTitle(language: AppLanguage = AppLanguage.current) -> String {
        switch self {
        case .none: return ProtectionIndicatorStrings.text(.choiceNone, language: language)
        case .menuBarIcon: return ProtectionIndicatorStrings.text(.choiceMenuBarIcon, language: language)
        case .liveActivity: return ProtectionIndicatorStrings.text(.choiceLiveActivity, language: language)
        }
    }
}

/// Which applications show the selected indicator.
public enum ProtectionIndicatorAudience: String, CaseIterable, Codable, Identifiable, Equatable, Sendable {
    case allApps
    case untrustedApps

    public var id: String { rawValue }

    public func localizedTitle(language: AppLanguage = AppLanguage.current) -> String {
        switch self {
        case .allApps: return ProtectionIndicatorStrings.text(.audienceAllApps, language: language)
        case .untrustedApps: return ProtectionIndicatorStrings.text(.audienceUntrustedApps, language: language)
        }
    }
}

/// Internal Disbar Live Activity hiding mode derived from `(indicator, audience)`.
public enum ProtectionLiveActivityMode: String, CaseIterable, Codable, Equatable, Sendable {
    case allApps
    case selectedApps
    case shown

    public var hides: Bool { self != .shown }
}

/// An app detected using Protection Override (or explicitly added to the trusted list).
public struct ProtectionIndicatorClient: Identifiable, Hashable, Codable, Sendable {
    public let id: String
    public let displayName: String
    public var isLiveActivityHidden: Bool
    public var bundlePath: String?
    public var lastUsed: Date?

    public init(
        id: String,
        displayName: String,
        isLiveActivityHidden: Bool,
        bundlePath: String? = nil,
        lastUsed: Date? = nil
    ) {
        self.id = id
        self.displayName = displayName
        self.isLiveActivityHidden = isLiveActivityHidden
        self.bundlePath = bundlePath
        self.lastUsed = lastUsed
    }
}

/// Per-file permission status for Disbar's two protected preference locations.
public enum ProtectionIndicatorAccessLevel: String, Equatable, Sendable {
    case none
    case partial
    case full
}

/// Classified events parsed from macOS unified log lines.
public enum ProtectionLogEvent: Equatable, Sendable {
    case liveActivityActive
    case menuExtraShown
    case statusItemRegistered(isSnapshot: Bool)
    case statusItemUnregistered
    case trackedPreferencesChanged
}

/// Persistent configuration for the Disbar-inspired Indicator Shield tab.
/// Strictly OFF by default (`isEnabled == false`) so fresh installs and upgrades run
/// zero background watchers, zero subprocess probes, and zero preference writes.
public struct ProtectionIndicatorConfig: Codable, Equatable, Sendable {
    public static let maxTrustedClients = 256

    public var isEnabled: Bool
    public var indicator: ProtectionIndicatorChoice
    public var audience: ProtectionIndicatorAudience
    public var trustNewAppsAutomatically: Bool
    public var trustedClientIDs: [String]

    public init(
        isEnabled: Bool = false,
        indicator: ProtectionIndicatorChoice = .liveActivity,
        audience: ProtectionIndicatorAudience = .untrustedApps,
        trustNewAppsAutomatically: Bool = false,
        trustedClientIDs: [String] = []
    ) {
        self.isEnabled = isEnabled
        self.indicator = indicator
        self.audience = audience
        self.trustNewAppsAutomatically = trustNewAppsAutomatically
        self.trustedClientIDs = trustedClientIDs
    }

    private enum CodingKeys: String, CodingKey {
        case isEnabled
        case indicator
        case audience
        case trustNewAppsAutomatically
        case trustedClientIDs
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.isEnabled = try container.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? false
        self.indicator = try container.decodeIfPresent(ProtectionIndicatorChoice.self, forKey: .indicator) ?? .liveActivity
        self.audience = try container.decodeIfPresent(ProtectionIndicatorAudience.self, forKey: .audience) ?? .untrustedApps
        self.trustNewAppsAutomatically = try container.decodeIfPresent(Bool.self, forKey: .trustNewAppsAutomatically) ?? false
        self.trustedClientIDs = try container.decodeIfPresent([String].self, forKey: .trustedClientIDs) ?? []
    }

    public func sanitized() -> ProtectionIndicatorConfig {
        var seen = Set<String>()
        var cleanIDs: [String] = []
        cleanIDs.reserveCapacity(min(trustedClientIDs.count, Self.maxTrustedClients))
        for raw in trustedClientIDs {
            let trimmed = String(raw.trimmingCharacters(in: .whitespacesAndNewlines).prefix(256))
            guard !trimmed.isEmpty, seen.insert(trimmed).inserted else { continue }
            cleanIDs.append(trimmed)
            if cleanIDs.count >= Self.maxTrustedClients { break }
        }
        return ProtectionIndicatorConfig(
            isEnabled: isEnabled,
            indicator: indicator,
            audience: audience,
            trustNewAppsAutomatically: trustNewAppsAutomatically,
            trustedClientIDs: cleanIDs
        )
    }

    /// Derived Disbar Live Activity hiding mode matching `(indicator, audience)`.
    public var derivedLiveActivityMode: ProtectionLiveActivityMode {
        switch (indicator, audience) {
        case (.none, _), (.menuBarIcon, _):
            return .allApps
        case (.liveActivity, .allApps):
            return .shown
        case (.liveActivity, .untrustedApps):
            return .selectedApps
        }
    }

    /// Whether the fallback menu bar icon should be hidden globally.
    public var hidesMenuBarIcon: Bool {
        switch (indicator, audience) {
        case (.none, _), (.menuBarIcon, .untrustedApps), (.liveActivity, .untrustedApps):
            return true
        case (.menuBarIcon, .allApps), (.liveActivity, .allApps):
            return false
        }
    }

    /// Whether the menu bar icon should briefly reappear when an untrusted app is active.
    public var showsIconForUntrustedApps: Bool {
        indicator == .menuBarIcon && audience == .untrustedApps
    }

    /// Whether at least one indicator is actively configured to be suppressed.
    public var wantsAnyHiding: Bool {
        guard isEnabled else { return false }
        switch (indicator, audience) {
        case (.liveActivity, .allApps):
            return false
        case (.liveActivity, .untrustedApps):
            return !trustedClientIDs.isEmpty
        case (.none, _), (.menuBarIcon, _):
            return true
        }
    }
}

/// Pure, unit-testable trust evaluation and unified-log parsing helpers (ported from Disbar).
public enum ProtectionTrustEvaluator {
    public static let defaultInControlWindow: TimeInterval = 90

    public static func isInControl(
        _ client: ProtectionIndicatorClient,
        now: Date = Date(),
        tapOwners: Set<String> = [],
        inControlWindow: TimeInterval = defaultInControlWindow
    ) -> Bool {
        if tapOwners.contains(client.id) { return true }
        guard let used = client.lastUsed else { return false }
        return now.timeIntervalSince(used) < inControlWindow
    }

    public static func untrustedInControl(
        _ clients: [ProtectionIndicatorClient],
        trusted: Set<String>,
        selfBundleID: String? = Bundle.main.bundleIdentifier,
        now: Date = Date(),
        tapOwners: Set<String> = [],
        inControlWindow: TimeInterval = defaultInControlWindow
    ) -> [ProtectionIndicatorClient] {
        clients.filter { client in
            client.id != selfBundleID
                && !trusted.contains(client.id)
                && isInControl(client, now: now, tapOwners: tapOwners, inControlWindow: inControlWindow)
        }
    }

    /// Returns `current` with `ids` appended (preserving order, deduplicated) or removed.
    public static func updatedHiddenClients(
        _ current: [String],
        ids: [String],
        hidden: Bool
    ) -> [String] {
        var seen = Set<String>()
        let deduped = current.filter { seen.insert($0).inserted }
        if hidden {
            return deduped + ids.filter { seen.insert($0).inserted }
        }
        let removing = Set(ids)
        return deduped.filter { !removing.contains($0) }
    }

    public static func filterTapOwners(
        _ taps: [(enabled: Bool, isDefault: Bool, pid: pid_t)],
        excludingBundleID: String? = nil,
        resolveBundleID: (pid_t) -> String?
    ) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for tap in taps {
            guard tap.enabled, tap.isDefault, tap.pid > 0 else { continue }
            guard let bid = resolveBundleID(tap.pid),
                  !bid.isEmpty,
                  !bid.hasPrefix("com.apple."),
                  bid != excludingBundleID else { continue }
            if seen.insert(bid).inserted {
                result.append(bid)
            }
        }
        return result
    }

    public static func connectedMenuBarAgentPID(in line: String) -> pid_t? {
        guard line.contains("SceneWorkspace clientDidConnectWith:"),
              line.contains(#""com.apple.accessibility.AXVisualSupportAgent""#),
              let prefix = line.range(of: " MenuBarAgent["),
              let end = line[prefix.upperBound...].firstIndex(of: ":"),
              let pid = pid_t(line[prefix.upperBound..<end]),
              pid > 0 else {
            return nil
        }
        return pid
    }

    /// Strips macOS 27.4 `DisplayInUseState` identity key prefixes (`"bundle:"` / `"path:"`)
    /// and trims surrounding whitespace/newlines.
    public static func normalizeIdentityKey(_ key: String) -> String {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("bundle:") {
            return String(trimmed.dropFirst("bundle:".count))
        }
        if trimmed.hasPrefix("path:") {
            return String(trimmed.dropFirst("path:".count))
        }
        return trimmed
    }

    /// Parses normalized client IDs from a `DisplayInUseState` binary plist payload.
    public static func parseDisplayInUseClientIDs(from stateData: Data?) -> Set<String>? {
        guard let stateData,
              let plist = try? PropertyListSerialization.propertyList(
                  from: stateData,
                  options: [],
                  format: nil
              ) as? [String: Any],
              let entries = plist["clients"] as? [[String: Any]] else {
            return nil
        }
        var ids = Set<String>()
        for entry in entries {
            if let client = entry["client"] as? [String: Any],
               let key = client["identityKey"] as? String {
                let normalized = normalizeIdentityKey(key)
                if !normalized.isEmpty {
                    ids.insert(normalized)
                }
            }
        }
        return ids
    }

    /// Pure decision helper matching Disbar's `ControlCenterMenuBarHider` escalation condition.
    public static func shouldEscalateToMenuBarRestart(
        forceRestart: Bool,
        automaticRestartsRemaining: Int,
        consecutiveFlipFailures: Int,
        flipsBeforeRestart: Int,
        isAXTrusted: Bool,
        episodeActive: Bool,
        isAbsenceClockRunning: Bool,
        canRestart: Bool
    ) -> Bool {
        !forceRestart
            && automaticRestartsRemaining > 0
            && consecutiveFlipFailures >= flipsBeforeRestart
            && (isAXTrusted || (episodeActive && !isAbsenceClockRunning))
            && canRestart
    }

    public static func classifyLogLine(_ line: String) -> ProtectionLogEvent? {
        if line.hasPrefix("Filtering the log data") { return nil }
        if line.contains(" MenuBarAgent["),
           line.contains("com.apple.accessibility.AXVisualSupportAgent"),
           line.contains("com.apple.appkit.status-items:") {
            if line.contains("Registered new scene:") {
                return .statusItemRegistered(isSnapshot: line.contains("Snapshot-"))
            }
            if line.contains("Unregistering scene:") {
                return .statusItemUnregistered
            }
        }
        if line.contains(" MenuBarAgent["), line.contains("Preferences: changed 'trackedApplications'") {
            return .trackedPreferencesChanged
        }
        if line.contains(" AXVisualSupportAgent["), line.contains("Showing the menu extra") {
            return .menuExtraShown
        }
        if line.contains(": active") {
            return .liveActivityActive
        }
        return nil
    }
}

/// Pacing & exponential backoff state machine ensuring allowlist writes never push out
/// menu bar restart deadlines (ported verbatim from Disbar's `MenuBarPacing`).
public struct MenuBarPacingState: Equatable, Sendable {
    public private(set) var restartAfter: TimeInterval = 0
    public private(set) var flipAfter: TimeInterval = 0
    public private(set) var restarts: Int = 0
    public private(set) var flips: Int = 0

    public init() {}

    public func canFlip(
        at now: TimeInterval,
        pending: Bool,
        remaining: Int,
        failures: Int,
        limit: Int
    ) -> Bool {
        let waiting = remaining > 0 && (pending || now < restartAfter)
        return now >= flipAfter && (waiting || failures < limit)
    }

    public mutating func restarted(at now: TimeInterval) {
        restarts += 1
        restartAfter = now + (restarts == 1 ? 30 : 90)
        flips = 0
        flipAfter = now + 10
    }

    @discardableResult
    public mutating func replacementReady(at now: TimeInterval) -> Bool {
        guard restarts > 0, flips == 0, now < restartAfter else { return false }
        flipAfter = min(flipAfter, now)
        return true
    }

    public mutating func flipped(at now: TimeInterval) {
        flipAfter = now + min(10 * pow(2, Double(flips)), 300)
        flips += 1
    }
}
