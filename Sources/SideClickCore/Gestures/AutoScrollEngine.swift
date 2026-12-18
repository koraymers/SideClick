import CoreGraphics
import Foundation

/// 2D continuous scroll velocity vector (points per second) computed by `AutoScrollEngine`.
/// Uses macOS CoreGraphics Y-down screen polarity:
/// - `velocityY > 0` when cursor is below the anchor (scroll downward)
/// - `velocityY < 0` when cursor is above the anchor (scroll upward)
/// - `velocityX > 0` when cursor is right of the anchor
/// - `velocityX < 0` when cursor is left of the anchor
public struct AutoScrollVelocity: Equatable, Sendable {
    public let velocityX: Double
    public let velocityY: Double

    public static let zero = AutoScrollVelocity(velocityX: 0, velocityY: 0)

    public init(velocityX: Double, velocityY: Double) {
        self.velocityX = velocityX.isFinite ? velocityX : 0
        self.velocityY = velocityY.isFinite ? velocityY : 0
    }

    public var magnitude: Double {
        hypot(velocityX, velocityY)
    }

    public var isZero: Bool {
        velocityX == 0 && velocityY == 0
    }
}

/// Real-time phase of the Windows-style middle-click Auto-Scroll state machine.
public enum AutoScrollPhase: Equatable, Sendable {
    case inactive
    case pendingTap(anchor: CGPoint, pressTime: TimeInterval, buttonNumber: Int)
    case scrolling(anchor: CGPoint, buttonNumber: Int)
    case handedOffToGesture
}

/// Result of resolving an input event through `AutoScrollEngine` with Gesture conflict splitting.
public enum AutoScrollGestureSplitResult: Equatable, Sendable {
    case none
    case activateAutoScroll(anchor: CGPoint)
    case deactivateAutoScroll
    case handOffToGesture(anchor: CGPoint, current: CGPoint, buttonNumber: Int)
    case updateScroll(velocity: AutoScrollVelocity)
}

/// Pure, zero-I/O Windows-style Auto-Scroll engine with tap-vs-drag gesture conflict resolution (US-4.3).
/// - Short tap (`distance < deadzonePt` and `duration < 250ms`): toggles the Auto-Scroll anchor on/off.
/// - Hold + drag (`distance >= deadzonePt` when sharing a trigger button with gestures): hands off cleanly to `GestureRecognizerEngine`.
public struct AutoScrollEngine: Equatable, Sendable {
    public static let defaultTapMaxDuration: TimeInterval = 0.250
    public static let defaultDeadzonePt: Double = 16.0
    public static let defaultSensitivity: Double = 1.0
    public static let minSensitivity: Double = 0.25
    public static let maxSensitivity: Double = 3.0
    public static let maxSpeedPointsPerSecond: Double = 4_200.0

    public private(set) var phase: AutoScrollPhase

    public init(phase: AutoScrollPhase = .inactive) {
        self.phase = phase
    }

    public var isActive: Bool {
        if case .scrolling = phase {
            return true
        }
        return false
    }

    public var anchorPoint: CGPoint? {
        if case .scrolling(let anchor, _) = phase {
            return anchor
        }
        return nil
    }

    /// Resets the auto-scroll engine to `.inactive`.
    public mutating func reset() {
        phase = .inactive
    }

    /// Cancels an active auto-scroll session (e.g., on Escape key or app switch).
    public mutating func cancel() -> AutoScrollGestureSplitResult {
        let wasScrolling = isActive
        phase = .inactive
        return wasScrolling ? .deactivateAutoScroll : .none
    }

    /// Handles a mouse button press.
    /// If Auto-Scroll is already active, any button press deactivates it immediately.
    /// Otherwise, if enabled and matching `targetButtonNumber`, enters `.pendingTap`.
    public mutating func handleButtonDown(
        buttonNumber: Int,
        at point: CGPoint,
        timestamp: TimeInterval,
        enabled: Bool,
        targetButtonNumber: Int
    ) -> AutoScrollGestureSplitResult {
        if case .scrolling = phase {
            phase = .inactive
            return .deactivateAutoScroll
        }

        guard enabled,
              buttonNumber == targetButtonNumber,
              point.x.isFinite,
              point.y.isFinite,
              timestamp.isFinite else {
            return .none
        }

        phase = .pendingTap(anchor: point, pressTime: timestamp, buttonNumber: buttonNumber)
        return .none
    }

    /// Handles pointer drag while the trigger button is held.
    /// Once movement reaches `deadzonePt`, hands off cleanly to `GestureRecognizerEngine`
    /// when gestures share the same trigger button.
    public mutating func handleMouseDragged(
        to point: CGPoint,
        deadzonePt: Double = GestureBinding.defaultDeadzonePt,
        gesturesShareButton: Bool = true
    ) -> AutoScrollGestureSplitResult {
        guard point.x.isFinite, point.y.isFinite else {
            return .none
        }

        switch phase {
        case .pendingTap(let anchor, _, let buttonNumber):
            let safeDeadzone = max(1.0, deadzonePt.isFinite ? deadzonePt : GestureBinding.defaultDeadzonePt)
            let distance = hypot(Double(point.x - anchor.x), Double(point.y - anchor.y))
            guard distance >= safeDeadzone else {
                return .none
            }

            if gesturesShareButton {
                phase = .handedOffToGesture
                return .handOffToGesture(anchor: anchor, current: point, buttonNumber: buttonNumber)
            } else {
                phase = .scrolling(anchor: anchor, buttonNumber: buttonNumber)
                return .activateAutoScroll(anchor: anchor)
            }

        case .scrolling, .inactive, .handedOffToGesture:
            return .none
        }
    }

    /// Handles release of the trigger button.
    /// A short tap (`distance < deadzonePt` and `elapsed < tapMaxDuration`) activates Auto-Scroll at the anchor point.
    public mutating func handleButtonUp(
        at point: CGPoint,
        timestamp: TimeInterval,
        deadzonePt: Double = GestureBinding.defaultDeadzonePt,
        tapMaxDuration: TimeInterval = AutoScrollEngine.defaultTapMaxDuration
    ) -> AutoScrollGestureSplitResult {
        switch phase {
        case .pendingTap(let anchor, let pressTime, let buttonNumber):
            let safeDeadzone = max(1.0, deadzonePt.isFinite ? deadzonePt : GestureBinding.defaultDeadzonePt)
            let safeMaxDuration = max(0.01, tapMaxDuration.isFinite ? tapMaxDuration : Self.defaultTapMaxDuration)
            let distance: Double
            if point.x.isFinite && point.y.isFinite {
                distance = hypot(Double(point.x - anchor.x), Double(point.y - anchor.y))
            } else {
                distance = .infinity
            }
            let elapsed = timestamp.isFinite ? max(0.0, timestamp - pressTime) : .infinity

            if distance < safeDeadzone && elapsed < safeMaxDuration {
                phase = .scrolling(anchor: anchor, buttonNumber: buttonNumber)
                return .activateAutoScroll(anchor: anchor)
            } else {
                phase = .inactive
                return .none
            }

        case .handedOffToGesture:
            phase = .inactive
            return .none

        case .scrolling:
            // Keep scrolling until next click or cancel().
            return .none

        case .inactive:
            return .none
        }
    }

    /// Computes live scroll velocity whenever the pointer moves during an active Auto-Scroll session.
    public mutating func handleMouseMoved(
        to cursor: CGPoint,
        deadzonePt: Double = AutoScrollEngine.defaultDeadzonePt,
        sensitivity: Double = AutoScrollEngine.defaultSensitivity
    ) -> AutoScrollGestureSplitResult {
        guard case .scrolling(let anchor, _) = phase else {
            return .none
        }
        let velocity = Self.scrollVelocity(
            anchor: anchor,
            cursor: cursor,
            deadzonePt: deadzonePt,
            sensitivity: sensitivity
        )
        return .updateScroll(velocity: velocity)
    }

    /// Pure nonlinear velocity curve from `anchor` to `cursor`:
    /// - Strictly `.zero` when cursor is inside or on the boundary of `deadzonePt`.
    /// - Smooth linear + quadratic acceleration outside the deadzone for fine reading near the anchor
    ///   and rapid cruising farther away, scaled by `sensitivity` (`0.25...3.0`) and capped safely.
    public static func scrollVelocity(
        anchor: CGPoint,
        cursor: CGPoint,
        deadzonePt: Double = AutoScrollEngine.defaultDeadzonePt,
        sensitivity: Double = AutoScrollEngine.defaultSensitivity
    ) -> AutoScrollVelocity {
        guard anchor.x.isFinite, anchor.y.isFinite,
              cursor.x.isFinite, cursor.y.isFinite else {
            return .zero
        }

        let safeDeadzone = max(0.0, deadzonePt.isFinite ? deadzonePt : defaultDeadzonePt)
        let safeSensitivity = min(
            max(sensitivity.isFinite ? sensitivity : defaultSensitivity, minSensitivity),
            maxSensitivity
        )

        let dx = Double(cursor.x - anchor.x)
        let dy = Double(cursor.y - anchor.y)
        let distance = hypot(dx, dy)

        guard distance > safeDeadzone, distance > 0 else {
            return .zero
        }

        let excess = distance - safeDeadzone
        let normalized = excess / 100.0
        let rawSpeed = (excess * 2.2 + (normalized * normalized) * 320.0) * safeSensitivity
        let clampedSpeed = min(rawSpeed, maxSpeedPointsPerSecond)

        let ux = dx / distance
        let uy = dy / distance
        return AutoScrollVelocity(velocityX: ux * clampedSpeed, velocityY: uy * clampedSpeed)
    }

    /// Converts continuous velocity (points/sec) into a per-frame scroll step for a given tick interval `dt`.
    public static func frameDisplacement(
        velocity: AutoScrollVelocity,
        dt: TimeInterval
    ) -> CGVector {
        guard dt.isFinite, dt > 0, !velocity.isZero else {
            return .zero
        }
        let safeDt = min(dt, 0.1)
        return CGVector(dx: velocity.velocityX * safeDt, dy: velocity.velocityY * safeDt)
    }
}
