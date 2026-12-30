import AppKit
import SideClickCore
import SwiftUI

/// Click-through floating indicator anchored to the resting Dock edge behind the active app icon.
/// Glides `180ms` on app switch, hides in `0ms` on autohide / fullscreen / agent apps, and reveals with `120ms` fade.
@MainActor
public final class ActiveAppDockIndicatorController {
    private var panel: NSPanel?
    private var indicatorView: NSView?
    nonisolated(unsafe) private var presentationObservation: NSKeyValueObservation?
    nonisolated(unsafe) private var workspaceActivateObserver: NSObjectProtocol?
    nonisolated(unsafe) private var screenParamsObserver: NSObjectProtocol?

    private var activeConfig: DockActiveIndicatorConfig = DockActiveIndicatorConfig()
    private var accentColor: NSColor = .controlAccentColor
    private var anchorProvider: ((String) -> DockActiveAppAnchor?)?
    private var isEnabled: Bool = false
    private var transitionGeneration: UInt64 = 0

    public init() {}

    deinit {
        presentationObservation?.invalidate()
        if let workspaceActivateObserver { NSWorkspace.shared.notificationCenter.removeObserver(workspaceActivateObserver) }
        if let screenParamsObserver { NotificationCenter.default.removeObserver(screenParamsObserver) }
    }

    public func sync(
        parentEnabled: Bool,
        config: DockActiveIndicatorConfig,
        accentColor: NSColor,
        anchorProvider: @escaping (String) -> DockActiveAppAnchor?
    ) {
        self.activeConfig = config
        self.accentColor = accentColor
        self.anchorProvider = anchorProvider
        self.isEnabled = parentEnabled && config.isEnabled

        if isEnabled {
            installObserversIfNeeded()
            refreshIndicator(animated: false)
        } else {
            removeObservers()
            hideImmediately()
        }
    }

    public func stop() {
        isEnabled = false
        removeObservers()
        hideImmediately()
    }

    public func refreshIndicator(animated: Bool = true) {
        guard isEnabled else {
            hideImmediately()
            return
        }

        // Instant 0ms hide when Dock autohides or app is fullscreen
        if DockCoordinateSpace.isDockAutoHideEnabled() {
            hideImmediately()
            return
        }
        let opts = NSApp.currentSystemPresentationOptions
        if activeConfig.hideInFullscreen && (opts.contains(.fullScreen) || opts.contains(.autoHideDock)) {
            hideImmediately()
            return
        }

        guard let front = NSWorkspace.shared.frontmostApplication,
              front.activationPolicy == .regular,
              let bundleID = front.bundleIdentifier,
              let anchor = anchorProvider?(bundleID) else {
            hideImmediately()
            return
        }

        let edgeOffset: CGFloat = (anchor.dockEdge == .bottom) ? 4.0 : 2.0
        let targetFrame = DockPreviewGeometryEngine.activeIndicatorFrame(
            iconFrame: anchor.iconFrame,
            restingEdgeCoord: anchor.restingEdgeCoord,
            dockEdge: anchor.dockEdge,
            style: activeConfig.style,
            thickness: CGFloat(activeConfig.thicknessPt),
            length: CGFloat(activeConfig.lengthPt),
            edgeInset: edgeOffset
        )

        let p = ensurePanel()
        let color = activeConfig.useAccentColor ? accentColor : NSColor.labelColor.withAlphaComponent(0.85)
        if let v = indicatorView {
            v.layer?.backgroundColor = color.cgColor
            let radius = min(targetFrame.width, targetFrame.height) / 2.0
            v.layer?.cornerRadius = radius
            v.frame = NSRect(origin: .zero, size: targetFrame.size)
        }

        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if !p.isVisible {
            transitionGeneration &+= 1
            let gen = transitionGeneration
            if reduceMotion {
                p.setFrame(targetFrame, display: true)
                p.alphaValue = 1.0
                p.orderFrontRegardless()
            } else {
                // DockDoor widen-from-center reveal (0.25s easeOut)
                let collapsedFrame: CGRect
                if anchor.dockEdge == .bottom {
                    collapsedFrame = CGRect(x: targetFrame.midX, y: targetFrame.minY, width: 0, height: targetFrame.height)
                } else {
                    collapsedFrame = CGRect(x: targetFrame.minX, y: targetFrame.midY, width: targetFrame.width, height: 0)
                }
                p.setFrame(collapsedFrame, display: true)
                p.alphaValue = 1.0
                p.orderFrontRegardless()
                NSAnimationContext.runAnimationGroup { ctx in
                    ctx.duration = 0.25
                    ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                    p.animator().setFrame(targetFrame, display: true)
                } completionHandler: { [weak self] in
                    Task { @MainActor [weak self] in
                        guard let self, self.transitionGeneration == gen else { return }
                        self.panel?.setFrame(targetFrame, display: true)
                    }
                }
            }
        } else if animated && !reduceMotion {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.25
                ctx.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                p.animator().setFrame(targetFrame, display: true)
            }
        } else {
            p.setFrame(targetFrame, display: true)
            p.alphaValue = 1.0
        }
    }

    public func hideImmediately() {
        transitionGeneration &+= 1
        panel?.orderOut(nil)
        panel?.alphaValue = 1.0
    }

    private func installObserversIfNeeded() {
        if workspaceActivateObserver == nil {
            workspaceActivateObserver = NSWorkspace.shared.notificationCenter.addObserver(
                forName: NSWorkspace.didActivateApplicationNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.refreshIndicator(animated: true)
                }
            }
        }
        if screenParamsObserver == nil {
            screenParamsObserver = NotificationCenter.default.addObserver(
                forName: NSApplication.didChangeScreenParametersNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.refreshIndicator(animated: false)
                }
            }
        }
        if presentationObservation == nil {
            presentationObservation = NSApp.observe(\.currentSystemPresentationOptions, options: [.new]) { [weak self] _, _ in
                Task { @MainActor [weak self] in
                    self?.refreshIndicator(animated: false)
                }
            }
        }
    }

    private func removeObservers() {
        if let workspaceActivateObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(workspaceActivateObserver)
            self.workspaceActivateObserver = nil
        }
        if let screenParamsObserver {
            NotificationCenter.default.removeObserver(screenParamsObserver)
            self.screenParamsObserver = nil
        }
        presentationObservation?.invalidate()
        presentationObservation = nil
    }

    private func ensurePanel() -> NSPanel {
        if let panel { return panel }
        let p = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 24, height: 4),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.ignoresMouseEvents = true
        p.hidesOnDeactivate = false
        p.level = .statusBar
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]

        let view = NSView(frame: p.contentView?.bounds ?? .zero)
        view.wantsLayer = true
        view.layer?.cornerRadius = 2
        view.layer?.masksToBounds = true
        p.contentView = view
        self.indicatorView = view
        self.panel = p
        return p
    }
}
