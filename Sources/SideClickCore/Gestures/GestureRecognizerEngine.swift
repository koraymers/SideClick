import CoreGraphics
import Foundation

/// Directional gesture sectors using macOS CoreGraphics screen coordinates (+X right, +Y down).
public enum GestureDirection: String, CaseIterable, Codable, CodingKeyRepresentable, Identifiable, Equatable, Hashable, Sendable {
    case up
    case upRight
    case right
    case downRight
    case down
    case downLeft
    case left
    case upLeft

    public var id: String { rawValue }

    /// Cardinal 4-way directions in clockwise order starting at 12 o'clock.
    public static let fourWayCases: [GestureDirection] = [.up, .right, .down, .left]

    /// Full 8-way directions in clockwise order starting at 12 o'clock.
    public static let eightWayCases: [GestureDirection] = GestureDirection.allCases

    /// Localized title in the currently active app language.
    public var title: String {
        localizedTitle(language: AppLanguage.current)
    }

    /// Localized, jargon-free direction title in the specified language.
    public func localizedTitle(language: AppLanguage) -> String {
        switch self {
        case .up: return GesturesStrings.text(.directionUp, language: language)
        case .upRight: return GesturesStrings.text(.directionUpRight, language: language)
        case .right: return GesturesStrings.text(.directionRight, language: language)
        case .downRight: return GesturesStrings.text(.directionDownRight, language: language)
        case .down: return GesturesStrings.text(.directionDown, language: language)
        case .downLeft: return GesturesStrings.text(.directionDownLeft, language: language)
        case .left: return GesturesStrings.text(.directionLeft, language: language)
        case .upLeft: return GesturesStrings.text(.directionUpLeft, language: language)
        }
    }

    /// SF Symbol representing this direction for compass HUD and settings UI.
    public var sfSymbolName: String {
        switch self {
        case .up: return "arrow.up"
        case .upRight: return "arrow.up.right"
        case .right: return "arrow.right"
        case .downRight: return "arrow.down.right"
        case .down: return "arrow.down"
        case .downLeft: return "arrow.down.left"
        case .left: return "arrow.left"
        case .upLeft: return "arrow.up.left"
        }
    }
}

/// Number of directional sectors recognized while dragging a gesture button.
public enum GestureSectorMode: String, CaseIterable, Codable, Identifiable, Equatable, Sendable {
    case fourWay
    case eightWay

    public var id: String { rawValue }

    public var directions: [GestureDirection] {
        switch self {
        case .fourWay: return GestureDirection.fourWayCases
        case .eightWay: return GestureDirection.eightWayCases
        }
    }

    public var title: String {
        localizedTitle(language: AppLanguage.current)
    }

    public func localizedTitle(language: AppLanguage) -> String {
        switch self {
        case .fourWay: return GesturesStrings.text(.sectorModeFourWay, language: language)
        case .eightWay: return GesturesStrings.text(.sectorModeEightWay, language: language)
        }
    }
}

/// Scroll wheel tick direction while holding a gesture button.
public enum GestureWheelDirection: String, CaseIterable, Codable, Equatable, Sendable {
    case up
    case down

    public var title: String {
        localizedTitle(language: AppLanguage.current)
    }

    public func localizedTitle(language: AppLanguage) -> String {
        switch self {
        case .up: return GesturesStrings.text(.wheelUpTitle, language: language)
        case .down: return GesturesStrings.text(.wheelDownTitle, language: language)
        }
    }
}

/// Per-button gesture configuration binding directional drags and hold+wheel combos to actions.
public struct GestureBinding: Codable, Identifiable, Equatable, Sendable {
    public static let defaultButtonNumber: Int = 2
    public static let defaultDeadzonePt: Double = 25.0
    public static let minDeadzonePt: Double = 10.0
    public static let maxDeadzonePt: Double = 120.0

    public var id: UUID
    public var buttonNumber: Int
    public var sectorMode: GestureSectorMode
    public var deadzonePt: Double
    public var directions: [GestureDirection: ShortcutAction]
    public var wheelUpAction: ShortcutAction?
    public var wheelDownAction: ShortcutAction?
    public var isEnabled: Bool

    public init(
        id: UUID = UUID(),
        buttonNumber: Int = GestureBinding.defaultButtonNumber,
        sectorMode: GestureSectorMode = .fourWay,
        deadzonePt: Double = GestureBinding.defaultDeadzonePt,
        directions: [GestureDirection: ShortcutAction] = [:],
        wheelUpAction: ShortcutAction? = nil,
        wheelDownAction: ShortcutAction? = nil,
        isEnabled: Bool = false
    ) {
        self.id = id
        self.buttonNumber = buttonNumber
        self.sectorMode = sectorMode
        self.deadzonePt = Self.clampDeadzone(deadzonePt)
        self.directions = directions
        self.wheelUpAction = wheelUpAction
        self.wheelDownAction = wheelDownAction
        self.isEnabled = isEnabled
    }

    /// Clamps a deadzone threshold to the valid `10...120` point range.
    public static func clampDeadzone(_ value: Double) -> Double {
        guard value.isFinite else { return defaultDeadzonePt }
        return min(max(value, minDeadzonePt), maxDeadzonePt)
    }

    /// Safe clamped threshold even if `deadzonePt` was mutated directly.
    public var effectiveDeadzonePt: Double {
        Self.clampDeadzone(deadzonePt)
    }

    // MARK: - Built-in Presets

    private static let spacesPresetID = UUID(uuidString: "A1B2C3D4-4101-4F20-9001-000000000001")!
    private static let browserPresetID = UUID(uuidString: "A1B2C3D4-4101-4F20-9002-000000000002")!

    /// Spaces & Mission Control 4-way preset (Middle Button):
    /// Up = Mission Control, Down = App Exposé, Left = Space Left, Right = Space Right,
    /// Wheel Up/Down = Volume Up/Down.
    public static let spacesPreset = GestureBinding(
        id: spacesPresetID,
        buttonNumber: 2,
        sectorMode: .fourWay,
        deadzonePt: defaultDeadzonePt,
        directions: [
            .up: .systemAction(.missionControl),
            .down: .systemAction(.appExpose),
            .left: .systemAction(.spaceLeft),
            .right: .systemAction(.spaceRight)
        ],
        wheelUpAction: .systemAction(.volumeUp),
        wheelDownAction: .systemAction(.volumeDown),
        isEnabled: true
    )

    /// Browser Navigation 4-way preset (Side Button 1):
    /// Left = Back, Right = Forward, Up = New Tab, Down = Close Tab,
    /// Wheel Up/Down = Previous Tab / Next Tab.
    public static let browserPreset = GestureBinding(
        id: browserPresetID,
        buttonNumber: 3,
        sectorMode: .fourWay,
        deadzonePt: defaultDeadzonePt,
        directions: [
            .up: .systemAction(.newTab),
            .down: .systemAction(.closeTab),
            .left: .systemAction(.navigateBack),
            .right: .systemAction(.navigateForward)
        ],
        wheelUpAction: .systemAction(.previousTab),
        wheelDownAction: .systemAction(.nextTab),
        isEnabled: true
    )

    // MARK: - Codable

    private enum CodingKeys: String, CodingKey {
        case id
        case buttonNumber
        case sectorMode
        case deadzonePt
        case directions
        case wheelUpAction
        case wheelDownAction
        case isEnabled
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.buttonNumber = try container.decodeIfPresent(Int.self, forKey: .buttonNumber) ?? Self.defaultButtonNumber
        self.sectorMode = try container.decodeIfPresent(GestureSectorMode.self, forKey: .sectorMode) ?? .fourWay
        let rawDeadzone = try container.decodeIfPresent(Double.self, forKey: .deadzonePt) ?? Self.defaultDeadzonePt
        self.deadzonePt = Self.clampDeadzone(rawDeadzone)
        self.directions = try container.decodeIfPresent([GestureDirection: ShortcutAction].self, forKey: .directions) ?? [:]
        self.wheelUpAction = try container.decodeIfPresent(ShortcutAction.self, forKey: .wheelUpAction)
        self.wheelDownAction = try container.decodeIfPresent(ShortcutAction.self, forKey: .wheelDownAction)
        self.isEnabled = try container.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? false
    }
}

/// Top-level Phase 2 Gestures, Auto-Scroll, Drag-to-Scroll, and Smooth Spaces configuration.
/// Every feature defaults to OFF so existing SideClick behavior is strictly preserved.
public struct GestureConfig: Codable, Equatable, Sendable {
    public static let defaultAutoScrollSensitivity: Double = 1.0
    public static let minAutoScrollSensitivity: Double = 0.25
    public static let maxAutoScrollSensitivity: Double = 3.0

    public var isEnabled: Bool
    public var showCompassHUD: Bool
    public var showMotionTrail: Bool
    public var bindings: [GestureBinding]
    public var autoScrollEnabled: Bool
    public var autoScrollButtonNumber: Int
    public var autoScrollSensitivity: Double
    public var dragScrollEnabled: Bool
    public var dragScrollButtonNumber: Int
    public var smoothSpacesTransitionEnabled: Bool

    public init(
        isEnabled: Bool = false,
        showCompassHUD: Bool = true,
        showMotionTrail: Bool = false,
        bindings: [GestureBinding] = [],
        autoScrollEnabled: Bool = false,
        autoScrollButtonNumber: Int = 2,
        autoScrollSensitivity: Double = GestureConfig.defaultAutoScrollSensitivity,
        dragScrollEnabled: Bool = false,
        dragScrollButtonNumber: Int = 3,
        smoothSpacesTransitionEnabled: Bool = false
    ) {
        self.isEnabled = isEnabled
        self.showCompassHUD = showCompassHUD
        self.showMotionTrail = showMotionTrail
        self.bindings = bindings
        self.autoScrollEnabled = autoScrollEnabled
        self.autoScrollButtonNumber = autoScrollButtonNumber
        self.autoScrollSensitivity = Self.clampSensitivity(autoScrollSensitivity)
        self.dragScrollEnabled = dragScrollEnabled
        self.dragScrollButtonNumber = dragScrollButtonNumber
        self.smoothSpacesTransitionEnabled = smoothSpacesTransitionEnabled
    }

    public static func clampSensitivity(_ value: Double) -> Double {
        guard value.isFinite else { return defaultAutoScrollSensitivity }
        return min(max(value, minAutoScrollSensitivity), maxAutoScrollSensitivity)
    }

    /// Resets all Phase 2 gesture and scroll settings to safe OFF defaults.
    public mutating func resetToDefaults() {
        self = GestureConfig()
    }

    // MARK: - Codable

    private enum CodingKeys: String, CodingKey {
        case isEnabled
        case showCompassHUD
        case showMotionTrail
        case bindings
        case autoScrollEnabled
        case autoScrollButtonNumber
        case autoScrollSensitivity
        case dragScrollEnabled
        case dragScrollButtonNumber
        case smoothSpacesTransitionEnabled
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.isEnabled = try container.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? false
        self.showCompassHUD = try container.decodeIfPresent(Bool.self, forKey: .showCompassHUD) ?? true
        self.showMotionTrail = try container.decodeIfPresent(Bool.self, forKey: .showMotionTrail) ?? false
        self.bindings = try container.decodeIfPresent([GestureBinding].self, forKey: .bindings) ?? []
        self.autoScrollEnabled = try container.decodeIfPresent(Bool.self, forKey: .autoScrollEnabled) ?? false
        self.autoScrollButtonNumber = try container.decodeIfPresent(Int.self, forKey: .autoScrollButtonNumber) ?? 2
        let rawSens = try container.decodeIfPresent(Double.self, forKey: .autoScrollSensitivity) ?? Self.defaultAutoScrollSensitivity
        self.autoScrollSensitivity = Self.clampSensitivity(rawSens)
        self.dragScrollEnabled = try container.decodeIfPresent(Bool.self, forKey: .dragScrollEnabled) ?? false
        self.dragScrollButtonNumber = try container.decodeIfPresent(Int.self, forKey: .dragScrollButtonNumber) ?? 3
        self.smoothSpacesTransitionEnabled = try container.decodeIfPresent(Bool.self, forKey: .smoothSpacesTransitionEnabled) ?? false
    }
}

/// Real-time state of a gesture hold session.
public enum GesturePhase: Equatable, Sendable {
    case idle
    case pending(anchor: CGPoint, buttonNumber: Int)
    case active(anchor: CGPoint, buttonNumber: Int, direction: GestureDirection)
}

/// Pure outcome returned by `GestureRecognizerEngine` for the caller to execute outside real-time callbacks.
public enum GestureOutcome: Equatable, Sendable {
    case none
    case updateHUD(direction: GestureDirection?, anchor: CGPoint, current: CGPoint)
    case fireAction(ShortcutAction)
    case replayOriginalClick(buttonNumber: Int)
    case fireWheelCombo(ShortcutAction)
}

/// Pure, deterministic, zero-I/O state machine for hold-button directional gestures and hold+wheel combos.
/// Designed to run safely in the input pipeline without locks, disk access, or heap allocations.
public struct GestureRecognizerEngine: Equatable, Sendable {
    public private(set) var phase: GesturePhase
    private var didCrossDeadzone: Bool
    private var wheelComboConsumedHold: Bool

    public init(phase: GesturePhase = .idle) {
        self.phase = phase
        if case .active = phase {
            self.didCrossDeadzone = true
        } else {
            self.didCrossDeadzone = false
        }
        self.wheelComboConsumedHold = false
    }

    /// Resets the state machine back to `.idle`.
    public mutating func reset() {
        phase = .idle
        didCrossDeadzone = false
        wheelComboConsumedHold = false
    }

    /// Starts tracking a potential gesture when the bound mouse button is pressed.
    public mutating func handleMouseDown(
        buttonNumber: Int,
        at point: CGPoint,
        binding: GestureBinding
    ) -> GestureOutcome {
        guard binding.isEnabled,
              binding.buttonNumber == buttonNumber,
              point.x.isFinite,
              point.y.isFinite else {
            return .none
        }

        phase = .pending(anchor: point, buttonNumber: buttonNumber)
        didCrossDeadzone = false
        wheelComboConsumedHold = false
        return .none
    }

    /// Evaluates pointer movement while holding the trigger button.
    /// Remains `.pending` below `deadzonePt` and transitions to `.active` at or above `deadzonePt`
    /// using macOS CoreGraphics Y-down screen polarity (`dy < 0` is `.up`, `dy > 0` is `.down`).
    public mutating func handleMouseDragged(
        to point: CGPoint,
        binding: GestureBinding
    ) -> GestureOutcome {
        guard binding.isEnabled,
              point.x.isFinite,
              point.y.isFinite else {
            return .none
        }

        if wheelComboConsumedHold {
            return .none
        }

        let anchor: CGPoint
        let buttonNumber: Int
        switch phase {
        case .idle:
            return .none
        case .pending(let storedAnchor, let storedButton):
            anchor = storedAnchor
            buttonNumber = storedButton
        case .active(let storedAnchor, let storedButton, _):
            anchor = storedAnchor
            buttonNumber = storedButton
        }

        guard binding.buttonNumber == buttonNumber else {
            return .none
        }

        let dx = Double(point.x - anchor.x)
        let dy = Double(point.y - anchor.y)
        let distance = hypot(dx, dy)
        let threshold = binding.effectiveDeadzonePt

        if distance < threshold {
            phase = .pending(anchor: anchor, buttonNumber: buttonNumber)
            return .updateHUD(direction: nil, anchor: anchor, current: point)
        }

        let direction = Self.classifyDirection(dx: dx, dy: dy, mode: binding.sectorMode)
        phase = .active(anchor: anchor, buttonNumber: buttonNumber, direction: direction)
        didCrossDeadzone = true
        return .updateHUD(direction: direction, anchor: anchor, current: point)
    }

    /// Handles a scroll wheel tick while the gesture trigger button is held down.
    /// Positive `deltaY` maps to `wheelUpAction`; negative `deltaY` maps to `wheelDownAction`.
    /// When a wheel combo fires, directional release and click replay are cancelled for the rest of the hold.
    public mutating func handleScrollWhileHeld(
        deltaY: Double,
        binding: GestureBinding
    ) -> GestureOutcome {
        guard binding.isEnabled,
              deltaY.isFinite,
              deltaY != 0 else {
            return .none
        }

        let anchor: CGPoint
        let buttonNumber: Int
        switch phase {
        case .idle:
            return .none
        case .pending(let storedAnchor, let storedButton):
            anchor = storedAnchor
            buttonNumber = storedButton
        case .active(let storedAnchor, let storedButton, _):
            anchor = storedAnchor
            buttonNumber = storedButton
        }

        guard binding.buttonNumber == buttonNumber else {
            return .none
        }

        let wheelDirection: GestureWheelDirection = deltaY > 0 ? .up : .down
        let action: ShortcutAction? = (wheelDirection == .up) ? binding.wheelUpAction : binding.wheelDownAction
        guard let action else {
            return .none
        }

        wheelComboConsumedHold = true
        // Cancel directional state while keeping button hold tracked for subsequent wheel ticks.
        phase = .pending(anchor: anchor, buttonNumber: buttonNumber)
        return .fireWheelCombo(action)
    }

    /// Completes the gesture session on trigger button release.
    /// - If still `.pending` and never crossed the deadzone (nor consumed by a wheel combo), returns `.replayOriginalClick`.
    /// - If `.active`, returns `.fireAction` when bound or `.none` when unbound.
    /// - Always returns the engine to `.idle`.
    public mutating func handleMouseUp(
        at point: CGPoint,
        binding: GestureBinding
    ) -> GestureOutcome {
        let currentPhase = phase
        let crossed = didCrossDeadzone
        let wheelConsumed = wheelComboConsumedHold
        reset()

        guard binding.isEnabled else {
            return .none
        }

        switch currentPhase {
        case .idle:
            return .none

        case .pending(_, let buttonNumber):
            guard binding.buttonNumber == buttonNumber else {
                return .none
            }
            if wheelConsumed || crossed {
                return .none
            }
            return .replayOriginalClick(buttonNumber: buttonNumber)

        case .active(_, let buttonNumber, let direction):
            guard binding.buttonNumber == buttonNumber, !wheelConsumed else {
                return .none
            }
            if let action = binding.directions[direction] {
                return .fireAction(action)
            }
            return .none
        }
    }

    /// Classifies a `(dx, dy)` displacement vector in macOS CoreGraphics Y-down coordinates
    /// (`dy < 0` = `.up`, `dy > 0` = `.down`, `dx > 0` = `.right`, `dx < 0` = `.left`)
    /// into a 4-way or 8-way `GestureDirection`.
    public static func classifyDirection(
        dx: Double,
        dy: Double,
        mode: GestureSectorMode
    ) -> GestureDirection {
        guard dx.isFinite, dy.isFinite, !(dx == 0 && dy == 0) else {
            return .up
        }

        // Convert atan2(dy, dx) (where -pi/2 is Up in Y-down CG coordinates) into
        // clockwise radians from 12 o'clock normalized to [0, 2*pi).
        let twoPi = 2.0 * Double.pi
        var clockwiseFromTop = atan2(dy, dx) + (Double.pi / 2.0)
        clockwiseFromTop = clockwiseFromTop.truncatingRemainder(dividingBy: twoPi)
        if clockwiseFromTop < 0 {
            clockwiseFromTop += twoPi
        }

        switch mode {
        case .fourWay:
            let sectorWidth = Double.pi / 2.0
            let shifted = (clockwiseFromTop + (sectorWidth / 2.0)).truncatingRemainder(dividingBy: twoPi)
            let index = Int(floor(shifted / sectorWidth)) & 3
            return GestureDirection.fourWayCases[index]

        case .eightWay:
            let sectorWidth = Double.pi / 4.0
            let shifted = (clockwiseFromTop + (sectorWidth / 2.0)).truncatingRemainder(dividingBy: twoPi)
            let index = Int(floor(shifted / sectorWidth)) & 7
            return GestureDirection.eightWayCases[index]
        }
    }

    /// Instance convenience wrapper around `GestureRecognizerEngine.classifyDirection(dx:dy:mode:)`.
    public func classifyDirection(
        dx: Double,
        dy: Double,
        mode: GestureSectorMode
    ) -> GestureDirection {
        Self.classifyDirection(dx: dx, dy: dy, mode: mode)
    }
}
