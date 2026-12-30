import AppKit
import SideClickCore
import SwiftUI

private final class CmdTabKeyablePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

private final class CmdTabPreviewPanel: NSPanel {
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        // Allow preview behind HUD to cover the exact window frame including near/over the menu bar
        frameRect
    }
}

/// 5pt inner translucent accent border frame matching AltTab's behind-HUD PreviewPanel.
private final class CmdTabPreviewBorderView: NSView {
    var borderColor: NSColor = NSColor.controlAccentColor.withAlphaComponent(0.50) {
        didSet { needsDisplay = true }
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        let path = NSBezierPath(rect: bounds)
        let innerRect = bounds.insetBy(dx: 5, dy: 5)
        if innerRect.width > 10 && innerRect.height > 10 {
            let hole = NSBezierPath(roundedRect: innerRect, xRadius: 5, yRadius: 5)
            path.append(hole)
        }
        path.windingRule = .evenOdd
        borderColor.setFill()
        path.fill()
    }
}

/// Manages AltTab-style centered frosted Cmd+Tab HUD panel, behind-HUD PreviewPanel
/// (level = hudLevel - 1, 5pt accent inner frame, 0.30s fade-in), and DockDoor-style
/// native `⌘Tab` Enhancement Strip (`5pt` anchor gap, `0ms` app-to-app swap).
@MainActor
public final class CmdTabOverlayPanelController {
    private var hudPanel: CmdTabKeyablePanel?
    private var hudHostingView: NSHostingView<AnyView>?
    private var previewPanel: CmdTabPreviewPanel?
    private var previewImageView: NSImageView?
    private var previewBorderView: CmdTabPreviewBorderView?
    private var stripPanel: NSPanel?
    private var stripHostingView: NSHostingView<AnyView>?

    private var hudTransitionGeneration: UInt64 = 0
    private var previewTransitionGeneration: UInt64 = 0
    private var stripTransitionGeneration: UInt64 = 0
    private var searchHighWaterHeight: CGFloat?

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
        anchorWindowBounds: CGRect? = nil,
        isDarkAppearance: Bool = true,
        isSearching: Bool = false,
        animated: Bool = false
    ) {
        hudTransitionGeneration &+= 1
        if !isSearching {
            searchHighWaterHeight = nil
        }
        guard let targetScreen = Self.resolveTargetScreen(mode: mode, anchorBounds: anchorWindowBounds) else { return }
        let panel = ensureHUDPanel()
        panel.appearance = NSAppearance(named: isDarkAppearance ? .vibrantDark : .vibrantLight)

        let hosting = ensureHUDHosting(in: panel, rootView: content)
        hosting.rootView = content
        hosting.layoutSubtreeIfNeeded()

        let frame = computeHUDFrame(for: hosting, on: targetScreen, isSearching: isSearching)
        panel.setFrame(frame, display: true)
        if isSearching {
            NSApp.activate(ignoringOtherApps: true)
        }
        if animated && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            panel.alphaValue = 0.0
            panel.makeKeyAndOrderFront(nil)
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.18
                ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.23, 1.0, 0.32, 1.0)
                panel.animator().alphaValue = 1.0
            }
        } else {
            panel.alphaValue = 1.0
            panel.makeKeyAndOrderFront(nil)
        }
    }

    public func updateContent(
        _ content: AnyView,
        onScreen mode: CmdTabShowOnScreen,
        isDarkAppearance: Bool = true,
        isSearching: Bool = false
    ) {
        guard let panel = hudPanel, panel.isVisible, let hosting = hudHostingView else { return }
        guard let targetScreen = Self.resolveTargetScreen(mode: mode, anchorBounds: nil) else { return }
        panel.appearance = NSAppearance(named: isDarkAppearance ? .vibrantDark : .vibrantLight)
        hosting.rootView = content
        hosting.layoutSubtreeIfNeeded()

        let previousFrame = panel.frame
        var frame = computeHUDFrame(for: hosting, on: targetScreen, isSearching: isSearching)
        if isSearching {
            // Freeze top edge of the HUD while searching so the centered search field never jumps
            let topEdge = previousFrame.maxY
            frame.origin.y = max(targetScreen.visibleFrame.minY + 12, topEdge - frame.height)
            NSApp.activate(ignoringOtherApps: true)
        } else {
            searchHighWaterHeight = nil
        }
        panel.setFrame(frame, display: true)
    }

    private func computeHUDFrame(
        for hosting: NSHostingView<AnyView>,
        on screen: NSScreen,
        isSearching: Bool
    ) -> NSRect {
        let fitted = hosting.fittingSize
        let maxW = screen.visibleFrame.width * 0.90
        let maxH = screen.frame.height * 0.80
        let width = ceil(min(max(fitted.width, 220), maxW))
        var height = ceil(min(max(fitted.height, 84), maxH))
        if isSearching {
            let high = max(searchHighWaterHeight ?? height, height)
            searchHighWaterHeight = high
            height = min(high, maxH)
        }
        let originX = floor(screen.visibleFrame.midX - width / 2)
        let originY = floor(screen.visibleFrame.midY - height / 2)
        return NSRect(x: originX, y: originY, width: width, height: height)
    }

    // MARK: - Native Cmd+Tab Enhancement Strip (DockDoor 5pt Anchor Gap)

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
            width: min(max(fitted.width, 240), targetScreen.visibleFrame.width - 24),
            height: min(max(fitted.height, 100), targetScreen.visibleFrame.height * 0.48)
        )
        let finalFrame = DockPreviewGeometryEngine.enhancementStripFrame(
            switcherFrame: switcherFrame,
            stripSize: stripSize,
            position: position,
            visibleScreenFrame: targetScreen.visibleFrame,
            gap: 6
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
            let startY = finalFrame.minY >= switcherFrame.maxY ? (finalFrame.minY - 7) : (finalFrame.minY + 7)
            let startFrame = CGRect(x: finalFrame.minX, y: startY, width: finalFrame.width, height: finalFrame.height)
            panel.setFrame(startFrame, display: true)
            panel.alphaValue = 0.0
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.175
                ctx.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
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

    // MARK: - Behind-HUD Window Preview (AltTab PreviewPanel)

    public func showPreviewBehindHUD(image: CGImage?, targetBounds: CGRect, accentColor: NSColor = .controlAccentColor) {
        guard let image, targetBounds.width >= 40, targetBounds.height >= 40 else {
            hidePreview()
            return
        }
        previewTransitionGeneration &+= 1
        let panel = ensurePreviewPanel()
        if let hudPanel {
            panel.level = NSWindow.Level(rawValue: hudPanel.level.rawValue - 1)
        }

        let container = panel.contentView ?? NSView(frame: NSRect(origin: .zero, size: targetBounds.size))
        panel.contentView = container

        let imageView: NSImageView
        if let existing = previewImageView {
            imageView = existing
        } else {
            let created = NSImageView(frame: NSRect(origin: .zero, size: targetBounds.size))
            created.imageScaling = .scaleProportionallyUpOrDown
            created.wantsLayer = true
            created.autoresizingMask = [.width, .height]
            previewImageView = created
            container.addSubview(created)
            imageView = created
        }

        let borderView: CmdTabPreviewBorderView
        if let existing = previewBorderView {
            borderView = existing
        } else {
            let created = CmdTabPreviewBorderView(frame: NSRect(origin: .zero, size: targetBounds.size))
            created.autoresizingMask = [.width, .height]
            previewBorderView = created
            container.addSubview(created)
            borderView = created
        }

        let targetBoundsAppKit = DockCoordinateSpace.quartzToAppKit(rect: targetBounds)
        imageView.frame = NSRect(origin: .zero, size: targetBoundsAppKit.size)
        imageView.image = NSImage(cgImage: image, size: targetBoundsAppKit.size)
        borderView.frame = NSRect(origin: .zero, size: targetBoundsAppKit.size)
        borderView.borderColor = accentColor.withAlphaComponent(0.50)

        let wasVisible = panel.isVisible
        panel.setFrame(targetBoundsAppKit, display: true)
        if let hudPanel, hudPanel.isVisible {
            panel.order(.below, relativeTo: hudPanel.windowNumber)
        } else {
            panel.orderFrontRegardless()
        }

        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if !wasVisible && !reduceMotion {
            panel.alphaValue = 0.0
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.30
                ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                panel.animator().alphaValue = 1.0
            }
        } else {
            panel.alphaValue = 1.0
        }
    }

    public func hidePreview() {
        previewTransitionGeneration &+= 1
        previewPanel?.orderOut(nil)
        previewPanel?.alphaValue = 1.0
    }

    public func dismiss(animated: Bool) {
        hidePreview()
        searchHighWaterHeight = nil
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
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isFloatingPanel = true
        panel.level = .popUpMenu
        panel.titleVisibility = .hidden
        panel.animationBehavior = .none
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
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 180),
            styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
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
        panel.collectionBehavior = [.canJoinAllSpaces, .transient, .fullScreenAuxiliary, .ignoresCycle]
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

    private func ensurePreviewPanel() -> CmdTabPreviewPanel {
        if let previewPanel { return previewPanel }
        let panel = CmdTabPreviewPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.isFloatingPanel = true
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.popUpMenu.rawValue - 1)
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
                let appKitAnchor = DockCoordinateSpace.quartzToAppKit(rect: anchorBounds)
                let center = CGPoint(x: appKitAnchor.midX, y: appKitAnchor.midY)
                if let match = NSScreen.screens.first(where: { $0.frame.contains(center) }) {
                    return match
                }
            }
            return NSScreen.main ?? NSScreen.screens.first
        }
    }
}
