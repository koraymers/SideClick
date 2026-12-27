import AppKit
import Combine
import SideClickCore
import SwiftUI

/// Central main-actor runtime orchestrating SideClick's clean-room Window Manager (`Pencere Yöneticisi`).
/// Zero side effects while disabled or paused; coordinates cleanly with Preview's Modifier+Drag controller.
@MainActor
public final class WindowManagerRuntime: ObservableObject {
    @Published public private(set) var lastWarningMessage: String?
    @Published public private(set) var isTodoSidebarActive: Bool = false

    public let history = WindowHistoryStore()
    public let footprint = FootprintPreviewController()
    public let animator = WindowFrameAnimator()
    public let layoutHelper = LayoutHelperController()
    public let todoController = TodoModeController()

    private var dragSnapMonitor: DragSnapMonitor?
    private var stackBadgeController: StackBadgeController?
    private var titleBarController: TitleBarAndGreenButtonController?

    private var configProvider: (() -> WindowManagerConfig)?
    private var isPausedProvider: (() -> Bool)?
    private var isAuthorizedProvider: (() -> Bool)?
    private var accentNSColorProvider: (() -> NSColor)?
    private var accentColorProvider: (() -> Color)?
    private var isExternalDragActiveProvider: (() -> Bool)?
    private var onMinSizeWarning: ((String) -> Void)?
    private var onIgnoreStateChanged: (() -> Void)?

    nonisolated(unsafe) private var sleepObserver: NSObjectProtocol?
    nonisolated(unsafe) private var lockObserver: NSObjectProtocol?
    nonisolated(unsafe) private var activeAppObserver: NSObjectProtocol?
    @Published public private(set) var frontmostBundleID: String?
    @Published public private(set) var frontmostAppName: String?

    public init() {
        sleepObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.screensDidSleepNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.dismissAllOverlays() }
        }
        lockObserver = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.apple.screenIsLocked"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.dismissAllOverlays() }
        }
        activeAppObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            let bid = app?.bundleIdentifier
            let name = app?.localizedName
            Task { @MainActor [weak self] in
                guard let self else { return }
                if bid != Bundle.main.bundleIdentifier {
                    self.frontmostBundleID = bid
                    self.frontmostAppName = name
                }
                self.onIgnoreStateChanged?()
            }
        }
    }

    public func attach(
        configProvider: @escaping () -> WindowManagerConfig,
        isPausedProvider: @escaping () -> Bool,
        isAuthorizedProvider: @escaping () -> Bool,
        accentNSColorProvider: @escaping () -> NSColor,
        accentColorProvider: @escaping () -> Color,
        isExternalDragActive: @escaping () -> Bool,
        onMinSizeWarning: @escaping (String) -> Void,
        onIgnoreStateChanged: @escaping () -> Void
    ) {
        self.configProvider = configProvider
        self.isPausedProvider = isPausedProvider
        self.isAuthorizedProvider = isAuthorizedProvider
        self.accentNSColorProvider = accentNSColorProvider
        self.accentColorProvider = accentColorProvider
        self.isExternalDragActiveProvider = isExternalDragActive
        self.onMinSizeWarning = onMinSizeWarning
        self.onIgnoreStateChanged = onIgnoreStateChanged

        self.dragSnapMonitor = DragSnapMonitor(
            configProvider: configProvider,
            accentColorProvider: accentNSColorProvider,
            isExternalDragActive: isExternalDragActive,
            isAppIgnored: { [weak self] bid in self?.isAppIgnored(bid) ?? false },
            todoReservedWidthProvider: { [weak self] vis in
                guard let self else { return nil }
                return self.todoController.reservedWidth(in: vis, config: configProvider())
            },
            history: history,
            footprint: footprint,
            onCommitSnap: { [weak self] win, action, rect, visFrame in
                self?.commitSnappedFrame(win: win, action: action, rect: rect, visibleFrame: visFrame, fromKeyboard: false)
            }
        )

        self.stackBadgeController = StackBadgeController(configProvider: configProvider)

        self.titleBarController = TitleBarAndGreenButtonController(
            configProvider: configProvider,
            isAppIgnored: { [weak self] bid in self?.isAppIgnored(bid) ?? false },
            onMaximizeOrRestore: { [weak self] win in
                self?.perform(action: .maximize, explicitWindow: win, fromKeyboard: false)
            }
        )

        syncConfiguration()
    }

    public func syncConfiguration() {
        let cfg = configProvider?() ?? WindowManagerConfig()
        let paused = isPausedProvider?() ?? false
        let authorized = isAuthorizedProvider?() ?? AXIsProcessTrusted()
        let active = cfg.isEnabled && !paused && authorized

        dragSnapMonitor?.sync(shouldRun: active && cfg.dragSnapEnabled)
        stackBadgeController?.sync(shouldRun: active && cfg.stackBadgeEnabled)
        titleBarController?.sync(shouldRun: active && (cfg.doubleClickTitleBar || cfg.greenButtonMaximizes))

        if !active {
            dismissAllOverlays()
        }
        if !cfg.todoModeEnabled {
            todoController.reset()
            isTodoSidebarActive = false
        }
    }

    public func dismissAllOverlays() {
        footprint.hide(animated: false)
        layoutHelper.dismiss()
        stackBadgeController?.dismiss()
        animator.cancel()
    }

    public func shutdown() {
        if let sleepObserver { NSWorkspace.shared.notificationCenter.removeObserver(sleepObserver); self.sleepObserver = nil }
        if let lockObserver { DistributedNotificationCenter.default().removeObserver(lockObserver); self.lockObserver = nil }
        if let activeAppObserver { NSWorkspace.shared.notificationCenter.removeObserver(activeAppObserver); self.activeAppObserver = nil }
        dismissAllOverlays()
        dragSnapMonitor?.stop()
        stackBadgeController?.stop()
        titleBarController?.stop()
    }

    public func isAppIgnored(_ bundleID: String?) -> Bool {
        guard let bundleID, !bundleID.isEmpty else { return false }
        let cfg = configProvider?() ?? WindowManagerConfig()
        return cfg.ignoredAppBundleIDs.contains { $0.caseInsensitiveCompare(bundleID) == .orderedSame }
    }

    public func simulateFootprint() {
        let cfg = configProvider?() ?? WindowManagerConfig()
        let color = accentNSColorProvider?() ?? .controlAccentColor
        footprint.showDemoPreview(config: cfg, accentColor: color)
    }

    public func toggleTodoMode() {
        let cfg = configProvider?() ?? WindowManagerConfig()
        todoController.toggle(config: cfg) { [weak self] active in
            self?.isTodoSidebarActive = active
            if active {
                self?.todoController.reflow(config: cfg, animator: self?.animator ?? WindowFrameAnimator())
            }
        }
    }

    public func reflowTodoMode() {
        let cfg = configProvider?() ?? WindowManagerConfig()
        todoController.reflow(config: cfg, animator: animator)
    }

    public func toggleStackBadge() {
        stackBadgeController?.toggleManually()
    }

    // MARK: - Action Execution

    public func perform(
        action: WindowManagerAction,
        useCursorWindow: Bool = false,
        explicitWindow: WMWindowRef? = nil,
        fromKeyboard: Bool = true
    ) {
        let cfg = configProvider?() ?? WindowManagerConfig()
        let authorized = isAuthorizedProvider?() ?? AXIsProcessTrusted()
        guard cfg.isEnabled, !(isPausedProvider?() ?? false), authorized else { return }

        // Multi-window & stack actions
        if handleMultiWindowIfNeeded(action: action, config: cfg) {
            return
        }

        let targetWin: WMWindowRef?
        if let explicitWindow {
            targetWin = explicitWindow
        } else if useCursorWindow && cfg.mouseShortcutsUseWindowUnderCursor {
            targetWin = WindowAXBridge.windowUnderCursor() ?? WindowAXBridge.focusedWindow()
        } else {
            targetWin = WindowAXBridge.focusedWindow()
        }
        guard let win = targetWin, !isAppIgnored(win.bundleIdentifier) else { return }

        let targetScreen: NSScreen?
        if cfg.useCursorScreenDetection {
            targetScreen = WindowAXBridge.screen(atCursor: NSEvent.mouseLocation)
        } else {
            targetScreen = WindowAXBridge.screen(containing: win.frameAppKit)
        }
        guard let screen = targetScreen else { return }

        let rec = history.record(for: win.windowID)
        let todoW = todoController.reservedWidth(in: screen.visibleFrame, config: cfg)
        let ctx = WindowPlacementContext(
            currentFrame: win.frameAppKit,
            visibleFrame: screen.visibleFrame,
            isPortraitDisplay: screen.visibleFrame.height > screen.visibleFrame.width,
            lastAction: rec?.lastAction,
            repeatIndex: rec?.repeatIndex ?? 0,
            restoreFrame: rec?.restoreFrame,
            isStageManagerEnabled: WindowAXBridge.isStageManagerEnabled(),
            stageManagerSide: WindowAXBridge.stageManagerSide(),
            isTodoWindow: win.bundleIdentifier == cfg.todoAppBundleID
        )

        guard let result = WindowGeometryEngine.calculate(
            action: action,
            context: ctx,
            config: cfg,
            todoReservedWidth: todoW
        ) else { return }

        // Display transfers
        if result.requestsNextDisplay || result.requestsPreviousDisplay || result.targetDisplayIndex != nil {
            performDisplayTransfer(win: win, from: screen, result: result, config: cfg)
            return
        }

        if result.shouldRestore {
            animator.animate(window: win, from: win.frameAppKit, to: result.targetFrame, enabled: cfg.animateWindows)
            history.clearWindow(win.windowID)
            return
        }

        history.saveRestoreFrameIfNeeded(win.frameAppKit, for: win.windowID)
        var finalTarget = result.targetFrame

        // Snapped window fit beside opposite edge anchor
        if cfg.fitBesideSnappedWindows,
           action.isHalfAction,
           result.nextRepeatIndex == 0,
           let anchor = history.lastSnappedAnchor,
           anchor.windowID != win.windowID {
            let eff = WindowGeometryEngine.effectiveVisibleFrame(
                for: screen.visibleFrame,
                config: cfg,
                isStageManagerEnabled: ctx.isStageManagerEnabled,
                stageManagerSide: ctx.stageManagerSide,
                isTodoWindow: ctx.isTodoWindow,
                todoReservedWidth: todoW
            )
            if WindowGeometryEngine.framesApproximatelyEqual(anchor.bounds, eff, tolerance: 2),
               let fitted = SnappedWindowFitEngine.fit(
                   action: action,
                   anchorAction: anchor.action,
                   anchorFrame: anchor.frame,
                   bounds: eff,
                   gap: CGFloat(cfg.gapSizePx)
               ) {
                finalTarget = fitted
            }
        }

        // Cooperative corner resize for an adjacent snapped neighbor sharing the seam
        if cfg.cooperativeCornerResize,
           result.nextRepeatIndex > 0,
           let anchor = history.lastSnappedAnchor,
           anchor.windowID != win.windowID {
            let eff = WindowGeometryEngine.effectiveVisibleFrame(
                for: screen.visibleFrame,
                config: cfg,
                isStageManagerEnabled: ctx.isStageManagerEnabled,
                stageManagerSide: ctx.stageManagerSide,
                isTodoWindow: ctx.isTodoWindow,
                todoReservedWidth: todoW
            )
            if let neighborWin = WindowAXBridge.visibleWindows(on: screen).first(where: { $0.windowID == anchor.windowID }),
               let newNeighbor = CooperativeResizeEngine.complementaryFrame(
                   for: neighborWin.frameAppKit,
                   neighborAction: anchor.action,
                   primaryAction: action,
                   primaryNewFrame: finalTarget,
                   bounds: eff,
                   gap: CGFloat(cfg.gapSizePx)
               ) {
                _ = WindowAXBridge.setFrameAppKit(newNeighbor, on: neighborWin)
            }
        }

        commitSnappedFrame(
            win: win,
            action: result.resultingAction,
            rect: finalTarget,
            visibleFrame: screen.visibleFrame,
            repeatIndex: result.nextRepeatIndex,
            fromKeyboard: fromKeyboard
        )
    }

    private func commitSnappedFrame(
        win: WMWindowRef,
        action: WindowManagerAction,
        rect: CGRect,
        visibleFrame: CGRect,
        repeatIndex: Int = 0,
        fromKeyboard: Bool
    ) {
        let cfg = configProvider?() ?? WindowManagerConfig()
        history.saveRestoreFrameIfNeeded(win.frameAppKit, for: win.windowID)
        let todoW = todoController.reservedWidth(in: visibleFrame, config: cfg)
        let eff = WindowGeometryEngine.effectiveVisibleFrame(
            for: visibleFrame,
            config: cfg,
            isStageManagerEnabled: WindowAXBridge.isStageManagerEnabled(),
            stageManagerSide: WindowAXBridge.stageManagerSide(),
            isTodoWindow: win.bundleIdentifier == cfg.todoAppBundleID,
            todoReservedWidth: todoW
        )

        animator.animate(window: win, from: win.frameAppKit, to: rect, enabled: cfg.animateWindows) { [weak self] actual, hitMin in
            guard let self else { return }
            let finalFrame = actual ?? rect
            self.history.updateAfterAction(
                windowID: win.windowID,
                action: action,
                newFrame: finalFrame,
                repeatIndex: repeatIndex,
                bounds: eff
            )
            if hitMin && cfg.showMinimumSizeWarning {
                let msg = WindowManagerStrings.text(.minSizeWarningToast)
                self.lastWarningMessage = msg
                self.onMinSizeWarning?(msg)
            }
        }

        if cfg.layoutHelperEnabled && (!fromKeyboard || cfg.layoutHelperForKeyboard) {
            layoutHelper.present(
                afterSnapping: win.windowID,
                action: action,
                in: visibleFrame,
                config: cfg,
                accentColor: accentColorProvider?() ?? .accentColor,
                todoReservedWidth: todoW
            )
        }
    }

    private func performDisplayTransfer(
        win: WMWindowRef,
        from sourceScreen: NSScreen,
        result: WindowPlacementResult,
        config: WindowManagerConfig
    ) {
        let screens = NSScreen.screens
        guard screens.count > 1,
              let curIdx = screens.firstIndex(of: sourceScreen) else { return }
        let destIdx: Int
        if let explicit = result.targetDisplayIndex {
            guard explicit >= 0, explicit < screens.count else { return }
            destIdx = explicit
        } else if result.requestsNextDisplay {
            destIdx = (curIdx + 1) % screens.count
        } else {
            destIdx = (curIdx - 1 + screens.count) % screens.count
        }
        let dest = screens[destIdx]
        let transferred = WindowGeometryEngine.transferFrame(
            win.frameAppKit,
            from: sourceScreen.visibleFrame,
            to: dest.visibleFrame,
            preserveMaximize: config.preserveMaximizeAcrossDisplays,
            centerAcrossDisplays: config.centerAcrossDisplays
        )
        history.saveRestoreFrameIfNeeded(win.frameAppKit, for: win.windowID)
        animator.animate(window: win, from: win.frameAppKit, to: transferred, enabled: config.animateWindows)
        if config.moveCursorAcrossDisplays {
            let centerQuartz = WindowAXBridge.pointAppKitToQuartz(CGPoint(x: transferred.midX, y: transferred.midY))
            CGWarpMouseCursorPosition(centerQuartz)
        }
    }

    private func handleMultiWindowIfNeeded(action: WindowManagerAction, config: WindowManagerConfig) -> Bool {
        let targetScreen: NSScreen?
        if config.useCursorScreenDetection {
            targetScreen = WindowAXBridge.screen(atCursor: NSEvent.mouseLocation)
        } else {
            let refRect = WindowAXBridge.focusedWindow()?.frameAppKit ?? NSScreen.main?.visibleFrame ?? .zero
            targetScreen = WindowAXBridge.screen(containing: refRect)
        }
        guard let screen = targetScreen else {
            return false
        }
        let eff = WindowGeometryEngine.effectiveVisibleFrame(
            for: screen.visibleFrame,
            config: config,
            isStageManagerEnabled: WindowAXBridge.isStageManagerEnabled(),
            stageManagerSide: WindowAXBridge.stageManagerSide(),
            todoReservedWidth: todoController.reservedWidth(in: screen.visibleFrame, config: config)
        )
        let gap = CGFloat(config.gapSizePx)

        switch action {
        case .tileAll, .tileActiveApp:
            let wins = WindowAXBridge.visibleWindows(on: screen, activeAppOnly: action == .tileActiveApp)
            let frames = MultiWindowLayoutEngine.tileFrames(count: wins.count, in: eff, gap: gap)
            applyBatch(wins: wins, frames: frames)
            return true
        case .tileRows:
            let wins = WindowAXBridge.visibleWindows(on: screen)
            let frames = MultiWindowLayoutEngine.gridFrames(count: wins.count, rows: config.tileGridRows, cols: config.tileGridColumns, in: eff, gap: gap)
            applyBatch(wins: wins, frames: frames)
            return true
        case .tileColumns:
            let wins = WindowAXBridge.visibleWindows(on: screen)
            let frames = MultiWindowLayoutEngine.gridFrames(count: wins.count, rows: config.tileGridColumns, cols: config.tileGridRows, in: eff, gap: gap)
            applyBatch(wins: wins, frames: frames)
            return true
        case .cascadeAll, .cascadeActiveApp:
            let wins = WindowAXBridge.visibleWindows(on: screen, activeAppOnly: action == .cascadeActiveApp)
            let frames = MultiWindowLayoutEngine.cascadeFrames(count: wins.count, in: eff)
            applyBatch(wins: wins, frames: frames)
            return true
        case .stackAll:
            let wins = WindowAXBridge.visibleWindows(on: screen)
            let frames = MultiWindowLayoutEngine.stackFrames(currentFrames: wins.map(\.frameAppKit), in: eff, gap: gap, overlapOffset: config.cyclingOverlapOffset)
            applyBatch(wins: wins, frames: frames)
            return true
        case .reverseAll:
            let wins = WindowAXBridge.visibleWindows(on: screen)
            for w in wins {
                let f = w.frameAppKit
                let mirroredX = eff.minX + (eff.maxX - f.maxX)
                let flipped = CGRect(x: mirroredX, y: f.minY, width: f.width, height: f.height)
                _ = WindowAXBridge.setFrameAppKit(flipped, on: w)
            }
            return true
        case .cycleStackedWindows, .cycleStackedWindowsBackward:
            guard let focused = WindowAXBridge.focusedWindow() else { return true }
            let group = WindowAXBridge.visibleWindows(on: screen).filter {
                abs($0.frameAppKit.minX - focused.frameAppKit.minX) <= 24 &&
                abs($0.frameAppKit.maxY - focused.frameAppKit.maxY) <= 24 &&
                (!config.stackSameSizeOnly || (abs($0.frameAppKit.width - focused.frameAppKit.width) <= 32 && abs($0.frameAppKit.height - focused.frameAppKit.height) <= 32))
            }
            guard group.count > 1,
                  let idx = group.firstIndex(where: { $0.windowID == focused.windowID }) else { return true }
            let nextIdx = action == .cycleStackedWindows ? (idx + 1) % group.count : (idx - 1 + group.count) % group.count
            WindowAXBridge.raiseAndFocus(group[nextIdx])
            return true
        default:
            return false
        }
    }

    private func applyBatch(wins: [WMWindowRef], frames: [CGRect]) {
        for (win, frame) in zip(wins, frames) {
            history.saveRestoreFrameIfNeeded(win.frameAppKit, for: win.windowID)
            _ = WindowAXBridge.setFrameAppKit(frame, on: win)
        }
    }
}
