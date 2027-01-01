import AppKit
import Carbon.HIToolbox
import Combine
import SideClickCore
import SwiftUI

/// Main-actor runtime orchestrating SideClick's clean-room Cmd+Tab Window Switcher.
/// Zero global keyDown monitors while idle; temporary local monitors run only while the HUD is active.
@MainActor
public final class CmdTabRuntime: ObservableObject {
    @Published public private(set) var screenRecordingStatus: CmdTabScreenRecordingStatus = .notGranted
    @Published public private(set) var isSessionActive: Bool = false
    @Published public private(set) var isOverlayVisible: Bool = false

    public let bridgeAvailable: Bool = CmdTabSkyLightBridge.shared.isAvailable
    public let canOverrideNativeCommandTab: Bool = CmdTabSkyLightBridge.shared.canOverrideNativeCommandTab

    private let catalogService = CmdTabWindowCatalogService()
    private let overlayController = CmdTabOverlayPanelController()
    private let trackpadMonitor = CmdTabTrackpadGestureMonitor()

    private var configProvider: (() -> AppConfig)?
    private var session = CmdTabSessionStateMachine()
    private var activeModels: [CmdTabOverlayItemModel] = []
    private var iconCache: [String: NSImage] = [:]
    private var dockBadges: [String: String] = [:]
    private var mruBundleOrder: [String] = []
    private var previousFrontmostApp: NSRunningApplication?
    private var delayTask: Task<Void, Never>?
    private var summonTask: Task<Void, Never>?
    private var thumbnailTask: Task<Void, Never>?
    private var previewTask: Task<Void, Never>?
    private var heroCaptureTask: Task<Void, Never>?
    private var prewarmTask: Task<Void, Never>?
    private var dockBadgesTask: Task<Void, Never>?
    private var browserTabsTask: Task<Void, Never>?
    private var removalTask: Task<Void, Never>?
    private var removingIDs: Set<String> = []
    private var didRequestBrowserTabsInSession: Bool = false
    private var heroTransitionDirection: Int = 0
    private var sessionGeneration: UInt64 = 0
    private var thumbnailGeneration: UInt64 = 0
    private var activeInteractiveCaptureID: UInt64?

    nonisolated(unsafe) private var appActivationObserver: NSObjectProtocol?
    nonisolated(unsafe) private var activeKeyMonitor: Any?
    nonisolated(unsafe) private var activeFlagsGlobalMonitor: Any?
    nonisolated(unsafe) private var activeFlagsLocalMonitor: Any?
    nonisolated(unsafe) private var activeScrollMonitor: Any?
    nonisolated(unsafe) private var activeOutsideClickMonitor: Any?
    nonisolated(unsafe) private var activeLocalClickMonitor: Any?
    nonisolated(unsafe) private var repeatTimer: Timer?
    nonisolated(unsafe) private var liveRefreshTimer: Timer?
    private var isPreviewDemoSession: Bool = false
    private var activeHoldModifiers: ModifierFlags = []
    private var isContextMenuOpen: Bool = false
    nonisolated(unsafe) private var menuBeginObserver: NSObjectProtocol?
    nonisolated(unsafe) private var menuEndObserver: NSObjectProtocol?

    // Native Command+Tab Enhancement Strip state
    private let nativeSwitcherAX = DockAXObserverService()
    private var stripModels: [CmdTabOverlayItemModel] = []
    private var stripTask: Task<Void, Never>?

    deinit {
        summonTask?.cancel()
        delayTask?.cancel()
        thumbnailTask?.cancel()
        previewTask?.cancel()
        heroCaptureTask?.cancel()
        prewarmTask?.cancel()
        dockBadgesTask?.cancel()
        browserTabsTask?.cancel()
        removalTask?.cancel()
        stripTask?.cancel()
        repeatTimer?.invalidate()
        liveRefreshTimer?.invalidate()
        if let appActivationObserver { NSWorkspace.shared.notificationCenter.removeObserver(appActivationObserver) }
        if let menuBeginObserver { NotificationCenter.default.removeObserver(menuBeginObserver) }
        if let menuEndObserver { NotificationCenter.default.removeObserver(menuEndObserver) }
        if let activeKeyMonitor { NSEvent.removeMonitor(activeKeyMonitor) }
        if let activeFlagsGlobalMonitor { NSEvent.removeMonitor(activeFlagsGlobalMonitor) }
        if let activeFlagsLocalMonitor { NSEvent.removeMonitor(activeFlagsLocalMonitor) }
        if let activeScrollMonitor { NSEvent.removeMonitor(activeScrollMonitor) }
        if let activeOutsideClickMonitor { NSEvent.removeMonitor(activeOutsideClickMonitor) }
        if let activeLocalClickMonitor { NSEvent.removeMonitor(activeLocalClickMonitor) }
    }

    public init() {
        menuBeginObserver = NotificationCenter.default.addObserver(
            forName: NSMenu.didBeginTrackingNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isOverlayVisible else { return }
                self.isContextMenuOpen = true
            }
        }
        menuEndObserver = NotificationCenter.default.addObserver(
            forName: NSMenu.didEndTrackingNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.isContextMenuOpen = false
            }
        }
        trackpadMonitor.onSwipeBegan = { [weak self] isReverse in
            self?.summonFromTrackpad(isReverse: isReverse)
        }
        trackpadMonitor.onSwipeStep = { [weak self] delta in
            self?.cycleActiveSession(delta: delta)
        }
        trackpadMonitor.onSwipeEnded = { [weak self] in
            self?.confirmActiveSession()
        }
    }

    public func attach(configProvider: @escaping () -> AppConfig) {
        self.configProvider = configProvider
        refreshPermissions()
        syncConfiguration()
    }

    public func refreshPermissions() {
        let skipped = configProvider?().cmdTab.screenRecordingSkipped ?? false
        screenRecordingStatus = CmdTabScreenRecordingPermission.currentStatus(skippedByUser: skipped)
    }

    public func syncConfiguration() {
        guard let config = configProvider?() else { return }
        let cmdCfg = config.cmdTab
        let active = cmdCfg.isEnabled && !config.isPaused

        screenRecordingStatus = CmdTabScreenRecordingPermission.currentStatus(skippedByUser: cmdCfg.screenRecordingSkipped)

        if active {
            installActivationObserverIfNeeded()
        } else {
            removeActivationObserver()
            prewarmTask?.cancel()
            prewarmTask = nil
            cancelActiveSession(restorePreviousApp: false)
            CmdTabThumbnailCaptureService.shared.clearCache()
        }

        // Safely manage native macOS Command+Tab 3-way mode (.off | .enhance | .replace)
        // Also take over automatically if any enabled shortcut slot explicitly binds Command+Tab.
        let slotUsesCommandTab = cmdCfg.shortcuts.contains {
            $0.isEnabled && $0.trigger.keyCode == UInt16(kVK_Tab) && $0.trigger.modifiers.contains(.command)
        }
        let shouldReplace = active && canOverrideNativeCommandTab && (cmdCfg.nativeMode == .replace || slotUsesCommandTab)
        _ = CmdTabSkyLightBridge.shared.setNativeCommandTabOverridden(shouldReplace)

        let shouldEnhance = active && cmdCfg.nativeMode == .enhance && !shouldReplace
        if shouldEnhance {
            nativeSwitcherAX.onNativeSwitcherChanged = { [weak self] state in
                self?.handleNativeSwitcherChanged(state)
            }
            nativeSwitcherAX.sync(
                hoverEnabled: false,
                switcherEnhanceEnabled: true,
                scrollAction: .disabled,
                quickQuitEnabled: false
            )
        } else {
            nativeSwitcherAX.stopAll()
            stripTask?.cancel()
            stripTask = nil
            overlayController.dismissEnhancementStrip(animated: false)
        }

        // Sync opt-in trackpad gesture monitor
        trackpadMonitor.sync(
            gesture: cmdCfg.trackpadGesture,
            hapticsEnabled: cmdCfg.trackpadHapticFeedback,
            isActive: active
        )
    }

    public func shutdown() {
        if let menuBeginObserver { NotificationCenter.default.removeObserver(menuBeginObserver); self.menuBeginObserver = nil }
        if let menuEndObserver { NotificationCenter.default.removeObserver(menuEndObserver); self.menuEndObserver = nil }
        removeActivationObserver()
        cancelActiveSession(restorePreviousApp: false)
        nativeSwitcherAX.stopAll()
        stripTask?.cancel()
        stripTask = nil
        overlayController.dismissEnhancementStrip(animated: false)
        trackpadMonitor.stop()
        CmdTabThumbnailCaptureService.shared.clearCache()
        CmdTabSkyLightBridge.shared.restoreNativeCommandTabIfNeeded()
    }

    // MARK: - Summoning & Hotkey Repeat

    public func handleHotkeyReleased() {
        stopRepeat()
    }

    public func summonFromSlot(id slotID: UUID, isReverse: Bool) {
        guard let config = configProvider?(), config.cmdTab.isEnabled, !config.isPaused else { return }

        let resolvedSlot: CmdTabShortcutSlot
        if slotID == CmdTabConfig.nativeCommandTabSlotID {
            guard config.cmdTab.overrideNativeCommandTab else { return }
            var nativeSlot = config.cmdTab.shortcuts.first ?? CmdTabConfig.defaultShortcuts[0]
            nativeSlot.id = CmdTabConfig.nativeCommandTabSlotID
            nativeSlot.isEnabled = true
            nativeSlot.trigger = KeyCombo(keyCode: UInt16(kVK_Tab), modifiers: [.command])
            resolvedSlot = nativeSlot
        } else {
            guard let slot = config.cmdTab.shortcuts.first(where: { $0.id == slotID && $0.isEnabled }) else { return }
            resolvedSlot = slot
        }

        if session.isActive {
            cycleActiveSession(delta: isReverse ? -1 : 1)
            startRepeat(keyCode: resolvedSlot.trigger.keyCode, isReverse: isReverse)
            return
        }

        let frontApp = NSWorkspace.shared.frontmostApplication
        let bundleID = frontApp?.bundleIdentifier
        let needsFullscreenCheck = bundleID.map { bid in
            config.cmdTab.exceptions.contains {
                $0.ignoreShortcutPolicy == .whenFullscreen &&
                $0.bundleIdentifier.caseInsensitiveCompare(bid) == .orderedSame
            }
        } ?? false
        let isFullscreen = (needsFullscreenCheck && frontApp != nil)
            ? CmdTabWindowCatalogService.isFrontmostWindowFullscreen(pid: frontApp!.processIdentifier)
            : false
        let ignored = CmdTabWindowFilterEngine.shouldIgnoreTrigger(
            frontmostBundleID: bundleID,
            isFrontmostFullscreen: isFullscreen,
            exceptions: config.cmdTab.exceptions
        )
        if ignored { return }

        beginSession(
            slot: resolvedSlot,
            initialReverse: isReverse,
            holdModifiers: resolvedSlot.trigger.modifiers,
            forceImmediate: false
        )
        startRepeat(keyCode: resolvedSlot.trigger.keyCode, isReverse: isReverse)
    }

    public func summonFromMouseOrAction() {
        guard let config = configProvider?(), config.cmdTab.isEnabled, !config.isPaused else { return }
        if session.isActive {
            cycleActiveSession(delta: 1)
            return
        }
        guard let slot = config.cmdTab.shortcuts.first(where: \.isEnabled) ?? CmdTabConfig.defaultShortcuts.first else {
            return
        }
        var stayOpenSlot = slot
        stayOpenSlot.shortcutStyle = .doNothingOnRelease
        beginSession(slot: stayOpenSlot, initialReverse: false, holdModifiers: [], forceImmediate: true)
    }

    public func summonPreview() {
        guard let config = configProvider?() else { return }
        let slot = config.cmdTab.shortcuts.first ?? CmdTabConfig.defaultShortcuts[0]
        var previewSlot = slot
        previewSlot.shortcutStyle = .doNothingOnRelease
        beginSession(
            slot: previewSlot,
            initialReverse: false,
            holdModifiers: [],
            forceImmediate: true,
            includeOwnWindow: true,
            isPreviewDemo: true
        )
    }

    private func summonFromTrackpad(isReverse: Bool) {
        guard let config = configProvider?(), config.cmdTab.isEnabled, !config.isPaused else { return }
        guard let slot = config.cmdTab.shortcuts.first(where: \.isEnabled) ?? CmdTabConfig.defaultShortcuts.first else { return }
        beginSession(slot: slot, initialReverse: isReverse, holdModifiers: [], forceImmediate: true)
    }

    private func startRepeat(keyCode: UInt16, isReverse: Bool) {
        stopRepeat()
        let interval = max(NSEvent.keyRepeatInterval, 0.033)
        let cgKey = CGKeyCode(keyCode)
        let keyStateReliable = CGEventSource.keyState(.combinedSessionState, key: cgKey)
        repeatTimer = Timer.scheduledTimer(withTimeInterval: max(NSEvent.keyRepeatDelay, 0.25), repeats: false) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.session.isActive else { return }
                if keyStateReliable && !CGEventSource.keyState(.combinedSessionState, key: cgKey) {
                    self.stopRepeat()
                    return
                }
                self.cycleActiveSession(delta: isReverse ? -1 : 1)
                self.repeatTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
                    Task { @MainActor [weak self] in
                        guard let self, self.session.isActive else {
                            self?.stopRepeat()
                            return
                        }
                        if keyStateReliable && !CGEventSource.keyState(.combinedSessionState, key: cgKey) {
                            self.stopRepeat()
                            return
                        }
                        self.cycleActiveSession(delta: isReverse ? -1 : 1)
                    }
                }
            }
        }
    }

    private func stopRepeat() {
        repeatTimer?.invalidate()
        repeatTimer = nil
    }

    private static func areModifiersCurrentlyHeld(_ required: ModifierFlags) -> Bool {
        let holdRequired = required.subtracting(.shift)
        guard !holdRequired.isEmpty else { return false }
        let liveFlags = CGEventSource.flagsState(.combinedSessionState)
        if holdRequired.contains(.command) && !liveFlags.contains(.maskCommand) { return false }
        if holdRequired.contains(.option) && !liveFlags.contains(.maskAlternate) { return false }
        if holdRequired.contains(.control) && !liveFlags.contains(.maskControl) { return false }
        return true
    }

    private func beginSession(
        slot: CmdTabShortcutSlot,
        initialReverse: Bool,
        holdModifiers: ModifierFlags,
        forceImmediate: Bool,
        includeOwnWindow: Bool = true,
        isPreviewDemo: Bool = false
    ) {
        guard configProvider?() != nil else { return }
        previousFrontmostApp = NSWorkspace.shared.frontmostApplication
        activeHoldModifiers = holdModifiers
        isPreviewDemoSession = isPreviewDemo
        didRequestBrowserTabsInSession = false
        removingIDs.removeAll()
        heroTransitionDirection = initialReverse ? -1 : 1

        let activeBundle = previousFrontmostApp?.bundleIdentifier
        let mruCopy = mruBundleOrder
        let catalog = catalogService

        // Enumerate off-main so a slow third-party app cannot stall invocation
        summonTask?.cancel()
        sessionGeneration &+= 1
        let summonGen = sessionGeneration
        summonTask = Task { @MainActor [weak self] in
            let snapshot = await Task.detached(priority: .userInitiated) {
                catalog.fetchSnapshot(
                    mruBundleOrder: mruCopy,
                    activeBundleID: activeBundle,
                    includeOwnWindow: includeOwnWindow
                )
            }.value
            guard let self,
                  !Task.isCancelled,
                  self.sessionGeneration == summonGen,
                  let currentCfg = self.configProvider?(),
                  isPreviewDemo || (currentCfg.cmdTab.isEnabled && !currentCfg.isPaused) else {
                return
            }

            let filtered = CmdTabWindowFilterEngine.filterAndSort(
                windows: snapshot.items,
                slot: slot,
                activeBundleID: activeBundle,
                activeSpaceID: snapshot.activeSpaceID,
                activeScreenID: snapshot.activeScreenID,
                exceptions: currentCfg.cmdTab.exceptions
            )

            guard !filtered.isEmpty else { return }

            self.session.begin(slot: slot, items: filtered, initialReverse: initialReverse)
            self.isSessionActive = true

            // Quick-tap: if hold modifier was already released, switch immediately without flashing the HUD.
            if !forceImmediate && !isPreviewDemo && !holdModifiers.isEmpty && slot.shortcutStyle == .focusOnRelease {
                if !Self.areModifiersCurrentlyHeld(holdModifiers) {
                    self.stopRepeat()
                    self.confirmActiveSession()
                    return
                }
            }

            self.refreshPermissions()
            self.dockBadges = currentCfg.cmdTab.appearance.showDockBadges ? CmdTabDockBadgesService.shared.cachedBadges() : [:]
            self.rebuildModels()
            self.loadThumbnailsIfAllowed(config: currentCfg)
            self.refreshDockBadgesIfEnabled(config: currentCfg, gen: summonGen)
            self.installActiveSessionMonitors()

            let delayMs = forceImmediate ? 0 : currentCfg.cmdTab.appearance.windowDisplayDelayMs
            if delayMs <= 0 {
                self.presentOverlay()
            } else {
                self.delayTask?.cancel()
                self.delayTask = Task { @MainActor [weak self] in
                    try? await Task.sleep(for: .milliseconds(delayMs))
                    guard !Task.isCancelled, let self, self.session.isActive, self.sessionGeneration == summonGen else { return }
                    self.presentOverlay()
                }
            }
        }
    }

    private func resolvedIsDark(for config: AppConfig) -> Bool {
        switch config.cmdTab.appearance.theme {
        case .dark: return true
        case .light: return false
        case .system:
            if let preferred = config.theme.preferredColorScheme {
                return preferred == .dark
            }
            let match = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .vibrantDark, .aqua])
            return match == .darkAqua || match == .vibrantDark
        }
    }

    private func presentOverlay() {
        guard session.isActive, let config = configProvider?() else { return }
        session.markVisible()
        isOverlayVisible = true
        let policy = CmdTabDeckLayoutEngine.resolveAnimationPolicy(
            settingEnabled: config.cmdTab.appearance.panelAnimations,
            reduceMotion: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        )
        overlayController.show(
            content: AnyView(makeOverlayView(config: config, isMirror: false)),
            mirrorContent: AnyView(makeOverlayView(config: config, isMirror: true)),
            onScreen: config.cmdTab.appearance.showOnScreen,
            anchorWindowBounds: session.selectedItem?.bounds,
            isDarkAppearance: resolvedIsDark(for: config),
            isSearching: session.isSearching,
            animated: true,
            fadesEnabled: policy.fades
        )
        if thumbnailTask == nil {
            loadThumbnailsIfAllowed(config: config)
        }
        updateFocusedPreviewIfAllowed(config: config)
        requestHeroSharpCaptureIfNeeded(config: config)
        startLiveRefreshTimerIfNeeded(config: config)
    }

    private func refreshOverlayIfVisible() {
        guard session.isActive, session.isVisible, let config = configProvider?() else { return }
        overlayController.updateContent(
            AnyView(makeOverlayView(config: config, isMirror: false)),
            mirrorContent: AnyView(makeOverlayView(config: config, isMirror: true)),
            onScreen: config.cmdTab.appearance.showOnScreen,
            isDarkAppearance: resolvedIsDark(for: config),
            isSearching: session.isSearching
        )
        updateFocusedPreviewIfAllowed(config: config)
        requestHeroSharpCaptureIfNeeded(config: config)
    }

    private func makeOverlayView(config: AppConfig, isMirror: Bool) -> CmdTabOverlayView {
        let searchBinding = Binding<String>(
            get: { [weak self] in self?.session.searchQuery ?? "" },
            set: { [weak self] newValue in
                guard let self else { return }
                self.session.updateSearch(newValue)
                self.rebuildModels()
                self.refreshOverlayIfVisible()
                if !newValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    self.fetchBrowserTabsIfEnabled(config: config)
                }
            }
        )

        return CmdTabOverlayView(
            items: activeModels,
            selectedIndex: session.selectedIndex,
            isSearching: session.isSearching,
            searchQuery: searchBinding,
            appearance: config.cmdTab.appearance,
            controls: config.cmdTab.controls,
            themeConfig: config.theme,
            hasScreenRecording: screenRecordingStatus == .granted,
            useLiquidGlass: isPreviewDemoSession,
            isMirror: isMirror,
            removingIDs: removingIDs,
            totalSearchCount: session.allItems.count,
            heroTransitionDirection: heroTransitionDirection,
            onDropFiles: { urls, item in
                CmdTabWindowActionExecutor.openFiles(urls, in: item)
            },
            onSelectIndex: { [weak self] idx in
                guard let self else { return }
                self.heroTransitionDirection = idx >= self.session.selectedIndex ? 1 : -1
                self.session.select(index: idx)
                self.refreshOverlayIfVisible()
                if config.cmdTab.appearance.style == .list {
                    self.loadThumbnailsIfAllowed(config: config)
                }
            },
            onActivateIndex: { [weak self] idx in
                guard let self else { return }
                self.session.select(index: idx)
                self.confirmActiveSession()
            },
            onCloseItem: { [weak self] item in
                self?.closeItem(item)
            },
            onMinimizeItem: { [weak self] item in
                self?.toggleMinimizeItem(item)
            },
            onToggleFullscreenItem: { [weak self] item in
                self?.toggleFullscreenItem(item)
            },
            onToggleHideItem: { [weak self] item in
                self?.toggleHideItem(item)
            },
            onQuitItem: { [weak self] item in
                self?.quitItem(item)
            },
            onForceQuitItem: { [weak self] item in
                self?.forceQuitItem(item)
            },
            onContextMenuOpenChanged: { [weak self] open in
                self?.isContextMenuOpen = open
            },
            onDismiss: { [weak self] in
                self?.cancelActiveSession(restorePreviousApp: true)
            },
            onClearSearch: { [weak self] in
                guard let self else { return }
                self.session.updateSearch("")
                self.rebuildModels()
                self.refreshOverlayIfVisible()
            }
        )
    }

    // MARK: - Session Actions

    public func cycleActiveSession(delta: Int) {
        guard session.isActive else { return }
        heroTransitionDirection = delta >= 0 ? 1 : -1
        session.cycle(delta: delta)
        refreshOverlayIfVisible()
        if let config = configProvider?(), config.cmdTab.appearance.style == .list {
            loadThumbnailsIfAllowed(config: config)
        }
    }

    public func confirmActiveSession() {
        guard session.isActive, let config = configProvider?() else { return }
        let selected = session.confirmSelection()
        if selected != nil && isOverlayVisible {
            teardownSessionUIAndMonitors(animated: false, commitFadeOut: true)
        } else {
            let shouldFade = config.cmdTab.appearance.fadeOutAnimation && isOverlayVisible
            teardownSessionUIAndMonitors(animated: shouldFade, commitFadeOut: false)
        }

        guard let item = selected else { return }
        if let tab = item.browserTab {
            recordMRU(bundleIdentifier: tab.bundleIdentifier)
            CmdTabBrowserTabsService.activateTab(tab, customChromiumBundleIDs: config.cmdTab.appearance.customChromiumBrowserBundleIDs)
            return
        }
        let follow = config.cmdTab.controls.cursorFollowFocus
        recordMRU(bundleIdentifier: item.bundleIdentifier)
        Task.detached(priority: .userInitiated) {
            CmdTabWindowActionExecutor.focus(item: item, cursorFollowFocus: follow)
        }
    }

    public func cancelActiveSession(restorePreviousApp: Bool) {
        let shouldFade = isPreviewDemoSession || ((configProvider?().cmdTab.appearance.fadeOutAnimation ?? false) && isOverlayVisible)
        let prev = previousFrontmostApp
        session.cancel()
        teardownSessionUIAndMonitors(animated: shouldFade, commitFadeOut: false)
        if restorePreviousApp, let prev, prev.processIdentifier != ProcessInfo.processInfo.processIdentifier {
            prev.activate(options: [])
        }
    }

    private func animateAndRemoveItems(ids: [String]) {
        guard let config = configProvider?() else { return }
        let animates = isOverlayVisible && config.cmdTab.appearance.panelAnimations
        guard animates, !ids.isEmpty else {
            for id in ids { session.removeItem(id: id) }
            rebuildModels()
            if session.filteredItems.isEmpty {
                cancelActiveSession(restorePreviousApp: false)
            } else {
                refreshOverlayIfVisible()
            }
            return
        }

        let gen = sessionGeneration
        removingIDs.formUnion(ids)
        refreshOverlayIfVisible()
        removalTask?.cancel()
        removalTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(180))
            guard let self, self.sessionGeneration == gen, self.session.isActive else { return }
            self.removingIDs.subtract(ids)
            for id in ids { self.session.removeItem(id: id) }
            self.rebuildModels()
            if self.session.filteredItems.isEmpty {
                self.cancelActiveSession(restorePreviousApp: false)
            } else {
                self.refreshOverlayIfVisible()
            }
        }
    }

    private func closeItem(_ item: CmdTabWindowItem) {
        guard !item.isBrowserTab else { return }
        Task.detached(priority: .userInitiated) {
            _ = CmdTabWindowActionExecutor.close(item: item)
        }
        animateAndRemoveItems(ids: [item.id])
    }

    private func toggleMinimizeItem(_ item: CmdTabWindowItem) {
        guard !item.isBrowserTab else { return }
        Task.detached(priority: .userInitiated) {
            _ = CmdTabWindowActionExecutor.toggleMinimize(item: item)
        }
        let updated = CmdTabWindowItem(
            id: item.id,
            windowID: item.windowID,
            ownerPID: item.ownerPID,
            bundleIdentifier: item.bundleIdentifier,
            appName: item.appName,
            title: item.title,
            bounds: item.bounds,
            spaceNumber: item.spaceNumber,
            spaceID: item.spaceID,
            screenID: item.screenID,
            isMinimized: !item.isMinimized,
            isHidden: item.isHidden,
            isFullscreen: item.isFullscreen,
            isWindowlessApp: item.isWindowlessApp,
            lastFocusedRank: item.lastFocusedRank,
            creationOrder: item.creationOrder,
            bundlePath: item.bundlePath,
            dockBadge: item.dockBadge,
            browserTab: item.browserTab
        )
        session.updateItem(updated)
        rebuildModels()
        refreshOverlayIfVisible()
    }

    private func toggleFullscreenItem(_ item: CmdTabWindowItem) {
        guard !item.isBrowserTab else { return }
        Task.detached(priority: .userInitiated) {
            _ = CmdTabWindowActionExecutor.toggleFullscreen(item: item)
        }
    }

    private func toggleHideItem(_ item: CmdTabWindowItem) {
        guard !item.isBrowserTab else { return }
        Task.detached(priority: .userInitiated) {
            _ = CmdTabWindowActionExecutor.toggleHideApp(item: item)
        }
    }

    private func quitItem(_ item: CmdTabWindowItem) {
        guard !item.isBrowserTab else { return }
        let pid = item.ownerPID
        Task.detached(priority: .userInitiated) {
            _ = CmdTabWindowActionExecutor.quitApp(item: item)
        }
        let toRemove = session.allItems.filter { $0.ownerPID == pid }.map(\.id)
        animateAndRemoveItems(ids: toRemove)
    }

    private func forceQuitItem(_ item: CmdTabWindowItem) {
        guard !item.isBrowserTab else { return }
        let pid = item.ownerPID
        Task.detached(priority: .userInitiated) {
            _ = CmdTabWindowActionExecutor.forceQuitApp(item: item)
        }
        let toRemove = session.allItems.filter { $0.ownerPID == pid }.map(\.id)
        animateAndRemoveItems(ids: toRemove)
    }

    // MARK: - Live Refresh, Hero Sharp Capture, Dock Badges & Browser Tabs

    private func startLiveRefreshTimerIfNeeded(config: AppConfig) {
        stopLiveRefreshTimer()
        let style = config.cmdTab.appearance.style
        guard config.cmdTab.appearance.liveThumbnailRefresh,
              screenRecordingStatus == .granted,
              style == .thumbnails || style == .stage || style == .list else {
            return
        }
        liveRefreshTimer = Timer.scheduledTimer(withTimeInterval: 1.2, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isOverlayVisible, self.session.isActive,
                      let item = self.session.selectedItem,
                      !item.isWindowlessApp, !item.isBrowserTab, !item.isMinimized, !item.isHidden,
                      item.windowID != 0 else { return }
                let wid = item.windowID
                let gen = self.thumbnailGeneration
                let maxDim = (style == .stage || style == .list) ? 960 : 420
                if let img = await CmdTabThumbnailCaptureService.shared.captureThumbnail(windowID: wid, maxDimension: maxDim),
                   self.thumbnailGeneration == gen,
                   self.session.isActive,
                   let idx = self.activeModels.firstIndex(where: { $0.item.windowID == wid }) {
                    let existing = self.activeModels[idx]
                    self.activeModels[idx] = CmdTabOverlayItemModel(
                        item: existing.item,
                        appIcon: existing.appIcon,
                        thumbnail: img
                    )
                    self.refreshOverlayIfVisible()
                }
            }
        }
    }

    private func stopLiveRefreshTimer() {
        liveRefreshTimer?.invalidate()
        liveRefreshTimer = nil
    }

    private func requestHeroSharpCaptureIfNeeded(config: AppConfig) {
        let style = config.cmdTab.appearance.style
        guard (style == .stage || style == .list),
              screenRecordingStatus == .granted,
              let item = session.selectedItem,
              !item.isWindowlessApp, !item.isBrowserTab,
              item.windowID != 0 else {
            heroCaptureTask?.cancel()
            return
        }
        let wid = item.windowID
        let gen = sessionGeneration
        heroCaptureTask?.cancel()
        heroCaptureTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(75))
            guard !Task.isCancelled, let self, self.sessionGeneration == gen, self.session.selectedItem?.windowID == wid else { return }
            if let sharp = await CmdTabThumbnailCaptureService.shared.captureThumbnail(windowID: wid, maxDimension: 960),
               !Task.isCancelled,
               self.sessionGeneration == gen,
               self.session.selectedItem?.windowID == wid,
               let idx = self.activeModels.firstIndex(where: { $0.item.windowID == wid }) {
                let existing = self.activeModels[idx]
                self.activeModels[idx] = CmdTabOverlayItemModel(
                    item: existing.item,
                    appIcon: existing.appIcon,
                    thumbnail: sharp
                )
                self.overlayController.updateContent(
                    AnyView(self.makeOverlayView(config: config, isMirror: false)),
                    mirrorContent: AnyView(self.makeOverlayView(config: config, isMirror: true)),
                    onScreen: config.cmdTab.appearance.showOnScreen,
                    isDarkAppearance: self.resolvedIsDark(for: config),
                    isSearching: self.session.isSearching
                )
            }
        }
    }

    private func refreshDockBadgesIfEnabled(config: AppConfig, gen: UInt64) {
        guard config.cmdTab.appearance.showDockBadges else { return }
        dockBadgesTask?.cancel()
        dockBadgesTask = Task { @MainActor [weak self] in
            let fresh = await CmdTabDockBadgesService.shared.refreshAsync()
            guard !Task.isCancelled, let self, self.sessionGeneration == gen, self.session.isActive else { return }
            if fresh != self.dockBadges {
                self.dockBadges = fresh
                self.rebuildModels()
                self.refreshOverlayIfVisible()
            }
        }
    }

    private func fetchBrowserTabsIfEnabled(config: AppConfig) {
        guard config.cmdTab.appearance.searchBrowserTabs, !didRequestBrowserTabsInSession else { return }
        didRequestBrowserTabsInSession = true
        let gen = sessionGeneration
        let customIDs = config.cmdTab.appearance.customChromiumBrowserBundleIDs
        browserTabsTask?.cancel()
        browserTabsTask = Task { @MainActor [weak self] in
            let tabs = await CmdTabBrowserTabsService.fetchBackgroundTabs(customChromiumBundleIDs: customIDs)
            guard !Task.isCancelled, let self, self.sessionGeneration == gen, self.session.isActive, !tabs.isEmpty else { return }
            self.session.appendSupplementalItems(tabs)
            self.rebuildModels()
            self.refreshOverlayIfVisible()
        }
    }

    // MARK: - Native Command+Tab Enhancement Strip

    private func handleNativeSwitcherChanged(_ state: NativeSwitcherState?) {
        stripTask?.cancel()
        stripTask = nil
        guard let state, let config = configProvider?(), config.cmdTab.isEnabled, config.cmdTab.nativeMode == .enhance, !config.isPaused else {
            overlayController.dismissEnhancementStrip(animated: true)
            stripModels = []
            return
        }

        let targetBundle = state.bundleID
        let switcherFrame = state.switcherFrameAppKit
        let catalog = catalogService
        let mruCopy = mruBundleOrder

        stripTask = Task { @MainActor [weak self] in
            let snapshot = await Task.detached(priority: .userInitiated) {
                catalog.fetchSnapshot(mruBundleOrder: mruCopy, activeBundleID: targetBundle, includeOwnWindow: true)
            }.value
            guard !Task.isCancelled, let self, let liveCfg = self.configProvider?(), liveCfg.cmdTab.nativeMode == .enhance else { return }

            let appItems = snapshot.items.filter {
                $0.bundleIdentifier.caseInsensitiveCompare(targetBundle) == .orderedSame
            }
            guard !appItems.isEmpty else {
                self.overlayController.dismissEnhancementStrip(animated: false)
                return
            }

            self.refreshPermissions()
            let hasScreenRec = self.screenRecordingStatus == .granted
            let thumbService = CmdTabThumbnailCaptureService.shared
            let models = appItems.map { item in
                CmdTabOverlayItemModel(
                    item: item,
                    appIcon: self.resolvedIcon(for: item),
                    thumbnail: hasScreenRec ? thumbService.cachedThumbnail(for: item.windowID) : nil
                )
            }
            self.stripModels = models

            @MainActor func makeEnhancementStripView(items: [CmdTabOverlayItemModel]) -> CmdTabEnhancementStripView {
                CmdTabEnhancementStripView(
                    switcherHeight: switcherFrame.height,
                    cmdTabSize: liveCfg.cmdTab.appearance.size,
                    appName: state.appName,
                    appIcon: items.first?.appIcon,
                    items: items,
                    themeConfig: liveCfg.theme,
                    hasScreenRecording: hasScreenRec,
                    onActivate: { [weak self] item in
                        self?.overlayController.dismissEnhancementStrip(animated: false)
                        Task.detached(priority: .userInitiated) {
                            CmdTabWindowActionExecutor.focus(item: item, cursorFollowFocus: liveCfg.cmdTab.controls.cursorFollowFocus)
                        }
                    },
                    onClose: { [weak self] item in
                        Task.detached(priority: .userInitiated) {
                            _ = CmdTabWindowActionExecutor.close(item: item)
                        }
                        guard let self else { return }
                        self.stripModels.removeAll { $0.item.id == item.id }
                        if self.stripModels.isEmpty {
                            self.overlayController.dismissEnhancementStrip(animated: false)
                        } else {
                            self.overlayController.showEnhancementStrip(
                                content: AnyView(makeEnhancementStripView(items: self.stripModels)),
                                switcherFrame: switcherFrame,
                                position: liveCfg.cmdTab.enhancementStripPosition
                            )
                        }
                    },
                    onMinimize: { item in
                        Task.detached(priority: .userInitiated) { _ = CmdTabWindowActionExecutor.toggleMinimize(item: item) }
                    },
                    onFullscreen: { item in
                        Task.detached(priority: .userInitiated) { _ = CmdTabWindowActionExecutor.toggleFullscreen(item: item) }
                    },
                    onQuit: { [weak self] item in
                        self?.overlayController.dismissEnhancementStrip(animated: false)
                        Task.detached(priority: .userInitiated) { _ = CmdTabWindowActionExecutor.quitApp(item: item) }
                    }
                )
            }

            self.overlayController.showEnhancementStrip(
                content: AnyView(makeEnhancementStripView(items: self.stripModels)),
                switcherFrame: switcherFrame,
                position: liveCfg.cmdTab.enhancementStripPosition
            )

            guard hasScreenRec else { return }
            let uncachedIDs = CmdTabThumbnailCapturePlanner.prioritizedWindowIDs(
                items: models.map(\.item),
                selectedIndex: 0,
                cachedWindowIDs: Set(models.compactMap { $0.thumbnail != nil ? $0.item.windowID : nil })
            )
            guard !uncachedIDs.isEmpty else { return }
            await thumbService.prefetchShareableWindows()
            guard !Task.isCancelled, self.overlayController.isStripVisible else { return }

            let maxConcurrent = 4
            var nextIndex = 0
            await withTaskGroup(of: (CGWindowID, CGImage?).self) { group in
                let seedCount = min(maxConcurrent, uncachedIDs.count)
                for _ in 0..<seedCount {
                    let wid = uncachedIDs[nextIndex]
                    nextIndex += 1
                    group.addTask {
                        let img = await thumbService.captureThumbnail(windowID: wid, maxDimension: 300)
                        return (wid, img)
                    }
                }
                for await (wid, img) in group {
                    guard !Task.isCancelled, self.overlayController.isStripVisible else {
                        group.cancelAll()
                        return
                    }
                    if let img, let liveIdx = self.stripModels.firstIndex(where: { $0.item.windowID == wid }) {
                        let current = self.stripModels[liveIdx]
                        self.stripModels[liveIdx] = CmdTabOverlayItemModel(item: current.item, appIcon: current.appIcon, thumbnail: img)
                        self.overlayController.showEnhancementStrip(
                            content: AnyView(makeEnhancementStripView(items: self.stripModels)),
                            switcherFrame: switcherFrame,
                            position: liveCfg.cmdTab.enhancementStripPosition
                        )
                    }
                    if nextIndex < uncachedIDs.count {
                        let nextWID = uncachedIDs[nextIndex]
                        nextIndex += 1
                        group.addTask {
                            let nextImg = await thumbService.captureThumbnail(windowID: nextWID, maxDimension: 300)
                            return (nextWID, nextImg)
                        }
                    }
                }
            }
        }
    }

    private func teardownSessionUIAndMonitors(animated: Bool, commitFadeOut: Bool) {
        sessionGeneration &+= 1
        thumbnailGeneration &+= 1
        stopRepeat()
        stopLiveRefreshTimer()
        delayTask?.cancel(); delayTask = nil
        thumbnailTask?.cancel(); thumbnailTask = nil
        previewTask?.cancel(); previewTask = nil
        heroCaptureTask?.cancel(); heroCaptureTask = nil
        prewarmTask?.cancel(); prewarmTask = nil
        dockBadgesTask?.cancel(); dockBadgesTask = nil
        browserTabsTask?.cancel(); browserTabsTask = nil
        removalTask?.cancel(); removalTask = nil
        activeInteractiveCaptureID = nil
        CmdTabThumbnailCaptureService.shared.cancelInteractiveCaptures()
        removingIDs.removeAll()
        didRequestBrowserTabsInSession = false
        removeActiveSessionMonitors()
        isSessionActive = false
        isOverlayVisible = false
        isContextMenuOpen = false
        isPreviewDemoSession = false
        activeHoldModifiers = []
        previousFrontmostApp = nil
        if commitFadeOut {
            overlayController.fadeOutImmediatelyForCommit()
        } else {
            overlayController.dismiss(animated: animated)
        }
    }

    // MARK: - Models, Icons & Thumbnails

    private func rebuildModels() {
        let thumbService = CmdTabThumbnailCaptureService.shared
        var existingThumbs: [CGWindowID: CGImage] = [:]
        for model in activeModels where model.item.windowID != 0 {
            if let img = model.thumbnail {
                existingThumbs[model.item.windowID] = img
            }
        }
        activeModels = session.filteredItems.map { item in
            let badge = item.bundlePath.flatMap { dockBadges[$0] } ?? item.dockBadge
            let decorated = (badge != item.dockBadge) ? item.withDockBadge(badge) : item
            let thumb: CGImage? = screenRecordingStatus == .granted
                ? (thumbService.cachedThumbnail(for: item.windowID) ?? existingThumbs[item.windowID])
                : nil
            return CmdTabOverlayItemModel(
                item: decorated,
                appIcon: resolvedIcon(for: item),
                thumbnail: thumb
            )
        }
    }

    private func resolvedIcon(for item: CmdTabWindowItem) -> NSImage? {
        let key = item.bundleIdentifier.lowercased()
        if let cached = iconCache[key] {
            return cached
        }
        let icon = NSRunningApplication(processIdentifier: item.ownerPID)?.icon
            ?? item.bundlePath.map { NSWorkspace.shared.icon(forFile: $0) }
        if let icon {
            if iconCache.count > 96 { iconCache.removeAll() }
            iconCache[key] = icon
        }
        return icon
    }

    private func loadThumbnailsIfAllowed(config: AppConfig) {
        if screenRecordingStatus != .granted {
            refreshPermissions()
        }
        let style = config.cmdTab.appearance.style
        guard screenRecordingStatus == .granted,
              style == .thumbnails || style == .stage || style == .list else { return }

        thumbnailTask?.cancel()
        thumbnailGeneration &+= 1
        let thumbGen = thumbnailGeneration
        let cachedIDs = Set(activeModels.compactMap { $0.thumbnail != nil ? $0.item.windowID : nil })
        let windowIDs = CmdTabThumbnailCapturePlanner.scopedWindowIDs(
            items: session.filteredItems,
            selectedIndex: session.selectedIndex,
            style: style,
            cachedWindowIDs: cachedIDs,
            listNeighborRadius: 2
        )
        guard !windowIDs.isEmpty else {
            thumbnailTask = nil
            return
        }

        let thumbService = CmdTabThumbnailCaptureService.shared
        let captureSessionID = activeInteractiveCaptureID ?? thumbService.beginInteractiveSession()
        activeInteractiveCaptureID = captureSessionID
        let maxConcurrent = (style == .list) ? 2 : 4
        thumbnailTask = Task { @MainActor [weak self] in
            await thumbService.prefetchShareableWindows()
            guard !Task.isCancelled, let self, self.thumbnailGeneration == thumbGen, self.session.isActive else {
                return
            }

            var nextIndex = 0
            await withTaskGroup(of: (CGWindowID, CGImage?).self) { group in
                let seedCount = min(maxConcurrent, windowIDs.count)
                for _ in 0..<seedCount {
                    let wid = windowIDs[nextIndex]
                    nextIndex += 1
                    group.addTask {
                        let img = await thumbService.captureThumbnail(
                            windowID: wid,
                            maxDimension: 420,
                            interactiveSession: captureSessionID
                        )
                        return (wid, img)
                    }
                }
                for await (wid, img) in group {
                    guard !Task.isCancelled, self.thumbnailGeneration == thumbGen, self.session.isActive else {
                        group.cancelAll()
                        return
                    }
                    if let img, let idx = self.activeModels.firstIndex(where: { $0.item.windowID == wid }) {
                        let existing = self.activeModels[idx]
                        self.activeModels[idx] = CmdTabOverlayItemModel(
                            item: existing.item,
                            appIcon: existing.appIcon,
                            thumbnail: img
                        )
                        self.refreshOverlayIfVisible()
                    }
                    if nextIndex < windowIDs.count {
                        let nextWID = windowIDs[nextIndex]
                        nextIndex += 1
                        group.addTask {
                            let nextImg = await thumbService.captureThumbnail(
                                windowID: nextWID,
                                maxDimension: 420,
                                interactiveSession: captureSessionID
                            )
                            return (nextWID, nextImg)
                        }
                    }
                }
            }
            if self.thumbnailGeneration == thumbGen {
                self.thumbnailTask = nil
            }
        }
    }

    private func updateFocusedPreviewIfAllowed(config: AppConfig) {
        guard config.cmdTab.appearance.previewSelectedWindow,
              screenRecordingStatus == .granted,
              let item = session.selectedItem,
              !item.isWindowlessApp, !item.isBrowserTab,
              item.windowID != 0 else {
            overlayController.hidePreview()
            return
        }
        previewTask?.cancel()
        let accentNS = NSColor(config.theme.accentColor.swiftUIColor(isDark: resolvedIsDark(for: config)))
        previewTask = Task { @MainActor [weak self] in
            let image = await CmdTabThumbnailCaptureService.shared.captureThumbnail(windowID: item.windowID, maxDimension: 1200)
            guard !Task.isCancelled, let self, self.session.isActive, self.session.selectedItem?.id == item.id else { return }
            self.overlayController.showPreviewBehindHUD(image: image, targetBounds: item.bounds, accentColor: accentNS)
        }
    }

    // MARK: - Active-Session-Only Monitors

    private func installActiveSessionMonitors() {
        removeActiveSessionMonitors()

        activeKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            guard let self else { return event }
            return self.handleActiveKeyDown(event) ? nil : event
        }

        if !activeHoldModifiers.isEmpty {
            activeFlagsGlobalMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.flagsChanged]) { [weak self] event in
                Task { @MainActor [weak self] in
                    self?.handleActiveFlagsChanged(event)
                }
            }
            activeFlagsLocalMonitor = NSEvent.addLocalMonitorForEvents(matching: [.flagsChanged]) { [weak self] event in
                Task { @MainActor [weak self] in
                    self?.handleActiveFlagsChanged(event)
                }
                return event
            }
        }

        activeScrollMonitor = NSEvent.addLocalMonitorForEvents(matching: [.scrollWheel]) { [weak self] event in
            guard let self, let config = self.configProvider?(), config.cmdTab.controls.scrollWheelEnabled else {
                return event
            }
            guard event.momentumPhase.isEmpty else { return nil }
            if abs(event.scrollingDeltaY) > 1.5 || abs(event.scrollingDeltaX) > 1.5 {
                let delta = (event.scrollingDeltaY < 0 || event.scrollingDeltaX > 0) ? 1 : -1
                self.cycleActiveSession(delta: delta)
                return nil
            }
            return event
        }

        let installGen = sessionGeneration
        DispatchQueue.main.async { [weak self] in
            guard let self, self.session.isActive, self.sessionGeneration == installGen else { return }
            self.activeOutsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self, self.isOverlayVisible, !self.isContextMenuOpen else { return }
                    if self.isPreviewDemoSession {
                        self.cancelActiveSession(restorePreviousApp: false)
                        return
                    }
                    let clickLocation = NSEvent.mouseLocation
                    if !self.overlayController.allPanelFrames.contains(where: { $0.contains(clickLocation) }) {
                        self.cancelActiveSession(restorePreviousApp: false)
                    }
                }
            }
            self.activeLocalClickMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
                guard let self, self.isOverlayVisible, !self.isContextMenuOpen else { return event }
                if self.isPreviewDemoSession {
                    self.cancelActiveSession(restorePreviousApp: false)
                    return event
                }
                let clickLocation = NSEvent.mouseLocation
                if !self.overlayController.allPanelFrames.contains(where: { $0.contains(clickLocation) }) {
                    self.cancelActiveSession(restorePreviousApp: false)
                }
                return event
            }
        }
    }

    private func removeActiveSessionMonitors() {
        if let activeKeyMonitor { NSEvent.removeMonitor(activeKeyMonitor); self.activeKeyMonitor = nil }
        if let activeFlagsGlobalMonitor { NSEvent.removeMonitor(activeFlagsGlobalMonitor); self.activeFlagsGlobalMonitor = nil }
        if let activeFlagsLocalMonitor { NSEvent.removeMonitor(activeFlagsLocalMonitor); self.activeFlagsLocalMonitor = nil }
        if let activeScrollMonitor { NSEvent.removeMonitor(activeScrollMonitor); self.activeScrollMonitor = nil }
        if let activeOutsideClickMonitor { NSEvent.removeMonitor(activeOutsideClickMonitor); self.activeOutsideClickMonitor = nil }
        if let activeLocalClickMonitor { NSEvent.removeMonitor(activeLocalClickMonitor); self.activeLocalClickMonitor = nil }
    }

    private func handleActiveFlagsChanged(_ event: NSEvent) {
        guard session.isActive, !activeHoldModifiers.isEmpty else { return }
        let current = ModifierFlags(nsEventFlags: event.modifierFlags).intersection(.allSupported)
        let holdRequired = activeHoldModifiers.subtracting(.shift)
        guard !holdRequired.isEmpty else { return }

        if !current.isSuperset(of: holdRequired) {
            let style = session.activeSlot?.shortcutStyle ?? .focusOnRelease
            activeHoldModifiers = []
            stopRepeat()
            switch style {
            case .focusOnRelease:
                confirmActiveSession()
            case .doNothingOnRelease:
                if !session.isVisible {
                    presentOverlay()
                }
            case .searchOnRelease:
                if !session.isVisible {
                    presentOverlay()
                }
                session.setSearching(true)
                refreshOverlayIfVisible()
            }
        }
    }

    private static let digitKeyMap: [Int: Int] = [
        kVK_ANSI_1: 1, kVK_ANSI_2: 2, kVK_ANSI_3: 3, kVK_ANSI_4: 4, kVK_ANSI_5: 5,
        kVK_ANSI_6: 6, kVK_ANSI_7: 7, kVK_ANSI_8: 8, kVK_ANSI_9: 9,
        kVK_ANSI_Keypad1: 1, kVK_ANSI_Keypad2: 2, kVK_ANSI_Keypad3: 3, kVK_ANSI_Keypad4: 4,
        kVK_ANSI_Keypad5: 5, kVK_ANSI_Keypad6: 6, kVK_ANSI_Keypad7: 7, kVK_ANSI_Keypad8: 8,
        kVK_ANSI_Keypad9: 9
    ]

    private func moveSelection2D(dx: Int, dy: Int, config: AppConfig) {
        heroTransitionDirection = (dx != 0 ? dx : dy) >= 0 ? 1 : -1
        if config.cmdTab.appearance.style == .thumbnails {
            let usable = (NSScreen.main ?? NSScreen.screens.first).map(CmdTabOverlayPanelController.usableFrame)
            let avail = CGSize(
                width: max(340, (usable?.width ?? 1440) * 0.90 - 36),
                height: max(200, (usable?.height ?? 900) * 0.86 - 36)
            )
            let aspects = activeModels.map { model -> CGFloat in
                let item = model.item
                if item.isWindowlessApp || item.isBrowserTab || item.bounds.width < 10 || item.bounds.height < 10 {
                    return 1.6
                }
                return item.bounds.width / item.bounds.height
            }
            let deck = CmdTabDeckLayoutEngine.computeDeck(
                aspects: aspects,
                size: config.cmdTab.appearance.size,
                available: avail
            )
            let next = deck.targetIndex(from: session.selectedIndex, dx: dx, dy: dy)
            session.select(index: next)
        } else {
            let cols = activeColumnCount(for: config.cmdTab.appearance)
            session.moveGrid(dx: dx, dy: dy, columns: cols)
        }
        refreshOverlayIfVisible()
        if config.cmdTab.appearance.style == .list {
            loadThumbnailsIfAllowed(config: config)
        }
    }

    private func handleActiveKeyDown(_ event: NSEvent) -> Bool {
        guard session.isActive, let config = configProvider?() else { return false }
        let controls = config.cmdTab.controls
        let keyCode = Int(event.keyCode)
        let isShift = event.modifierFlags.contains(.shift)

        // Escape: 2-stage (exit search first, then cancel switcher)
        if keyCode == kVK_Escape {
            if session.isSearching {
                if !session.searchQuery.isEmpty {
                    session.updateSearch("")
                } else {
                    session.setSearching(false)
                }
                rebuildModels()
                refreshOverlayIfVisible()
            } else {
                cancelActiveSession(restorePreviousApp: true)
            }
            return true
        }

        // Return / Enter confirms selection
        if keyCode == kVK_Return || keyCode == kVK_ANSI_KeypadEnter {
            confirmActiveSession()
            return true
        }

        // Tab cycles forward/backward
        if keyCode == kVK_Tab {
            cycleActiveSession(delta: isShift ? -1 : 1)
            return true
        }

        // Arrow navigation
        if controls.arrowKeysEnabled {
            switch keyCode {
            case kVK_LeftArrow: moveSelection2D(dx: -1, dy: 0, config: config); return true
            case kVK_RightArrow: moveSelection2D(dx: 1, dy: 0, config: config); return true
            case kVK_UpArrow: moveSelection2D(dx: 0, dy: -1, config: config); return true
            case kVK_DownArrow: moveSelection2D(dx: 0, dy: 1, config: config); return true
            default: break
            }
        }

        // While actively typing in search field, let normal character keys pass to TextField
        if session.isSearching {
            return false
        }

        // Quick jump with 1-9
        if let digit = Self.digitKeyMap[keyCode], digit <= session.filteredItems.count {
            session.select(index: digit - 1)
            confirmActiveSession()
            return true
        }

        // Vim navigation when enabled
        if controls.vimKeysEnabled {
            switch keyCode {
            case kVK_ANSI_H: moveSelection2D(dx: -1, dy: 0, config: config); return true
            case kVK_ANSI_L: moveSelection2D(dx: 1, dy: 0, config: config); return true
            case kVK_ANSI_K: moveSelection2D(dx: 0, dy: -1, config: config); return true
            case kVK_ANSI_J: moveSelection2D(dx: 0, dy: 1, config: config); return true
            default: break
            }
        }

        // Live search trigger ('S' or '/')
        if keyCode == kVK_ANSI_S || keyCode == kVK_ANSI_Slash {
            session.setSearching(true)
            refreshOverlayIfVisible()
            return true
        }

        // Quick window action keys (W/M/H/F/Q)
        if controls.actionKeysEnabled, let selected = session.selectedItem {
            switch keyCode {
            case kVK_ANSI_W: closeItem(selected); return true
            case kVK_ANSI_M: toggleMinimizeItem(selected); return true
            case kVK_ANSI_H: toggleHideItem(selected); return true
            case kVK_ANSI_F: toggleFullscreenItem(selected); return true
            case kVK_ANSI_Q: quitItem(selected); return true
            default: break
            }
        }

        return false
    }

    private func activeColumnCount(for appearance: CmdTabAppearanceConfig) -> Int {
        switch appearance.style {
        case .titles, .list: return 1
        case .stage: return max(1, activeModels.count)
        case .appIcons: return min(max(1, activeModels.count), 8)
        case .thumbnails:
            switch appearance.size {
            case .small: return min(max(1, activeModels.count), 6)
            case .medium: return min(max(1, activeModels.count), 5)
            case .large, .auto: return min(max(1, activeModels.count), 4)
            }
        }
    }

    // MARK: - MRU Observation

    private func installActivationObserverIfNeeded() {
        guard appActivationObserver == nil else { return }
        if let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier {
            recordMRU(bundleIdentifier: front)
        }
        appActivationObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  let bundle = app.bundleIdentifier else { return }
            Task { @MainActor [weak self] in
                guard let self else { return }
                let previousBundle = self.mruBundleOrder.first
                self.recordMRU(bundleIdentifier: bundle)
                if let previousBundle, previousBundle.caseInsensitiveCompare(bundle) != .orderedSame {
                    self.scheduleBackgroundPrewarmIfAllowed(forBundleID: previousBundle)
                }
            }
        }
    }

    private func scheduleBackgroundPrewarmIfAllowed(forBundleID bundleID: String) {
        guard let config = configProvider?(),
              config.cmdTab.isEnabled,
              !config.isPaused,
              !isSessionActive,
              config.cmdTab.appearance.backgroundPrewarm,
              screenRecordingStatus == .granted else {
            return
        }
        let style = config.cmdTab.appearance.style
        // Explicitly skip pre-warming in layouts that don't show a grid of thumbnails.
        guard style == .thumbnails || style == .stage else { return }

        prewarmTask?.cancel()
        let catalog = catalogService
        let mruCopy = mruBundleOrder
        prewarmTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled, let self, !self.isSessionActive,
                  let liveCfg = self.configProvider?(),
                  liveCfg.cmdTab.isEnabled,
                  !liveCfg.isPaused,
                  liveCfg.cmdTab.appearance.backgroundPrewarm,
                  liveCfg.cmdTab.appearance.style == .thumbnails || liveCfg.cmdTab.appearance.style == .stage else {
                return
            }
            let targetWID: CGWindowID? = await Task.detached(priority: .utility) {
                let snapshot = catalog.fetchSnapshot(mruBundleOrder: mruCopy, activeBundleID: mruCopy.first, includeOwnWindow: true)
                return snapshot.items.first(where: {
                    !$0.isWindowlessApp && $0.windowID != 0 && $0.bundleIdentifier.caseInsensitiveCompare(bundleID) == .orderedSame
                })?.windowID
            }.value
            guard !Task.isCancelled, let wid = targetWID, !self.isSessionActive,
                  CmdTabThumbnailCaptureService.shared.cachedThumbnail(for: wid) == nil else {
                return
            }
            _ = await CmdTabThumbnailCaptureService.shared.captureThumbnail(
                windowID: wid,
                maxDimension: 420,
                priority: .utility
            )
        }
    }

    private func removeActivationObserver() {
        if let appActivationObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(appActivationObserver)
            self.appActivationObserver = nil
        }
    }

    private func recordMRU(bundleIdentifier: String) {
        let lower = bundleIdentifier.lowercased()
        mruBundleOrder.removeAll { $0.lowercased() == lower }
        mruBundleOrder.insert(bundleIdentifier, at: 0)
        if mruBundleOrder.count > 64 {
            mruBundleOrder.removeLast(mruBundleOrder.count - 64)
        }
    }
}
