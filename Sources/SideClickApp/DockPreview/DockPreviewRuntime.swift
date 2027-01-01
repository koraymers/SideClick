import AppKit
import Combine
import SideClickCore
import SwiftUI

/// Central main-actor runtime orchestrating SideClick's clean-room Dock Preview suite:
/// Dock hover previews, Folder Pop, Media Controls + opt-in Lyrics, Calendar Agenda,
/// Active App Dock Indicator, Dock gestures / quick quit, Window Move/Resize/Snap, and AppleScript bridge.
@MainActor
public final class DockPreviewRuntime: ObservableObject {
    @Published public private(set) var screenRecordingStatus: CmdTabScreenRecordingStatus = .notGranted
    @Published public private(set) var calendarAuthStatus: DockCalendarAuthStatus = .notDetermined
    @Published public private(set) var isPopoverVisible: Bool = false

    public let mediaService = DockMediaService()
    public let calendarService = DockCalendarService()

    private let axService = DockAXObserverService()
    private let panelController = DockPreviewPanelController()
    private let indicatorController = ActiveAppDockIndicatorController()
    private let snapController = WindowSnapController()
    private let catalogService = CmdTabWindowCatalogService()

    /// Exposes whether Preview's Modifier+Drag controller is currently dragging a window so Window Manager yields cleanly.
    public var isWindowSnapDragActive: Bool { snapController.isDragActive }

    private var configProvider: (() -> AppConfig)?
    private var hoverDelayTask: Task<Void, Never>?
    private var previewFetchTask: Task<Void, Never>?
    private var previewFetchGeneration: UInt64 = 0
    private var thumbnailTask: Task<Void, Never>?
    private var peekTask: Task<Void, Never>?
    private var activeHoverBundleID: String?
    private var activeFolderURL: URL?
    private var folderNavStack: [(url: URL, title: String)] = []
    private var activeFolderSort: DockFolderSortBy = .modified
    private var activeFolderAscending: Bool = false
    private var activeFolderShowHidden: Bool = false
    private var activeItems: [CmdTabOverlayItemModel] = []
    private var isCapturingThumbnails: Bool = false
    private var iconCache: [String: NSImage] = [:]
    nonisolated(unsafe) private var sleepObserver: NSObjectProtocol?
    nonisolated(unsafe) private var lockObserver: NSObjectProtocol?

    public init() {
        sleepObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.screensDidSleepNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.hidePreviews() }
        }
        lockObserver = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.apple.screenIsLocked"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.hidePreviews() }
        }
        axService.onHoverChanged = { [weak self] target in
            self?.handleHoverChanged(target)
        }
        axService.onDockEdgeOrLayoutChanged = { [weak self] in
            self?.indicatorController.refreshIndicator(animated: false)
        }
        panelController.onDismissed = { [weak self] in
            self?.isPopoverVisible = false
            self?.isCapturingThumbnails = false
            self?.activeHoverBundleID = nil
            self?.activeFolderURL = nil
            self?.folderNavStack.removeAll()
            self?.mediaService.stopLivePolling()
            self?.thumbnailTask?.cancel()
            self?.peekTask?.cancel()
        }
    }

    public func attach(configProvider: @escaping () -> AppConfig) {
        self.configProvider = configProvider
        refreshPermissions()
        syncConfiguration()
    }

    public func refreshPermissions() {
        let skipped = configProvider?().dockPreview.screenRecordingSkipped
            ?? configProvider?().cmdTab.screenRecordingSkipped
            ?? false
        screenRecordingStatus = CmdTabScreenRecordingPermission.currentStatus(skippedByUser: skipped)
        calendarService.refreshAuthStatus()
        calendarAuthStatus = calendarService.authStatus
    }

    public func syncConfiguration() {
        guard let config = configProvider?() else { return }
        let dCfg = config.dockPreview
        let active = dCfg.isEnabled && !config.isPaused

        let sharedSkipped = dCfg.screenRecordingSkipped || config.cmdTab.screenRecordingSkipped
        screenRecordingStatus = CmdTabScreenRecordingPermission.currentStatus(skippedByUser: sharedSkipped)
        calendarService.refreshAuthStatus()
        calendarAuthStatus = calendarService.authStatus

        axService.sync(
            hoverEnabled: active,
            switcherEnhanceEnabled: false,
            scrollAction: active ? dCfg.dockGestures.scrollAction : .disabled,
            quickQuitEnabled: active && dCfg.dockGestures.quickQuitEnabled
        )

        mediaService.sync(config: dCfg.mediaWidget, parentEnabled: active)
        if !active || !dCfg.calendarWidget.isEnabled {
            calendarService.clearCachedEvents()
        }

        let accentNS = NSColor(config.theme.accentColor.swiftUIColor(isDark: NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua))
        indicatorController.sync(
            parentEnabled: active,
            config: dCfg.activeIndicator,
            accentColor: accentNS,
            anchorProvider: { [weak self] bundleID in
                self?.axService.activeAppAnchor(for: bundleID)
            }
        )

        snapController.sync(
            parentEnabled: active,
            config: dCfg.windowSnap,
            accentColor: accentNS
        )

        if !active {
            hoverDelayTask?.cancel()
            hoverDelayTask = nil
            previewFetchTask?.cancel()
            previewFetchTask = nil
            previewFetchGeneration &+= 1
            panelController.dismiss(animated: false)
            isPopoverVisible = false
        }
    }

    public func requestCalendarPermission() async {
        _ = await calendarService.requestAccess()
        calendarAuthStatus = calendarService.authStatus
        if let cfg = configProvider?().dockPreview {
            calendarService.fetchTodayEvents(config: cfg.calendarWidget)
        }
    }

    public func shutdown() {
        if let sleepObserver { NSWorkspace.shared.notificationCenter.removeObserver(sleepObserver); self.sleepObserver = nil }
        if let lockObserver { DistributedNotificationCenter.default().removeObserver(lockObserver); self.lockObserver = nil }
        hoverDelayTask?.cancel()
        previewFetchTask?.cancel()
        previewFetchTask = nil
        previewFetchGeneration &+= 1
        thumbnailTask?.cancel()
        peekTask?.cancel()
        axService.stopAll()
        mediaService.stopLivePolling()
        mediaService.stopMonitoring()
        indicatorController.stop()
        snapController.stop()
        panelController.dismiss(animated: false)
    }

    // MARK: - Demo & Script Triggers

    public func summonDemoPreview(edge: DockEdge = .bottom) {
        guard let config = configProvider?() else { return }
        let samples = [
            CmdTabWindowItem(windowID: 101, ownerPID: 1, bundleIdentifier: "com.apple.Safari", appName: "Safari", title: "SideClick Documentation", bounds: CGRect(x: 0, y: 0, width: 1440, height: 900)),
            CmdTabWindowItem(windowID: 102, ownerPID: 1, bundleIdentifier: "com.apple.Safari", appName: "Safari", title: "GitHub — SideClick", bounds: CGRect(x: 0, y: 0, width: 720, height: 1080))
        ]
        let landscapeThumb = Self.makeDemoThumb(landscape: true)
        let portraitThumb = Self.makeDemoThumb(landscape: false)
        let models = samples.enumerated().map { idx, item in
            CmdTabOverlayItemModel(
                item: item,
                appIcon: NSImage(systemSymbolName: "safari.fill", accessibilityDescription: item.appName),
                thumbnail: idx == 0 ? landscapeThumb : portraitThumb
            )
        }
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let anchor: CGRect
        switch edge {
        case .bottom: anchor = CGRect(x: screen.visibleFrame.midX - 28, y: screen.visibleFrame.minY + 4, width: 56, height: 56)
        case .left: anchor = CGRect(x: screen.visibleFrame.minX + 4, y: screen.visibleFrame.midY - 28, width: 56, height: 56)
        case .right: anchor = CGRect(x: screen.visibleFrame.maxX - 60, y: screen.visibleFrame.midY - 28, width: 56, height: 56)
        }
        var demoHover = config.dockPreview.hover
        demoHover.displayMode = .cards
        demoHover.backgroundStyle = .liquidGlass
        demoHover.backgroundOpacity = 1.0
        demoHover.refractionEnabled = true
        demoHover.hideHoverContainerBackground = false
        demoHover.hidePreviewCardBackground = false
        demoHover.showShadowBeneathPreviews = true

        let view = DockWindowPopoverView(
            appName: "Safari",
            appIcon: NSImage(systemSymbolName: "safari.fill", accessibilityDescription: "Safari"),
            items: models,
            hoverConfig: demoHover,
            themeConfig: config.theme,
            hasScreenRecording: true,
            onFocus: { [weak self] _ in self?.panelController.dismiss(animated: true) },
            onClose: { _ in },
            onMinimize: { _ in },
            onToggleFullscreen: { _ in },
            onToggleHide: { _ in },
            onQuit: { _ in },
            onForceQuit: { _ in },
            initialHoveredID: samples.first?.id,
            dockEdge: edge,
            onHoverItem: { _ in },
            onContextMenuOpenChanged: { [weak self] open in self?.panelController.setContextMenuOpen(open) }
        )
        isPopoverVisible = true
        panelController.show(
            content: AnyView(view),
            anchorRect: anchor,
            dockEdge: edge,
            dismissDelayMs: 2500,
            windowBufferPx: demoHover.windowBufferPx,
            fadeOutDurationMs: max(220, demoHover.fadeOutDurationMs),
            preventReappearDuringFadeOut: false,
            dismissOnAnyClick: true
        )
    }

    private static func makeDemoThumb(landscape: Bool) -> CGImage? {
        let w = landscape ? 480 : 240
        let h = landscape ? 300 : 360
        guard let cs = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(
                  data: nil,
                  width: w,
                  height: h,
                  bitsPerComponent: 8,
                  bytesPerRow: 0,
                  space: cs,
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else { return nil }
        let fw = CGFloat(w), fh = CGFloat(h)
        let sky = [
            CGColor(red: 0.14, green: 0.42, blue: 0.88, alpha: 1.0),
            CGColor(red: 0.56, green: 0.78, blue: 0.99, alpha: 1.0)
        ] as CFArray
        if let g = CGGradient(colorsSpace: cs, colors: sky, locations: [0.0, 1.0]) {
            ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: fh), end: CGPoint(x: 0, y: fh * 0.35), options: [])
        }
        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.82))
        ctx.fillEllipse(in: CGRect(x: fw * 0.48, y: fh * 0.62, width: fw * 0.30, height: fh * 0.15))
        let hill = CGMutablePath()
        hill.move(to: CGPoint(x: 0, y: 0))
        hill.addLine(to: CGPoint(x: 0, y: fh * 0.44))
        hill.addQuadCurve(to: CGPoint(x: fw, y: fh * 0.34), control: CGPoint(x: fw * 0.42, y: fh * 0.62))
        hill.addLine(to: CGPoint(x: fw, y: 0))
        hill.closeSubpath()
        ctx.addPath(hill)
        ctx.clip()
        let meadow = [
            CGColor(red: 0.45, green: 0.76, blue: 0.14, alpha: 1.0),
            CGColor(red: 0.19, green: 0.45, blue: 0.08, alpha: 1.0)
        ] as CFArray
        if let g = CGGradient(colorsSpace: cs, colors: meadow, locations: [0.0, 1.0]) {
            ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: fh * 0.56), end: CGPoint(x: 0, y: 0), options: [])
        }
        return ctx.makeImage()
    }

    public func hidePreviews() {
        hoverDelayTask?.cancel()
        hoverDelayTask = nil
        panelController.dismiss(animated: true)
    }

    public func showPreviewsForAppName(_ appName: String?) {
        guard let config = configProvider?(), !config.isPaused else { return }
        if let appName, !appName.isEmpty,
           let running = NSWorkspace.shared.runningApplications.first(where: {
               $0.localizedName?.localizedCaseInsensitiveCompare(appName) == .orderedSame
           }),
           let bid = running.bundleIdentifier {
            guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
            let anchor = CGRect(x: screen.visibleFrame.midX - 28, y: screen.visibleFrame.minY + 4, width: 56, height: 56)
            presentAppPreview(
                bundleID: bid,
                appName: running.localizedName ?? appName,
                pid: running.processIdentifier,
                iconFrame: anchor,
                dockEdge: DockCoordinateSpace.currentDockEdge()
            )
            return
        }
        summonDemoPreview(edge: DockCoordinateSpace.currentDockEdge())
    }

    // MARK: - Dock Hover Handling

    private func handleHoverChanged(_ target: DockHoverTarget?) {
        hoverDelayTask?.cancel()
        hoverDelayTask = nil

        guard let config = configProvider?(), config.dockPreview.isEnabled, !config.isPaused else {
            panelController.dismiss(animated: false)
            return
        }
        guard let target else { return }

        let delayMs = (config.dockPreview.hover.onlyDelayInitialOpen && panelController.isVisible)
            ? 0
            : config.dockPreview.hover.hoverDelayMs
        hoverDelayTask = Task { @MainActor [weak self] in
            if delayMs > 0 {
                try? await Task.sleep(for: .milliseconds(delayMs))
            }
            guard !Task.isCancelled, let self else { return }
            switch target {
            case let .app(bundleID, appName, pid, iconFrame, dockEdge, _):
                self.presentAppPreview(bundleID: bundleID, appName: appName, pid: pid, iconFrame: iconFrame, dockEdge: dockEdge)
            case let .folder(url, title, iconFrame, dockEdge):
                self.presentFolderPreview(url: url, title: title, iconFrame: iconFrame, dockEdge: dockEdge)
            }
        }
    }

    private func presentAppPreview(bundleID: String, appName: String, pid: pid_t?, iconFrame: CGRect, dockEdge: DockEdge) {
        guard let config = configProvider?() else { return }
        let dCfg = config.dockPreview

        // Special Widget: Media Controls for Apple Music / Spotify
        let isMusic = (bundleID == DockMediaPlayerApp.appleMusic.rawValue && dCfg.mediaWidget.showAppleMusic)
        let isSpotify = (bundleID == DockMediaPlayerApp.spotify.rawValue && dCfg.mediaWidget.showSpotify)
        if dCfg.mediaWidget.isEnabled && (isMusic || isSpotify) {
            previewFetchTask?.cancel()
            previewFetchTask = nil
            previewFetchGeneration &+= 1
            let player: DockMediaPlayerApp = isMusic ? .appleMusic : .spotify
            mediaService.startLivePolling(player: player)
            mediaService.refreshArtwork(player: player)
            let mediaIcon = resolvedIcon(bundleID: bundleID, pid: pid)
            let mediaView = DockMediaPopoverView(
                appName: appName,
                appIcon: mediaIcon,
                service: mediaService,
                allowOnlineLyrics: dCfg.mediaWidget.allowOnlineLyrics,
                themeConfig: config.theme,
                onPlayPause: { [weak self] in self?.mediaService.playPause(player: player) },
                onPrevious: { [weak self] in self?.mediaService.previousTrack(player: player) },
                onNext: { [weak self] in self?.mediaService.nextTrack(player: player) },
                onSeek: { [weak self] secs in self?.mediaService.seek(player: player, toSeconds: secs) },
                onRequestLyrics: { [weak self] in
                    Task { @MainActor [weak self] in
                        await self?.mediaService.fetchLyricsIfAllowed()
                    }
                },
                onActivateApp: { [weak self] in
                    self?.panelController.dismiss(animated: true)
                    guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first else { return }
                    if app.isHidden { app.unhide() }
                    app.activate(options: [])
                }
            )
            activeHoverBundleID = bundleID
            isPopoverVisible = true
            panelController.show(
                content: AnyView(mediaView),
                anchorRect: iconFrame,
                dockEdge: dockEdge,
                dismissDelayMs: dCfg.hover.dismissDelayMs,
                windowBufferPx: dCfg.hover.windowBufferPx,
                fadeOutDurationMs: max(220, dCfg.hover.fadeOutDurationMs),
                preventReappearDuringFadeOut: dCfg.hover.preventReappearDuringFadeOut
            )
            return
        }

        // Special Widget: Calendar Agenda for Apple Calendar
        if dCfg.calendarWidget.isEnabled && bundleID == "com.apple.iCal" {
            previewFetchTask?.cancel()
            previewFetchTask = nil
            previewFetchGeneration &+= 1
            calendarService.fetchTodayEvents(config: dCfg.calendarWidget)
            calendarAuthStatus = calendarService.authStatus
            let calView = DockCalendarPopoverView(
                authStatus: calendarService.authStatus,
                events: calendarService.todayEvents,
                themeConfig: config.theme,
                onRequestAccess: { [weak self] in
                    Task { @MainActor [weak self] in
                        await self?.requestCalendarPermission()
                        self?.presentAppPreview(bundleID: bundleID, appName: appName, pid: pid, iconFrame: iconFrame, dockEdge: dockEdge)
                    }
                },
                onJoinMeeting: { url in
                    guard DockPreviewGeometryEngine.isAllowedMeetingURL(url) else { return }
                    NSWorkspace.shared.open(url)
                }
            )
            activeHoverBundleID = bundleID
            isPopoverVisible = true
            panelController.show(
                content: AnyView(calView),
                anchorRect: iconFrame,
                dockEdge: dockEdge,
                dismissDelayMs: dCfg.hover.dismissDelayMs,
                windowBufferPx: dCfg.hover.windowBufferPx,
                fadeOutDurationMs: dCfg.hover.fadeOutDurationMs,
                preventReappearDuringFadeOut: dCfg.hover.preventReappearDuringFadeOut
            )
            return
        }

        // Standard Window Previews
        let catalog = catalogService
        let hoveredScreenFrame: CGRect? = NSScreen.screens.first(where: { $0.frame.intersects(iconFrame) })?.frame
        previewFetchTask?.cancel()
        previewFetchGeneration &+= 1
        let fetchGen = previewFetchGeneration
        previewFetchTask = Task { @MainActor [weak self] in
            let snapshot = await Task.detached(priority: .userInitiated) {
                catalog.fetchSnapshot(mruBundleOrder: [bundleID], activeBundleID: bundleID, includeOwnWindow: true)
            }.value
            guard let self,
                  !Task.isCancelled,
                  self.previewFetchGeneration == fetchGen,
                  let liveCfg = self.configProvider?() else { return }
            let filtered = DockPreviewGeometryEngine.filterDockWindows(
                snapshot.items,
                bundleID: bundleID,
                config: liveCfg.dockPreview,
                hoveredScreenFrame: hoveredScreenFrame
            )
            guard !filtered.isEmpty else {
                self.panelController.dismiss(animated: true)
                return
            }

            let hasRec = self.screenRecordingStatus == .granted
            let icon = self.resolvedIcon(bundleID: bundleID, pid: pid)
            let models = filtered.map { item in
                CmdTabOverlayItemModel(
                    item: item,
                    appIcon: icon,
                    thumbnail: hasRec ? CmdTabThumbnailCaptureService.shared.cachedThumbnail(for: item.windowID) : nil
                )
            }
            let needsCapture = hasRec && models.contains(where: { !$0.item.isWindowlessApp && $0.item.windowID != 0 && $0.thumbnail == nil })

            self.activeHoverBundleID = bundleID
            self.activeItems = models
            self.isCapturingThumbnails = needsCapture
            self.isPopoverVisible = true

            let content = self.makeWindowPopoverView(
                appName: appName,
                appIcon: icon,
                models: models,
                config: liveCfg,
                hasRec: hasRec,
                isCapturingThumbnails: needsCapture,
                dockEdge: dockEdge
            )
            self.panelController.show(
                content: AnyView(content),
                anchorRect: iconFrame,
                dockEdge: dockEdge,
                dismissDelayMs: liveCfg.dockPreview.hover.dismissDelayMs,
                windowBufferPx: liveCfg.dockPreview.hover.windowBufferPx,
                fadeOutDurationMs: liveCfg.dockPreview.hover.fadeOutDurationMs,
                preventReappearDuringFadeOut: liveCfg.dockPreview.hover.preventReappearDuringFadeOut
            )

            // Lazily capture uncached thumbnails when Screen Recording is granted
            guard hasRec, needsCapture else { return }
            self.thumbnailTask?.cancel()
            self.thumbnailTask = Task { @MainActor [weak self] in
                for model in models {
                    let wid = model.item.windowID
                    guard !Task.isCancelled, wid != 0 else { continue }
                    if let img = await CmdTabThumbnailCaptureService.shared.captureThumbnail(windowID: wid, maxDimension: 380),
                       let self,
                       self.activeHoverBundleID == bundleID,
                       let liveIdx = self.activeItems.firstIndex(where: { $0.item.windowID == wid }) {
                        let current = self.activeItems[liveIdx]
                        self.activeItems[liveIdx] = CmdTabOverlayItemModel(item: current.item, appIcon: icon, thumbnail: img)
                        let updated = self.makeWindowPopoverView(
                            appName: appName,
                            appIcon: icon,
                            models: self.activeItems,
                            config: liveCfg,
                            hasRec: true,
                            isCapturingThumbnails: true,
                            dockEdge: dockEdge
                        )
                        self.panelController.updateContentOnly(AnyView(updated))
                    }
                }
                guard !Task.isCancelled, let self, self.activeHoverBundleID == bundleID else { return }
                self.isCapturingThumbnails = false
                let latestCfg = self.configProvider?() ?? liveCfg
                let finalView = self.makeWindowPopoverView(
                    appName: appName,
                    appIcon: icon,
                    models: self.activeItems,
                    config: latestCfg,
                    hasRec: true,
                    isCapturingThumbnails: false,
                    dockEdge: dockEdge
                )
                self.panelController.updateContentOnly(AnyView(finalView))
            }
        }
    }

    private func presentFolderPreview(url: URL, title: String, iconFrame: CGRect, dockEdge: DockEdge) {
        guard let config = configProvider?(), config.dockPreview.folderPop.isEnabled else { return }
        activeFolderURL = url
        folderNavStack = [(url: url, title: title)]
        activeFolderSort = config.dockPreview.folderPop.defaultSort
        activeFolderAscending = config.dockPreview.folderPop.sortAscending
        activeFolderShowHidden = config.dockPreview.folderPop.showHiddenFiles

        loadAndDisplayFolder(
            url: url,
            title: title,
            rootBoundaryURL: url,
            iconFrame: iconFrame,
            dockEdge: dockEdge,
            isInitialShow: true
        )
    }

    private func loadAndDisplayFolder(
        url: URL,
        title: String,
        rootBoundaryURL: URL,
        iconFrame: CGRect,
        dockEdge: DockEdge,
        isInitialShow: Bool
    ) {
        guard let config = configProvider?(), config.dockPreview.folderPop.isEnabled else { return }
        var folderCfg = config.dockPreview.folderPop
        folderCfg.defaultSort = activeFolderSort
        folderCfg.sortAscending = activeFolderAscending
        folderCfg.showHiddenFiles = activeFolderShowHidden

        activeFolderURL = url
        let scanCfg = folderCfg

        Task { @MainActor [weak self] in
            let summary = await Task.detached(priority: .userInitiated) {
                DockFolderScanner.scanWithSummary(
                    url: url,
                    rootBoundaryURL: rootBoundaryURL,
                    config: scanCfg
                )
            }.value
            guard let self, let liveCfg = self.configProvider?(), self.activeFolderURL == url else { return }
            let view = self.makeFolderPopoverView(
                url: url,
                title: title,
                totalBytes: summary.totalBytes,
                items: summary.items,
                rootBoundaryURL: rootBoundaryURL,
                iconFrame: iconFrame,
                dockEdge: dockEdge,
                themeConfig: liveCfg.theme
            )
            if isInitialShow {
                self.isPopoverVisible = true
                self.panelController.show(
                    content: AnyView(view),
                    anchorRect: iconFrame,
                    dockEdge: dockEdge,
                    dismissDelayMs: liveCfg.dockPreview.hover.dismissDelayMs,
                    windowBufferPx: liveCfg.dockPreview.hover.windowBufferPx,
                    fadeOutDurationMs: liveCfg.dockPreview.hover.fadeOutDurationMs,
                    preventReappearDuringFadeOut: liveCfg.dockPreview.hover.preventReappearDuringFadeOut
                )
            } else {
                self.panelController.updateContentOnly(AnyView(view))
            }
        }
    }

    private func makeFolderPopoverView(
        url: URL,
        title: String,
        totalBytes: Int64,
        items: [DockFolderItem],
        rootBoundaryURL: URL,
        iconFrame: CGRect,
        dockEdge: DockEdge,
        themeConfig: ThemeConfig
    ) -> DockFolderPopoverView {
        DockFolderPopoverView(
            folderURL: url,
            folderTitle: title,
            totalBytes: totalBytes,
            canGoBack: folderNavStack.count > 1,
            items: items,
            sortBy: activeFolderSort,
            sortAscending: activeFolderAscending,
            showHidden: activeFolderShowHidden,
            themeConfig: themeConfig,
            onSelectSort: { [weak self] nextSort in
                guard let self else { return }
                self.activeFolderSort = nextSort
                self.loadAndDisplayFolder(
                    url: url,
                    title: title,
                    rootBoundaryURL: rootBoundaryURL,
                    iconFrame: iconFrame,
                    dockEdge: dockEdge,
                    isInitialShow: false
                )
            },
            onToggleDirection: { [weak self] in
                guard let self else { return }
                self.activeFolderAscending.toggle()
                self.loadAndDisplayFolder(
                    url: url,
                    title: title,
                    rootBoundaryURL: rootBoundaryURL,
                    iconFrame: iconFrame,
                    dockEdge: dockEdge,
                    isInitialShow: false
                )
            },
            onToggleHidden: { [weak self] in
                guard let self else { return }
                self.activeFolderShowHidden.toggle()
                self.loadAndDisplayFolder(
                    url: url,
                    title: title,
                    rootBoundaryURL: rootBoundaryURL,
                    iconFrame: iconFrame,
                    dockEdge: dockEdge,
                    isInitialShow: false
                )
            },
            onBack: { [weak self] in
                guard let self, self.folderNavStack.count > 1 else { return }
                self.folderNavStack.removeLast()
                guard let previous = self.folderNavStack.last else { return }
                self.loadAndDisplayFolder(
                    url: previous.url,
                    title: previous.title,
                    rootBoundaryURL: rootBoundaryURL,
                    iconFrame: iconFrame,
                    dockEdge: dockEdge,
                    isInitialShow: false
                )
            },
            onOpenSubfolder: { [weak self] subURL, subTitle in
                guard let self else { return }
                let boundary = rootBoundaryURL.resolvingSymlinksInPath().standardizedFileURL
                let canonical = subURL.resolvingSymlinksInPath().standardizedFileURL
                let prefix = boundary.path.hasSuffix("/") ? boundary.path : boundary.path + "/"
                guard canonical.path == boundary.path || canonical.path.hasPrefix(prefix) else { return }
                self.folderNavStack.append((url: canonical, title: subTitle))
                self.loadAndDisplayFolder(
                    url: canonical,
                    title: subTitle,
                    rootBoundaryURL: rootBoundaryURL,
                    iconFrame: iconFrame,
                    dockEdge: dockEdge,
                    isInitialShow: false
                )
            },
            onOpen: { [weak self] u in
                DockFolderScanner.open(url: u)
                self?.panelController.dismiss(animated: false)
            },
            onReveal: { [weak self] u in
                DockFolderScanner.revealInFinder(url: u)
                self?.panelController.dismiss(animated: false)
            },
            onCopyPath: { u in
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(u.path, forType: .string)
            }
        )
    }

    private func makeWindowPopoverView(
        appName: String,
        appIcon: NSImage?,
        models: [CmdTabOverlayItemModel],
        config: AppConfig,
        hasRec: Bool,
        isCapturingThumbnails: Bool = false,
        dockEdge: DockEdge = .bottom
    ) -> DockWindowPopoverView {
        DockWindowPopoverView(
            appName: appName,
            appIcon: appIcon,
            items: models,
            hoverConfig: config.dockPreview.hover,
            themeConfig: config.theme,
            hasScreenRecording: hasRec,
            onFocus: { [weak self] item in
                self?.panelController.dismiss(animated: false)
                let lacksPreview = models.first(where: { $0.item.id == item.id })?.thumbnail == nil
                if item.isWindowlessApp || (hasRec && lacksPreview) {
                    let openNewFallback = config.dockPreview.hover.openNewWindowOnWindowlessClick
                    Task.detached(priority: .userInitiated) {
                        CmdTabWindowActionExecutor.reopenApp(item: item, openNewWindowFallback: openNewFallback)
                    }
                } else {
                    Task.detached(priority: .userInitiated) {
                        CmdTabWindowActionExecutor.focus(item: item, cursorFollowFocus: .never)
                    }
                }
            },
            onClose: { [weak self] item in
                let remainingReal = (self?.activeItems ?? []).filter { !$0.item.isWindowlessApp && $0.item.id != item.id }
                let shouldQuitLast = config.dockPreview.hover.quitAppWhenClosingLastWindow && remainingReal.isEmpty
                Task.detached(priority: .userInitiated) {
                    _ = CmdTabWindowActionExecutor.close(item: item)
                    if shouldQuitLast {
                        _ = CmdTabWindowActionExecutor.quitApp(item: item)
                    }
                }
                self?.removeActiveWindow(id: item.id, appName: appName, appIcon: appIcon, config: config, hasRec: hasRec, dockEdge: dockEdge)
            },
            onMinimize: { item in
                Task.detached(priority: .userInitiated) {
                    _ = CmdTabWindowActionExecutor.toggleMinimize(item: item)
                }
            },
            onToggleFullscreen: { item in
                Task.detached(priority: .userInitiated) {
                    _ = CmdTabWindowActionExecutor.toggleFullscreen(item: item)
                }
            },
            onToggleHide: { item in
                Task.detached(priority: .userInitiated) {
                    _ = CmdTabWindowActionExecutor.toggleHideApp(item: item)
                }
            },
            onQuit: { [weak self] item in
                self?.panelController.dismiss(animated: false)
                Task.detached(priority: .userInitiated) {
                    _ = CmdTabWindowActionExecutor.quitApp(item: item)
                }
            },
            onForceQuit: { [weak self] item in
                self?.panelController.dismiss(animated: false)
                Task.detached(priority: .userInitiated) {
                    _ = CmdTabWindowActionExecutor.forceQuitApp(item: item)
                }
            },
            onMaximize: { item in
                Task.detached(priority: .userInitiated) {
                    _ = CmdTabWindowActionExecutor.maximize(item: item)
                }
            },
            onNewWindow: { item in
                Task.detached(priority: .userInitiated) {
                    _ = CmdTabWindowActionExecutor.openNewWindow(item: item)
                }
            },
            dockEdge: dockEdge,
            isCapturingThumbnails: isCapturingThumbnails,
            onHoverItem: { [weak self] item in
                self?.handleHoverPeek(item: item)
            },
            onContextMenuOpenChanged: { [weak self] open in
                self?.panelController.setContextMenuOpen(open)
            }
        )
    }

    private func removeActiveWindow(id: String, appName: String, appIcon: NSImage?, config: AppConfig, hasRec: Bool, dockEdge: DockEdge = .bottom) {
        activeItems.removeAll { $0.item.id == id }
        if activeItems.isEmpty {
            panelController.dismiss(animated: true)
            return
        }
        let view = makeWindowPopoverView(appName: appName, appIcon: appIcon, models: activeItems, config: config, hasRec: hasRec, dockEdge: dockEdge)
        panelController.updateContentOnly(AnyView(view))
    }

    private func handleHoverPeek(item: CmdTabWindowItem?) {
        peekTask?.cancel()
        guard let item,
              let cfg = configProvider?().dockPreview,
              cfg.hover.hoverPeekWindow,
              screenRecordingStatus == .granted,
              !item.isWindowlessApp,
              item.windowID != 0 else {
            panelController.hideHoverPeek()
            return
        }
        peekTask = Task { @MainActor [weak self] in
            let image = await CmdTabThumbnailCaptureService.shared.captureThumbnail(windowID: item.windowID, maxDimension: 1200)
            guard !Task.isCancelled, let self, self.isPopoverVisible else { return }
            self.panelController.showHoverPeek(image: image, targetBounds: item.bounds)
        }
    }

    private func resolvedIcon(bundleID: String, pid: pid_t?) -> NSImage? {
        let key = bundleID.lowercased()
        if let cached = iconCache[key] { return cached }
        let app = pid.flatMap { NSRunningApplication(processIdentifier: $0) }
            ?? NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first
        let fallbackIcon: NSImage? = app?.icon
            ?? NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID).map {
                NSWorkspace.shared.icon(forFile: $0.path)
            }
        if let icon = fallbackIcon {
            if iconCache.count > 96 { iconCache.removeAll() }
            iconCache[key] = icon
            return icon
        }
        return nil
    }
}
