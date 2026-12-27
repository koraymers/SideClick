import AppKit
import SideClickCore
import SwiftUI

/// Single persistent non-activating NSPanel controller for Dock hover popovers
/// (Window Cards, Compact List, Folder Pop, Media Controls + Lyrics, Calendar Agenda).
/// Implements `140ms` enter, `160ms` adjacent-icon glide morph, `120ms` exit fade,
/// and safe-corridor triangle hover tracking with `dismissDelayMs` buffer.
@MainActor
public final class DockPreviewPanelController {
    private var panel: NSPanel?
    private var hostingView: NSHostingView<AnyView>?
    private var hoverPeekPanel: NSPanel?
    private var hoverPeekImageView: NSImageView?

    private var transitionGeneration: UInt64 = 0
    private var activeAnchorRect: CGRect = .zero
    private var activeDockEdge: DockEdge = .bottom
    private var activeCursorOrigin: CGPoint = .zero
    private var activeDismissDelayMs: Int = 220
    private var activeWindowBufferPx: Int = -10
    private var activeFadeOutDurationMs: Int = 400
    private var activePreventReappearDuringFadeOut: Bool = false
    private(set) var isFadingOut: Bool = false
    private var dismissOnAnyClickActive: Bool = false

    private var corridorTimer: Timer?
    private var pendingDismissTask: Task<Void, Never>?
    private var isContextMenuOpen: Bool = false
    private var globalClickDismissMonitor: Any?
    private var localClickDismissMonitor: Any?
    nonisolated(unsafe) private var menuBeginObserver: NSObjectProtocol?
    nonisolated(unsafe) private var menuEndObserver: NSObjectProtocol?

    public var isVisible: Bool {
        panel?.isVisible == true
    }

    public var panelFrame: CGRect? {
        panel?.isVisible == true ? panel?.frame : nil
    }

    public var onDismissed: (() -> Void)?

    public init() {
        menuBeginObserver = NotificationCenter.default.addObserver(
            forName: NSMenu.didBeginTrackingNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isVisible else { return }
                self.setContextMenuOpen(true)
            }
        }
        menuEndObserver = NotificationCenter.default.addObserver(
            forName: NSMenu.didEndTrackingNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.setContextMenuOpen(false)
            }
        }
    }

    deinit {
        if let menuBeginObserver { NotificationCenter.default.removeObserver(menuBeginObserver) }
        if let menuEndObserver { NotificationCenter.default.removeObserver(menuEndObserver) }
        MainActor.assumeIsolated {
            corridorTimer?.invalidate()
            corridorTimer = nil
            removeClickDismissMonitors()
        }
    }

    public func setContextMenuOpen(_ open: Bool) {
        isContextMenuOpen = open
        if open {
            pendingDismissTask?.cancel()
            pendingDismissTask = nil
        }
    }

    public func show(
        content: AnyView,
        anchorRect: CGRect,
        dockEdge: DockEdge,
        dismissDelayMs: Int,
        windowBufferPx: Int = -10,
        fadeOutDurationMs: Int = 400,
        preventReappearDuringFadeOut: Bool = false,
        dismissOnAnyClick: Bool = false,
        cursorOrigin: CGPoint? = nil
    ) {
        if preventReappearDuringFadeOut && isFadingOut {
            return
        }
        transitionGeneration &+= 1
        let gen = transitionGeneration
        pendingDismissTask?.cancel()
        pendingDismissTask = nil
        removeClickDismissMonitors()
        isFadingOut = false
        dismissOnAnyClickActive = dismissOnAnyClick

        activeAnchorRect = anchorRect
        activeDockEdge = dockEdge
        activeCursorOrigin = cursorOrigin ?? NSEvent.mouseLocation
        activeDismissDelayMs = dismissDelayMs
        activeWindowBufferPx = windowBufferPx
        activeFadeOutDurationMs = fadeOutDurationMs
        activePreventReappearDuringFadeOut = preventReappearDuringFadeOut

        guard let screen = NSScreen.screens.first(where: { $0.frame.intersects(anchorRect) })
            ?? NSScreen.main ?? NSScreen.screens.first else {
            return
        }

        let targetPanel = ensurePanel()
        let wasVisible = targetPanel.isVisible
        let hosting = ensureHosting(in: targetPanel, rootView: content)
        hosting.rootView = content
        hosting.layoutSubtreeIfNeeded()

        let fitted = hosting.fittingSize
        let size = CGSize(
            width: min(max(fitted.width, 180), screen.visibleFrame.width - 24),
            height: min(max(fitted.height, 84), screen.visibleFrame.height - 24)
        )
        let finalFrame = DockPreviewGeometryEngine.popoverFrame(
            anchorRect: anchorRect,
            popoverSize: size,
            dockEdge: dockEdge,
            visibleScreenFrame: screen.visibleFrame,
            gap: CGFloat(windowBufferPx)
        )

        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion

        if wasVisible {
            if reduceMotion {
                targetPanel.setFrame(finalFrame, display: true)
                targetPanel.alphaValue = 1.0
            } else {
                NSAnimationContext.runAnimationGroup { ctx in
                    ctx.duration = SideClickTokens.Motion.dockPopoverMorphDuration
                    ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.22, 1.0, 0.36, 1.0)
                    targetPanel.animator().setFrame(finalFrame, display: true)
                    targetPanel.animator().alphaValue = 1.0
                }
            }
        } else if reduceMotion {
            targetPanel.setFrame(finalFrame, display: true)
            targetPanel.alphaValue = 1.0
            targetPanel.orderFrontRegardless()
        } else {
            let startFrame: CGRect
            switch dockEdge {
            case .bottom:
                startFrame = finalFrame.offsetBy(dx: 0, dy: -7)
            case .left:
                startFrame = finalFrame.offsetBy(dx: -7, dy: 0)
            case .right:
                startFrame = finalFrame.offsetBy(dx: 7, dy: 0)
            }
            targetPanel.setFrame(startFrame, display: true)
            targetPanel.alphaValue = 0.0
            targetPanel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.175
                ctx.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                targetPanel.animator().setFrame(finalFrame, display: true)
                targetPanel.animator().alphaValue = 1.0
            }
        }

        if dismissOnAnyClick {
            stopCorridorTimer()
            DispatchQueue.main.async { [weak self] in
                guard let self, self.transitionGeneration == gen, self.isVisible else { return }
                self.installClickDismissMonitors()
            }
        } else {
            startCorridorTimerIfNeeded()
        }
    }

    public func updateContentOnly(_ content: AnyView) {
        guard let panel, panel.isVisible, let hostingView else { return }
        guard let screen = NSScreen.screens.first(where: { $0.frame.intersects(activeAnchorRect) })
            ?? NSScreen.main ?? NSScreen.screens.first else {
            return
        }
        hostingView.rootView = content
        hostingView.layoutSubtreeIfNeeded()
        let fitted = hostingView.fittingSize
        let size = CGSize(
            width: min(max(fitted.width, 180), screen.visibleFrame.width - 24),
            height: min(max(fitted.height, 84), screen.visibleFrame.height - 24)
        )
        let finalFrame = DockPreviewGeometryEngine.popoverFrame(
            anchorRect: activeAnchorRect,
            popoverSize: size,
            dockEdge: activeDockEdge,
            visibleScreenFrame: screen.visibleFrame,
            gap: CGFloat(activeWindowBufferPx)
        )
        panel.setFrame(finalFrame, display: true)
    }

    public func showHoverPeek(image: CGImage?, targetBounds: CGRect) {
        guard let image, targetBounds.width >= 40, targetBounds.height >= 40 else {
            hideHoverPeek()
            return
        }
        let peek = ensureHoverPeekPanel()
        let imgView: NSImageView
        if let existing = hoverPeekImageView {
            imgView = existing
        } else {
            let created = NSImageView(frame: NSRect(origin: .zero, size: targetBounds.size))
            created.imageScaling = .scaleProportionallyUpOrDown
            created.wantsLayer = true
            created.layer?.cornerRadius = 10
            created.layer?.masksToBounds = true
            hoverPeekImageView = created
            peek.contentView = created
            imgView = created
        }
        imgView.frame = NSRect(origin: .zero, size: targetBounds.size)
        imgView.image = NSImage(cgImage: image, size: targetBounds.size)
        peek.setFrame(targetBounds, display: true)
        if let panel, panel.isVisible {
            peek.order(.below, relativeTo: panel.windowNumber)
        } else {
            peek.orderFrontRegardless()
        }
    }

    public func hideHoverPeek() {
        hoverPeekPanel?.orderOut(nil)
    }

    public func dismiss(animated: Bool) {
        stopCorridorTimer()
        removeClickDismissMonitors()
        dismissOnAnyClickActive = false
        pendingDismissTask?.cancel()
        pendingDismissTask = nil
        isContextMenuOpen = false
        hideHoverPeek()

        guard let targetPanel = panel, targetPanel.isVisible else { return }
        transitionGeneration &+= 1
        let gen = transitionGeneration

        if !animated || activeFadeOutDurationMs <= 0 || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            isFadingOut = false
            targetPanel.orderOut(nil)
            targetPanel.alphaValue = 1.0
            onDismissed?()
            return
        }

        isFadingOut = true
        let fadeSeconds = Double(activeFadeOutDurationMs) / 1000.0
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = fadeSeconds
            ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.23, 1.0, 0.32, 1.0)
            targetPanel.animator().alphaValue = 0.0
        }, completionHandler: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, self.transitionGeneration == gen else { return }
                self.isFadingOut = false
                self.panel?.orderOut(nil)
                self.panel?.alphaValue = 1.0
                self.onDismissed?()
            }
        })
    }

    // MARK: Safe-Corridor Triangle Hover Timer (Active ONLY While Visible)

    private func startCorridorTimerIfNeeded() {
        guard corridorTimer == nil else { return }
        corridorTimer = Timer.scheduledTimer(withTimeInterval: 0.06, repeats: true) { [weak self] timer in
            guard let self else {
                timer.invalidate()
                return
            }
            Task { @MainActor [weak self] in
                self?.evaluateCursorCorridor()
            }
        }
    }

    private func stopCorridorTimer() {
        corridorTimer?.invalidate()
        corridorTimer = nil
    }

    private func installClickDismissMonitors() {
        removeClickDismissMonitors()
        globalClickDismissMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isVisible, !self.isContextMenuOpen else { return }
                self.dismiss(animated: true)
            }
        }
        localClickDismissMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .keyDown]) { [weak self] event in
            guard let self, self.isVisible else { return event }
            if event.type == .keyDown {
                if event.keyCode == 53 { // Escape
                    self.dismiss(animated: true)
                    return nil
                }
                return event
            }
            if !self.isContextMenuOpen {
                self.dismiss(animated: true)
            }
            return event
        }
    }

    private func removeClickDismissMonitors() {
        if let globalClickDismissMonitor {
            NSEvent.removeMonitor(globalClickDismissMonitor)
            self.globalClickDismissMonitor = nil
        }
        if let localClickDismissMonitor {
            NSEvent.removeMonitor(localClickDismissMonitor)
            self.localClickDismissMonitor = nil
        }
    }

    private func evaluateCursorCorridor() {
        guard let panel, panel.isVisible else {
            stopCorridorTimer()
            return
        }
        if isContextMenuOpen {
            pendingDismissTask?.cancel()
            pendingDismissTask = nil
            return
        }

        let cursor = NSEvent.mouseLocation
        let inIcon = activeAnchorRect.insetBy(dx: -8, dy: -8).contains(cursor)
        let inPanel = panel.frame.insetBy(dx: -6, dy: -6).contains(cursor)
        let inCorridor = DockPreviewGeometryEngine.isPointInSafeCorridor(
            point: cursor,
            cursorOrigin: activeCursorOrigin,
            popoverFrame: panel.frame,
            dockEdge: activeDockEdge,
            slop: 12
        )

        if inIcon || inPanel || inCorridor {
            pendingDismissTask?.cancel()
            pendingDismissTask = nil
            if inIcon {
                activeCursorOrigin = cursor
            }
            return
        }

        if pendingDismissTask == nil {
            let delay = max(80, activeDismissDelayMs)
            pendingDismissTask = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(delay))
                guard !Task.isCancelled, let self, !self.isContextMenuOpen else { return }
                self.dismiss(animated: true)
            }
        }
    }

    // MARK: Panel Builders

    private func ensurePanel() -> NSPanel {
        if let panel { return panel }
        let created = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 320, height: 180),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        created.isOpaque = false
        created.backgroundColor = .clear
        created.hasShadow = false
        created.hidesOnDeactivate = false
        created.isFloatingPanel = true
        created.becomesKeyOnlyIfNeeded = true
        created.level = .statusBar
        created.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        created.isMovableByWindowBackground = false
        self.panel = created
        return created
    }

    private func ensureHosting(in target: NSPanel, rootView: AnyView) -> NSHostingView<AnyView> {
        if let hostingView { return hostingView }
        let hosting = NSHostingView(rootView: rootView)
        target.contentView = hosting
        self.hostingView = hosting
        return hosting
    }

    private func ensureHoverPeekPanel() -> NSPanel {
        if let hoverPeekPanel { return hoverPeekPanel }
        let created = NSPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        created.isOpaque = false
        created.backgroundColor = .clear
        created.hasShadow = true
        created.ignoresMouseEvents = true
        created.hidesOnDeactivate = false
        created.level = .floating
        created.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        self.hoverPeekPanel = created
        return created
    }
}
