import CoreGraphics
import Foundation

/// Action grouping tiers matching the Shortcuts tab hierarchy.
public enum WindowManagerActionTier: String, Codable, CaseIterable, Identifiable, Sendable {
    case standard
    case more
    case extra

    public var id: String { rawValue }
}

/// Logical sub-groups inside each tier for visual separation in the Shortcuts list.
public enum WindowManagerActionGroup: String, Codable, CaseIterable, Identifiable, Sendable {
    case halves
    case quarters
    case sizingAndCenter
    case displays
    case thirds
    case fourths
    case sixths
    case nudgeMove
    case multiWindow
    case widthAndHeightSteps
    case verticalThirdsAndSixths
    case thirdCorners
    case eighths
    case ninths
    case twelfths
    case sixteenths
    case displayNumbers
    case todoAndStacks

    public var id: String { rawValue }

    public var tier: WindowManagerActionTier {
        switch self {
        case .halves, .quarters, .sizingAndCenter, .displays:
            return .standard
        case .thirds, .fourths, .sixths, .nudgeMove:
            return .more
        case .multiWindow, .widthAndHeightSteps, .verticalThirdsAndSixths, .thirdCorners,
             .eighths, .ninths, .twelfths, .sixteenths, .displayNumbers, .todoAndStacks:
            return .extra
        }
    }
}

/// Complete clean-room window placement, sizing, multi-window, display, and stack action catalog.
public enum WindowManagerAction: String, Codable, CaseIterable, Identifiable, Sendable {
    // MARK: Standard — Halves
    case leftHalf
    case rightHalf
    case centerHalf
    case topHalf
    case bottomHalf

    // MARK: Standard — Quarters
    case topLeft
    case topRight
    case bottomLeft
    case bottomRight

    // MARK: Standard — Sizing & Center
    case maximize
    case almostMaximize
    case maximizeHeight
    case larger
    case smaller
    case center
    case centerProminently
    case restore

    // MARK: Standard — Display Transfer
    case nextDisplay
    case previousDisplay

    // MARK: More — Thirds
    case firstThird
    case centerThird
    case lastThird
    case firstTwoThirds
    case centerTwoThirds
    case lastTwoThirds

    // MARK: More — Fourths
    case firstFourth
    case secondFourth
    case thirdFourth
    case lastFourth
    case firstThreeFourths
    case centerThreeFourths
    case lastThreeFourths

    // MARK: More — Sixths
    case topLeftSixth
    case topCenterSixth
    case topRightSixth
    case bottomLeftSixth
    case bottomCenterSixth
    case bottomRightSixth

    // MARK: More — Directional Move
    case moveLeft
    case moveRight
    case moveUp
    case moveDown

    // MARK: Extra — Multi-Window & Stack
    case tileAll
    case tileActiveApp
    case tileRows
    case tileColumns
    case cascadeAll
    case cascadeActiveApp
    case reverseAll
    case stackAll
    case cycleStackedWindows
    case cycleStackedWindowsBackward

    // MARK: Extra — Width / Height Step & Halve / Double
    case largerWidth
    case smallerWidth
    case largerHeight
    case smallerHeight
    case doubleHeightUp
    case doubleHeightDown
    case doubleWidthLeft
    case doubleWidthRight
    case halveHeightUp
    case halveHeightDown
    case halveWidthLeft
    case halveWidthRight

    // MARK: Extra — Vertical Thirds & Third Corners
    case topVerticalThird
    case middleVerticalThird
    case bottomVerticalThird
    case topVerticalTwoThirds
    case bottomVerticalTwoThirds
    case topLeftThird
    case topRightThird
    case bottomLeftThird
    case bottomRightThird

    // MARK: Extra — Vertical Sixths
    case firstVerticalSixth
    case secondVerticalSixth
    case thirdVerticalSixth
    case fourthVerticalSixth
    case fifthVerticalSixth
    case lastVerticalSixth

    // MARK: Extra — Eighths (4x2 & Vertical)
    case topLeftEighth
    case topCenterLeftEighth
    case topCenterRightEighth
    case topRightEighth
    case bottomLeftEighth
    case bottomCenterLeftEighth
    case bottomCenterRightEighth
    case bottomRightEighth
    case firstVerticalEighth
    case secondVerticalEighth
    case thirdVerticalEighth
    case fourthVerticalEighth
    case fifthVerticalEighth
    case sixthVerticalEighth
    case seventhVerticalEighth
    case lastVerticalEighth

    // MARK: Extra — Ninths (3x3)
    case topLeftNinth
    case topCenterNinth
    case topRightNinth
    case middleLeftNinth
    case middleCenterNinth
    case middleRightNinth
    case bottomLeftNinth
    case bottomCenterNinth
    case bottomRightNinth

    // MARK: Extra — Twelfths (4x3)
    case topLeftTwelfth
    case topCenterLeftTwelfth
    case topCenterRightTwelfth
    case topRightTwelfth
    case middleLeftTwelfth
    case middleCenterLeftTwelfth
    case middleCenterRightTwelfth
    case middleRightTwelfth
    case bottomLeftTwelfth
    case bottomCenterLeftTwelfth
    case bottomCenterRightTwelfth
    case bottomRightTwelfth

    // MARK: Extra — Sixteenths (4x4)
    case topLeftSixteenth
    case topCenterLeftSixteenth
    case topCenterRightSixteenth
    case topRightSixteenth
    case upperMiddleLeftSixteenth
    case upperMiddleCenterLeftSixteenth
    case upperMiddleCenterRightSixteenth
    case upperMiddleRightSixteenth
    case lowerMiddleLeftSixteenth
    case lowerMiddleCenterLeftSixteenth
    case lowerMiddleCenterRightSixteenth
    case lowerMiddleRightSixteenth
    case bottomLeftSixteenth
    case bottomCenterLeftSixteenth
    case bottomCenterRightSixteenth
    case bottomRightSixteenth

    // MARK: Extra — Specific Displays (1...9)
    case displayOne
    case displayTwo
    case displayThree
    case displayFour
    case displayFive
    case displaySix
    case displaySeven
    case displayEight
    case displayNine

    // MARK: Extra — Todo Sidebar Lanes
    case leftTodo
    case rightTodo

    public var id: String { rawValue }

    public var tier: WindowManagerActionTier {
        group.tier
    }

    public var group: WindowManagerActionGroup {
        switch self {
        case .leftHalf, .rightHalf, .centerHalf, .topHalf, .bottomHalf:
            return .halves
        case .topLeft, .topRight, .bottomLeft, .bottomRight:
            return .quarters
        case .maximize, .almostMaximize, .maximizeHeight, .larger, .smaller, .center, .centerProminently, .restore:
            return .sizingAndCenter
        case .nextDisplay, .previousDisplay:
            return .displays
        case .firstThird, .centerThird, .lastThird, .firstTwoThirds, .centerTwoThirds, .lastTwoThirds:
            return .thirds
        case .firstFourth, .secondFourth, .thirdFourth, .lastFourth, .firstThreeFourths, .centerThreeFourths, .lastThreeFourths:
            return .fourths
        case .topLeftSixth, .topCenterSixth, .topRightSixth, .bottomLeftSixth, .bottomCenterSixth, .bottomRightSixth:
            return .sixths
        case .moveLeft, .moveRight, .moveUp, .moveDown:
            return .nudgeMove
        case .tileAll, .tileActiveApp, .tileRows, .tileColumns, .cascadeAll, .cascadeActiveApp, .reverseAll, .stackAll:
            return .multiWindow
        case .cycleStackedWindows, .cycleStackedWindowsBackward, .leftTodo, .rightTodo:
            return .todoAndStacks
        case .largerWidth, .smallerWidth, .largerHeight, .smallerHeight,
             .doubleHeightUp, .doubleHeightDown, .doubleWidthLeft, .doubleWidthRight,
             .halveHeightUp, .halveHeightDown, .halveWidthLeft, .halveWidthRight:
            return .widthAndHeightSteps
        case .topVerticalThird, .middleVerticalThird, .bottomVerticalThird,
             .topVerticalTwoThirds, .bottomVerticalTwoThirds,
             .firstVerticalSixth, .secondVerticalSixth, .thirdVerticalSixth,
             .fourthVerticalSixth, .fifthVerticalSixth, .lastVerticalSixth:
            return .verticalThirdsAndSixths
        case .topLeftThird, .topRightThird, .bottomLeftThird, .bottomRightThird:
            return .thirdCorners
        case .topLeftEighth, .topCenterLeftEighth, .topCenterRightEighth, .topRightEighth,
             .bottomLeftEighth, .bottomCenterLeftEighth, .bottomCenterRightEighth, .bottomRightEighth,
             .firstVerticalEighth, .secondVerticalEighth, .thirdVerticalEighth, .fourthVerticalEighth,
             .fifthVerticalEighth, .sixthVerticalEighth, .seventhVerticalEighth, .lastVerticalEighth:
            return .eighths
        case .topLeftNinth, .topCenterNinth, .topRightNinth,
             .middleLeftNinth, .middleCenterNinth, .middleRightNinth,
             .bottomLeftNinth, .bottomCenterNinth, .bottomRightNinth:
            return .ninths
        case .topLeftTwelfth, .topCenterLeftTwelfth, .topCenterRightTwelfth, .topRightTwelfth,
             .middleLeftTwelfth, .middleCenterLeftTwelfth, .middleCenterRightTwelfth, .middleRightTwelfth,
             .bottomLeftTwelfth, .bottomCenterLeftTwelfth, .bottomCenterRightTwelfth, .bottomRightTwelfth:
            return .twelfths
        case .topLeftSixteenth, .topCenterLeftSixteenth, .topCenterRightSixteenth, .topRightSixteenth,
             .upperMiddleLeftSixteenth, .upperMiddleCenterLeftSixteenth, .upperMiddleCenterRightSixteenth, .upperMiddleRightSixteenth,
             .lowerMiddleLeftSixteenth, .lowerMiddleCenterLeftSixteenth, .lowerMiddleCenterRightSixteenth, .lowerMiddleRightSixteenth,
             .bottomLeftSixteenth, .bottomCenterLeftSixteenth, .bottomCenterRightSixteenth, .bottomRightSixteenth:
            return .sixteenths
        case .displayOne, .displayTwo, .displayThree, .displayFour, .displayFive,
             .displaySix, .displaySeven, .displayEight, .displayNine:
            return .displayNumbers
        }
    }

    public var isDragSnappable: Bool {
        switch self {
        case .leftHalf, .rightHalf, .centerHalf, .topHalf, .bottomHalf,
             .topLeft, .topRight, .bottomLeft, .bottomRight,
             .maximize, .almostMaximize, .maximizeHeight, .center, .centerProminently,
             .firstThird, .centerThird, .lastThird, .firstTwoThirds, .centerTwoThirds, .lastTwoThirds,
             .firstFourth, .secondFourth, .thirdFourth, .lastFourth, .firstThreeFourths, .centerThreeFourths, .lastThreeFourths,
             .topLeftSixth, .topCenterSixth, .topRightSixth, .bottomLeftSixth, .bottomCenterSixth, .bottomRightSixth,
             .topVerticalThird, .middleVerticalThird, .bottomVerticalThird, .topVerticalTwoThirds, .bottomVerticalTwoThirds,
             .topLeftThird, .topRightThird, .bottomLeftThird, .bottomRightThird,
             .topLeftEighth, .topCenterLeftEighth, .topCenterRightEighth, .topRightEighth,
             .bottomLeftEighth, .bottomCenterLeftEighth, .bottomCenterRightEighth, .bottomRightEighth,
             .topLeftNinth, .topCenterNinth, .topRightNinth,
             .middleLeftNinth, .middleCenterNinth, .middleRightNinth,
             .bottomLeftNinth, .bottomCenterNinth, .bottomRightNinth:
            return true
        default:
            return false
        }
    }

    public var isMenuVisible: Bool {
        switch self {
        case .largerWidth, .smallerWidth, .largerHeight, .smallerHeight,
             .doubleHeightUp, .doubleHeightDown, .doubleWidthLeft, .doubleWidthRight,
             .halveHeightUp, .halveHeightDown, .halveWidthLeft, .halveWidthRight,
             .cycleStackedWindows, .cycleStackedWindowsBackward, .stackAll,
             .firstVerticalSixth, .secondVerticalSixth, .thirdVerticalSixth,
             .fourthVerticalSixth, .fifthVerticalSixth, .lastVerticalSixth,
             .firstVerticalEighth, .secondVerticalEighth, .thirdVerticalEighth,
             .fourthVerticalEighth, .fifthVerticalEighth, .sixthVerticalEighth,
             .seventhVerticalEighth, .lastVerticalEighth:
            return false
        default:
            return true
        }
    }

    public var isRepeatablePlacement: Bool {
        switch self {
        case .leftHalf, .rightHalf, .topHalf, .bottomHalf, .centerHalf,
             .topLeft, .topRight, .bottomLeft, .bottomRight,
             .firstThird, .centerThird, .lastThird,
             .topLeftSixth, .topCenterSixth, .topRightSixth, .bottomLeftSixth, .bottomCenterSixth, .bottomRightSixth,
             .topLeftEighth, .topCenterLeftEighth, .topCenterRightEighth, .topRightEighth,
             .bottomLeftEighth, .bottomCenterLeftEighth, .bottomCenterRightEighth, .bottomRightEighth,
             .topLeftNinth, .topCenterNinth, .topRightNinth,
             .middleLeftNinth, .middleCenterNinth, .middleRightNinth,
             .bottomLeftNinth, .bottomCenterNinth, .bottomRightNinth,
             .maximize:
            return true
        default:
            return false
        }
    }

    public var isCornerAction: Bool {
        switch self {
        case .topLeft, .topRight, .bottomLeft, .bottomRight:
            return true
        default:
            return false
        }
    }

    public var isHalfAction: Bool {
        switch self {
        case .leftHalf, .rightHalf, .topHalf, .bottomHalf:
            return true
        default:
            return false
        }
    }

    public var displayIndex: Int? {
        switch self {
        case .displayOne: return 0
        case .displayTwo: return 1
        case .displayThree: return 2
        case .displayFour: return 3
        case .displayFive: return 4
        case .displaySix: return 5
        case .displaySeven: return 6
        case .displayEight: return 7
        case .displayNine: return 8
        default: return nil
        }
    }

    /// Actions shown directly in the compact SideClick menu bar submenu.
    public static let menuBarQuickActions: [WindowManagerAction] = [
        .leftHalf, .rightHalf, .centerHalf, .topHalf, .bottomHalf,
        .topLeft, .topRight, .bottomLeft, .bottomRight,
        .firstThird, .centerThird, .lastThird, .firstTwoThirds, .lastTwoThirds,
        .maximize, .almostMaximize, .maximizeHeight, .center, .restore,
        .nextDisplay, .previousDisplay,
        .tileAll, .tileRows, .tileColumns, .cascadeAll, .reverseAll
    ]

    /// Normalized `(0...1)` frame in **top-left origin** coordinates for rendering mini layout glyphs and UI previews.
    public var previewNormalizedRect: CGRect {
        switch self {
        case .leftHalf: return CGRect(x: 0, y: 0, width: 0.5, height: 1)
        case .rightHalf: return CGRect(x: 0.5, y: 0, width: 0.5, height: 1)
        case .centerHalf: return CGRect(x: 0.25, y: 0, width: 0.5, height: 1)
        case .topHalf: return CGRect(x: 0, y: 0, width: 1, height: 0.5)
        case .bottomHalf: return CGRect(x: 0, y: 0.5, width: 1, height: 0.5)

        case .topLeft: return CGRect(x: 0, y: 0, width: 0.5, height: 0.5)
        case .topRight: return CGRect(x: 0.5, y: 0, width: 0.5, height: 0.5)
        case .bottomLeft: return CGRect(x: 0, y: 0.5, width: 0.5, height: 0.5)
        case .bottomRight: return CGRect(x: 0.5, y: 0.5, width: 0.5, height: 0.5)

        case .maximize: return CGRect(x: 0, y: 0, width: 1, height: 1)
        case .almostMaximize: return CGRect(x: 0.05, y: 0.05, width: 0.9, height: 0.9)
        case .maximizeHeight: return CGRect(x: 0.2, y: 0, width: 0.6, height: 1)
        case .larger: return CGRect(x: 0.12, y: 0.12, width: 0.76, height: 0.76)
        case .smaller: return CGRect(x: 0.24, y: 0.24, width: 0.52, height: 0.52)
        case .center: return CGRect(x: 0.2, y: 0.18, width: 0.6, height: 0.64)
        case .centerProminently: return CGRect(x: 0.12, y: 0.1, width: 0.76, height: 0.8)
        case .restore: return CGRect(x: 0.22, y: 0.22, width: 0.56, height: 0.56)

        case .nextDisplay: return CGRect(x: 0.55, y: 0.15, width: 0.4, height: 0.7)
        case .previousDisplay: return CGRect(x: 0.05, y: 0.15, width: 0.4, height: 0.7)

        case .firstThird: return CGRect(x: 0, y: 0, width: 1.0 / 3.0, height: 1)
        case .centerThird: return CGRect(x: 1.0 / 3.0, y: 0, width: 1.0 / 3.0, height: 1)
        case .lastThird: return CGRect(x: 2.0 / 3.0, y: 0, width: 1.0 / 3.0, height: 1)
        case .firstTwoThirds: return CGRect(x: 0, y: 0, width: 2.0 / 3.0, height: 1)
        case .centerTwoThirds: return CGRect(x: 1.0 / 6.0, y: 0, width: 2.0 / 3.0, height: 1)
        case .lastTwoThirds: return CGRect(x: 1.0 / 3.0, y: 0, width: 2.0 / 3.0, height: 1)

        case .firstFourth: return CGRect(x: 0, y: 0, width: 0.25, height: 1)
        case .secondFourth: return CGRect(x: 0.25, y: 0, width: 0.25, height: 1)
        case .thirdFourth: return CGRect(x: 0.5, y: 0, width: 0.25, height: 1)
        case .lastFourth: return CGRect(x: 0.75, y: 0, width: 0.25, height: 1)
        case .firstThreeFourths: return CGRect(x: 0, y: 0, width: 0.75, height: 1)
        case .centerThreeFourths: return CGRect(x: 0.125, y: 0, width: 0.75, height: 1)
        case .lastThreeFourths: return CGRect(x: 0.25, y: 0, width: 0.75, height: 1)

        case .topLeftSixth: return Self.grid(col: 0, row: 0, cols: 3, rows: 2)
        case .topCenterSixth: return Self.grid(col: 1, row: 0, cols: 3, rows: 2)
        case .topRightSixth: return Self.grid(col: 2, row: 0, cols: 3, rows: 2)
        case .bottomLeftSixth: return Self.grid(col: 0, row: 1, cols: 3, rows: 2)
        case .bottomCenterSixth: return Self.grid(col: 1, row: 1, cols: 3, rows: 2)
        case .bottomRightSixth: return Self.grid(col: 2, row: 1, cols: 3, rows: 2)

        case .moveLeft: return CGRect(x: 0.08, y: 0.25, width: 0.45, height: 0.5)
        case .moveRight: return CGRect(x: 0.47, y: 0.25, width: 0.45, height: 0.5)
        case .moveUp: return CGRect(x: 0.25, y: 0.08, width: 0.5, height: 0.45)
        case .moveDown: return CGRect(x: 0.25, y: 0.47, width: 0.5, height: 0.45)

        case .tileAll, .tileActiveApp, .tileRows, .tileColumns:
            return CGRect(x: 0, y: 0, width: 0.5, height: 0.5)
        case .cascadeAll, .cascadeActiveApp:
            return CGRect(x: 0.1, y: 0.1, width: 0.55, height: 0.55)
        case .reverseAll:
            return CGRect(x: 0.2, y: 0.2, width: 0.6, height: 0.6)
        case .stackAll, .cycleStackedWindows, .cycleStackedWindowsBackward:
            return CGRect(x: 0.04, y: 0.04, width: 0.62, height: 0.62)

        case .largerWidth: return CGRect(x: 0.08, y: 0.22, width: 0.84, height: 0.56)
        case .smallerWidth: return CGRect(x: 0.28, y: 0.22, width: 0.44, height: 0.56)
        case .largerHeight: return CGRect(x: 0.22, y: 0.06, width: 0.56, height: 0.88)
        case .smallerHeight: return CGRect(x: 0.22, y: 0.28, width: 0.56, height: 0.44)
        case .doubleHeightUp: return CGRect(x: 0.2, y: 0.04, width: 0.6, height: 0.86)
        case .doubleHeightDown: return CGRect(x: 0.2, y: 0.1, width: 0.6, height: 0.86)
        case .doubleWidthLeft: return CGRect(x: 0.04, y: 0.2, width: 0.86, height: 0.6)
        case .doubleWidthRight: return CGRect(x: 0.1, y: 0.2, width: 0.86, height: 0.6)
        case .halveHeightUp: return CGRect(x: 0.2, y: 0.1, width: 0.6, height: 0.35)
        case .halveHeightDown: return CGRect(x: 0.2, y: 0.55, width: 0.6, height: 0.35)
        case .halveWidthLeft: return CGRect(x: 0.1, y: 0.2, width: 0.35, height: 0.6)
        case .halveWidthRight: return CGRect(x: 0.55, y: 0.2, width: 0.35, height: 0.6)

        case .topVerticalThird: return CGRect(x: 0, y: 0, width: 1, height: 1.0 / 3.0)
        case .middleVerticalThird: return CGRect(x: 0, y: 1.0 / 3.0, width: 1, height: 1.0 / 3.0)
        case .bottomVerticalThird: return CGRect(x: 0, y: 2.0 / 3.0, width: 1, height: 1.0 / 3.0)
        case .topVerticalTwoThirds: return CGRect(x: 0, y: 0, width: 1, height: 2.0 / 3.0)
        case .bottomVerticalTwoThirds: return CGRect(x: 0, y: 1.0 / 3.0, width: 1, height: 2.0 / 3.0)

        case .topLeftThird: return CGRect(x: 0, y: 0, width: 1.0 / 3.0, height: 0.5)
        case .topRightThird: return CGRect(x: 2.0 / 3.0, y: 0, width: 1.0 / 3.0, height: 0.5)
        case .bottomLeftThird: return CGRect(x: 0, y: 0.5, width: 1.0 / 3.0, height: 0.5)
        case .bottomRightThird: return CGRect(x: 2.0 / 3.0, y: 0.5, width: 1.0 / 3.0, height: 0.5)

        case .firstVerticalSixth: return Self.grid(col: 0, row: 0, cols: 1, rows: 6)
        case .secondVerticalSixth: return Self.grid(col: 0, row: 1, cols: 1, rows: 6)
        case .thirdVerticalSixth: return Self.grid(col: 0, row: 2, cols: 1, rows: 6)
        case .fourthVerticalSixth: return Self.grid(col: 0, row: 3, cols: 1, rows: 6)
        case .fifthVerticalSixth: return Self.grid(col: 0, row: 4, cols: 1, rows: 6)
        case .lastVerticalSixth: return Self.grid(col: 0, row: 5, cols: 1, rows: 6)

        case .topLeftEighth: return Self.grid(col: 0, row: 0, cols: 4, rows: 2)
        case .topCenterLeftEighth: return Self.grid(col: 1, row: 0, cols: 4, rows: 2)
        case .topCenterRightEighth: return Self.grid(col: 2, row: 0, cols: 4, rows: 2)
        case .topRightEighth: return Self.grid(col: 3, row: 0, cols: 4, rows: 2)
        case .bottomLeftEighth: return Self.grid(col: 0, row: 1, cols: 4, rows: 2)
        case .bottomCenterLeftEighth: return Self.grid(col: 1, row: 1, cols: 4, rows: 2)
        case .bottomCenterRightEighth: return Self.grid(col: 2, row: 1, cols: 4, rows: 2)
        case .bottomRightEighth: return Self.grid(col: 3, row: 1, cols: 4, rows: 2)

        case .firstVerticalEighth: return Self.grid(col: 0, row: 0, cols: 1, rows: 8)
        case .secondVerticalEighth: return Self.grid(col: 0, row: 1, cols: 1, rows: 8)
        case .thirdVerticalEighth: return Self.grid(col: 0, row: 2, cols: 1, rows: 8)
        case .fourthVerticalEighth: return Self.grid(col: 0, row: 3, cols: 1, rows: 8)
        case .fifthVerticalEighth: return Self.grid(col: 0, row: 4, cols: 1, rows: 8)
        case .sixthVerticalEighth: return Self.grid(col: 0, row: 5, cols: 1, rows: 8)
        case .seventhVerticalEighth: return Self.grid(col: 0, row: 6, cols: 1, rows: 8)
        case .lastVerticalEighth: return Self.grid(col: 0, row: 7, cols: 1, rows: 8)

        case .topLeftNinth: return Self.grid(col: 0, row: 0, cols: 3, rows: 3)
        case .topCenterNinth: return Self.grid(col: 1, row: 0, cols: 3, rows: 3)
        case .topRightNinth: return Self.grid(col: 2, row: 0, cols: 3, rows: 3)
        case .middleLeftNinth: return Self.grid(col: 0, row: 1, cols: 3, rows: 3)
        case .middleCenterNinth: return Self.grid(col: 1, row: 1, cols: 3, rows: 3)
        case .middleRightNinth: return Self.grid(col: 2, row: 1, cols: 3, rows: 3)
        case .bottomLeftNinth: return Self.grid(col: 0, row: 2, cols: 3, rows: 3)
        case .bottomCenterNinth: return Self.grid(col: 1, row: 2, cols: 3, rows: 3)
        case .bottomRightNinth: return Self.grid(col: 2, row: 2, cols: 3, rows: 3)

        case .topLeftTwelfth: return Self.grid(col: 0, row: 0, cols: 4, rows: 3)
        case .topCenterLeftTwelfth: return Self.grid(col: 1, row: 0, cols: 4, rows: 3)
        case .topCenterRightTwelfth: return Self.grid(col: 2, row: 0, cols: 4, rows: 3)
        case .topRightTwelfth: return Self.grid(col: 3, row: 0, cols: 4, rows: 3)
        case .middleLeftTwelfth: return Self.grid(col: 0, row: 1, cols: 4, rows: 3)
        case .middleCenterLeftTwelfth: return Self.grid(col: 1, row: 1, cols: 4, rows: 3)
        case .middleCenterRightTwelfth: return Self.grid(col: 2, row: 1, cols: 4, rows: 3)
        case .middleRightTwelfth: return Self.grid(col: 3, row: 1, cols: 4, rows: 3)
        case .bottomLeftTwelfth: return Self.grid(col: 0, row: 2, cols: 4, rows: 3)
        case .bottomCenterLeftTwelfth: return Self.grid(col: 1, row: 2, cols: 4, rows: 3)
        case .bottomCenterRightTwelfth: return Self.grid(col: 2, row: 2, cols: 4, rows: 3)
        case .bottomRightTwelfth: return Self.grid(col: 3, row: 2, cols: 4, rows: 3)

        case .topLeftSixteenth: return Self.grid(col: 0, row: 0, cols: 4, rows: 4)
        case .topCenterLeftSixteenth: return Self.grid(col: 1, row: 0, cols: 4, rows: 4)
        case .topCenterRightSixteenth: return Self.grid(col: 2, row: 0, cols: 4, rows: 4)
        case .topRightSixteenth: return Self.grid(col: 3, row: 0, cols: 4, rows: 4)
        case .upperMiddleLeftSixteenth: return Self.grid(col: 0, row: 1, cols: 4, rows: 4)
        case .upperMiddleCenterLeftSixteenth: return Self.grid(col: 1, row: 1, cols: 4, rows: 4)
        case .upperMiddleCenterRightSixteenth: return Self.grid(col: 2, row: 1, cols: 4, rows: 4)
        case .upperMiddleRightSixteenth: return Self.grid(col: 3, row: 1, cols: 4, rows: 4)
        case .lowerMiddleLeftSixteenth: return Self.grid(col: 0, row: 2, cols: 4, rows: 4)
        case .lowerMiddleCenterLeftSixteenth: return Self.grid(col: 1, row: 2, cols: 4, rows: 4)
        case .lowerMiddleCenterRightSixteenth: return Self.grid(col: 2, row: 2, cols: 4, rows: 4)
        case .lowerMiddleRightSixteenth: return Self.grid(col: 3, row: 2, cols: 4, rows: 4)
        case .bottomLeftSixteenth: return Self.grid(col: 0, row: 3, cols: 4, rows: 4)
        case .bottomCenterLeftSixteenth: return Self.grid(col: 1, row: 3, cols: 4, rows: 4)
        case .bottomCenterRightSixteenth: return Self.grid(col: 2, row: 3, cols: 4, rows: 4)
        case .bottomRightSixteenth: return Self.grid(col: 3, row: 3, cols: 4, rows: 4)

        case .displayOne, .displayTwo, .displayThree, .displayFour, .displayFive,
             .displaySix, .displaySeven, .displayEight, .displayNine:
            return CGRect(x: 0.15, y: 0.15, width: 0.7, height: 0.7)

        case .leftTodo: return CGRect(x: 0, y: 0, width: 0.28, height: 1)
        case .rightTodo: return CGRect(x: 0.72, y: 0, width: 0.28, height: 1)
        }
    }

    private static func grid(col: Int, row: Int, cols: Int, rows: Int) -> CGRect {
        let w = 1.0 / CGFloat(cols)
        let h = 1.0 / CGFloat(rows)
        return CGRect(x: CGFloat(col) * w, y: CGFloat(row) * h, width: w, height: h)
    }

    public static func actions(in group: WindowManagerActionGroup) -> [WindowManagerAction] {
        allCases.filter { $0.group == group }
    }

    public static func groups(in tier: WindowManagerActionTier) -> [WindowManagerActionGroup] {
        WindowManagerActionGroup.allCases.filter { $0.tier == tier }
    }
}
