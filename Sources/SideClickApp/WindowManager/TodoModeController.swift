import AppKit
import SideClickCore

/// Manages pinned Todo sidebar reservation and reflow.
@MainActor
public final class TodoModeController {
    public private(set) var isSidebarActive: Bool = false

    public init() {}

    public func reservedWidth(in visibleFrame: CGRect, config: WindowManagerConfig) -> CGFloat? {
        guard config.isEnabled, config.todoModeEnabled, isSidebarActive, config.todoAppBundleID != nil else {
            return nil
        }
        return WindowGeometryEngine.todoSidebarWidth(in: visibleFrame, config: config)
    }

    public func toggle(config: WindowManagerConfig, onReflow: (Bool) -> Void) {
        guard config.todoModeEnabled else { return }
        isSidebarActive.toggle()
        onReflow(isSidebarActive)
    }

    public func reflow(config: WindowManagerConfig, animator: WindowFrameAnimator) {
        guard config.todoModeEnabled,
              isSidebarActive,
              let bundleID = config.todoAppBundleID,
              let screen = NSScreen.main ?? NSScreen.screens.first else {
            return
        }
        let targetWin = WindowAXBridge.visibleWindows(on: screen).first { $0.bundleIdentifier == bundleID }
        guard let targetWin else { return }

        let action: WindowManagerAction = config.todoSide == .left ? .leftTodo : .rightTodo
        let ctx = WindowPlacementContext(
            currentFrame: targetWin.frameAppKit,
            visibleFrame: screen.visibleFrame,
            isPortraitDisplay: screen.visibleFrame.height > screen.visibleFrame.width,
            isTodoWindow: true
        )
        if let res = WindowGeometryEngine.calculate(action: action, context: ctx, config: config, applyRepeatCycle: false) {
            animator.animate(
                window: targetWin,
                from: targetWin.frameAppKit,
                to: res.targetFrame,
                enabled: config.animateWindows
            )
        }
    }

    public func reset() {
        isSidebarActive = false
    }
}
