import CoreGraphics
import Foundation

// MARK: - US-4.4: Drag-to-Scroll (360° Button + Drag Inertial Scrolling)

/// Per-event or per-frame 2D scroll output emitted by `DragScrollEngine`.
public struct DragScrollOutput: Equatable, Sendable {
    public let scrollX: Double
    public let scrollY: Double

    public static let zero = DragScrollOutput(scrollX: 0, scrollY: 0)

    public init(scrollX: Double, scrollY: Double) {
        self.scrollX = scrollX.isFinite ? scrollX : 0
        self.scrollY = scrollY.isFinite ? scrollY : 0
    }

    public var magnitude: Double {
        hypot(scrollX, scrollY)
    }

    public var isZero: Bool {
        scrollX == 0 && scrollY == 0
    }
}

/// Pure, zero-I/O 360° button+drag inertial scroll converter normalized across 60–120 Hz displays (US-4.4).
public struct DragScrollEngine: Equatable, Sendable {
    public static let referenceRefreshRateHz: Double = 60.0
    public static let minRefreshRateHz: Double = 60.0
    public static let maxRefreshRateHz: Double = 120.0
    public static let defaultMultiplier: Double = 1.0
    public static let minMultiplier: Double = 0.1
    public static let maxMultiplier: Double = 5.0
    public static let defaultFrictionPer60HzFrame: Double = 0.92
    public static let stopEpsilon: Double = 0.05

    public private(set) var velocityX: Double
    public private(set) var velocityY: Double
    public private(set) var isDragging: Bool

    public init(
        velocityX: Double = 0,
        velocityY: Double = 0,
        isDragging: Bool = false
    ) {
        self.velocityX = velocityX.isFinite ? velocityX : 0
        self.velocityY = velocityY.isFinite ? velocityY : 0
        self.isDragging = isDragging
    }

    /// Indicates whether remaining inertial velocity is still above the stopping threshold.
    public var hasMomentum: Bool {
        hypot(velocityX, velocityY) >= Self.stopEpsilon
    }

    /// Begins a new button+drag session, clearing any residual momentum.
    public mutating func beginDrag() {
        isDragging = true
        velocityX = 0
        velocityY = 0
    }

    /// Ends the active drag while keeping accumulated velocity for inertial coasting.
    public mutating func endDrag() {
        isDragging = false
    }

    /// Resets drag state and zeroes all inertial velocity immediately.
    public mutating func reset() {
        isDragging = false
        velocityX = 0
        velocityY = 0
    }

    /// Converts a raw pointer movement `(dx, dy)` while dragging into 360° scroll output
    /// and updates the inertial velocity vector.
    /// - Parameters:
    ///   - dx: Horizontal pointer displacement in points.
    ///   - dy: Vertical pointer displacement in points.
    ///   - invert: When `true`, flips scroll direction (grab-and-pan feel).
    ///   - multiplier: Speed scale clamped to `0.1...5.0`.
    public mutating func step(
        dx: Double,
        dy: Double,
        invert: Bool = false,
        multiplier: Double = DragScrollEngine.defaultMultiplier
    ) -> DragScrollOutput {
        guard dx.isFinite, dy.isFinite else {
            return .zero
        }

        let safeMultiplier = min(
            max(multiplier.isFinite ? multiplier : Self.defaultMultiplier, Self.minMultiplier),
            Self.maxMultiplier
        )
        let sign = invert ? -1.0 : 1.0
        let outX = dx * safeMultiplier * sign
        let outY = dy * safeMultiplier * sign

        isDragging = true
        if velocityX == 0 && velocityY == 0 {
            velocityX = outX
            velocityY = outY
        } else {
            // Light exponential smoothing dampens single-sample jitter while preserving 360° heading.
            velocityX = (velocityX * 0.35) + (outX * 0.65)
            velocityY = (velocityY * 0.35) + (outY * 0.65)
        }

        return DragScrollOutput(scrollX: outX, scrollY: outY)
    }

    /// Advances inertial coasting by one display frame, normalized for 60–120 Hz ProMotion panels
    /// so decay rate and total glide distance per second remain invariant across refresh rates.
    public mutating func decayStep(
        refreshRateHz: Double = 120.0,
        frictionPer60HzFrame: Double = DragScrollEngine.defaultFrictionPer60HzFrame
    ) -> DragScrollOutput {
        guard hasMomentum else {
            velocityX = 0
            velocityY = 0
            return .zero
        }

        let clampedHz = Self.clampRefreshRateHz(refreshRateHz)
        let clampedFriction = min(
            max(frictionPer60HzFrame.isFinite ? frictionPer60HzFrame : Self.defaultFrictionPer60HzFrame, 0.5),
            0.99
        )

        // Frame scale relative to 60 Hz baseline (1.0 at 60 Hz, 0.5 at 120 Hz).
        let frameScale = Self.referenceRefreshRateHz / clampedHz
        let emitX = velocityX * frameScale
        let emitY = velocityY * frameScale

        // Time-invariant exponential decay: (friction^0.5)^2 == friction.
        let decayFactor = pow(clampedFriction, frameScale)
        velocityX *= decayFactor
        velocityY *= decayFactor

        if hypot(velocityX, velocityY) < Self.stopEpsilon {
            velocityX = 0
            velocityY = 0
        }

        return DragScrollOutput(scrollX: emitX, scrollY: emitY)
    }

    /// Convenience overload accepting a frame interval `dt` in seconds (clamped to 60–120 Hz).
    public mutating func decayStep(
        dt: TimeInterval,
        frictionPer60HzFrame: Double = DragScrollEngine.defaultFrictionPer60HzFrame
    ) -> DragScrollOutput {
        guard dt.isFinite, dt > 0 else {
            return .zero
        }
        return decayStep(refreshRateHz: 1.0 / dt, frictionPer60HzFrame: frictionPer60HzFrame)
    }

    /// Clamps a display refresh rate to the supported `60...120` Hz range.
    public static func clampRefreshRateHz(_ hz: Double) -> Double {
        guard hz.isFinite else { return maxRefreshRateHz }
        return min(max(hz, minRefreshRateHz), maxRefreshRateHz)
    }
}

// MARK: - US-4.5: Optional Smooth Spaces Transition Planner

/// Horizontal Space switching direction.
public enum SpaceSwitchDirection: String, CaseIterable, Codable, Equatable, Sendable {
    case left
    case right

    /// Discrete keyboard/system shortcut fallback action for this Space direction.
    public var fallbackAction: ShortcutAction {
        switch self {
        case .left:
            return .systemAction(.spaceLeft)
        case .right:
            return .systemAction(.spaceRight)
        }
    }
}

/// Output produced by `SmoothSpacesPlanner` for horizontal Space gestures.
public enum SmoothSpaceTransitionStep: Equatable, Sendable {
    /// Continuous normalized swipe progress when smooth Spaces transitions are enabled
    /// and macOS Accessibility Reduce Motion is OFF.
    case smoothSwipe(progress: Double)
    /// Instant discrete fallback action when smooth Spaces is OFF or Reduce Motion is ON.
    case discreteFallback(action: ShortcutAction)
}

/// Pure, accessibility-aware planner for optional smooth Spaces transitions (US-4.5).
/// Always falls back cleanly to discrete `.spaceLeft` / `.spaceRight` when disabled
/// or when macOS Accessibility Reduce Motion (`reduceMotionEnabled == true`) is active.
public enum SmoothSpacesPlanner: Sendable {
    public static let defaultFullSwipeDistancePt: Double = 180.0
    public static let defaultCommitThreshold: Double = 0.35

    /// Plans a Space transition step from a horizontal drag displacement `dx` in points.
    /// Negative `dx` targets the left Space; positive `dx` targets the right Space.
    public static func plan(
        dx: Double,
        fullSwipeDistancePt: Double = defaultFullSwipeDistancePt,
        isEnabled: Bool,
        reduceMotionEnabled: Bool
    ) -> SmoothSpaceTransitionStep {
        let safeDx = dx.isFinite ? dx : 0.0
        let direction: SpaceSwitchDirection = safeDx < 0 ? .left : .right

        guard isEnabled, !reduceMotionEnabled else {
            return .discreteFallback(action: direction.fallbackAction)
        }

        let safeSpan = max(1.0, fullSwipeDistancePt.isFinite ? fullSwipeDistancePt : defaultFullSwipeDistancePt)
        let progress = min(max(safeDx / safeSpan, -1.0), 1.0)
        return .smoothSwipe(progress: progress)
    }

    /// Plans a Space transition step for an explicit `direction` and normalized `progress` (`0...1`).
    public static func plan(
        direction: SpaceSwitchDirection,
        progress: Double,
        isEnabled: Bool,
        reduceMotionEnabled: Bool
    ) -> SmoothSpaceTransitionStep {
        guard isEnabled, !reduceMotionEnabled else {
            return .discreteFallback(action: direction.fallbackAction)
        }

        let safeProgress = progress.isFinite ? min(max(progress, 0.0), 1.0) : 0.0
        return .smoothSwipe(progress: safeProgress)
    }

    /// Returns whether a smooth swipe has traveled far enough to commit to the adjacent Space on release.
    public static func shouldCommitTransition(
        progress: Double,
        commitThreshold: Double = defaultCommitThreshold
    ) -> Bool {
        guard progress.isFinite else { return false }
        let safeThreshold = min(max(commitThreshold.isFinite ? commitThreshold : defaultCommitThreshold, 0.05), 0.95)
        return abs(progress) >= safeThreshold
    }
}
