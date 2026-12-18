import CoreGraphics
import Foundation

/// Classifies where a mouse input event originated so SideClick can safely distinguish
/// local physical hardware events from remote-control sessions and synthetic events.
public enum EventSourceKind: String, Codable, Equatable, Sendable {
    case localHardware
    case remoteSession
    case synthetic

    public func localizedTitle(language: AppLanguage = .current) -> String {
        switch self {
        case .localHardware:
            return AppRulesStrings.text(.eventSourceLocal, language: language)
        case .remoteSession:
            return AppRulesStrings.text(.eventSourceRemote, language: language)
        case .synthetic:
            return AppRulesStrings.text(.eventSourceSynthetic, language: language)
        }
    }
}

/// Pure, zero-I/O event origin classifier safe for use inside real-time event tap callbacks.
public enum EventSourceClassifier {
    /// Classifies an input event from its CoreGraphics source state ID, user-data tag, and remote session status.
    ///
    /// Precedence:
    /// 1. SideClick's own synthetic tag (`SideClickConstants.syntheticEventTag`) always classifies as `.synthetic`
    ///    to prevent feedback loops.
    /// 2. Active remote sessions (e.g. Screen Sharing / Remote Desktop) classify as `.remoteSession`.
    /// 3. CoreGraphics private synthetic sources (`CGEventSourceStateID.privateState == -1`) classify as `.synthetic`.
    /// 4. Hardware HID system state (`1`) and combined session state (`0`) classify as `.localHardware`.
    public static func classify(
        eventSourceStateID: Int64,
        userData: Int64,
        isRemoteSession: Bool = false
    ) -> EventSourceKind {
        if userData == SideClickConstants.syntheticEventTag {
            return .synthetic
        }
        if isRemoteSession {
            return .remoteSession
        }
        if eventSourceStateID == Int64(CGEventSourceStateID.privateState.rawValue) {
            return .synthetic
        }
        return .localHardware
    }

    /// Convenience overload reading source metadata directly from a `CGEvent` without performing I/O.
    public static func classify(
        event: CGEvent,
        isRemoteSession: Bool = false
    ) -> EventSourceKind {
        classify(
            eventSourceStateID: event.getIntegerValueField(.eventSourceStateID),
            userData: event.getIntegerValueField(.eventSourceUserData),
            isRemoteSession: isRemoteSession
        )
    }
}

/// Per-app override behavior for a specific mouse button.
public enum AppButtonOverride: Codable, Equatable, Sendable {
    /// Inherits whatever Global mapping is configured for this button.
    case inheritGlobal
    /// Explicitly disables SideClick remapping for this button in this app ("None"),
    /// suppressing any Global mapping so the native click passes through unchanged.
    case disabled
    /// Overrides the Global mapping with an app-specific action.
    case custom(ShortcutAction)
}

/// Stores per-application button overrides and optional starter template provenance.
public struct AppButtonProfile: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var bundleIdentifier: String
    public var displayName: String
    public var buttonOverrides: [Int: AppButtonOverride]
    public var templateId: String?

    public init(
        id: UUID = UUID(),
        bundleIdentifier: String,
        displayName: String,
        buttonOverrides: [Int: AppButtonOverride] = [:],
        templateId: String? = nil
    ) {
        self.id = id
        self.bundleIdentifier = bundleIdentifier
        self.displayName = displayName
        self.buttonOverrides = buttonOverrides
        self.templateId = templateId
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case bundleIdentifier
        case displayName
        case buttonOverrides
        case templateId
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.bundleIdentifier = try container.decode(String.self, forKey: .bundleIdentifier)
        self.displayName = try container.decode(String.self, forKey: .displayName)
        self.templateId = try container.decodeIfPresent(String.self, forKey: .templateId)

        if let stringKeyed = try? container.decodeIfPresent([String: AppButtonOverride].self, forKey: .buttonOverrides) {
            var decodedOverrides: [Int: AppButtonOverride] = [:]
            decodedOverrides.reserveCapacity(stringKeyed.count)
            for (key, value) in stringKeyed {
                if let buttonNumber = Int(key), MouseButtonLabel.isRemappable(buttonNumber) {
                    decodedOverrides[buttonNumber] = value
                }
            }
            self.buttonOverrides = decodedOverrides
        } else if let intKeyed = try container.decodeIfPresent([Int: AppButtonOverride].self, forKey: .buttonOverrides) {
            self.buttonOverrides = intKeyed.filter { MouseButtonLabel.isRemappable($0.key) }
        } else {
            self.buttonOverrides = [:]
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(bundleIdentifier, forKey: .bundleIdentifier)
        try container.encode(displayName, forKey: .displayName)
        let stringKeyed = Dictionary(
            uniqueKeysWithValues: buttonOverrides
                .filter { MouseButtonLabel.isRemappable($0.key) }
                .map { (String($0.key), $0.value) }
        )
        try container.encode(stringKeyed, forKey: .buttonOverrides)
        try container.encodeIfPresent(templateId, forKey: .templateId)
    }
}

/// Immutable, precomputed rule table for the currently frontmost application.
/// Read directly inside real-time event handling with zero disk I/O and zero JSON decoding.
public struct ActiveRuleSnapshot: Equatable, Sendable {
    public let frontmostBundleId: String?
    public let effectivePolicy: EffectiveAppPolicy
    public let resolvedButtonActions: [Int: ShortcutAction]
    public let disabledButtons: Set<Int>
    public let isGlobalFallback: Bool

    public init(
        frontmostBundleId: String?,
        effectivePolicy: EffectiveAppPolicy,
        resolvedButtonActions: [Int: ShortcutAction],
        disabledButtons: Set<Int>,
        isGlobalFallback: Bool
    ) {
        self.frontmostBundleId = frontmostBundleId
        self.effectivePolicy = effectivePolicy
        self.resolvedButtonActions = resolvedButtonActions
        self.disabledButtons = disabledButtons
        self.isGlobalFallback = isGlobalFallback
    }

    /// Resolves the action to execute for a plain (unmodified) mouse button press,
    /// honoring pause state, app exceptions, remappable button safety, and explicit `.disabled` overrides.
    public func action(forButton buttonNumber: Int) -> ShortcutAction? {
        guard effectivePolicy.buttonRemappingEnabled else { return nil }
        guard MouseButtonLabel.isRemappable(buttonNumber) else { return nil }
        guard !disabledButtons.contains(buttonNumber) else { return nil }
        return resolvedButtonActions[buttonNumber]
    }
}

/// Thread-safe per-application rule engine that precomputes an immutable `ActiveRuleSnapshot`
/// on app switch or configuration update so hot-path lookups (`currentSnapshot()`, `resolveAction(forButton:)`)
/// perform zero disk I/O and zero decoding.
public final class AppRuleEngine: @unchecked Sendable {
    private let lock = NSLock()
    private var frontmostBundleId: String?
    private var globalMappings: [ButtonMapping]
    private var appProfiles: [AppButtonProfile]
    private var config: AppConfig
    private var snapshotStorage: ActiveRuleSnapshot

    public init(
        config: AppConfig = AppConfig(),
        globalMappings: [ButtonMapping]? = nil,
        appProfiles: [AppButtonProfile] = [],
        frontmostBundleId: String? = nil
    ) {
        let effectiveGlobalMappings = globalMappings ?? config.mappings
        self.config = config
        self.globalMappings = effectiveGlobalMappings
        self.appProfiles = appProfiles
        self.frontmostBundleId = frontmostBundleId
        self.snapshotStorage = Self.resolveSnapshot(
            bundleIdentifier: frontmostBundleId,
            globalMappings: effectiveGlobalMappings,
            appProfiles: appProfiles,
            config: config
        )
    }

    /// Returns the latest precomputed immutable snapshot (thread-safe, zero I/O).
    public func currentSnapshot() -> ActiveRuleSnapshot {
        lock.lock()
        let snapshot = snapshotStorage
        lock.unlock()
        return snapshot
    }

    /// Resolves the active action for `buttonNumber` from the current precomputed snapshot (zero I/O).
    public func resolveAction(forButton buttonNumber: Int) -> ShortcutAction? {
        currentSnapshot().action(forButton: buttonNumber)
    }

    /// Recomputes and publishes the active rule snapshot when the frontmost application changes.
    @discardableResult
    public func updateFrontmostApp(bundleIdentifier: String?) -> ActiveRuleSnapshot {
        lock.lock()
        frontmostBundleId = bundleIdentifier
        let snapshot = Self.resolveSnapshot(
            bundleIdentifier: frontmostBundleId,
            globalMappings: globalMappings,
            appProfiles: appProfiles,
            config: config
        )
        snapshotStorage = snapshot
        lock.unlock()
        return snapshot
    }

    /// Recomputes and publishes the active rule snapshot when global mappings, app profiles, or config change.
    @discardableResult
    public func updateRules(
        globalMappings: [ButtonMapping]? = nil,
        appProfiles: [AppButtonProfile]? = nil,
        config: AppConfig? = nil
    ) -> ActiveRuleSnapshot {
        lock.lock()
        if let config {
            self.config = config
            if globalMappings == nil {
                self.globalMappings = config.mappings
            }
        }
        if let globalMappings {
            self.globalMappings = globalMappings
        }
        if let appProfiles {
            self.appProfiles = appProfiles
        }
        let snapshot = Self.resolveSnapshot(
            bundleIdentifier: frontmostBundleId,
            globalMappings: self.globalMappings,
            appProfiles: self.appProfiles,
            config: self.config
        )
        snapshotStorage = snapshot
        lock.unlock()
        return snapshot
    }

    /// Pure deterministic rule resolver enforcing `App > Global` precedence.
    ///
    /// Resolution order:
    /// 1. Base table is populated from enabled, unmodified `globalMappings` on remappable buttons (`2...31`).
    /// 2. If `appProfiles` contains a profile matching `bundleIdentifier` (exact match preferred, then case-insensitive):
    ///    - `.inheritGlobal` keeps the Global action for that button.
    ///    - `.disabled` removes any Global action for that button and adds the button to `disabledButtons`.
    ///    - `.custom(action)` replaces the Global action with `action`.
    /// 3. If no profile matches, `isGlobalFallback` is `true` and all Global mappings apply.
    public static func resolveSnapshot(
        bundleIdentifier: String?,
        globalMappings: [ButtonMapping],
        appProfiles: [AppButtonProfile],
        config: AppConfig
    ) -> ActiveRuleSnapshot {
        let normalizedBundleId: String? = {
            guard let raw = bundleIdentifier?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !raw.isEmpty else {
                return nil
            }
            return raw
        }()

        let effectivePolicy = EffectiveAppPolicy.resolve(
            bundleIdentifier: normalizedBundleId,
            config: config
        )

        var resolvedActions: [Int: ShortcutAction] = [:]
        for mapping in globalMappings {
            guard mapping.isEnabled else { continue }
            let button = mapping.trigger.buttonNumber
            guard MouseButtonLabel.isRemappable(button) else { continue }
            guard mapping.trigger.modifiers.intersection(.allSupported).isEmpty else { continue }
            if resolvedActions[button] == nil {
                resolvedActions[button] = mapping.action
            }
        }

        let matchedProfile: AppButtonProfile? = normalizedBundleId.flatMap { targetId in
            if let exact = appProfiles.first(where: { $0.bundleIdentifier == targetId }) {
                return exact
            }
            return appProfiles.first(where: {
                $0.bundleIdentifier.caseInsensitiveCompare(targetId) == .orderedSame
            })
        }

        var disabledButtons: Set<Int> = []
        if let profile = matchedProfile {
            for (button, override) in profile.buttonOverrides {
                guard MouseButtonLabel.isRemappable(button) else { continue }
                switch override {
                case .inheritGlobal:
                    continue
                case .disabled:
                    resolvedActions.removeValue(forKey: button)
                    disabledButtons.insert(button)
                case .custom(let action):
                    disabledButtons.remove(button)
                    resolvedActions[button] = action
                }
            }
        }

        return ActiveRuleSnapshot(
            frontmostBundleId: normalizedBundleId,
            effectivePolicy: effectivePolicy,
            resolvedButtonActions: resolvedActions,
            disabledButtons: disabledButtons,
            isGlobalFallback: matchedProfile == nil
        )
    }
}
