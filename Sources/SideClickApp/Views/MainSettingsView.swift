import AppKit
import SideClickCore
import SwiftUI

/// SideClick v2.0 Studio iki bölmeli ana pencere:
/// Düz 208pt sol stüdyo rayı (6 çalışma alanı — ileride 7. `Touchpad` alanı için genişletilebilir)
/// + ferah çalışma alanı kanvası.
struct MainSettingsView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.openWindow) private var openWindow
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @State private var hoveredWorkspace: StudioWorkspace?

    private var theme: ThemeConfig {
        appState.config.theme
    }

    private var tokens: SideClickTokens {
        SideClickTokens.resolve(theme: theme, colorScheme: colorScheme, contrast: colorSchemeContrast)
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebarRail
                .frame(width: 212)

            Rectangle()
                .fill(tokens.borderSubtle)
                .frame(width: 1)

            workspaceContent
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(tokens.surfaceCanvas)
        }
        .onAppear {
            appState.refreshPermissions()
        }
        .onChange(of: appState.monitorOpenRequestCount) { _ in
            DockVisibilityController.showInDock()
            openWindow(id: SideClickWindowID.monitor)
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    // MARK: - Flat Studio Left Rail (212pt)

    private var sidebarRail: some View {
        VStack(spacing: 0) {
            brandHeader
                .padding(.horizontal, 14)
                .padding(.top, 16)
                .padding(.bottom, 18)

            VStack(spacing: 3) {
                ForEach(StudioWorkspace.allCases) { ws in
                    workspaceNavRow(for: ws)
                }
            }
            .padding(.horizontal, 10)

            Spacer(minLength: 12)

            deviceStatusCard
                .padding(.horizontal, 12)
                .padding(.bottom, 10)

            footerStrip
                .padding(.horizontal, 14)
                .padding(.bottom, 12)
        }
        .background(tokens.surfaceRail)
    }

    private var brandHeader: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(tokens.accent)
                    .frame(width: 28, height: 28)
                Image(systemName: "computermouse.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(tokens.onAccent)
            }
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 0) {
                Text(L10n.text(.appName))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(tokens.textPrimary)
                    .lineLimit(1)
                Text(SideClickTokens.formattedAppVersion)
                    .font(.system(size: 11).monospacedDigit())
                    .foregroundStyle(tokens.textMuted)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)
        }
    }

    private func workspaceNavRow(for ws: StudioWorkspace) -> some View {
        let isSelected = (appState.selectedWorkspace == ws)
        let isHovered = (hoveredWorkspace == ws)
        let needsPermission = (ws == .settings && !appState.permissionStatus.minimumGranted)

        return Button {
            // Do NOT animate sidebar route body switches (remove-animations guardrail)
            appState.selectedWorkspace = ws
        } label: {
            HStack(spacing: 10) {
                Image(systemName: ws.iconName)
                    .font(.system(size: 14, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? tokens.accentText : tokens.textSecondary)
                    .frame(width: 18, height: 18)
                    .accessibilityHidden(true)

                Text(ws.title)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? tokens.textPrimary : tokens.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.tail)

                Spacer(minLength: 0)

                if needsPermission {
                    Circle()
                        .fill(tokens.statusWarningText)
                        .frame(width: 6, height: 6)
                        .accessibilityLabel(StudioV2Strings.text(.setupNeeded))
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(
                        isSelected
                            ? tokens.accentSoft
                            : (isHovered ? tokens.surfaceControl : Color.clear)
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            hoveredWorkspace = hovering ? ws : (hoveredWorkspace == ws ? nil : hoveredWorkspace)
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityValue(needsPermission ? StudioV2Strings.text(.setupNeeded) : "")
    }

    private var deviceStatusCard: some View {
        let status = deviceStatusPresentation

        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Circle()
                    .fill(status.color)
                    .frame(width: 6, height: 6)
                    .accessibilityHidden(true)
                Text(status.label)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(status.textColor)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Button {
                    appState.togglePaused()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: appState.config.isPaused ? "play.fill" : "pause.fill")
                            .font(.system(size: 9, weight: .bold))
                        Text(appState.config.isPaused ? StudioV2Strings.text(.resumeShort) : StudioV2Strings.text(.pauseShort))
                            .font(.system(size: 11, weight: .medium))
                    }
                    .foregroundStyle(tokens.textPrimary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(tokens.surfaceControl)
                    )
                }
                .buttonStyle(.plain)
                .disabled(!appState.permissionStatus.minimumGranted)
                .accessibilityLabel(appState.config.isPaused ? L10n.text(.menuResume) : L10n.text(.menuPause))
            }

            Text(appState.detectedPrimaryMouse?.productName ?? StudioV2Strings.text(.noExternalMouse))
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(tokens.textPrimary)
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .padding(11)
        .background(
            RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous)
                .fill(tokens.surfaceCard)
        )
        .overlay {
            RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous)
                .stroke(tokens.borderSubtle, lineWidth: 1)
        }
    }

    private var footerStrip: some View {
        HStack(spacing: 8) {
            Button {
                if let url = DeveloperContact.buyMeACoffeeURL {
                    NSWorkspace.shared.open(url)
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "cup.and.saucer.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color(red: 0.12, green: 0.09, blue: 0.02))
                        .frame(width: 24, height: 22)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(Color(red: 1.0, green: 0.84, blue: 0.10))
                        )
                    Text(StudioV2Strings.text(.localOnlyBadge))
                        .font(.system(size: 11))
                        .foregroundStyle(tokens.textMuted)
                        .lineLimit(1)
                }
            }
            .buttonStyle(.plain)
            .help(L10n.text(.buyMeACoffeeTooltip))
            .accessibilityLabel(L10n.text(.buyMeACoffeeTooltip))

            Spacer(minLength: 0)
        }
    }

    private var deviceStatusPresentation: (label: String, color: Color, textColor: Color) {
        if !appState.permissionStatus.minimumGranted {
            return (StudioV2Strings.text(.setupNeeded), tokens.statusWarning, tokens.statusWarningText)
        }
        if appState.config.isPaused {
            return (L10n.text(.paused), tokens.textMuted, tokens.textSecondary)
        }
        if appState.tapState == .running {
            return (L10n.text(.active), tokens.statusPositive, tokens.statusPositiveText)
        }
        return (L10n.text(.paused), tokens.statusDanger, tokens.statusDangerText)
    }

    // MARK: - Detail Workspace Content

    @ViewBuilder
    private var workspaceContent: some View {
        switch appState.selectedWorkspace {
        case .buttons:
            MappingsListView()
        case .pointAndScroll:
            PointAndScrollWorkspaceView()
        case .appWheel:
            RadialLauncherSettingsView()
        case .automations:
            AutomationsWorkspaceView()
        case .focusAndShield:
            FocusAndShieldWorkspaceView()
        case .macConsole:
            MacConsoleWorkspaceView()
        case .textBar:
            TextBarWorkspaceView()
        case .settings:
            StudioSettingsWorkspaceView()
        }
    }
}
