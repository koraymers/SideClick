import AppKit
import Carbon.HIToolbox
import SideClickCore
import SwiftUI

/// Odak çalmadan (veya gerektiğinde klavye gezinmesi için key olabilen) kenarlıksız App Wheel paneli.
private final class RadialOverlayPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// Radyal Uygulama Tekerleğini (App Wheel) ekran imlecinin altında veya ekran ortasında açan,
/// fare hareketlerini, dinamik Pano/İndirilenler halkalarını, sürükle-bırak (`NSDraggingSession`) akışını
/// ve klavye gezinmesini (A–Z, Oklar, Tab, ⌘H, Return, Esc) yöneten denetleyici.
@MainActor
public final class RadialLauncherPanelController: NSObject, NSDraggingSource {
    public struct DynamicSnapshot {
        public let config: AppWheelDynamicModesConfig
        public let clipboard: [ClipboardHistoryEntry]
        public let downloads: [RecentDownloadEntry]
        public let downloadsStatus: DownloadsAccessStatus

        public init(
            config: AppWheelDynamicModesConfig,
            clipboard: [ClipboardHistoryEntry],
            downloads: [RecentDownloadEntry],
            downloadsStatus: DownloadsAccessStatus
        ) {
            self.config = config
            self.clipboard = clipboard
            self.downloads = downloads
            self.downloadsStatus = downloadsStatus
        }
    }

    private var panel: RadialOverlayPanel?
    private let viewModel = RadialWheelViewModel()

    private nonisolated(unsafe) var globalEventMonitor: Any?
    private nonisolated(unsafe) var localEventMonitor: Any?
    private nonisolated(unsafe) var cursorTrackingTimer: Timer?

    private var previousFrontmostApp: NSRunningApplication?
    private var previousFrontmostWindowID: UInt32?
    private var wheelCenterScreen: CGPoint = .zero
    private var lastTrackedCursorLocation: CGPoint = .zero
    private var cachedInnerDeadZone: Double = 40.0
    private var cachedOuterMax: Double = 200.0
    private var didActivateAppForWheel: Bool = false

    /// Son İndirilenler moduna geçildiğinde sürükle-bırak yapılabilmesi için tekerleği sabit açık tutar (Tap-to-Toggle).
    private var isPinnedOpenForDownloads: Bool = false
    private var pendingDownloadMouseDownPoint: CGPoint?
    private var pendingDownloadSliceIndex: Int?
    private var isFileDragInProgress: Bool = false

    public private(set) var isOpen: Bool = false
    public var dynamicDataProvider: (() -> DynamicSnapshot)?
    public var onEntryLaunched: ((RadialResolvedEntry) -> Void)?
    public var onClipboardCommitted: ((ClipboardHistoryEntry, Bool, pid_t?, UInt32?) -> Void)?
    public var onWheelModeChanged: ((RadialWheelSourceMode) -> Void)?
    public var onOpenStateChanged: ((Bool) -> Void)?

    public override init() {
        super.init()
        viewModel.onSelectEntry = { [weak self] index in
            guard let self else { return }
            self.viewModel.selectedIndex = index
            self.commitAndClose(respectKeepVisible: true)
        }
        viewModel.onCancel = { [weak self] in
            self?.cancelAndClose()
        }
        viewModel.onToggleSourceMode = { [weak self] in
            self?.toggleSourceMode()
        }
    }

    deinit {
        cursorTrackingTimer?.invalidate()
        if let globalEventMonitor {
            NSEvent.removeMonitor(globalEventMonitor)
        }
        if let localEventMonitor {
            NSEvent.removeMonitor(localEventMonitor)
        }
    }

    /// Tekerleği açar. Zaten açıksa güncel yapılandırma ile tazeler.
    public func open(
        config: RadialLauncherConfig,
        theme: ThemeConfig,
        sourceModeOverride: RadialWheelSourceMode? = nil
    ) {
        let wasAlreadyOpen = isOpen
        if !wasAlreadyOpen {
            let front = NSWorkspace.shared.frontmostApplication
            previousFrontmostApp = front
            previousFrontmostWindowID = front.flatMap { WindowFocusManager.topmostNormalWindowID(forPID: $0.processIdentifier) }
            isPinnedOpenForDownloads = false
            pendingDownloadMouseDownPoint = nil
            pendingDownloadSliceIndex = nil
            isFileDragInProgress = false
        }

        let snapshot = currentDynamicSnapshot()
        var effectiveSource = sourceModeOverride ?? config.sourceMode
        if effectiveSource == .clipboard && !snapshot.config.clipboardRingEnabled {
            effectiveSource = .customItems
        }
        if effectiveSource == .downloads && !snapshot.config.downloadsRingEnabled {
            effectiveSource = .customItems
        }
        if effectiveSource == .downloads {
            isPinnedOpenForDownloads = true
        }

        viewModel.config = config
        viewModel.dynamicModesConfig = snapshot.config
        viewModel.downloadsAccessStatus = snapshot.downloadsStatus
        viewModel.theme = theme
        viewModel.activeSourceMode = effectiveSource
        viewModel.entries = AppLauncherService.resolveEntries(
            for: config,
            sourceModeOverride: effectiveSource,
            clipboardEntries: snapshot.clipboard,
            downloadEntries: snapshot.downloads
        )
        viewModel.selectedIndex = nil
        viewModel.refreshIcons()

        let canvasLength = CGFloat(config.diameter) + (RadialWheelView.canvasPadding * 2.0)
        let panelSize = CGSize(width: canvasLength, height: canvasLength)
        let activePanel = ensurePanel(size: panelSize)
        activePanel.setContentSize(panelSize)

        let mouseLocation = NSEvent.mouseLocation
        let targetScreen = NSScreen.screens.first(where: { NSMouseInRect(mouseLocation, $0.frame, false) })
            ?? NSScreen.main
            ?? NSScreen.screens.first

        if let screen = targetScreen {
            let anchorCenter: CGPoint
            switch config.positionMode {
            case .atCursor:
                anchorCenter = mouseLocation
            case .screenCenter:
                anchorCenter = CGPoint(x: screen.visibleFrame.midX, y: screen.visibleFrame.midY)
            }

            let origin = RadialWheelMath.clampedPanelOrigin(
                anchorCenter: anchorCenter,
                panelSize: panelSize,
                visibleFrame: screen.visibleFrame
            )
            activePanel.setFrameOrigin(origin)
            wheelCenterScreen = CGPoint(
                x: origin.x + (panelSize.width / 2.0),
                y: origin.y + (panelSize.height / 2.0)
            )
        }

        let hasVisibleMainWindow = NSApp.windows.contains { window in
            window !== activePanel && window.isVisible && !(window is NSPanel)
        }
        let shouldInstantShow = config.instantAppearance || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion

        if shouldInstantShow {
            activePanel.alphaValue = 1.0
        } else {
            activePanel.alphaValue = 0.0
        }

        if !hasVisibleMainWindow {
            didActivateAppForWheel = true
            NSApp.activate(ignoringOtherApps: true)
            activePanel.makeKeyAndOrderFront(nil)
        } else if NSApp.isActive {
            didActivateAppForWheel = false
            activePanel.makeKeyAndOrderFront(nil)
        } else {
            didActivateAppForWheel = false
            activePanel.orderFrontRegardless()
        }

        if !shouldInstantShow {
            let fadeDuration = min(config.animationSpeed.durationSeconds, SideClickTokens.Motion.wheelOpenDuration + 0.08)
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = fadeDuration
                ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.23, 1.0, 0.32, 1.0)
                activePanel.animator().alphaValue = 1.0
            }
        }

        isOpen = true
        onOpenStateChanged?(true)
        recomputeHitTestRadii()
        installEventMonitors()
        if !wasAlreadyOpen {
            performHapticFeedback()
            announceAccessibility("\(L10n.text(.wheelHeaderTitle)), \(effectiveSource.title)")
        }
        updateSelectionFromMouseLocation(NSEvent.mouseLocation)
    }

    private func announceAccessibility(_ message: String) {
        guard !message.isEmpty else { return }
        NSAccessibility.post(
            element: NSApp as Any,
            notification: .announcementRequested,
            userInfo: [
                .announcement: message,
                .priority: NSAccessibilityPriorityLevel.high.rawValue
            ]
        )
    }

    private func announceSelectedEntryIfAvailable() {
        guard let idx = viewModel.selectedIndex,
              idx >= 0,
              idx < viewModel.entries.count else { return }
        announceAccessibility(viewModel.entries[idx].item.displayName)
    }

    /// Canlı Pano / İndirilenler listesi güncellendiğinde açık olan tekerleği tazeler.
    public func refreshActiveDynamicEntriesIfOpen() {
        guard isOpen, (viewModel.activeSourceMode == .clipboard || viewModel.activeSourceMode == .downloads) else {
            return
        }
        reloadEntries(for: viewModel.activeSourceMode)
    }

    private func currentDynamicSnapshot() -> DynamicSnapshot {
        dynamicDataProvider?() ?? DynamicSnapshot(
            config: AppWheelDynamicModesConfig(),
            clipboard: [],
            downloads: [],
            downloadsStatus: .inactive
        )
    }

    private func reloadEntries(for mode: RadialWheelSourceMode) {
        let snapshot = currentDynamicSnapshot()
        viewModel.dynamicModesConfig = snapshot.config
        viewModel.downloadsAccessStatus = snapshot.downloadsStatus
        viewModel.entries = AppLauncherService.resolveEntries(
            for: viewModel.config,
            sourceModeOverride: mode,
            clipboardEntries: snapshot.clipboard,
            downloadEntries: snapshot.downloads
        )
        viewModel.refreshIcons()
    }

    private func recomputeHitTestRadii() {
        let outerRadius = viewModel.config.diameter / 2.0
        cachedInnerDeadZone = max(30.0, outerRadius - viewModel.config.ringThickness)
        cachedOuterMax = viewModel.config.selectionToleranceEnabled
            ? (outerRadius + viewModel.config.selectionTolerance)
            : outerRadius
    }

    /// Açık ise kapatır (iptal), kapalı ise açar.
    public func toggle(config: RadialLauncherConfig, theme: ThemeConfig) {
        if isOpen {
            cancelAndClose()
        } else {
            open(config: config, theme: theme)
        }
    }

    /// Fn veya Fare Orta Tuş (Hold & Release) bırakıldığında çağrılır.
    /// İndirilenler modundaysa sürükle-bırak yapılabilmesi için tekerleği kapatmaz (sabit açık tutar);
    /// Pano ve diğer modlarda anında seçimi yürütüp kapatır.
    public func handleHoldReleaseCommit() {
        guard isOpen else { return }
        if viewModel.activeSourceMode == .downloads || isPinnedOpenForDownloads {
            return
        }
        commitAndClose(respectKeepVisible: false)
    }

    /// Seçili bir öğe varsa başlatır / yapıştırır ve tekerleği kapatır; merkez delikteyse iptal eder.
    public func commitAndClose(respectKeepVisible: Bool = false, optionModifierHeld: Bool = false) {
        guard isOpen, !isFileDragInProgress else { return }
        let finalLoc = NSEvent.mouseLocation
        if finalLoc != lastTrackedCursorLocation {
            updateSelectionFromMouseLocation(finalLoc)
        }
        let chosenEntry: RadialResolvedEntry?
        if let idx = viewModel.selectedIndex, idx >= 0, idx < viewModel.entries.count {
            chosenEntry = viewModel.entries[idx]
        } else {
            chosenEntry = nil
        }

        // 1. Pano Geçmişi dilimi seçildiyse: önce önceki uygulamaya odağı geri ver, sonra hedefi doğrulayıp kopyala/yapıştır.
        if let chosenEntry, let clip = chosenEntry.clipboardEntry {
            let autoPaste = viewModel.dynamicModesConfig.clipboardAutoPaste
            let expectedPID = previousFrontmostApp?.processIdentifier
            let expectedWindowID = previousFrontmostWindowID
            performHapticFeedback()
            closeOverlayOnly(restorePreviousApp: true)
            onClipboardCommitted?(clip, autoPaste, expectedPID, expectedWindowID)
            onEntryLaunched?(chosenEntry)
            return
        }

        // 2. Son İndirilenler diliminde `⌥ + Tık` yapıldıysa Finder'da göster.
        if let chosenEntry,
           viewModel.activeSourceMode == .downloads,
           optionModifierHeld,
           let url = chosenEntry.resolvedURL {
            performHapticFeedback()
            closeOverlayOnly(restorePreviousApp: false)
            AppLauncherService.revealInFinder(url)
            onEntryLaunched?(chosenEntry)
            return
        }

        let keepOpen = respectKeepVisible
            && viewModel.config.keepMenuVisibleAfterActivation
            && viewModel.activeSourceMode != .downloads
            && chosenEntry != nil
        let hideOthers = viewModel.config.hideOtherAppsOnSwitch

        if !keepOpen {
            closeOverlayOnly(restorePreviousApp: chosenEntry == nil)
        }

        if let chosenEntry {
            performHapticFeedback()
            AppLauncherService.activate(chosenEntry, hideAllOtherApps: hideOthers)
            onEntryLaunched?(chosenEntry)

            if keepOpen {
                reloadEntries(for: viewModel.activeSourceMode)
                panel?.orderFrontRegardless()
            }
        }
    }

    /// Hiçbir öğeyi açmadan tekerleği anında iptal eder ve kapatır.
    public func cancelAndClose() {
        guard isOpen else { return }
        closeOverlayOnly(restorePreviousApp: true)
    }

    /// Açık tekerlekte etkin modlar arasında döngüsel geçiş yapar (`Tab` tuşu veya alt hap tıklaması).
    public func toggleSourceMode() {
        guard isOpen else { return }
        let snapshot = currentDynamicSnapshot()
        let nextMode = RadialWheelSourceMode.nextEnabledMode(
            after: viewModel.activeSourceMode,
            dynamicConfig: snapshot.config
        )
        if nextMode == .downloads {
            isPinnedOpenForDownloads = true
        }
        viewModel.activeSourceMode = nextMode
        reloadEntries(for: nextMode)
        viewModel.selectedIndex = nil
        updateSelectionFromMouseLocation(NSEvent.mouseLocation)
        performHapticFeedback()
        announceAccessibility(nextMode.title)
        onWheelModeChanged?(nextMode)
    }

    private func closeOverlayOnly(restorePreviousApp: Bool) {
        removeEventMonitors()
        isOpen = false
        isPinnedOpenForDownloads = false
        pendingDownloadMouseDownPoint = nil
        pendingDownloadSliceIndex = nil
        isFileDragInProgress = false
        onOpenStateChanged?(false)
        viewModel.selectedIndex = nil
        panel?.alphaValue = 1.0
        panel?.orderOut(nil)

        let prevApp = previousFrontmostApp
        let shouldRestore = restorePreviousApp && didActivateAppForWheel
        previousFrontmostApp = nil
        previousFrontmostWindowID = nil
        didActivateAppForWheel = false

        if shouldRestore,
           let prevApp,
           !prevApp.isTerminated,
           prevApp.processIdentifier != ProcessInfo.processInfo.processIdentifier {
            prevApp.activate(options: [])
        }
    }

    private func ensurePanel(size: CGSize) -> RadialOverlayPanel {
        if let existing = panel {
            return existing
        }
        let created = RadialOverlayPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        created.isFloatingPanel = true
        created.level = .statusBar
        created.isOpaque = false
        created.backgroundColor = .clear
        created.hasShadow = false
        created.hidesOnDeactivate = false
        created.collectionBehavior = [
            .canJoinAllSpaces,
            .transient,
            .ignoresCycle,
            .fullScreenAuxiliary
        ]

        let hosting = NSHostingView(rootView: RadialWheelView(viewModel: viewModel))
        hosting.translatesAutoresizingMaskIntoConstraints = false
        created.contentView = hosting
        self.panel = created
        return created
    }

    private func installEventMonitors() {
        removeEventMonitors()

        let pointerMask: NSEvent.EventTypeMask = [
            .mouseMoved,
            .leftMouseDragged,
            .rightMouseDragged,
            .otherMouseDragged,
            .leftMouseDown,
            .leftMouseUp,
            .rightMouseDown
        ]

        globalEventMonitor = NSEvent.addGlobalMonitorForEvents(matching: pointerMask) { [weak self] event in
            MainActor.assumeIsolated {
                _ = self?.handlePointerEvent(event: event, isLocal: false)
            }
        }

        localEventMonitor = NSEvent.addLocalMonitorForEvents(
            matching: pointerMask.union([.keyDown])
        ) { [weak self] event in
            guard let self, self.isOpen else { return event }
            if event.type == .keyDown {
                return self.handleKeyDown(event) ? nil : event
            }
            let consumed = self.handlePointerEvent(event: event, isLocal: true)
            return consumed ? nil : event
        }

        lastTrackedCursorLocation = NSEvent.mouseLocation
        let timer = Timer(timeInterval: 1.0 / 20.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.isOpen, !self.isFileDragInProgress else { return }
                let loc = NSEvent.mouseLocation
                if loc != self.lastTrackedCursorLocation {
                    self.updateSelectionFromMouseLocation(loc)
                }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        cursorTrackingTimer = timer
    }

    private func removeEventMonitors() {
        cursorTrackingTimer?.invalidate()
        cursorTrackingTimer = nil
        if let globalEventMonitor {
            NSEvent.removeMonitor(globalEventMonitor)
            self.globalEventMonitor = nil
        }
        if let localEventMonitor {
            NSEvent.removeMonitor(localEventMonitor)
            self.localEventMonitor = nil
        }
    }

    @discardableResult
    private func handlePointerEvent(event: NSEvent, isLocal: Bool) -> Bool {
        guard isOpen, !isFileDragInProgress else { return false }
        let loc = NSEvent.mouseLocation

        switch event.type {
        case .mouseMoved, .rightMouseDragged, .otherMouseDragged:
            updateSelectionFromMouseLocation(loc)
            return false

        case .leftMouseDragged:
            if viewModel.activeSourceMode == .downloads,
               isLocal,
               let startPt = pendingDownloadMouseDownPoint,
               let sliceIdx = pendingDownloadSliceIndex,
               hypot(loc.x - startPt.x, loc.y - startPt.y) >= 5.0 {
                pendingDownloadMouseDownPoint = nil
                pendingDownloadSliceIndex = nil
                startDownloadFileDragSession(sliceIndex: sliceIdx, event: event)
                return true
            }
            updateSelectionFromMouseLocation(loc)
            return false

        case .rightMouseDown:
            cancelAndClose()
            return false

        case .leftMouseDown:
            updateSelectionFromMouseLocation(loc)
            if isMouseInsideBottomPill(loc) {
                return false
            }
            if let idx = viewModel.selectedIndex {
                if viewModel.activeSourceMode == .downloads {
                    // Downloads modunda sürükle-bırak veya ⌥+Tık yapılabilmesi için mouseUp/mouseDragged beklenir.
                    pendingDownloadMouseDownPoint = loc
                    pendingDownloadSliceIndex = idx
                    return isLocal
                } else {
                    commitAndClose(respectKeepVisible: true)
                    return isLocal
                }
            } else {
                cancelAndClose()
                return false
            }

        case .leftMouseUp:
            if viewModel.activeSourceMode == .downloads,
               pendingDownloadSliceIndex != nil {
                pendingDownloadMouseDownPoint = nil
                pendingDownloadSliceIndex = nil
                let optHeld = event.modifierFlags.contains(.option)
                commitAndClose(respectKeepVisible: false, optionModifierHeld: optHeld)
                return isLocal
            }
            return false

        default:
            return false
        }
    }

    private func isMouseInsideBottomPill(_ loc: CGPoint) -> Bool {
        guard let panelFrame = panel?.frame else { return false }
        let bottomPillRect = CGRect(
            x: panelFrame.minX + 20,
            y: panelFrame.minY,
            width: max(0, panelFrame.width - 40),
            height: 36
        )
        return NSMouseInRect(loc, bottomPillRect, false)
    }

    // MARK: - NSDraggingSource (Son İndirilenler Diliminden Sürükle-Bırak)

    private func startDownloadFileDragSession(sliceIndex: Int, event: NSEvent) {
        guard sliceIndex >= 0,
              sliceIndex < viewModel.entries.count,
              let fileURL = viewModel.entries[sliceIndex].resolvedURL,
              let activePanel = panel,
              let contentView = activePanel.contentView else {
            return
        }

        let entry = viewModel.entries[sliceIndex]
        let dragItem = NSDraggingItem(pasteboardWriter: fileURL as NSURL)
        let iconSize = CGFloat(viewModel.config.iconSize)
        let icon = viewModel.icons[entry.id] ?? NSWorkspace.shared.icon(forFile: fileURL.path)
        let dragImage = (icon.copy() as? NSImage) ?? icon
        dragImage.size = NSSize(width: iconSize, height: iconSize)

        let pointInWindow = event.locationInWindow
        let pointInView = contentView.convert(pointInWindow, from: nil)
        let dragFrame = NSRect(
            x: pointInView.x - (iconSize / 2.0),
            y: pointInView.y - (iconSize / 2.0),
            width: iconSize,
            height: iconSize
        )
        dragItem.setDraggingFrame(dragFrame, contents: dragImage)

        isFileDragInProgress = true
        performHapticFeedback()
        // Sürükleme sırasında alttaki tarayıcı/uygulamanın bırakma hedefini kapatmamak için halkayı şeffaflaştır.
        activePanel.alphaValue = 0.0

        _ = contentView.beginDraggingSession(with: [dragItem], event: event, source: self)
    }

    nonisolated public func draggingSession(
        _ session: NSDraggingSession,
        sourceOperationMaskFor context: NSDraggingContext
    ) -> NSDragOperation {
        context == .outsideApplication ? [.copy, .link, .generic] : [.copy]
    }

    nonisolated public func draggingSession(
        _ session: NSDraggingSession,
        endedAt screenPoint: NSPoint,
        operation: NSDragOperation
    ) {
        Task { @MainActor [weak self] in
            self?.closeOverlayOnly(restorePreviousApp: false)
        }
    }

    // MARK: - İmleç Dilim Seçimi & Haptic

    private func updateSelectionFromMouseLocation(_ screenPoint: CGPoint) {
        lastTrackedCursorLocation = screenPoint
        let count = viewModel.entries.count
        guard count > 0 else {
            if viewModel.selectedIndex != nil {
                viewModel.selectedIndex = nil
            }
            return
        }

        let dx = Double(screenPoint.x - wheelCenterScreen.x)
        let dy = Double(wheelCenterScreen.y - screenPoint.y)

        let idx = RadialWheelMath.sliceIndex(
            dx: dx,
            dy: dy,
            itemCount: count,
            innerDeadZoneRadius: cachedInnerDeadZone,
            outerMaxRadius: cachedOuterMax
        )
        if viewModel.selectedIndex != idx {
            viewModel.selectedIndex = idx
            if idx != nil {
                performHapticFeedback()
                announceSelectedEntryIfAvailable()
            }
        }
    }

    private func performHapticFeedback() {
        Self.performHaptic(
            intensity: viewModel.config.hapticIntensity,
            enabled: viewModel.config.enableHapticFeedback
        )
    }

    /// Force Touch trackpad üzerinde seçilen yoğunluk seviyesine göre tıklama titreşimi üretir.
    public static func performHaptic(intensity: Double, enabled: Bool) {
        let step = RadialHapticStep.resolve(intensity: intensity, enabled: enabled)
        let performer = NSHapticFeedbackManager.defaultPerformer
        switch step {
        case .none:
            return
        case .light:
            performer.perform(.alignment, performanceTime: .now)
        case .medium:
            performer.perform(.generic, performanceTime: .now)
        case .strong:
            performer.perform(.levelChange, performanceTime: .now)
        case .maximum:
            performer.perform(.levelChange, performanceTime: .now)
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(22))
                NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
            }
        }
    }

    /// Tekerlek açıkken klavye gezinmesi: Esc, Return/Space, Tab, Ok Tuşları, ⌘H ve A–Z baş harf seçimi.
    private func handleKeyDown(_ event: NSEvent) -> Bool {
        let code = Int(event.keyCode)
        let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])

        switch code {
        case kVK_Escape:
            cancelAndClose()
            return true

        case kVK_Return, kVK_ANSI_KeypadEnter, kVK_Space:
            commitAndClose(respectKeepVisible: true, optionModifierHeld: flags.contains(.option))
            return true

        case kVK_Tab:
            toggleSourceMode()
            return true

        case kVK_RightArrow, kVK_DownArrow:
            guard viewModel.config.allowKeyboardSelection else { return false }
            viewModel.selectedIndex = RadialWheelMath.steppedIndex(
                current: viewModel.selectedIndex,
                delta: 1,
                count: viewModel.entries.count
            )
            performHapticFeedback()
            announceSelectedEntryIfAvailable()
            return true

        case kVK_LeftArrow, kVK_UpArrow:
            guard viewModel.config.allowKeyboardSelection else { return false }
            viewModel.selectedIndex = RadialWheelMath.steppedIndex(
                current: viewModel.selectedIndex,
                delta: -1,
                count: viewModel.entries.count
            )
            performHapticFeedback()
            announceSelectedEntryIfAvailable()
            return true

        default:
            break
        }

        if flags.contains(.command),
           code == kVK_ANSI_H,
           viewModel.activeSourceMode == .customItems || viewModel.activeSourceMode == .runningApps,
           let idx = viewModel.selectedIndex,
           idx >= 0,
           idx < viewModel.entries.count {
            let entry = viewModel.entries[idx]
            AppLauncherService.toggleHide(for: entry)
            reloadEntries(for: viewModel.activeSourceMode)
            return true
        }

        if viewModel.config.allowKeyboardSelection,
           (flags.isEmpty || flags == [.shift]),
           let chars = event.charactersIgnoringModifiers,
           !chars.isEmpty {
            let names = viewModel.entries.map(\.item.displayName)
            if let matchIdx = RadialWheelMath.matchingIndex(
                forCharacter: String(chars.prefix(1)),
                in: names,
                after: viewModel.selectedIndex
            ) {
                viewModel.selectedIndex = matchIdx
                performHapticFeedback()
                announceSelectedEntryIfAvailable()
                return true
            }
        }

        return false
    }
}
