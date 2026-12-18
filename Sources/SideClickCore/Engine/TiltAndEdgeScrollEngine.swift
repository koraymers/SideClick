import CoreGraphics
import Foundation

// MARK: - Horizontal / Tilt Wheel Configuration (US-10.1)

/// Persistent configuration for horizontal tilt-wheel action mapping (`US-10.1`).
/// Defaults strictly OFF so existing scrolling behavior is untouched until opted in.
public struct HorizontalTiltConfig: Codable, Equatable, Sendable {
    public static let defaultCooldownMs: Int = 220
    public static let minCooldownMs: Int = 80
    public static let maxCooldownMs: Int = 800
    public static let cooldownRange: ClosedRange<Int> = minCooldownMs...maxCooldownMs

    public var isEnabled: Bool
    public var tiltLeftAction: ShortcutAction?
    public var tiltRightAction: ShortcutAction?
    public var cooldownMs: Int

    public init(
        isEnabled: Bool = false,
        tiltLeftAction: ShortcutAction? = nil,
        tiltRightAction: ShortcutAction? = nil,
        cooldownMs: Int = HorizontalTiltConfig.defaultCooldownMs
    ) {
        self.isEnabled = isEnabled
        self.tiltLeftAction = tiltLeftAction
        self.tiltRightAction = tiltRightAction
        self.cooldownMs = cooldownMs
    }

    private enum CodingKeys: String, CodingKey {
        case isEnabled
        case tiltLeftAction
        case tiltRightAction
        case cooldownMs
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.isEnabled = try container.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? false
        self.tiltLeftAction = try container.decodeIfPresent(ShortcutAction.self, forKey: .tiltLeftAction)
        self.tiltRightAction = try container.decodeIfPresent(ShortcutAction.self, forKey: .tiltRightAction)
        self.cooldownMs = try container.decodeIfPresent(Int.self, forKey: .cooldownMs) ?? Self.defaultCooldownMs
    }

    /// Returns a safe copy with `cooldownMs` clamped to `80...800`.
    public func sanitized() -> HorizontalTiltConfig {
        HorizontalTiltConfig(
            isEnabled: isEnabled,
            tiltLeftAction: tiltLeftAction,
            tiltRightAction: tiltRightAction,
            cooldownMs: min(Self.maxCooldownMs, max(Self.minCooldownMs, cooldownMs))
        )
    }
}

// MARK: - Horizontal / Tilt Wheel Recognizer (US-10.1)

/// Pure, zero-I/O, lock-free recognizer for discrete horizontal tilt-wheel pulses.
/// Safe to execute directly on the real-time event-tap callback thread.
public struct HorizontalTiltRecognizer: Equatable, Sendable {
    public private(set) var lastTriggerTimestampMs: Int64?

    public init(lastTriggerTimestampMs: Int64? = nil) {
        self.lastTriggerTimestampMs = lastTriggerTimestampMs
    }

    /// Clears cooldown history (for example after sleep/wake or settings reset).
    public mutating func reset() {
        lastTriggerTimestampMs = nil
    }

    /// Evaluates a single horizontal scroll/tilt pulse.
    ///
    /// - Parameters:
    ///   - deltaX: Signed horizontal pulse (`deltaX < 0` tilts left, `deltaX > 0` tilts right, `0` is ignored).
    ///   - timestampMs: Monotonic event timestamp in milliseconds.
    ///   - config: Current horizontal tilt configuration.
    /// - Returns: The mapped `ShortcutAction` when enabled, configured, and outside the cooldown window; otherwise `nil`.
    public mutating func processHorizontalPulse(
        deltaX: Int64,
        timestampMs: Int64,
        config: HorizontalTiltConfig
    ) -> ShortcutAction? {
        let safeConfig = config.sanitized()
        guard safeConfig.isEnabled, deltaX != 0 else {
            return nil
        }

        let mappedAction: ShortcutAction? = (deltaX < 0)
            ? safeConfig.tiltLeftAction
            : safeConfig.tiltRightAction

        guard let action = mappedAction else {
            return nil
        }

        if let lastTimestamp = lastTriggerTimestampMs {
            if timestampMs < lastTimestamp {
                return nil
            }
            let elapsedMs = UInt64(bitPattern: timestampMs &- lastTimestamp)
            if elapsedMs < UInt64(safeConfig.cooldownMs) {
                return nil
            }
        }

        lastTriggerTimestampMs = timestampMs
        return action
    }
}

// MARK: - Screen-Edge & Menu-Bar Scroll Configuration (US-10.2)

/// Persistent configuration for scrolling along the menu bar or screen edges (`US-10.2`).
/// Defaults strictly OFF so existing scrolling behavior is untouched until opted in.
public struct ScreenEdgeScrollConfig: Codable, Equatable, Sendable {
    public static let defaultEdgeWidthPt: Double = 8.0
    public static let minEdgeWidthPt: Double = 4.0
    public static let maxEdgeWidthPt: Double = 24.0
    public static let edgeWidthRange: ClosedRange<Double> = minEdgeWidthPt...maxEdgeWidthPt

    public static let defaultMenuBarHeightPt: Double = 28.0
    public static let minMenuBarHeightPt: Double = 20.0
    public static let maxMenuBarHeightPt: Double = 44.0
    public static let menuBarHeightRange: ClosedRange<Double> = minMenuBarHeightPt...maxMenuBarHeightPt

    public var isEnabled: Bool
    public var menuBarScrollBrightness: Bool
    public var leftEdgeScrollVolume: Bool
    public var rightEdgeScrollVolume: Bool
    public var edgeWidthPt: Double
    public var menuBarHeightPt: Double
    public var disableInFullscreen: Bool

    public init(
        isEnabled: Bool = false,
        menuBarScrollBrightness: Bool = false,
        leftEdgeScrollVolume: Bool = false,
        rightEdgeScrollVolume: Bool = false,
        edgeWidthPt: Double = ScreenEdgeScrollConfig.defaultEdgeWidthPt,
        menuBarHeightPt: Double = ScreenEdgeScrollConfig.defaultMenuBarHeightPt,
        disableInFullscreen: Bool = true
    ) {
        self.isEnabled = isEnabled
        self.menuBarScrollBrightness = menuBarScrollBrightness
        self.leftEdgeScrollVolume = leftEdgeScrollVolume
        self.rightEdgeScrollVolume = rightEdgeScrollVolume
        self.edgeWidthPt = edgeWidthPt
        self.menuBarHeightPt = menuBarHeightPt
        self.disableInFullscreen = disableInFullscreen
    }

    private enum CodingKeys: String, CodingKey {
        case isEnabled
        case menuBarScrollBrightness
        case leftEdgeScrollVolume
        case rightEdgeScrollVolume
        case edgeWidthPt
        case menuBarHeightPt
        case disableInFullscreen
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.isEnabled = try container.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? false
        self.menuBarScrollBrightness = try container.decodeIfPresent(Bool.self, forKey: .menuBarScrollBrightness) ?? false
        self.leftEdgeScrollVolume = try container.decodeIfPresent(Bool.self, forKey: .leftEdgeScrollVolume) ?? false
        self.rightEdgeScrollVolume = try container.decodeIfPresent(Bool.self, forKey: .rightEdgeScrollVolume) ?? false
        self.edgeWidthPt = try container.decodeIfPresent(Double.self, forKey: .edgeWidthPt) ?? Self.defaultEdgeWidthPt
        self.menuBarHeightPt = try container.decodeIfPresent(Double.self, forKey: .menuBarHeightPt) ?? Self.defaultMenuBarHeightPt
        self.disableInFullscreen = try container.decodeIfPresent(Bool.self, forKey: .disableInFullscreen) ?? true
    }

    /// Returns a safe copy with `edgeWidthPt` clamped to `4.0...24.0` and `menuBarHeightPt` clamped to `20.0...44.0`.
    public func sanitized() -> ScreenEdgeScrollConfig {
        let safeEdgeWidth: Double = edgeWidthPt.isFinite
            ? min(Self.maxEdgeWidthPt, max(Self.minEdgeWidthPt, edgeWidthPt))
            : Self.defaultEdgeWidthPt
        let safeMenuBarHeight: Double = menuBarHeightPt.isFinite
            ? min(Self.maxMenuBarHeightPt, max(Self.minMenuBarHeightPt, menuBarHeightPt))
            : Self.defaultMenuBarHeightPt

        return ScreenEdgeScrollConfig(
            isEnabled: isEnabled,
            menuBarScrollBrightness: menuBarScrollBrightness,
            leftEdgeScrollVolume: leftEdgeScrollVolume,
            rightEdgeScrollVolume: rightEdgeScrollVolume,
            edgeWidthPt: safeEdgeWidth,
            menuBarHeightPt: safeMenuBarHeight,
            disableInFullscreen: disableInFullscreen
        )
    }
}

// MARK: - Screen-Edge & Menu-Bar Scroll Action & Resolver (US-10.2)

/// Resolved system adjustment produced when scrolling along the menu bar or a screen edge.
public enum ScreenEdgeScrollAction: Equatable, Sendable {
    case none
    case adjustBrightness(stepUp: Bool)
    case adjustVolume(stepUp: Bool)

    /// Builds a localized frosted-glass HUD notification for this action, or `nil` for `.none`.
    public func hudNotification(language: AppLanguage = AppLanguage.current) -> OSDHudNotification? {
        switch self {
        case .none:
            return nil
        case .adjustBrightness(let stepUp):
            return OSDHudNotification(
                symbolName: stepUp ? "sun.max.fill" : "sun.min.fill",
                title: TiltEdgeStrings.text(.brightnessHudTitle, language: language),
                subtitle: TiltEdgeStrings.text(
                    stepUp ? .brightnessHudIncreaseSubtitle : .brightnessHudDecreaseSubtitle,
                    language: language
                ),
                tone: .accent
            )
        case .adjustVolume(let stepUp):
            return OSDHudNotification(
                symbolName: stepUp ? "speaker.wave.3.fill" : "speaker.wave.1.fill",
                title: TiltEdgeStrings.text(.volumeHudTitle, language: language),
                subtitle: TiltEdgeStrings.text(
                    stepUp ? .volumeHudIncreaseSubtitle : .volumeHudDecreaseSubtitle,
                    language: language
                ),
                tone: .accent
            )
        }
    }
}

/// Pure, zero-I/O resolver mapping cursor position and vertical scroll direction to a screen-edge action.
/// Assumes CoreGraphics display coordinates (origin at top-left, Y increases downward).
public enum ScreenEdgeScrollResolver: Sendable {
    public static func resolve(
        cursor: CGPoint,
        screenFrame: CGRect,
        isFullscreen: Bool,
        deltaY: Int64,
        config: ScreenEdgeScrollConfig
    ) -> ScreenEdgeScrollAction {
        let safeConfig = config.sanitized()
        guard safeConfig.isEnabled, deltaY != 0 else {
            return .none
        }
        if isFullscreen && safeConfig.disableInFullscreen {
            return .none
        }

        guard cursor.x.isFinite,
              cursor.y.isFinite,
              !screenFrame.isNull,
              !screenFrame.isEmpty,
              screenFrame.minX.isFinite,
              screenFrame.minY.isFinite,
              screenFrame.maxX.isFinite,
              screenFrame.maxY.isFinite else {
            return .none
        }

        guard cursor.x >= screenFrame.minX,
              cursor.x <= screenFrame.maxX,
              cursor.y >= screenFrame.minY,
              cursor.y <= screenFrame.maxY else {
            return .none
        }

        let stepUp = deltaY > 0

        // Top menu bar zone (CoreGraphics Y-down: smaller Y is closer to the top edge).
        if safeConfig.menuBarScrollBrightness,
           cursor.y <= screenFrame.minY + safeConfig.menuBarHeightPt {
            return .adjustBrightness(stepUp: stepUp)
        }

        // Left screen edge zone.
        if safeConfig.leftEdgeScrollVolume,
           cursor.x <= screenFrame.minX + safeConfig.edgeWidthPt {
            return .adjustVolume(stepUp: stepUp)
        }

        // Right screen edge zone.
        if safeConfig.rightEdgeScrollVolume,
           cursor.x >= screenFrame.maxX - safeConfig.edgeWidthPt {
            return .adjustVolume(stepUp: stepUp)
        }

        return .none
    }
}
