import AppKit
import SideClickCore

/// Passive global mouse monitor for title bar double-click maximize/restore and green zoom button maximize.
/// Strictly zero `.keyDown` subscriptions.
@MainActor
public final class TitleBarAndGreenButtonController {
    nonisolated(unsafe) private var monitor: Any?
    nonisolated(unsafe) private var localMonitor: Any?
    private var lastEventNumber: Int = -1
    private var configProvider: () -> WindowManagerConfig
    private var isAppIgnored: (String?) -> Bool
    private var onMaximizeOrRestore: (WMWindowRef) -> Void

    public init(
        configProvider: @escaping () -> WindowManagerConfig,
        isAppIgnored: @escaping (String?) -> Bool,
        onMaximizeOrRestore: @escaping (WMWindowRef) -> Void
    ) {
        self.configProvider = configProvider
        self.isAppIgnored = isAppIgnored
        self.onMaximizeOrRestore = onMaximizeOrRestore
    }

    deinit {
        if let monitor { NSEvent.removeMonitor(monitor) }
        if let localMonitor { NSEvent.removeMonitor(localMonitor) }
    }

    public func sync(shouldRun: Bool) {
        if shouldRun && AXIsProcessTrusted() {
            if monitor == nil {
                monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseUp]) { [weak self] event in
                    let clickCount = event.clickCount
                    let eventNum = event.eventNumber
                    let mods = event.modifierFlags
                    let pt = NSEvent.mouseLocation
                    Task { @MainActor [weak self] in
                        self?.handleClick(clickCount: clickCount, eventNumber: eventNum, modifiers: mods, appKitPoint: pt)
                    }
                }
            }
            if localMonitor == nil {
                localMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseUp]) { [weak self] event in
                    let clickCount = event.clickCount
                    let eventNum = event.eventNumber
                    let mods = event.modifierFlags
                    let pt = NSEvent.mouseLocation
                    Task { @MainActor [weak self] in
                        self?.handleClick(clickCount: clickCount, eventNumber: eventNum, modifiers: mods, appKitPoint: pt)
                    }
                    return event
                }
            }
        } else {
            stop()
        }
    }

    public func stop() {
        if let m = monitor {
            NSEvent.removeMonitor(m)
            monitor = nil
        }
        if let m = localMonitor {
            NSEvent.removeMonitor(m)
            localMonitor = nil
        }
    }

    private func handleClick(clickCount: Int, eventNumber: Int, modifiers: NSEvent.ModifierFlags, appKitPoint: CGPoint) {
        guard eventNumber != lastEventNumber else { return }
        let cfg = configProvider()
        guard cfg.isEnabled else { return }
        let wantsGreen = cfg.greenButtonMaximizes && clickCount == 1 && modifiers.intersection([.command, .option, .control, .shift]).isEmpty
        let wantsDouble = cfg.doubleClickTitleBar && clickCount == 2
        guard wantsGreen || wantsDouble else { return }
        guard let win = WindowAXBridge.windowUnderCursor(appKitPoint: appKitPoint) else { return }
        guard !isAppIgnored(win.bundleIdentifier) else { return }

        let quartzPt = WindowAXBridge.pointAppKitToQuartz(appKitPoint)

        // Green zoom button maximize override (only when no modifier key is held)
        if cfg.greenButtonMaximizes,
           clickCount == 1,
           modifiers.intersection([.command, .option, .control, .shift]).isEmpty,
           WindowAXBridge.isZoomButtonHit(on: win, quartzPoint: quartzPt) {
            lastEventNumber = eventNumber
            onMaximizeOrRestore(win)
            return
        }

        // Double-click title bar maximize / restore
        if cfg.doubleClickTitleBar,
           clickCount == 2,
           let titleBar = WindowAXBridge.titleBarFrameAppKit(of: win),
           titleBar.contains(appKitPoint),
           !WindowAXBridge.isZoomButtonHit(on: win, quartzPoint: quartzPt) {
            lastEventNumber = eventNumber
            onMaximizeOrRestore(win)
        }
    }
}
