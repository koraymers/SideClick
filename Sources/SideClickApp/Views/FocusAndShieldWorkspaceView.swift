import AppKit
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
                MenuBarHoverStudioCard(
                    runtime: appState.menuBarHoverRuntime,
                    tokens: tokens
                )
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
                                Toggle(L10n.text(.exceptionsMiniSmooth), isOn: Binding(
                                    get: { app.smoothScrollEnabled },
                                    set: { val in
                                        var updated = app
                                        updated.smoothScrollEnabled = val
                                        appState.upsertException(updated)
                                    }
                                ))
                                Toggle(L10n.text(.exceptionsMiniReverse), isOn: Binding(
                                    get: { app.reverseScrollEnabled },
                                    set: { val in
                                        var updated = app
                                        updated.reverseScrollEnabled = val
                                        appState.upsertException(updated)
                                    }
                                ))
                                Toggle(L10n.text(.exceptionsMiniButtons), isOn: Binding(
                                    get: { app.buttonRemappingEnabled },
                                    set: { val in
                                        var updated = app
                                        updated.buttonRemappingEnabled = val
                                        appState.upsertException(updated)
                                    }
                                ))
                            } label: {
                                let activeCount = (app.smoothScrollEnabled ? 1 : 0)
                                    + (app.reverseScrollEnabled ? 1 : 0)
                                    + (app.buttonRemappingEnabled ? 1 : 0)
                                let summary: String = {
                                    if activeCount == 0 { return "0/3" }
                                    var labels: [String] = []
                                    if app.smoothScrollEnabled { labels.append(L10n.text(.exceptionsMiniSmooth)) }
                                    if app.reverseScrollEnabled { labels.append(L10n.text(.exceptionsMiniReverse)) }
                                    if app.buttonRemappingEnabled { labels.append(L10n.text(.exceptionsMiniButtons)) }
                                    return labels.joined(separator: " · ")
                                }()
                                SCInlineDropdownLabel(
                                    value: summary,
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

private struct MenuBarHoverStudioCard: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject var runtime: MenuBarHoverRuntime
    let tokens: SideClickTokens

    private var isEnabled: Bool { runtime.isEnabled }
    private var hasPermissionIssue: Bool { runtime.permissionIssue != nil }

    var body: some View {
        let anim = SideClickTokens.Motion.resolve(
            isEnabled ? SideClickTokens.Motion.gentle : SideClickTokens.Motion.gentleExit,
            reduceMotion: reduceMotion,
            opacityFallback: 0.12
        )

        SCSectionCard(tokens: tokens, padding: 20) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 10) {
                    SCSectionOverline(title: MenuBarHoverStrings.text(.cardTitle), tokens: tokens)
                    statusBadge
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { runtime.isEnabled },
                        set: { on in appState.setMenuBarShowItemsOnHover(on) }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .controlSize(.small)
                    .disabled(runtime.isBusy)
                    .accessibilityLabel(MenuBarHoverStrings.text(.toggleTitle))
                }

                SCSettingRow(
                    title: MenuBarHoverStrings.text(.toggleTitle),
                    subtitle: MenuBarHoverStrings.text(.toggleSubtitle),
                    tokens: tokens
                ) {
                    EmptyView()
                }

                miniMenuBarPreview

                if let issue = runtime.permissionIssue {
                    permissionBanner(for: issue)
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
                }
            }
            .animation(anim, value: isEnabled)
            .animation(
                SideClickTokens.Motion.resolve(
                    SideClickTokens.Motion.gentle,
                    reduceMotion: reduceMotion,
                    opacityFallback: 0.12
                ),
                value: runtime.permissionIssue
            )
        }
        .onAppear {
            appState.refreshMenuBarHoverState()
        }
    }

    @ViewBuilder
    private var statusBadge: some View {
        if hasPermissionIssue {
            HStack(spacing: 4) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 10, weight: .semibold))
                Text(MenuBarHoverStrings.text(.statusPermissionNeeded))
                    .font(.system(size: 11, weight: .semibold))
            }
            .foregroundStyle(tokens.statusWarningText)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(tokens.statusWarning.opacity(tokens.isDark ? 0.18 : 0.12)))
        } else if isEnabled {
            HStack(spacing: 4) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 10, weight: .semibold))
                Text(MenuBarHoverStrings.text(.statusActive))
                    .font(.system(size: 11, weight: .semibold))
            }
            .foregroundStyle(tokens.statusPositiveText)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(tokens.statusPositive.opacity(tokens.isDark ? 0.18 : 0.12)))
        } else {
            HStack(spacing: 4) {
                Image(systemName: "menubar.rectangle")
                    .font(.system(size: 10, weight: .semibold))
                Text(MenuBarHoverStrings.text(.statusDefault))
                    .font(.system(size: 11, weight: .semibold))
            }
            .foregroundStyle(tokens.textSecondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(tokens.surfaceControl))
        }
    }

    private var miniMenuBarPreview: some View {
        HStack(spacing: 12) {
            ZStack(alignment: .trailing) {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(
                        tokens.isDark
                            ? Color(red: 0x2B / 255.0, green: 0x2F / 255.0, blue: 0x3C / 255.0)
                            : Color(red: 0xDC / 255.0, green: 0xE1 / 255.0, blue: 0xED / 255.0)
                    )
                    .frame(height: 34)

                HStack(spacing: 10) {
                    if isEnabled {
                        HStack(spacing: 8) {
                            Image(systemName: "cursorarrow")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(tokens.accentText)
                            Image(systemName: "wifi")
                                .font(.system(size: 10, weight: .medium))
                            Image(systemName: "battery.100")
                                .font(.system(size: 10, weight: .medium))
                            Image(systemName: "switch.2")
                                .font(.system(size: 10, weight: .medium))
                        }
                        .foregroundStyle(tokens.textPrimary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            Capsule(style: .continuous)
                                .fill(tokens.accentSoft)
                        )
                        .overlay {
                            Capsule(style: .continuous)
                                .stroke(tokens.accentBorder, lineWidth: 1)
                        }
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96, anchor: .trailing)))
                    } else {
                        HStack(spacing: 8) {
                            Image(systemName: "wifi")
                                .font(.system(size: 10, weight: .medium))
                            Image(systemName: "battery.100")
                                .font(.system(size: 10, weight: .medium))
                            Image(systemName: "switch.2")
                                .font(.system(size: 10, weight: .medium))
                        }
                        .foregroundStyle(tokens.textSecondary)
                        .transition(.opacity)
                    }

                    Text("09:41")
                        .font(.system(size: 11, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(tokens.textPrimary)
                }
                .padding(.trailing, 10)
            }
            .frame(maxWidth: .infinity)

            Text(isEnabled ? MenuBarHoverStrings.text(.previewHoverHint) : MenuBarHoverStrings.text(.previewDefaultHint))
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(isEnabled ? tokens.accentText : tokens.textMuted)
                .lineLimit(2)
                .multilineTextAlignment(.trailing)
                .frame(width: 148, alignment: .trailing)
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(tokens.surfaceControl)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(isEnabled ? tokens.accentBorder : tokens.borderSubtle, lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(isEnabled ? MenuBarHoverStrings.text(.previewHoverHint) : MenuBarHoverStrings.text(.previewDefaultHint))
    }

    private func permissionBanner(for issue: MenuBarHoverPermissionIssue) -> some View {
        let isCommandFailure: Bool = {
            if case .commandFailed = issue { return true }
            return false
        }()
        let title = isCommandFailure
            ? MenuBarHoverStrings.text(.commandFailedTitle)
            : MenuBarHoverStrings.text(.permissionBannerTitle)
        let body: String = {
            switch issue {
            case .needsScopedAccess:
                return MenuBarHoverStrings.text(.permissionScopedBody)
            case .needsFullDiskAccess:
                return MenuBarHoverStrings.text(.permissionFullDiskBody)
            case .commandFailed:
                return MenuBarHoverStrings.text(.commandFailedBody)
            }
        }()

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: isCommandFailure ? "exclamationmark.triangle" : "lock.shield")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(tokens.statusWarningText)
                    .padding(.top, 1)

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(tokens.textPrimary)
                    Text(body)
                        .font(.system(size: 11))
                        .foregroundStyle(tokens.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }

            HStack(spacing: 8) {
                switch issue {
                case .needsScopedAccess:
                    Button(MenuBarHoverStrings.text(.grantAccessButton)) {
                        appState.grantMenuBarHoverAccessAndRetry()
                    }
                    .buttonStyle(SCPrimaryButtonStyle(tokens: tokens))
                case .needsFullDiskAccess:
                    Button(MenuBarHoverStrings.text(.openPrivacyButton)) {
                        appState.openMenuBarHoverPrivacySettings()
                    }
                    .buttonStyle(SCPrimaryButtonStyle(tokens: tokens))

                    Button(MenuBarHoverStrings.text(.retryButton)) {
                        appState.retryMenuBarHoverPendingAction()
                    }
                    .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
                case .commandFailed:
                    Button(MenuBarHoverStrings.text(.retryButton)) {
                        appState.retryMenuBarHoverPendingAction()
                    }
                    .buttonStyle(SCPrimaryButtonStyle(tokens: tokens))
                }
                Spacer()
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(tokens.statusWarning.opacity(tokens.isDark ? 0.14 : 0.08))
        )
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(tokens.statusWarning.opacity(tokens.isDark ? 0.35 : 0.25), lineWidth: 1)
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

                if pCfg.isEnabled && pCfg.indicator != .none {
                    SCHairlineDivider(tokens: tokens)

                    SCSettingRow(
                        title: ProtectionIndicatorStrings.text(.showForLabel),
                        subtitle: pCfg.audience == .untrustedApps ? ProtectionIndicatorStrings.text(.audienceUntrustedSubtitle) : nil,
                        tokens: tokens
                    ) {
                        SCSegmentedPillSwitch(
                            options: ProtectionIndicatorAudience.allCases,
                            selection: Binding(
                                get: { pCfg.audience },
                                set: { val in appState.updateProtectionIndicator { $0.audience = val } }
                            ),
                            tokens: tokens,
                            titleProvider: { $0.localizedTitle() }
                        )
                    }

                    if pCfg.audience == .untrustedApps {
                        SCHairlineDivider(tokens: tokens)

                        VStack(alignment: .leading, spacing: 10) {
                            HStack(alignment: .top, spacing: 12) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(ProtectionIndicatorStrings.text(.trustedAppsHeader))
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(tokens.textPrimary)
                                    Text(ProtectionIndicatorStrings.text(.trustedAppsFooter))
                                        .font(.system(size: 11))
                                        .foregroundStyle(tokens.textMuted)
                                }
                                Spacer()
                                Button {
                                    appState.addTrustedProtectionAppWithPanel()
                                } label: {
                                    Label(ProtectionIndicatorStrings.text(.addAppButton), systemImage: "plus")
                                }
                                .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
                            }

                            if pCfg.trustedClientIDs.isEmpty {
                                Text(ProtectionIndicatorStrings.text(.trustedAppsEmpty))
                                    .font(.system(size: 12))
                                    .foregroundStyle(tokens.textMuted)
                                    .padding(.vertical, 4)
                            } else {
                                ForEach(pCfg.trustedClientIDs, id: \.self) { clientID in
                                    let resolvedName = Self.displayName(for: clientID)
                                    HStack(spacing: 10) {
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(resolvedName)
                                                .font(.system(size: 12.5, weight: .medium))
                                                .foregroundStyle(tokens.textPrimary)
                                                .lineLimit(1)
                                            if resolvedName != clientID {
                                                Text(clientID)
                                                    .font(.system(size: 10.5))
                                                    .foregroundStyle(tokens.textMuted)
                                                    .lineLimit(1)
                                            }
                                        }
                                        Spacer()
                                        Button {
                                            appState.removeTrustedProtectionApp(id: clientID)
                                        } label: {
                                            Image(systemName: "xmark")
                                                .font(.system(size: 11, weight: .semibold))
                                                .foregroundStyle(tokens.textMuted)
                                                .frame(width: 24, height: 24)
                                                .contentShape(Rectangle())
                                        }
                                        .buttonStyle(.plain)
                                        .help(ProtectionIndicatorStrings.text(.removeFromList))
                                        .accessibilityLabel("\(ProtectionIndicatorStrings.text(.removeFromList)) \(resolvedName)")
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(tokens.surfaceControl)
                                    )
                                }
                            }
                        }
                    }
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

    private static func displayName(for bundleID: String) -> String {
        if let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            return FileManager.default.displayName(atPath: appURL.path)
        }
        return bundleID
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
