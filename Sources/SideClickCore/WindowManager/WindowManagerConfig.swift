import Carbon.HIToolbox
import Foundation

public enum WindowRepeatMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case resize
    case acrossMonitor
    case none
    case acrossAndResize

    public var id: String { rawValue }

    public var resizes: Bool {
        self == .resize || self == .acrossAndResize
    }

    public var movesAcrossMonitor: Bool {
        self == .acrossMonitor || self == .acrossAndResize
    }
}

public enum WindowCycleFraction: String, Codable, CaseIterable, Identifiable, Sendable {
    case half
    case twoThirds
    case oneThird
    case threeFourths
    case oneFourth
    case oneSixth
    case oneEighth

    public var id: String { rawValue }

    public var ratio: CGFloat {
        switch self {
        case .half: return 1.0 / 2.0
        case .twoThirds: return 2.0 / 3.0
        case .oneThird: return 1.0 / 3.0
        case .threeFourths: return 3.0 / 4.0
        case .oneFourth: return 1.0 / 4.0
        case .oneSixth: return 1.0 / 6.0
        case .oneEighth: return 1.0 / 8.0
        }
    }

    public var percent: Int {
        switch self {
        case .half: return 50
        case .twoThirds: return 67
        case .oneThird: return 33
        case .threeFourths: return 75
        case .oneFourth: return 25
        case .oneSixth: return 17
        case .oneEighth: return 13
        }
    }

    public var shortLabel: String {
        switch self {
        case .half: return "1/2"
        case .twoThirds: return "2/3"
        case .oneThird: return "1/3"
        case .threeFourths: return "3/4"
        case .oneFourth: return "1/4"
        case .oneSixth: return "1/6"
        case .oneEighth: return "1/8"
        }
    }

    public static let ordered: [WindowCycleFraction] = [
        .oneEighth, .oneSixth, .oneFourth, .oneThird, .half, .twoThirds, .threeFourths
    ]
}

public enum CornerCycleExpansion: String, Codable, CaseIterable, Identifiable, Sendable {
    case horizontal
    case vertical
    case displayOrientation

    public var id: String { rawValue }
}

public enum WindowFootprintStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case liquidGlass
    case frosted
    case solid

    public var id: String { rawValue }
}

public enum WindowFootprintAppearance: String, Codable, CaseIterable, Identifiable, Sendable {
    case system
    case light
    case dark

    public var id: String { rawValue }
}

public enum SnapEdgeDirection: String, Codable, CaseIterable, Identifiable, Sendable {
    case topLeft
    case top
    case topRight
    case left
    case right
    case bottomLeft
    case bottom
    case bottomRight

    public var id: String { rawValue }
}

public enum SnapDisplayOrientation: String, Codable, CaseIterable, Identifiable, Sendable {
    case landscape
    case portrait

    public var id: String { rawValue }
}

public enum CompoundSnapKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case leftTopBottomHalf
    case rightTopBottomHalf
    case thirds
    case portraitThirdsSide
    case halves
    case topSixths
    case bottomSixths
    case fourths
    case portraitTopBottomHalves
    case topEighths
    case bottomEighths

    public var id: String { rawValue }

    public var compatibleDirections: [SnapEdgeDirection] {
        switch self {
        case .leftTopBottomHalf, .rightTopBottomHalf:
            return self == .leftTopBottomHalf ? [.left] : [.right]
        case .thirds, .fourths:
            return [.top, .bottom]
        case .portraitThirdsSide, .portraitTopBottomHalves:
            return [.left, .right]
        case .halves:
            return [.top, .bottom]
        case .topSixths, .topEighths:
            return [.top]
        case .bottomSixths, .bottomEighths:
            return [.bottom]
        }
    }

    public var compatibleOrientations: [SnapDisplayOrientation] {
        switch self {
        case .leftTopBottomHalf, .rightTopBottomHalf, .halves:
            return [.landscape, .portrait]
        case .portraitThirdsSide, .portraitTopBottomHalves:
            return [.portrait]
        case .thirds, .topSixths, .bottomSixths, .fourths, .topEighths, .bottomEighths:
            return [.landscape]
        }
    }
}

public enum SnapZoneAssignment: Codable, Equatable, Hashable, Sendable {
    case none
    case action(WindowManagerAction)
    case compound(CompoundSnapKind)

    private enum CodingKeys: String, CodingKey {
        case kind
        case action
        case compound
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let kind = try container.decodeIfPresent(String.self, forKey: .kind) ?? "none"
        switch kind {
        case "action":
            if let action = try container.decodeIfPresent(WindowManagerAction.self, forKey: .action) {
                self = .action(action)
            } else {
                self = .none
            }
        case "compound":
            if let compound = try container.decodeIfPresent(CompoundSnapKind.self, forKey: .compound) {
                self = .compound(compound)
            } else {
                self = .none
            }
        default:
            self = .none
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .none:
            try container.encode("none", forKey: .kind)
        case .action(let action):
            try container.encode("action", forKey: .kind)
            try container.encode(action, forKey: .action)
        case .compound(let compound):
            try container.encode("compound", forKey: .kind)
            try container.encode(compound, forKey: .compound)
        }
    }
}

public enum TodoWidthUnit: String, Codable, CaseIterable, Identifiable, Sendable {
    case pixels
    case percent

    public var id: String { rawValue }
}

public enum TodoSide: String, Codable, CaseIterable, Identifiable, Sendable {
    case left
    case right

    public var id: String { rawValue }
}

public enum WindowShortcutPreset: String, Codable, CaseIterable, Identifiable, Sendable {
    case standard
    case classic
    case empty

    public var id: String { rawValue }
}

/// Persisted configuration for SideClick's clean-room Window Manager workspace.
/// Defaults to OFF (`isEnabled = false`) and empty shortcuts (`[:]`) per user decision.
public struct WindowManagerConfig: Codable, Equatable, Sendable {
    // Master toggle (OFF by default)
    public var isEnabled: Bool

    // Shortcuts (empty by default; presets available via 1-click UI)
    public var shortcuts: [WindowManagerAction: KeyCombo]
    public var allowAnyShortcut: Bool

    // Drag-to-Snap & Footprint Preview
    public var dragSnapEnabled: Bool
    public var unsnapRestore: Bool
    public var unsnapRestoreFromSizeChange: Bool
    public var snapBeforeReachingEdges: Bool
    public var snapEdgeMarginPx: Int
    public var hapticFeedbackOnSnap: Bool
    public var animateFootprint: Bool
    public var footprintStyle: WindowFootprintStyle
    public var footprintAppearance: WindowFootprintAppearance
    public var footprintOpacity: Double
    public var footprintBorderWidth: Double
    public var preventMissionControlDrag: Bool
    public var landscapeSnapAreas: [SnapEdgeDirection: SnapZoneAssignment]
    public var portraitSnapAreas: [SnapEdgeDirection: SnapZoneAssignment]

    // Repeated commands & Cycling
    public var repeatMode: WindowRepeatMode
    public var cycleFractions: [WindowCycleFraction]
    public var cornerCycleExpansion: CornerCycleExpansion
    public var cooperativeCornerResize: Bool

    // Gaps & Split Ratios
    public var gapSizePx: Double
    public var skipTopGap: Bool
    public var horizontalSplitRatioPercent: Int
    public var verticalSplitRatioPercent: Int

    // Maximize & Title Bar / Green Button
    public var doubleClickTitleBar: Bool
    public var repeatedMaximizeRestores: Bool
    public var greenButtonMaximizes: Bool

    // Multi-Display
    public var useCursorScreenDetection: Bool
    public var moveCursorAcrossDisplays: Bool
    public var preserveMaximizeAcrossDisplays: Bool
    public var centerAcrossDisplays: Bool

    // Stacked Windows & Stack Badge
    public var cyclingOverlapOffset: Bool
    public var stackSameSizeOnly: Bool
    public var stackBadgeEnabled: Bool
    public var stackListLeaveDelaySec: Double
    public var stackBadgeToggleShortcut: KeyCombo?

    // Todo Mode
    public var todoModeEnabled: Bool
    public var todoAppBundleID: String?
    public var todoAppName: String?
    public var todoWidth: Double
    public var todoWidthUnit: TodoWidthUnit
    public var todoSide: TodoSide
    public var todoToggleShortcut: KeyCombo?
    public var todoReflowShortcut: KeyCombo?

    // Layout Helper
    public var layoutHelperEnabled: Bool
    public var layoutHelperForKeyboard: Bool
    public var layoutHelperDenseGrids: Bool

    // Stage Manager
    public var stageManagerReservePx: Double

    // Extras & Sizing Steps
    public var animateWindows: Bool
    public var halvesPreserveOtherAxisSize: Bool
    public var fitBesideSnappedWindows: Bool
    public var showMinimumSizeWarning: Bool
    public var showExtraInMenu: Bool
    public var mouseShortcutsUseWindowUnderCursor: Bool
    public var combinedDisplayMode: Bool
    public var widthStepPx: Int
    public var tileGridRows: Int
    public var tileGridColumns: Int
    public var almostMaximizeWidthPercent: Int
    public var almostMaximizeHeightPercent: Int

    // App Exclusions
    public var ignoredAppBundleIDs: [String]
    public var ignoreDragSnapForIgnoredApps: Bool

    public static let defaultLandscapeSnapAreas: [SnapEdgeDirection: SnapZoneAssignment] = [
        .topLeft: .action(.topLeft),
        .top: .action(.maximize),
        .topRight: .action(.topRight),
        .left: .compound(.leftTopBottomHalf),
        .right: .compound(.rightTopBottomHalf),
        .bottomLeft: .action(.bottomLeft),
        .bottom: .compound(.thirds),
        .bottomRight: .action(.bottomRight)
    ]

    public static let defaultPortraitSnapAreas: [SnapEdgeDirection: SnapZoneAssignment] = [
        .topLeft: .action(.topLeft),
        .top: .action(.maximize),
        .topRight: .action(.topRight),
        .left: .compound(.portraitThirdsSide),
        .right: .compound(.portraitThirdsSide),
        .bottomLeft: .action(.bottomLeft),
        .bottom: .compound(.portraitTopBottomHalves),
        .bottomRight: .action(.bottomRight)
    ]

    public static let defaultCycleFractions: [WindowCycleFraction] = [
        .half, .twoThirds, .oneThird
    ]

    public init(
        isEnabled: Bool = false,
        shortcuts: [WindowManagerAction: KeyCombo] = [:],
        allowAnyShortcut: Bool = false,
        dragSnapEnabled: Bool = true,
        unsnapRestore: Bool = true,
        unsnapRestoreFromSizeChange: Bool = false,
        snapBeforeReachingEdges: Bool = true,
        snapEdgeMarginPx: Int = 20,
        hapticFeedbackOnSnap: Bool = false,
        animateFootprint: Bool = true,
        footprintStyle: WindowFootprintStyle = .liquidGlass,
        footprintAppearance: WindowFootprintAppearance = .system,
        footprintOpacity: Double = 0.28,
        footprintBorderWidth: Double = 1.0,
        preventMissionControlDrag: Bool = false,
        landscapeSnapAreas: [SnapEdgeDirection: SnapZoneAssignment] = WindowManagerConfig.defaultLandscapeSnapAreas,
        portraitSnapAreas: [SnapEdgeDirection: SnapZoneAssignment] = WindowManagerConfig.defaultPortraitSnapAreas,
        repeatMode: WindowRepeatMode = .resize,
        cycleFractions: [WindowCycleFraction] = WindowManagerConfig.defaultCycleFractions,
        cornerCycleExpansion: CornerCycleExpansion = .horizontal,
        cooperativeCornerResize: Bool = false,
        gapSizePx: Double = 0,
        skipTopGap: Bool = false,
        horizontalSplitRatioPercent: Int = 50,
        verticalSplitRatioPercent: Int = 50,
        doubleClickTitleBar: Bool = false,
        repeatedMaximizeRestores: Bool = true,
        greenButtonMaximizes: Bool = false,
        useCursorScreenDetection: Bool = false,
        moveCursorAcrossDisplays: Bool = false,
        preserveMaximizeAcrossDisplays: Bool = false,
        centerAcrossDisplays: Bool = false,
        cyclingOverlapOffset: Bool = false,
        stackSameSizeOnly: Bool = true,
        stackBadgeEnabled: Bool = false,
        stackListLeaveDelaySec: Double = 0.25,
        stackBadgeToggleShortcut: KeyCombo? = nil,
        todoModeEnabled: Bool = false,
        todoAppBundleID: String? = nil,
        todoAppName: String? = nil,
        todoWidth: Double = 400,
        todoWidthUnit: TodoWidthUnit = .pixels,
        todoSide: TodoSide = .right,
        todoToggleShortcut: KeyCombo? = nil,
        todoReflowShortcut: KeyCombo? = nil,
        layoutHelperEnabled: Bool = false,
        layoutHelperForKeyboard: Bool = false,
        layoutHelperDenseGrids: Bool = false,
        stageManagerReservePx: Double = 190,
        animateWindows: Bool = true,
        halvesPreserveOtherAxisSize: Bool = false,
        fitBesideSnappedWindows: Bool = true,
        showMinimumSizeWarning: Bool = true,
        showExtraInMenu: Bool = false,
        mouseShortcutsUseWindowUnderCursor: Bool = true,
        combinedDisplayMode: Bool = false,
        widthStepPx: Int = 30,
        tileGridRows: Int = 2,
        tileGridColumns: Int = 2,
        almostMaximizeWidthPercent: Int = 90,
        almostMaximizeHeightPercent: Int = 90,
        ignoredAppBundleIDs: [String] = [],
        ignoreDragSnapForIgnoredApps: Bool = true
    ) {
        self.isEnabled = isEnabled
        self.shortcuts = shortcuts
        self.allowAnyShortcut = allowAnyShortcut
        self.dragSnapEnabled = dragSnapEnabled
        self.unsnapRestore = unsnapRestore
        self.unsnapRestoreFromSizeChange = unsnapRestoreFromSizeChange
        self.snapBeforeReachingEdges = snapBeforeReachingEdges
        self.snapEdgeMarginPx = snapEdgeMarginPx
        self.hapticFeedbackOnSnap = hapticFeedbackOnSnap
        self.animateFootprint = animateFootprint
        self.footprintStyle = footprintStyle
        self.footprintAppearance = footprintAppearance
        self.footprintOpacity = footprintOpacity
        self.footprintBorderWidth = footprintBorderWidth
        self.preventMissionControlDrag = preventMissionControlDrag
        self.landscapeSnapAreas = landscapeSnapAreas
        self.portraitSnapAreas = portraitSnapAreas
        self.repeatMode = repeatMode
        self.cycleFractions = cycleFractions
        self.cornerCycleExpansion = cornerCycleExpansion
        self.cooperativeCornerResize = cooperativeCornerResize
        self.gapSizePx = gapSizePx
        self.skipTopGap = skipTopGap
        self.horizontalSplitRatioPercent = horizontalSplitRatioPercent
        self.verticalSplitRatioPercent = verticalSplitRatioPercent
        self.doubleClickTitleBar = doubleClickTitleBar
        self.repeatedMaximizeRestores = repeatedMaximizeRestores
        self.greenButtonMaximizes = greenButtonMaximizes
        self.useCursorScreenDetection = useCursorScreenDetection
        self.moveCursorAcrossDisplays = moveCursorAcrossDisplays
        self.preserveMaximizeAcrossDisplays = preserveMaximizeAcrossDisplays
        self.centerAcrossDisplays = centerAcrossDisplays
        self.cyclingOverlapOffset = cyclingOverlapOffset
        self.stackSameSizeOnly = stackSameSizeOnly
        self.stackBadgeEnabled = stackBadgeEnabled
        self.stackListLeaveDelaySec = stackListLeaveDelaySec
        self.stackBadgeToggleShortcut = stackBadgeToggleShortcut
        self.todoModeEnabled = todoModeEnabled
        self.todoAppBundleID = todoAppBundleID
        self.todoAppName = todoAppName
        self.todoWidth = todoWidth
        self.todoWidthUnit = todoWidthUnit
        self.todoSide = todoSide
        self.todoToggleShortcut = todoToggleShortcut
        self.todoReflowShortcut = todoReflowShortcut
        self.layoutHelperEnabled = layoutHelperEnabled
        self.layoutHelperForKeyboard = layoutHelperForKeyboard
        self.layoutHelperDenseGrids = layoutHelperDenseGrids
        self.stageManagerReservePx = stageManagerReservePx
        self.animateWindows = animateWindows
        self.halvesPreserveOtherAxisSize = halvesPreserveOtherAxisSize
        self.fitBesideSnappedWindows = fitBesideSnappedWindows
        self.showMinimumSizeWarning = showMinimumSizeWarning
        self.showExtraInMenu = showExtraInMenu
        self.mouseShortcutsUseWindowUnderCursor = mouseShortcutsUseWindowUnderCursor
        self.combinedDisplayMode = combinedDisplayMode
        self.widthStepPx = widthStepPx
        self.tileGridRows = tileGridRows
        self.tileGridColumns = tileGridColumns
        self.almostMaximizeWidthPercent = almostMaximizeWidthPercent
        self.almostMaximizeHeightPercent = almostMaximizeHeightPercent
        self.ignoredAppBundleIDs = ignoredAppBundleIDs
        self.ignoreDragSnapForIgnoredApps = ignoreDragSnapForIgnoredApps
    }

    private enum CodingKeys: String, CodingKey {
        case isEnabled, shortcuts, allowAnyShortcut
        case dragSnapEnabled, unsnapRestore, unsnapRestoreFromSizeChange
        case snapBeforeReachingEdges, snapEdgeMarginPx, hapticFeedbackOnSnap
        case animateFootprint, footprintStyle, footprintAppearance
        case footprintOpacity, footprintBorderWidth, preventMissionControlDrag
        case landscapeSnapAreas, portraitSnapAreas
        case repeatMode, cycleFractions, cornerCycleExpansion, cooperativeCornerResize
        case gapSizePx, skipTopGap, horizontalSplitRatioPercent, verticalSplitRatioPercent
        case doubleClickTitleBar, repeatedMaximizeRestores, greenButtonMaximizes
        case useCursorScreenDetection, moveCursorAcrossDisplays
        case preserveMaximizeAcrossDisplays, centerAcrossDisplays
        case cyclingOverlapOffset, stackSameSizeOnly, stackBadgeEnabled, stackListLeaveDelaySec, stackBadgeToggleShortcut
        case todoModeEnabled, todoAppBundleID, todoAppName, todoWidth, todoWidthUnit
        case todoSide, todoToggleShortcut, todoReflowShortcut
        case layoutHelperEnabled, layoutHelperForKeyboard, layoutHelperDenseGrids
        case stageManagerReservePx
        case animateWindows, halvesPreserveOtherAxisSize, fitBesideSnappedWindows
        case showMinimumSizeWarning, showExtraInMenu, mouseShortcutsUseWindowUnderCursor
        case combinedDisplayMode, widthStepPx, tileGridRows, tileGridColumns
        case almostMaximizeWidthPercent, almostMaximizeHeightPercent
        case ignoredAppBundleIDs, ignoreDragSnapForIgnoredApps
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = WindowManagerConfig()
        isEnabled = try c.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? d.isEnabled
        if let rawDict = try c.decodeIfPresent([String: KeyCombo].self, forKey: .shortcuts) {
            var parsed: [WindowManagerAction: KeyCombo] = [:]
            for (k, v) in rawDict {
                if let action = WindowManagerAction(rawValue: k) {
                    parsed[action] = v
                }
            }
            shortcuts = parsed
        } else {
            shortcuts = d.shortcuts
        }
        allowAnyShortcut = try c.decodeIfPresent(Bool.self, forKey: .allowAnyShortcut) ?? d.allowAnyShortcut
        dragSnapEnabled = try c.decodeIfPresent(Bool.self, forKey: .dragSnapEnabled) ?? d.dragSnapEnabled
        unsnapRestore = try c.decodeIfPresent(Bool.self, forKey: .unsnapRestore) ?? d.unsnapRestore
        unsnapRestoreFromSizeChange = try c.decodeIfPresent(Bool.self, forKey: .unsnapRestoreFromSizeChange) ?? d.unsnapRestoreFromSizeChange
        snapBeforeReachingEdges = try c.decodeIfPresent(Bool.self, forKey: .snapBeforeReachingEdges) ?? d.snapBeforeReachingEdges
        snapEdgeMarginPx = try c.decodeIfPresent(Int.self, forKey: .snapEdgeMarginPx) ?? d.snapEdgeMarginPx
        hapticFeedbackOnSnap = try c.decodeIfPresent(Bool.self, forKey: .hapticFeedbackOnSnap) ?? d.hapticFeedbackOnSnap
        animateFootprint = try c.decodeIfPresent(Bool.self, forKey: .animateFootprint) ?? d.animateFootprint
        footprintStyle = try c.decodeIfPresent(WindowFootprintStyle.self, forKey: .footprintStyle) ?? d.footprintStyle
        footprintAppearance = try c.decodeIfPresent(WindowFootprintAppearance.self, forKey: .footprintAppearance) ?? d.footprintAppearance
        footprintOpacity = try c.decodeIfPresent(Double.self, forKey: .footprintOpacity) ?? d.footprintOpacity
        footprintBorderWidth = try c.decodeIfPresent(Double.self, forKey: .footprintBorderWidth) ?? d.footprintBorderWidth
        preventMissionControlDrag = try c.decodeIfPresent(Bool.self, forKey: .preventMissionControlDrag) ?? d.preventMissionControlDrag
        if let rawLand = try c.decodeIfPresent([String: SnapZoneAssignment].self, forKey: .landscapeSnapAreas) {
            var parsed: [SnapEdgeDirection: SnapZoneAssignment] = [:]
            for (k, v) in rawLand {
                if let dir = SnapEdgeDirection(rawValue: k) { parsed[dir] = v }
            }
            landscapeSnapAreas = parsed.isEmpty ? d.landscapeSnapAreas : parsed
        } else {
            landscapeSnapAreas = d.landscapeSnapAreas
        }
        if let rawPort = try c.decodeIfPresent([String: SnapZoneAssignment].self, forKey: .portraitSnapAreas) {
            var parsed: [SnapEdgeDirection: SnapZoneAssignment] = [:]
            for (k, v) in rawPort {
                if let dir = SnapEdgeDirection(rawValue: k) { parsed[dir] = v }
            }
            portraitSnapAreas = parsed.isEmpty ? d.portraitSnapAreas : parsed
        } else {
            portraitSnapAreas = d.portraitSnapAreas
        }
        repeatMode = try c.decodeIfPresent(WindowRepeatMode.self, forKey: .repeatMode) ?? d.repeatMode
        cycleFractions = try c.decodeIfPresent([WindowCycleFraction].self, forKey: .cycleFractions) ?? d.cycleFractions
        cornerCycleExpansion = try c.decodeIfPresent(CornerCycleExpansion.self, forKey: .cornerCycleExpansion) ?? d.cornerCycleExpansion
        cooperativeCornerResize = try c.decodeIfPresent(Bool.self, forKey: .cooperativeCornerResize) ?? d.cooperativeCornerResize
        gapSizePx = try c.decodeIfPresent(Double.self, forKey: .gapSizePx) ?? d.gapSizePx
        skipTopGap = try c.decodeIfPresent(Bool.self, forKey: .skipTopGap) ?? d.skipTopGap
        horizontalSplitRatioPercent = try c.decodeIfPresent(Int.self, forKey: .horizontalSplitRatioPercent) ?? d.horizontalSplitRatioPercent
        verticalSplitRatioPercent = try c.decodeIfPresent(Int.self, forKey: .verticalSplitRatioPercent) ?? d.verticalSplitRatioPercent
        doubleClickTitleBar = try c.decodeIfPresent(Bool.self, forKey: .doubleClickTitleBar) ?? d.doubleClickTitleBar
        repeatedMaximizeRestores = try c.decodeIfPresent(Bool.self, forKey: .repeatedMaximizeRestores) ?? d.repeatedMaximizeRestores
        greenButtonMaximizes = try c.decodeIfPresent(Bool.self, forKey: .greenButtonMaximizes) ?? d.greenButtonMaximizes
        useCursorScreenDetection = try c.decodeIfPresent(Bool.self, forKey: .useCursorScreenDetection) ?? d.useCursorScreenDetection
        moveCursorAcrossDisplays = try c.decodeIfPresent(Bool.self, forKey: .moveCursorAcrossDisplays) ?? d.moveCursorAcrossDisplays
        preserveMaximizeAcrossDisplays = try c.decodeIfPresent(Bool.self, forKey: .preserveMaximizeAcrossDisplays) ?? d.preserveMaximizeAcrossDisplays
        centerAcrossDisplays = try c.decodeIfPresent(Bool.self, forKey: .centerAcrossDisplays) ?? d.centerAcrossDisplays
        cyclingOverlapOffset = try c.decodeIfPresent(Bool.self, forKey: .cyclingOverlapOffset) ?? d.cyclingOverlapOffset
        stackSameSizeOnly = try c.decodeIfPresent(Bool.self, forKey: .stackSameSizeOnly) ?? d.stackSameSizeOnly
        stackBadgeEnabled = try c.decodeIfPresent(Bool.self, forKey: .stackBadgeEnabled) ?? d.stackBadgeEnabled
        stackListLeaveDelaySec = try c.decodeIfPresent(Double.self, forKey: .stackListLeaveDelaySec) ?? d.stackListLeaveDelaySec
        stackBadgeToggleShortcut = try c.decodeIfPresent(KeyCombo.self, forKey: .stackBadgeToggleShortcut)
        todoModeEnabled = try c.decodeIfPresent(Bool.self, forKey: .todoModeEnabled) ?? d.todoModeEnabled
        todoAppBundleID = try c.decodeIfPresent(String.self, forKey: .todoAppBundleID)
        todoAppName = try c.decodeIfPresent(String.self, forKey: .todoAppName)
        todoWidth = try c.decodeIfPresent(Double.self, forKey: .todoWidth) ?? d.todoWidth
        todoWidthUnit = try c.decodeIfPresent(TodoWidthUnit.self, forKey: .todoWidthUnit) ?? d.todoWidthUnit
        todoSide = try c.decodeIfPresent(TodoSide.self, forKey: .todoSide) ?? d.todoSide
        todoToggleShortcut = try c.decodeIfPresent(KeyCombo.self, forKey: .todoToggleShortcut)
        todoReflowShortcut = try c.decodeIfPresent(KeyCombo.self, forKey: .todoReflowShortcut)
        layoutHelperEnabled = try c.decodeIfPresent(Bool.self, forKey: .layoutHelperEnabled) ?? d.layoutHelperEnabled
        layoutHelperForKeyboard = try c.decodeIfPresent(Bool.self, forKey: .layoutHelperForKeyboard) ?? d.layoutHelperForKeyboard
        layoutHelperDenseGrids = try c.decodeIfPresent(Bool.self, forKey: .layoutHelperDenseGrids) ?? d.layoutHelperDenseGrids
        stageManagerReservePx = try c.decodeIfPresent(Double.self, forKey: .stageManagerReservePx) ?? d.stageManagerReservePx
        animateWindows = try c.decodeIfPresent(Bool.self, forKey: .animateWindows) ?? d.animateWindows
        halvesPreserveOtherAxisSize = try c.decodeIfPresent(Bool.self, forKey: .halvesPreserveOtherAxisSize) ?? d.halvesPreserveOtherAxisSize
        fitBesideSnappedWindows = try c.decodeIfPresent(Bool.self, forKey: .fitBesideSnappedWindows) ?? d.fitBesideSnappedWindows
        showMinimumSizeWarning = try c.decodeIfPresent(Bool.self, forKey: .showMinimumSizeWarning) ?? d.showMinimumSizeWarning
        showExtraInMenu = try c.decodeIfPresent(Bool.self, forKey: .showExtraInMenu) ?? d.showExtraInMenu
        mouseShortcutsUseWindowUnderCursor = try c.decodeIfPresent(Bool.self, forKey: .mouseShortcutsUseWindowUnderCursor) ?? d.mouseShortcutsUseWindowUnderCursor
        combinedDisplayMode = try c.decodeIfPresent(Bool.self, forKey: .combinedDisplayMode) ?? d.combinedDisplayMode
        widthStepPx = try c.decodeIfPresent(Int.self, forKey: .widthStepPx) ?? d.widthStepPx
        tileGridRows = try c.decodeIfPresent(Int.self, forKey: .tileGridRows) ?? d.tileGridRows
        tileGridColumns = try c.decodeIfPresent(Int.self, forKey: .tileGridColumns) ?? d.tileGridColumns
        almostMaximizeWidthPercent = try c.decodeIfPresent(Int.self, forKey: .almostMaximizeWidthPercent) ?? d.almostMaximizeWidthPercent
        almostMaximizeHeightPercent = try c.decodeIfPresent(Int.self, forKey: .almostMaximizeHeightPercent) ?? d.almostMaximizeHeightPercent
        ignoredAppBundleIDs = try c.decodeIfPresent([String].self, forKey: .ignoredAppBundleIDs) ?? d.ignoredAppBundleIDs
        ignoreDragSnapForIgnoredApps = try c.decodeIfPresent(Bool.self, forKey: .ignoreDragSnapForIgnoredApps) ?? d.ignoreDragSnapForIgnoredApps
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(isEnabled, forKey: .isEnabled)
        let stringShortcuts = Dictionary(uniqueKeysWithValues: shortcuts.map { ($0.key.rawValue, $0.value) })
        try c.encode(stringShortcuts, forKey: .shortcuts)
        try c.encode(allowAnyShortcut, forKey: .allowAnyShortcut)
        try c.encode(dragSnapEnabled, forKey: .dragSnapEnabled)
        try c.encode(unsnapRestore, forKey: .unsnapRestore)
        try c.encode(unsnapRestoreFromSizeChange, forKey: .unsnapRestoreFromSizeChange)
        try c.encode(snapBeforeReachingEdges, forKey: .snapBeforeReachingEdges)
        try c.encode(snapEdgeMarginPx, forKey: .snapEdgeMarginPx)
        try c.encode(hapticFeedbackOnSnap, forKey: .hapticFeedbackOnSnap)
        try c.encode(animateFootprint, forKey: .animateFootprint)
        try c.encode(footprintStyle, forKey: .footprintStyle)
        try c.encode(footprintAppearance, forKey: .footprintAppearance)
        try c.encode(footprintOpacity, forKey: .footprintOpacity)
        try c.encode(footprintBorderWidth, forKey: .footprintBorderWidth)
        try c.encode(preventMissionControlDrag, forKey: .preventMissionControlDrag)
        let landDict = Dictionary(uniqueKeysWithValues: landscapeSnapAreas.map { ($0.key.rawValue, $0.value) })
        try c.encode(landDict, forKey: .landscapeSnapAreas)
        let portDict = Dictionary(uniqueKeysWithValues: portraitSnapAreas.map { ($0.key.rawValue, $0.value) })
        try c.encode(portDict, forKey: .portraitSnapAreas)
        try c.encode(repeatMode, forKey: .repeatMode)
        try c.encode(cycleFractions, forKey: .cycleFractions)
        try c.encode(cornerCycleExpansion, forKey: .cornerCycleExpansion)
        try c.encode(cooperativeCornerResize, forKey: .cooperativeCornerResize)
        try c.encode(gapSizePx, forKey: .gapSizePx)
        try c.encode(skipTopGap, forKey: .skipTopGap)
        try c.encode(horizontalSplitRatioPercent, forKey: .horizontalSplitRatioPercent)
        try c.encode(verticalSplitRatioPercent, forKey: .verticalSplitRatioPercent)
        try c.encode(doubleClickTitleBar, forKey: .doubleClickTitleBar)
        try c.encode(repeatedMaximizeRestores, forKey: .repeatedMaximizeRestores)
        try c.encode(greenButtonMaximizes, forKey: .greenButtonMaximizes)
        try c.encode(useCursorScreenDetection, forKey: .useCursorScreenDetection)
        try c.encode(moveCursorAcrossDisplays, forKey: .moveCursorAcrossDisplays)
        try c.encode(preserveMaximizeAcrossDisplays, forKey: .preserveMaximizeAcrossDisplays)
        try c.encode(centerAcrossDisplays, forKey: .centerAcrossDisplays)
        try c.encode(cyclingOverlapOffset, forKey: .cyclingOverlapOffset)
        try c.encode(stackSameSizeOnly, forKey: .stackSameSizeOnly)
        try c.encode(stackBadgeEnabled, forKey: .stackBadgeEnabled)
        try c.encode(stackListLeaveDelaySec, forKey: .stackListLeaveDelaySec)
        try c.encodeIfPresent(stackBadgeToggleShortcut, forKey: .stackBadgeToggleShortcut)
        try c.encode(todoModeEnabled, forKey: .todoModeEnabled)
        try c.encodeIfPresent(todoAppBundleID, forKey: .todoAppBundleID)
        try c.encodeIfPresent(todoAppName, forKey: .todoAppName)
        try c.encode(todoWidth, forKey: .todoWidth)
        try c.encode(todoWidthUnit, forKey: .todoWidthUnit)
        try c.encode(todoSide, forKey: .todoSide)
        try c.encodeIfPresent(todoToggleShortcut, forKey: .todoToggleShortcut)
        try c.encodeIfPresent(todoReflowShortcut, forKey: .todoReflowShortcut)
        try c.encode(layoutHelperEnabled, forKey: .layoutHelperEnabled)
        try c.encode(layoutHelperForKeyboard, forKey: .layoutHelperForKeyboard)
        try c.encode(layoutHelperDenseGrids, forKey: .layoutHelperDenseGrids)
        try c.encode(stageManagerReservePx, forKey: .stageManagerReservePx)
        try c.encode(animateWindows, forKey: .animateWindows)
        try c.encode(halvesPreserveOtherAxisSize, forKey: .halvesPreserveOtherAxisSize)
        try c.encode(fitBesideSnappedWindows, forKey: .fitBesideSnappedWindows)
        try c.encode(showMinimumSizeWarning, forKey: .showMinimumSizeWarning)
        try c.encode(showExtraInMenu, forKey: .showExtraInMenu)
        try c.encode(mouseShortcutsUseWindowUnderCursor, forKey: .mouseShortcutsUseWindowUnderCursor)
        try c.encode(combinedDisplayMode, forKey: .combinedDisplayMode)
        try c.encode(widthStepPx, forKey: .widthStepPx)
        try c.encode(tileGridRows, forKey: .tileGridRows)
        try c.encode(tileGridColumns, forKey: .tileGridColumns)
        try c.encode(almostMaximizeWidthPercent, forKey: .almostMaximizeWidthPercent)
        try c.encode(almostMaximizeHeightPercent, forKey: .almostMaximizeHeightPercent)
        try c.encode(ignoredAppBundleIDs, forKey: .ignoredAppBundleIDs)
        try c.encode(ignoreDragSnapForIgnoredApps, forKey: .ignoreDragSnapForIgnoredApps)
    }

    /// 1-click preset shortcut packs (used only when the user explicitly clicks a preset button).
    public static func presetShortcuts(for preset: WindowShortcutPreset) -> [WindowManagerAction: KeyCombo] {
        switch preset {
        case .empty:
            return [:]
        case .standard:
            return [
                .leftHalf: KeyCombo(keyCode: UInt16(kVK_LeftArrow), modifiers: [.control, .option]),
                .rightHalf: KeyCombo(keyCode: UInt16(kVK_RightArrow), modifiers: [.control, .option]),
                .topHalf: KeyCombo(keyCode: UInt16(kVK_UpArrow), modifiers: [.control, .option]),
                .bottomHalf: KeyCombo(keyCode: UInt16(kVK_DownArrow), modifiers: [.control, .option]),
                .topLeft: KeyCombo(keyCode: UInt16(kVK_ANSI_U), modifiers: [.control, .option]),
                .topRight: KeyCombo(keyCode: UInt16(kVK_ANSI_I), modifiers: [.control, .option]),
                .bottomLeft: KeyCombo(keyCode: UInt16(kVK_ANSI_J), modifiers: [.control, .option]),
                .bottomRight: KeyCombo(keyCode: UInt16(kVK_ANSI_K), modifiers: [.control, .option]),
                .firstThird: KeyCombo(keyCode: UInt16(kVK_ANSI_D), modifiers: [.control, .option]),
                .centerThird: KeyCombo(keyCode: UInt16(kVK_ANSI_F), modifiers: [.control, .option]),
                .lastThird: KeyCombo(keyCode: UInt16(kVK_ANSI_G), modifiers: [.control, .option]),
                .firstTwoThirds: KeyCombo(keyCode: UInt16(kVK_ANSI_E), modifiers: [.control, .option]),
                .lastTwoThirds: KeyCombo(keyCode: UInt16(kVK_ANSI_T), modifiers: [.control, .option]),
                .maximize: KeyCombo(keyCode: UInt16(kVK_Return), modifiers: [.control, .option]),
                .almostMaximize: KeyCombo(keyCode: UInt16(kVK_ANSI_A), modifiers: [.control, .option]),
                .maximizeHeight: KeyCombo(keyCode: UInt16(kVK_UpArrow), modifiers: [.control, .option, .shift]),
                .larger: KeyCombo(keyCode: UInt16(kVK_ANSI_Equal), modifiers: [.control, .option]),
                .smaller: KeyCombo(keyCode: UInt16(kVK_ANSI_Minus), modifiers: [.control, .option]),
                .center: KeyCombo(keyCode: UInt16(kVK_ANSI_C), modifiers: [.control, .option]),
                .restore: KeyCombo(keyCode: UInt16(kVK_Delete), modifiers: [.control, .option]),
                .nextDisplay: KeyCombo(keyCode: UInt16(kVK_RightArrow), modifiers: [.control, .option, .command]),
                .previousDisplay: KeyCombo(keyCode: UInt16(kVK_LeftArrow), modifiers: [.control, .option, .command])
            ]
        case .classic:
            return [
                .leftHalf: KeyCombo(keyCode: UInt16(kVK_LeftArrow), modifiers: [.option, .command]),
                .rightHalf: KeyCombo(keyCode: UInt16(kVK_RightArrow), modifiers: [.option, .command]),
                .topHalf: KeyCombo(keyCode: UInt16(kVK_UpArrow), modifiers: [.option, .command]),
                .bottomHalf: KeyCombo(keyCode: UInt16(kVK_DownArrow), modifiers: [.option, .command]),
                .topLeft: KeyCombo(keyCode: UInt16(kVK_LeftArrow), modifiers: [.control, .command]),
                .topRight: KeyCombo(keyCode: UInt16(kVK_RightArrow), modifiers: [.control, .command]),
                .bottomLeft: KeyCombo(keyCode: UInt16(kVK_LeftArrow), modifiers: [.control, .shift, .command]),
                .bottomRight: KeyCombo(keyCode: UInt16(kVK_RightArrow), modifiers: [.control, .shift, .command]),
                .maximize: KeyCombo(keyCode: UInt16(kVK_ANSI_F), modifiers: [.option, .command]),
                .center: KeyCombo(keyCode: UInt16(kVK_ANSI_C), modifiers: [.option, .command]),
                .larger: KeyCombo(keyCode: UInt16(kVK_RightArrow), modifiers: [.control, .option, .shift]),
                .smaller: KeyCombo(keyCode: UInt16(kVK_LeftArrow), modifiers: [.control, .option, .shift]),
                .restore: KeyCombo(keyCode: UInt16(kVK_ANSI_Z), modifiers: [.option, .command]),
                .nextDisplay: KeyCombo(keyCode: UInt16(kVK_RightArrow), modifiers: [.control, .option, .command]),
                .previousDisplay: KeyCombo(keyCode: UInt16(kVK_LeftArrow), modifiers: [.control, .option, .command])
            ]
        }
    }
}

/// Validates and bounds persisted or imported `WindowManagerConfig` values.
public enum WindowManagerConfigSanitizer {
    public static let maxShortcutsCount = 256
    public static let maxIgnoredAppsCount = 256
    public static let maxStringLength = 512

    public static func sanitize(_ config: WindowManagerConfig) -> WindowManagerConfig {
        var r = config

        r.snapEdgeMarginPx = max(2, min(80, r.snapEdgeMarginPx))
        r.stackListLeaveDelaySec = clampFinite(r.stackListLeaveDelaySec, to: 0.0...5.0, default: 0.25)
        r.footprintOpacity = clampFinite(r.footprintOpacity, to: 0.05...0.95, default: 0.28)
        r.footprintBorderWidth = clampFinite(r.footprintBorderWidth, to: 0.0...6.0, default: 1.0)
        r.gapSizePx = clampFinite(r.gapSizePx, to: 0.0...100.0, default: 0.0)
        r.horizontalSplitRatioPercent = max(10, min(90, r.horizontalSplitRatioPercent))
        r.verticalSplitRatioPercent = max(10, min(90, r.verticalSplitRatioPercent))
        r.todoWidth = r.todoWidthUnit == .percent
            ? clampFinite(r.todoWidth, to: 10.0...60.0, default: 25.0)
            : clampFinite(r.todoWidth, to: 120.0...1200.0, default: 400.0)
        r.stageManagerReservePx = clampFinite(r.stageManagerReservePx, to: 0.0...400.0, default: 190.0)
        r.widthStepPx = max(5, min(300, r.widthStepPx))
        r.tileGridRows = max(1, min(8, r.tileGridRows))
        r.tileGridColumns = max(1, min(8, r.tileGridColumns))
        r.almostMaximizeWidthPercent = max(40, min(99, r.almostMaximizeWidthPercent))
        r.almostMaximizeHeightPercent = max(40, min(99, r.almostMaximizeHeightPercent))

        if r.cycleFractions.isEmpty {
            r.cycleFractions = WindowManagerConfig.defaultCycleFractions
        } else {
            var seen = Set<WindowCycleFraction>()
            r.cycleFractions = r.cycleFractions.filter { seen.insert($0).inserted }
        }

        // Validate shortcuts and cap count
        var cleanShortcuts: [WindowManagerAction: KeyCombo] = [:]
        var usedCombos = Set<KeyCombo>()
        let allowFn = r.allowAnyShortcut
        for action in WindowManagerAction.allCases {
            guard cleanShortcuts.count < maxShortcutsCount,
                  let combo = r.shortcuts[action],
                  GlobalHotkeyManager.isValidGlobalHotkey(combo, allowFunctionKeysWithoutModifiers: allowFn),
                  usedCombos.insert(combo).inserted else {
                continue
            }
            cleanShortcuts[action] = combo
        }
        r.shortcuts = cleanShortcuts

        if let sc = r.stackBadgeToggleShortcut, !GlobalHotkeyManager.isValidGlobalHotkey(sc, allowFunctionKeysWithoutModifiers: allowFn) {
            r.stackBadgeToggleShortcut = nil
        }
        if let sc = r.todoToggleShortcut, !GlobalHotkeyManager.isValidGlobalHotkey(sc, allowFunctionKeysWithoutModifiers: allowFn) {
            r.todoToggleShortcut = nil
        }
        if let sc = r.todoReflowShortcut, !GlobalHotkeyManager.isValidGlobalHotkey(sc, allowFunctionKeysWithoutModifiers: allowFn) {
            r.todoReflowShortcut = nil
        }

        if let bundle = r.todoAppBundleID {
            let trimmed = String(bundle.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxStringLength))
            r.todoAppBundleID = trimmed.isEmpty ? nil : trimmed
        }
        if let name = r.todoAppName {
            let trimmed = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxStringLength))
            r.todoAppName = trimmed.isEmpty ? nil : trimmed
        }

        var seenApps = Set<String>()
        r.ignoredAppBundleIDs = r.ignoredAppBundleIDs
            .map { String($0.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxStringLength)) }
            .filter { !$0.isEmpty && seenApps.insert($0).inserted }
            .prefix(maxIgnoredAppsCount)
            .map { $0 }

        // Ensure all 8 snap directions exist
        for dir in SnapEdgeDirection.allCases {
            if r.landscapeSnapAreas[dir] == nil {
                r.landscapeSnapAreas[dir] = WindowManagerConfig.defaultLandscapeSnapAreas[dir] ?? SnapZoneAssignment.none
            }
            if r.portraitSnapAreas[dir] == nil {
                r.portraitSnapAreas[dir] = WindowManagerConfig.defaultPortraitSnapAreas[dir] ?? SnapZoneAssignment.none
            }
        }

        return r
    }

    /// Resets opt-in background hooks when importing an untrusted configuration file.
    public static func resetUntrustedConsentFlags(_ config: inout WindowManagerConfig) {
        config.isEnabled = false
        config.todoModeEnabled = false
        config.layoutHelperEnabled = false
        config.stackBadgeEnabled = false
        config.doubleClickTitleBar = false
        config.greenButtonMaximizes = false
    }

    private static func clampFinite(_ value: Double, to range: ClosedRange<Double>, default defaultValue: Double) -> Double {
        guard value.isFinite else { return defaultValue }
        return min(max(value, range.lowerBound), range.upperBound)
    }
}

/// Unified entry describing any recorded shortcut inside Window Manager (actions + auxiliary modes).
public struct WindowManagerShortcutEntry: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case action(WindowManagerAction)
        case stackBadgeToggle
        case todoToggle
        case todoReflow
    }

    public let kind: Kind
    public let combo: KeyCombo

    public init(kind: Kind, combo: KeyCombo) {
        self.kind = kind
        self.combo = combo
    }
}

/// Single source of truth listing all recorded Window Manager shortcuts (actions + Stack Badge + Todo Mode).
public enum WindowManagerShortcutRegistry {
    public static func allBindings(in config: WindowManagerConfig) -> [WindowManagerShortcutEntry] {
        var result: [WindowManagerShortcutEntry] = []
        for action in WindowManagerAction.allCases {
            if let combo = config.shortcuts[action] {
                result.append(WindowManagerShortcutEntry(kind: .action(action), combo: combo))
            }
        }
        if let combo = config.stackBadgeToggleShortcut {
            result.append(WindowManagerShortcutEntry(kind: .stackBadgeToggle, combo: combo))
        }
        if let combo = config.todoToggleShortcut {
            result.append(WindowManagerShortcutEntry(kind: .todoToggle, combo: combo))
        }
        if let combo = config.todoReflowShortcut {
            result.append(WindowManagerShortcutEntry(kind: .todoReflow, combo: combo))
        }
        return result
    }
}
