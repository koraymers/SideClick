import Foundation

public extension ScrollModifierKey {
    /// Returns `true` when this scroll modifier key is non-`.none` and present in `modifiers`.
    func matches(_ modifiers: ModifierFlags) -> Bool {
        isActive(in: modifiers)
    }
}

/// Phase 4 Advanced Scrolling Filters configuration (`US-9.1` through `US-9.8`).
/// Every single optional filter defaults to OFF so existing SideClick scroll behavior is strictly preserved.
public struct AdvancedScrollConfig: Codable, Equatable, Sendable {
    public static let defaultPrecisionSpeedFactor: Double = 0.35
    public static let precisionSpeedFactorRange: ClosedRange<Double> = 0.1...0.8

    public static let defaultReversePulseWindowMs: Int = 60
    public static let reversePulseWindowRangeMs: ClosedRange<Int> = 20...150

    /// `US-9.1`: Modifier key that temporarily slows scrolling for line-by-line precision (`.none` = OFF).
    public var precisionModifierKey: ScrollModifierKey
    /// `US-9.1`: Scaling factor applied while `precisionModifierKey` is held (`0.1...0.8`, default `0.35`).
    public var precisionSpeedFactor: Double
    /// `US-9.2`: Adds damped rubber-band bounce impulse when scrolling against a page edge (default `false`).
    public var endOfPageBounceEnabled: Bool
    /// `US-9.3`: Stops existing smooth scroll coasting immediately on direction flip or mouse click (default `false`).
    public var glideStopOnDirectionChangeEnabled: Bool
    /// `US-9.4`: Passes scroll events through unmodified in Remote Desktop & VM apps to prevent double-reversal (default `false`).
    public var remoteDesktopDoubleReversalGuardEnabled: Bool
    /// `US-9.5`: Leaves automated/synthetic scroll events untouched by SideClick filters (default `false`).
    public var ignoreSyntheticScrollEnabled: Bool
    /// `US-9.6`: Latches burst-start modifier keys across rapid scroll frames (`<= 350 ms`) (default `false`).
    public var stickyScrollModifiersEnabled: Bool
    /// `US-9.7`: Converts `Command + Scroll` into smooth trackpad-style pinch zoom magnification deltas (default `false`).
    public var commandScrollPinchZoomEnabled: Bool
    /// `US-9.8`: Suppresses brief single-tick opposite-direction wheel glitches on worn encoders (default `false`).
    public var reversePulseFilterEnabled: Bool
    /// `US-9.8`: Time window in milliseconds after steady scrolling in which a single opposite tick is suppressed (`20...150`, default `60`).
    public var reversePulseWindowMs: Int

    public init(
        precisionModifierKey: ScrollModifierKey = .none,
        precisionSpeedFactor: Double = AdvancedScrollConfig.defaultPrecisionSpeedFactor,
        endOfPageBounceEnabled: Bool = false,
        glideStopOnDirectionChangeEnabled: Bool = false,
        remoteDesktopDoubleReversalGuardEnabled: Bool = false,
        ignoreSyntheticScrollEnabled: Bool = false,
        stickyScrollModifiersEnabled: Bool = false,
        commandScrollPinchZoomEnabled: Bool = false,
        reversePulseFilterEnabled: Bool = false,
        reversePulseWindowMs: Int = AdvancedScrollConfig.defaultReversePulseWindowMs
    ) {
        self.precisionModifierKey = precisionModifierKey
        self.precisionSpeedFactor = precisionSpeedFactor
        self.endOfPageBounceEnabled = endOfPageBounceEnabled
        self.glideStopOnDirectionChangeEnabled = glideStopOnDirectionChangeEnabled
        self.remoteDesktopDoubleReversalGuardEnabled = remoteDesktopDoubleReversalGuardEnabled
        self.ignoreSyntheticScrollEnabled = ignoreSyntheticScrollEnabled
        self.stickyScrollModifiersEnabled = stickyScrollModifiersEnabled
        self.commandScrollPinchZoomEnabled = commandScrollPinchZoomEnabled
        self.reversePulseFilterEnabled = reversePulseFilterEnabled
        self.reversePulseWindowMs = reversePulseWindowMs
    }

    private enum CodingKeys: String, CodingKey {
        case precisionModifierKey
        case precisionSpeedFactor
        case endOfPageBounceEnabled
        case glideStopOnDirectionChangeEnabled
        case remoteDesktopDoubleReversalGuardEnabled
        case ignoreSyntheticScrollEnabled
        case stickyScrollModifiersEnabled
        case commandScrollPinchZoomEnabled
        case reversePulseFilterEnabled
        case reversePulseWindowMs
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.precisionModifierKey = try container.decodeIfPresent(ScrollModifierKey.self, forKey: .precisionModifierKey) ?? .none
        self.precisionSpeedFactor = try container.decodeIfPresent(Double.self, forKey: .precisionSpeedFactor) ?? Self.defaultPrecisionSpeedFactor
        self.endOfPageBounceEnabled = try container.decodeIfPresent(Bool.self, forKey: .endOfPageBounceEnabled) ?? false
        self.glideStopOnDirectionChangeEnabled = try container.decodeIfPresent(Bool.self, forKey: .glideStopOnDirectionChangeEnabled) ?? false
        self.remoteDesktopDoubleReversalGuardEnabled = try container.decodeIfPresent(Bool.self, forKey: .remoteDesktopDoubleReversalGuardEnabled) ?? false
        self.ignoreSyntheticScrollEnabled = try container.decodeIfPresent(Bool.self, forKey: .ignoreSyntheticScrollEnabled) ?? false
        self.stickyScrollModifiersEnabled = try container.decodeIfPresent(Bool.self, forKey: .stickyScrollModifiersEnabled) ?? false
        self.commandScrollPinchZoomEnabled = try container.decodeIfPresent(Bool.self, forKey: .commandScrollPinchZoomEnabled) ?? false
        self.reversePulseFilterEnabled = try container.decodeIfPresent(Bool.self, forKey: .reversePulseFilterEnabled) ?? false
        self.reversePulseWindowMs = try container.decodeIfPresent(Int.self, forKey: .reversePulseWindowMs) ?? Self.defaultReversePulseWindowMs
    }

    /// Returns `true` if at least one Phase 4 Advanced Scrolling filter is currently turned on.
    public var hasAnyFeatureEnabled: Bool {
        precisionModifierKey != .none
            || endOfPageBounceEnabled
            || glideStopOnDirectionChangeEnabled
            || remoteDesktopDoubleReversalGuardEnabled
            || ignoreSyntheticScrollEnabled
            || stickyScrollModifiersEnabled
            || commandScrollPinchZoomEnabled
            || reversePulseFilterEnabled
    }

    /// Clamps numeric fields to safe ranges and replaces non-finite values with defaults.
    public func sanitized() -> AdvancedScrollConfig {
        var copy = self
        if copy.precisionSpeedFactor.isFinite {
            copy.precisionSpeedFactor = min(
                max(copy.precisionSpeedFactor, Self.precisionSpeedFactorRange.lowerBound),
                Self.precisionSpeedFactorRange.upperBound
            )
        } else {
            copy.precisionSpeedFactor = Self.defaultPrecisionSpeedFactor
        }
        copy.reversePulseWindowMs = min(
            max(copy.reversePulseWindowMs, Self.reversePulseWindowRangeMs.lowerBound),
            Self.reversePulseWindowRangeMs.upperBound
        )
        return copy
    }
}

/// Deterministic decision produced by `AdvancedScrollFilterPipeline.process(...)`.
public enum AdvancedScrollOutcome: Equatable, Sendable {
    /// Leave the event untouched by advanced scroll filters (pass directly through).
    case passThrough
    /// Drop the scroll event completely (e.g. erratic opposite-direction wheel tick filtered by `US-9.8`).
    case suppress
    /// Forward the filtered scroll event with updated deltas, effective modifiers, glide-stop flag, and bounce impulse.
    case scroll(
        deltaY: Double,
        deltaX: Double,
        modifiers: ModifierFlags,
        stopExistingGlide: Bool,
        bounceImpulse: Double
    )
    /// Convert the scroll event into a trackpad-style pinch zoom magnification gesture (`US-9.7`).
    case pinchZoom(magnificationDelta: Double)
}

/// Real-time-safe, zero-I/O, lock-free deterministic state machine for Phase 4 Advanced Scrolling Filters
/// (`US-9.1` through `US-9.8`).
public struct AdvancedScrollFilterPipeline: Sendable {
    /// Rapid-frame latch window for `US-9.6` Sticky Scroll Modifier Keys (milliseconds).
    public static let stickyModifierBurstWindowMs: Int64 = 350

    /// Base magnification delta per wheel unit for `US-9.7` Command + Scroll Pinch Zoom.
    public static let pinchZoomSensitivity: Double = 0.05
    /// Maximum single-tick magnification magnitude for `US-9.7`.
    public static let maxPinchZoomStep: Double = 0.5

    /// Rubber-band impulse constants for `US-9.2` End-of-Page Rubber Bounce.
    public static let bounceBaseFactor: Double = 0.45
    public static let bounceDampingRate: Double = 0.35
    public static let maxBounceImpulse: Double = 12.0

    /// Known Remote Desktop and Virtual Machine macOS application bundle identifiers (`US-9.4`).
    public static let knownRemoteAndVMBundleIds: Set<String> = [
        // Microsoft Remote Desktop & Windows App
        "com.microsoft.rdc.macos",
        "com.microsoft.rdc.mac",
        "com.microsoft.rdc.osx.beta",
        "com.microsoft.windowsapp",
        // Jump Desktop
        "com.p5sys.jump.mac.viewer",
        "com.p5sys.jump.mac.viewer.web",
        // Parallels Desktop
        "com.parallels.desktop.console",
        "com.parallels.vm",
        // VMware Fusion
        "com.vmware.fusion",
        // UTM
        "com.utmapp.UTM",
        // Citrix Workspace / Viewer
        "com.citrix.receiver.icaviewer.mac",
        "com.citrix.receiver.nomas",
        "com.citrix.Workspace",
        // Apple Screen Sharing
        "com.apple.ScreenSharing",
        // RealVNC
        "com.realvnc.vncviewer",
        // AnyDesk
        "com.philandro.anydesk",
        // TeamViewer
        "com.teamviewer.TeamViewer"
    ]

    private static let lowercasedRemoteAndVMBundleIds: Set<String> = Set(
        knownRemoteAndVMBundleIds.map { $0.lowercased() }
    )

    // US-9.8 reverse-pulse state (vertical & horizontal tracked independently)
    private var pulseLastSignY: Int = 0
    private var pulseLastTimestampMsY: Int64?
    private var pulseSuppressedCountY: Int = 0

    private var pulseLastSignX: Int = 0
    private var pulseLastTimestampMsX: Int64?
    private var pulseSuppressedCountX: Int = 0

    // US-9.6 sticky modifier state
    private var stickyLatchedModifiers: ModifierFlags = []
    private var stickyLastTimestampMs: Int64?

    // US-9.3 instant glide stop state
    private var glideLastDirectionY: Int = 0
    private var glideLastDirectionX: Int = 0
    private var hasActiveGlide: Bool = false
    private var lastGlideStopEnabled: Bool = false

    // US-9.2 end-of-page rubber bounce state
    private var edgePushAccumulation: Double = 0.0
    private var edgePushDirection: Int = 0

    public init() {}

    /// Resets all stateful filter trackers (safe to invoke on sleep/wake, pause, or app change).
    public mutating func reset() {
        pulseLastSignY = 0
        pulseLastTimestampMsY = nil
        pulseSuppressedCountY = 0

        pulseLastSignX = 0
        pulseLastTimestampMsX = nil
        pulseSuppressedCountX = 0

        stickyLatchedModifiers = []
        stickyLastTimestampMs = nil

        glideLastDirectionY = 0
        glideLastDirectionX = 0
        hasActiveGlide = false
        lastGlideStopEnabled = false

        edgePushAccumulation = 0.0
        edgePushDirection = 0
    }

    /// Returns `true` if `bundleId` matches a known Remote Desktop or Virtual Machine client (case-insensitive).
    public static func isRemoteOrVMApp(bundleId: String?) -> Bool {
        guard let raw = bundleId, !raw.isEmpty else { return false }
        if knownRemoteAndVMBundleIds.contains(raw) {
            return true
        }
        let normalized = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !normalized.isEmpty else { return false }
        return lowercasedRemoteAndVMBundleIds.contains(normalized)
    }

    /// Returns `true` when `US-9.4` should guard against double scroll reversal for the given frontmost app / event source.
    public static func shouldGuardAgainstDoubleReversal(
        frontmostBundleId: String?,
        eventSource: EventSourceKind = .localHardware,
        config: AdvancedScrollConfig
    ) -> Bool {
        guard config.remoteDesktopDoubleReversalGuardEnabled else { return false }
        return eventSource == .remoteSession || isRemoteOrVMApp(bundleId: frontmostBundleId)
    }

    /// Processes a single mouse scroll event through the enabled Phase 4 filters in deterministic priority order:
    /// 1. Default-OFF fast path -> `.passThrough`
    /// 2. `US-9.5` Ignore automated/synthetic scroll events -> `.passThrough` without mutating state
    /// 3. `US-9.8` Filter erratic opposite-direction wheel tick -> `.suppress`
    /// 4. `US-9.4` Remote Desktop & VM scroll guard -> `.passThrough` to prevent double-reversal
    /// 5. `US-9.6` Sticky scroll modifier keys (`<= 350 ms` rapid burst latch)
    /// 6. `US-9.7` Command + Scroll pinch zoom -> `.pinchZoom(magnificationDelta:)`
    /// 7. `US-9.1` Precision scroll scaling
    /// 8. `US-9.3` Instant glide stop on direction change
    /// 9. `US-9.2` End-of-page rubber bounce impulse
    public mutating func process(
        deltaY: Double,
        deltaX: Double,
        modifiers: ModifierFlags,
        eventSource: EventSourceKind,
        frontmostBundleId: String?,
        timestampMs: Int64,
        isAtPageEdge: Bool = false,
        config: AdvancedScrollConfig
    ) -> AdvancedScrollOutcome {
        let safeConfig = config.sanitized()
        lastGlideStopEnabled = safeConfig.glideStopOnDirectionChangeEnabled

        // Fast path: when every Phase 4 feature is OFF, preserve existing scroll behavior completely.
        guard safeConfig.hasAnyFeatureEnabled else {
            return .passThrough
        }

        // US-9.5: Ignore automated/synthetic scroll events cleanly without transforming or polluting filter state.
        if safeConfig.ignoreSyntheticScrollEnabled && eventSource == .synthetic {
            return .passThrough
        }

        let safeY = deltaY.isFinite ? deltaY : 0.0
        let safeX = deltaX.isFinite ? deltaX : 0.0
        guard safeY != 0.0 || safeX != 0.0 else {
            return .passThrough
        }

        // US-9.8: Filter erratic single-tick opposite-direction wheel spikes within reversePulseWindowMs.
        if safeConfig.reversePulseFilterEnabled {
            let windowMs = Int64(safeConfig.reversePulseWindowMs)
            if safeY != 0.0 {
                if shouldSuppressReversePulse(
                    value: safeY,
                    timestampMs: timestampMs,
                    windowMs: windowMs,
                    lastSign: &pulseLastSignY,
                    lastTimestampMs: &pulseLastTimestampMsY,
                    suppressedCount: &pulseSuppressedCountY
                ) {
                    return .suppress
                }
            } else if safeX != 0.0 {
                if shouldSuppressReversePulse(
                    value: safeX,
                    timestampMs: timestampMs,
                    windowMs: windowMs,
                    lastSign: &pulseLastSignX,
                    lastTimestampMs: &pulseLastTimestampMsX,
                    suppressedCount: &pulseSuppressedCountX
                ) {
                    return .suppress
                }
            }
        } else {
            pulseLastSignY = 0
            pulseLastTimestampMsY = nil
            pulseSuppressedCountY = 0
            pulseLastSignX = 0
            pulseLastTimestampMsX = nil
            pulseSuppressedCountX = 0
        }

        // US-9.4: Remote Desktop & Virtual Machine Scroll Guard prevents double-reversal cleanly
        // by passing scroll events through unmodified to known Remote Desktop / VM applications.
        if Self.shouldGuardAgainstDoubleReversal(
            frontmostBundleId: frontmostBundleId,
            eventSource: eventSource,
            config: safeConfig
        ) {
            return .passThrough
        }

        // US-9.6: Sticky Scroll Modifier Keys latch burst-start modifiers across rapid frames (<= 350 ms).
        let effectiveModifiers: ModifierFlags
        if safeConfig.stickyScrollModifiersEnabled {
            if let lastTs = stickyLastTimestampMs {
                let elapsed = timestampMs - lastTs
                if elapsed >= 0 && elapsed <= Self.stickyModifierBurstWindowMs {
                    effectiveModifiers = stickyLatchedModifiers
                } else {
                    stickyLatchedModifiers = modifiers
                    effectiveModifiers = modifiers
                }
            } else {
                stickyLatchedModifiers = modifiers
                effectiveModifiers = modifiers
            }
            stickyLastTimestampMs = timestampMs
        } else {
            stickyLatchedModifiers = []
            stickyLastTimestampMs = nil
            effectiveModifiers = modifiers
        }

        // US-9.7: Command + Scroll Pinch Zoom.
        if safeConfig.commandScrollPinchZoomEnabled && effectiveModifiers.contains(.command) {
            let primaryDelta = safeY != 0.0 ? safeY : safeX
            let rawMagnification = primaryDelta * Self.pinchZoomSensitivity
            let clampedMagnification = min(
                max(rawMagnification, -Self.maxPinchZoomStep),
                Self.maxPinchZoomStep
            )
            hasActiveGlide = false
            return .pinchZoom(magnificationDelta: clampedMagnification)
        }

        // US-9.1: Precision Scroll Key scales scroll deltas by precisionSpeedFactor.
        var outY = safeY
        var outX = safeX
        if safeConfig.precisionModifierKey != .none && safeConfig.precisionModifierKey.matches(effectiveModifiers) {
            outY *= safeConfig.precisionSpeedFactor
            outX *= safeConfig.precisionSpeedFactor
        }

        // US-9.3: Instant Glide Stop on scroll direction flip.
        var stopExistingGlide = false
        let currentSignY = Self.sign(of: outY)
        let currentSignX = Self.sign(of: outX)
        if safeConfig.glideStopOnDirectionChangeEnabled {
            if hasActiveGlide {
                let flippedY = currentSignY != 0 && glideLastDirectionY != 0 && currentSignY != glideLastDirectionY
                let flippedX = currentSignX != 0 && glideLastDirectionX != 0 && currentSignX != glideLastDirectionX
                if flippedY || flippedX {
                    stopExistingGlide = true
                }
            }
            if currentSignY != 0 {
                glideLastDirectionY = currentSignY
            }
            if currentSignX != 0 {
                glideLastDirectionX = currentSignX
            }
            hasActiveGlide = true
        } else {
            glideLastDirectionY = 0
            glideLastDirectionX = 0
            hasActiveGlide = false
        }

        // US-9.2: End-of-Page Rubber Bounce produces progressively damped elastic impulse at page edges.
        var bounceImpulse = 0.0
        if safeConfig.endOfPageBounceEnabled && isAtPageEdge {
            let edgeInput = outY != 0.0 ? outY : outX
            let edgeSign = Self.sign(of: edgeInput)
            if edgeSign != 0 {
                if edgePushDirection != 0 && edgeSign != edgePushDirection {
                    edgePushAccumulation = 0.0
                }
                edgePushDirection = edgeSign
                let magnitude = abs(edgeInput)
                let dampedStep = (magnitude * Self.bounceBaseFactor)
                    / (1.0 + edgePushAccumulation * Self.bounceDampingRate)
                let bounded = min(dampedStep, Self.maxBounceImpulse)
                edgePushAccumulation += magnitude
                bounceImpulse = Double(edgeSign) * bounded
            }
        } else {
            edgePushAccumulation = 0.0
            edgePushDirection = 0
        }

        return .scroll(
            deltaY: outY,
            deltaX: outX,
            modifiers: effectiveModifiers,
            stopExistingGlide: stopExistingGlide,
            bounceImpulse: bounceImpulse
        )
    }

    /// `US-9.3`: Handles a mouse button click during scrolling.
    /// Returns `true` when Instant Glide Stop is active and an ongoing scroll glide should halt immediately.
    public mutating func handleMouseClick(config: AdvancedScrollConfig? = nil) -> Bool {
        let isEnabled = config?.glideStopOnDirectionChangeEnabled ?? lastGlideStopEnabled
        guard isEnabled, hasActiveGlide else {
            return false
        }
        hasActiveGlide = false
        glideLastDirectionY = 0
        glideLastDirectionX = 0
        return true
    }

    // MARK: - Private Helpers

    private static func sign(of value: Double) -> Int {
        if value > 0.0 { return 1 }
        if value < 0.0 { return -1 }
        return 0
    }

    private func shouldSuppressReversePulse(
        value: Double,
        timestampMs: Int64,
        windowMs: Int64,
        lastSign: inout Int,
        lastTimestampMs: inout Int64?,
        suppressedCount: inout Int
    ) -> Bool {
        let currentSign = Self.sign(of: value)
        guard currentSign != 0 else { return false }

        if lastSign == 0 {
            lastSign = currentSign
            lastTimestampMs = timestampMs
            suppressedCount = 0
            return false
        }

        if currentSign == lastSign {
            lastTimestampMs = timestampMs
            suppressedCount = 0
            return false
        }

        // Opposite direction encountered: suppress ONLY a single glitch tick within windowMs.
        if let prevTs = lastTimestampMs {
            let elapsed = timestampMs - prevTs
            if elapsed >= 0 && elapsed <= windowMs && suppressedCount == 0 {
                suppressedCount = 1
                return true
            }
        }

        // Either outside the glitch window or a 2nd consecutive opposite tick -> accept deliberate reversal.
        lastSign = currentSign
        lastTimestampMs = timestampMs
        suppressedCount = 0
        return false
    }
}
