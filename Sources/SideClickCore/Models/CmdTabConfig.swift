import Carbon.HIToolbox
import Foundation

// MARK: - Cmd+Tab Appearance & Layout Enums

public enum CmdTabAppearanceStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case thumbnails
    case stage
    case list
    case appIcons
    case titles

    public var id: String { rawValue }
}

public enum CmdTabAppearanceSize: String, Codable, CaseIterable, Identifiable, Sendable {
    case auto
    case small
    case medium
    case large

    public var id: String { rawValue }
}

public enum CmdTabThemeMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case system
    case light
    case dark

    public var id: String { rawValue }
}

public enum CmdTabShowOnScreen: String, Codable, CaseIterable, Identifiable, Sendable {
    case active
    case mouse
    case main
    case everyScreen

    public var id: String { rawValue }
}

public enum CmdTabTitleDisplay: String, Codable, CaseIterable, Identifiable, Sendable {
    case windowTitle
    case appName
    case appAndWindowTitle

    public var id: String { rawValue }
}

public enum CmdTabTitleTruncation: String, Codable, CaseIterable, Identifiable, Sendable {
    case end
    case middle
    case start

    public var id: String { rawValue }
}

// MARK: - Shortcut Slot & Filtering Enums

public enum CmdTabShortcutStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case focusOnRelease
    case doNothingOnRelease
    case searchOnRelease

    public var id: String { rawValue }
}

public enum CmdTabAppsFilter: String, Codable, CaseIterable, Identifiable, Sendable {
    case all
    case active
    case nonActive

    public var id: String { rawValue }
}

public enum CmdTabSpacesFilter: String, Codable, CaseIterable, Identifiable, Sendable {
    case all
    case active

    public var id: String { rawValue }
}

public enum CmdTabScreensFilter: String, Codable, CaseIterable, Identifiable, Sendable {
    case all
    case active

    public var id: String { rawValue }
}

public enum CmdTabShowHow: String, Codable, CaseIterable, Identifiable, Sendable {
    case show
    case showAtEnd
    case hide

    public var id: String { rawValue }
}

public enum CmdTabGroupApps: String, Codable, CaseIterable, Identifiable, Sendable {
    case allWindows
    case onePerApp

    public var id: String { rawValue }
}

public enum CmdTabWindowOrder: String, Codable, CaseIterable, Identifiable, Sendable {
    case recentlyFocused
    case alphabetical
    case creation
    case space

    public var id: String { rawValue }
}

// MARK: - Gestures, Controls & Exceptions Enums

public enum CmdTabTrackpadGesture: String, Codable, CaseIterable, Identifiable, Sendable {
    case disabled
    case threeFingerHorizontal
    case fourFingerHorizontal

    public var id: String { rawValue }
}

public enum CmdTabCursorFollowFocus: String, Codable, CaseIterable, Identifiable, Sendable {
    case never
    case differentScreen
    case always

    public var id: String { rawValue }
}

public enum CmdTabHidePolicy: String, Codable, CaseIterable, Identifiable, Sendable {
    case never
    case always
    case whenNoOpenWindow

    public var id: String { rawValue }
}

public enum CmdTabIgnorePolicy: String, Codable, CaseIterable, Identifiable, Sendable {
    case never
    case always
    case whenFullscreen

    public var id: String { rawValue }
}

public enum CmdTabNativeMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case off
    case enhance
    case replace

    public var id: String { rawValue }
}

public enum CmdTabStripPosition: String, Codable, CaseIterable, Identifiable, Sendable {
    case auto
    case above
    case below

    public var id: String { rawValue }
}

// MARK: - Composite Configuration Models

public struct CmdTabShortcutSlot: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var isEnabled: Bool
    public var trigger: KeyCombo
    public var shortcutStyle: CmdTabShortcutStyle
    public var appsToShow: CmdTabAppsFilter
    public var spacesToShow: CmdTabSpacesFilter
    public var screensToShow: CmdTabScreensFilter
    public var showMinimized: CmdTabShowHow
    public var showHidden: CmdTabShowHow
    public var showFullscreen: CmdTabShowHow
    public var showWindowlessApps: CmdTabShowHow
    public var groupByApp: CmdTabGroupApps
    public var windowOrder: CmdTabWindowOrder

    public init(
        id: UUID = UUID(),
        name: String,
        isEnabled: Bool = true,
        trigger: KeyCombo,
        shortcutStyle: CmdTabShortcutStyle = .focusOnRelease,
        appsToShow: CmdTabAppsFilter = .all,
        spacesToShow: CmdTabSpacesFilter = .all,
        screensToShow: CmdTabScreensFilter = .all,
        showMinimized: CmdTabShowHow = .show,
        showHidden: CmdTabShowHow = .show,
        showFullscreen: CmdTabShowHow = .show,
        showWindowlessApps: CmdTabShowHow = .showAtEnd,
        groupByApp: CmdTabGroupApps = .allWindows,
        windowOrder: CmdTabWindowOrder = .recentlyFocused
    ) {
        self.id = id
        self.name = name
        self.isEnabled = isEnabled
        self.trigger = trigger
        self.shortcutStyle = shortcutStyle
        self.appsToShow = appsToShow
        self.spacesToShow = spacesToShow
        self.screensToShow = screensToShow
        self.showMinimized = showMinimized
        self.showHidden = showHidden
        self.showFullscreen = showFullscreen
        self.showWindowlessApps = showWindowlessApps
        self.groupByApp = groupByApp
        self.windowOrder = windowOrder
    }
}

public struct CmdTabAppearanceConfig: Codable, Equatable, Sendable {
    public static let minAutoCompactThreshold = 3
    public static let maxAutoCompactThreshold = 12
    public static let minListPanelWidthScale: Double = 0.75
    public static let maxListPanelWidthScale: Double = 1.60

    public var style: CmdTabAppearanceStyle
    public var size: CmdTabAppearanceSize
    public var theme: CmdTabThemeMode
    public var showOnScreen: CmdTabShowOnScreen
    public var titleDisplay: CmdTabTitleDisplay
    public var titleTruncation: CmdTabTitleTruncation
    public var showStatusIcons: Bool
    public var showSpaceBadges: Bool
    public var showTrafficLightsOnHover: Bool
    public var previewSelectedWindow: Bool
    public var fadeOutAnimation: Bool
    public var panelAnimations: Bool
    public var showDockBadges: Bool
    public var liveThumbnailRefresh: Bool
    public var searchBrowserTabs: Bool
    public var backgroundPrewarm: Bool
    public var listPanelWidthScale: Double
    public var customChromiumBrowserBundleIDs: [String]
    public var windowDisplayDelayMs: Int
    public var autoCompactThreshold: Int?

    public init(
        style: CmdTabAppearanceStyle = .thumbnails,
        size: CmdTabAppearanceSize = .medium,
        theme: CmdTabThemeMode = .system,
        showOnScreen: CmdTabShowOnScreen = .active,
        titleDisplay: CmdTabTitleDisplay = .appName,
        titleTruncation: CmdTabTitleTruncation = .middle,
        showStatusIcons: Bool = true,
        showSpaceBadges: Bool = true,
        showTrafficLightsOnHover: Bool = false,
        previewSelectedWindow: Bool = false,
        fadeOutAnimation: Bool = true,
        panelAnimations: Bool = true,
        showDockBadges: Bool = true,
        liveThumbnailRefresh: Bool = true,
        searchBrowserTabs: Bool = false,
        backgroundPrewarm: Bool = true,
        listPanelWidthScale: Double = 1.0,
        customChromiumBrowserBundleIDs: [String] = [],
        windowDisplayDelayMs: Int = 80,
        autoCompactThreshold: Int? = nil
    ) {
        self.style = style
        self.size = size
        self.theme = theme
        self.showOnScreen = showOnScreen
        self.titleDisplay = titleDisplay
        self.titleTruncation = titleTruncation
        self.showStatusIcons = showStatusIcons
        self.showSpaceBadges = showSpaceBadges
        self.showTrafficLightsOnHover = showTrafficLightsOnHover
        self.previewSelectedWindow = previewSelectedWindow
        self.fadeOutAnimation = fadeOutAnimation
        self.panelAnimations = panelAnimations
        self.showDockBadges = showDockBadges
        self.liveThumbnailRefresh = liveThumbnailRefresh
        self.searchBrowserTabs = searchBrowserTabs
        self.backgroundPrewarm = backgroundPrewarm
        self.listPanelWidthScale = min(max(listPanelWidthScale, Self.minListPanelWidthScale), Self.maxListPanelWidthScale)
        self.customChromiumBrowserBundleIDs = CmdTabBrowserTabsService.sanitizeCustomBundleIDs(customChromiumBrowserBundleIDs)
        self.windowDisplayDelayMs = windowDisplayDelayMs
        self.autoCompactThreshold = autoCompactThreshold
    }

    private enum CodingKeys: String, CodingKey {
        case style, size, theme, showOnScreen, titleDisplay, titleTruncation
        case showStatusIcons, showSpaceBadges, showTrafficLightsOnHover
        case previewSelectedWindow, fadeOutAnimation
        case panelAnimations, showDockBadges, liveThumbnailRefresh, searchBrowserTabs
        case backgroundPrewarm, listPanelWidthScale, customChromiumBrowserBundleIDs
        case windowDisplayDelayMs, autoCompactThreshold
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.style = try c.decodeIfPresent(CmdTabAppearanceStyle.self, forKey: .style) ?? .thumbnails
        self.size = try c.decodeIfPresent(CmdTabAppearanceSize.self, forKey: .size) ?? .medium
        self.theme = try c.decodeIfPresent(CmdTabThemeMode.self, forKey: .theme) ?? .system
        self.showOnScreen = try c.decodeIfPresent(CmdTabShowOnScreen.self, forKey: .showOnScreen) ?? .active
        self.titleDisplay = try c.decodeIfPresent(CmdTabTitleDisplay.self, forKey: .titleDisplay) ?? .appName
        self.titleTruncation = try c.decodeIfPresent(CmdTabTitleTruncation.self, forKey: .titleTruncation) ?? .middle
        self.showStatusIcons = try c.decodeIfPresent(Bool.self, forKey: .showStatusIcons) ?? true
        self.showSpaceBadges = try c.decodeIfPresent(Bool.self, forKey: .showSpaceBadges) ?? true
        self.showTrafficLightsOnHover = try c.decodeIfPresent(Bool.self, forKey: .showTrafficLightsOnHover) ?? false
        self.previewSelectedWindow = try c.decodeIfPresent(Bool.self, forKey: .previewSelectedWindow) ?? false
        self.fadeOutAnimation = try c.decodeIfPresent(Bool.self, forKey: .fadeOutAnimation) ?? true
        self.panelAnimations = try c.decodeIfPresent(Bool.self, forKey: .panelAnimations) ?? true
        self.showDockBadges = try c.decodeIfPresent(Bool.self, forKey: .showDockBadges) ?? true
        self.liveThumbnailRefresh = try c.decodeIfPresent(Bool.self, forKey: .liveThumbnailRefresh) ?? true
        self.searchBrowserTabs = try c.decodeIfPresent(Bool.self, forKey: .searchBrowserTabs) ?? false
        self.backgroundPrewarm = try c.decodeIfPresent(Bool.self, forKey: .backgroundPrewarm) ?? true
        let rawScale = try c.decodeIfPresent(Double.self, forKey: .listPanelWidthScale) ?? 1.0
        self.listPanelWidthScale = min(max(rawScale, Self.minListPanelWidthScale), Self.maxListPanelWidthScale)
        let rawCustomIDs = try c.decodeIfPresent([String].self, forKey: .customChromiumBrowserBundleIDs) ?? []
        self.customChromiumBrowserBundleIDs = CmdTabBrowserTabsService.sanitizeCustomBundleIDs(rawCustomIDs)
        self.windowDisplayDelayMs = try c.decodeIfPresent(Int.self, forKey: .windowDisplayDelayMs) ?? 80
        self.autoCompactThreshold = try c.decodeIfPresent(Int.self, forKey: .autoCompactThreshold)
    }
}

public struct CmdTabControlsConfig: Codable, Equatable, Sendable {
    public var arrowKeysEnabled: Bool
    public var vimKeysEnabled: Bool
    public var mouseHoverEnabled: Bool
    public var scrollWheelEnabled: Bool
    public var actionKeysEnabled: Bool
    public var showSearchHint: Bool
    public var cursorFollowFocus: CmdTabCursorFollowFocus
    public var middleClickToClose: Bool

    public init(
        arrowKeysEnabled: Bool = true,
        vimKeysEnabled: Bool = false,
        mouseHoverEnabled: Bool = true,
        scrollWheelEnabled: Bool = true,
        actionKeysEnabled: Bool = false,
        showSearchHint: Bool = false,
        cursorFollowFocus: CmdTabCursorFollowFocus = .never,
        middleClickToClose: Bool = true
    ) {
        self.arrowKeysEnabled = arrowKeysEnabled
        self.vimKeysEnabled = vimKeysEnabled
        self.mouseHoverEnabled = mouseHoverEnabled
        self.scrollWheelEnabled = scrollWheelEnabled
        self.actionKeysEnabled = actionKeysEnabled
        self.showSearchHint = showSearchHint
        self.cursorFollowFocus = cursorFollowFocus
        self.middleClickToClose = middleClickToClose
    }

    private enum CodingKeys: String, CodingKey {
        case arrowKeysEnabled, vimKeysEnabled, mouseHoverEnabled, scrollWheelEnabled
        case actionKeysEnabled, showSearchHint, cursorFollowFocus, middleClickToClose
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.arrowKeysEnabled = try c.decodeIfPresent(Bool.self, forKey: .arrowKeysEnabled) ?? true
        self.vimKeysEnabled = try c.decodeIfPresent(Bool.self, forKey: .vimKeysEnabled) ?? false
        self.mouseHoverEnabled = try c.decodeIfPresent(Bool.self, forKey: .mouseHoverEnabled) ?? true
        self.scrollWheelEnabled = try c.decodeIfPresent(Bool.self, forKey: .scrollWheelEnabled) ?? true
        self.actionKeysEnabled = try c.decodeIfPresent(Bool.self, forKey: .actionKeysEnabled) ?? false
        self.showSearchHint = try c.decodeIfPresent(Bool.self, forKey: .showSearchHint) ?? false
        self.cursorFollowFocus = try c.decodeIfPresent(CmdTabCursorFollowFocus.self, forKey: .cursorFollowFocus) ?? .never
        self.middleClickToClose = try c.decodeIfPresent(Bool.self, forKey: .middleClickToClose) ?? true
    }
}

public struct CmdTabAppException: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var bundleIdentifier: String
    public var displayName: String
    public var hidePolicy: CmdTabHidePolicy
    public var ignoreShortcutPolicy: CmdTabIgnorePolicy

    public init(
        id: UUID = UUID(),
        bundleIdentifier: String,
        displayName: String,
        hidePolicy: CmdTabHidePolicy = .never,
        ignoreShortcutPolicy: CmdTabIgnorePolicy = .never
    ) {
        self.id = id
        self.bundleIdentifier = bundleIdentifier
        self.displayName = displayName
        self.hidePolicy = hidePolicy
        self.ignoreShortcutPolicy = ignoreShortcutPolicy
    }
}

public struct CmdTabConfig: Codable, Equatable, Sendable {
    public static let minDisplayDelayMs = 0
    public static let maxDisplayDelayMs = 500
    public static let maxShortcuts = 5
    public static let maxExceptions = 128
    public static let maxStringLength = 120

    public static let nativeCommandTabSlotID = UUID(uuidString: "C7A80000-0000-4000-8000-000000000000")!
    public static let defaultAllWindowsSlotID = UUID(uuidString: "C7A80001-0000-4000-8000-000000000001")!
    public static let defaultActiveAppSlotID = UUID(uuidString: "C7A80002-0000-4000-8000-000000000002")!

    public static var defaultShortcuts: [CmdTabShortcutSlot] {
        [
            CmdTabShortcutSlot(
                id: defaultAllWindowsSlotID,
                name: "All Windows",
                isEnabled: true,
                trigger: KeyCombo(keyCode: UInt16(kVK_Tab), modifiers: [.option]),
                shortcutStyle: .focusOnRelease,
                appsToShow: .all,
                spacesToShow: .all,
                screensToShow: .all,
                showMinimized: .show,
                showHidden: .show,
                showFullscreen: .show,
                showWindowlessApps: .showAtEnd,
                groupByApp: .allWindows,
                windowOrder: .recentlyFocused
            ),
            CmdTabShortcutSlot(
                id: defaultActiveAppSlotID,
                name: "Active App Windows",
                isEnabled: true,
                trigger: KeyCombo(keyCode: UInt16(kVK_ANSI_Grave), modifiers: [.option]),
                shortcutStyle: .focusOnRelease,
                appsToShow: .active,
                spacesToShow: .all,
                screensToShow: .all,
                showMinimized: .show,
                showHidden: .show,
                showFullscreen: .show,
                showWindowlessApps: .hide,
                groupByApp: .allWindows,
                windowOrder: .recentlyFocused
            )
        ]
    }

    public var isEnabled: Bool
    public var nativeMode: CmdTabNativeMode
    public var enhancementStripPosition: CmdTabStripPosition
    public var screenRecordingSkipped: Bool
    public var shortcuts: [CmdTabShortcutSlot]
    public var trackpadGesture: CmdTabTrackpadGesture
    public var trackpadHapticFeedback: Bool
    public var appearance: CmdTabAppearanceConfig
    public var controls: CmdTabControlsConfig
    public var exceptions: [CmdTabAppException]

    /// Backward-compatible view onto `nativeMode == .replace`.
    public var overrideNativeCommandTab: Bool {
        get { nativeMode == .replace }
        set {
            if newValue {
                nativeMode = .replace
            } else if nativeMode == .replace {
                nativeMode = .off
            }
        }
    }

    public init(
        isEnabled: Bool = false,
        nativeMode: CmdTabNativeMode? = nil,
        overrideNativeCommandTab: Bool = false,
        enhancementStripPosition: CmdTabStripPosition = .auto,
        screenRecordingSkipped: Bool = false,
        shortcuts: [CmdTabShortcutSlot] = CmdTabConfig.defaultShortcuts,
        trackpadGesture: CmdTabTrackpadGesture = .disabled,
        trackpadHapticFeedback: Bool = true,
        appearance: CmdTabAppearanceConfig = CmdTabAppearanceConfig(),
        controls: CmdTabControlsConfig = CmdTabControlsConfig(),
        exceptions: [CmdTabAppException] = []
    ) {
        self.isEnabled = isEnabled
        self.nativeMode = nativeMode ?? (overrideNativeCommandTab ? .replace : .off)
        self.enhancementStripPosition = enhancementStripPosition
        self.screenRecordingSkipped = screenRecordingSkipped
        self.shortcuts = shortcuts
        self.trackpadGesture = trackpadGesture
        self.trackpadHapticFeedback = trackpadHapticFeedback
        self.appearance = appearance
        self.controls = controls
        self.exceptions = exceptions
    }

    private enum CodingKeys: String, CodingKey {
        case isEnabled
        case nativeMode
        case overrideNativeCommandTab
        case enhancementStripPosition
        case screenRecordingSkipped
        case shortcuts
        case trackpadGesture
        case trackpadHapticFeedback
        case appearance
        case controls
        case exceptions
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.isEnabled = try c.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? false
        if let decodedMode = try c.decodeIfPresent(CmdTabNativeMode.self, forKey: .nativeMode) {
            self.nativeMode = decodedMode
        } else if (try c.decodeIfPresent(Bool.self, forKey: .overrideNativeCommandTab)) == true {
            self.nativeMode = .replace
        } else {
            self.nativeMode = .off
        }
        self.enhancementStripPosition = try c.decodeIfPresent(CmdTabStripPosition.self, forKey: .enhancementStripPosition) ?? .auto
        self.screenRecordingSkipped = try c.decodeIfPresent(Bool.self, forKey: .screenRecordingSkipped) ?? false
        self.shortcuts = try c.decodeIfPresent([CmdTabShortcutSlot].self, forKey: .shortcuts) ?? CmdTabConfig.defaultShortcuts
        self.trackpadGesture = try c.decodeIfPresent(CmdTabTrackpadGesture.self, forKey: .trackpadGesture) ?? .disabled
        self.trackpadHapticFeedback = try c.decodeIfPresent(Bool.self, forKey: .trackpadHapticFeedback) ?? true
        self.appearance = try c.decodeIfPresent(CmdTabAppearanceConfig.self, forKey: .appearance) ?? CmdTabAppearanceConfig()
        self.controls = try c.decodeIfPresent(CmdTabControlsConfig.self, forKey: .controls) ?? CmdTabControlsConfig()
        self.exceptions = try c.decodeIfPresent([CmdTabAppException].self, forKey: .exceptions) ?? []
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(isEnabled, forKey: .isEnabled)
        try c.encode(nativeMode, forKey: .nativeMode)
        try c.encode(overrideNativeCommandTab, forKey: .overrideNativeCommandTab)
        try c.encode(enhancementStripPosition, forKey: .enhancementStripPosition)
        try c.encode(screenRecordingSkipped, forKey: .screenRecordingSkipped)
        try c.encode(shortcuts, forKey: .shortcuts)
        try c.encode(trackpadGesture, forKey: .trackpadGesture)
        try c.encode(trackpadHapticFeedback, forKey: .trackpadHapticFeedback)
        try c.encode(appearance, forKey: .appearance)
        try c.encode(controls, forKey: .controls)
        try c.encode(exceptions, forKey: .exceptions)
    }
}

public enum CmdTabConfigSanitizer {
    public static func sanitize(_ config: CmdTabConfig) -> CmdTabConfig {
        var result = config

        result.appearance.windowDisplayDelayMs = min(
            max(result.appearance.windowDisplayDelayMs, CmdTabConfig.minDisplayDelayMs),
            CmdTabConfig.maxDisplayDelayMs
        )
        if let threshold = result.appearance.autoCompactThreshold {
            if threshold < CmdTabAppearanceConfig.minAutoCompactThreshold {
                result.appearance.autoCompactThreshold = nil
            } else {
                result.appearance.autoCompactThreshold = min(threshold, CmdTabAppearanceConfig.maxAutoCompactThreshold)
            }
        }

        var seenSlotIDs = Set<UUID>()
        let validShortcuts = result.shortcuts.compactMap { slot -> CmdTabShortcutSlot? in
            guard GlobalHotkeyManager.isValidGlobalHotkey(slot.trigger) else { return nil }
            guard seenSlotIDs.insert(slot.id).inserted else { return nil }
            var copy = slot
            let trimmed = slot.name.trimmingCharacters(in: .whitespacesAndNewlines)
            copy.name = trimmed.isEmpty ? slot.trigger.displayTitle : String(trimmed.prefix(CmdTabConfig.maxStringLength))
            return copy
        }
        if validShortcuts.isEmpty {
            result.shortcuts = CmdTabConfig.defaultShortcuts
        } else {
            result.shortcuts = Array(validShortcuts.prefix(CmdTabConfig.maxShortcuts))
        }

        var seenBundles = Set<String>()
        var cleanExceptions: [CmdTabAppException] = []
        cleanExceptions.reserveCapacity(min(result.exceptions.count, CmdTabConfig.maxExceptions))
        for entry in result.exceptions {
            let bundle = entry.bundleIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !bundle.isEmpty else { continue }
            let key = bundle.lowercased()
            guard seenBundles.insert(key).inserted else { continue }
            let name = entry.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
            cleanExceptions.append(
                CmdTabAppException(
                    id: entry.id,
                    bundleIdentifier: String(bundle.prefix(200)),
                    displayName: name.isEmpty ? String(bundle.prefix(CmdTabConfig.maxStringLength)) : String(name.prefix(CmdTabConfig.maxStringLength)),
                    hidePolicy: entry.hidePolicy,
                    ignoreShortcutPolicy: entry.ignoreShortcutPolicy
                )
            )
            if cleanExceptions.count >= CmdTabConfig.maxExceptions {
                break
            }
        }
        result.exceptions = cleanExceptions

        return result
    }
}
