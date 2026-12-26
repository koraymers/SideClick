import AppKit
import SideClickCore
import SwiftUI

private final class CmdTabKeyablePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// Manages the centered floating Cmd+Tab HUD panel and optional large focused-window preview behind it.
@MainActor
public final class CmdTabOverlayPanelController {
    private var hudPanel: CmdTabKeyablePanel?
    private var previewPanel: NSPanel?
    private var hideTask: Task<Void, Never>?

    public var isVisible: Bool {
        hudPanel?.isVisible == true
    }

    public var panelFrame: CGRect? {
        hudPanel?.isVisible == true ? hudPanel?.frame : nil
    }

    public init() {}

    public func show(
        content: AnyView,
        onScreen mode: CmdTabShowOnScreen,
        anchorWindowBounds: CGRect? = nil
    ) {
        hideTask?.cancel()
        hideTask = nil

        let targetScreen = Self.resolveTargetScreen(mode: mode, anchorBounds: anchorWindowBounds)
        let hosting = NSHostingView(rootView: content)
        hosting.layoutSubtreeIfNeeded()
        let fitted = hosting.fittingSize
        let width = min(max(fitted.width, 280), targetScreen.visibleFrame.width - 40)
        let height = min(max(fitted.height, 96), targetScreen.visibleFrame.height - 60)

        let panel = ensureHUDPanel()
        panel.contentView = hosting
        let originX = targetScreen.visibleFrame.midX - width / 2
        let originY = targetScreen.visibleFrame.midY - height / 2
        panel.setFrame(NSRect(x: originX, y: originY, width: width, height: height), display: true)
        panel.alphaValue = 1.0
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    public func updateContent(_ content: AnyView, onScreen mode: CmdTabShowOnScreen) {
        guard let panel = hudPanel, panel.isVisible else { return }
        let targetScreen = Self.resolveTargetScreen(mode: mode, anchorBounds: nil)
        let hosting = NSHostingView(rootView: content)
        hosting.layoutSubtreeIfNeeded()
        let fitted = hosting.fittingSize
        let width = min(max(fitted.width, 280), targetScreen.visibleFrame.width - 40)
        let height = min(max(fitted.height, 96), targetScreen.visibleFrame.height - 60)
        let originX = targetScreen.visibleFrame.midX - width / 2
        let originY = targetScreen.visibleFrame.midY - height / 2
        panel.contentView = hosting
        panel.setFrame(NSRect(x: originX, y: originY, width: width, height: height), display: true)
    }

    public func showPreviewBehindHUD(image: CGImage?, targetBounds: CGRect) {
        guard let image, targetBounds.width >= 40, targetBounds.height >= 40 else {
            previewPanel?.orderOut(nil)
            return
        }
        let panel = ensurePreviewPanel()
        let imageView = NSImageView(frame: NSRect(origin: .zero, size: targetBounds.size))
        imageView.image = NSImage(cgImage: image, size: targetBounds.size)
        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.wantsLayer = true
        imageView.layer?.cornerRadius = 10
        imageView.layer?.masksToBounds = true
        panel.contentView = imageView
        panel.setFrame(targetBounds, display: true)
        if let hudPanel, hudPanel.isVisible {
            panel.order(.below, relativeTo: hudPanel.windowNumber)
        } else {
            panel.orderFrontRegardless()
        }
    }

    public func hidePreview() {
        previewPanel?.orderOut(nil)
    }

    public func dismiss(animated: Bool) {
        hidePreview()
        guard let panel = hudPanel, panel.isVisible else { return }
        hideTask?.cancel()
        if !animated {
            panel.orderOut(nil)
            panel.alphaValue = 1.0
            return
        }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.14
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 0.0
        }, completionHandler: { [weak self] in
            Task { @MainActor [weak self] in
                self?.hudPanel?.orderOut(nil)
                self?.hudPanel?.alphaValue = 1.0
            }
        })
    }

    private func ensureHUDPanel() -> CmdTabKeyablePanel {
        if let hudPanel { return hudPanel }
        let panel = CmdTabKeyablePanel(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 180),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isFloatingPanel = true
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.isMovableByWindowBackground = false
        self.hudPanel = panel
        return panel
    }

    private func ensurePreviewPanel() -> NSPanel {
        if let previewPanel { return previewPanel }
        let panel = NSPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        self.previewPanel = panel
        return panel
    }

    public static func resolveTargetScreen(mode: CmdTabShowOnScreen, anchorBounds: CGRect?) -> NSScreen {
        switch mode {
        case .main:
            return NSScreen.main ?? NSScreen.screens.first!
        case .mouse:
            let mouse = NSEvent.mouseLocation
            return NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main ?? NSScreen.screens.first!
        case .active:
            if let anchorBounds, anchorBounds.width > 0 {
                let center = CGPoint(x: anchorBounds.midX, y: anchorBounds.midY)
                if let match = NSScreen.screens.first(where: { $0.frame.contains(center) }) {
                    return match
                }
            }
            return NSScreen.main ?? NSScreen.screens.first!
        }
    }
}
