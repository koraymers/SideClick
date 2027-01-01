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

    nonisolated(unsafe) private var leftDownMonitor: Any?
    nonisolated(unsafe) private var leftDragMonitor: Any?
    nonisolated(unsafe) private var leftUpMonitor: Any?
    nonisolated(unsafe) private var leftDownLocalMonitor: Any?
    nonisolated(unsafe) private var leftDragLocalMonitor: Any?
    nonisolated(unsafe) private var leftUpLocalMonitor: Any?
    private let axWriteQueue = DispatchQueue(label: "com.sideclick.window-snap-ax", qos: .userInitiated)
    private var pendingDragWrite: (frame: CGRect, target: DockWindowSnapExecutor.WindowTarget)?
    private var isAXWriteInFlight: Bool = false

    private enum DragMode {
        case move
        case resize
    }

    private var activeTarget: DockWindowSnapExecutor.WindowTarget?
    private var activeMode: DragMode?

    /// True while a Preview > Gestures & Snap Modifier+Drag session is actively holding a window.
    public var isDragActive: Bool { activeTarget != nil }
    private var dragStartCursorAppKit: CGPoint = .zero
    private var initialFrameAppKit: CGRect = .zero
    private var currentSnapZone: WindowSnapZone?
    private var currentSnapRect: CGRect?

    private var ghostPanel: NSPanel?
    private var ghostTintView: NSView?
    private var tooltipPanel: NSPanel?
    private var tooltipHostingView: NSHostingView<AnyView>?
    private var ghostGeneration: UInt64 = 0
    private var lastFrameWriteTime: TimeInterval = 0

    public init() {}

    deinit {
        if let leftDownMonitor { NSEvent.removeMonitor(leftDownMonitor) }
        if let leftDragMonitor { NSEvent.removeMonitor(leftDragMonitor) }
        if let leftUpMonitor { NSEvent.removeMonitor(leftUpMonitor) }
        if let leftDownLocalMonitor { NSEvent.removeMonitor(leftDownLocalMonitor) }
        if let leftDragLocalMonitor { NSEvent.removeMonitor(leftDragLocalMonitor) }
        if let leftUpLocalMonitor { NSEvent.removeMonitor(leftUpLocalMonitor) }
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
        leftDownLocalMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown]) { [weak self] event in
            let flags = ModifierFlags(nsEventFlags: event.modifierFlags).intersection(.allSupported)
            let loc = NSEvent.mouseLocation
            Task { @MainActor [weak self] in
                self?.handleMouseDown(flags: flags, cursorAppKit: loc)
            }
            return event
        }
        leftDragLocalMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDragged]) { [weak self] event in
            let loc = NSEvent.mouseLocation
            Task { @MainActor [weak self] in
                self?.handleMouseDragged(cursorAppKit: loc)
            }
            return event
        }
        leftUpLocalMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseUp]) { [weak self] event in
            Task { @MainActor [weak self] in
                self?.handleMouseUp()
            }
            return event
        }
    }

    private func removeMonitors() {
        if let leftDownMonitor { NSEvent.removeMonitor(leftDownMonitor); self.leftDownMonitor = nil }
        if let leftDragMonitor { NSEvent.removeMonitor(leftDragMonitor); self.leftDragMonitor = nil }
        if let leftUpMonitor { NSEvent.removeMonitor(leftUpMonitor); self.leftUpMonitor = nil }
        if let leftDownLocalMonitor { NSEvent.removeMonitor(leftDownLocalMonitor); self.leftDownLocalMonitor = nil }
        if let leftDragLocalMonitor { NSEvent.removeMonitor(leftDragLocalMonitor); self.leftDragLocalMonitor = nil }
        if let leftUpLocalMonitor { NSEvent.removeMonitor(leftUpLocalMonitor); self.leftUpLocalMonitor = nil }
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
                    showGhost(frame: rect, zone: zone, cursorAppKit: cursorAppKit, visibleFrame: screen.visibleFrame)
                } else {
                    updateTooltipPosition(cursorAppKit: cursorAppKit, visibleFrame: screen.visibleFrame)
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
                enqueueAXFrameWrite(nextFrame, to: target)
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
                enqueueAXFrameWrite(nextFrame, to: target)
            }
        }
    }

    private func enqueueAXFrameWrite(_ frame: CGRect, to target: DockWindowSnapExecutor.WindowTarget) {
        pendingDragWrite = (frame: frame, target: target)
        guard !isAXWriteInFlight else { return }
        drainNextAXFrameWrite()
    }

    private func drainNextAXFrameWrite() {
        guard let next = pendingDragWrite else {
            isAXWriteInFlight = false
            return
        }
        pendingDragWrite = nil
        isAXWriteInFlight = true
        axWriteQueue.async { [weak self] in
            DockWindowSnapExecutor.applyFrameAppKit(next.frame, to: next.target)
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isAXWriteInFlight = false
                if let queued = self.pendingDragWrite,
                   queued.target.pid == self.activeTarget?.pid {
                    self.drainNextAXFrameWrite()
                } else {
                    self.pendingDragWrite = nil
                }
            }
        }
    }

    private func handleMouseUp() {
        defer { cancelDrag() }
        guard let target = activeTarget, let snapRect = currentSnapRect else { return }
        pendingDragWrite = nil
        axWriteQueue.async {
            DockWindowSnapExecutor.applyFrameAppKit(snapRect, to: target)
        }
    }

    private func cancelDrag() {
        activeTarget = nil
        activeMode = nil
        currentSnapZone = nil
        currentSnapRect = nil
        hideGhost(animated: true)
    }

    // MARK: DockDoor-Style Snap Ghost Overlay (4pt inset, .hudWindow blur @0.55, r=12, accent@0.12 + 2pt stroke) + Cursor Tooltip

    private func showGhost(frame: CGRect, zone: WindowSnapZone, cursorAppKit: CGPoint, visibleFrame: CGRect) {
        ghostGeneration &+= 1
        let panel = ensureGhostPanel()
        let wasVisible = panel.isVisible
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let insetFrame = (frame.width > 8 && frame.height > 8) ? frame.insetBy(dx: 4, dy: 4) : frame

        if let v = ghostTintView {
            v.layer?.backgroundColor = accentColor.withAlphaComponent(0.12).cgColor
            v.layer?.borderColor = accentColor.withAlphaComponent(0.75).cgColor
        }

        if wasVisible {
            if reduceMotion {
                panel.setFrame(insetFrame, display: true)
            } else {
                NSAnimationContext.runAnimationGroup { ctx in
                    ctx.duration = 0.16
                    ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                    panel.animator().setFrame(insetFrame, display: true)
                }
            }
        } else if reduceMotion {
            panel.setFrame(insetFrame, display: true)
            panel.alphaValue = 1.0
            panel.orderFrontRegardless()
        } else {
            panel.setFrame(insetFrame, display: true)
            panel.alphaValue = 0.0
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.10
                ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                panel.animator().alphaValue = 1.0
            }
        }

        showSnapTooltip(for: zone, cursorAppKit: cursorAppKit, visibleFrame: visibleFrame)
    }

    private func showSnapTooltip(for zone: WindowSnapZone, cursorAppKit: CGPoint, visibleFrame: CGRect) {
        let panel = ensureTooltipPanel()
        let view = AnyView(DockSnapTooltipPill(zone: zone))
        if let hosting = tooltipHostingView {
            hosting.rootView = view
            hosting.layoutSubtreeIfNeeded()
        } else {
            let hosting = NSHostingView(rootView: view)
            hosting.layoutSubtreeIfNeeded()
            panel.contentView = hosting
            tooltipHostingView = hosting
        }
        let sz = tooltipHostingView?.fittingSize ?? CGSize(width: 120, height: 28)
        let origin = clampedTooltipOrigin(cursor: cursorAppKit, size: sz, visibleFrame: visibleFrame)
        panel.setFrame(NSRect(origin: origin, size: sz), display: true)
        if !panel.isVisible {
            panel.orderFrontRegardless()
        }
    }

    private func updateTooltipPosition(cursorAppKit: CGPoint, visibleFrame: CGRect) {
        guard let panel = tooltipPanel, panel.isVisible else { return }
        let origin = clampedTooltipOrigin(cursor: cursorAppKit, size: panel.frame.size, visibleFrame: visibleFrame)
        panel.setFrameOrigin(origin)
    }

    private func clampedTooltipOrigin(cursor: CGPoint, size: CGSize, visibleFrame: CGRect) -> CGPoint {
        let rawX = cursor.x + 18
        let rawY = cursor.y - 34 - size.height
        let x = min(max(rawX, visibleFrame.minX + 8), visibleFrame.maxX - 8 - size.width)
        let y = min(max(rawY, visibleFrame.minY + 8), visibleFrame.maxY - 8 - size.height)
        return CGPoint(x: x.rounded(), y: y.rounded())
    }

    private func hideGhost(animated: Bool) {
        tooltipPanel?.orderOut(nil)
        guard let panel = ghostPanel, panel.isVisible else { return }
        ghostGeneration &+= 1
        let gen = ghostGeneration
        if !animated || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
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

        let root = NSView(frame: .zero)
        root.wantsLayer = true

        let blur = NSVisualEffectView(frame: .zero)
        blur.material = .hudWindow
        blur.blendingMode = .behindWindow
        blur.state = .active
        blur.alphaValue = 0.55
        blur.wantsLayer = true
        blur.layer?.cornerRadius = 12
        blur.layer?.cornerCurve = .continuous
        blur.layer?.masksToBounds = true
        blur.autoresizingMask = [.width, .height]
        root.addSubview(blur)

        let tint = NSView(frame: .zero)
        tint.wantsLayer = true
        tint.layer?.cornerRadius = 12
        tint.layer?.cornerCurve = .continuous
        tint.layer?.borderWidth = 2.0
        tint.layer?.masksToBounds = true
        tint.autoresizingMask = [.width, .height]
        root.addSubview(tint)

        p.contentView = root
        self.ghostTintView = tint
        self.ghostPanel = p
        return p
    }

    private func ensureTooltipPanel() -> NSPanel {
        if let tooltipPanel { return tooltipPanel }
        let p = NSPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = true
        p.ignoresMouseEvents = true
        p.hidesOnDeactivate = false
        p.level = .popUpMenu
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        self.tooltipPanel = p
        return p
    }
}

/// DockDoor-style floating cursor Snap Tooltip pill with miniature `22x14pt` monitor glyph.
private struct DockSnapTooltipPill: View {
    let zone: WindowSnapZone

    var body: some View {
        DockMaterialPill(horizontalPadding: 10, verticalPadding: 6) {
            HStack(spacing: 6) {
                SnapGlyph(zone: zone)
                Text(zone.displayTitle)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
            }
        }
    }
}

private struct SnapGlyph: View {
    let zone: WindowSnapZone

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width - 4
            let h = geo.size.height - 4
            let r = highlightRect(in: CGRect(x: 2, y: 2, width: w, height: h))
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .strokeBorder(Color.secondary, lineWidth: 1.2)
                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(Color.accentColor)
                    .frame(width: r.width, height: r.height)
                    .offset(x: r.minX, y: r.minY)
            }
        }
        .frame(width: 22, height: 14)
    }

    private func highlightRect(in bounds: CGRect) -> CGRect {
        let w = bounds.width
        let h = bounds.height
        switch zone {
        case .maximize: return bounds
        case .leftHalf: return CGRect(x: bounds.minX, y: bounds.minY, width: w / 2, height: h)
        case .rightHalf: return CGRect(x: bounds.minX + w / 2, y: bounds.minY, width: w / 2, height: h)
        case .topHalf: return CGRect(x: bounds.minX, y: bounds.minY, width: w, height: h / 2)
        case .bottomHalf: return CGRect(x: bounds.minX, y: bounds.minY + h / 2, width: w, height: h / 2)
        case .topLeftQuarter: return CGRect(x: bounds.minX, y: bounds.minY, width: w / 2, height: h / 2)
        case .topRightQuarter: return CGRect(x: bounds.minX + w / 2, y: bounds.minY, width: w / 2, height: h / 2)
        case .bottomLeftQuarter: return CGRect(x: bounds.minX, y: bounds.minY + h / 2, width: w / 2, height: h / 2)
        case .bottomRightQuarter: return CGRect(x: bounds.minX + w / 2, y: bounds.minY + h / 2, width: w / 2, height: h / 2)
        case .leftThird: return CGRect(x: bounds.minX, y: bounds.minY, width: w / 3, height: h)
        case .centerThird: return CGRect(x: bounds.minX + w / 3, y: bounds.minY, width: w / 3, height: h)
        case .rightThird: return CGRect(x: bounds.minX + w * 2 / 3, y: bounds.minY, width: w / 3, height: h)
        case .leftTwoThirds: return CGRect(x: bounds.minX, y: bounds.minY, width: w * 2 / 3, height: h)
        case .rightTwoThirds: return CGRect(x: bounds.minX + w / 3, y: bounds.minY, width: w * 2 / 3, height: h)
        }
    }
}

private extension WindowSnapZone {
    var displayTitle: String {
        switch self {
        case .leftHalf: return DockPreviewStrings.text(.snapLeftHalf)
        case .rightHalf: return DockPreviewStrings.text(.snapRightHalf)
        case .topHalf: return DockPreviewStrings.text(.snapTopHalf)
        case .bottomHalf: return DockPreviewStrings.text(.snapBottomHalf)
        case .maximize: return DockPreviewStrings.text(.snapMaximize)
        case .topLeftQuarter: return "↖ " + DockPreviewStrings.text(.snapLeftHalf)
        case .topRightQuarter: return "↗ " + DockPreviewStrings.text(.snapRightHalf)
        case .bottomLeftQuarter: return "↙ " + DockPreviewStrings.text(.snapLeftHalf)
        case .bottomRightQuarter: return "↘ " + DockPreviewStrings.text(.snapRightHalf)
        case .leftThird: return "⅓ " + DockPreviewStrings.text(.snapLeftHalf)
        case .centerThird: return "⅓"
        case .rightThird: return "⅓ " + DockPreviewStrings.text(.snapRightHalf)
        case .leftTwoThirds: return "⅔ " + DockPreviewStrings.text(.snapLeftHalf)
        case .rightTwoThirds: return "⅔ " + DockPreviewStrings.text(.snapRightHalf)
        }
    }
}
