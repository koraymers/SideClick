import CoreGraphics
import Foundation

/// Input snapshot describing the target window and visible screen in **AppKit coordinates** (bottom-left origin).
public struct WindowPlacementContext: Sendable {
    public var currentFrame: CGRect
    public var visibleFrame: CGRect
    public var isPortraitDisplay: Bool
    public var lastAction: WindowManagerAction?
    public var repeatIndex: Int
    public var restoreFrame: CGRect?
    public var isStageManagerEnabled: Bool
    public var stageManagerSide: TodoSide
    public var isTodoWindow: Bool

    public init(
        currentFrame: CGRect,
        visibleFrame: CGRect,
        isPortraitDisplay: Bool = false,
        lastAction: WindowManagerAction? = nil,
        repeatIndex: Int = 0,
        restoreFrame: CGRect? = nil,
        isStageManagerEnabled: Bool = false,
        stageManagerSide: TodoSide = .left,
        isTodoWindow: Bool = false
    ) {
        self.currentFrame = currentFrame
        self.visibleFrame = visibleFrame
        self.isPortraitDisplay = isPortraitDisplay
        self.lastAction = lastAction
        self.repeatIndex = repeatIndex
        self.restoreFrame = restoreFrame
        self.isStageManagerEnabled = isStageManagerEnabled
        self.stageManagerSide = stageManagerSide
        self.isTodoWindow = isTodoWindow
    }
}

/// Pure result returned by `WindowGeometryEngine`.
public struct WindowPlacementResult: Equatable, Sendable {
    public var targetFrame: CGRect
    public var resultingAction: WindowManagerAction
    public var nextRepeatIndex: Int
    public var requestsNextDisplay: Bool
    public var requestsPreviousDisplay: Bool
    public var targetDisplayIndex: Int?
    public var shouldRestore: Bool

    public init(
        targetFrame: CGRect,
        resultingAction: WindowManagerAction,
        nextRepeatIndex: Int = 0,
        requestsNextDisplay: Bool = false,
        requestsPreviousDisplay: Bool = false,
        targetDisplayIndex: Int? = nil,
        shouldRestore: Bool = false
    ) {
        self.targetFrame = targetFrame
        self.resultingAction = resultingAction
        self.nextRepeatIndex = nextRepeatIndex
        self.requestsNextDisplay = requestsNextDisplay
        self.requestsPreviousDisplay = requestsPreviousDisplay
        self.targetDisplayIndex = targetDisplayIndex
        self.shouldRestore = shouldRestore
    }
}

/// Clean-room geometry calculations for all window actions (AppKit bottom-left origin coordinates).
public enum WindowGeometryEngine {
    public static let minimumWindowDimension: CGFloat = 160
    public static let almostMaximizeDefaultRatio: CGFloat = 0.9

    /// Computes effective usable screen frame after reserving optional Todo sidebar and Stage Manager strip.
    public static func effectiveVisibleFrame(
        for visibleFrame: CGRect,
        config: WindowManagerConfig,
        isStageManagerEnabled: Bool = false,
        stageManagerSide: TodoSide = .left,
        isTodoWindow: Bool = false,
        todoReservedWidth: CGFloat? = nil
    ) -> CGRect {
        var r = visibleFrame
        if isStageManagerEnabled, config.stageManagerReservePx > 0 {
            let strip = min(CGFloat(config.stageManagerReservePx), r.width * 0.35)
            if stageManagerSide == .left {
                r.origin.x += strip
                r.size.width -= strip
            } else {
                r.size.width -= strip
            }
        }
        if config.todoModeEnabled, !isTodoWindow, let reserved = todoReservedWidth, reserved > 0 {
            let clamped = min(reserved, r.width * 0.6)
            if config.todoSide == .left {
                r.origin.x += clamped
                r.size.width -= clamped
            } else {
                r.size.width -= clamped
            }
        }
        return standardizedPositive(r)
    }

    public static func todoSidebarWidth(in visibleFrame: CGRect, config: WindowManagerConfig) -> CGFloat {
        let raw: CGFloat
        if config.todoWidthUnit == .percent {
            raw = visibleFrame.width * CGFloat(config.todoWidth) / 100.0
        } else {
            raw = CGFloat(config.todoWidth)
        }
        return min(max(120, raw), visibleFrame.width * 0.6)
    }

    /// Computes target AppKit frame for an action, honoring gaps, split ratios, repeat cycles, and Todo/Stage reserves.
    public static func calculate(
        action: WindowManagerAction,
        context: WindowPlacementContext,
        config: WindowManagerConfig,
        todoReservedWidth: CGFloat? = nil,
        applyRepeatCycle: Bool = true
    ) -> WindowPlacementResult? {
        let bounds = effectiveVisibleFrame(
            for: context.visibleFrame,
            config: config,
            isStageManagerEnabled: context.isStageManagerEnabled,
            stageManagerSide: context.stageManagerSide,
            isTodoWindow: context.isTodoWindow,
            todoReservedWidth: todoReservedWidth
        )
        guard bounds.width > 10, bounds.height > 10 else { return nil }

        // Display transfer intents
        if action == .nextDisplay {
            return WindowPlacementResult(
                targetFrame: context.currentFrame,
                resultingAction: action,
                requestsNextDisplay: true
            )
        }
        if action == .previousDisplay {
            return WindowPlacementResult(
                targetFrame: context.currentFrame,
                resultingAction: action,
                requestsPreviousDisplay: true
            )
        }
        if let idx = action.displayIndex {
            return WindowPlacementResult(
                targetFrame: context.currentFrame,
                resultingAction: action,
                targetDisplayIndex: idx
            )
        }

        // Restore
        if action == .restore {
            let frame = context.restoreFrame ?? context.currentFrame
            return WindowPlacementResult(targetFrame: frame, resultingAction: .restore, shouldRestore: true)
        }

        // Repeated maximize restores previous frame when enabled
        if action == .maximize,
           applyRepeatCycle,
           config.repeatedMaximizeRestores,
           context.lastAction == .maximize,
           let restore = context.restoreFrame,
           framesApproximatelyEqual(context.currentFrame, applyGaps(to: bounds, in: bounds, config: config), tolerance: 12) {
            return WindowPlacementResult(targetFrame: restore, resultingAction: .restore, nextRepeatIndex: 0, shouldRestore: true)
        }

        let isRepeat = applyRepeatCycle && context.lastAction == action
        let nextIndex = isRepeat ? (context.repeatIndex + 1) : 0

        // Repeated execution moves across displays if configured
        if isRepeat && config.repeatMode == .acrossMonitor && action.isRepeatablePlacement {
            return WindowPlacementResult(
                targetFrame: context.currentFrame,
                resultingAction: action,
                nextRepeatIndex: nextIndex,
                requestsNextDisplay: true
            )
        }

        let hRatio = min(max(0.1, CGFloat(config.horizontalSplitRatioPercent) / 100.0), 0.9)
        let vRatio = min(max(0.1, CGFloat(config.verticalSplitRatioPercent) / 100.0), 0.9)

        // Repeat size cycling
        if applyRepeatCycle, config.repeatMode.resizes, action.isRepeatablePlacement {
            let fractions = config.cycleFractions.isEmpty ? WindowManagerConfig.defaultCycleFractions : config.cycleFractions
            if isRepeat && fractions.count > 1 && action != .maximize {
                let cycleIdx = nextIndex % fractions.count
                if config.repeatMode == .acrossAndResize && cycleIdx == 0 {
                    return WindowPlacementResult(
                        targetFrame: context.currentFrame,
                        resultingAction: action,
                        nextRepeatIndex: nextIndex,
                        requestsNextDisplay: true
                    )
                }
                let frac = fractions[cycleIdx].ratio
                let cycled = cycledFrame(
                    for: action,
                    fraction: frac,
                    in: bounds,
                    isPortrait: context.isPortraitDisplay,
                    expansion: config.cornerCycleExpansion
                )
                return WindowPlacementResult(
                    targetFrame: applyGaps(to: cycled, in: bounds, config: config),
                    resultingAction: action,
                    nextRepeatIndex: nextIndex
                )
            }
        }

        // Todo lane actions always use raw visibleFrame
        if action == .leftTodo || action == .rightTodo {
            let raw = context.visibleFrame
            let w = todoSidebarWidth(in: raw, config: config)
            let x = action == .leftTodo ? raw.minX : (raw.maxX - w)
            let rect = CGRect(x: x, y: raw.minY, width: w, height: raw.height)
            return WindowPlacementResult(
                targetFrame: applyGaps(to: rect, in: raw, config: config),
                resultingAction: action
            )
        }

        let rawTarget = baseFrame(
            for: action,
            current: context.currentFrame,
            in: bounds,
            hRatio: hRatio,
            vRatio: vRatio,
            config: config
        )
        guard let rawTarget else { return nil }

        // Size-relative actions already stay inside bounds; skip edge gap shrinking for incremental steps.
        let usesEdgeGaps = action != .larger && action != .smaller &&
            action != .largerWidth && action != .smallerWidth &&
            action != .largerHeight && action != .smallerHeight &&
            action != .moveLeft && action != .moveRight &&
            action != .moveUp && action != .moveDown
        let finalFrame = usesEdgeGaps ? applyGaps(to: rawTarget, in: bounds, config: config) : rawTarget
        return WindowPlacementResult(
            targetFrame: standardizedPositive(finalFrame),
            resultingAction: action,
            nextRepeatIndex: nextIndex
        )
    }

    /// Computes base frame (before gaps) in AppKit bottom-left coordinates.
    private static func baseFrame(
        for action: WindowManagerAction,
        current: CGRect,
        in b: CGRect,
        hRatio: CGFloat,
        vRatio: CGFloat,
        config: WindowManagerConfig
    ) -> CGRect? {
        let step = CGFloat(max(5, config.widthStepPx))
        switch action {
        // Halves
        case .leftHalf:
            let w = b.width * hRatio
            if config.halvesPreserveOtherAxisSize {
                return CGRect(x: b.minX, y: clampY(current.minY, h: current.height, in: b), width: w, height: min(current.height, b.height))
            }
            return CGRect(x: b.minX, y: b.minY, width: w, height: b.height)
        case .rightHalf:
            let w = b.width * (1.0 - hRatio)
            if config.halvesPreserveOtherAxisSize {
                return CGRect(x: b.maxX - w, y: clampY(current.minY, h: current.height, in: b), width: w, height: min(current.height, b.height))
            }
            return CGRect(x: b.maxX - w, y: b.minY, width: w, height: b.height)
        case .centerHalf:
            let w = b.width * 0.5
            return CGRect(x: b.minX + (b.width - w) * 0.5, y: b.minY, width: w, height: b.height)
        case .topHalf:
            let h = b.height * vRatio
            if config.halvesPreserveOtherAxisSize {
                return CGRect(x: clampX(current.minX, w: current.width, in: b), y: b.maxY - h, width: min(current.width, b.width), height: h)
            }
            return CGRect(x: b.minX, y: b.maxY - h, width: b.width, height: h)
        case .bottomHalf:
            let h = b.height * (1.0 - vRatio)
            if config.halvesPreserveOtherAxisSize {
                return CGRect(x: clampX(current.minX, w: current.width, in: b), y: b.minY, width: min(current.width, b.width), height: h)
            }
            return CGRect(x: b.minX, y: b.minY, width: b.width, height: h)

        // Quarters (AppKit y=maxY is top!)
        case .topLeft:
            let w = b.width * hRatio, h = b.height * vRatio
            return CGRect(x: b.minX, y: b.maxY - h, width: w, height: h)
        case .topRight:
            let w = b.width * (1.0 - hRatio), h = b.height * vRatio
            return CGRect(x: b.maxX - w, y: b.maxY - h, width: w, height: h)
        case .bottomLeft:
            let w = b.width * hRatio, h = b.height * (1.0 - vRatio)
            return CGRect(x: b.minX, y: b.minY, width: w, height: h)
        case .bottomRight:
            let w = b.width * (1.0 - hRatio), h = b.height * (1.0 - vRatio)
            return CGRect(x: b.maxX - w, y: b.minY, width: w, height: h)

        // Sizing & Center
        case .maximize:
            return b
        case .almostMaximize:
            let wr = CGFloat(config.almostMaximizeWidthPercent) / 100.0
            let hr = CGFloat(config.almostMaximizeHeightPercent) / 100.0
            let w = b.width * wr, h = b.height * hr
            return CGRect(x: b.midX - w * 0.5, y: b.midY - h * 0.5, width: w, height: h)
        case .maximizeHeight:
            return CGRect(x: clampX(current.minX, w: min(current.width, b.width), in: b), y: b.minY, width: min(current.width, b.width), height: b.height)
        case .center:
            let w = min(current.width, b.width), h = min(current.height, b.height)
            return CGRect(x: b.midX - w * 0.5, y: b.midY - h * 0.5, width: w, height: h)
        case .centerProminently:
            let w = b.width * 0.72, h = b.height * 0.80
            return CGRect(x: b.midX - w * 0.5, y: b.midY - h * 0.5, width: w, height: h)
        case .larger:
            let w = min(b.width, current.width + step * 2)
            let h = min(b.height, current.height + step * 2)
            return clampFrame(CGRect(x: current.midX - w * 0.5, y: current.midY - h * 0.5, width: w, height: h), in: b)
        case .smaller:
            let w = max(minimumWindowDimension, current.width - step * 2)
            let h = max(minimumWindowDimension, current.height - step * 2)
            return clampFrame(CGRect(x: current.midX - w * 0.5, y: current.midY - h * 0.5, width: w, height: h), in: b)

        // Width / height delta & double/halve
        case .largerWidth:
            let w = min(b.width, current.width + step)
            return clampFrame(CGRect(x: current.midX - w * 0.5, y: current.minY, width: w, height: current.height), in: b)
        case .smallerWidth:
            let w = max(minimumWindowDimension, current.width - step)
            return clampFrame(CGRect(x: current.midX - w * 0.5, y: current.minY, width: w, height: current.height), in: b)
        case .largerHeight:
            let h = min(b.height, current.height + step)
            return clampFrame(CGRect(x: current.minX, y: current.midY - h * 0.5, width: current.width, height: h), in: b)
        case .smallerHeight:
            let h = max(minimumWindowDimension, current.height - step)
            return clampFrame(CGRect(x: current.minX, y: current.midY - h * 0.5, width: current.width, height: h), in: b)
        case .doubleHeightUp:
            let h = min(b.height, current.height * 2)
            return clampFrame(CGRect(x: current.minX, y: current.minY, width: current.width, height: h), in: b)
        case .doubleHeightDown:
            let h = min(b.height, current.height * 2)
            return clampFrame(CGRect(x: current.minX, y: current.maxY - h, width: current.width, height: h), in: b)
        case .doubleWidthLeft:
            let w = min(b.width, current.width * 2)
            return clampFrame(CGRect(x: current.maxX - w, y: current.minY, width: w, height: current.height), in: b)
        case .doubleWidthRight:
            let w = min(b.width, current.width * 2)
            return clampFrame(CGRect(x: current.minX, y: current.minY, width: w, height: current.height), in: b)
        case .halveHeightUp:
            let h = max(minimumWindowDimension, current.height * 0.5)
            return CGRect(x: current.minX, y: current.maxY - h, width: current.width, height: h)
        case .halveHeightDown:
            let h = max(minimumWindowDimension, current.height * 0.5)
            return CGRect(x: current.minX, y: current.minY, width: current.width, height: h)
        case .halveWidthLeft:
            let w = max(minimumWindowDimension, current.width * 0.5)
            return CGRect(x: current.minX, y: current.minY, width: w, height: current.height)
        case .halveWidthRight:
            let w = max(minimumWindowDimension, current.width * 0.5)
            return CGRect(x: current.maxX - w, y: current.minY, width: w, height: current.height)

        // Directional move
        case .moveLeft:
            return clampFrame(current.offsetBy(dx: -step, dy: 0), in: b)
        case .moveRight:
            return clampFrame(current.offsetBy(dx: step, dy: 0), in: b)
        case .moveUp:
            return clampFrame(current.offsetBy(dx: 0, dy: step), in: b)
        case .moveDown:
            return clampFrame(current.offsetBy(dx: 0, dy: -step), in: b)

        // Thirds
        case .firstThird: return gridRect(col: 0, row: 0, cols: 3, rows: 1, in: b)
        case .centerThird: return gridRect(col: 1, row: 0, cols: 3, rows: 1, in: b)
        case .lastThird: return gridRect(col: 2, row: 0, cols: 3, rows: 1, in: b)
        case .firstTwoThirds: return CGRect(x: b.minX, y: b.minY, width: b.width * 2.0 / 3.0, height: b.height)
        case .centerTwoThirds: return CGRect(x: b.minX + b.width / 6.0, y: b.minY, width: b.width * 2.0 / 3.0, height: b.height)
        case .lastTwoThirds: return CGRect(x: b.minX + b.width / 3.0, y: b.minY, width: b.width * 2.0 / 3.0, height: b.height)

        // Fourths
        case .firstFourth: return gridRect(col: 0, row: 0, cols: 4, rows: 1, in: b)
        case .secondFourth: return gridRect(col: 1, row: 0, cols: 4, rows: 1, in: b)
        case .thirdFourth: return gridRect(col: 2, row: 0, cols: 4, rows: 1, in: b)
        case .lastFourth: return gridRect(col: 3, row: 0, cols: 4, rows: 1, in: b)
        case .firstThreeFourths: return CGRect(x: b.minX, y: b.minY, width: b.width * 0.75, height: b.height)
        case .centerThreeFourths: return CGRect(x: b.minX + b.width * 0.125, y: b.minY, width: b.width * 0.75, height: b.height)
        case .lastThreeFourths: return CGRect(x: b.minX + b.width * 0.25, y: b.minY, width: b.width * 0.75, height: b.height)

        // Sixths (3x2)
        case .topLeftSixth: return gridRect(col: 0, row: 0, cols: 3, rows: 2, in: b)
        case .topCenterSixth: return gridRect(col: 1, row: 0, cols: 3, rows: 2, in: b)
        case .topRightSixth: return gridRect(col: 2, row: 0, cols: 3, rows: 2, in: b)
        case .bottomLeftSixth: return gridRect(col: 0, row: 1, cols: 3, rows: 2, in: b)
        case .bottomCenterSixth: return gridRect(col: 1, row: 1, cols: 3, rows: 2, in: b)
        case .bottomRightSixth: return gridRect(col: 2, row: 1, cols: 3, rows: 2, in: b)

        // Vertical thirds & third corners
        case .topVerticalThird: return gridRect(col: 0, row: 0, cols: 1, rows: 3, in: b)
        case .middleVerticalThird: return gridRect(col: 0, row: 1, cols: 1, rows: 3, in: b)
        case .bottomVerticalThird: return gridRect(col: 0, row: 2, cols: 1, rows: 3, in: b)
        case .topVerticalTwoThirds: return CGRect(x: b.minX, y: b.minY + b.height / 3.0, width: b.width, height: b.height * 2.0 / 3.0)
        case .bottomVerticalTwoThirds: return CGRect(x: b.minX, y: b.minY, width: b.width, height: b.height * 2.0 / 3.0)
        case .topLeftThird: return gridRect(col: 0, row: 0, cols: 3, rows: 2, in: b)
        case .topRightThird: return gridRect(col: 2, row: 0, cols: 3, rows: 2, in: b)
        case .bottomLeftThird: return gridRect(col: 0, row: 1, cols: 3, rows: 2, in: b)
        case .bottomRightThird: return gridRect(col: 2, row: 1, cols: 3, rows: 2, in: b)

        // Vertical sixths
        case .firstVerticalSixth: return gridRect(col: 0, row: 0, cols: 1, rows: 6, in: b)
        case .secondVerticalSixth: return gridRect(col: 0, row: 1, cols: 1, rows: 6, in: b)
        case .thirdVerticalSixth: return gridRect(col: 0, row: 2, cols: 1, rows: 6, in: b)
        case .fourthVerticalSixth: return gridRect(col: 0, row: 3, cols: 1, rows: 6, in: b)
        case .fifthVerticalSixth: return gridRect(col: 0, row: 4, cols: 1, rows: 6, in: b)
        case .lastVerticalSixth: return gridRect(col: 0, row: 5, cols: 1, rows: 6, in: b)

        // Eighths (4x2 & vertical)
        case .topLeftEighth: return gridRect(col: 0, row: 0, cols: 4, rows: 2, in: b)
        case .topCenterLeftEighth: return gridRect(col: 1, row: 0, cols: 4, rows: 2, in: b)
        case .topCenterRightEighth: return gridRect(col: 2, row: 0, cols: 4, rows: 2, in: b)
        case .topRightEighth: return gridRect(col: 3, row: 0, cols: 4, rows: 2, in: b)
        case .bottomLeftEighth: return gridRect(col: 0, row: 1, cols: 4, rows: 2, in: b)
        case .bottomCenterLeftEighth: return gridRect(col: 1, row: 1, cols: 4, rows: 2, in: b)
        case .bottomCenterRightEighth: return gridRect(col: 2, row: 1, cols: 4, rows: 2, in: b)
        case .bottomRightEighth: return gridRect(col: 3, row: 1, cols: 4, rows: 2, in: b)
        case .firstVerticalEighth: return gridRect(col: 0, row: 0, cols: 1, rows: 8, in: b)
        case .secondVerticalEighth: return gridRect(col: 0, row: 1, cols: 1, rows: 8, in: b)
        case .thirdVerticalEighth: return gridRect(col: 0, row: 2, cols: 1, rows: 8, in: b)
        case .fourthVerticalEighth: return gridRect(col: 0, row: 3, cols: 1, rows: 8, in: b)
        case .fifthVerticalEighth: return gridRect(col: 0, row: 4, cols: 1, rows: 8, in: b)
        case .sixthVerticalEighth: return gridRect(col: 0, row: 5, cols: 1, rows: 8, in: b)
        case .seventhVerticalEighth: return gridRect(col: 0, row: 6, cols: 1, rows: 8, in: b)
        case .lastVerticalEighth: return gridRect(col: 0, row: 7, cols: 1, rows: 8, in: b)

        // Ninths (3x3)
        case .topLeftNinth: return gridRect(col: 0, row: 0, cols: 3, rows: 3, in: b)
        case .topCenterNinth: return gridRect(col: 1, row: 0, cols: 3, rows: 3, in: b)
        case .topRightNinth: return gridRect(col: 2, row: 0, cols: 3, rows: 3, in: b)
        case .middleLeftNinth: return gridRect(col: 0, row: 1, cols: 3, rows: 3, in: b)
        case .middleCenterNinth: return gridRect(col: 1, row: 1, cols: 3, rows: 3, in: b)
        case .middleRightNinth: return gridRect(col: 2, row: 1, cols: 3, rows: 3, in: b)
        case .bottomLeftNinth: return gridRect(col: 0, row: 2, cols: 3, rows: 3, in: b)
        case .bottomCenterNinth: return gridRect(col: 1, row: 2, cols: 3, rows: 3, in: b)
        case .bottomRightNinth: return gridRect(col: 2, row: 2, cols: 3, rows: 3, in: b)

        // Twelfths (4x3)
        case .topLeftTwelfth: return gridRect(col: 0, row: 0, cols: 4, rows: 3, in: b)
        case .topCenterLeftTwelfth: return gridRect(col: 1, row: 0, cols: 4, rows: 3, in: b)
        case .topCenterRightTwelfth: return gridRect(col: 2, row: 0, cols: 4, rows: 3, in: b)
        case .topRightTwelfth: return gridRect(col: 3, row: 0, cols: 4, rows: 3, in: b)
        case .middleLeftTwelfth: return gridRect(col: 0, row: 1, cols: 4, rows: 3, in: b)
        case .middleCenterLeftTwelfth: return gridRect(col: 1, row: 1, cols: 4, rows: 3, in: b)
        case .middleCenterRightTwelfth: return gridRect(col: 2, row: 1, cols: 4, rows: 3, in: b)
        case .middleRightTwelfth: return gridRect(col: 3, row: 1, cols: 4, rows: 3, in: b)
        case .bottomLeftTwelfth: return gridRect(col: 0, row: 2, cols: 4, rows: 3, in: b)
        case .bottomCenterLeftTwelfth: return gridRect(col: 1, row: 2, cols: 4, rows: 3, in: b)
        case .bottomCenterRightTwelfth: return gridRect(col: 2, row: 2, cols: 4, rows: 3, in: b)
        case .bottomRightTwelfth: return gridRect(col: 3, row: 2, cols: 4, rows: 3, in: b)

        // Sixteenths (4x4)
        case .topLeftSixteenth: return gridRect(col: 0, row: 0, cols: 4, rows: 4, in: b)
        case .topCenterLeftSixteenth: return gridRect(col: 1, row: 0, cols: 4, rows: 4, in: b)
        case .topCenterRightSixteenth: return gridRect(col: 2, row: 0, cols: 4, rows: 4, in: b)
        case .topRightSixteenth: return gridRect(col: 3, row: 0, cols: 4, rows: 4, in: b)
        case .upperMiddleLeftSixteenth: return gridRect(col: 0, row: 1, cols: 4, rows: 4, in: b)
        case .upperMiddleCenterLeftSixteenth: return gridRect(col: 1, row: 1, cols: 4, rows: 4, in: b)
        case .upperMiddleCenterRightSixteenth: return gridRect(col: 2, row: 1, cols: 4, rows: 4, in: b)
        case .upperMiddleRightSixteenth: return gridRect(col: 3, row: 1, cols: 4, rows: 4, in: b)
        case .lowerMiddleLeftSixteenth: return gridRect(col: 0, row: 2, cols: 4, rows: 4, in: b)
        case .lowerMiddleCenterLeftSixteenth: return gridRect(col: 1, row: 2, cols: 4, rows: 4, in: b)
        case .lowerMiddleCenterRightSixteenth: return gridRect(col: 2, row: 2, cols: 4, rows: 4, in: b)
        case .lowerMiddleRightSixteenth: return gridRect(col: 3, row: 2, cols: 4, rows: 4, in: b)
        case .bottomLeftSixteenth: return gridRect(col: 0, row: 3, cols: 4, rows: 4, in: b)
        case .bottomCenterLeftSixteenth: return gridRect(col: 1, row: 3, cols: 4, rows: 4, in: b)
        case .bottomCenterRightSixteenth: return gridRect(col: 2, row: 3, cols: 4, rows: 4, in: b)
        case .bottomRightSixteenth: return gridRect(col: 3, row: 3, cols: 4, rows: 4, in: b)

        default:
            return nil
        }
    }

    private static func cycledFrame(
        for action: WindowManagerAction,
        fraction: CGFloat,
        in b: CGRect,
        isPortrait: Bool,
        expansion: CornerCycleExpansion
    ) -> CGRect {
        let expandHoriz: Bool
        switch expansion {
        case .horizontal: expandHoriz = true
        case .vertical: expandHoriz = false
        case .displayOrientation: expandHoriz = !isPortrait
        }

        switch action {
        case .leftHalf: return CGRect(x: b.minX, y: b.minY, width: b.width * fraction, height: b.height)
        case .rightHalf: return CGRect(x: b.maxX - b.width * fraction, y: b.minY, width: b.width * fraction, height: b.height)
        case .centerHalf:
            let w = b.width * fraction
            return CGRect(x: b.midX - w * 0.5, y: b.minY, width: w, height: b.height)
        case .topHalf: return CGRect(x: b.minX, y: b.maxY - b.height * fraction, width: b.width, height: b.height * fraction)
        case .bottomHalf: return CGRect(x: b.minX, y: b.minY, width: b.width, height: b.height * fraction)
        case .topLeft:
            let w = expandHoriz ? b.width * fraction : b.width * 0.5
            let h = expandHoriz ? b.height * 0.5 : b.height * fraction
            return CGRect(x: b.minX, y: b.maxY - h, width: w, height: h)
        case .topRight:
            let w = expandHoriz ? b.width * fraction : b.width * 0.5
            let h = expandHoriz ? b.height * 0.5 : b.height * fraction
            return CGRect(x: b.maxX - w, y: b.maxY - h, width: w, height: h)
        case .bottomLeft:
            let w = expandHoriz ? b.width * fraction : b.width * 0.5
            let h = expandHoriz ? b.height * 0.5 : b.height * fraction
            return CGRect(x: b.minX, y: b.minY, width: w, height: h)
        case .bottomRight:
            let w = expandHoriz ? b.width * fraction : b.width * 0.5
            let h = expandHoriz ? b.height * 0.5 : b.height * fraction
            return CGRect(x: b.maxX - w, y: b.minY, width: w, height: h)
        default:
            return baseFrame(for: action, current: b, in: b, hRatio: fraction, vRatio: fraction, config: WindowManagerConfig()) ?? b
        }
    }

    /// Top-down `row` index (`0` = top row) converted into AppKit bottom-left origin coordinates.
    public static func gridRect(col: Int, row: Int, cols: Int, rows: Int, in b: CGRect) -> CGRect {
        let w = b.width / CGFloat(cols)
        let h = b.height / CGFloat(rows)
        let x = b.minX + CGFloat(col) * w
        let y = b.maxY - CGFloat(row + 1) * h
        return CGRect(x: x, y: y, width: w, height: h)
    }

    /// Applies outer & interior gaps cleanly (half-gap on shared interior edges, full-gap on outer screen edges, optional top gap skip).
    public static func applyGaps(to rect: CGRect, in bounds: CGRect, config: WindowManagerConfig) -> CGRect {
        let g = CGFloat(max(0, config.gapSizePx))
        guard g > 0 else { return rect }
        let tol: CGFloat = 2.0
        let leftEdge = abs(rect.minX - bounds.minX) <= tol
        let rightEdge = abs(rect.maxX - bounds.maxX) <= tol
        let bottomEdge = abs(rect.minY - bounds.minY) <= tol
        let topEdge = abs(rect.maxY - bounds.maxY) <= tol

        let leftInset = leftEdge ? g : g * 0.5
        let rightInset = rightEdge ? g : g * 0.5
        let bottomInset = bottomEdge ? g : g * 0.5
        let topInset = (topEdge && config.skipTopGap) ? 0 : (topEdge ? g : g * 0.5)

        let x = rect.minX + leftInset
        let y = rect.minY + bottomInset
        let w = max(minimumWindowDimension, rect.width - leftInset - rightInset)
        let h = max(minimumWindowDimension, rect.height - bottomInset - topInset)
        return CGRect(x: x, y: y, width: w, height: h)
    }

    /// Transfers a window frame from `sourceVisible` to `destinationVisible`.
    public static func transferFrame(
        _ frame: CGRect,
        from sourceVisible: CGRect,
        to destinationVisible: CGRect,
        preserveMaximize: Bool,
        centerAcrossDisplays: Bool
    ) -> CGRect {
        if preserveMaximize && framesApproximatelyEqual(frame, sourceVisible, tolerance: 24) {
            return destinationVisible
        }
        let targetW = min(frame.width, destinationVisible.width)
        let targetH = min(frame.height, destinationVisible.height)
        if centerAcrossDisplays {
            return CGRect(
                x: destinationVisible.midX - targetW * 0.5,
                y: destinationVisible.midY - targetH * 0.5,
                width: targetW,
                height: targetH
            )
        }
        let relX = sourceVisible.width > 0 ? (frame.minX - sourceVisible.minX) / sourceVisible.width : 0
        let relY = sourceVisible.height > 0 ? (frame.minY - sourceVisible.minY) / sourceVisible.height : 0
        return clampFrame(
            CGRect(
                x: destinationVisible.minX + relX * destinationVisible.width,
                y: destinationVisible.minY + relY * destinationVisible.height,
                width: targetW,
                height: targetH
            ),
            in: destinationVisible
        )
    }

    public static func framesApproximatelyEqual(_ a: CGRect, _ b: CGRect, tolerance: CGFloat = 4) -> Bool {
        abs(a.minX - b.minX) <= tolerance &&
        abs(a.minY - b.minY) <= tolerance &&
        abs(a.maxX - b.maxX) <= tolerance &&
        abs(a.maxY - b.maxY) <= tolerance
    }

    private static func clampX(_ x: CGFloat, w: CGFloat, in b: CGRect) -> CGFloat {
        min(max(x, b.minX), max(b.minX, b.maxX - w))
    }

    private static func clampY(_ y: CGFloat, h: CGFloat, in b: CGRect) -> CGFloat {
        min(max(y, b.minY), max(b.minY, b.maxY - h))
    }

    private static func clampFrame(_ f: CGRect, in b: CGRect) -> CGRect {
        let w = min(f.width, b.width)
        let h = min(f.height, b.height)
        return CGRect(x: clampX(f.minX, w: w, in: b), y: clampY(f.minY, h: h, in: b), width: w, height: h)
    }

    private static func standardizedPositive(_ r: CGRect) -> CGRect {
        let s = r.standardized
        return CGRect(x: s.minX, y: s.minY, width: max(1, s.width), height: max(1, s.height))
    }
}

// MARK: - Snap Edge Detection & 11 Compound Snap Areas

public struct SnapEdgeMatch: Equatable, Sendable {
    public var direction: SnapEdgeDirection
    public var action: WindowManagerAction

    public init(direction: SnapEdgeDirection, action: WindowManagerAction) {
        self.direction = direction
        self.action = action
    }
}

public enum WindowDragMovementState: Equatable, Sendable {
    case stationary
    case moving
    case resizing
}

/// Classifies real window drag gestures from WindowServer bounds without relying on hardcoded titlebar heights.
public enum WindowDragMovementDetector {
    public static func classify(
        initialFrame: CGRect,
        currentFrame: CGRect,
        tolerance: CGFloat = 2.0
    ) -> WindowDragMovementState {
        let widthChanged = abs(currentFrame.width - initialFrame.width) > tolerance
        let heightChanged = abs(currentFrame.height - initialFrame.height) > tolerance
        if widthChanged || heightChanged {
            return .resizing
        }
        let originMoved = abs(currentFrame.minX - initialFrame.minX) > tolerance ||
                          abs(currentFrame.minY - initialFrame.minY) > tolerance
        return originMoved ? .moving : .stationary
    }
}

public enum SnapEdgeDetector {
    /// Detects which of the 8 screen edge/corner directions the cursor touches in **AppKit coordinates**.
    /// Tests proximity against `screenFrame` (full physical display bounds including Menu Bar / Dock) when provided.
    public static func detectDirection(
        cursor: CGPoint,
        in visibleFrame: CGRect,
        screenFrame: CGRect? = nil,
        marginPx: Int,
        cornerRadiusRatio: CGFloat = 0.12
    ) -> SnapEdgeDirection? {
        let edgeBounds = screenFrame ?? visibleFrame
        guard edgeBounds.insetBy(dx: -12, dy: -12).contains(cursor) else { return nil }
        let m = CGFloat(max(2, marginPx))
        let nearLeft = cursor.x <= edgeBounds.minX + m
        let nearRight = cursor.x >= edgeBounds.maxX - m
        let nearTop = cursor.y >= edgeBounds.maxY - m
        let nearBottom = cursor.y <= edgeBounds.minY + m

        let cw = max(36, edgeBounds.width * cornerRadiusRatio)
        let ch = max(36, edgeBounds.height * cornerRadiusRatio)
        let inCornerLeft = cursor.x <= edgeBounds.minX + cw
        let inCornerRight = cursor.x >= edgeBounds.maxX - cw
        let inCornerTop = cursor.y >= edgeBounds.maxY - ch
        let inCornerBottom = cursor.y <= edgeBounds.minY + ch

        if (nearLeft && inCornerTop) || (nearTop && inCornerLeft) { return .topLeft }
        if (nearRight && inCornerTop) || (nearTop && inCornerRight) { return .topRight }
        if (nearLeft && inCornerBottom) || (nearBottom && inCornerLeft) { return .bottomLeft }
        if (nearRight && inCornerBottom) || (nearBottom && inCornerRight) { return .bottomRight }
        if nearLeft { return .left }
        if nearRight { return .right }
        if nearTop { return .top }
        if nearBottom { return .bottom }
        return nil
    }

    public static func resolveAction(
        cursor: CGPoint,
        in visibleFrame: CGRect,
        screenFrame: CGRect? = nil,
        config: WindowManagerConfig,
        priorAction: WindowManagerAction? = nil
    ) -> SnapEdgeMatch? {
        let edgeBounds = screenFrame ?? visibleFrame
        let margin = config.snapBeforeReachingEdges ? max(16, config.snapEdgeMarginPx) : 6
        guard let direction = detectDirection(
            cursor: cursor,
            in: visibleFrame,
            screenFrame: edgeBounds,
            marginPx: margin
        ) else {
            return nil
        }
        let isPortrait = edgeBounds.height > edgeBounds.width
        let map = isPortrait ? config.portraitSnapAreas : config.landscapeSnapAreas
        let assignment = map[direction] ?? .none
        switch assignment {
        case .none:
            return nil
        case .action(let action):
            return SnapEdgeMatch(direction: direction, action: action)
        case .compound(let kind):
            if let resolved = CompoundSnapZoneEngine.resolve(
                kind: kind,
                cursor: cursor,
                in: edgeBounds,
                direction: direction,
                priorAction: priorAction
            ) {
                return SnapEdgeMatch(direction: direction, action: resolved)
            }
            return nil
        }
    }
}

public enum CompoundSnapZoneEngine {
    public static func resolve(
        kind: CompoundSnapKind,
        cursor: CGPoint,
        in f: CGRect,
        direction: SnapEdgeDirection,
        priorAction: WindowManagerAction? = nil
    ) -> WindowManagerAction? {
        let nx = f.width > 0 ? min(1, max(0, (cursor.x - f.minX) / f.width)) : 0.5
        // Normalized top-down Y (0 = top, 1 = bottom)
        let nyTop = f.height > 0 ? min(1, max(0, (f.maxY - cursor.y) / f.height)) : 0.5

        switch kind {
        case .leftTopBottomHalf:
            if nyTop < 0.25 { return .topLeft }
            if nyTop > 0.75 { return .bottomLeft }
            return .leftHalf

        case .rightTopBottomHalf:
            if nyTop < 0.25 { return .topRight }
            if nyTop > 0.75 { return .bottomRight }
            return .rightHalf

        case .thirds:
            if nx < 1.0 / 3.0 {
                if priorAction == .centerThird && direction == .bottom { return .firstTwoThirds }
                return .firstThird
            }
            if nx < 2.0 / 3.0 {
                if priorAction == .firstThird { return .firstTwoThirds }
                if priorAction == .lastThird { return .lastTwoThirds }
                return .centerThird
            }
            if priorAction == .centerThird && direction == .bottom { return .lastTwoThirds }
            return .lastThird

        case .portraitThirdsSide:
            if nyTop < 1.0 / 3.0 { return .topVerticalThird }
            if nyTop < 2.0 / 3.0 { return .middleVerticalThird }
            return .bottomVerticalThird

        case .halves:
            return nx < 0.5 ? .leftHalf : .rightHalf

        case .topSixths:
            if nx < 0.2 { return .topLeftSixth }
            if nx > 0.8 { return .topRightSixth }
            return .maximize

        case .bottomSixths:
            if nx < 0.2 { return .bottomLeftSixth }
            if nx > 0.8 { return .bottomRightSixth }
            if nx < 1.0 / 3.0 { return .firstThird }
            if nx < 2.0 / 3.0 { return .centerThird }
            return .lastThird

        case .fourths:
            if nx < 0.25 { return .firstFourth }
            if nx < 0.50 { return .secondFourth }
            if nx < 0.75 { return .thirdFourth }
            return .lastFourth

        case .portraitTopBottomHalves:
            return nyTop < 0.5 ? .topHalf : .bottomHalf

        case .topEighths:
            if nx < 0.18 { return .topLeftEighth }
            if nx > 0.82 { return .topRightEighth }
            return .maximize

        case .bottomEighths:
            if nx < 0.18 { return .bottomLeftEighth }
            if nx > 0.82 { return .bottomRightEighth }
            if nx < 1.0 / 3.0 { return .firstThird }
            if nx < 2.0 / 3.0 { return .centerThird }
            return .lastThird
        }
    }
}

// MARK: - Snapped Window Fit & Cooperative Corner Resize

public enum SnappedWindowFitEngine {
    public static let minimumRemainingLength: CGFloat = 200

    /// Adjusts an incoming half snap to cleanly fill the remaining space beside an already-snapped opposite edge anchor.
    public static func fit(
        action: WindowManagerAction,
        anchorAction: WindowManagerAction,
        anchorFrame: CGRect,
        bounds: CGRect,
        gap: CGFloat
    ) -> CGRect? {
        let g = max(0, gap)
        switch (anchorAction, action) {
        case (.leftHalf, .rightHalf):
            let start = anchorFrame.maxX + g
            let width = bounds.maxX - g - start
            guard width >= minimumRemainingLength else { return nil }
            return CGRect(x: start, y: bounds.minY + g, width: width, height: max(minimumRemainingLength, bounds.height - 2 * g))

        case (.rightHalf, .leftHalf):
            let start = bounds.minX + g
            let width = anchorFrame.minX - g - start
            guard width >= minimumRemainingLength else { return nil }
            return CGRect(x: start, y: bounds.minY + g, width: width, height: max(minimumRemainingLength, bounds.height - 2 * g))

        case (.topHalf, .bottomHalf):
            let height = anchorFrame.minY - g - (bounds.minY + g)
            guard height >= minimumRemainingLength else { return nil }
            return CGRect(x: bounds.minX + g, y: bounds.minY + g, width: max(minimumRemainingLength, bounds.width - 2 * g), height: height)

        case (.bottomHalf, .topHalf):
            let startY = anchorFrame.maxY + g
            let height = bounds.maxY - g - startY
            guard height >= minimumRemainingLength else { return nil }
            return CGRect(x: bounds.minX + g, y: startY, width: max(minimumRemainingLength, bounds.width - 2 * g), height: height)

        default:
            return nil
        }
    }
}

public enum CooperativeResizeEngine {
    /// Computes complementary resize frame for a neighbor window sharing an interior seam with a resized side/corner window.
    public static func complementaryFrame(
        for neighborFrame: CGRect,
        neighborAction: WindowManagerAction,
        primaryAction: WindowManagerAction,
        primaryNewFrame: CGRect,
        bounds: CGRect,
        gap: CGFloat
    ) -> CGRect? {
        let g = max(0, gap)
        let minDim = SnappedWindowFitEngine.minimumRemainingLength
        switch (primaryAction, neighborAction) {
        case (.leftHalf, .rightHalf), (.topLeft, .topRight), (.bottomLeft, .bottomRight):
            let newX = primaryNewFrame.maxX + g
            let newW = bounds.maxX - g - newX
            guard newW >= minDim else { return nil }
            return CGRect(x: newX, y: neighborFrame.minY, width: newW, height: neighborFrame.height)

        case (.rightHalf, .leftHalf), (.topRight, .topLeft), (.bottomRight, .bottomLeft):
            let newW = primaryNewFrame.minX - g - (bounds.minX + g)
            guard newW >= minDim else { return nil }
            return CGRect(x: bounds.minX + g, y: neighborFrame.minY, width: newW, height: neighborFrame.height)

        case (.topHalf, .bottomHalf), (.topLeft, .bottomLeft), (.topRight, .bottomRight):
            let newH = primaryNewFrame.minY - g - (bounds.minY + g)
            guard newH >= minDim else { return nil }
            return CGRect(x: neighborFrame.minX, y: bounds.minY + g, width: neighborFrame.width, height: newH)

        case (.bottomHalf, .topHalf), (.bottomLeft, .topLeft), (.bottomRight, .topRight):
            let newY = primaryNewFrame.maxY + g
            let newH = bounds.maxY - g - newY
            guard newH >= minDim else { return nil }
            return CGRect(x: neighborFrame.minX, y: newY, width: neighborFrame.width, height: newH)

        default:
            return nil
        }
    }
}

// MARK: - Multi-Window Tiling, Cascade & Stack Layouts

public enum MultiWindowLayoutEngine {
    public static func tileFrames(count: Int, in bounds: CGRect, gap: CGFloat) -> [CGRect] {
        guard count > 0 else { return [] }
        let cols = Int(ceil(sqrt(Double(count))))
        let rows = Int(ceil(Double(count) / Double(cols)))
        return gridFrames(count: count, rows: rows, cols: cols, in: bounds, gap: gap)
    }

    public static func gridFrames(count: Int, rows: Int, cols: Int, in bounds: CGRect, gap: CGFloat) -> [CGRect] {
        guard count > 0 else { return [] }
        let r = max(1, rows)
        let c = max(1, cols)
        let g = max(0, gap)
        let totalW = max(1, bounds.width - CGFloat(c + 1) * g)
        let totalH = max(1, bounds.height - CGFloat(r + 1) * g)
        let cellW = totalW / CGFloat(c)
        let cellH = totalH / CGFloat(r)

        var frames: [CGRect] = []
        frames.reserveCapacity(count)
        for i in 0..<count {
            let slot = i % (r * c)
            let row = slot / c
            let col = slot % c
            let x = bounds.minX + g + CGFloat(col) * (cellW + g)
            let y = bounds.maxY - g - CGFloat(row + 1) * cellH - CGFloat(row) * g
            frames.append(CGRect(x: x, y: y, width: max(120, cellW), height: max(100, cellH)))
        }
        return frames
    }

    public static func cascadeFrames(count: Int, in bounds: CGRect, stepOffset: CGFloat = 28) -> [CGRect] {
        guard count > 0 else { return [] }
        let baseW = min(bounds.width * 0.72, max(420, bounds.width - CGFloat(count - 1) * stepOffset))
        let baseH = min(bounds.height * 0.74, max(320, bounds.height - CGFloat(count - 1) * stepOffset))
        let maxShift = max(0, min(bounds.width - baseW, bounds.height - baseH))
        return (0..<count).map { i in
            let shift = min(maxShift, CGFloat(i) * stepOffset)
            return CGRect(
                x: bounds.minX + 16 + shift * 0.85,
                y: bounds.maxY - 16 - baseH - shift * 0.85,
                width: baseW,
                height: baseH
            )
        }
    }

    public static func stackFrames(
        currentFrames: [CGRect],
        in bounds: CGRect,
        gap: CGFloat,
        overlapOffset: Bool
    ) -> [CGRect] {
        let g = max(0, gap)
        let offsetStep: CGFloat = overlapOffset ? 18 : 0
        return currentFrames.enumerated().map { idx, frame in
            let shift = CGFloat(idx % 6) * offsetStep
            let w = min(frame.width, max(160, bounds.width - 2 * g - shift))
            let h = min(frame.height, max(120, bounds.height - 2 * g - shift))
            return CGRect(
                x: bounds.minX + g + shift,
                y: bounds.maxY - g - h - shift,
                width: w,
                height: h
            )
        }
    }
}

// MARK: - Layout Helper Remaining Region Engine

public enum LayoutHelperRegionEngine {
    /// Returns the open remaining region(s) in AppKit coordinates after snapping a window with `action`.
    public static func remainingRegions(
        for action: WindowManagerAction,
        in bounds: CGRect,
        gap: CGFloat,
        includeDenseGrids: Bool
    ) -> [CGRect] {
        let g = max(0, gap)
        let halfW = (bounds.width - 3 * g) * 0.5
        let halfH = (bounds.height - 3 * g) * 0.5
        let fullH = bounds.height - 2 * g
        let fullW = bounds.width - 2 * g

        let leftCol = CGRect(x: bounds.minX + g, y: bounds.minY + g, width: halfW, height: fullH)
        let rightCol = CGRect(x: bounds.minX + 2 * g + halfW, y: bounds.minY + g, width: halfW, height: fullH)
        let topRow = CGRect(x: bounds.minX + g, y: bounds.minY + 2 * g + halfH, width: fullW, height: halfH)
        let bottomRow = CGRect(x: bounds.minX + g, y: bounds.minY + g, width: fullW, height: halfH)

        switch action {
        case .leftHalf:
            return [rightCol]
        case .rightHalf:
            return [leftCol]
        case .topHalf:
            return [bottomRow]
        case .bottomHalf:
            return [topRow]
        case .topLeft:
            return [
                CGRect(x: rightCol.minX, y: topRow.minY, width: halfW, height: halfH),
                CGRect(x: bounds.minX + g, y: bounds.minY + g, width: halfW, height: halfH)
            ]
        case .topRight:
            return [
                CGRect(x: leftCol.minX, y: topRow.minY, width: halfW, height: halfH),
                CGRect(x: rightCol.minX, y: bounds.minY + g, width: halfW, height: halfH)
            ]
        case .bottomLeft:
            return [
                CGRect(x: leftCol.minX, y: topRow.minY, width: halfW, height: halfH),
                CGRect(x: rightCol.minX, y: bounds.minY + g, width: halfW, height: halfH)
            ]
        case .bottomRight:
            return [
                CGRect(x: rightCol.minX, y: topRow.minY, width: halfW, height: halfH),
                CGRect(x: leftCol.minX, y: bounds.minY + g, width: halfW, height: halfH)
            ]
        case .firstThird:
            return [CGRect(x: bounds.minX + bounds.width / 3.0 + g * 0.5, y: bounds.minY + g, width: bounds.width * 2.0 / 3.0 - 1.5 * g, height: fullH)]
        case .lastThird:
            return [CGRect(x: bounds.minX + g, y: bounds.minY + g, width: bounds.width * 2.0 / 3.0 - 1.5 * g, height: fullH)]
        case .firstTwoThirds:
            return [CGRect(x: bounds.minX + bounds.width * 2.0 / 3.0 + g * 0.5, y: bounds.minY + g, width: bounds.width / 3.0 - 1.5 * g, height: fullH)]
        case .lastTwoThirds:
            return [CGRect(x: bounds.minX + g, y: bounds.minY + g, width: bounds.width / 3.0 - 1.5 * g, height: fullH)]
        default:
            guard includeDenseGrids else { return [] }
            let placed = WindowGeometryEngine.gridRect(col: 0, row: 0, cols: 2, rows: 2, in: bounds)
            switch action.group {
            case .eighths, .ninths, .twelfths, .sixteenths:
                let other = CGRect(x: bounds.midX + g * 0.5, y: bounds.minY + g, width: max(120, bounds.width * 0.5 - 1.5 * g), height: fullH)
                return action.previewNormalizedRect.minX < 0.5 ? [other] : [placed]
            default:
                return []
            }
        }
    }
}

// MARK: - Stack Badge Leave Delay & Click Classification

/// Pure, deterministic state machine for Stack Badge hover-leave delay and live click classification.
public struct StackBadgeVisibilityStateMachine: Sendable {
    public private(set) var leftPanelAt: TimeInterval?

    public init() {}

    /// Evaluates whether a mouse click should dismiss the panel using the live pointer location at click time.
    /// Returns `true` if the panel should dismiss (outside click), `false` if inside the panel frame.
    public mutating func handleClick(at cursor: CGPoint, panelFrame: CGRect) -> Bool {
        if panelFrame.contains(cursor) {
            leftPanelAt = nil
            return false
        }
        leftPanelAt = nil
        return true
    }

    /// Evaluates pointer position at `now` against `leaveDelay` (clamped `0...5` seconds).
    /// Returns `true` if the panel should dismiss, `false` if it should remain visible.
    public mutating func evaluatePointer(
        at cursor: CGPoint,
        panelFrame: CGRect,
        now: TimeInterval,
        leaveDelay: TimeInterval
    ) -> Bool {
        if panelFrame.contains(cursor) {
            leftPanelAt = nil
            return false
        }
        let clampedDelay = min(max(0.0, leaveDelay.isFinite ? leaveDelay : 0.25), 5.0)
        if clampedDelay <= 0.0 {
            leftPanelAt = nil
            return true
        }
        guard let since = leftPanelAt else {
            leftPanelAt = now
            return false
        }
        if (now - since) >= clampedDelay {
            leftPanelAt = nil
            return true
        }
        return false
    }

    public mutating func reset() {
        leftPanelAt = nil
    }
}
