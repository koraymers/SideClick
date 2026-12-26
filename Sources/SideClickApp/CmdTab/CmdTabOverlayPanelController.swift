import AppKit
import SideClickCore
import SwiftUI

private final class CmdTabKeyablePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// Manages the centered floating Cmd+Tab HUD panel, the optional large focused-window preview behind it,
/// and the Dock-adjacent native `⌘Tab` Enhancement Strip. Reuses persistent `NSHostingView` instances with
/// `transitionGeneration` guards so rapid toggles never race.
@MainActor
public final class CmdTabOverlayPanelController {
    private var hudPanel: CmdTabKeyablePanel?
    private var hudHostingView: NSHostingView<AnyView>?
    private var previewPanel: NSPanel?
    private var previewImageView: NSImageView?
    private var stripPanel: NSPanel?
    private var stripHostingView: NSHostingView<AnyView>?

    private var hudTransitionGeneration: UInt64 = 0
    private var stripTransitionGeneration: UInt64 = 0

    public var isVisible: Bool {
        hudPanel?.isVisible == true
    }

    public var isStripVisible: Bool {
        stripPanel?.isVisible == true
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
        hudTransitionGeneration &+= 1
        guard let targetScreen = Self.resolveTargetScreen(mode: mode, anchorBounds: anchorWindowBounds) else { return }
        let panel = ensureHUDPanel()
        let hosting = ensureHUDHosting(in: panel, rootView: content)
        hosting.rootView = content
        hosting.layoutSubtreeIfNeeded()

        let fitted = hosting.fittingSize
        let width = min(max(fitted.width, 280), targetScreen.visibleFrame.width - 40)
        let height = min(max(fitted.height, 96), targetScreen.visibleFrame.height - 60)
        let originX = targetScreen.visibleFrame.midX - width / 2
        let originY = targetScreen.visibleFrame.midY - height / 2
        panel.setFrame(NSRect(x: originX, y: originY, width: width, height: height), display: true)
        panel.alphaValue = 1.0
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    public func updateContent(_ content: AnyView, onScreen mode: CmdTabShowOnScreen) {
        guard let panel = hudPanel, panel.isVisible, let hosting = hudHostingView else { return }
        guard let targetScreen = Self.resolveTargetScreen(mode: mode, anchorBounds: nil) else { return }
        hosting.rootView = content
        hosting.layoutSubtreeIfNeeded()
        let fitted = hosting.fittingSize
        let width = min(max(fitted.width, 280), targetScreen.visibleFrame.width - 40)
        let height = min(max(fitted.height, 96), targetScreen.visibleFrame.height - 60)
        let originX = targetScreen.visibleFrame.midX - width / 2
        let originY = targetScreen.visibleFrame.midY - height / 2
        panel.setFrame(NSRect(x: originX, y: originY, width: width, height: height), display: true)
    }

    // MARK: - Native Cmd+Tab Enhancement Strip

    public func showEnhancementStrip(
        content: AnyView,
        switcherFrame: CGRect,
        position: CmdTabStripPosition
    ) {
        stripTransitionGeneration &+= 1
        guard let targetScreen = NSScreen.screens.first(where: { $0.frame.intersects(switcherFrame) })
            ?? NSScreen.main ?? NSScreen.screens.first else { return }

        let panel = ensureStripPanel()
        let wasVisible = panel.isVisible
        let hosting = ensureStripHosting(in: panel, rootView: content)
        hosting.rootView = content
        hosting.layoutSubtreeIfNeeded()

        let fitted = hosting.fittingSize
        let stripSize = CGSize(
            width: min(max(fitted.width, 240), targetScreen.visibleFrame.width - 32),
            height: min(max(fitted.height, 84), targetScreen.visibleFrame.height * 0.45)
        )
        let finalFrame = DockPreviewGeometryEngine.enhancementStripFrame(
            switcherFrame: switcherFrame,
            stripSize: stripSize,
            position: position,
            visibleScreenFrame: targetScreen.visibleFrame,
            gap: 12
        )

        if wasVisible {
            // 0ms instant swap when cycling between apps on native Command+Tab
            panel.setFrame(finalFrame, display: true)
            panel.alphaValue = 1.0
            return
        }

        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if reduceMotion {
            panel.setFrame(finalFrame, display: true)
            panel.alphaValue = 1.0
            panel.orderFrontRegardless()
        } else {
            let startY = finalFrame.minY >= switcherFrame.maxY ? (finalFrame.minY - 4) : (finalFrame.minY + 4)
            let startFrame = CGRect(x: finalFrame.minX, y: startY, width: finalFrame.width, height: finalFrame.height)
            panel.setFrame(startFrame, display: true)
            panel.alphaValue = 0.0
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = SideClickTokens.Motion.cmdTabStripEnterDuration
                ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.23, 1.0, 0.32, 1.0)
                panel.animator().setFrame(finalFrame, display: true)
                panel.animator().alphaValue = 1.0
            }
        }
    }

    public func dismissEnhancementStrip(animated: Bool) {
        guard let panel = stripPanel, panel.isVisible else { return }
        stripTransitionGeneration &+= 1
        let gen = stripTransitionGeneration

        if !animated || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            panel.orderOut(nil)
            panel.alphaValue = 1.0
            return
        }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = SideClickTokens.Motion.cmdTabStripExitDuration
            ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.23, 1.0, 0.32, 1.0)
            panel.animator().alphaValue = 0.0
        }, completionHandler: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, self.stripTransitionGeneration == gen else { return }
                self.stripPanel?.orderOut(nil)
                self.stripPanel?.alphaValue = 1.0
            }
        })
    }

    // MARK: - Large Preview Behind HUD

    public func showPreviewBehindHUD(image: CGImage?, targetBounds: CGRect) {
        guard let image, targetBounds.width >= 40, targetBounds.height >= 40 else {
            previewPanel?.orderOut(nil)
            return
        }
        let panel = ensurePreviewPanel()
        let imageView: NSImageView
        if let existing = previewImageView {
            imageView = existing
        } else {
            let created = NSImageView(frame: NSRect(origin: .zero, size: targetBounds.size))
            created.imageScaling = .scaleProportionallyUpOrDown
            created.wantsLayer = true
            created.layer?.cornerRadius = 10
            created.layer?.masksToBounds = true
            previewImageView = created
            panel.contentView = created
            imageView = created
        }
        imageView.frame = NSRect(origin: .zero, size: targetBounds.size)
        imageView.image = NSImage(cgImage: image, size: targetBounds.size)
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
        hudTransitionGeneration &+= 1
        let gen = hudTransitionGeneration
        if !animated || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            panel.orderOut(nil)
            panel.alphaValue = 1.0
            return
        }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = SideClickTokens.Motion.snappyExitDuration
            ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.23, 1.0, 0.32, 1.0)
            panel.animator().alphaValue = 0.0
        }, completionHandler: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, self.hudTransitionGeneration == gen else { return }
                self.hudPanel?.orderOut(nil)
                self.hudPanel?.alphaValue = 1.0
            }
        })
    }

    // MARK: - Panel Builders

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

    private func ensureHUDHosting(in panel: CmdTabKeyablePanel, rootView: AnyView) -> NSHostingView<AnyView> {
        if let hudHostingView { return hudHostingView }
        let hosting = NSHostingView(rootView: rootView)
        panel.contentView = hosting
        self.hudHostingView = hosting
        return hosting
    }

    private func ensureStripPanel() -> NSPanel {
        if let stripPanel { return stripPanel }
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 140),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isFloatingPanel = true
        panel.level = .statusBar
        panel.ignoresMouseEvents = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        self.stripPanel = panel
        return panel
    }

    private func ensureStripHosting(in panel: NSPanel, rootView: AnyView) -> NSHostingView<AnyView> {
        if let stripHostingView { return stripHostingView }
        let hosting = NSHostingView(rootView: rootView)
        panel.contentView = hosting
        self.stripHostingView = hosting
        return hosting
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

    public static func resolveTargetScreen(mode: CmdTabShowOnScreen, anchorBounds: CGRect?) -> NSScreen? {
        switch mode {
        case .main:
            return NSScreen.main ?? NSScreen.screens.first
        case .mouse:
            let mouse = NSEvent.mouseLocation
            return NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main ?? NSScreen.screens.first
        case .active:
            if let anchorBounds, anchorBounds.width > 0 {
                let center = CGPoint(x: anchorBounds.midX, y: anchorBounds.midY)
                if let match = NSScreen.screens.first(where: { $0.frame.contains(center) }) {
                    return match
                }
            }
            return NSScreen.main ?? NSScreen.screens.first
        }
    }
}
