import CoreGraphics
import Foundation

/// A single directional slice displayed on the Gesture Compass HUD overlay (`US-4.2`).
///
/// `angleDegrees` uses clockwise compass bearings where:
/// - `0°` = Up (North)
/// - `90°` = Right (East)
/// - `180°` = Down (South)
/// - `270°` = Left (West)
public struct CompassDirectionSlot: Identifiable, Equatable, Sendable {
    public let id: String
    public let angleDegrees: Double
    public let label: String
    public let symbolName: String
    public let isActive: Bool

    public init(
        id: String,
        angleDegrees: Double,
        label: String,
        symbolName: String,
        isActive: Bool = false
    ) {
        self.id = id
        self.angleDegrees = angleDegrees.isFinite ? angleDegrees : 0.0
        self.label = label
        self.symbolName = symbolName
        self.isActive = isActive
    }
}

/// Self-contained value snapshot driving the Gesture Compass HUD & Overlay (`US-4.2`).
///
/// Designed with zero dependency on the gesture engine so UI, previews, and tests
/// remain cleanly decoupled. `trailPoints` is strictly bounded to `maxTrailPoints` (24)
/// to prevent unbounded memory growth during long gesture holds.
public struct CompassHUDState: Equatable, Sendable {
    /// Hard upper bound on stored motion trail samples.
    public static let maxTrailPoints: Int = 24

    public var isVisible: Bool
    public var anchorPoint: CGPoint
    public var currentPoint: CGPoint
    public var activeSlotId: String?
    public var activeActionTitle: String?
    public var slots: [CompassDirectionSlot]
    public var showMotionTrail: Bool
    public var trailPoints: [CGPoint] {
        didSet {
            if trailPoints.count > Self.maxTrailPoints {
                trailPoints = Array(trailPoints.suffix(Self.maxTrailPoints))
            }
        }
    }

    public init(
        isVisible: Bool = false,
        anchorPoint: CGPoint = .zero,
        currentPoint: CGPoint = .zero,
        activeSlotId: String? = nil,
        activeActionTitle: String? = nil,
        slots: [CompassDirectionSlot] = [],
        showMotionTrail: Bool = false,
        trailPoints: [CGPoint] = []
    ) {
        self.isVisible = isVisible
        self.anchorPoint = Self.sanitizedPoint(anchorPoint)
        self.currentPoint = Self.sanitizedPoint(currentPoint)
        self.activeSlotId = activeSlotId
        self.activeActionTitle = activeActionTitle
        self.slots = slots
        self.showMotionTrail = showMotionTrail
        self.trailPoints = Self.boundedTrail(trailPoints, maxPoints: Self.maxTrailPoints)
    }

    /// Returns a new `CompassHUDState` with `point` appended to `trailPoints`
    /// while respecting the bounded capacity (at most `maxTrailPoints`).
    public func appendingTrailPoint(
        _ point: CGPoint,
        maxPoints: Int = CompassHUDState.maxTrailPoints
    ) -> CompassHUDState {
        var copy = self
        copy.trailPoints = SideClickCore.appendedTrail(copy.trailPoints, point: point, maxPoints: maxPoints)
        return copy
    }

    /// Convenience forwarding to the pure geometry helper `clampedOverlayFrame`.
    public static func clampedOverlayFrame(
        anchor: CGPoint,
        panelSize: CGSize,
        visibleFrame: CGRect,
        margin: CGFloat = 12
    ) -> CGRect {
        SideClickCore.clampedOverlayFrame(
            anchor: anchor,
            panelSize: panelSize,
            visibleFrame: visibleFrame,
            margin: margin
        )
    }

    /// Convenience forwarding to the pure geometry helper `appendedTrail`.
    public static func appendedTrail(
        _ points: [CGPoint],
        point: CGPoint,
        maxPoints: Int = CompassHUDState.maxTrailPoints
    ) -> [CGPoint] {
        SideClickCore.appendedTrail(points, point: point, maxPoints: maxPoints)
    }

    /// Resolves the currently active slot, preferring explicit `activeSlotId` and
    /// falling back to a slot marked `isActive == true`.
    public var resolvedActiveSlot: CompassDirectionSlot? {
        if let activeSlotId,
           let match = slots.first(where: { $0.id == activeSlotId }) {
            return match
        }
        return slots.first(where: { $0.isActive })
    }

    /// Resolves the user-facing title for the active direction, if any.
    public var resolvedActiveTitle: String? {
        if let explicit = activeActionTitle?.trimmingCharacters(in: .whitespacesAndNewlines),
           !explicit.isEmpty {
            return explicit
        }
        if let slotLabel = resolvedActiveSlot?.label.trimmingCharacters(in: .whitespacesAndNewlines),
           !slotLabel.isEmpty {
            return slotLabel
        }
        return nil
    }

    private static func sanitizedPoint(_ point: CGPoint) -> CGPoint {
        CGPoint(
            x: point.x.isFinite ? point.x : 0,
            y: point.y.isFinite ? point.y : 0
        )
    }

    fileprivate static func boundedTrail(_ points: [CGPoint], maxPoints: Int) -> [CGPoint] {
        let limit = min(max(0, maxPoints), maxTrailPoints)
        guard limit > 0 else { return [] }
        let finitePoints = points.filter { $0.x.isFinite && $0.y.isFinite }
        if finitePoints.count <= limit {
            return finitePoints
        }
        return Array(finitePoints.suffix(limit))
    }
}

/// Computes a screen-safe overlay `CGRect` centered on `anchor` with size `panelSize`,
/// clamped strictly inside `visibleFrame` inset by `margin` on all four edges.
///
/// If `visibleFrame` is smaller than `panelSize + 2 * margin` along either axis,
/// the overlay is centered on that axis within `visibleFrame` to avoid inverted bounds.
public func clampedOverlayFrame(
    anchor: CGPoint,
    panelSize: CGSize,
    visibleFrame: CGRect,
    margin: CGFloat = 12
) -> CGRect {
    let safeWidth = (panelSize.width.isFinite && panelSize.width > 0) ? panelSize.width : 0
    let safeHeight = (panelSize.height.isFinite && panelSize.height > 0) ? panelSize.height : 0
    let safeMargin = (margin.isFinite && margin >= 0) ? margin : 0

    guard visibleFrame.origin.x.isFinite,
          visibleFrame.origin.y.isFinite,
          visibleFrame.size.width.isFinite,
          visibleFrame.size.height.isFinite else {
        let fallbackX = anchor.x.isFinite ? anchor.x - safeWidth / 2.0 : 0
        let fallbackY = anchor.y.isFinite ? anchor.y - safeHeight / 2.0 : 0
        return CGRect(x: fallbackX, y: fallbackY, width: safeWidth, height: safeHeight)
    }

    let normalizedVisible = visibleFrame.standardized
    let anchorX = anchor.x.isFinite ? anchor.x : normalizedVisible.midX
    let anchorY = anchor.y.isFinite ? anchor.y : normalizedVisible.midY

    let desiredX = anchorX - safeWidth / 2.0
    let desiredY = anchorY - safeHeight / 2.0

    let minX = normalizedVisible.minX + safeMargin
    let maxX = normalizedVisible.maxX - safeMargin - safeWidth
    let clampedX: CGFloat
    if minX <= maxX {
        clampedX = min(max(desiredX, minX), maxX)
    } else {
        clampedX = normalizedVisible.midX - safeWidth / 2.0
    }

    let minY = normalizedVisible.minY + safeMargin
    let maxY = normalizedVisible.maxY - safeMargin - safeHeight
    let clampedY: CGFloat
    if minY <= maxY {
        clampedY = min(max(desiredY, minY), maxY)
    } else {
        clampedY = normalizedVisible.midY - safeHeight / 2.0
    }

    return CGRect(x: clampedX, y: clampedY, width: safeWidth, height: safeHeight)
}

/// Pure helper that appends `point` to a motion trail while bounding the resulting
/// array to at most `min(maxPoints, CompassHUDState.maxTrailPoints)` most-recent points.
public func appendedTrail(
    _ points: [CGPoint],
    point: CGPoint,
    maxPoints: Int = CompassHUDState.maxTrailPoints
) -> [CGPoint] {
    let limit = min(max(0, maxPoints), CompassHUDState.maxTrailPoints)
    guard limit > 0 else { return [] }

    var result = points.filter { $0.x.isFinite && $0.y.isFinite }
    if point.x.isFinite && point.y.isFinite {
        result.append(point)
    }

    if result.count > limit {
        return Array(result.suffix(limit))
    }
    return result
}
