import AppKit
import Combine
import SideClickCore

/// Full-screen pure-white Flashlight overlay on the active display.
/// Dismisses cleanly on any mouse move (> 12pt), click, scroll, key press, Escape, or Space change.
@MainActor
public final class FlashlightOverlayController: ObservableObject {
    @Published public private(set) var isOn: Bool = false

    private var window: NSWindow?
    private nonisolated(unsafe) var localMonitor: Any?
    private nonisolated(unsafe) var globalMonitor: Any?
    private nonisolated(unsafe) var spaceObserver: NSObjectProtocol?
    private nonisolated(unsafe) var screenObserver: NSObjectProtocol?
    private var initialMouseLocation: NSPoint = .zero
    private var activatedAt: TimeInterval = 0

    public init() {}

    deinit {
        if let local = localMonitor { NSEvent.removeMonitor(local) }
        if let global = globalMonitor { NSEvent.removeMonitor(global) }
        if let obs = spaceObserver { NSWorkspace.shared.notificationCenter.removeObserver(obs) }
        if let obs = screenObserver { NotificationCenter.default.removeObserver(obs) }
    }

    public func toggle() {
        if isOn { turnOff() } else { turnOn() }
    }

    public func turnOn() {
        guard !isOn else { return }
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) ?? NSScreen.main
        guard let targetScreen = screen else { return }

        let panel = FlashlightKeyWindow(
            contentRect: targetScreen.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false,
            screen: targetScreen
        )
        panel.isOpaque = true
        panel.backgroundColor = .white
        panel.level = .screenSaver
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.ignoresMouseEvents = false
        panel.acceptsMouseMovedEvents = true
        panel.isReleasedWhenClosed = false
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)

        self.window = panel
        self.initialMouseLocation = mouse
        self.activatedAt = ProcessInfo.processInfo.systemUptime
        self.isOn = true
        NSCursor.setHiddenUntilMouseMoves(true)

        let events: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel, .keyDown]
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: events) { [weak self] event in
            if self?.shouldDismiss(for: event) == true {
                self?.turnOff()
                return nil
            }
            return event
        }
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel]) { [weak self] event in
            Task { @MainActor [weak self] in
                if self?.shouldDismiss(for: event) == true {
                    self?.turnOff()
                }
            }
        }
        spaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.turnOff() }
        }
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.turnOff() }
        }
    }

    public func turnOff() {
        if let local = localMonitor {
            NSEvent.removeMonitor(local)
            localMonitor = nil
        }
        if let global = globalMonitor {
            NSEvent.removeMonitor(global)
            globalMonitor = nil
        }
        if let obs = spaceObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(obs)
            spaceObserver = nil
        }
        if let obs = screenObserver {
            NotificationCenter.default.removeObserver(obs)
            screenObserver = nil
        }
        window?.orderOut(nil)
        window = nil
        NSCursor.setHiddenUntilMouseMoves(false)
        isOn = false
    }

    private func shouldDismiss(for event: NSEvent) -> Bool {
        // Ignore tiny accidental events immediately after activation.
        if ProcessInfo.processInfo.systemUptime - activatedAt < 0.25 {
            return false
        }
        if event.type == .mouseMoved {
            let current = NSEvent.mouseLocation
            let dx = current.x - initialMouseLocation.x
            let dy = current.y - initialMouseLocation.y
            return (dx * dx + dy * dy) > 144 // > 12pt movement
        }
        return true
    }
}

private final class FlashlightKeyWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}
