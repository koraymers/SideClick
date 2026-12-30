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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hoveredWorkspace: StudioWorkspace?
    @State private var hasMountedStatusCard = false
    @State private var isPauseButtonHovered = false

    private enum DeviceStatusTier: Equatable {
        case setupNeeded
        case active
        case paused
        case stopped
    }

    private var deviceStatusTier: DeviceStatusTier {
        if !appState.permissionStatus.minimumGranted { return .setupNeeded }
        if appState.config.isPaused { return .paused }
        if appState.tapState == .running { return .active }
        return .stopped
    }

    private var statusColorAnim: Animation? {
        guard hasMountedStatusCard else { return nil }
        return SideClickTokens.Motion.resolve(SideClickTokens.Motion.snappy, reduceMotion: reduceMotion, opacityFallback: 0.12)
    }

    private var statusIconAnim: Animation? {
        guard hasMountedStatusCard else { return nil }
        return SideClickTokens.Motion.resolve(SideClickTokens.Motion.gentle, reduceMotion: reduceMotion, opacityFallback: 0.12)
    }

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

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 3) {
                    ForEach(StudioWorkspace.allCases) { ws in
                        workspaceNavRow(for: ws)
                    }
                }
                .padding(.horizontal, 10)
            }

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
                    .foregroundStyle(tokens.textSecondary)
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
                        .accessibilityHidden(true)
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
        let mouseName = appState.detectedPrimaryMouse?.productName ?? StudioV2Strings.text(.noExternalMouse)
        let isControlsEnabled = appState.permissionStatus.minimumGranted
        let showPaused = isControlsEnabled && appState.config.isPaused

        return VStack(alignment: .leading, spacing: 0) {
            // Tier 1: Status dot + full single-line status label (clickable when setup is needed)
            if !isControlsEnabled {
                Button {
                    SideClickPermissionFlowBridge.shared.requestAccessibility()
                } label: {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(status.color)
                            .frame(width: 6, height: 6)
                            .animation(statusColorAnim, value: deviceStatusTier)
                            .accessibilityHidden(true)

                        Text(status.label)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(status.textColor)
                            .contentTransition(.opacity)
                            .animation(statusColorAnim, value: deviceStatusTier)
                            .lineLimit(1)

                        Spacer(minLength: 4)

                        Image(systemName: "arrow.up.forward")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(status.textColor.opacity(0.85))
                            .accessibilityHidden(true)
                    }
                    .frame(minHeight: 24)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(L10n.text(.mappingsOpenPermissions))
                .accessibilityLabel(status.label)
                .accessibilityHint(L10n.text(.mappingsOpenPermissions))
            } else {
                HStack(spacing: 6) {
                    Circle()
                        .fill(status.color)
                        .frame(width: 6, height: 6)
                        .animation(statusColorAnim, value: deviceStatusTier)
                        .accessibilityHidden(true)

                    Text(status.label)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(status.textColor)
                        .contentTransition(.opacity)
                        .animation(statusColorAnim, value: deviceStatusTier)
                        .lineLimit(1)

                    Spacer(minLength: 0)
                }
            }

            Spacer().frame(height: SideClickTokens.Space.xxs)

            // Tier 2: Mouse hardware name (tail-truncated if very long, full name in tooltip)
            Text(mouseName)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(appState.detectedPrimaryMouse != nil ? tokens.textPrimary : tokens.textSecondary)
                .lineLimit(1)
                .truncationMode(.tail)
                .help(mouseName)

            Spacer().frame(height: 10)

            // Tier 3: Full-width single-line Pause / Resume pill button
            Button {
                appState.togglePaused()
            } label: {
                HStack(spacing: 5) {
                    ZStack {
                        Image(systemName: showPaused ? "play.fill" : "pause.fill")
                            .id(showPaused)
                            .font(.system(size: 9, weight: .bold))
                            .offset(x: showPaused ? 0.5 : 0)
                            .transition(reduceMotion ? .opacity : .scale(scale: 0.55).combined(with: .opacity))
                    }
                    .frame(width: 12, height: 12)
                    .animation(statusIconAnim, value: showPaused)
                    .accessibilityHidden(true)

                    Text(showPaused ? StudioV2Strings.text(.resumeShort) : StudioV2Strings.text(.pauseShort))
                        .font(.system(size: 11, weight: .semibold))
                        .contentTransition(.opacity)
                        .animation(statusColorAnim, value: showPaused)
                        .lineLimit(1)
                }
            }
            .buttonStyle(SCDeviceControlButtonStyle(tokens: tokens, isPaused: showPaused, isHovered: isPauseButtonHovered))
            .disabled(!isControlsEnabled)
            .onHover { hovering in
                let token = hovering ? SideClickTokens.Motion.snappy : SideClickTokens.Motion.snappyExit
                let anim = SideClickTokens.Motion.resolve(token, reduceMotion: reduceMotion, opacityFallback: 0.10)
                if let anim {
                    withAnimation(anim) { isPauseButtonHovered = isControlsEnabled && hovering }
                } else {
                    isPauseButtonHovered = isControlsEnabled && hovering
                }
            }
            .accessibilityLabel(showPaused ? StudioV2Strings.text(.resumeShort) : StudioV2Strings.text(.pauseShort))
            .accessibilityHint(!isControlsEnabled ? StudioV2Strings.text(.setupNeeded) : "")
        }
        .padding(SideClickTokens.Space.sm)
        .background(
            RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous)
                .fill(tokens.surfaceCard)
        )
        .overlay {
            RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous)
                .stroke(tokens.borderSubtle, lineWidth: 1)
        }
        .onAppear {
            DispatchQueue.main.async {
                hasMountedStatusCard = true
            }
        }
    }

    private var footerStrip: some View {
        HStack(spacing: 8) {
            Button {
                if let url = DeveloperContact.buyMeACoffeeURL {
                    NSWorkspace.shared.open(url)
                }
            } label: {
                Image(systemName: "cup.and.saucer.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color(red: 0.12, green: 0.09, blue: 0.02))
                    .frame(width: 26, height: 24)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Color(red: 1.0, green: 0.84, blue: 0.10))
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(L10n.text(.buyMeACoffeeTooltip))
            .accessibilityLabel(L10n.text(.buyMeACoffeeTooltip))

            Text(StudioV2Strings.text(.localOnlyBadge))
                .font(.system(size: 11))
                .foregroundStyle(tokens.textSecondary)
                .lineLimit(1)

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
        return (L10n.text(.stopped), tokens.statusDanger, tokens.statusDangerText)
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
        case .windowManager:
            WindowManagerWorkspaceView(runtime: appState.windowManagerRuntime)
        case .cmdTab:
            CmdTabWorkspaceView(runtime: appState.cmdTabRuntime)
        case .dockPreview:
            DockPreviewWorkspaceView(runtime: appState.dockPreviewRuntime)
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
