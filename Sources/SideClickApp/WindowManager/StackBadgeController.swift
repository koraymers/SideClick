import AppKit
import SideClickCore
import SwiftUI

/// Dwell-triggered floating list of stacked windows sharing the same top-left slot.
@MainActor
public final class StackBadgeController {
    nonisolated(unsafe) private var dwellTimer: Timer?
    private var lastCursor: CGPoint = .zero
    private var lastMoveTime: TimeInterval = 0
    private var didFireForCurrentDwell: Bool = false
    private var panel: NSPanel?
    nonisolated(unsafe) private var clickOutsideMonitor: Any?
    private var visibilityState = StackBadgeVisibilityStateMachine()

    private var configProvider: () -> WindowManagerConfig

    public init(configProvider: @escaping () -> WindowManagerConfig) {
        self.configProvider = configProvider
    }

    deinit {
        dwellTimer?.invalidate()
        if let clickOutsideMonitor { NSEvent.removeMonitor(clickOutsideMonitor) }
    }

    public func sync(shouldRun: Bool) {
        if shouldRun && AXIsProcessTrusted() {
            if dwellTimer == nil {
                let t = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
                    MainActor.assumeIsolated { self?.tick() }
                }
                t.tolerance = 0.05
                RunLoop.main.add(t, forMode: .common)
                dwellTimer = t
            }
        } else {
            stop()
        }
    }

    public func stop() {
        dwellTimer?.invalidate()
        dwellTimer = nil
        dismiss()
    }

    public func dismiss() {
        visibilityState.reset()
        if let m = clickOutsideMonitor { NSEvent.removeMonitor(m); clickOutsideMonitor = nil }
        panel?.orderOut(nil)
        panel = nil
    }

    public func toggleManually() {
        if panel?.isVisible == true {
            dismiss()
            return
        }
        guard let focused = WindowAXBridge.focusedWindow() else { return }
        let stacked = stackedWindows(matching: focused, sameSizeOnly: configProvider().stackSameSizeOnly)
        if stacked.count > 1 {
            showPanel(for: stacked, near: CGPoint(x: focused.frameAppKit.minX + 16, y: focused.frameAppKit.maxY - 24))
        }
    }

    private func tick() {
        let pt = NSEvent.mouseLocation
        let now = CFAbsoluteTimeGetCurrent()
        if let activePanel = panel, activePanel.isVisible {
            let shouldDismiss = visibilityState.evaluatePointer(
                at: pt,
                panelFrame: activePanel.frame,
                now: now,
                leaveDelay: configProvider().stackListLeaveDelaySec
            )
            if shouldDismiss {
                dismiss()
                return
            }
            if activePanel.frame.contains(pt) { return }
        }
        if hypot(pt.x - lastCursor.x, pt.y - lastCursor.y) > 2 {
            lastCursor = pt
            lastMoveTime = now
            didFireForCurrentDwell = false
            return
        }
        guard !didFireForCurrentDwell, now - lastMoveTime >= 0.18 else {
            return
        }

        didFireForCurrentDwell = true
        guard let top = WindowAXBridge.windowUnderCursor(appKitPoint: pt) else {
            if panel?.isVisible == true { dismiss() }
            return
        }
        let nearTopLeft = pt.x >= top.frameAppKit.minX &&
            pt.x <= top.frameAppKit.minX + 52 &&
            pt.y <= top.frameAppKit.maxY &&
            pt.y >= top.frameAppKit.maxY - 52
        guard nearTopLeft else { return }
        let stacked = stackedWindows(matching: top, sameSizeOnly: configProvider().stackSameSizeOnly)
        if stacked.count >= 2 {
            showPanel(for: stacked, near: CGPoint(x: top.frameAppKit.minX + 8, y: top.frameAppKit.maxY - 36))
        }
    }

    private func stackedWindows(matching reference: WMWindowRef, sameSizeOnly: Bool) -> [WMWindowRef] {
        let screen = WindowAXBridge.screen(containing: reference.frameAppKit)
        return WindowAXBridge.visibleWindows(on: screen).filter { w in
            let sameOrigin = abs(w.frameAppKit.minX - reference.frameAppKit.minX) <= 24 &&
                             abs(w.frameAppKit.maxY - reference.frameAppKit.maxY) <= 24
            if !sameOrigin { return false }
            if sameSizeOnly {
                return abs(w.frameAppKit.width - reference.frameAppKit.width) <= 32 &&
                       abs(w.frameAppKit.height - reference.frameAppKit.height) <= 32
            }
            return true
        }
    }

    private func showPanel(for windows: [WMWindowRef], near topLeft: CGPoint) {
        dismiss()
        let width: CGFloat = 250
        let height: CGFloat = min(280, CGFloat(windows.count) * 34 + 16)
        let frame = CGRect(x: topLeft.x, y: topLeft.y - height, width: width, height: height)

        let p = NSPanel(
            contentRect: frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        p.isOpaque = false
        p.backgroundColor = .clear
        p.level = .floating
        p.hasShadow = true
        p.becomesKeyOnlyIfNeeded = true
        p.isReleasedWhenClosed = false
        p.collectionBehavior = [.transient, .ignoresCycle]

        let view = VStack(alignment: .leading, spacing: 2) {
            ForEach(windows, id: \.windowID) { ref in
                Button {
                    self.dismiss()
                    WindowAXBridge.raiseAndFocus(ref)
                } label: {
                    HStack(spacing: 8) {
                        if let icon = NSRunningApplication(processIdentifier: ref.pid)?.icon {
                            Image(nsImage: icon)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 16, height: 16)
                        }
                        Text(ref.title.isEmpty ? ref.appName : ref.title)
                            .font(.system(size: 12, weight: .medium))
                            .lineLimit(1)
                            .truncationMode(.tail)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .contentShape(SwiftUI.Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(6)
        .background(
            SCVisualEffectView(material: .hudWindow, blendingMode: .behindWindow, state: .active)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.white.opacity(0.22), lineWidth: 1)
        )

        p.contentView = NSHostingView(rootView: view)
        p.orderFrontRegardless()
        self.panel = p

        clickOutsideMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            let pt = NSEvent.mouseLocation
            Task { @MainActor [weak self] in
                guard let self, let panel = self.panel else { return }
                // Classify click against the live pointer location at click time so returning before next tick never dismisses.
                if self.visibilityState.handleClick(at: pt, panelFrame: panel.frame) {
                    self.dismiss()
                }
            }
        }
    }
}
