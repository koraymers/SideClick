import Foundation

// MARK: - Dock Preview Enums

public enum DockEdge: String, Codable, CaseIterable, Identifiable, Sendable {
    case bottom
    case left
    case right

    public var id: String { rawValue }
}

public enum DockPreviewDisplayMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case cards
    case compactList
    case auto

    public var id: String { rawValue }
}

public enum DockPreviewCardSize: String, Codable, CaseIterable, Identifiable, Sendable {
    case small
    case medium
    case large

    public var id: String { rawValue }
}

public enum DockTrafficLightButton: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case quit
    case close
    case minimize
    case fullscreen
    case maximize
    case hide
    case newWindow

    public var id: String { rawValue }
}

public enum DockTrafficLightVisibility: String, Codable, CaseIterable, Identifiable, Sendable {
    case never
    case dimmedOnPreviewHover
    case fullOpacityOnPreviewHover
    case alwaysVisible

    public var id: String { rawValue }
}

public enum DockAppHeaderStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case hidden
    case iconAndName
    case embedded

    public var id: String { rawValue }
}

public enum DockWindowTitleVisibility: String, Codable, CaseIterable, Identifiable, Sendable {
    case hidden
    case onHover
    case alwaysVisible

    public var id: String { rawValue }
}

public enum DockControlsPosition: String, Codable, CaseIterable, Identifiable, Sendable {
    case topLeftControls
    case topRightControls
    case bottomLeftControls
    case bottomRightControls

    public var id: String { rawValue }
}

public enum DockPreviewBackgroundStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case liquidGlass
    case frosted
    case solid

    public var id: String { rawValue }
}

public enum DockTitleOverflowStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case truncateMiddle
    case truncateTail
    case truncateHead

    public var id: String { rawValue }
}

public enum DockWindowSortOrder: String, Codable, CaseIterable, Identifiable, Sendable {
    case recentlyUsed
    case title
    case creationOrder

    public var id: String { rawValue }
}

public enum DockCompactTitleFormat: String, Codable, CaseIterable, Identifiable, Sendable {
    case appAndTitle
    case titleOnly

    public var id: String { rawValue }
}

public enum DockFolderSortBy: String, Codable, CaseIterable, Identifiable, Sendable {
    case modified
    case name
    case size
    case kind

    public var id: String { rawValue }
}

public enum DockScrollAction: String, Codable, CaseIterable, Identifiable, Sendable {
    case disabled
    case hideOrShow
    case cycleWindows
    case adjustVolume

    public var id: String { rawValue }
}

public enum DockIndicatorStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case pill
    case bar
    case dot

    public var id: String { rawValue }
}

public enum WindowSnapGridPreset: String, Codable, CaseIterable, Identifiable, Sendable {
    case halvesAndQuarters
    case thirds
    case fullGrid

    public var id: String { rawValue }
}

public enum WindowSnapModifier: String, Codable, CaseIterable, Identifiable, Sendable {
    case commandOption
    case controlOption
    case optionShift
    case commandShift

    public var id: String { rawValue }

    public var modifierFlags: ModifierFlags {
        switch self {
        case .commandOption: return [.command, .option]
        case .controlOption: return [.control, .option]
        case .optionShift: return [.option, .shift]
        case .commandShift: return [.command, .shift]
        }
    }
}

// MARK: - Sub-Configurations

public struct DockHoverPreviewConfig: Codable, Equatable, Sendable {
    public static let minCompactThreshold = 3
    public static let maxCompactThreshold = 12
    public static let minHoverDelayMs = 0
    public static let maxHoverDelayMs = 600
    public static let minDismissDelayMs = 80
    public static let maxDismissDelayMs = 600
    public static let minTrafficLightScale: Double = 0.75
    public static let maxTrafficLightScale: Double = 2.0
    public static let minMaxGridCount = 1
    public static let maxMaxGridCount = 4
    public static let minWindowBufferPx = -40
    public static let maxWindowBufferPx = 40
    public static let minFadeOutDurationMs = 0
    public static let maxFadeOutDurationMs = 800
    public static let minPreviewWidthPx = 140
    public static let maxPreviewWidthPx = 420
    public static let minPreviewHeightPx = 88
    public static let maxPreviewHeightPx = 262
    public static let minBackgroundOpacity: Double = 0.2
    public static let maxBackgroundOpacity: Double = 1.0
    public static let minSpacingScale: Double = 0.25
    public static let maxSpacingScale: Double = 2.0
    public static let minUnselectedOpacity: Double = 0.3
    public static let maxUnselectedOpacity: Double = 1.0
    public static let minCornerRadiusPt: Double = 0.0
    public static let maxCornerRadiusPt: Double = 32.0
    public static let minHoverHighlightOpacity: Double = 0.1
    public static let maxHoverHighlightOpacity: Double = 0.8
    public static let minImageCacheLifespanSec = 5
    public static let maxImageCacheLifespanSec = 120

    public var displayMode: DockPreviewDisplayMode
    public var autoCompactThreshold: Int
    public var cardSize: DockPreviewCardSize
    public var hoverDelayMs: Int
    public var dismissDelayMs: Int
    public var showTrafficLights: Bool
    public var showMinimizedWindows: Bool
    public var showHiddenWindows: Bool
    public var middleClickToClose: Bool
    public var hoverPeekWindow: Bool
    public var cardSwipeActionsEnabled: Bool

    // DockDoor-parity preview controls & appearance
    public var appHeaderStyle: DockAppHeaderStyle
    public var controlsPosition: DockControlsPosition
    public var windowTitleVisibility: DockWindowTitleVisibility
    public var trafficLightVisibility: DockTrafficLightVisibility
    public var enabledTrafficLightButtons: [DockTrafficLightButton]
    public var useMonochromeTrafficLights: Bool
    public var trafficLightButtonScale: Double
    public var disableTrafficLightPillStyle: Bool
    public var showCloseAllMinimizeAll: Bool
    public var embedControlsInPreviewFrames: Bool
    public var maxRowsBottomDock: Int
    public var maxColumnsSideDock: Int

    // Window display & interaction
    public var showCurrentSpaceOnly: Bool
    public var showCurrentMonitorOnly: Bool
    public var showWindowlessApps: Bool
    public var ignoreSingleWindowApps: Bool
    public var windowSortOrder: DockWindowSortOrder
    public var keepPreviewOnAppTerminate: Bool
    public var quitAppWhenClosingLastWindow: Bool
    public var windowBufferPx: Int
    public var onlyDelayInitialOpen: Bool
    public var fadeOutDurationMs: Int
    public var preventReappearDuringFadeOut: Bool

    // Appearance & sizing
    public var lockAspectRatio16x10: Bool
    public var dynamicImageSizing: Bool
    public var previewWidthPx: Int
    public var previewHeightPx: Int
    public var backgroundStyle: DockPreviewBackgroundStyle
    public var backgroundOpacity: Double
    public var refractionEnabled: Bool
    public var showShadowBeneathPreviews: Bool
    public var spacingScale: Double
    public var unselectedContentOpacity: Double
    public var roundedCorners: Bool
    public var cornerRadiusPt: Double
    public var titleOverflow: DockTitleOverflowStyle
    public var distinguishMinimizedHidden: Bool
    public var showControlsOnMinimizedHidden: Bool
    public var showSpaceNumberOnPreviews: Bool
    public var showQuitForWindowlessApps: Bool
    public var hidePreviewCardBackground: Bool
    public var hideHoverContainerBackground: Bool
    public var showActiveWindowBorder: Bool
    public var compactItemSize: DockPreviewCardSize
    public var compactTitleFormat: DockCompactTitleFormat
    public var hideCompactTrafficLights: Bool
    public var useCustomHoverHighlight: Bool
    public var hoverHighlightOpacity: Double

    // Advanced tuning
    public var showSmallWindowsUnder100px: Bool
    public var openNewWindowOnWindowlessClick: Bool
    public var hideEmptyPreviews: Bool
    public var imageCacheLifespanSec: Int

    public var effectiveTrafficLightVisibility: DockTrafficLightVisibility {
        showTrafficLights ? trafficLightVisibility : .never
    }

    public init(
        displayMode: DockPreviewDisplayMode = .auto,
        autoCompactThreshold: Int = 6,
        cardSize: DockPreviewCardSize = .medium,
        hoverDelayMs: Int = 120,
        dismissDelayMs: Int = 220,
        showTrafficLights: Bool = true,
        showMinimizedWindows: Bool = true,
        showHiddenWindows: Bool = true,
        middleClickToClose: Bool = true,
        hoverPeekWindow: Bool = false,
        cardSwipeActionsEnabled: Bool = true,
        appHeaderStyle: DockAppHeaderStyle = .hidden,
        controlsPosition: DockControlsPosition = .topLeftControls,
        windowTitleVisibility: DockWindowTitleVisibility = .hidden,
        trafficLightVisibility: DockTrafficLightVisibility = .fullOpacityOnPreviewHover,
        enabledTrafficLightButtons: [DockTrafficLightButton] = [.close, .minimize, .fullscreen],
        useMonochromeTrafficLights: Bool = false,
        trafficLightButtonScale: Double = 1.0,
        disableTrafficLightPillStyle: Bool = true,
        showCloseAllMinimizeAll: Bool = false,
        embedControlsInPreviewFrames: Bool = false,
        maxRowsBottomDock: Int = 1,
        maxColumnsSideDock: Int = 2,
        showCurrentSpaceOnly: Bool = false,
        showCurrentMonitorOnly: Bool = false,
        showWindowlessApps: Bool = false,
        ignoreSingleWindowApps: Bool = false,
        windowSortOrder: DockWindowSortOrder = .recentlyUsed,
        keepPreviewOnAppTerminate: Bool = false,
        quitAppWhenClosingLastWindow: Bool = false,
        windowBufferPx: Int = -10,
        onlyDelayInitialOpen: Bool = false,
        fadeOutDurationMs: Int = 400,
        preventReappearDuringFadeOut: Bool = false,
        lockAspectRatio16x10: Bool = true,
        dynamicImageSizing: Bool = false,
        previewWidthPx: Int = 250,
        previewHeightPx: Int = 156,
        backgroundStyle: DockPreviewBackgroundStyle = .liquidGlass,
        backgroundOpacity: Double = 1.0,
        refractionEnabled: Bool = true,
        showShadowBeneathPreviews: Bool = false,
        spacingScale: Double = 0.5,
        unselectedContentOpacity: Double = 0.75,
        roundedCorners: Bool = true,
        cornerRadiusPt: Double = 20.0,
        titleOverflow: DockTitleOverflowStyle = .truncateMiddle,
        distinguishMinimizedHidden: Bool = true,
        showControlsOnMinimizedHidden: Bool = true,
        showSpaceNumberOnPreviews: Bool = false,
        showQuitForWindowlessApps: Bool = true,
        hidePreviewCardBackground: Bool = false,
        hideHoverContainerBackground: Bool = false,
        showActiveWindowBorder: Bool = false,
        compactItemSize: DockPreviewCardSize = .medium,
        compactTitleFormat: DockCompactTitleFormat = .appAndTitle,
        hideCompactTrafficLights: Bool = false,
        useCustomHoverHighlight: Bool = true,
        hoverHighlightOpacity: Double = 0.40,
        showSmallWindowsUnder100px: Bool = false,
        openNewWindowOnWindowlessClick: Bool = false,
        hideEmptyPreviews: Bool = false,
        imageCacheLifespanSec: Int = 30
    ) {
        self.displayMode = displayMode
        self.autoCompactThreshold = autoCompactThreshold
        self.cardSize = cardSize
        self.hoverDelayMs = hoverDelayMs
        self.dismissDelayMs = dismissDelayMs
        self.showTrafficLights = showTrafficLights
        self.showMinimizedWindows = showMinimizedWindows
        self.showHiddenWindows = showHiddenWindows
        self.middleClickToClose = middleClickToClose
        self.hoverPeekWindow = hoverPeekWindow
        self.cardSwipeActionsEnabled = cardSwipeActionsEnabled
        self.appHeaderStyle = appHeaderStyle
        self.controlsPosition = controlsPosition
        self.windowTitleVisibility = windowTitleVisibility
        self.trafficLightVisibility = trafficLightVisibility
        self.enabledTrafficLightButtons = enabledTrafficLightButtons
        self.useMonochromeTrafficLights = useMonochromeTrafficLights
        self.trafficLightButtonScale = trafficLightButtonScale
        self.disableTrafficLightPillStyle = disableTrafficLightPillStyle
        self.showCloseAllMinimizeAll = showCloseAllMinimizeAll
        self.embedControlsInPreviewFrames = embedControlsInPreviewFrames
        self.maxRowsBottomDock = maxRowsBottomDock
        self.maxColumnsSideDock = maxColumnsSideDock
        self.showCurrentSpaceOnly = showCurrentSpaceOnly
        self.showCurrentMonitorOnly = showCurrentMonitorOnly
        self.showWindowlessApps = showWindowlessApps
        self.ignoreSingleWindowApps = ignoreSingleWindowApps
        self.windowSortOrder = windowSortOrder
        self.keepPreviewOnAppTerminate = keepPreviewOnAppTerminate
        self.quitAppWhenClosingLastWindow = quitAppWhenClosingLastWindow
        self.windowBufferPx = windowBufferPx
        self.onlyDelayInitialOpen = onlyDelayInitialOpen
        self.fadeOutDurationMs = fadeOutDurationMs
        self.preventReappearDuringFadeOut = preventReappearDuringFadeOut
        self.lockAspectRatio16x10 = lockAspectRatio16x10
        self.dynamicImageSizing = dynamicImageSizing
        self.previewWidthPx = previewWidthPx
        self.previewHeightPx = previewHeightPx
        self.backgroundStyle = backgroundStyle
        self.backgroundOpacity = backgroundOpacity
        self.refractionEnabled = refractionEnabled
        self.showShadowBeneathPreviews = showShadowBeneathPreviews
        self.spacingScale = spacingScale
        self.unselectedContentOpacity = unselectedContentOpacity
        self.roundedCorners = roundedCorners
        self.cornerRadiusPt = cornerRadiusPt
        self.titleOverflow = titleOverflow
        self.distinguishMinimizedHidden = distinguishMinimizedHidden
        self.showControlsOnMinimizedHidden = showControlsOnMinimizedHidden
        self.showSpaceNumberOnPreviews = showSpaceNumberOnPreviews
        self.showQuitForWindowlessApps = showQuitForWindowlessApps
        self.hidePreviewCardBackground = hidePreviewCardBackground
        self.hideHoverContainerBackground = hideHoverContainerBackground
        self.showActiveWindowBorder = showActiveWindowBorder
        self.compactItemSize = compactItemSize
        self.compactTitleFormat = compactTitleFormat
        self.hideCompactTrafficLights = hideCompactTrafficLights
        self.useCustomHoverHighlight = useCustomHoverHighlight
        self.hoverHighlightOpacity = hoverHighlightOpacity
        self.showSmallWindowsUnder100px = showSmallWindowsUnder100px
        self.openNewWindowOnWindowlessClick = openNewWindowOnWindowlessClick
        self.hideEmptyPreviews = hideEmptyPreviews
        self.imageCacheLifespanSec = imageCacheLifespanSec
    }

    private enum CodingKeys: String, CodingKey {
        case displayMode, autoCompactThreshold, cardSize, hoverDelayMs, dismissDelayMs
        case showTrafficLights, showMinimizedWindows, showHiddenWindows, middleClickToClose
        case hoverPeekWindow, cardSwipeActionsEnabled
        case appHeaderStyle, controlsPosition, windowTitleVisibility, trafficLightVisibility
        case enabledTrafficLightButtons, useMonochromeTrafficLights, trafficLightButtonScale
        case disableTrafficLightPillStyle, showCloseAllMinimizeAll, embedControlsInPreviewFrames
        case maxRowsBottomDock, maxColumnsSideDock
        case showCurrentSpaceOnly, showCurrentMonitorOnly, showWindowlessApps
        case ignoreSingleWindowApps, windowSortOrder, keepPreviewOnAppTerminate
        case quitAppWhenClosingLastWindow, windowBufferPx, onlyDelayInitialOpen
        case fadeOutDurationMs, preventReappearDuringFadeOut
        case lockAspectRatio16x10, dynamicImageSizing, previewWidthPx, previewHeightPx
        case backgroundStyle, backgroundOpacity, refractionEnabled, showShadowBeneathPreviews
        case spacingScale, unselectedContentOpacity, roundedCorners, cornerRadiusPt
        case titleOverflow, distinguishMinimizedHidden, showControlsOnMinimizedHidden
        case showSpaceNumberOnPreviews, showQuitForWindowlessApps, hidePreviewCardBackground
        case hideHoverContainerBackground, showActiveWindowBorder, compactItemSize
        case compactTitleFormat, hideCompactTrafficLights, useCustomHoverHighlight
        case hoverHighlightOpacity, showSmallWindowsUnder100px, openNewWindowOnWindowlessClick
        case hideEmptyPreviews, imageCacheLifespanSec
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.displayMode = try c.decodeIfPresent(DockPreviewDisplayMode.self, forKey: .displayMode) ?? .auto
        self.autoCompactThreshold = try c.decodeIfPresent(Int.self, forKey: .autoCompactThreshold) ?? 6
        self.cardSize = try c.decodeIfPresent(DockPreviewCardSize.self, forKey: .cardSize) ?? .medium
        self.hoverDelayMs = try c.decodeIfPresent(Int.self, forKey: .hoverDelayMs) ?? 120
        self.dismissDelayMs = try c.decodeIfPresent(Int.self, forKey: .dismissDelayMs) ?? 220
        self.showTrafficLights = try c.decodeIfPresent(Bool.self, forKey: .showTrafficLights) ?? true
        self.showMinimizedWindows = try c.decodeIfPresent(Bool.self, forKey: .showMinimizedWindows) ?? true
        self.showHiddenWindows = try c.decodeIfPresent(Bool.self, forKey: .showHiddenWindows) ?? true
        self.middleClickToClose = try c.decodeIfPresent(Bool.self, forKey: .middleClickToClose) ?? true
        self.hoverPeekWindow = try c.decodeIfPresent(Bool.self, forKey: .hoverPeekWindow) ?? false
        self.cardSwipeActionsEnabled = try c.decodeIfPresent(Bool.self, forKey: .cardSwipeActionsEnabled) ?? true

        self.appHeaderStyle = try c.decodeIfPresent(DockAppHeaderStyle.self, forKey: .appHeaderStyle) ?? .hidden
        self.controlsPosition = try c.decodeIfPresent(DockControlsPosition.self, forKey: .controlsPosition) ?? .topLeftControls
        self.windowTitleVisibility = try c.decodeIfPresent(DockWindowTitleVisibility.self, forKey: .windowTitleVisibility) ?? .hidden
        self.trafficLightVisibility = try c.decodeIfPresent(DockTrafficLightVisibility.self, forKey: .trafficLightVisibility) ?? .fullOpacityOnPreviewHover
        self.enabledTrafficLightButtons = try c.decodeIfPresent([DockTrafficLightButton].self, forKey: .enabledTrafficLightButtons) ?? [.close, .minimize, .fullscreen]
        self.useMonochromeTrafficLights = try c.decodeIfPresent(Bool.self, forKey: .useMonochromeTrafficLights) ?? false
        self.trafficLightButtonScale = try c.decodeIfPresent(Double.self, forKey: .trafficLightButtonScale) ?? 1.0
        self.disableTrafficLightPillStyle = try c.decodeIfPresent(Bool.self, forKey: .disableTrafficLightPillStyle) ?? true
        self.showCloseAllMinimizeAll = try c.decodeIfPresent(Bool.self, forKey: .showCloseAllMinimizeAll) ?? false
        self.embedControlsInPreviewFrames = try c.decodeIfPresent(Bool.self, forKey: .embedControlsInPreviewFrames) ?? false
        self.maxRowsBottomDock = try c.decodeIfPresent(Int.self, forKey: .maxRowsBottomDock) ?? 1
        self.maxColumnsSideDock = try c.decodeIfPresent(Int.self, forKey: .maxColumnsSideDock) ?? 2

        self.showCurrentSpaceOnly = try c.decodeIfPresent(Bool.self, forKey: .showCurrentSpaceOnly) ?? false
        self.showCurrentMonitorOnly = try c.decodeIfPresent(Bool.self, forKey: .showCurrentMonitorOnly) ?? false
        self.showWindowlessApps = try c.decodeIfPresent(Bool.self, forKey: .showWindowlessApps) ?? false
        self.ignoreSingleWindowApps = try c.decodeIfPresent(Bool.self, forKey: .ignoreSingleWindowApps) ?? false
        self.windowSortOrder = try c.decodeIfPresent(DockWindowSortOrder.self, forKey: .windowSortOrder) ?? .recentlyUsed
        self.keepPreviewOnAppTerminate = try c.decodeIfPresent(Bool.self, forKey: .keepPreviewOnAppTerminate) ?? false
        self.quitAppWhenClosingLastWindow = try c.decodeIfPresent(Bool.self, forKey: .quitAppWhenClosingLastWindow) ?? false
        self.windowBufferPx = try c.decodeIfPresent(Int.self, forKey: .windowBufferPx) ?? -10
        self.onlyDelayInitialOpen = try c.decodeIfPresent(Bool.self, forKey: .onlyDelayInitialOpen) ?? false
        self.fadeOutDurationMs = try c.decodeIfPresent(Int.self, forKey: .fadeOutDurationMs) ?? 400
        self.preventReappearDuringFadeOut = try c.decodeIfPresent(Bool.self, forKey: .preventReappearDuringFadeOut) ?? false

        self.lockAspectRatio16x10 = try c.decodeIfPresent(Bool.self, forKey: .lockAspectRatio16x10) ?? true
        self.dynamicImageSizing = try c.decodeIfPresent(Bool.self, forKey: .dynamicImageSizing) ?? false
        self.previewWidthPx = try c.decodeIfPresent(Int.self, forKey: .previewWidthPx) ?? 250
        self.previewHeightPx = try c.decodeIfPresent(Int.self, forKey: .previewHeightPx) ?? 156
        self.backgroundStyle = try c.decodeIfPresent(DockPreviewBackgroundStyle.self, forKey: .backgroundStyle) ?? .liquidGlass
        self.backgroundOpacity = try c.decodeIfPresent(Double.self, forKey: .backgroundOpacity) ?? 1.0
        self.refractionEnabled = try c.decodeIfPresent(Bool.self, forKey: .refractionEnabled) ?? true
        self.showShadowBeneathPreviews = try c.decodeIfPresent(Bool.self, forKey: .showShadowBeneathPreviews) ?? false
        self.spacingScale = try c.decodeIfPresent(Double.self, forKey: .spacingScale) ?? 0.5
        self.unselectedContentOpacity = try c.decodeIfPresent(Double.self, forKey: .unselectedContentOpacity) ?? 0.75
        self.roundedCorners = try c.decodeIfPresent(Bool.self, forKey: .roundedCorners) ?? true
        self.cornerRadiusPt = try c.decodeIfPresent(Double.self, forKey: .cornerRadiusPt) ?? 20.0
        self.titleOverflow = try c.decodeIfPresent(DockTitleOverflowStyle.self, forKey: .titleOverflow) ?? .truncateMiddle
        self.distinguishMinimizedHidden = try c.decodeIfPresent(Bool.self, forKey: .distinguishMinimizedHidden) ?? true
        self.showControlsOnMinimizedHidden = try c.decodeIfPresent(Bool.self, forKey: .showControlsOnMinimizedHidden) ?? true
        self.showSpaceNumberOnPreviews = try c.decodeIfPresent(Bool.self, forKey: .showSpaceNumberOnPreviews) ?? false
        self.showQuitForWindowlessApps = try c.decodeIfPresent(Bool.self, forKey: .showQuitForWindowlessApps) ?? true
        self.hidePreviewCardBackground = try c.decodeIfPresent(Bool.self, forKey: .hidePreviewCardBackground) ?? false
        self.hideHoverContainerBackground = try c.decodeIfPresent(Bool.self, forKey: .hideHoverContainerBackground) ?? false
        self.showActiveWindowBorder = try c.decodeIfPresent(Bool.self, forKey: .showActiveWindowBorder) ?? false
        self.compactItemSize = try c.decodeIfPresent(DockPreviewCardSize.self, forKey: .compactItemSize) ?? .medium
        self.compactTitleFormat = try c.decodeIfPresent(DockCompactTitleFormat.self, forKey: .compactTitleFormat) ?? .appAndTitle
        self.hideCompactTrafficLights = try c.decodeIfPresent(Bool.self, forKey: .hideCompactTrafficLights) ?? false
        self.useCustomHoverHighlight = try c.decodeIfPresent(Bool.self, forKey: .useCustomHoverHighlight) ?? true
        self.hoverHighlightOpacity = try c.decodeIfPresent(Double.self, forKey: .hoverHighlightOpacity) ?? 0.40

        self.showSmallWindowsUnder100px = try c.decodeIfPresent(Bool.self, forKey: .showSmallWindowsUnder100px) ?? false
        self.openNewWindowOnWindowlessClick = try c.decodeIfPresent(Bool.self, forKey: .openNewWindowOnWindowlessClick) ?? false
        self.hideEmptyPreviews = try c.decodeIfPresent(Bool.self, forKey: .hideEmptyPreviews) ?? false
        self.imageCacheLifespanSec = try c.decodeIfPresent(Int.self, forKey: .imageCacheLifespanSec) ?? 30
    }
}

public struct DockFolderPopConfig: Codable, Equatable, Sendable {
    public static let minItems = 8
    public static let maxItemsAllowed = 64

    public var isEnabled: Bool
    public var defaultSort: DockFolderSortBy
    public var sortAscending: Bool
    public var showHiddenFiles: Bool
    public var maxItems: Int

    public init(
        isEnabled: Bool = true,
        defaultSort: DockFolderSortBy = .modified,
        sortAscending: Bool = false,
        showHiddenFiles: Bool = false,
        maxItems: Int = 24
    ) {
        self.isEnabled = isEnabled
        self.defaultSort = defaultSort
        self.sortAscending = sortAscending
        self.showHiddenFiles = showHiddenFiles
        self.maxItems = maxItems
    }
}

public struct DockMediaWidgetConfig: Codable, Equatable, Sendable {
    public var isEnabled: Bool
    public var showAppleMusic: Bool
    public var showSpotify: Bool
    /// Strictly opt-in: sends track/artist metadata over HTTPS to lrclib.net only when enabled.
    public var allowOnlineLyrics: Bool

    public init(
        isEnabled: Bool = true,
        showAppleMusic: Bool = true,
        showSpotify: Bool = true,
        allowOnlineLyrics: Bool = false
    ) {
        self.isEnabled = isEnabled
        self.showAppleMusic = showAppleMusic
        self.showSpotify = showSpotify
        self.allowOnlineLyrics = allowOnlineLyrics
    }
}

public struct DockCalendarWidgetConfig: Codable, Equatable, Sendable {
    public static let minEvents = 1
    public static let maxEventsAllowed = 12

    /// Strictly opt-in so SideClick never prompts for Calendar access until turned on.
    public var isEnabled: Bool
    public var showAllDayEvents: Bool
    public var maxEvents: Int
    public var showJoinMeetingButton: Bool

    public init(
        isEnabled: Bool = false,
        showAllDayEvents: Bool = true,
        maxEvents: Int = 6,
        showJoinMeetingButton: Bool = true
    ) {
        self.isEnabled = isEnabled
        self.showAllDayEvents = showAllDayEvents
        self.maxEvents = maxEvents
        self.showJoinMeetingButton = showJoinMeetingButton
    }
}

public struct DockGesturesConfig: Codable, Equatable, Sendable {
    public var scrollAction: DockScrollAction
    /// Enables Command+Right-Click to quit and Command+Option+Right-Click to force quit Dock apps.
    public var quickQuitEnabled: Bool

    public init(
        scrollAction: DockScrollAction = .disabled,
        quickQuitEnabled: Bool = false
    ) {
        self.scrollAction = scrollAction
        self.quickQuitEnabled = quickQuitEnabled
    }
}

public struct DockActiveIndicatorConfig: Codable, Equatable, Sendable {
    public static let minThicknessPt: Double = 2.0
    public static let maxThicknessPt: Double = 8.0
    public static let minLengthPt: Double = 10.0
    public static let maxLengthPt: Double = 48.0

    public var isEnabled: Bool
    public var style: DockIndicatorStyle
    public var thicknessPt: Double
    public var lengthPt: Double
    public var useAccentColor: Bool
    public var hideInFullscreen: Bool

    public init(
        isEnabled: Bool = false,
        style: DockIndicatorStyle = .pill,
        thicknessPt: Double = 4.0,
        lengthPt: Double = 24.0,
        useAccentColor: Bool = true,
        hideInFullscreen: Bool = true
    ) {
        self.isEnabled = isEnabled
        self.style = style
        self.thicknessPt = thicknessPt
        self.lengthPt = lengthPt
        self.useAccentColor = useAccentColor
        self.hideInFullscreen = hideInFullscreen
    }
}

public struct WindowSnapConfig: Codable, Equatable, Sendable {
    public static let minGapPt: Double = 0.0
    public static let maxGapPt: Double = 24.0

    public var isEnabled: Bool
    public var moveModifier: WindowSnapModifier
    public var resizeModifier: WindowSnapModifier
    public var edgeSnapEnabled: Bool
    public var gridPreset: WindowSnapGridPreset
    public var windowGapPt: Double

    public init(
        isEnabled: Bool = false,
        moveModifier: WindowSnapModifier = .controlOption,
        resizeModifier: WindowSnapModifier = .optionShift,
        edgeSnapEnabled: Bool = true,
        gridPreset: WindowSnapGridPreset = .halvesAndQuarters,
        windowGapPt: Double = 8.0
    ) {
        self.isEnabled = isEnabled
        self.moveModifier = moveModifier
        self.resizeModifier = resizeModifier
        self.edgeSnapEnabled = edgeSnapEnabled
        self.gridPreset = gridPreset
        self.windowGapPt = windowGapPt
    }
}

public struct DockPreviewFilterConfig: Codable, Equatable, Sendable {
    public static let maxExcludedApps = 128
    public static let maxExcludedTitles = 64
    public static let maxStringLength = 120

    public var excludedBundleIds: [String]
    public var excludedTitleSubstrings: [String]

    public init(
        excludedBundleIds: [String] = [],
        excludedTitleSubstrings: [String] = []
    ) {
        self.excludedBundleIds = excludedBundleIds
        self.excludedTitleSubstrings = excludedTitleSubstrings
    }
}

// MARK: - Root Configuration

public struct DockPreviewConfig: Codable, Equatable, Sendable {
    public var isEnabled: Bool
    public var screenRecordingSkipped: Bool
    public var hover: DockHoverPreviewConfig
    public var folderPop: DockFolderPopConfig
    public var mediaWidget: DockMediaWidgetConfig
    public var calendarWidget: DockCalendarWidgetConfig
    public var dockGestures: DockGesturesConfig
    public var activeIndicator: DockActiveIndicatorConfig
    public var windowSnap: WindowSnapConfig
    public var filters: DockPreviewFilterConfig
    /// Strictly opt-in: gates AppleScript / CLI automation commands.
    public var automationEnabled: Bool

    public init(
        isEnabled: Bool = false,
        screenRecordingSkipped: Bool = false,
        hover: DockHoverPreviewConfig = DockHoverPreviewConfig(),
        folderPop: DockFolderPopConfig = DockFolderPopConfig(),
        mediaWidget: DockMediaWidgetConfig = DockMediaWidgetConfig(),
        calendarWidget: DockCalendarWidgetConfig = DockCalendarWidgetConfig(),
        dockGestures: DockGesturesConfig = DockGesturesConfig(),
        activeIndicator: DockActiveIndicatorConfig = DockActiveIndicatorConfig(),
        windowSnap: WindowSnapConfig = WindowSnapConfig(),
        filters: DockPreviewFilterConfig = DockPreviewFilterConfig(),
        automationEnabled: Bool = false
    ) {
        self.isEnabled = isEnabled
        self.screenRecordingSkipped = screenRecordingSkipped
        self.hover = hover
        self.folderPop = folderPop
        self.mediaWidget = mediaWidget
        self.calendarWidget = calendarWidget
        self.dockGestures = dockGestures
        self.activeIndicator = activeIndicator
        self.windowSnap = windowSnap
        self.filters = filters
        self.automationEnabled = automationEnabled
    }
}

// MARK: - Sanitizer

public enum DockPreviewConfigSanitizer {
    public static func sanitize(_ config: DockPreviewConfig) -> DockPreviewConfig {
        var r = config

        // Hover bounds
        r.hover.autoCompactThreshold = clampInt(
            r.hover.autoCompactThreshold,
            to: DockHoverPreviewConfig.minCompactThreshold...DockHoverPreviewConfig.maxCompactThreshold
        )
        r.hover.hoverDelayMs = clampInt(
            r.hover.hoverDelayMs,
            to: DockHoverPreviewConfig.minHoverDelayMs...DockHoverPreviewConfig.maxHoverDelayMs
        )
        r.hover.dismissDelayMs = clampInt(
            r.hover.dismissDelayMs,
            to: DockHoverPreviewConfig.minDismissDelayMs...DockHoverPreviewConfig.maxDismissDelayMs
        )
        r.hover.trafficLightButtonScale = clampDouble(
            r.hover.trafficLightButtonScale,
            to: DockHoverPreviewConfig.minTrafficLightScale...DockHoverPreviewConfig.maxTrafficLightScale,
            fallback: 1.0
        )
        r.hover.maxRowsBottomDock = clampInt(
            r.hover.maxRowsBottomDock,
            to: DockHoverPreviewConfig.minMaxGridCount...DockHoverPreviewConfig.maxMaxGridCount
        )
        r.hover.maxColumnsSideDock = clampInt(
            r.hover.maxColumnsSideDock,
            to: DockHoverPreviewConfig.minMaxGridCount...DockHoverPreviewConfig.maxMaxGridCount
        )
        r.hover.windowBufferPx = clampInt(
            r.hover.windowBufferPx,
            to: DockHoverPreviewConfig.minWindowBufferPx...DockHoverPreviewConfig.maxWindowBufferPx
        )
        r.hover.fadeOutDurationMs = clampInt(
            r.hover.fadeOutDurationMs,
            to: DockHoverPreviewConfig.minFadeOutDurationMs...DockHoverPreviewConfig.maxFadeOutDurationMs
        )
        r.hover.previewWidthPx = clampInt(
            r.hover.previewWidthPx,
            to: DockHoverPreviewConfig.minPreviewWidthPx...DockHoverPreviewConfig.maxPreviewWidthPx
        )
        r.hover.previewHeightPx = clampInt(
            r.hover.previewHeightPx,
            to: DockHoverPreviewConfig.minPreviewHeightPx...DockHoverPreviewConfig.maxPreviewHeightPx
        )
        r.hover.backgroundOpacity = clampDouble(
            r.hover.backgroundOpacity,
            to: DockHoverPreviewConfig.minBackgroundOpacity...DockHoverPreviewConfig.maxBackgroundOpacity,
            fallback: 1.0
        )
        r.hover.spacingScale = clampDouble(
            r.hover.spacingScale,
            to: DockHoverPreviewConfig.minSpacingScale...DockHoverPreviewConfig.maxSpacingScale,
            fallback: 0.5
        )
        r.hover.unselectedContentOpacity = clampDouble(
            r.hover.unselectedContentOpacity,
            to: DockHoverPreviewConfig.minUnselectedOpacity...DockHoverPreviewConfig.maxUnselectedOpacity,
            fallback: 0.75
        )
        r.hover.cornerRadiusPt = clampDouble(
            r.hover.cornerRadiusPt,
            to: DockHoverPreviewConfig.minCornerRadiusPt...DockHoverPreviewConfig.maxCornerRadiusPt,
            fallback: 20.0
        )
        r.hover.hoverHighlightOpacity = clampDouble(
            r.hover.hoverHighlightOpacity,
            to: DockHoverPreviewConfig.minHoverHighlightOpacity...DockHoverPreviewConfig.maxHoverHighlightOpacity,
            fallback: 0.40
        )
        r.hover.imageCacheLifespanSec = clampInt(
            r.hover.imageCacheLifespanSec,
            to: DockHoverPreviewConfig.minImageCacheLifespanSec...DockHoverPreviewConfig.maxImageCacheLifespanSec
        )
        let enabledSet = Set(r.hover.enabledTrafficLightButtons)
        r.hover.enabledTrafficLightButtons = DockTrafficLightButton.allCases.filter { enabledSet.contains($0) }

        // Folder Pop bounds
        r.folderPop.maxItems = clampInt(
            r.folderPop.maxItems,
            to: DockFolderPopConfig.minItems...DockFolderPopConfig.maxItemsAllowed
        )

        // Calendar bounds
        r.calendarWidget.maxEvents = clampInt(
            r.calendarWidget.maxEvents,
            to: DockCalendarWidgetConfig.minEvents...DockCalendarWidgetConfig.maxEventsAllowed
        )

        // Active Indicator bounds
        r.activeIndicator.thicknessPt = clampDouble(
            r.activeIndicator.thicknessPt,
            to: DockActiveIndicatorConfig.minThicknessPt...DockActiveIndicatorConfig.maxThicknessPt,
            fallback: 4.0
        )
        r.activeIndicator.lengthPt = clampDouble(
            r.activeIndicator.lengthPt,
            to: DockActiveIndicatorConfig.minLengthPt...DockActiveIndicatorConfig.maxLengthPt,
            fallback: 24.0
        )

        // Window Snap bounds
        r.windowSnap.windowGapPt = clampDouble(
            r.windowSnap.windowGapPt,
            to: WindowSnapConfig.minGapPt...WindowSnapConfig.maxGapPt,
            fallback: 8.0
        )

        // Deduplicated, truncated filters
        r.filters.excludedBundleIds = deduplicateStrings(
            r.filters.excludedBundleIds,
            maxCount: DockPreviewFilterConfig.maxExcludedApps,
            maxLength: DockPreviewFilterConfig.maxStringLength
        )
        r.filters.excludedTitleSubstrings = deduplicateStrings(
            r.filters.excludedTitleSubstrings,
            maxCount: DockPreviewFilterConfig.maxExcludedTitles,
            maxLength: DockPreviewFilterConfig.maxStringLength
        )

        return r
    }

    /// Resets every opt-in privacy/network/destructive/automation flag for untrusted imports.
    public static func resetUntrustedConsentFlags(_ config: inout DockPreviewConfig) {
        config.isEnabled = false
        config.screenRecordingSkipped = false
        config.mediaWidget.allowOnlineLyrics = false
        config.calendarWidget.isEnabled = false
        config.dockGestures.scrollAction = .disabled
        config.dockGestures.quickQuitEnabled = false
        config.windowSnap.isEnabled = false
        config.automationEnabled = false
    }

    private static func clampInt(_ value: Int, to range: ClosedRange<Int>) -> Int {
        min(max(value, range.lowerBound), range.upperBound)
    }

    private static func clampDouble(_ value: Double, to range: ClosedRange<Double>, fallback: Double) -> Double {
        guard value.isFinite else { return fallback }
        return min(max(value, range.lowerBound), range.upperBound)
    }

    private static func deduplicateStrings(_ items: [String], maxCount: Int, maxLength: Int) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        result.reserveCapacity(min(items.count, maxCount))
        for raw in items {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let clipped = String(trimmed.prefix(maxLength))
            guard seen.insert(clipped.lowercased()).inserted else { continue }
            result.append(clipped)
            if result.count >= maxCount { break }
        }
        return result
    }
}
