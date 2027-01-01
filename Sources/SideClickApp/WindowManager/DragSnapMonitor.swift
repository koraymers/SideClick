import AppKit
import SideClickCore

/// Passive global drag-to-snap monitor with unsnap-restore, compound snap areas, haptic feedback,
/// and strict coordination with Preview > Gestures & Snap's Modifier+Drag controller.
@MainActor
public final class DragSnapMonitor {
    nonisolated(unsafe) private var downMonitor: Any?
    nonisolated(unsafe) private var dragMonitor: Any?
    nonisolated(unsafe) private var upMonitor: Any?
    nonisolated(unsafe) private var downLocalMonitor: Any?
    nonisolated(unsafe) private var dragLocalMonitor: Any?
    nonisolated(unsafe) private var upLocalMonitor: Any?
    private var isRunning: Bool = false

    private var activeWindow: WMWindowRef?
    private var startCursor: CGPoint = .zero
    private var hasDraggedEnough: Bool = false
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
        if let downMonitor { NSEvent.removeMonitor(downMonitor) }
        if let dragMonitor { NSEvent.removeMonitor(dragMonitor) }
        if let upMonitor { NSEvent.removeMonitor(upMonitor) }
        if let downLocalMonitor { NSEvent.removeMonitor(downLocalMonitor) }
        if let dragLocalMonitor { NSEvent.removeMonitor(dragLocalMonitor) }
        if let upLocalMonitor { NSEvent.removeMonitor(upLocalMonitor) }
        let fp = footprint
        Task { @MainActor in fp.hide(animated: false) }
    }

    public func sync(shouldRun: Bool) {
        if shouldRun && AXIsProcessTrusted() {
            if !isRunning { start() }
        } else if isRunning {
            stop()
        }
    }

    public func stop() {
        isRunning = false
        if let m = downMonitor { NSEvent.removeMonitor(m); downMonitor = nil }
        if let m = dragMonitor { NSEvent.removeMonitor(m); dragMonitor = nil }
        if let m = upMonitor { NSEvent.removeMonitor(m); upMonitor = nil }
        if let m = downLocalMonitor { NSEvent.removeMonitor(m); downLocalMonitor = nil }
        if let m = dragLocalMonitor { NSEvent.removeMonitor(m); dragLocalMonitor = nil }
        if let m = upLocalMonitor { NSEvent.removeMonitor(m); upLocalMonitor = nil }
        resetDrag()
    }

    private func start() {
        isRunning = true
        downMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown]) { [weak self] _ in
            let pt = NSEvent.mouseLocation
            Task { @MainActor [weak self] in self?.handleDown(at: pt) }
        }
        dragMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDragged]) { [weak self] _ in
            let pt = NSEvent.mouseLocation
            Task { @MainActor [weak self] in self?.handleDrag(at: pt) }
        }
        upMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseUp]) { [weak self] _ in
            Task { @MainActor [weak self] in self?.handleUp() }
        }
        downLocalMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown]) { [weak self] event in
            let pt = NSEvent.mouseLocation
            Task { @MainActor [weak self] in self?.handleDown(at: pt) }
            return event
        }
        dragLocalMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDragged]) { [weak self] event in
            let pt = NSEvent.mouseLocation
            Task { @MainActor [weak self] in self?.handleDrag(at: pt) }
            return event
        }
        upLocalMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseUp]) { [weak self] event in
            Task { @MainActor [weak self] in self?.handleUp() }
            return event
        }
    }

    private func handleDown(at cursor: CGPoint) {
        resetDrag()
        guard !isExternalDragActive() else { return }
        let cfg = configProvider()
        guard cfg.isEnabled, cfg.dragSnapEnabled else { return }
        guard let win = WindowAXBridge.windowUnderCursor(appKitPoint: cursor) else { return }
        if cfg.ignoreDragSnapForIgnoredApps, isAppIgnored(win.bundleIdentifier) {
            return
        }
        // Only activate drag-to-snap when grabbing the upper titlebar strip (avoids text-selection drags)
        guard let titleBar = WindowAXBridge.titleBarFrameAppKit(of: win),
              titleBar.insetBy(dx: -2, dy: -6).contains(cursor) else {
            return
        }
        activeWindow = win
        startCursor = cursor
        hasDraggedEnough = false
        didUnsnapRestore = false
    }

    private func handleDrag(at cursor: CGPoint) {
        guard let win = activeWindow else { return }
        if isExternalDragActive() {
            resetDrag()
            return
        }
        let cfg = configProvider()
        guard cfg.isEnabled, cfg.dragSnapEnabled else {
            resetDrag()
            return
        }
        let dist = hypot(cursor.x - startCursor.x, cursor.y - startCursor.y)
        if !hasDraggedEnough {
            guard dist >= 14 else { return }
            hasDraggedEnough = true
        }

        // Unsnap-restore when user drags a previously snapped window away from its snapped edge
        if cfg.unsnapRestore,
           !didUnsnapRestore,
           let rec = history.record(for: win.windowID),
           let restore = rec.restoreFrame,
           let lastAct = rec.lastAction,
           (lastAct.isRepeatablePlacement || cfg.unsnapRestoreFromSizeChange),
           dist >= 28 {
            didUnsnapRestore = true
            let newOriginX = cursor.x - restore.width * 0.5
            let newOriginY = cursor.y - restore.height + 16
            let restored = CGRect(x: newOriginX, y: newOriginY, width: restore.width, height: restore.height)
            _ = WindowAXBridge.setFrameAppKit(restored, on: win)
            history.setRestoreFrame(nil, for: win.windowID)
        }

        guard let screen = WindowAXBridge.screen(atCursor: cursor) else {
            clearPreview()
            return
        }

        let match = SnapEdgeDetector.resolveAction(
            cursor: cursor,
            in: screen.visibleFrame,
            config: cfg,
            priorAction: currentMatch?.action
        )
        guard let match else {
            clearPreview()
            return
        }

        let todoW = todoReservedWidthProvider(screen.visibleFrame)
        let ctx = WindowPlacementContext(
            currentFrame: win.frameAppKit,
            visibleFrame: screen.visibleFrame,
            isPortraitDisplay: screen.visibleFrame.height > screen.visibleFrame.width,
            isStageManagerEnabled: WindowAXBridge.isStageManagerEnabled(),
            stageManagerSide: WindowAXBridge.stageManagerSide(),
            isTodoWindow: win.bundleIdentifier == cfg.todoAppBundleID
        )
        guard var target = WindowGeometryEngine.calculate(
            action: match.action,
            context: ctx,
            config: cfg,
            todoReservedWidth: todoW,
            applyRepeatCycle: false
        )?.targetFrame else {
            clearPreview()
            return
        }

        // Snapped Window Fit preview beside opposite-edge anchor
        if cfg.fitBesideSnappedWindows,
           let anchor = history.lastSnappedAnchor,
           anchor.windowID != win.windowID,
           match.action.isHalfAction {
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
                   action: match.action,
                   anchorAction: anchor.action,
                   anchorFrame: anchor.frame,
                   bounds: eff,
                   gap: CGFloat(cfg.gapSizePx)
               ) {
                target = fit
            }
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

    private func handleUp() {
        defer { resetDrag() }
        guard let win = activeWindow,
              let match = currentMatch,
              let target = currentTargetRect,
              let screen = WindowAXBridge.screen(containing: target) else {
            return
        }
        onCommitSnap(win, match.action, target, screen.visibleFrame)
    }

    private func clearPreview() {
        if currentMatch != nil || currentTargetRect != nil {
            currentMatch = nil
            currentTargetRect = nil
            footprint.hide(animated: true)
        }
    }

    private func resetDrag() {
        activeWindow = nil
        hasDraggedEnough = false
        didUnsnapRestore = false
        currentMatch = nil
        currentTargetRect = nil
        footprint.hide(animated: true)
    }
}
