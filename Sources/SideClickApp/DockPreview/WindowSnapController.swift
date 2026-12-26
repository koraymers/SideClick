import AppKit
import SideClickCore
import SwiftUI

/// Modifier + drag anywhere on any third-party window to move, resize, or snap to edges/quarters/thirds.
/// Zero `.keyDown` monitors; uses mouse drag + modifier state only while enabled.
@MainActor
public final class WindowSnapController {
    private var config: WindowSnapConfig = WindowSnapConfig()
    private var accentColor: NSColor = .controlAccentColor
    private var isActive: Bool = false

    private var leftDownMonitor: Any?
    private var leftDragMonitor: Any?
    private var leftUpMonitor: Any?

    private enum DragMode {
        case move
        case resize
    }

    private var activeTarget: DockWindowSnapExecutor.WindowTarget?
    private var activeMode: DragMode?
    private var dragStartCursorAppKit: CGPoint = .zero
    private var initialFrameAppKit: CGRect = .zero
    private var currentSnapZone: WindowSnapZone?
    private var currentSnapRect: CGRect?

    private var ghostPanel: NSPanel?
    private var ghostView: NSView?
    private var ghostGeneration: UInt64 = 0
    private var lastFrameWriteTime: TimeInterval = 0

    public init() {}

    deinit {
        MainActor.assumeIsolated {
            stop()
        }
    }

    public func sync(parentEnabled: Bool, config: WindowSnapConfig, accentColor: NSColor) {
        self.config = config
        self.accentColor = accentColor
        let shouldRun = parentEnabled && config.isEnabled && AXIsProcessTrusted()
        if shouldRun && !isActive {
            isActive = true
            installMonitors()
        } else if !shouldRun && isActive {
            stop()
        }
    }

    public func stop() {
        isActive = false
        removeMonitors()
        cancelDrag()
    }

    private func installMonitors() {
        removeMonitors()
        leftDownMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown]) { [weak self] event in
            let flags = ModifierFlags(nsEventFlags: event.modifierFlags).intersection(.allSupported)
            let loc = NSEvent.mouseLocation
            Task { @MainActor [weak self] in
                self?.handleMouseDown(flags: flags, cursorAppKit: loc)
            }
        }
        leftDragMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDragged]) { [weak self] _ in
            let loc = NSEvent.mouseLocation
            Task { @MainActor [weak self] in
                self?.handleMouseDragged(cursorAppKit: loc)
            }
        }
        leftUpMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseUp]) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handleMouseUp()
            }
        }
    }

    private func removeMonitors() {
        if let leftDownMonitor { NSEvent.removeMonitor(leftDownMonitor); self.leftDownMonitor = nil }
        if let leftDragMonitor { NSEvent.removeMonitor(leftDragMonitor); self.leftDragMonitor = nil }
        if let leftUpMonitor { NSEvent.removeMonitor(leftUpMonitor); self.leftUpMonitor = nil }
    }

    private func handleMouseDown(flags: ModifierFlags, cursorAppKit: CGPoint) {
        let mode: DragMode?
        if flags == config.moveModifier.modifierFlags {
            mode = .move
        } else if config.resizeModifier != config.moveModifier && flags == config.resizeModifier.modifierFlags {
            mode = .resize
        } else {
            mode = nil
        }
        guard let mode else { return }
        guard let target = DockWindowSnapExecutor.windowTarget(atCursorAppKit: cursorAppKit) else { return }

        activeTarget = target
        activeMode = mode
        dragStartCursorAppKit = cursorAppKit
        initialFrameAppKit = DockCoordinateSpace.quartzToAppKit(rect: target.initialFrameQuartz)
        currentSnapZone = nil
        currentSnapRect = nil
    }

    private func handleMouseDragged(cursorAppKit: CGPoint) {
        guard let target = activeTarget, let mode = activeMode else { return }
        let dx = cursorAppKit.x - dragStartCursorAppKit.x
        let dy = cursorAppKit.y - dragStartCursorAppKit.y

        switch mode {
        case .move:
            if config.edgeSnapEnabled,
               let screen = NSScreen.screens.first(where: { $0.frame.contains(cursorAppKit) }),
               let zone = DockPreviewGeometryEngine.snapZone(
                   forCursor: cursorAppKit,
                   in: screen.visibleFrame,
                   preset: config.gridPreset
               ) {
                if zone != currentSnapZone {
                    let rect = DockPreviewGeometryEngine.snapRect(
                        for: zone,
                        in: screen.visibleFrame,
                        gap: CGFloat(config.windowGapPt)
                    )
                    currentSnapZone = zone
                    currentSnapRect = rect
                    showGhost(frame: rect)
                }
                return
            }

            if currentSnapZone != nil {
                currentSnapZone = nil
                currentSnapRect = nil
                hideGhost(animated: true)
            }

            let nextFrame = CGRect(
                x: initialFrameAppKit.minX + dx,
                y: initialFrameAppKit.minY + dy,
                width: initialFrameAppKit.width,
                height: initialFrameAppKit.height
            )
            let now = CFAbsoluteTimeGetCurrent()
            if now - lastFrameWriteTime >= 0.016 {
                lastFrameWriteTime = now
                Task.detached(priority: .userInitiated) {
                    DockWindowSnapExecutor.applyFrameAppKit(nextFrame, to: target)
                }
            }

        case .resize:
            let nextW = max(240, initialFrameAppKit.width + dx)
            let nextH = max(160, initialFrameAppKit.height - dy)
            let nextFrame = CGRect(
                x: initialFrameAppKit.minX,
                y: initialFrameAppKit.maxY - nextH,
                width: nextW,
                height: nextH
            )
            let now = CFAbsoluteTimeGetCurrent()
            if now - lastFrameWriteTime >= 0.016 {
                lastFrameWriteTime = now
                Task.detached(priority: .userInitiated) {
                    DockWindowSnapExecutor.applyFrameAppKit(nextFrame, to: target)
                }
            }
        }
    }

    private func handleMouseUp() {
        defer { cancelDrag() }
        guard let target = activeTarget, let snapRect = currentSnapRect else { return }
        DockWindowSnapExecutor.applyFrameAppKit(snapRect, to: target)
    }

    private func cancelDrag() {
        activeTarget = nil
        activeMode = nil
        currentSnapZone = nil
        currentSnapRect = nil
        hideGhost(animated: true)
    }

    // MARK: Snap Ghost Overlay (110ms enter / 130ms morph / 100ms exit)

    private func showGhost(frame: CGRect) {
        ghostGeneration &+= 1
        let panel = ensureGhostPanel()
        let wasVisible = panel.isVisible
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion

        if let v = ghostView {
            v.layer?.backgroundColor = accentColor.withAlphaComponent(0.18).cgColor
            v.layer?.borderColor = accentColor.withAlphaComponent(0.75).cgColor
        }

        if wasVisible {
            if reduceMotion {
                panel.setFrame(frame, display: true)
            } else {
                NSAnimationContext.runAnimationGroup { ctx in
                    ctx.duration = SideClickTokens.Motion.snapGhostMorphDuration
                    ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.22, 1.0, 0.36, 1.0)
                    panel.animator().setFrame(frame, display: true)
                }
            }
        } else if reduceMotion {
            panel.setFrame(frame, display: true)
            panel.alphaValue = 1.0
            panel.orderFrontRegardless()
        } else {
            let startFrame = frame.insetBy(dx: frame.width * 0.0075, dy: frame.height * 0.0075)
            panel.setFrame(startFrame, display: true)
            panel.alphaValue = 0.0
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = SideClickTokens.Motion.snapGhostEnterDuration
                ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.23, 1.0, 0.32, 1.0)
                panel.animator().setFrame(frame, display: true)
                panel.animator().alphaValue = 1.0
            }
        }
    }

    private func hideGhost(animated: Bool) {
        guard let panel = ghostPanel, panel.isVisible else { return }
        ghostGeneration &+= 1
        let gen = ghostGeneration
        if !animated || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            panel.orderOut(nil)
            panel.alphaValue = 1.0
            return
        }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = SideClickTokens.Motion.snapGhostExitDuration
            ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.23, 1.0, 0.32, 1.0)
            panel.animator().alphaValue = 0.0
        }, completionHandler: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, self.ghostGeneration == gen else { return }
                self.ghostPanel?.orderOut(nil)
                self.ghostPanel?.alphaValue = 1.0
            }
        })
    }

    private func ensureGhostPanel() -> NSPanel {
        if let ghostPanel { return ghostPanel }
        let p = NSPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.ignoresMouseEvents = true
        p.hidesOnDeactivate = false
        p.level = .floating
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]

        let view = NSView(frame: .zero)
        view.wantsLayer = true
        view.layer?.cornerRadius = 14
        view.layer?.borderWidth = 2
        view.layer?.masksToBounds = true
        p.contentView = view
        self.ghostView = view
        self.ghostPanel = p
        return p
    }
}
