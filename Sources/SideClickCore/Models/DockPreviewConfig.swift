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
        cardSwipeActionsEnabled: Bool = true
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
