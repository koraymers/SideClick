import SideClickCore
import SwiftUI

/// SideClick v2.0 Studio Workspace 5: Focus & Shield (Screen 07 — 1:1 with `code.js`).
/// ZERO `Form {}`: 3 calm stacked `SCSectionCard`s on ONE canvas:
/// (1) Hover to Focus, (2) Deletable App Exceptions, (3) Protection Indicator Shield preview tiles.
struct FocusAndShieldWorkspaceView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var isShieldAccessExpanded: Bool = false

    private var tokens: SideClickTokens {
        SideClickTokens.resolve(theme: appState.config.theme, colorScheme: colorScheme, contrast: contrast)
    }

    private var hCfg: HoverToFocusConfig { appState.config.hoverToFocus }
    private var eCfg: ExceptionConfig { appState.config.exceptions }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                SCWorkspaceHeader(
                    title: StudioV2Strings.text(.wsFocusAndShield),
                    subtitle: StudioV2Strings.text(.wsFocusAndShieldSubtitle),
                    tokens: tokens
                )

                hoverToFocusCard
                exceptionsCard
                ProtectionShieldStudioCard(
                    runtime: appState.protectionIndicatorRuntime,
                    tokens: tokens,
                    isAccessExpanded: $isShieldAccessExpanded
                )
            }
            .padding(.horizontal, 36)
            .padding(.top, 24)
            .padding(.bottom, 28)
            .frame(maxWidth: 920)
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - Card 1: Hover to Focus

    private var hoverToFocusCard: some View {
        SCSectionCard(tokens: tokens, padding: 20) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    SCSectionOverline(title: L10n.text(.tabHoverToFocus), tokens: tokens)
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { hCfg.enabled },
                        set: { on in appState.updateHoverToFocus { $0.enabled = on } }
                    ))
                    .toggleStyle(.switch).labelsHidden().controlSize(.small)
                }

                SCThinSliderRow(
                    title: L10n.text(.hoverFocusDelayLabel),
                    valueText: "\(hCfg.delayMs) ms",
                    value: Binding(
                        get: { Double(hCfg.delayMs) },
                        set: { val in appState.updateHoverToFocus(debounceSave: true) { $0.delayMs = Int(val.rounded()) } }
                    ),
                    range: Double(HoverToFocusConfig.minDelayMs)...Double(HoverToFocusConfig.maxDelayMs),
                    step: 10,
                    tokens: tokens
                )
                .opacity(hCfg.enabled ? 1.0 : 0.55)

                SCHairlineDivider(tokens: tokens)

                SCSettingRow(
                    title: L10n.text(.hoverFocusModeSectionTitle),
                    subtitle: hCfg.mode.modeDescription,
                    tokens: tokens
                ) {
                    SCSegmentedPillSwitch(
                        options: HoverToFocusMode.allCases,
                        selection: Binding(
                            get: { hCfg.mode },
                            set: { m in appState.updateHoverToFocus { $0.mode = m } }
                        ),
                        tokens: tokens,
                        titleProvider: { $0.title }
                    )
                }

                SCHairlineDivider(tokens: tokens)

                SCSettingRow(
                    title: L10n.text(.hoverFocusRaiseWindowToggle),
                    subtitle: L10n.text(.hoverFocusRaiseWindowDesc),
                    tokens: tokens
                ) {
                    Toggle("", isOn: Binding(
                        get: { hCfg.raiseWindow },
                        set: { on in appState.updateHoverToFocus { $0.raiseWindow = on } }
                    ))
                    .toggleStyle(.switch).labelsHidden().controlSize(.small)
                }
            }
        }
    }

    // MARK: - Card 2: App Exceptions (with explicit per-app deletion)

    private var exceptionsCard: some View {
        SCSectionCard(tokens: tokens, padding: 20) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    SCSectionOverline(title: L10n.text(.tabExceptions), tokens: tokens)
                    Spacer()
                    SCSegmentedPillSwitch(
                        options: ExceptionListMode.allCases,
                        selection: Binding(
                            get: { eCfg.mode },
                            set: { m in appState.setExceptionMode(m) }
                        ),
                        tokens: tokens,
                        titleProvider: { $0.title }
                    )
                    Button {
                        appState.pickApplicationExceptionWithPanel()
                    } label: {
                        Label(L10n.text(.exceptionsPickApp), systemImage: "plus")
                    }
                    .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
                }

                if eCfg.apps.isEmpty {
                    Text(L10n.text(.exceptionsEmptySubtitle))
                        .font(.system(size: 12))
                        .foregroundStyle(tokens.textMuted)
                        .padding(.vertical, 8)
                } else {
                    ForEach(Array(eCfg.apps.enumerated()), id: \.element.id) { idx, app in
                        if idx > 0 { SCHairlineDivider(tokens: tokens) }
                        HStack(spacing: 12) {
                            SCAppIconBadge(
                                displayName: app.appName,
                                bundleIdentifier: app.bundleIdentifier,
                                filePath: app.appPath,
                                size: 24
                            )
                            Text(app.appName)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(tokens.textPrimary)
                                .lineLimit(1)
                            Spacer()
                            Menu {
                                Button(L10n.text(.exceptionsMiniSmooth)) {
                                    var updated = app
                                    updated.smoothScrollEnabled.toggle()
                                    appState.upsertException(updated)
                                }
                                Button(L10n.text(.exceptionsMiniReverse)) {
                                    var updated = app
                                    updated.reverseScrollEnabled.toggle()
                                    appState.upsertException(updated)
                                }
                                Button(L10n.text(.exceptionsMiniButtons)) {
                                    var updated = app
                                    updated.buttonRemappingEnabled.toggle()
                                    appState.upsertException(updated)
                                }
                            } label: {
                                SCInlineDropdownLabel(
                                    value: app.buttonRemappingEnabled ? L10n.text(.exceptionsMiniSmooth) : L10n.text(.exceptionsMiniButtons),
                                    tokens: tokens
                                )
                            }
                            .menuStyle(.borderlessButton).fixedSize()

                            Button {
                                appState.deleteException(id: app.id)
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(tokens.textMuted)
                                    .frame(width: 24, height: 24)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .help(L10n.text(.delete))
                            .accessibilityLabel("\(L10n.text(.delete)) \(app.appName)")
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
        }
    }
}

private struct ProtectionShieldStudioCard: View {
    @EnvironmentObject private var appState: AppState
    @ObservedObject var runtime: ProtectionOverrideRuntime
    let tokens: SideClickTokens
    @Binding var isAccessExpanded: Bool

    private var pCfg: ProtectionIndicatorConfig { appState.config.protectionIndicator }

    var body: some View {
        SCSectionCard(tokens: tokens, padding: 20) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        SCSectionOverline(title: ProtectionIndicatorStrings.text(.tabTitle), tokens: tokens)
                        Text(ProtectionIndicatorStrings.text(.headerSubtitle))
                            .font(.system(size: 11))
                            .foregroundStyle(tokens.textMuted)
                    }
                    Spacer()
                    if pCfg.isEnabled {
                        Button(StudioV2Strings.text(.resetDefaults)) {
                            appState.restoreProtectionIndicatorDefaults()
                        }
                        .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
                    }
                    Toggle("", isOn: Binding(
                        get: { pCfg.isEnabled },
                        set: { on in appState.updateProtectionIndicator { $0.isEnabled = on } }
                    ))
                    .toggleStyle(.switch).labelsHidden().controlSize(.small)
                }

                // 3 clean macOS menu bar preview tiles (Screen 07 1:1)
                HStack(spacing: 12) {
                    previewTile(choice: .none, subtitle: "No extra icon")
                    previewTile(choice: .menuBarIcon, subtitle: "Small indicator")
                    previewTile(choice: .liveActivity, subtitle: "Compact pill")
                }

                // Optional access details disclosure
                SCAdvancedDisclosure(
                    title: ProtectionIndicatorStrings.text(.accessSectionTitle),
                    badgeText: (runtime.controlCenterAccess && runtime.preferencesAccess)
                        ? ProtectionIndicatorStrings.text(.accessGranted)
                        : ProtectionIndicatorStrings.text(.accessNeeded),
                    tokens: tokens,
                    isExpanded: $isAccessExpanded
                ) {
                    SCSettingRow(
                        title: ProtectionIndicatorStrings.text(.accessMenuBarSettings),
                        subtitle: ProtectionIndicatorStrings.text(.accessMenuBarSettingsDesc),
                        tokens: tokens
                    ) {
                        SCStatusPill(
                            title: runtime.controlCenterAccess ? ProtectionIndicatorStrings.text(.accessGranted) : ProtectionIndicatorStrings.text(.accessNeeded),
                            color: runtime.controlCenterAccess ? tokens.statusPositive : tokens.statusWarning,
                            textColor: runtime.controlCenterAccess ? tokens.statusPositiveText : tokens.statusWarningText,
                            tokens: tokens
                        )
                    }
                    SCHairlineDivider(tokens: tokens)
                    SCSettingRow(
                        title: ProtectionIndicatorStrings.text(.accessLiveActivitySettings),
                        subtitle: ProtectionIndicatorStrings.text(.accessLiveActivitySettingsDesc),
                        tokens: tokens
                    ) {
                        SCStatusPill(
                            title: runtime.preferencesAccess ? ProtectionIndicatorStrings.text(.accessGranted) : ProtectionIndicatorStrings.text(.accessNeeded),
                            color: runtime.preferencesAccess ? tokens.statusPositive : tokens.statusWarning,
                            textColor: runtime.preferencesAccess ? tokens.statusPositiveText : tokens.statusWarningText,
                            tokens: tokens
                        )
                    }
                }
            }
        }
        .onAppear {
            runtime.refreshStatus(config: pCfg)
        }
    }

    private func previewTile(choice: ProtectionIndicatorChoice, subtitle: String) -> some View {
        let isSelected = (pCfg.indicator == choice)
        return Button {
            appState.updateProtectionIndicator { $0.indicator = choice }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                // Mini macOS menu bar mock
                ZStack(alignment: .trailing) {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(tokens.isDark ? Color(red: 0x2B / 255.0, green: 0x2F / 255.0, blue: 0x3C / 255.0) : Color(red: 0xDC / 255.0, green: 0xE1 / 255.0, blue: 0xED / 255.0))
                        .frame(height: 36)

                    HStack(spacing: 8) {
                        if choice == .menuBarIcon {
                            Circle()
                                .fill(tokens.statusWarning)
                                .frame(width: 8, height: 8)
                        } else if choice == .liveActivity {
                            Capsule()
                                .fill(tokens.textPrimary)
                                .frame(width: 24, height: 14)
                        }
                        Text("09:41")
                            .font(.system(size: 11, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(tokens.textPrimary)
                    }
                    .padding(.trailing, 10)
                }

                HStack {
                    Text(choice.localizedTitle())
                        .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(tokens.textPrimary)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text(subtitle)
                        .font(.system(size: 10))
                        .foregroundStyle(tokens.textMuted)
                        .lineLimit(1)
                }
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(tokens.surfaceControl)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(isSelected ? tokens.accent : tokens.borderSubtle, lineWidth: isSelected ? 2 : 1)
            }
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
    }
}
