import AppKit
import QuartzCore
import SideClickCore

/// Non-activating Liquid Glass / Frosted / Solid footprint preview panel.
/// Uses direct `NSPanel` frame & alpha animation with `NSVisualEffectView` for reliable,
/// crisp rendering across macOS 13–27 (including multi-display transitions and Electron apps).
@MainActor
public final class FootprintPreviewController {
    private static let cornerRadius: CGFloat = 14
    private static let insetAmount: CGFloat = 3
    private static let decelerationCurve = CAMediaTimingFunction(controlPoints: 1.0 / 3.0, 1.0, 2.0 / 3.0, 1.0)

    private var panel: NSPanel?
    private let effectView = NSVisualEffectView()
    private let tintView = NSView()

    private var generation: UInt64 = 0
    private var demoDismissTask: Task<Void, Never>?
    private var demoClickMonitor: Any?

    public var isVisible: Bool { panel?.isVisible == true }

    public init() {
        effectView.wantsLayer = true
        effectView.blendingMode = .behindWindow
        effectView.state = .active
        effectView.material = .hudWindow
        effectView.autoresizingMask = [.width, .height]

        tintView.wantsLayer = true
        tintView.autoresizingMask = [.width, .height]
        tintView.layer?.cornerRadius = Self.cornerRadius
        tintView.layer?.masksToBounds = true
    }

    deinit {
        MainActor.assumeIsolated {
            removeDemoDismissers()
        }
    }

    private func ensurePanel() -> NSPanel {
        if let panel { return panel }
        let p = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 200, height: 200),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = true
        p.level = .modalPanel
        p.ignoresMouseEvents = true
        p.isReleasedWhenClosed = false
        p.animationBehavior = .none
        p.collectionBehavior = [.transient, .ignoresCycle, .canJoinAllSpaces, .fullScreenAuxiliary]

        let root = NSView(frame: NSRect(x: 0, y: 0, width: 200, height: 200))
        root.wantsLayer = true
        root.layer?.cornerRadius = Self.cornerRadius
        root.layer?.masksToBounds = true
        effectView.frame = root.bounds
        tintView.frame = root.bounds
        root.addSubview(effectView)
        root.addSubview(tintView)
        p.contentView = root
        self.panel = p
        return p
    }

    public func show(rect targetRect: CGRect, config: WindowManagerConfig, accentColor: NSColor) {
        guard targetRect.width > 12, targetRect.height > 12 else { return }
        demoDismissTask?.cancel()
        generation &+= 1
        let panel = ensurePanel()
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let reduceTransparency = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency

        let insetTarget = targetRect.insetBy(dx: Self.insetAmount, dy: Self.insetAmount)
        let usesBlur = !reduceTransparency && (config.footprintStyle == .liquidGlass || config.footprintStyle == .frosted)

        // Appearance override
        switch config.footprintAppearance {
        case .system: panel.appearance = nil
        case .light: panel.appearance = NSAppearance(named: .aqua)
        case .dark: panel.appearance = NSAppearance(named: .darkAqua)
        }
        let isDark = panel.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua

        effectView.isHidden = !usesBlur
        effectView.material = config.footprintStyle == .liquidGlass ? .fullScreenUI : .hudWindow

        let rawOpacity = min(0.92, max(0.08, CGFloat(config.footprintOpacity)))
        let fillBase: NSColor
        if config.footprintStyle == .solid {
            fillBase = accentColor.withAlphaComponent(rawOpacity)
        } else if config.footprintStyle == .liquidGlass {
            fillBase = accentColor.withAlphaComponent(isDark ? max(0.16, rawOpacity * 0.65) : max(0.14, rawOpacity * 0.55))
        } else {
            fillBase = (isDark ? NSColor.white : NSColor.black).withAlphaComponent(rawOpacity * 0.40)
        }

        let borderColor: NSColor
        if config.footprintStyle == .liquidGlass {
            borderColor = accentColor.withAlphaComponent(isDark ? 0.85 : 0.78)
        } else {
            borderColor = (isDark ? NSColor.white : NSColor.darkGray).withAlphaComponent(0.65)
        }

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        tintView.layer?.backgroundColor = fillBase.cgColor
        tintView.layer?.borderColor = borderColor.cgColor
        tintView.layer?.borderWidth = max(1.5, CGFloat(config.footprintBorderWidth))
        tintView.layer?.cornerRadius = Self.cornerRadius
        panel.contentView?.layer?.cornerRadius = Self.cornerRadius
        CATransaction.commit()

        let wasVisible = panel.isVisible && panel.alphaValue > 0.05
        if !wasVisible {
            panel.setFrame(insetTarget, display: true)
            if reduceMotion {
                panel.alphaValue = 1.0
                panel.orderFrontRegardless()
            } else {
                panel.alphaValue = 0.0
                panel.orderFrontRegardless()
                NSAnimationContext.runAnimationGroup { ctx in
                    ctx.duration = 0.10
                    ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                    panel.animator().alphaValue = 1.0
                }
            }
        } else {
            let shouldAnimateFrame = config.animateFootprint && !reduceMotion
            if shouldAnimateFrame {
                NSAnimationContext.runAnimationGroup { ctx in
                    ctx.duration = 0.16
                    ctx.timingFunction = Self.decelerationCurve
                    panel.animator().setFrame(insetTarget, display: true)
                    panel.animator().alphaValue = 1.0
                }
            } else {
                panel.setFrame(insetTarget, display: true)
                panel.alphaValue = 1.0
            }
        }
    }

    public func hide(animated: Bool = true) {
        removeDemoDismissers()
        guard let panel, panel.isVisible else { return }
        generation &+= 1
        let gen = generation
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if !animated || reduceMotion {
            panel.alphaValue = 0.0
            panel.orderOut(nil)
            return
        }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.10
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 0.0
        }, completionHandler: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, self.generation == gen else { return }
                self.panel?.orderOut(nil)
            }
        })
    }

    /// Triggered from the Workspace UI header ("Simulate Preview"). Dismisses on any click or after 1.65s.
    public func showDemoPreview(config: WindowManagerConfig, accentColor: NSColor) {
        removeDemoDismissers()
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let target = WindowGeometryEngine.calculate(
            action: .leftHalf,
            context: WindowPlacementContext(currentFrame: screen.visibleFrame, visibleFrame: screen.visibleFrame),
            config: config
        )?.targetFrame ?? CGRect(
            x: screen.visibleFrame.minX + 12,
            y: screen.visibleFrame.minY + 12,
            width: screen.visibleFrame.width * 0.48,
            height: screen.visibleFrame.height - 24
        )

        show(rect: target, config: config, accentColor: accentColor)

        demoClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor [weak self] in self?.hide(animated: true) }
        }
        demoDismissTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(750))
            guard let self, !Task.isCancelled else { return }
            let nextTarget = WindowGeometryEngine.calculate(
                action: .topRight,
                context: WindowPlacementContext(currentFrame: screen.visibleFrame, visibleFrame: screen.visibleFrame),
                config: config
            )?.targetFrame ?? target
            self.show(rect: nextTarget, config: config, accentColor: accentColor)
            try? await Task.sleep(for: .milliseconds(900))
            guard !Task.isCancelled else { return }
            self.hide(animated: true)
        }
    }

    private func removeDemoDismissers() {
        demoDismissTask?.cancel()
        demoDismissTask = nil
        if let m = demoClickMonitor {
            NSEvent.removeMonitor(m)
            demoClickMonitor = nil
        }
    }
}
