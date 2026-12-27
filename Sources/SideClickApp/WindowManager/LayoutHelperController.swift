import AppKit
import SideClickCore
import SwiftUI

/// Floating Liquid Glass chooser panel displayed in remaining open space after a snap.
/// Works purely with Accessibility (app icon + window title) and optionally upgrades to live thumbnails
/// when Screen Recording is already granted — never forcing Screen Recording permission.
@MainActor
public final class LayoutHelperController {
    private struct CandidateItem: Identifiable {
        let id: CGWindowID
        let ref: WMWindowRef
        let icon: NSImage?
        var thumbnail: CGImage?
    }

    private final class HelperPanel: NSPanel {
        override var canBecomeKey: Bool { true }
    }

    private var panel: HelperPanel?
    private var clickOutsideMonitor: Any?
    private var escMonitor: Any?
    private var thumbTask: Task<Void, Never>?
    private var sessionGeneration: UInt64 = 0
    private var items: [CandidateItem] = []
    private var targetRegion: CGRect = .zero
    private var accentColor: Color = .accentColor

    public var isVisible: Bool { panel?.isVisible == true }

    public init() {}

    deinit {
        MainActor.assumeIsolated { dismiss() }
    }

    public func present(
        afterSnapping snappedWindowID: CGWindowID,
        action: WindowManagerAction,
        in visibleFrame: CGRect,
        config: WindowManagerConfig,
        accentColor: Color,
        todoReservedWidth: CGFloat?
    ) {
        dismiss()
        guard config.isEnabled, config.layoutHelperEnabled else { return }
        guard !WindowAXBridge.isStageManagerEnabled() else { return }

        let bounds = WindowGeometryEngine.effectiveVisibleFrame(
            for: visibleFrame,
            config: config,
            isStageManagerEnabled: false,
            todoReservedWidth: todoReservedWidth
        )
        let regions = LayoutHelperRegionEngine.remainingRegions(
            for: action,
            in: bounds,
            gap: CGFloat(config.gapSizePx),
            includeDenseGrids: config.layoutHelperDenseGrids
        )
        guard let primaryRegion = regions.first, primaryRegion.width >= 220, primaryRegion.height >= 160 else {
            return
        }

        let screen = WindowAXBridge.screen(containing: primaryRegion)
        let candidates = WindowAXBridge.visibleWindows(on: screen)
            .filter { $0.windowID != snappedWindowID }
            .prefix(12)
            .map { ref in
                CandidateItem(
                    id: ref.windowID,
                    ref: ref,
                    icon: NSRunningApplication(processIdentifier: ref.pid)?.icon,
                    thumbnail: CmdTabThumbnailCaptureService.shared.cachedThumbnail(for: ref.windowID)
                )
            }
        guard !candidates.isEmpty else { return }

        self.items = Array(candidates)
        self.targetRegion = primaryRegion
        self.accentColor = accentColor
        showPanel(in: primaryRegion)

        // Load thumbnails strictly if Screen Recording is already granted
        let gen = sessionGeneration
        if CmdTabScreenRecordingPermission.hasLiveGrant() {
            let ids = self.items.map(\.id)
            thumbTask = Task { @MainActor [weak self] in
                for id in ids {
                    guard !Task.isCancelled, let self, self.sessionGeneration == gen else { return }
                    if let cg = await CmdTabThumbnailCaptureService.shared.captureThumbnail(windowID: id, maxDimension: 360) {
                        guard self.sessionGeneration == gen, !Task.isCancelled else { return }
                        if let idx = self.items.firstIndex(where: { $0.id == id }) {
                            self.items[idx].thumbnail = cg
                            self.refreshContent()
                        }
                    }
                }
            }
        }
    }

    public func dismiss() {
        sessionGeneration &+= 1
        thumbTask?.cancel()
        thumbTask = nil
        if let m = clickOutsideMonitor { NSEvent.removeMonitor(m); clickOutsideMonitor = nil }
        if let m = escMonitor { NSEvent.removeMonitor(m); escMonitor = nil }
        panel?.orderOut(nil)
        panel = nil
        items.removeAll()
    }

    private func select(item: CandidateItem) {
        let region = targetRegion
        dismiss()
        WindowAXBridge.raiseAndFocus(item.ref)
        _ = WindowAXBridge.setFrameAppKit(region, on: item.ref)
    }

    private func showPanel(in region: CGRect) {
        let cardW = min(560, max(280, region.width - 28))
        let cardH = min(440, max(220, region.height - 28))
        let panelFrame = CGRect(
            x: region.midX - cardW * 0.5,
            y: region.midY - cardH * 0.5,
            width: cardW,
            height: cardH
        )

        let p = HelperPanel(
            contentRect: panelFrame,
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
        self.panel = p
        refreshContent()
        p.orderFrontRegardless()

        clickOutsideMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            let pt = NSEvent.mouseLocation
            Task { @MainActor [weak self] in
                guard let self, let panel = self.panel else { return }
                if !panel.frame.contains(pt) { self.dismiss() }
            }
        }
        escMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            if event.keyCode == 53 { // Escape
                self?.dismiss()
                return nil
            }
            return event
        }
    }

    private func refreshContent() {
        guard let panel else { return }
        let hasScreenRec = CmdTabScreenRecordingPermission.hasLiveGrant()
        let view = LayoutHelperCardGridView(
            items: items.map { ($0.id, $0.ref.title.isEmpty ? $0.ref.appName : $0.ref.title, $0.ref.appName, $0.icon, $0.thumbnail) },
            hasScreenRecording: hasScreenRec,
            accentColor: accentColor,
            onSelect: { [weak self] id in
                guard let self, let chosen = self.items.first(where: { $0.id == id }) else { return }
                self.select(item: chosen)
            },
            onDismiss: { [weak self] in self?.dismiss() },
            onRequestThumbnails: {
                SideClickPermissionFlowBridge.shared.requestScreenRecording()
            }
        )
        let hosting = NSHostingView(rootView: view)
        hosting.frame = CGRect(origin: .zero, size: panel.frame.size)
        hosting.autoresizingMask = NSView.AutoresizingMask([.width, .height])
        panel.contentView = hosting
    }
}

private struct LayoutHelperCardGridView: View {
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    let items: [(id: CGWindowID, title: String, appName: String, icon: NSImage?, thumb: CGImage?)]
    let hasScreenRecording: Bool
    let accentColor: Color
    let onSelect: (CGWindowID) -> Void
    let onDismiss: () -> Void
    let onRequestThumbnails: () -> Void

    private var highContrast: Bool {
        colorSchemeContrast == .increased || NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "square.split.2x1")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(accentColor)
                Text(WindowManagerStrings.text(.layoutHelperTitle))
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                Button(action: onDismiss) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 15))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L10n.text(.close))
            }

            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150, maximum: 220), spacing: 10)], spacing: 10) {
                    ForEach(items, id: \.id) { item in
                        Button {
                            onSelect(item.id)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(Color.primary.opacity(0.06))
                                    if let thumb = item.thumb {
                                        Image(decorative: thumb, scale: 1.0)
                                            .resizable()
                                            .aspectRatio(contentMode: .fill)
                                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                    } else if let icon = item.icon {
                                        Image(nsImage: icon)
                                            .resizable()
                                            .scaledToFit()
                                            .frame(width: 40, height: 40)
                                    } else {
                                        Image(systemName: "macwindow")
                                            .font(.system(size: 24))
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                .frame(height: 82)
                                .clipped()

                                HStack(spacing: 6) {
                                    if let icon = item.icon {
                                        Image(nsImage: icon)
                                            .resizable()
                                            .scaledToFit()
                                            .frame(width: 14, height: 14)
                                    }
                                    Text(item.title)
                                        .font(.system(size: 11, weight: .medium))
                                        .lineLimit(1)
                                        .truncationMode(.tail)
                                }
                            }
                            .padding(8)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(Color(nsColor: .controlBackgroundColor).opacity(highContrast ? 0.98 : 0.78))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(Color(nsColor: .separatorColor), lineWidth: highContrast ? 1.5 : 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if !hasScreenRecording {
                HStack(spacing: 8) {
                    Text(WindowManagerStrings.text(.layoutHelperThumbnailsHint))
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                    Spacer(minLength: 4)
                    Button(WindowManagerStrings.text(.layoutHelperEnableThumbnails), action: onRequestThumbnails)
                        .font(.system(size: 10, weight: .medium))
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                }
            }
        }
        .padding(14)
        .background(
            VisualEffectGlassView(material: .hudWindow, blendingMode: .behindWindow)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(
                    highContrast ? Color(nsColor: .separatorColor) : Color(nsColor: .windowBackgroundColor).opacity(0.28),
                    lineWidth: highContrast ? 1.5 : 1
                )
        )
    }
}

/// Reusable NSVisualEffectView wrapper for macOS 13+ frosted / Liquid Glass panels.
public struct VisualEffectGlassView: NSViewRepresentable {
    public var material: NSVisualEffectView.Material
    public var blendingMode: NSVisualEffectView.BlendingMode

    public init(material: NSVisualEffectView.Material = .hudWindow, blendingMode: NSVisualEffectView.BlendingMode = .behindWindow) {
        self.material = material
        self.blendingMode = blendingMode
    }

    public func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = material
        v.blendingMode = blendingMode
        v.state = .active
        return v
    }

    public func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}
