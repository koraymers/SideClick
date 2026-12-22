import AppKit
import SideClickCore
import SwiftUI

/// Ekranın alt orta kısmında ~1 saniye süreyle görünen, odak çalmayan ve tıklamaları geçiren
/// buzlu cam Mini OSD (HUD) bildirim penceresi yöneticisi.
@MainActor
public final class OSDHudController {
    private var panel: NSPanel?
    private var dismissTask: Task<Void, Never>?

    public init() {}

    public func show(_ notification: OSDHudNotification, theme: ThemeConfig) {
        dismissTask?.cancel()
        dismissTask = nil

        let hudView = OSDHudPillView(notification: notification, theme: theme)
        let hostingView = NSHostingView(rootView: hudView)
        hostingView.translatesAutoresizingMaskIntoConstraints = false
        let fittingSize = hostingView.fittingSize
        let panelWidth = max(230, min(520, fittingSize.width + 8))
        let panelHeight = max(54, min(104, fittingSize.height + 8))

        let wasVisible = panel?.isVisible == true && (panel?.alphaValue ?? 0) > 0.05
        let activePanel = ensurePanel(size: NSSize(width: panelWidth, height: panelHeight))
        activePanel.contentView = hostingView
        activePanel.setContentSize(NSSize(width: panelWidth, height: panelHeight))
        positionBottomCenter(activePanel, size: NSSize(width: panelWidth, height: panelHeight))

        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if reduceMotion || wasVisible {
            activePanel.alphaValue = 1.0
            activePanel.orderFrontRegardless()
        } else {
            activePanel.alphaValue = 0.0
            activePanel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { context in
                context.duration = SideClickTokens.Motion.osdEnterDuration
                context.timingFunction = CAMediaTimingFunction(controlPoints: 0.23, 1.0, 0.32, 1.0)
                activePanel.animator().alphaValue = 1.0
            }
        }

        let announcementParts = [notification.title, notification.subtitle].compactMap { value -> String? in
            guard let value, !value.isEmpty else { return nil }
            return value
        }
        if !announcementParts.isEmpty {
            NSAccessibility.post(
                element: NSApp as Any,
                notification: .announcementRequested,
                userInfo: [
                    .announcement: announcementParts.joined(separator: ". "),
                    .priority: NSAccessibilityPriorityLevel.high.rawValue
                ]
            )
        }

        let holdDuration = notification.durationSeconds
        dismissTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(Int((holdDuration * 1000).rounded())))
            guard !Task.isCancelled else { return }
            self?.dismiss(animated: !reduceMotion)
        }
    }

    public func dismiss(animated: Bool = true) {
        dismissTask?.cancel()
        dismissTask = nil
        guard let activePanel = panel else { return }

        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if !animated || reduceMotion {
            activePanel.orderOut(nil)
            return
        }

        NSAnimationContext.runAnimationGroup({ context in
            context.duration = SideClickTokens.Motion.osdExitDuration
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.23, 1.0, 0.32, 1.0)
            activePanel.animator().alphaValue = 0.0
        }, completionHandler: { [weak activePanel] in
            Task { @MainActor in
                if activePanel?.alphaValue == 0.0 {
                    activePanel?.orderOut(nil)
                }
            }
        })
    }

    private func ensurePanel(size: NSSize) -> NSPanel {
        if let existing = panel {
            return existing
        }
        let created = NSPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        created.isFloatingPanel = true
        created.level = .statusBar
        created.isOpaque = false
        created.backgroundColor = .clear
        created.hasShadow = true
        created.ignoresMouseEvents = true
        created.hidesOnDeactivate = false
        created.collectionBehavior = [
            .canJoinAllSpaces,
            .stationary,
            .ignoresCycle,
            .fullScreenAuxiliary
        ]
        self.panel = created
        return created
    }

    private func positionBottomCenter(_ panel: NSPanel, size: NSSize) {
        let mouseLoc = NSEvent.mouseLocation
        let targetScreen = NSScreen.screens.first(where: { NSMouseInRect(mouseLoc, $0.frame, false) })
            ?? NSScreen.main
            ?? NSScreen.screens.first
        guard let screen = targetScreen else { return }

        let visible = screen.visibleFrame
        let originX = visible.midX - (size.width / 2.0)
        let originY = visible.minY + 64.0
        panel.setFrameOrigin(NSPoint(x: originX.rounded(), y: originY.rounded()))
    }
}

private struct OSDHudPillView: View {
    let notification: OSDHudNotification
    let theme: ThemeConfig

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    private var tokens: SideClickTokens {
        SideClickTokens.resolve(
            theme: theme,
            colorScheme: colorScheme,
            contrast: contrast
        )
    }

    private var toneColor: Color {
        switch notification.tone {
        case .accent: return tokens.accent
        case .positive: return tokens.statusPositive
        case .warning: return tokens.statusWarning
        case .neutral: return Color.secondary
        }
    }

    private var blurAppearanceName: NSAppearance.Name? {
        switch theme.surfaceStyle {
        case .frostedGlass, .classicSystem:
            return nil
        case .frostedDark:
            return .darkAqua
        case .frostedLight:
            return .aqua
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(toneColor.opacity(0.22))
                    .frame(width: 34, height: 34)
                Image(systemName: notification.symbolName)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(toneColor)
            }
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(notification.title)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                if let subtitle = notification.subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
        }
        .padding(.leading, 12)
        .padding(.trailing, 18)
        .padding(.vertical, 10)
        .background {
            ZStack {
                if !NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency && theme.surfaceStyle.usesFrostedBlur {
                    VisualEffectBlurView(
                        material: .hudWindow,
                        blendingMode: .behindWindow,
                        isActive: true,
                        appearanceName: blurAppearanceName
                    )
                    Capsule()
                        .fill(tokens.surfaceCardElevated.opacity(colorScheme == .dark ? 0.72 : 0.82))
                } else {
                    Capsule()
                        .fill(tokens.surfaceCardElevated)
                }
            }
            .clipShape(Capsule())
        }
        .overlay {
            Capsule()
                .stroke(
                    LinearGradient(
                        colors: [
                            toneColor.opacity(tokens.isHighContrast ? 0.95 : 0.65),
                            tokens.isHighContrast
                                ? Color.primary.opacity(0.55)
                                : Color.white.opacity(colorScheme == .dark ? 0.16 : 0.45)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: tokens.isHighContrast ? 1.8 : 1.2
                )
        }
        .padding(4)
        .preferredColorScheme(theme.preferredColorScheme)
    }
}
