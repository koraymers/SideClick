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
    private var mruBundleOrder: [String] = []
    private var previousFrontmostApp: NSRunningApplication?
    private var delayTask: Task<Void, Never>?
    private var thumbnailTask: Task<Void, Never>?
    private var previewTask: Task<Void, Never>?
    private var sessionGeneration: UInt64 = 0
    private var thumbnailGeneration: UInt64 = 0

    private var appActivationObserver: NSObjectProtocol?
    private var activeKeyMonitor: Any?
    private var activeFlagsGlobalMonitor: Any?
    private var activeFlagsLocalMonitor: Any?
    private var activeScrollMonitor: Any?
    private var activeOutsideClickMonitor: Any?
    private var activeLocalClickMonitor: Any?
    private var isPreviewDemoSession: Bool = false
    private var activeHoldModifiers: ModifierFlags = []
    private var isContextMenuOpen: Bool = false
    private var menuBeginObserver: NSObjectProtocol?
    private var menuEndObserver: NSObjectProtocol?

    // Native Command+Tab Enhancement Strip state
    private let nativeSwitcherAX = DockAXObserverService()
    private var stripModels: [CmdTabOverlayItemModel] = []
    private var stripTask: Task<Void, Never>?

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
            cancelActiveSession(restorePreviousApp: false)
            CmdTabThumbnailCaptureService.shared.clearCache()
        }

        // Safely manage native macOS Command+Tab 3-way mode (.off | .enhance | .replace)
        let shouldReplace = active && cmdCfg.nativeMode == .replace && canOverrideNativeCommandTab
        _ = CmdTabSkyLightBridge.shared.setNativeCommandTabOverridden(shouldReplace)

        let shouldEnhance = active && cmdCfg.nativeMode == .enhance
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

    // MARK: - Summoning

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

        beginSession(slot: resolvedSlot, initialReverse: isReverse, holdModifiers: resolvedSlot.trigger.modifiers, forceImmediate: false)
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
        beginSession(slot: previewSlot, initialReverse: false, holdModifiers: [], forceImmediate: true, includeOwnWindow: true, isPreviewDemo: true)
    }

    private func summonFromTrackpad(isReverse: Bool) {
        guard let config = configProvider?(), config.cmdTab.isEnabled, !config.isPaused else { return }
        guard let slot = config.cmdTab.shortcuts.first(where: \.isEnabled) ?? CmdTabConfig.defaultShortcuts.first else { return }
        beginSession(slot: slot, initialReverse: isReverse, holdModifiers: [], forceImmediate: true)
    }

    private func beginSession(
        slot: CmdTabShortcutSlot,
        initialReverse: Bool,
        holdModifiers: ModifierFlags,
        forceImmediate: Bool,
        includeOwnWindow: Bool = false,
        isPreviewDemo: Bool = false
    ) {
        guard configProvider?() != nil else { return }
        previousFrontmostApp = NSWorkspace.shared.frontmostApplication
        activeHoldModifiers = holdModifiers
        isPreviewDemoSession = isPreviewDemo

        let activeBundle = previousFrontmostApp?.bundleIdentifier
        let mruCopy = mruBundleOrder
        let catalog = catalogService

        // Enumerate off-main so a slow third-party app cannot stall invocation
        Task { @MainActor [weak self] in
            let snapshot = await Task.detached(priority: .userInitiated) {
                catalog.fetchSnapshot(
                    mruBundleOrder: mruCopy,
                    activeBundleID: activeBundle,
                    includeOwnWindow: includeOwnWindow
                )
            }.value
            guard let self, let currentCfg = self.configProvider?() else { return }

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
            self.refreshPermissions()
            self.rebuildModels()
            self.loadThumbnailsIfAllowed(config: currentCfg)
            self.installActiveSessionMonitors()

            let delayMs = forceImmediate ? 0 : currentCfg.cmdTab.appearance.windowDisplayDelayMs
            if delayMs <= 0 {
                self.presentOverlay()
            } else {
                self.delayTask?.cancel()
                self.delayTask = Task { @MainActor [weak self] in
                    try? await Task.sleep(for: .milliseconds(delayMs))
                    guard !Task.isCancelled, let self, self.session.isActive else { return }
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
        overlayController.show(
            content: AnyView(makeOverlayView(config: config)),
            onScreen: config.cmdTab.appearance.showOnScreen,
            anchorWindowBounds: session.selectedItem?.bounds,
            isDarkAppearance: resolvedIsDark(for: config),
            isSearching: session.isSearching,
            animated: isPreviewDemoSession
        )
        if thumbnailTask == nil {
            loadThumbnailsIfAllowed(config: config)
        }
        updateFocusedPreviewIfAllowed(config: config)
    }

    private func refreshOverlayIfVisible() {
        guard session.isActive, session.isVisible, let config = configProvider?() else { return }
        overlayController.updateContent(
            AnyView(makeOverlayView(config: config)),
            onScreen: config.cmdTab.appearance.showOnScreen,
            isDarkAppearance: resolvedIsDark(for: config),
            isSearching: session.isSearching
        )
        updateFocusedPreviewIfAllowed(config: config)
    }

    private func makeOverlayView(config: AppConfig) -> CmdTabOverlayView {
        let searchBinding = Binding<String>(
            get: { [weak self] in self?.session.searchQuery ?? "" },
            set: { [weak self] newValue in
                guard let self else { return }
                self.session.updateSearch(newValue)
                self.rebuildModels()
                self.refreshOverlayIfVisible()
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
            onSelectIndex: { [weak self] idx in
                guard let self else { return }
                self.session.select(index: idx)
                self.refreshOverlayIfVisible()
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
        session.cycle(delta: delta)
        refreshOverlayIfVisible()
    }

    public func confirmActiveSession() {
        guard session.isActive, let config = configProvider?() else { return }
        let selected = session.confirmSelection()
        let shouldFade = config.cmdTab.appearance.fadeOutAnimation && isOverlayVisible
        teardownSessionUIAndMonitors(animated: shouldFade)

        guard let item = selected else { return }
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
        teardownSessionUIAndMonitors(animated: shouldFade)
        if restorePreviousApp, let prev, prev.processIdentifier != ProcessInfo.processInfo.processIdentifier {
            prev.activate(options: [])
        }
    }

    private func closeItem(_ item: CmdTabWindowItem) {
        Task.detached(priority: .userInitiated) {
            _ = CmdTabWindowActionExecutor.close(item: item)
        }
        session.removeItem(id: item.id)
        rebuildModels()
        if session.filteredItems.isEmpty {
            cancelActiveSession(restorePreviousApp: false)
        } else {
            refreshOverlayIfVisible()
        }
    }

    private func toggleMinimizeItem(_ item: CmdTabWindowItem) {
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
            creationOrder: item.creationOrder
        )
        session.updateItem(updated)
        rebuildModels()
        refreshOverlayIfVisible()
    }

    private func toggleFullscreenItem(_ item: CmdTabWindowItem) {
        Task.detached(priority: .userInitiated) {
            _ = CmdTabWindowActionExecutor.toggleFullscreen(item: item)
        }
    }

    private func toggleHideItem(_ item: CmdTabWindowItem) {
        Task.detached(priority: .userInitiated) {
            _ = CmdTabWindowActionExecutor.toggleHideApp(item: item)
        }
    }

    private func quitItem(_ item: CmdTabWindowItem) {
        let pid = item.ownerPID
        Task.detached(priority: .userInitiated) {
            _ = CmdTabWindowActionExecutor.quitApp(item: item)
        }
        let toRemove = session.allItems.filter { $0.ownerPID == pid }.map(\.id)
        for id in toRemove { session.removeItem(id: id) }
        rebuildModels()
        if session.filteredItems.isEmpty {
            cancelActiveSession(restorePreviousApp: false)
        } else {
            refreshOverlayIfVisible()
        }
    }

    private func forceQuitItem(_ item: CmdTabWindowItem) {
        let pid = item.ownerPID
        Task.detached(priority: .userInitiated) {
            _ = CmdTabWindowActionExecutor.forceQuitApp(item: item)
        }
        let toRemove = session.allItems.filter { $0.ownerPID == pid }.map(\.id)
        for id in toRemove { session.removeItem(id: id) }
        rebuildModels()
        if session.filteredItems.isEmpty {
            cancelActiveSession(restorePreviousApp: false)
        } else {
            refreshOverlayIfVisible()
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
                catalog.fetchSnapshot(mruBundleOrder: mruCopy, activeBundleID: targetBundle, includeOwnWindow: false)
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
            var models = appItems.map { item in
                CmdTabOverlayItemModel(
                    item: item,
                    appIcon: self.resolvedIcon(for: item),
                    thumbnail: hasScreenRec ? thumbService.cachedThumbnail(for: item.windowID) : nil
                )
            }
            self.stripModels = models
            let stripView = CmdTabEnhancementStripView(
                switcherHeight: switcherFrame.height,
                cmdTabSize: liveCfg.cmdTab.appearance.size,
                appName: state.appName,
                appIcon: models.first?.appIcon,
                items: models,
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
                    self?.stripModels.removeAll { $0.item.id == item.id }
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
            self.overlayController.showEnhancementStrip(
                content: AnyView(stripView),
                switcherFrame: switcherFrame,
                position: liveCfg.cmdTab.enhancementStripPosition
            )

            // Fetch uncached thumbnails lazily with a single SCShareableContent snapshot and bounded concurrency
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
                        models = self.stripModels
                        let updatedView = CmdTabEnhancementStripView(
                            switcherHeight: switcherFrame.height,
                            cmdTabSize: liveCfg.cmdTab.appearance.size,
                            appName: state.appName,
                            appIcon: models.first?.appIcon,
                            items: models,
                            themeConfig: liveCfg.theme,
                            hasScreenRecording: true,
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
                                self?.stripModels.removeAll { $0.item.id == item.id }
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
                        self.overlayController.showEnhancementStrip(
                            content: AnyView(updatedView),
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

    private func teardownSessionUIAndMonitors(animated: Bool) {
        sessionGeneration &+= 1
        thumbnailGeneration &+= 1
        delayTask?.cancel()
        delayTask = nil
        thumbnailTask?.cancel()
        thumbnailTask = nil
        previewTask?.cancel()
        previewTask = nil
        removeActiveSessionMonitors()
        isSessionActive = false
        isOverlayVisible = false
        isContextMenuOpen = false
        isPreviewDemoSession = false
        activeHoldModifiers = []
        previousFrontmostApp = nil
        overlayController.dismiss(animated: animated)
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
            let thumb: CGImage? = screenRecordingStatus == .granted
                ? (thumbService.cachedThumbnail(for: item.windowID) ?? existingThumbs[item.windowID])
                : nil
            return CmdTabOverlayItemModel(
                item: item,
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
        guard screenRecordingStatus == .granted,
              config.cmdTab.appearance.style == .thumbnails else { return }

        thumbnailTask?.cancel()
        thumbnailGeneration &+= 1
        let thumbGen = thumbnailGeneration
        let cachedIDs = Set(activeModels.compactMap { $0.thumbnail != nil ? $0.item.windowID : nil })
        let windowIDs = CmdTabThumbnailCapturePlanner.prioritizedWindowIDs(
            items: session.filteredItems,
            selectedIndex: session.selectedIndex,
            cachedWindowIDs: cachedIDs
        )
        guard !windowIDs.isEmpty else {
            thumbnailTask = nil
            return
        }

        let thumbService = CmdTabThumbnailCaptureService.shared
        let maxConcurrent = 4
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
                        let img = await thumbService.captureThumbnail(windowID: wid, maxDimension: 420)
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
                            let nextImg = await thumbService.captureThumbnail(windowID: nextWID, maxDimension: 420)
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
              !item.isWindowlessApp,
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
            if abs(event.scrollingDeltaY) > 1.5 || abs(event.scrollingDeltaX) > 1.5 {
                let delta = (event.scrollingDeltaY < 0 || event.scrollingDeltaX > 0) ? 1 : -1
                self.cycleActiveSession(delta: delta)
                return nil
            }
            return event
        }

        DispatchQueue.main.async { [weak self] in
            guard let self, self.session.isActive else { return }
            self.activeOutsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self, self.isOverlayVisible, !self.isContextMenuOpen else { return }
                    if self.isPreviewDemoSession {
                        self.cancelActiveSession(restorePreviousApp: false)
                        return
                    }
                    let clickLocation = NSEvent.mouseLocation
                    if let frame = self.overlayController.panelFrame, !frame.contains(clickLocation) {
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
                if let frame = self.overlayController.panelFrame, !frame.contains(clickLocation) {
                    self.cancelActiveSession(restorePreviousApp: false)
                }
                return event
            }
        }
    }

    private func removeActiveSessionMonitors() {
        if let activeKeyMonitor {
            NSEvent.removeMonitor(activeKeyMonitor)
            self.activeKeyMonitor = nil
        }
        if let activeFlagsGlobalMonitor {
            NSEvent.removeMonitor(activeFlagsGlobalMonitor)
            self.activeFlagsGlobalMonitor = nil
        }
        if let activeFlagsLocalMonitor {
            NSEvent.removeMonitor(activeFlagsLocalMonitor)
            self.activeFlagsLocalMonitor = nil
        }
        if let activeScrollMonitor {
            NSEvent.removeMonitor(activeScrollMonitor)
            self.activeScrollMonitor = nil
        }
        if let activeOutsideClickMonitor {
            NSEvent.removeMonitor(activeOutsideClickMonitor)
            self.activeOutsideClickMonitor = nil
        }
        if let activeLocalClickMonitor {
            NSEvent.removeMonitor(activeLocalClickMonitor)
            self.activeLocalClickMonitor = nil
        }
    }

    private func handleActiveFlagsChanged(_ event: NSEvent) {
        guard session.isActive, !activeHoldModifiers.isEmpty else { return }
        let current = ModifierFlags(nsEventFlags: event.modifierFlags).intersection(.allSupported)
        let holdRequired = activeHoldModifiers.subtracting(.shift)
        guard !holdRequired.isEmpty else { return }

        if !current.isSuperset(of: holdRequired) {
            let style = session.activeSlot?.shortcutStyle ?? .focusOnRelease
            activeHoldModifiers = []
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

    private func handleActiveKeyDown(_ event: NSEvent) -> Bool {
        guard session.isActive, let config = configProvider?() else { return false }
        let controls = config.cmdTab.controls
        let keyCode = Int(event.keyCode)
        let isShift = event.modifierFlags.contains(.shift)

        // Escape: 2-stage (exit search first, then cancel switcher)
        if keyCode == kVK_Escape {
            if session.isSearching {
                session.setSearching(false)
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
            let cols = activeColumnCount(for: config.cmdTab.appearance)
            switch keyCode {
            case kVK_LeftArrow:
                session.moveGrid(dx: -1, dy: 0, columns: cols)
                refreshOverlayIfVisible()
                return true
            case kVK_RightArrow:
                session.moveGrid(dx: 1, dy: 0, columns: cols)
                refreshOverlayIfVisible()
                return true
            case kVK_UpArrow:
                session.moveGrid(dx: 0, dy: -1, columns: cols)
                refreshOverlayIfVisible()
                return true
            case kVK_DownArrow:
                session.moveGrid(dx: 0, dy: 1, columns: cols)
                refreshOverlayIfVisible()
                return true
            default:
                break
            }
        }

        // While actively typing in search field, let normal character keys pass to TextField
        if session.isSearching {
            return false
        }

        // Vim navigation when enabled
        if controls.vimKeysEnabled {
            let cols = activeColumnCount(for: config.cmdTab.appearance)
            switch keyCode {
            case kVK_ANSI_H:
                session.moveGrid(dx: -1, dy: 0, columns: cols)
                refreshOverlayIfVisible()
                return true
            case kVK_ANSI_L:
                session.moveGrid(dx: 1, dy: 0, columns: cols)
                refreshOverlayIfVisible()
                return true
            case kVK_ANSI_K:
                session.moveGrid(dx: 0, dy: -1, columns: cols)
                refreshOverlayIfVisible()
                return true
            case kVK_ANSI_J:
                session.moveGrid(dx: 0, dy: 1, columns: cols)
                refreshOverlayIfVisible()
                return true
            default:
                break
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
            case kVK_ANSI_W:
                closeItem(selected)
                return true
            case kVK_ANSI_M:
                toggleMinimizeItem(selected)
                return true
            case kVK_ANSI_H:
                toggleHideItem(selected)
                return true
            case kVK_ANSI_F:
                toggleFullscreenItem(selected)
                return true
            case kVK_ANSI_Q:
                quitItem(selected)
                return true
            default:
                break
            }
        }

        return false
    }

    private func activeColumnCount(for appearance: CmdTabAppearanceConfig) -> Int {
        switch appearance.style {
        case .titles: return 1
        case .appIcons: return min(max(1, activeModels.count), 8)
        case .thumbnails:
            switch appearance.size {
            case .small: return min(max(1, activeModels.count), 6)
            case .medium: return min(max(1, activeModels.count), 5)
            case .large: return min(max(1, activeModels.count), 4)
            case .auto: return min(max(1, activeModels.count), 5)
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
                self?.recordMRU(bundleIdentifier: bundle)
            }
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
