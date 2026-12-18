import Foundation

/// Persistent configuration for Phase 5 Optional Logitech Hardware Support (`US-11.1` – `US-11.4`).
///
/// Strictly OFF by default (`isEnabled == false`, `thumbWheelEnabled == false`,
/// `gestureButtonEnabled == false`, `bleKeyboardCompatEnabled == false`) so users without
/// Logitech mice or who have not opted in experience zero extra HID traffic.
public struct LogitechOptionalConfig: Codable, Equatable, Sendable {
    public static let defaults = LogitechOptionalConfig()

    public var isEnabled: Bool
    public var thumbWheelEnabled: Bool
    public var thumbWheelLeftAction: ShortcutAction?
    public var thumbWheelRightAction: ShortcutAction?
    public var gestureButtonEnabled: Bool
    public var gestureButtonAction: ShortcutAction?
    public var restoreAfterWakeEnabled: Bool
    /// `US-11.4`: Optional compatibility for multi-device Bluetooth Logitech mice (such as M720 Triathlon)
    /// that report extra buttons via non-mouse HID usages. Strictly OFF by default and never touches the
    /// continuous `CGEventTap` keyboard mask.
    public var bleKeyboardCompatEnabled: Bool
    /// Optional per-usage-code action overrides used when `bleKeyboardCompatEnabled` is enabled.
    public var bleCompatButtonActions: [Int: ShortcutAction]
    public var bannerDismissed: Bool

    public init(
        isEnabled: Bool = false,
        thumbWheelEnabled: Bool = false,
        thumbWheelLeftAction: ShortcutAction? = nil,
        thumbWheelRightAction: ShortcutAction? = nil,
        gestureButtonEnabled: Bool = false,
        gestureButtonAction: ShortcutAction? = nil,
        restoreAfterWakeEnabled: Bool = true,
        bleKeyboardCompatEnabled: Bool = false,
        bleCompatButtonActions: [Int: ShortcutAction] = [:],
        bannerDismissed: Bool = false
    ) {
        self.isEnabled = isEnabled
        self.thumbWheelEnabled = thumbWheelEnabled
        self.thumbWheelLeftAction = thumbWheelLeftAction
        self.thumbWheelRightAction = thumbWheelRightAction
        self.gestureButtonEnabled = gestureButtonEnabled
        self.gestureButtonAction = gestureButtonAction
        self.restoreAfterWakeEnabled = restoreAfterWakeEnabled
        self.bleKeyboardCompatEnabled = bleKeyboardCompatEnabled
        self.bleCompatButtonActions = bleCompatButtonActions.filter { $0.key > 0 }
        self.bannerDismissed = bannerDismissed
    }

    /// Returns a sanitized copy discarding invalid non-positive usage codes.
    public func sanitized() -> LogitechOptionalConfig {
        LogitechOptionalConfig(
            isEnabled: isEnabled,
            thumbWheelEnabled: thumbWheelEnabled,
            thumbWheelLeftAction: thumbWheelLeftAction,
            thumbWheelRightAction: thumbWheelRightAction,
            gestureButtonEnabled: gestureButtonEnabled,
            gestureButtonAction: gestureButtonAction,
            restoreAfterWakeEnabled: restoreAfterWakeEnabled,
            bleKeyboardCompatEnabled: bleKeyboardCompatEnabled,
            bleCompatButtonActions: bleCompatButtonActions.filter { $0.key > 0 },
            bannerDismissed: bannerDismissed
        )
    }

    private enum CodingKeys: String, CodingKey {
        case isEnabled
        case thumbWheelEnabled
        case thumbWheelLeftAction
        case thumbWheelRightAction
        case gestureButtonEnabled
        case gestureButtonAction
        case restoreAfterWakeEnabled
        case bleKeyboardCompatEnabled
        case bleCompatButtonActions
        case bannerDismissed
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.isEnabled = try container.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? false
        self.thumbWheelEnabled = try container.decodeIfPresent(Bool.self, forKey: .thumbWheelEnabled) ?? false
        self.thumbWheelLeftAction = try container.decodeIfPresent(ShortcutAction.self, forKey: .thumbWheelLeftAction)
        self.thumbWheelRightAction = try container.decodeIfPresent(ShortcutAction.self, forKey: .thumbWheelRightAction)
        self.gestureButtonEnabled = try container.decodeIfPresent(Bool.self, forKey: .gestureButtonEnabled) ?? false
        self.gestureButtonAction = try container.decodeIfPresent(ShortcutAction.self, forKey: .gestureButtonAction)
        self.restoreAfterWakeEnabled = try container.decodeIfPresent(Bool.self, forKey: .restoreAfterWakeEnabled) ?? true
        self.bleKeyboardCompatEnabled = try container.decodeIfPresent(Bool.self, forKey: .bleKeyboardCompatEnabled) ?? false
        if let stringKeyed = try? container.decodeIfPresent([String: ShortcutAction].self, forKey: .bleCompatButtonActions) {
            var decoded: [Int: ShortcutAction] = [:]
            decoded.reserveCapacity(stringKeyed.count)
            for (rawKey, action) in stringKeyed {
                if let usageCode = Int(rawKey), usageCode > 0 {
                    decoded[usageCode] = action
                }
            }
            self.bleCompatButtonActions = decoded
        } else if let intKeyed = try container.decodeIfPresent([Int: ShortcutAction].self, forKey: .bleCompatButtonActions) {
            self.bleCompatButtonActions = intKeyed.filter { $0.key > 0 }
        } else {
            self.bleCompatButtonActions = [:]
        }
        self.bannerDismissed = try container.decodeIfPresent(Bool.self, forKey: .bannerDismissed) ?? false
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(isEnabled, forKey: .isEnabled)
        try container.encode(thumbWheelEnabled, forKey: .thumbWheelEnabled)
        try container.encodeIfPresent(thumbWheelLeftAction, forKey: .thumbWheelLeftAction)
        try container.encodeIfPresent(thumbWheelRightAction, forKey: .thumbWheelRightAction)
        try container.encode(gestureButtonEnabled, forKey: .gestureButtonEnabled)
        try container.encodeIfPresent(gestureButtonAction, forKey: .gestureButtonAction)
        try container.encode(restoreAfterWakeEnabled, forKey: .restoreAfterWakeEnabled)
        try container.encode(bleKeyboardCompatEnabled, forKey: .bleKeyboardCompatEnabled)
        let stringKeyed = Dictionary(
            uniqueKeysWithValues: bleCompatButtonActions
                .filter { $0.key > 0 }
                .map { (String($0.key), $0.value) }
        )
        try container.encode(stringKeyed, forKey: .bleCompatButtonActions)
        try container.encode(bannerDismissed, forKey: .bannerDismissed)
    }
}

/// Known Logitech pointing device families supported by the optional Logitech module (`US-11.1`, `US-11.2`, `US-11.4`).
public enum LogitechKnownModel: String, CaseIterable, Codable, Equatable, Sendable {
    case mxMaster3
    case mxMaster3S
    case mxAnywhere3
    case mxAnywhere3S
    case m720Triathlon
    case genericLogitech

    /// Friendly localized model display name (strictly jargon-free).
    public var displayName: String {
        localizedDisplayName(language: AppLanguage.current)
    }

    public func localizedDisplayName(language: AppLanguage = .current) -> String {
        switch self {
        case .mxMaster3:
            return "Logitech MX Master 3"
        case .mxMaster3S:
            return "Logitech MX Master 3S"
        case .mxAnywhere3:
            return "Logitech MX Anywhere 3"
        case .mxAnywhere3S:
            return "Logitech MX Anywhere 3S"
        case .m720Triathlon:
            return "Logitech M720 Triathlon"
        case .genericLogitech:
            return LogitechStrings.text(.genericLogitechMouseName, language: language)
        }
    }

    /// Indicates whether this model includes a dedicated horizontal thumb wheel.
    public var supportsThumbWheel: Bool {
        switch self {
        case .mxMaster3, .mxMaster3S:
            return true
        case .mxAnywhere3, .mxAnywhere3S, .m720Triathlon, .genericLogitech:
            return false
        }
    }

    /// Indicates whether this model benefits from Bluetooth multi-device button compatibility (`US-11.4`).
    public var benefitsFromBluetoothCompat: Bool {
        self == .m720Triathlon
    }
}

/// Evaluates whether the non-intrusive opt-in banner should be shown in Settings (`US-11.1`).
public struct LogitechBannerState: Equatable, Sendable {
    /// `true` ONLY when a Logitech device (`vendorID == 0x046D`) is present AND
    /// `!config.isEnabled` AND `!config.bannerDismissed`.
    public let shouldShowBanner: Bool
    /// Friendly detected Logitech model name, or empty string when no Logitech device is present.
    public let detectedModelName: String
    /// Identified Logitech model family when a Logitech device is connected.
    public let detectedModel: LogitechKnownModel?

    public init(
        shouldShowBanner: Bool,
        detectedModelName: String,
        detectedModel: LogitechKnownModel? = nil
    ) {
        self.shouldShowBanner = shouldShowBanner
        self.detectedModelName = detectedModelName
        self.detectedModel = detectedModel
    }
}

/// Pure, read-only Logitech hardware detector built on top of `DeviceIdentity` (`US-11.1`, `US-11.4`).
/// Performs zero HID traffic and never triggers TCC permission prompts.
public enum LogitechDeviceDetector: Sendable {
    /// Official Logitech USB / Bluetooth hardware vendor identifier (`0x046D`).
    public static let logitechVendorID = 0x046D

    private static let mxMaster3SProductIDs: Set<Int> = [0xB034]
    private static let mxMaster3ProductIDs: Set<Int> = [0xB023, 0xB028, 0x4082]
    private static let mxAnywhere3SProductIDs: Set<Int> = [0xB037]
    private static let mxAnywhere3ProductIDs: Set<Int> = [0xB025, 0x4090]
    private static let m720TriathlonProductIDs: Set<Int> = [0xB015, 0x405E]

    /// Returns `true` when `device` belongs to Logitech (`vendorID == 0x046D`).
    public static func isLogitechDevice(_ device: DeviceIdentity) -> Bool {
        device.vendorID == logitechVendorID
    }

    /// Identifies the known Logitech mouse model for `device`, or returns `nil` for non-Logitech devices.
    public static func identifyModel(for device: DeviceIdentity) -> LogitechKnownModel? {
        guard isLogitechDevice(device) else {
            return nil
        }

        let normalizedName = device.productName
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        // Match 3S models before 3 models so "MX Master 3S" is never misclassified as "MX Master 3".
        if mxMaster3SProductIDs.contains(device.productID)
            || normalizedName.contains("mx master 3s")
            || normalizedName.contains("master 3s") {
            return .mxMaster3S
        }
        if mxMaster3ProductIDs.contains(device.productID)
            || normalizedName.contains("mx master 3")
            || normalizedName.contains("master 3") {
            return .mxMaster3
        }
        if mxAnywhere3SProductIDs.contains(device.productID)
            || normalizedName.contains("mx anywhere 3s")
            || normalizedName.contains("anywhere 3s") {
            return .mxAnywhere3S
        }
        if mxAnywhere3ProductIDs.contains(device.productID)
            || normalizedName.contains("mx anywhere 3")
            || normalizedName.contains("anywhere 3") {
            return .mxAnywhere3
        }
        if m720TriathlonProductIDs.contains(device.productID)
            || normalizedName.contains("m720")
            || normalizedName.contains("triathlon") {
            return .m720Triathlon
        }

        return .genericLogitech
    }

    /// Evaluates the non-intrusive opt-in banner state for the current connected devices and config (`US-11.1`).
    public static func evaluateBanner(
        devices: [DeviceIdentity],
        config: LogitechOptionalConfig,
        language: AppLanguage = .current
    ) -> LogitechBannerState {
        let matchedDevices: [(device: DeviceIdentity, model: LogitechKnownModel)] = devices.compactMap { device in
            guard let model = identifyModel(for: device) else { return nil }
            return (device, model)
        }

        guard let primary = matchedDevices.first(where: { $0.model != .genericLogitech }) ?? matchedDevices.first else {
            return LogitechBannerState(
                shouldShowBanner: false,
                detectedModelName: "",
                detectedModel: nil
            )
        }

        let resolvedName: String
        if primary.model != .genericLogitech {
            resolvedName = primary.model.localizedDisplayName(language: language)
        } else {
            let trimmed = primary.device.productName.trimmingCharacters(in: .whitespacesAndNewlines)
            let isGenericFallback = trimmed.isEmpty
                || trimmed.caseInsensitiveCompare("External Mouse") == .orderedSame
                || LogitechStrings.containsBannedJargon(trimmed)
            resolvedName = isGenericFallback
                ? primary.model.localizedDisplayName(language: language)
                : trimmed
        }

        let shouldShow = !config.isEnabled && !config.bannerDismissed
        return LogitechBannerState(
            shouldShowBanner: shouldShow,
            detectedModelName: resolvedName,
            detectedModel: primary.model
        )
    }
}

/// Optional Logitech-specific hardware input events handled exclusively by `LogitechOptionalController`
/// when opted in (`US-11.2`, `US-11.4`).
public enum LogitechInputEvent: Equatable, Sendable {
    /// Horizontal thumb wheel step (`delta < 0` rolls left, `delta > 0` rolls right).
    case thumbWheel(delta: Int)
    /// Dedicated thumb / gesture button pressed.
    case gestureButtonDown
    /// Dedicated thumb / gesture button released.
    case gestureButtonUp
    /// Extra button event delivered via Bluetooth multi-device compatibility (`US-11.4`, e.g. M720 Triathlon).
    case bleCompatibilityButton(usageCode: Int)
}

/// Completely isolated controller for Phase 5 Optional Logitech Hardware Support (`US-11.1` – `US-11.4`).
///
/// Architectural guarantees:
/// - When `config.isEnabled == false`, `routeEvent(_:)` always returns `nil` and `handleSystemWake()`
///   performs zero HID traffic and zero state mutations.
/// - NEVER touches or expands the continuous `CGEventTap` keyboard mask (`keyDown`/`keyUp`).
/// - Thread-safe and lock-scoped strictly outside any continuous event tap callback.
public final class LogitechOptionalController: @unchecked Sendable {
    /// Explicit architectural invariant: this module NEVER adds `keyDown` or `keyUp` to the continuous event tap mask.
    public static let touchesContinuousKeyboardEventTapMask = false

    private let lock = NSLock()
    private var configStorage: LogitechOptionalConfig
    private var isHIDSessionActiveStorage: Bool
    private var wakeRestoreCountStorage: Int = 0
    private var hidTrafficCountStorage: Int = 0
    private var isGestureButtonPressedStorage: Bool = false
    private let onWakeRestore: (@Sendable () -> Void)?

    public init(
        config: LogitechOptionalConfig = LogitechOptionalConfig(),
        onWakeRestore: (@Sendable () -> Void)? = nil
    ) {
        let sanitized = config.sanitized()
        self.configStorage = sanitized
        self.isHIDSessionActiveStorage = sanitized.isEnabled
        self.onWakeRestore = onWakeRestore
    }

    /// Thread-safe snapshot or update of the module configuration.
    public var config: LogitechOptionalConfig {
        get {
            lock.lock()
            let snapshot = configStorage
            lock.unlock()
            return snapshot
        }
        set {
            updateConfig(newValue)
        }
    }

    /// Updates configuration cleanly; disabling the module immediately tears down active HID state.
    public func updateConfig(_ newConfig: LogitechOptionalConfig) {
        let sanitized = newConfig.sanitized()
        lock.lock()
        configStorage = sanitized
        isHIDSessionActiveStorage = sanitized.isEnabled
        if !sanitized.isEnabled {
            isGestureButtonPressedStorage = false
        }
        lock.unlock()
    }

    /// Resets the module back to its OFF-by-default baseline (`US-11.1`).
    public func resetToDefaults() {
        updateConfig(LogitechOptionalConfig.defaults)
    }

    /// Returns `true` only when the user has explicitly opted in (`config.isEnabled == true`).
    public var isModuleActive: Bool {
        lock.lock()
        let active = configStorage.isEnabled
        lock.unlock()
        return active
    }

    /// Returns `true` only while the optional Logitech HID session is active (`false` whenever disabled).
    public var isHIDSessionActive: Bool {
        lock.lock()
        let active = isHIDSessionActiveStorage
        lock.unlock()
        return active
    }

    /// Number of successful post-sleep/reconnect control restorations performed (`US-11.3`).
    public var wakeRestoreCount: Int {
        lock.lock()
        let count = wakeRestoreCountStorage
        lock.unlock()
        return count
    }

    /// Total number of HID control transactions issued by this controller (guaranteed `0` while disabled).
    public var hidTrafficCount: Int {
        lock.lock()
        let count = hidTrafficCountStorage
        lock.unlock()
        return count
    }

    /// Tracks whether the gesture button is currently held down (always `false` when disabled).
    public var isGestureButtonPressed: Bool {
        lock.lock()
        let pressed = isGestureButtonPressedStorage
        lock.unlock()
        return pressed
    }

    /// Routes an optional Logitech hardware input event to its configured `ShortcutAction` (`US-11.2`, `US-11.4`).
    ///
    /// Returns `nil` immediately with zero side effects whenever `!config.isEnabled`.
    @discardableResult
    public func routeEvent(_ event: LogitechInputEvent) -> ShortcutAction? {
        lock.lock()
        let cfg = configStorage
        guard cfg.isEnabled else {
            isGestureButtonPressedStorage = false
            lock.unlock()
            return nil
        }

        let resolved: ShortcutAction?
        switch event {
        case .thumbWheel(let delta):
            if !cfg.thumbWheelEnabled || delta == 0 {
                resolved = nil
            } else if delta < 0 {
                resolved = cfg.thumbWheelLeftAction
            } else {
                resolved = cfg.thumbWheelRightAction
            }

        case .gestureButtonDown:
            if cfg.gestureButtonEnabled {
                isGestureButtonPressedStorage = true
                resolved = cfg.gestureButtonAction
            } else {
                resolved = nil
            }

        case .gestureButtonUp:
            isGestureButtonPressedStorage = false
            resolved = nil

        case .bleCompatibilityButton(let usageCode):
            if !cfg.bleKeyboardCompatEnabled || usageCode <= 0 {
                resolved = nil
            } else if let specificAction = cfg.bleCompatButtonActions[usageCode] {
                resolved = specificAction
            } else {
                resolved = cfg.gestureButtonAction
            }
        }

        lock.unlock()
        return resolved
    }

    /// Re-applies optional Logitech controls after macOS sleep/wake or Bluetooth reconnect (`US-11.3`).
    ///
    /// Performs ZERO HID traffic and returns `false` whenever `!config.isEnabled` or `!config.restoreAfterWakeEnabled`.
    @discardableResult
    public func handleSystemWake() -> Bool {
        lock.lock()
        guard configStorage.isEnabled else {
            isHIDSessionActiveStorage = false
            isGestureButtonPressedStorage = false
            lock.unlock()
            return false
        }
        guard configStorage.restoreAfterWakeEnabled else {
            isGestureButtonPressedStorage = false
            lock.unlock()
            return false
        }

        wakeRestoreCountStorage += 1
        hidTrafficCountStorage += 1
        isHIDSessionActiveStorage = true
        isGestureButtonPressedStorage = false
        let hook = onWakeRestore
        lock.unlock()

        hook?()
        return true
    }

    /// Alias for re-applying controls when a Logitech mouse reconnects over Bluetooth or wireless receiver (`US-11.3`).
    @discardableResult
    public func handleDeviceReconnected() -> Bool {
        handleSystemWake()
    }
}
