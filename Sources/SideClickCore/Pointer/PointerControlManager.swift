import CoreFoundation
import Foundation
import IOKit
import IOKit.hid
import IOKit.hidsystem

/// One-click external mouse pointer presets (`US-5.1`).
public enum PointerPreset: String, CaseIterable, Codable, Identifiable, Equatable, Sendable {
    case macDefault
    case likeWindows
    case precisionNoAccel

    public var id: String { rawValue }

    public var title: String {
        localizedTitle(language: AppLanguage.current)
    }

    public func localizedTitle(language: AppLanguage = AppLanguage.current) -> String {
        switch self {
        case .macDefault:
            return PointerStrings.text(.presetMacDefaultTitle, language: language)
        case .likeWindows:
            return PointerStrings.text(.presetLikeWindowsTitle, language: language)
        case .precisionNoAccel:
            return PointerStrings.text(.presetPrecisionTitle, language: language)
        }
    }

    public var description: String {
        localizedDescription(language: AppLanguage.current)
    }

    public func localizedDescription(language: AppLanguage = AppLanguage.current) -> String {
        switch self {
        case .macDefault:
            return PointerStrings.text(.presetMacDefaultDesc, language: language)
        case .likeWindows:
            return PointerStrings.text(.presetLikeWindowsDesc, language: language)
        case .precisionNoAccel:
            return PointerStrings.text(.presetPrecisionDesc, language: language)
        }
    }

    public var sfSymbolName: String {
        switch self {
        case .macDefault: return "cursorarrow"
        case .likeWindows: return "cursorarrow.motionlines"
        case .precisionNoAccel: return "scope"
        }
    }

    public var speedMultiplier: Double {
        switch self {
        case .macDefault: return 1.0
        case .likeWindows: return 1.15
        case .precisionNoAccel: return 0.85
        }
    }

    public var disableAcceleration: Bool {
        switch self {
        case .macDefault: return false
        case .likeWindows: return false
        case .precisionNoAccel: return true
        }
    }

    public var accelerationCurve: Double {
        switch self {
        case .macDefault: return PointerConfig.defaultAccelerationCurve
        case .likeWindows: return 0.25
        case .precisionNoAccel: return 0.0
        }
    }

    /// Purely applies this preset's speed and acceleration parameters to `config`
    /// while preserving enablement, Precision Mode (Hold), and external-mouse-only settings.
    public func apply(to config: inout PointerConfig) {
        config.preset = self
        config.speedMultiplier = speedMultiplier
        config.disableAcceleration = disableAcceleration
        config.accelerationCurve = accelerationCurve
        config = config.sanitized()
    }

    /// Checks whether a configuration matches this preset's speed and acceleration settings.
    public func matches(_ config: PointerConfig) -> Bool {
        let clean = config.sanitized()
        guard clean.disableAcceleration == disableAcceleration else { return false }
        guard abs(clean.speedMultiplier - speedMultiplier) < 0.01 else { return false }
        if disableAcceleration {
            return true
        }
        return abs(clean.accelerationCurve - accelerationCurve) < 0.01
    }
}

/// External mouse pointer speed, acceleration, and Precision Mode (Hold) configuration (`US-5.1`, `US-5.2`).
/// Both pointer customization (`isEnabled`) and Precision Mode (`sniperModeEnabled`) default OFF.
public struct PointerConfig: Codable, Equatable, Sendable {
    public static let speedMultiplierRange: ClosedRange<Double> = 0.25...3.0
    public static let accelerationCurveRange: ClosedRange<Double> = 0.0...3.0
    public static let sniperReductionRange: ClosedRange<Int> = 30...70

    public static let defaultSpeedMultiplier: Double = 1.0
    public static let defaultAccelerationCurve: Double = 0.6875
    public static let defaultSniperButtonNumber: Int = 4
    public static let defaultSniperReductionPercent: Int = 40

    public var isEnabled: Bool
    public var preset: PointerPreset
    public var speedMultiplier: Double
    public var disableAcceleration: Bool
    public var accelerationCurve: Double
    public var sniperModeEnabled: Bool
    public var sniperButtonNumber: Int
    public var sniperReductionPercent: Int
    public var externalMouseOnly: Bool

    public init(
        isEnabled: Bool = false,
        preset: PointerPreset = .macDefault,
        speedMultiplier: Double = PointerConfig.defaultSpeedMultiplier,
        disableAcceleration: Bool = false,
        accelerationCurve: Double = PointerConfig.defaultAccelerationCurve,
        sniperModeEnabled: Bool = false,
        sniperButtonNumber: Int = PointerConfig.defaultSniperButtonNumber,
        sniperReductionPercent: Int = PointerConfig.defaultSniperReductionPercent,
        externalMouseOnly: Bool = true
    ) {
        self.isEnabled = isEnabled
        self.preset = preset
        self.speedMultiplier = speedMultiplier
        self.disableAcceleration = disableAcceleration
        self.accelerationCurve = accelerationCurve
        self.sniperModeEnabled = sniperModeEnabled
        self.sniperButtonNumber = sniperButtonNumber
        self.sniperReductionPercent = sniperReductionPercent
        self.externalMouseOnly = externalMouseOnly
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let decoded = PointerConfig(
            isEnabled: try container.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? false,
            preset: try container.decodeIfPresent(PointerPreset.self, forKey: .preset) ?? .macDefault,
            speedMultiplier: try container.decodeIfPresent(Double.self, forKey: .speedMultiplier)
                ?? PointerConfig.defaultSpeedMultiplier,
            disableAcceleration: try container.decodeIfPresent(Bool.self, forKey: .disableAcceleration) ?? false,
            accelerationCurve: try container.decodeIfPresent(Double.self, forKey: .accelerationCurve)
                ?? PointerConfig.defaultAccelerationCurve,
            sniperModeEnabled: try container.decodeIfPresent(Bool.self, forKey: .sniperModeEnabled) ?? false,
            sniperButtonNumber: try container.decodeIfPresent(Int.self, forKey: .sniperButtonNumber)
                ?? PointerConfig.defaultSniperButtonNumber,
            sniperReductionPercent: try container.decodeIfPresent(Int.self, forKey: .sniperReductionPercent)
                ?? PointerConfig.defaultSniperReductionPercent,
            externalMouseOnly: try container.decodeIfPresent(Bool.self, forKey: .externalMouseOnly) ?? true
        )
        self = decoded.sanitized()
    }

    /// Effective pointer speed scale factor while Precision Mode is held (e.g., `40%` reduction -> `0.6x`).
    public var sniperSpeedFactor: Double {
        let clamped = Self.clamp(sniperReductionPercent, to: Self.sniperReductionRange)
        return 1.0 - (Double(clamped) / 100.0)
    }

    /// Returns a copy with all numeric fields clamped to safe finite ranges and a valid remappable button.
    public func sanitized() -> PointerConfig {
        let cleanSpeed = Self.clampFinite(
            speedMultiplier,
            to: Self.speedMultiplierRange,
            fallback: Self.defaultSpeedMultiplier
        )
        let cleanAccel = Self.clampFinite(
            accelerationCurve,
            to: Self.accelerationCurveRange,
            fallback: Self.defaultAccelerationCurve
        )
        let cleanReduction = Self.clamp(sniperReductionPercent, to: Self.sniperReductionRange)
        let cleanButton = MouseButtonLabel.isRemappable(sniperButtonNumber)
            ? sniperButtonNumber
            : Self.defaultSniperButtonNumber

        return PointerConfig(
            isEnabled: isEnabled,
            preset: preset,
            speedMultiplier: cleanSpeed,
            disableAcceleration: disableAcceleration,
            accelerationCurve: cleanAccel,
            sniperModeEnabled: sniperModeEnabled,
            sniperButtonNumber: cleanButton,
            sniperReductionPercent: cleanReduction,
            externalMouseOnly: externalMouseOnly
        )
    }

    private static func clampFinite(
        _ value: Double,
        to range: ClosedRange<Double>,
        fallback: Double
    ) -> Double {
        guard value.isFinite else { return fallback }
        return min(max(value, range.lowerBound), range.upperBound)
    }

    private static func clamp(_ value: Int, to range: ClosedRange<Int>) -> Int {
        min(max(value, range.lowerBound), range.upperBound)
    }
}

/// Snapshot of the user's original macOS external mouse scaling setting before SideClick modifies it.
public struct SystemPointerSnapshot: Codable, Equatable, Sendable {
    public let mouseScaling: Double
    public let capturedAt: Date

    public init(mouseScaling: Double, capturedAt: Date = Date()) {
        self.mouseScaling = mouseScaling
        self.capturedAt = capturedAt
    }
}

/// Testable abstraction over macOS system mouse scaling parameters.
public protocol PointerSystemBackend: Sendable {
    /// Reads the current system external mouse scaling value, or `nil` if unavailable.
    func readMouseScaling() -> Double?
    /// Writes a system external mouse scaling value. Returns `true` when applied cleanly.
    @discardableResult
    func writeMouseScaling(_ scaling: Double) -> Bool
}

/// Public IOKit HID parameter wrapper targeting ONLY external mouse scaling (`HIDMouseAcceleration`),
/// leaving built-in trackpad settings (`HIDTrackpadAcceleration`) completely untouched.
/// Degrades gracefully in headless, sandboxed, or test environments without calling private SPI.
public struct CoreGraphicsPointerBackend: PointerSystemBackend, Sendable {
    private static var mouseAccelerationKey: CFString { kIOHIDMouseAccelerationType as CFString }
    private static let fixedPointScale: Double = 65_536.0

    public init() {}

    public func readMouseScaling() -> Double? {
        withHIDSystemConnection { connect in
            var rawParameter: Unmanaged<CFTypeRef>?
            let status = IOHIDCopyCFTypeParameter(connect, Self.mouseAccelerationKey, &rawParameter)
            guard status == KERN_SUCCESS, let cfValue = rawParameter?.takeRetainedValue() else {
                return nil
            }
            guard CFGetTypeID(cfValue) == CFNumberGetTypeID(),
                  let number = cfValue as? NSNumber
            else {
                return nil
            }
            let cfNumber = cfValue as! CFNumber
            if CFNumberIsFloatType(cfNumber) {
                let value = number.doubleValue
                return value.isFinite ? value : nil
            }
            return Self.scaling(fromFixedPoint16_16: number.int32Value)
        } ?? nil
    }

    @discardableResult
    public func writeMouseScaling(_ scaling: Double) -> Bool {
        guard scaling.isFinite else { return false }
        return withHIDSystemConnection { connect in
            let fixed = Self.fixedPoint16_16(from: scaling)
            let number = NSNumber(value: fixed)
            let status = IOHIDSetCFTypeParameter(connect, Self.mouseAccelerationKey, number)
            return status == KERN_SUCCESS
        } ?? false
    }

    /// Converts a floating-point mouse scaling value into macOS 16.16 fixed-point `Int32` safely.
    public static func fixedPoint16_16(from scaling: Double) -> Int32 {
        guard scaling.isFinite else { return 0 }
        let clamped = min(max(scaling, -16.0), 16.0)
        let scaled = (clamped * fixedPointScale).rounded()
        return Int32(scaled)
    }

    /// Converts a macOS 16.16 fixed-point `Int32` mouse scaling value into `Double`.
    public static func scaling(fromFixedPoint16_16 raw: Int32) -> Double {
        Double(raw) / fixedPointScale
    }

    private func withHIDSystemConnection<T>(_ body: (io_connect_t) -> T) -> T? {
        guard let matching = IOServiceMatching(kIOHIDSystemClass) else {
            return nil
        }
        let service = IOServiceGetMatchingService(kIOMainPortDefault, matching)
        guard service != 0 else {
            return nil
        }
        defer { IOObjectRelease(service) }

        var connect: io_connect_t = 0
        let openStatus = IOServiceOpen(service, mach_task_self_, UInt32(kIOHIDParamConnectType), &connect)
        guard openStatus == KERN_SUCCESS, connect != 0 else {
            return nil
        }
        defer { IOServiceClose(connect) }

        return body(connect)
    }
}

/// Lock-free sub-pixel accumulator for real-time Precision Mode cursor movement.
/// Prevents fractional movement loss and cursor jitter when scaling integer mouse deltas.
public struct SniperDeltaAccumulator: Equatable, Sendable {
    public private(set) var remainderX: Double = 0.0
    public private(set) var remainderY: Double = 0.0

    public init() {}

    public mutating func reset() {
        remainderX = 0.0
        remainderY = 0.0
    }

    public mutating func accumulateAndQuantize(
        deltaX: Double,
        deltaY: Double
    ) -> (dx: Int64, dy: Int64) {
        let totalX = (deltaX.isFinite ? deltaX : 0.0) + remainderX
        let totalY = (deltaY.isFinite ? deltaY : 0.0) + remainderY

        let clampedX = min(max(totalX, -10_000.0), 10_000.0)
        let clampedY = min(max(totalY, -10_000.0), 10_000.0)

        let epsilon = 1e-9
        let intX = Int64((clampedX + (clampedX >= 0 ? epsilon : -epsilon)).rounded(.towardZero))
        let intY = Int64((clampedY + (clampedY >= 0 ? epsilon : -epsilon)).rounded(.towardZero))

        let nextRemX = clampedX - Double(intX)
        let nextRemY = clampedY - Double(intY)
        remainderX = abs(nextRemX) < epsilon ? 0.0 : nextRemX
        remainderY = abs(nextRemY) < epsilon ? 0.0 : nextRemY

        return (dx: intX, dy: intY)
    }
}

/// Manages external mouse pointer speed/acceleration overrides with guaranteed baseline restoration,
/// plus pure lock-free Precision Mode (Hold) scaling for real-time input callbacks (`US-5.1`, `US-5.2`).
public final class PointerControlManager: @unchecked Sendable {
    /// macOS IOKit value that disables mouse pointer acceleration curve.
    public static let macOSDisabledAccelerationValue: Double = -1.0
    /// Fallback baseline when the system backend cannot read an initial value (e.g., headless CI).
    public static let fallbackBaselineMouseScaling: Double = PointerConfig.defaultAccelerationCurve

    private let lock = NSLock()
    private let backend: any PointerSystemBackend
    private let now: @Sendable () -> Date

    private var baselineSnapshotStorage: SystemPointerSnapshot?
    private var lastRestoredSnapshotStorage: SystemPointerSnapshot?
    private var activeConfigStorage: PointerConfig = PointerConfig()
    private var isSystemOverrideActiveStorage: Bool = false
    private var lastStatusNoticeStorage: PointerStringKey?

    public init(
        backend: any PointerSystemBackend = CoreGraphicsPointerBackend(),
        now: @escaping @Sendable () -> Date = Date.init
    ) {
        self.backend = backend
        self.now = now
    }

    deinit {
        restoreSystemDefaults()
    }

    /// Baseline captured from macOS on first activation (`nil` when inactive or already restored).
    public var baselineSnapshot: SystemPointerSnapshot? {
        lock.lock()
        let value = baselineSnapshotStorage
        lock.unlock()
        return value
    }

    /// Most recently restored system baseline snapshot (useful for diagnostics and UI notices).
    public var lastRestoredSnapshot: SystemPointerSnapshot? {
        lock.lock()
        let value = lastRestoredSnapshotStorage
        lock.unlock()
        return value
    }

    /// Current sanitized pointer configuration managed by this controller.
    public var activeConfig: PointerConfig {
        lock.lock()
        let value = activeConfigStorage
        lock.unlock()
        return value
    }

    /// Whether a custom external-mouse scaling override is currently active on the system.
    public var isSystemOverrideActive: Bool {
        lock.lock()
        let value = isSystemOverrideActiveStorage
        lock.unlock()
        return value
    }

    /// Optional user-facing status notice key (e.g., `.restoredSystemSettingsNotice` after restore).
    public var lastStatusNotice: PointerStringKey? {
        lock.lock()
        let value = lastStatusNoticeStorage
        lock.unlock()
        return value
    }

    /// Pure calculation of the macOS `HIDMouseAcceleration` value for a given `PointerConfig`.
    public static func computeTargetMouseScaling(for config: PointerConfig) -> Double {
        let clean = config.sanitized()
        if clean.disableAcceleration {
            return macOSDisabledAccelerationValue
        }
        let combined = clean.accelerationCurve * clean.speedMultiplier
        guard combined.isFinite else { return PointerConfig.defaultAccelerationCurve }
        return min(max(combined, PointerConfig.accelerationCurveRange.lowerBound), PointerConfig.accelerationCurveRange.upperBound)
    }

    /// Applies `config` to the system external mouse backend, capturing the system baseline on first activation.
    /// Automatically restores exact system defaults when `config.isEnabled == false` or `isGloballyPaused == true`.
    @discardableResult
    public func apply(config: PointerConfig, isGloballyPaused: Bool = false) -> Bool {
        let sanitized = config.sanitized()

        if !sanitized.isEnabled || isGloballyPaused {
            lock.lock()
            activeConfigStorage = sanitized
            let hasBaselineToRestore = baselineSnapshotStorage != nil || isSystemOverrideActiveStorage
            lock.unlock()

            if hasBaselineToRestore {
                return restoreSystemDefaults()
            }
            return true
        }

        lock.lock()
        let needsBaselineCapture = (baselineSnapshotStorage == nil)
        lock.unlock()

        if needsBaselineCapture {
            let currentScaling = backend.readMouseScaling() ?? Self.fallbackBaselineMouseScaling
            let snapshot = SystemPointerSnapshot(mouseScaling: currentScaling, capturedAt: now())
            lock.lock()
            if baselineSnapshotStorage == nil {
                baselineSnapshotStorage = snapshot
            }
            lock.unlock()
        }

        let targetScaling = Self.computeTargetMouseScaling(for: sanitized)
        let writeSucceeded = backend.writeMouseScaling(targetScaling)

        lock.lock()
        activeConfigStorage = sanitized
        isSystemOverrideActiveStorage = writeSucceeded
        if writeSucceeded {
            lastStatusNoticeStorage = nil
        }
        lock.unlock()

        return writeSucceeded
    }

    /// Restores the exact system pointer baseline captured before activation.
    /// Safe to call on app quit, Global Pause, feature toggle OFF, or repeatedly (idempotent).
    @discardableResult
    public func restoreSystemDefaults() -> Bool {
        lock.lock()
        guard let snapshot = baselineSnapshotStorage else {
            isSystemOverrideActiveStorage = false
            lock.unlock()
            return true
        }
        baselineSnapshotStorage = nil
        isSystemOverrideActiveStorage = false
        lock.unlock()

        let restored = backend.writeMouseScaling(snapshot.mouseScaling)

        lock.lock()
        lastRestoredSnapshotStorage = snapshot
        lastStatusNoticeStorage = .restoredSystemSettingsNotice
        lock.unlock()

        return restored
    }

    /// Lifecycle hook for Global Pause state transitions.
    /// Restores exact system defaults while paused, and re-applies active config when resumed.
    @discardableResult
    public func handleGlobalPauseChanged(isPaused: Bool) -> Bool {
        if isPaused {
            return restoreSystemDefaults()
        }
        let config = activeConfig
        guard config.isEnabled else { return true }
        return apply(config: config, isGloballyPaused: false)
    }

    /// Lifecycle hook invoked on application termination to guarantee macOS settings are restored.
    @discardableResult
    public func handleApplicationWillTerminate() -> Bool {
        restoreSystemDefaults()
    }

    /// Pure, lock-free, real-time-safe Precision Mode (Hold) pointer scaling (`US-5.2`).
    ///
    /// - When `isSniperHeld == true && isExternalMouse == true`, scales `(deltaX, deltaY)` by
    ///   `1.0 - Double(clampedPercent) / 100.0` (e.g., `40%` reduction -> `0.6x` speed), preserving axis polarity.
    /// - When `isExternalMouse == false` (built-in trackpad) or `!isSniperHeld`, returns `(deltaX, deltaY)` untouched.
    public static func applySniperScale(
        deltaX: Double,
        deltaY: Double,
        reductionPercent: Int,
        isSniperHeld: Bool,
        isExternalMouse: Bool
    ) -> (dx: Double, dy: Double) {
        guard isSniperHeld && isExternalMouse else {
            return (dx: deltaX, dy: deltaY)
        }
        let clampedPercent = min(
            max(reductionPercent, PointerConfig.sniperReductionRange.lowerBound),
            PointerConfig.sniperReductionRange.upperBound
        )
        let scale = 1.0 - (Double(clampedPercent) / 100.0)
        let safeX = deltaX.isFinite ? (deltaX * scale) : 0.0
        let safeY = deltaY.isFinite ? (deltaY * scale) : 0.0
        return (dx: safeX, dy: safeY)
    }
}
