import AppKit
import SideClickCore
import SwiftUI

private enum StudioThemeOption: String, CaseIterable, Identifiable, Hashable {
    case auto
    case light
    case dark
    var id: String { rawValue }
    var title: String {
        switch self {
        case .auto: return StudioV2Strings.text(.themeAutoShort)
        case .light: return StudioV2Strings.text(.themeLightShort)
        case .dark: return StudioV2Strings.text(.themeDarkShort)
        }
    }
}

/// SideClick v2.0 Studio Workspace 6: Settings (Screen 08 — 1:1 with `code.js`).
/// ZERO `Form {}`: calm centered grouped Studio form (Appearance, Connected Mice | Permissions,
/// Startup / Menu Bar / Diagnostics / Backup / Updates / About).
struct StudioSettingsWorkspaceView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.openWindow) private var openWindow
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    private var theme: ThemeConfig { appState.config.theme }
    private var tokens: SideClickTokens {
        SideClickTokens.resolve(theme: theme, colorScheme: colorScheme, contrast: contrast)
    }

    private var themeSelection: Binding<StudioThemeOption> {
        Binding(
            get: {
                switch theme.surfaceStyle {
                case .frostedLight: return .light
                case .frostedDark: return .dark
                case .frostedGlass, .classicSystem: return .auto
                }
            },
            set: { opt in
                appState.updateTheme { t in
                    switch opt {
                    case .auto: t.surfaceStyle = .frostedGlass
                    case .light: t.surfaceStyle = .frostedLight
                    case .dark: t.surfaceStyle = .frostedDark
                    }
                }
            }
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                SCWorkspaceHeader(
                    title: StudioV2Strings.text(.wsSettings),
                    subtitle: StudioV2Strings.text(.wsSettingsSubtitle),
                    tokens: tokens
                )

                appearanceCard

                HStack(alignment: .top, spacing: 14) {
                    connectedMiceCard.frame(maxWidth: .infinity, maxHeight: .infinity)
                    permissionsCard.frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .fixedSize(horizontal: false, vertical: true)

                startupAndDiagnosticsCard
                UpdateSettingsCard(updates: appState.updates, tokens: tokens)
            }
            .padding(.horizontal, 42)
            .padding(.top, 16)
            .padding(.bottom, 18)
            .frame(maxWidth: 790)
            .frame(maxWidth: .infinity)
        }
        .onAppear {
            appState.refreshPermissions()
        }
    }

    // MARK: - Card 1: APPEARANCE

    private var appearanceCard: some View {
        SCSectionCard(tokens: tokens, padding: 18) {
            VStack(alignment: .leading, spacing: 8) {
                SCSectionOverline(title: StudioV2Strings.text(.appearanceSection), tokens: tokens)

                SCSettingRow(
                    title: L10n.text(.themeSurfaceStyleLabel),
                    subtitle: L10n.text(.themeLanguageAuto),
                    tokens: tokens
                ) {
                    SCSegmentedPillSwitch(
                        options: StudioThemeOption.allCases,
                        selection: themeSelection,
                        tokens: tokens,
                        titleProvider: { $0.title }
                    )
                }

                SCHairlineDivider(tokens: tokens)

                SCSettingRow(
                    title: L10n.text(.themeAccentColorLabel),
                    subtitle: theme.accentColor.title,
                    tokens: tokens
                ) {
                    SCAccentSwatchPicker(
                        selection: Binding(
                            get: { theme.accentColor },
                            set: { color in appState.updateTheme { $0.accentColor = color } }
                        ),
                        tokens: tokens
                    )
                }

                SCHairlineDivider(tokens: tokens)

                SCSettingRow(
                    title: L10n.text(.generalLanguageLabel),
                    subtitle: StudioV2Strings.languagesCount(AppLanguage.allCases.count),
                    tokens: tokens
                ) {
                    Menu {
                        Button("\(L10n.text(.themeLanguageAuto)) (\(AppLanguage.resolve().nativeName))") {
                            appState.setLanguageOverride(nil)
                        }
                        Divider()
                        ForEach(AppLanguage.allCases) { lang in
                            Button(lang.nativeName) {
                                appState.setLanguageOverride(lang)
                            }
                        }
                    } label: {
                        SCInlineDropdownLabel(
                            value: theme.languageOverride?.nativeName ?? AppLanguage.resolve().nativeName,
                            tokens: tokens
                        )
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                }
            }
        }
    }

    // MARK: - Middle Row: Connected Mice & Permissions

    private var connectedMiceCard: some View {
        SCSectionCard(tokens: tokens, padding: 16) {
            VStack(alignment: .leading, spacing: 8) {
                SCSectionOverline(title: DevicesStrings.text(.connectedDevicesTitle), tokens: tokens)

                SCSettingRow(
                    title: appState.detectedPrimaryMouse?.productName ?? StudioV2Strings.text(.noExternalMouse),
                    subtitle: appState.detectedPrimaryMouse.map {
                        MouseHardwareUIStrings.extraButtonsSummary(extraCount: $0.extraButtonCount)
                    } ?? StudioV2Strings.text(.localOnlyBadge),
                    tokens: tokens
                ) {
                    SCStatusPill(
                        title: appState.detectedPrimaryMouse != nil ? L10n.text(.active) : StudioV2Strings.text(.noDeviceConnected),
                        color: appState.detectedPrimaryMouse != nil ? tokens.statusPositive : tokens.textSecondary,
                        textColor: appState.detectedPrimaryMouse != nil ? tokens.statusPositiveText : tokens.textSecondary,
                        tokens: tokens
                    )
                }

                SCHairlineDivider(tokens: tokens)

                SCSettingRow(
                    title: LogitechStrings.text(.sectionTitle),
                    subtitle: LogitechStrings.text(.enableEnhancedControls),
                    tokens: tokens
                ) {
                    Toggle("", isOn: Binding(
                        get: { appState.config.logitechOptional.isEnabled },
                        set: { on in appState.updateLogitechOptional { $0.isEnabled = on } }
                    ))
                    .toggleStyle(.switch).labelsHidden().controlSize(.small)
                    .accessibilityLabel(LogitechStrings.text(.sectionTitle))
                }

                Spacer(minLength: 0)
            }
        }
    }

    private var permissionsCard: some View {
        SCSectionCard(tokens: tokens, padding: 16) {
            VStack(alignment: .leading, spacing: 8) {
                SCSectionOverline(title: L10n.text(.tabPermissions), tokens: tokens)

                SCSettingRow(
                    title: L10n.text(.permissionsAccessibilityCardTitle),
                    subtitle: L10n.text(.permissionsInputCardTitle),
                    tokens: tokens
                ) {
                    Button {
                        SideClickPermissionFlowBridge.shared.requestAccessibility()
                    } label: {
                        SCStatusPill(
                            title: appState.permissionStatus.minimumGranted ? L10n.text(.onboardingStatusGranted) : StudioV2Strings.text(.setupNeeded),
                            color: appState.permissionStatus.minimumGranted ? tokens.statusPositive : tokens.statusWarning,
                            textColor: appState.permissionStatus.minimumGranted ? tokens.statusPositiveText : tokens.statusWarningText,
                            tokens: tokens
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(L10n.text(.mappingsOpenPermissions))
                }

                SCHairlineDivider(tokens: tokens)

                SCSettingRow(
                    title: StudioV2Strings.text(.downloadsPermissionTitle),
                    subtitle: StudioV2Strings.text(.downloadsPermissionSubtitle),
                    tokens: tokens
                ) {
                    Button {
                        appState.grantDownloadsPermissionInline()
                    } label: {
                        SCStatusPill(
                            title: appState.downloadsAccessStatus == .active ? L10n.text(.onboardingStatusGranted) : StudioV2Strings.text(.setupNeeded),
                            color: appState.downloadsAccessStatus == .active ? tokens.statusPositive : tokens.textSecondary,
                            textColor: appState.downloadsAccessStatus == .active ? tokens.statusPositiveText : tokens.textSecondary,
                            tokens: tokens
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(StudioV2Strings.text(.downloadsPermissionSubtitle))
                }

                Spacer(minLength: 0)
            }
        }
    }

    // MARK: - Card 3: Startup, Menu Bar & Diagnostics

    private var startupAndDiagnosticsCard: some View {
        SCSectionCard(tokens: tokens, padding: 14) {
            VStack(alignment: .leading, spacing: 6) {
                SCSectionOverline(title: StudioV2Strings.text(.startupAndDiagnosticsSection), tokens: tokens)

                LaunchAtLoginSettingRow(launchAtLogin: appState.launchAtLogin, tokens: tokens)

                SCHairlineDivider(tokens: tokens)

                SCSettingRow(
                    title: L10n.text(.generalMenuBarIconLabel),
                    subtitle: L10n.text(.generalHideMenuBarIconDesc),
                    tokens: tokens
                ) {
                    Toggle("", isOn: Binding(
                        get: { !appState.config.hideMenuBarIcon },
                        set: { show in appState.setHideMenuBarIcon(!show) }
                    ))
                    .toggleStyle(.switch).labelsHidden().controlSize(.small)
                    .accessibilityLabel(L10n.text(.generalMenuBarIconLabel))
                }

                if appState.config.hideMenuBarIcon {
                    HStack(spacing: 8) {
                        Image(systemName: "info.circle")
                            .font(.system(size: 12))
                            .foregroundStyle(tokens.accentText)
                            .accessibilityHidden(true)
                        Text(L10n.text(.generalMenuBarHiddenHint))
                            .font(.system(size: 11.5))
                            .foregroundStyle(tokens.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous)
                            .fill(tokens.accentSoft.opacity(0.6))
                    )
                }

                SCHairlineDivider(tokens: tokens)

                SCSettingRow(
                    title: L10n.text(.hudEnabledToggle),
                    subtitle: L10n.text(.hudEnabledDesc),
                    tokens: tokens
                ) {
                    HStack(spacing: 8) {
                        Button(L10n.text(.hudTestButton)) {
                            appState.previewHud()
                        }
                        .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))

                        Toggle("", isOn: Binding(
                            get: { appState.config.osdHudEnabled },
                            set: { appState.setOSDHudEnabled($0) }
                        ))
                        .toggleStyle(.switch).labelsHidden().controlSize(.small)
                        .accessibilityLabel(L10n.text(.hudEnabledToggle))
                    }
                }

                SCHairlineDivider(tokens: tokens)

                SCSettingRow(
                    title: BackupStrings.text(.scopeFullSettingsBackup),
                    subtitle: BackupStrings.text(.privacyHistoryExcludedNote),
                    tokens: tokens
                ) {
                    HStack(spacing: 8) {
                        Menu {
                            ForEach(BackupExportScope.allCases) { scope in
                                Button(scope.title) {
                                    appState.exportBackupWithPanel(scope: scope)
                                }
                            }
                        } label: {
                            SCInlineDropdownLabel(
                                value: BackupStrings.text(.exportFullBackup),
                                tokens: tokens
                            )
                        }
                        .menuStyle(.borderlessButton)
                        .fixedSize()

                        Button(BackupStrings.text(.importBackup)) {
                            appState.importBackupWithPanel()
                        }
                        .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
                    }
                }

                SCHairlineDivider(tokens: tokens)

                SCSettingRow(
                    title: StudioV2Strings.text(.toolsAndAbout),
                    subtitle: "SideClick \(SideClickTokens.formattedAppVersion)",
                    tokens: tokens
                ) {
                    HStack(spacing: 8) {
                        Button {
                            DockVisibilityController.showInDock()
                            openWindow(id: SideClickWindowID.monitor)
                            NSApp.activate(ignoringOtherApps: true)
                        } label: {
                            Label(StudioV2Strings.text(.openLiveMonitor), systemImage: "waveform.path.ecg")
                        }
                        .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))

                        Button(StudioV2Strings.text(.replaySetup)) {
                            appState.reopenOnboarding()
                        }
                        .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
                    }
                }
            }
        }
    }
}

private struct LaunchAtLoginSettingRow: View {
    @ObservedObject var launchAtLogin: LaunchAtLoginManager
    let tokens: SideClickTokens

    var body: some View {
        SCSettingRow(
            title: L10n.text(.generalLaunchAtLogin),
            subtitle: launchAtLogin.lastError,
            tokens: tokens
        ) {
            Toggle("", isOn: Binding(
                get: { launchAtLogin.isEnabled },
                set: { launchAtLogin.setEnabled($0) }
            ))
            .toggleStyle(.switch).labelsHidden().controlSize(.small)
            .accessibilityLabel(L10n.text(.generalLaunchAtLogin))
        }
    }
}

private struct UpdateSettingsCard: View {
    @EnvironmentObject private var appState: AppState
    @ObservedObject var updates: UpdateCoordinator
    let tokens: SideClickTokens

    var body: some View {
        SCSectionCard(tokens: tokens, padding: 18) {
            VStack(alignment: .leading, spacing: 6) {
                SCSectionOverline(title: L10n.text(.updateSectionTitle), tokens: tokens)
                if updates.mode == .homebrew {
                    Text(PlatformStrings.text(.updateViaHomebrewMessage))
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    SCSettingRow(title: L10n.text(.updateCheckOnLaunchToggle), tokens: tokens) {
                        Toggle(L10n.text(.updateCheckOnLaunchToggle), isOn: Binding(
                            get: { appState.config.checkForUpdatesOnLaunch },
                            set: appState.setCheckForUpdatesOnLaunch
                        ))
                        .labelsHidden().toggleStyle(.switch).controlSize(.small)
                    }
                    if updates.supportsInApp {
                        SCHairlineDivider(tokens: tokens)
                        SCSettingRow(
                            title: UpdateStrings.text(.inApp),
                            subtitle: UpdateStrings.text(.confirmation),
                            tokens: tokens
                        ) {
                            Toggle(UpdateStrings.text(.inApp), isOn: Binding(
                                get: { updates.mode == .inApp },
                                set: updates.setInAppEnabled
                            ))
                            .labelsHidden().toggleStyle(.switch).controlSize(.small)
                            .disabled(updates.isChecking)
                        }
                    }
                    SCHairlineDivider(tokens: tokens)
                    HStack {
                        Button(updates.isChecking ? L10n.text(.updateChecking) : L10n.text(.updateCheckButton)) {
                            updates.checkManually()
                        }
                        .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
                        Spacer()
                        Button(L10n.text(.generalResetAll)) {
                            updates.resetConsent()
                            appState.setCheckForUpdatesOnLaunch(AppConfig().checkForUpdatesOnLaunch)
                        }
                    }
                    .disabled(updates.isChecking)
                }
            }
        }
    }
}
