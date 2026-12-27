import AppKit
import SideClickCore

/// Passive global & local drag-to-snap monitor driven by live WindowServer bounds.
/// Detects genuine window moves on every macOS app (including Electron/Chromium custom titlebars
/// like Antigravity and VS Code) without hardcoded titlebar height assumptions.
/// Yields cleanly to Preview > Gestures & Snap's Modifier+Drag controller when active.
@MainActor
public final class DragSnapMonitor {
    private var globalDownMonitor: Any?
    private var globalDragMonitor: Any?
    private var globalUpMonitor: Any?
    private var localDownMonitor: Any?
    private var localDragMonitor: Any?
    private var localUpMonitor: Any?
    private var isRunning: Bool = false

    private var dragWindowID: CGWindowID?
    private var dragPID: pid_t = 0
    private var initialServerBoundsQuartz: CGRect = .zero
    private var resolvedWindow: WMWindowRef?
    private var resolveAttempts: Int = 0
    private var isWindowMoving: Bool = false
    private var isGestureResizing: Bool = false
    private var didUnsnapRestore: Bool = false
    private var currentMatch: SnapEdgeMatch?
    private var currentTargetRect: CGRect?

    private var configProvider: () -> WindowManagerConfig
    private var accentColorProvider: () -> NSColor
    private var isExternalDragActive: () -> Bool
    private var isAppIgnored: (String?) -> Bool
    private var todoReservedWidthProvider: (CGRect) -> CGFloat?
    private var history: WindowHistoryStore
    private var footprint: FootprintPreviewController
    private var onCommitSnap: (WMWindowRef, WindowManagerAction, CGRect, CGRect) -> Void

    public init(
        configProvider: @escaping () -> WindowManagerConfig,
        accentColorProvider: @escaping () -> NSColor,
        isExternalDragActive: @escaping () -> Bool,
        isAppIgnored: @escaping (String?) -> Bool,
        todoReservedWidthProvider: @escaping (CGRect) -> CGFloat?,
        history: WindowHistoryStore,
        footprint: FootprintPreviewController,
        onCommitSnap: @escaping (WMWindowRef, WindowManagerAction, CGRect, CGRect) -> Void
    ) {
        self.configProvider = configProvider
        self.accentColorProvider = accentColorProvider
        self.isExternalDragActive = isExternalDragActive
        self.isAppIgnored = isAppIgnored
        self.todoReservedWidthProvider = todoReservedWidthProvider
        self.history = history
        self.footprint = footprint
        self.onCommitSnap = onCommitSnap
    }

    deinit {
        MainActor.assumeIsolated {
            stop()
        }
    }

    public func sync(shouldRun: Bool) {
        if shouldRun {
            if !isRunning { start() }
        } else if isRunning {
            stop()
        }
    }

    public func stop() {
        isRunning = false
        if let m = globalDownMonitor { NSEvent.removeMonitor(m); globalDownMonitor = nil }
        if let m = globalDragMonitor { NSEvent.removeMonitor(m); globalDragMonitor = nil }
        if let m = globalUpMonitor { NSEvent.removeMonitor(m); globalUpMonitor = nil }
        if let m = localDownMonitor { NSEvent.removeMonitor(m); localDownMonitor = nil }
        if let m = localDragMonitor { NSEvent.removeMonitor(m); localDragMonitor = nil }
        if let m = localUpMonitor { NSEvent.removeMonitor(m); localUpMonitor = nil }
        resetDrag()
    }

    private func start() {
        isRunning = true
        globalDownMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown]) { [weak self] _ in
            let pt = NSEvent.mouseLocation
            Task { @MainActor [weak self] in self?.handleDown(at: pt) }
        }
        globalDragMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDragged]) { [weak self] _ in
            let pt = NSEvent.mouseLocation
            Task { @MainActor [weak self] in self?.handleDrag(at: pt) }
        }
        globalUpMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseUp]) { [weak self] _ in
            let pt = NSEvent.mouseLocation
            Task { @MainActor [weak self] in self?.handleUp(at: pt) }
        }
        localDownMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown]) { [weak self] event in
            let pt = NSEvent.mouseLocation
            self?.handleDown(at: pt)
            return event
        }
        localDragMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDragged]) { [weak self] event in
            let pt = NSEvent.mouseLocation
            self?.handleDrag(at: pt)
            return event
        }
        localUpMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseUp]) { [weak self] event in
            let pt = NSEvent.mouseLocation
            self?.handleUp(at: pt)
            return event
        }
    }

    private func handleDown(at cursor: CGPoint) {
        resetDrag()
        guard !isExternalDragActive() else { return }
        let cfg = configProvider()
        guard cfg.isEnabled, cfg.dragSnapEnabled else { return }
        guard let hit = WindowAXBridge.serverWindowUnderCursor(appKitPoint: cursor, includeSelf: true) else { return }

        if cfg.ignoreDragSnapForIgnoredApps,
           let bid = NSRunningApplication(processIdentifier: hit.pid)?.bundleIdentifier,
           isAppIgnored(bid) {
            return
        }

        dragWindowID = hit.windowID
        dragPID = hit.pid
        initialServerBoundsQuartz = hit.boundsQuartz
        isWindowMoving = false
        isGestureResizing = false
        didUnsnapRestore = false
        resolvedWindow = nil
        resolveAttempts = 0
    }

    private func handleDrag(at cursor: CGPoint) {
        guard let wid = dragWindowID, !isGestureResizing else { return }
        if isExternalDragActive() {
            resetDrag()
            return
        }
        let cfg = configProvider()
        guard cfg.isEnabled, cfg.dragSnapEnabled else {
            resetDrag()
            return
        }

        guard let liveBounds = WindowAXBridge.serverWindowBoundsQuartz(windowID: wid) else {
            return
        }

        if !isWindowMoving {
            let state = WindowDragMovementDetector.classify(
                initialFrame: initialServerBoundsQuartz,
                currentFrame: liveBounds
            )
            switch state {
            case .stationary:
                return
            case .resizing:
                isGestureResizing = true
                history.clearWindow(wid)
                clearPreview()
                return
            case .moving:
                isWindowMoving = true
            }
        }

        // Lazily resolve AXUIElement while moving (allows Electron/Chromium apps to settle on activation)
        if resolvedWindow == nil && resolveAttempts < 6 {
            resolveAttempts += 1
            resolvedWindow = WindowAXBridge.resolveWindowRef(pid: dragPID, windowID: wid, fallbackFrameQuartz: liveBounds)
        }

        // Unsnap-restore when user drags a previously snapped window away
        if cfg.unsnapRestore,
           !didUnsnapRestore,
           let win = resolvedWindow,
           let rec = history.record(for: wid),
           let restore = rec.restoreFrame,
           let lastAct = rec.lastAction,
           (lastAct.isRepeatablePlacement || cfg.unsnapRestoreFromSizeChange) {
            didUnsnapRestore = true
            let restored = CGRect(
                x: cursor.x - restore.width * 0.5,
                y: cursor.y - restore.height + 16,
                width: restore.width,
                height: restore.height
            )
            _ = WindowAXBridge.setFrameAppKit(restored, on: win)
            history.setRestoreFrame(nil, for: wid)
        }

        updatePreview(at: cursor, windowID: wid, bundleID: resolvedWindow?.bundleIdentifier, config: cfg)
    }

    private func handleUp(at cursor: CGPoint) {
        defer { resetDrag() }
        guard let wid = dragWindowID, !isGestureResizing else { return }
        if isExternalDragActive() { return }
        let cfg = configProvider()
        guard cfg.isEnabled, cfg.dragSnapEnabled else { return }

        // Support fast flicks where WindowServer moved before a coalesced drag event fired.
        if !isWindowMoving, let liveBounds = WindowAXBridge.serverWindowBoundsQuartz(windowID: wid) {
            let state = WindowDragMovementDetector.classify(
                initialFrame: initialServerBoundsQuartz,
                currentFrame: liveBounds
            )
            if state == .moving {
                isWindowMoving = true
            }
        }
        guard isWindowMoving else { return }

        // Re-resolve snap zone at release point
        if let screen = WindowAXBridge.screen(atCursor: cursor),
           let match = SnapEdgeDetector.resolveAction(
               cursor: cursor,
               in: screen.visibleFrame,
               screenFrame: screen.frame,
               config: cfg,
               priorAction: currentMatch?.action
           ) {
            let liveBounds = WindowAXBridge.serverWindowBoundsQuartz(windowID: wid) ?? initialServerBoundsQuartz
            var targetWin = resolvedWindow
                ?? WindowAXBridge.resolveWindowRef(pid: dragPID, windowID: wid, fallbackFrameQuartz: liveBounds)
            if targetWin == nil, let focused = WindowAXBridge.focusedWindow(), focused.pid == dragPID {
                targetWin = focused
            }
            guard let win = targetWin else { return }
            if let finalTarget = computeTarget(for: match.action, in: screen, windowID: wid, bundleID: win.bundleIdentifier, config: cfg) {
                onCommitSnap(win, match.action, finalTarget, screen.visibleFrame)
                return
            }
        }

        // Fallback to last previewed snap if cursor remained inside that edge zone
        if let match = currentMatch, let target = currentTargetRect, let screen = WindowAXBridge.screen(containing: target) {
            let liveBounds = WindowAXBridge.serverWindowBoundsQuartz(windowID: wid) ?? initialServerBoundsQuartz
            if let win = resolvedWindow ?? WindowAXBridge.resolveWindowRef(pid: dragPID, windowID: wid, fallbackFrameQuartz: liveBounds) {
                onCommitSnap(win, match.action, target, screen.visibleFrame)
            }
        }
    }

    private func updatePreview(at cursor: CGPoint, windowID: CGWindowID, bundleID: String?, config cfg: WindowManagerConfig) {
        guard let screen = WindowAXBridge.screen(atCursor: cursor),
              let match = SnapEdgeDetector.resolveAction(
                  cursor: cursor,
                  in: screen.visibleFrame,
                  screenFrame: screen.frame,
                  config: cfg,
                  priorAction: currentMatch?.action
              ),
              let target = computeTarget(for: match.action, in: screen, windowID: windowID, bundleID: bundleID, config: cfg) else {
            clearPreview()
            return
        }

        if match != currentMatch || currentTargetRect != target {
            if cfg.hapticFeedbackOnSnap, match != currentMatch {
                NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
            }
            currentMatch = match
            currentTargetRect = target
            footprint.show(rect: target, config: cfg, accentColor: accentColorProvider())
        }
    }

    private func computeTarget(
        for action: WindowManagerAction,
        in screen: NSScreen,
        windowID: CGWindowID,
        bundleID: String?,
        config cfg: WindowManagerConfig
    ) -> CGRect? {
        let todoW = todoReservedWidthProvider(screen.visibleFrame)
        let ctx = WindowPlacementContext(
            currentFrame: screen.visibleFrame,
            visibleFrame: screen.visibleFrame,
            isPortraitDisplay: screen.frame.height > screen.frame.width,
            isStageManagerEnabled: WindowAXBridge.isStageManagerEnabled(),
            stageManagerSide: WindowAXBridge.stageManagerSide(),
            isTodoWindow: bundleID != nil && bundleID == cfg.todoAppBundleID
        )
        guard var target = WindowGeometryEngine.calculate(
            action: action,
            context: ctx,
            config: cfg,
            todoReservedWidth: todoW,
            applyRepeatCycle: false
        )?.targetFrame else {
            return nil
        }

        if cfg.fitBesideSnappedWindows,
           let anchor = history.lastSnappedAnchor,
           anchor.windowID != windowID,
           action.isHalfAction {
            let eff = WindowGeometryEngine.effectiveVisibleFrame(
                for: screen.visibleFrame,
                config: cfg,
                isStageManagerEnabled: ctx.isStageManagerEnabled,
                stageManagerSide: ctx.stageManagerSide,
                isTodoWindow: ctx.isTodoWindow,
                todoReservedWidth: todoW
            )
            if WindowGeometryEngine.framesApproximatelyEqual(anchor.bounds, eff, tolerance: 2),
               let fit = SnappedWindowFitEngine.fit(
                   action: action,
                   anchorAction: anchor.action,
                   anchorFrame: anchor.frame,
                   bounds: eff,
                   gap: CGFloat(cfg.gapSizePx)
               ) {
                target = fit
            }
        }
        return target
    }

    private func clearPreview() {
        if currentMatch != nil || currentTargetRect != nil {
            currentMatch = nil
            currentTargetRect = nil
            footprint.hide(animated: true)
        }
    }

    private func resetDrag() {
        dragWindowID = nil
        dragPID = 0
        resolvedWindow = nil
        resolveAttempts = 0
        isWindowMoving = false
        isGestureResizing = false
        didUnsnapRestore = false
        currentMatch = nil
        currentTargetRect = nil
        footprint.hide(animated: true)
    }
}
