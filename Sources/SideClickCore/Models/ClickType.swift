import Foundation

/// Supported click gesture types for a single remappable mouse button (`US-3.6`).
public enum MouseClickType: String, CaseIterable, Codable, Identifiable, Equatable, Sendable {
    case singleClick
    case doubleClick
    case hold

    public var id: String { rawValue }

    public var displayTitle: String {
        localizedTitle(language: AppLanguage.current)
    }

    public func localizedTitle(language: AppLanguage) -> String {
        switch self {
        case .singleClick:
            return ActionsStrings.text(.singleClick, language: language)
        case .doubleClick:
            return ActionsStrings.text(.doubleClick, language: language)
        case .hold:
            return ActionsStrings.text(.hold, language: language)
        }
    }

    public func localizedDescription(language: AppLanguage) -> String {
        switch self {
        case .singleClick:
            return ActionsStrings.text(.singleClickDescription, language: language)
        case .doubleClick:
            return ActionsStrings.text(.doubleClickDescription, language: language)
        case .hold:
            return ActionsStrings.text(.holdDescription, language: language)
        }
    }

    public var sfSymbolName: String {
        switch self {
        case .singleClick:
            return "cursorarrow.click"
        case .doubleClick:
            return "cursorarrow.click.2"
        case .hold:
            return "hand.tap"
        }
    }
}

/// Per-button action slots supporting Single Click, Double Click, and Hold (`US-3.6`).
/// Double Click and Hold are OFF (`nil`) by default so Single Click fires with zero added latency.
public struct ButtonClickSlots: Codable, Equatable, Sendable {
    public static let defaultHoldThresholdMs: Int = 400
    public static let holdThresholdRange: ClosedRange<Int> = 200...1200

    public static let defaultDoubleClickWindowMs: Int = 280
    public static let doubleClickWindowRange: ClosedRange<Int> = 150...500

    public var singleClick: ShortcutAction?
    public var doubleClick: ShortcutAction?
    public var hold: ShortcutAction?
    public var holdThresholdMs: Int
    public var doubleClickWindowMs: Int

    public init(
        singleClick: ShortcutAction? = nil,
        doubleClick: ShortcutAction? = nil,
        hold: ShortcutAction? = nil,
        holdThresholdMs: Int = ButtonClickSlots.defaultHoldThresholdMs,
        doubleClickWindowMs: Int = ButtonClickSlots.defaultDoubleClickWindowMs
    ) {
        self.singleClick = singleClick
        self.doubleClick = doubleClick
        self.hold = hold
        self.holdThresholdMs = Self.clampHoldThresholdMs(holdThresholdMs)
        self.doubleClickWindowMs = Self.clampDoubleClickWindowMs(doubleClickWindowMs)
    }

    private enum CodingKeys: String, CodingKey {
        case singleClick
        case doubleClick
        case hold
        case holdThresholdMs
        case doubleClickWindowMs
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.singleClick = try container.decodeIfPresent(ShortcutAction.self, forKey: .singleClick)
        self.doubleClick = try container.decodeIfPresent(ShortcutAction.self, forKey: .doubleClick)
        self.hold = try container.decodeIfPresent(ShortcutAction.self, forKey: .hold)
        let rawHold = try container.decodeIfPresent(Int.self, forKey: .holdThresholdMs) ?? Self.defaultHoldThresholdMs
        let rawWindow = try container.decodeIfPresent(Int.self, forKey: .doubleClickWindowMs) ?? Self.defaultDoubleClickWindowMs
        self.holdThresholdMs = Self.clampHoldThresholdMs(rawHold)
        self.doubleClickWindowMs = Self.clampDoubleClickWindowMs(rawWindow)
    }

    public var hasDoubleClickBinding: Bool {
        guard let doubleClick else { return false }
        return doubleClick != .disabled
    }

    public var hasHoldBinding: Bool {
        guard let hold else { return false }
        return hold != .disabled
    }

    public func sanitized() -> ButtonClickSlots {
        ButtonClickSlots(
            singleClick: singleClick,
            doubleClick: doubleClick,
            hold: hold,
            holdThresholdMs: holdThresholdMs,
            doubleClickWindowMs: doubleClickWindowMs
        )
    }

    public static func clampHoldThresholdMs(_ value: Int) -> Int {
        min(max(value, holdThresholdRange.lowerBound), holdThresholdRange.upperBound)
    }

    public static func clampDoubleClickWindowMs(_ value: Int) -> Int {
        min(max(value, doubleClickWindowRange.lowerBound), doubleClickWindowRange.upperBound)
    }
}

/// Deterministic output produced by `ClickTypeRecognizer` on mouse down, mouse up, or timer check.
public enum ClickRecognitionOutcome: Equatable, Sendable {
    case none
    case pendingHoldOrDouble
    case fire(MouseClickType, ShortcutAction)
}

/// Pure, allocation-free, real-time safe state machine for disambiguating Single Click,
/// Double Click, and Hold using monotonic millisecond timestamps (`US-3.6`).
///
/// Key latency guarantee:
/// When both `doubleClick` and `hold` are empty (or `.disabled`), `handleMouseDown`
/// fires `.singleClick` immediately with **zero** added delay and never enters a wait window.
public struct ClickTypeRecognizer: Sendable {
    private enum State: Equatable, Sendable {
        case idle
        case immediateSingleFired
        case pressingFirst(downTimestampMs: Int64)
        case awaitingSecondTap(deadlineMs: Int64)
        case holdFired
        case doubleClickFired
    }

    public private(set) var slots: ButtonClickSlots
    private var state: State = .idle

    public init(slots: ButtonClickSlots) {
        self.slots = slots.sanitized()
    }

    public mutating func updateSlots(_ newSlots: ButtonClickSlots) {
        self.slots = newSlots.sanitized()
        self.state = .idle
    }

    public mutating func reset() {
        self.state = .idle
    }

    public var isPending: Bool {
        switch state {
        case .pressingFirst, .awaitingSecondTap:
            return true
        case .idle, .immediateSingleFired, .holdFired, .doubleClickFired:
            return false
        }
    }

    /// Next monotonic timestamp (in milliseconds) when `checkTimeouts(nowMs:)` should be evaluated,
    /// or `nil` when no pending timer is needed.
    public var nextDeadlineMs: Int64? {
        switch state {
        case .pressingFirst(let downTimestampMs):
            guard slots.hasHoldBinding else { return nil }
            return downTimestampMs + Int64(ButtonClickSlots.clampHoldThresholdMs(slots.holdThresholdMs))
        case .awaitingSecondTap(let deadlineMs):
            return deadlineMs
        case .idle, .immediateSingleFired, .holdFired, .doubleClickFired:
            return nil
        }
    }

    public mutating func handleMouseDown(timestampMs: Int64) -> ClickRecognitionOutcome {
        let hasDouble = slots.hasDoubleClickBinding
        let hasHold = slots.hasHoldBinding

        // Fast path (US-3.6 zero-delay guarantee): when neither Double Click nor Hold is bound,
        // Single Click fires immediately on mouse down with zero added latency.
        if !hasDouble && !hasHold {
            state = .immediateSingleFired
            if let action = slots.singleClick {
                return .fire(.singleClick, action)
            }
            return .none
        }

        switch state {
        case .awaitingSecondTap(let deadlineMs):
            if timestampMs <= deadlineMs, hasDouble, let doubleAction = slots.doubleClick {
                state = .doubleClickFired
                return .fire(.doubleClick, doubleAction)
            }
            // Window already elapsed before timeout check: start a fresh press cleanly.
            state = .pressingFirst(downTimestampMs: timestampMs)
            return .pendingHoldOrDouble

        case .idle, .immediateSingleFired, .holdFired, .doubleClickFired, .pressingFirst:
            state = .pressingFirst(downTimestampMs: timestampMs)
            return .pendingHoldOrDouble
        }
    }

    public mutating func handleMouseUp(timestampMs: Int64) -> ClickRecognitionOutcome {
        switch state {
        case .immediateSingleFired, .holdFired, .doubleClickFired:
            state = .idle
            return .none

        case .idle, .awaitingSecondTap:
            return .none

        case .pressingFirst(let downTimestampMs):
            let elapsedMs = max(0, timestampMs - downTimestampMs)
            let holdThreshold = Int64(ButtonClickSlots.clampHoldThresholdMs(slots.holdThresholdMs))

            // If a hold binding is active and the release occurred at/after the threshold
            // (even if checkTimeouts wasn't called in between), fire Hold cleanly.
            if slots.hasHoldBinding, elapsedMs >= holdThreshold, let holdAction = slots.hold {
                state = .idle
                return .fire(.hold, holdAction)
            }

            // Short release: if Double Click is bound, wait for potential second tap.
            if slots.hasDoubleClickBinding {
                let windowMs = Int64(ButtonClickSlots.clampDoubleClickWindowMs(slots.doubleClickWindowMs))
                state = .awaitingSecondTap(deadlineMs: timestampMs + windowMs)
                return .pendingHoldOrDouble
            }

            // Double Click is empty -> fire Single Click immediately on release with zero extra wait.
            state = .idle
            if let singleAction = slots.singleClick {
                return .fire(.singleClick, singleAction)
            }
            return .none
        }
    }

    public mutating func checkTimeouts(nowMs: Int64) -> ClickRecognitionOutcome {
        switch state {
        case .pressingFirst(let downTimestampMs):
            guard slots.hasHoldBinding, let holdAction = slots.hold else {
                return .none
            }
            let elapsedMs = max(0, nowMs - downTimestampMs)
            let holdThreshold = Int64(ButtonClickSlots.clampHoldThresholdMs(slots.holdThresholdMs))
            if elapsedMs >= holdThreshold {
                state = .holdFired
                return .fire(.hold, holdAction)
            }
            return .none

        case .awaitingSecondTap(let deadlineMs):
            guard nowMs >= deadlineMs else {
                return .none
            }
            state = .idle
            if let singleAction = slots.singleClick {
                return .fire(.singleClick, singleAction)
            }
            return .none

        case .idle, .immediateSingleFired, .holdFired, .doubleClickFired:
            return .none
        }
    }
}
