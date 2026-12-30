import AppKit
import QuartzCore
import SideClickCore

/// Non-activating frosted / Liquid Glass footprint preview overlay with animated transitions
/// and an exterior-only cutout shadow layer so transparent interiors stay crystal clear.
@MainActor
public final class FootprintPreviewController {
    private static let shadowPadding: CGFloat = 72
    private static let cornerRadius: CGFloat = 14
    private static let decelerationCurve = CAMediaTimingFunction(controlPoints: 1.0 / 3.0, 1.0, 2.0 / 3.0, 1.0)

    private var panel: NSPanel?
    private let surface = NSView()
    private let effectView = NSVisualEffectView()
    private let borderLayer = CAShapeLayer()
    private let shadowHost = NSView()
    private let shadowContainer = CALayer()
    private let shadowShape = CALayer()
    private let shadowCutout = CAShapeLayer()

    private var generation: UInt64 = 0
    nonisolated(unsafe) private var demoDismissTask: Task<Void, Never>?
    nonisolated(unsafe) private var demoClickMonitor: Any?
    nonisolated(unsafe) private var demoLocalClickMonitor: Any?

    public var isVisible: Bool { panel?.isVisible == true }

    public init() {
        setupLayers()
    }

    deinit {
        demoDismissTask?.cancel()
        if let demoClickMonitor { NSEvent.removeMonitor(demoClickMonitor) }
        if let demoLocalClickMonitor { NSEvent.removeMonitor(demoLocalClickMonitor) }
    }

    private func setupLayers() {
        surface.wantsLayer = true
        surface.layer?.cornerRadius = Self.cornerRadius
        surface.layer?.masksToBounds = true

        effectView.wantsLayer = true
        effectView.blendingMode = .behindWindow
        effectView.state = .active
        effectView.material = .hudWindow
        effectView.autoresizingMask = [.width, .height]
        surface.addSubview(effectView)

        borderLayer.zPosition = 2
        borderLayer.fillColor = NSColor.clear.cgColor
        surface.layer?.addSublayer(borderLayer)

        shadowHost.wantsLayer = true
        for layer in [shadowContainer, shadowShape, shadowCutout] {
            layer.anchorPoint = .zero
            layer.position = .zero
        }
        shadowCutout.fillRule = .evenOdd
        shadowShape.shadowColor = NSColor.black.cgColor
        shadowShape.shadowRadius = 26
        shadowShape.shadowOffset = CGSize(width: 0, height: -8)
        shadowContainer.addSublayer(shadowShape)
        shadowContainer.mask = shadowCutout
        shadowHost.layer?.addSublayer(shadowContainer)
    }

    private func ensurePanel() -> NSPanel {
        if let panel { return panel }
        let p = NSPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.level = .modalPanel
        p.ignoresMouseEvents = true
        p.isReleasedWhenClosed = false
        p.animationBehavior = .none
        p.collectionBehavior = [.transient, .ignoresCycle, .canJoinAllSpaces]

        let root = NSView(frame: .zero)
        root.wantsLayer = true
        root.layer?.opacity = 0
        root.addSubview(shadowHost)
        root.addSubview(surface)
        p.contentView = root
        self.panel = p
        return p
    }

    public func show(rect targetRect: CGRect, config: WindowManagerConfig, accentColor: NSColor, cancelDemo: Bool = true) {
        if cancelDemo {
            removeDemoDismissers()
        }
        generation &+= 1
        let panel = ensurePanel()
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let reduceTransparency = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency

        let usesBlur = !reduceTransparency && (config.footprintStyle == .liquidGlass || config.footprintStyle == .frosted)
        let screen = WindowAXBridge.screen(containing: targetRect) ?? NSScreen.main ?? NSScreen.screens.first
        let hostFrame = (screen?.frame ?? targetRect).union(targetRect).insetBy(dx: -Self.shadowPadding, dy: -Self.shadowPadding)

        let wasVisible = panel.isVisible && (panel.contentView?.layer?.opacity ?? 0) > 0.05
        if panel.frame != hostFrame {
            panel.setFrame(hostFrame, display: false)
            shadowHost.frame = NSRect(origin: .zero, size: hostFrame.size)
        }

        // Appearance styling
        switch config.footprintAppearance {
        case .system: panel.appearance = nil
        case .light: panel.appearance = NSAppearance(named: .aqua)
        case .dark: panel.appearance = NSAppearance(named: .darkAqua)
        }
        let isDark = panel.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        effectView.isHidden = !usesBlur
        effectView.material = config.footprintStyle == .liquidGlass ? .fullScreenUI : .hudWindow
        shadowHost.isHidden = !usesBlur

        let tintAlpha = min(0.92, max(0.05, CGFloat(config.footprintOpacity)))
        let fillBase: NSColor
        if config.footprintStyle == .solid {
            fillBase = accentColor.withAlphaComponent(tintAlpha)
        } else if config.footprintStyle == .liquidGlass {
            fillBase = (isDark ? NSColor.white : accentColor).withAlphaComponent(isDark ? tintAlpha * 0.35 : tintAlpha * 0.45)
        } else {
            fillBase = (isDark ? NSColor.black : NSColor.white).withAlphaComponent(tintAlpha * 0.65)
        }
        surface.layer?.backgroundColor = fillBase.cgColor

        let strokeColor: NSColor
        if config.footprintStyle == .liquidGlass {
            strokeColor = (isDark ? NSColor.white : accentColor).withAlphaComponent(isDark ? 0.55 : 0.65)
        } else {
            strokeColor = (isDark ? NSColor.lightGray : NSColor.darkGray).withAlphaComponent(0.45)
        }
        borderLayer.strokeColor = strokeColor.cgColor
        borderLayer.lineWidth = CGFloat(max(0, config.footprintBorderWidth))
        shadowShape.shadowOpacity = isDark ? 0.55 : 0.34

        let localRect = targetRect.offsetBy(dx: -hostFrame.minX, dy: -hostFrame.minY)
        let animDuration: TimeInterval = (config.animateFootprint && !reduceMotion && wasVisible) ? 0.16 : 0

        if !wasVisible {
            panel.orderFrontRegardless()
            applyGeometry(localRect, duration: 0)
            animateOpacity(to: 1.0, duration: reduceMotion ? 0 : 0.12)
        } else {
            applyGeometry(localRect, duration: animDuration)
            animateOpacity(to: 1.0, duration: 0.08)
        }
    }

    public func hide(animated: Bool = true) {
        removeDemoDismissers()
        guard let panel, panel.isVisible else { return }
        generation &+= 1
        let gen = generation
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let dur: TimeInterval = (animated && !reduceMotion) ? 0.12 : 0
        animateOpacity(to: 0.0, duration: dur) { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.generation == gen else { return }
                self.panel?.orderOut(nil)
            }
        }
    }

    /// Triggered from the Workspace UI header ("Simulate Preview"). Dismisses on any click or after 1.6s.
    public func showDemoPreview(config: WindowManagerConfig, accentColor: NSColor) {
        removeDemoDismissers()
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let target = WindowGeometryEngine.calculate(
            action: .leftHalf,
            context: WindowPlacementContext(currentFrame: screen.visibleFrame, visibleFrame: screen.visibleFrame),
            config: config
        )?.targetFrame ?? CGRect(x: screen.visibleFrame.minX + 12, y: screen.visibleFrame.minY + 12, width: screen.visibleFrame.width * 0.48, height: screen.visibleFrame.height - 24)

        show(rect: target, config: config, accentColor: accentColor)

        demoClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor [weak self] in self?.hide(animated: true) }
        }
        demoLocalClickMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            self?.hide(animated: true)
            return event
        }
        demoDismissTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(750))
            guard let self, !Task.isCancelled else { return }
            let nextTarget = WindowGeometryEngine.calculate(
                action: .topRight,
                context: WindowPlacementContext(currentFrame: screen.visibleFrame, visibleFrame: screen.visibleFrame),
                config: config
            )?.targetFrame ?? target
            self.show(rect: nextTarget, config: config, accentColor: accentColor, cancelDemo: false)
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
        if let lm = demoLocalClickMonitor {
            NSEvent.removeMonitor(lm)
            demoLocalClickMonitor = nil
        }
    }

    private func applyGeometry(_ localRect: CGRect, duration: TimeInterval) {
        let localBounds = CGRect(origin: .zero, size: localRect.size)
        let radius = min(Self.cornerRadius, min(localRect.width, localRect.height) * 0.5)
        let borderRect = localBounds.insetBy(dx: borderLayer.lineWidth * 0.5, dy: borderLayer.lineWidth * 0.5)
        let borderPath = CGPath(roundedRect: borderRect, cornerWidth: radius, cornerHeight: radius, transform: nil)

        let targetCenter = CGPoint(x: localRect.midX, y: localRect.midY)
        if let surfaceLayer = surface.layer {
            surfaceLayer.anchorPoint = CGPoint(x: 0.5, y: 0.5)
            animateLayer(surfaceLayer, keyPath: "position", to: NSValue(point: targetCenter), duration: duration)
            animateLayer(surfaceLayer, keyPath: "bounds", to: NSValue(rect: localBounds), duration: duration)
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        surface.frame = localRect
        effectView.frame = localBounds
        borderLayer.frame = localBounds
        CATransaction.commit()
        animateLayer(borderLayer, keyPath: "path", to: borderPath, duration: duration)

        let pad = Self.shadowPadding
        let sBounds = CGRect(x: 0, y: 0, width: localRect.width + 2 * pad, height: localRect.height + 2 * pad)
        let panelRect = CGRect(x: pad, y: pad, width: localRect.width, height: localRect.height)
        let outline = CGPath(roundedRect: panelRect, cornerWidth: radius, cornerHeight: radius, transform: nil)
        let cutout = CGMutablePath()
        cutout.addRect(sBounds)
        cutout.addPath(outline)

        animateLayer(shadowContainer, keyPath: "position", to: NSValue(point: CGPoint(x: localRect.minX - pad, y: localRect.minY - pad)), duration: duration)
        animateLayer(shadowContainer, keyPath: "bounds", to: NSValue(rect: sBounds), duration: duration)
        animateLayer(shadowShape, keyPath: "bounds", to: NSValue(rect: sBounds), duration: duration)
        animateLayer(shadowShape, keyPath: "shadowPath", to: outline, duration: duration)
        animateLayer(shadowCutout, keyPath: "bounds", to: NSValue(rect: sBounds), duration: duration)
        animateLayer(shadowCutout, keyPath: "path", to: cutout, duration: duration)
    }

    private func animateLayer(_ layer: CALayer?, keyPath: String, to value: Any, duration: TimeInterval) {
        guard let layer else { return }
        let animKey = "wm.footprint." + keyPath
        let current = layer.presentation()?.value(forKeyPath: keyPath) ?? layer.value(forKeyPath: keyPath)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.setValue(value, forKeyPath: keyPath)
        layer.removeAnimation(forKey: animKey)
        if duration > 0 {
            let anim = CABasicAnimation(keyPath: keyPath)
            anim.fromValue = current
            anim.toValue = value
            anim.duration = duration
            anim.timingFunction = Self.decelerationCurve
            layer.add(anim, forKey: animKey)
        }
        CATransaction.commit()
    }

    private func animateOpacity(to opacity: Float, duration: TimeInterval, completion: (() -> Void)? = nil) {
        guard let layer = panel?.contentView?.layer else {
            completion?()
            return
        }
        let current = layer.presentation()?.opacity ?? layer.opacity
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.removeAnimation(forKey: "wm.footprint.opacity")
        layer.opacity = opacity
        if duration > 0, abs(current - opacity) > 0.005 {
            CATransaction.setCompletionBlock { completion?() }
            let anim = CABasicAnimation(keyPath: "opacity")
            anim.fromValue = current
            anim.toValue = opacity
            anim.duration = duration
            anim.timingFunction = Self.decelerationCurve
            layer.add(anim, forKey: "wm.footprint.opacity")
            CATransaction.commit()
        } else {
            CATransaction.commit()
            completion?()
        }
    }
}
