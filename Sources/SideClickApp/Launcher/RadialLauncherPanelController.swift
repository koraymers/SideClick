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
/// fare hareketlerini ve açıkken klavye gezinmesini (A–Z, Oklar, Tab, ⌘H, Return, Esc) yöneten denetleyici.
@MainActor
public final class RadialLauncherPanelController {
    private var panel: RadialOverlayPanel?
    private let viewModel = RadialWheelViewModel()

    private nonisolated(unsafe) var globalEventMonitor: Any?
    private nonisolated(unsafe) var localEventMonitor: Any?
    private nonisolated(unsafe) var cursorTrackingTimer: Timer?

    private var previousFrontmostApp: NSRunningApplication?
    private var wheelCenterScreen: CGPoint = .zero
    private var lastTrackedCursorLocation: CGPoint = .zero
    private var cachedInnerDeadZone: Double = 40.0
    private var cachedOuterMax: Double = 200.0
    private var didActivateAppForWheel: Bool = false

    public private(set) var isOpen: Bool = false
    public var onEntryLaunched: ((RadialResolvedEntry) -> Void)?

    public init() {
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
            previousFrontmostApp = NSWorkspace.shared.frontmostApplication
        }

        let effectiveSource = sourceModeOverride ?? config.sourceMode
        viewModel.config = config
        viewModel.theme = theme
        viewModel.activeSourceMode = effectiveSource
        viewModel.entries = AppLauncherService.resolveEntries(
            for: config,
            sourceModeOverride: effectiveSource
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

        // Eğer yalnızca arka plandayken (Settings penceresi kapalıyken) açılıyorsak paneli key yaparak A–Z/Ok/Esc tuşlarını yakala.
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
            let fadeDuration = config.animationSpeed.durationSeconds
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = fadeDuration
                ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                activePanel.animator().alphaValue = 1.0
            }
        }

        isOpen = true
        recomputeHitTestRadii()
        installEventMonitors()
        if !wasAlreadyOpen {
            performHapticFeedback()
        }
        updateSelectionFromMouseLocation(NSEvent.mouseLocation)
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

    /// Seçili bir öğe varsa başlatır/öne getirir ve tekerleği kapatır; merkez delikteyse iptal eder.
    /// `respectKeepVisible == true` ve kullanıcı ayarı açıksa tekerlek kapanmadan açık kalır.
    public func commitAndClose(respectKeepVisible: Bool = false) {
        guard isOpen else { return }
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

        let keepOpen = respectKeepVisible && viewModel.config.keepMenuVisibleAfterActivation && chosenEntry != nil
        let hideOthers = viewModel.config.hideOtherAppsOnSwitch

        if !keepOpen {
            closeOverlayOnly(restorePreviousApp: chosenEntry == nil)
        }

        if let chosenEntry {
            performHapticFeedback()
            AppLauncherService.activate(chosenEntry, hideAllOtherApps: hideOthers)
            onEntryLaunched?(chosenEntry)

            if keepOpen {
                viewModel.entries = AppLauncherService.resolveEntries(
                    for: viewModel.config,
                    sourceModeOverride: viewModel.activeSourceMode
                )
                viewModel.refreshIcons()
                panel?.orderFrontRegardless()
            }
        }
    }

    /// Hiçbir öğeyi açmadan tekerleği anında iptal eder ve kapatır.
    public func cancelAndClose() {
        guard isOpen else { return }
        closeOverlayOnly(restorePreviousApp: true)
    }

    /// Açık tekerlekte Özel Palet ↔ Çalışan Uygulamalar arasında anlık geçiş yapar (Tab tuşu).
    public func toggleSourceMode() {
        guard isOpen else { return }
        let nextMode: RadialWheelSourceMode = (viewModel.activeSourceMode == .customItems) ? .runningApps : .customItems
        viewModel.activeSourceMode = nextMode
        viewModel.entries = AppLauncherService.resolveEntries(
            for: viewModel.config,
            sourceModeOverride: nextMode
        )
        viewModel.refreshIcons()
        viewModel.selectedIndex = nil
        updateSelectionFromMouseLocation(NSEvent.mouseLocation)
    }

    private func closeOverlayOnly(restorePreviousApp: Bool) {
        removeEventMonitors()
        isOpen = false
        viewModel.selectedIndex = nil
        panel?.orderOut(nil)

        let prevApp = previousFrontmostApp
        let shouldRestore = restorePreviousApp && didActivateAppForWheel
        previousFrontmostApp = nil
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

        // AppKit global event monitörü zaten ana iş parçacığında çalışır;
        // orta/yan fare tuşları basılıyken macOS `.otherMouseDragged` üretir, bu yüzden tüm sürükleme olaylarını dinliyoruz.
        let pointerMask: NSEvent.EventTypeMask = [
            .mouseMoved,
            .leftMouseDragged,
            .rightMouseDragged,
            .otherMouseDragged,
            .leftMouseDown,
            .rightMouseDown
        ]

        globalEventMonitor = NSEvent.addGlobalMonitorForEvents(matching: pointerMask) { [weak self] event in
            MainActor.assumeIsolated {
                self?.handlePointerEvent(type: event.type)
            }
        }

        localEventMonitor = NSEvent.addLocalMonitorForEvents(
            matching: pointerMask.union([.keyDown])
        ) { [weak self] event in
            guard let self, self.isOpen else { return event }
            if event.type == .keyDown {
                return self.handleKeyDown(event) ? nil : event
            }
            self.handlePointerEvent(type: event.type)
            return event
        }

        // Yalnızca tekerlek açıkken çalışan 60 Hz imleç güvenlik takibi:
        // CGEventTap `otherMouseDown` olayını yuttuğunda macOS/sürücü `otherMouseDragged` göndermese dahi seçimi anlık günceller.
        lastTrackedCursorLocation = NSEvent.mouseLocation
        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.isOpen else { return }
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

    private func handlePointerEvent(type: NSEvent.EventType) {
        guard isOpen else { return }
        let loc = NSEvent.mouseLocation

        switch type {
        case .mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged:
            updateSelectionFromMouseLocation(loc)

        case .rightMouseDown:
            cancelAndClose()

        case .leftMouseDown:
            updateSelectionFromMouseLocation(loc)
            if viewModel.selectedIndex != nil {
                commitAndClose(respectKeepVisible: true)
            } else {
                // Merkez deliğe veya tekerlek dışına tıklandıysa (alt mod hapı hariç) iptal et.
                if let panelFrame = panel?.frame {
                    let bottomPillRect = CGRect(
                        x: panelFrame.minX + 20,
                        y: panelFrame.minY,
                        width: max(0, panelFrame.width - 40),
                        height: 36
                    )
                    if NSMouseInRect(loc, bottomPillRect, false) {
                        return
                    }
                }
                cancelAndClose()
            }

        default:
            break
        }
    }

    private func updateSelectionFromMouseLocation(_ screenPoint: CGPoint) {
        lastTrackedCursorLocation = screenPoint
        let count = viewModel.entries.count
        guard count > 0 else {
            if viewModel.selectedIndex != nil {
                viewModel.selectedIndex = nil
            }
            return
        }

        // AppKit (+Y yukarı) -> RadialWheelMath (+Y aşağı) dönüşümü.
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
            commitAndClose(respectKeepVisible: true)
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
            return true

        case kVK_LeftArrow, kVK_UpArrow:
            guard viewModel.config.allowKeyboardSelection else { return false }
            viewModel.selectedIndex = RadialWheelMath.steppedIndex(
                current: viewModel.selectedIndex,
                delta: -1,
                count: viewModel.entries.count
            )
            performHapticFeedback()
            return true

        default:
            break
        }

        // ⌘H ile seçili çalışan uygulamayı hızlıca gizle / geri getir.
        if flags.contains(.command),
           code == kVK_ANSI_H,
           let idx = viewModel.selectedIndex,
           idx >= 0,
           idx < viewModel.entries.count {
            let entry = viewModel.entries[idx]
            AppLauncherService.toggleHide(for: entry)
            viewModel.entries = AppLauncherService.resolveEntries(
                for: viewModel.config,
                sourceModeOverride: viewModel.activeSourceMode
            )
            viewModel.refreshIcons()
            return true
        }

        // A–Z / 0–9 ilk harf zıplaması (yardımcı tuşsuz).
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
                return true
            }
        }

        return false
    }
}
