import AppKit
import SideClickCore
import SwiftUI

private enum DockPreviewSubtab: String, CaseIterable, Identifiable {
    case previews
    case appearance
    case widgets
    case gesturesSnap
    case filtersAdvanced

    var id: String { rawValue }

    var title: String {
        switch self {
        case .previews: return DockPreviewStrings.text(.subtabPreviews)
        case .appearance: return DockPreviewStrings.text(.subtabAppearance)
        case .widgets: return DockPreviewStrings.text(.subtabWidgets)
        case .gesturesSnap: return DockPreviewStrings.text(.subtabGesturesSnap)
        case .filtersAdvanced: return DockPreviewStrings.text(.subtabFiltersAdvanced)
        }
    }
}

private enum DockDemoStage: String, CaseIterable, Identifiable {
    case windows
    case media
    case calendar
    case folder

    var id: String { rawValue }

    var title: String {
        switch self {
        case .windows: return DockPreviewStrings.text(.stageWindows)
        case .media: return DockPreviewStrings.text(.stageMedia)
        case .calendar: return DockPreviewStrings.text(.stageCalendar)
        case .folder: return DockPreviewStrings.text(.stageFolder)
        }
    }
}

/// SideClick Studio v2.0 Workspace for the clean-room Dock Preview suite (`Önizleme` / `Preview`).
/// Mirrors DockDoor's live preview banner + complete traffic-light, display, interaction, appearance & advanced controls.
struct DockPreviewWorkspaceView: View {
    @EnvironmentObject private var appState: AppState
    @ObservedObject var runtime: DockPreviewRuntime
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var selectedSubtab: DockPreviewSubtab = .previews
    @State private var demoEdge: DockEdge = .bottom
    @State private var demoStage: DockDemoStage = .windows
    @State private var newTitleFilter: String = ""
    @State private var showAppPickerSheet: Bool = false
    @State private var showResetConfirm: Bool = false
    @State private var showAllButtonsDisabledAlert: Bool = false
    @State private var didCopyExample: Bool = false
    @State private var hasMounted: Bool = false

    private static let sampleLandscapeThumb: CGImage? = DockPreviewSampleArt.makeLandscape(width: 480, height: 300)
    private static let samplePortraitThumb: CGImage? = DockPreviewSampleArt.makePortrait(width: 240, height: 360)

    private var tokens: SideClickTokens {
        SideClickTokens.resolve(
            theme: appState.config.theme,
            colorScheme: colorScheme,
            contrast: contrast
        )
    }

    private var dCfg: DockPreviewConfig { appState.config.dockPreview }

    private var statusPresentation: (title: String, color: Color, textColor: Color) {
        if !appState.permissionStatus.minimumGranted {
            return (DockPreviewStrings.text(.statusSetupNeeded), tokens.statusWarning, tokens.statusWarningText)
        }
        if appState.config.isPaused {
            return (DockPreviewStrings.text(.statusPaused), tokens.textMuted, tokens.textSecondary)
        }
        if dCfg.isEnabled {
            return (DockPreviewStrings.text(.statusActive), tokens.statusPositive, tokens.statusPositiveText)
        }
        return (DockPreviewStrings.text(.statusOff), tokens.textMuted, tokens.textSecondary)
    }

    private var shouldShowScreenRecBanner: Bool {
        dCfg.isEnabled && runtime.screenRecordingStatus == .notGranted
    }

    var body: some View {
        let status = statusPresentation

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                SCWorkspaceHeader(
                    title: DockPreviewStrings.text(.workspaceTitle),
                    subtitle: DockPreviewStrings.text(.workspaceSubtitle),
                    tokens: tokens
                ) {
                    HStack(spacing: 10) {
                        Button(DockPreviewStrings.text(.demoButton)) {
                            runtime.summonDemoPreview(edge: demoEdge)
                        }
                        .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))

                        if !appState.permissionStatus.minimumGranted {
                            Button {
                                SideClickPermissionFlowBridge.shared.requestAccessibility()
                            } label: {
                                SCStatusPill(
                                    title: status.title,
                                    color: status.color,
                                    textColor: status.textColor,
                                    tokens: tokens
                                )
                                .frame(minHeight: 24)
                                .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .help(L10n.text(.mappingsOpenPermissions))
                            .accessibilityHint(L10n.text(.mappingsOpenPermissions))
                        } else {
                            SCStatusPill(
                                title: status.title,
                                color: status.color,
                                textColor: status.textColor,
                                tokens: tokens
                            )
                        }

                        Toggle("", isOn: Binding(
                            get: { dCfg.isEnabled },
                            set: { on in appState.updateDockPreviewConfig { $0.isEnabled = on } }
                        ))
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .accessibilityLabel(DockPreviewStrings.text(.enableToggle))
                    }
                }

                if shouldShowScreenRecBanner {
                    screenRecordingBanner
                }

                livePreviewBannerCard

                ViewThatFits(in: .horizontal) {
                    SCSegmentedPillSwitch(
                        options: DockPreviewSubtab.allCases,
                        selection: $selectedSubtab,
                        tokens: tokens,
                        titleProvider: { $0.title }
                    )
                    Picker(DockPreviewStrings.text(.workspaceTitle), selection: $selectedSubtab) {
                        ForEach(DockPreviewSubtab.allCases) { tab in
                            Text(tab.title).tag(tab)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                }

                switch selectedSubtab {
                case .previews:
                    previewsSubtab
                case .appearance:
                    appearanceSubtab
                case .widgets:
                    widgetsSubtab
                case .gesturesSnap:
                    gesturesSnapSubtab
                case .filtersAdvanced:
                    filtersAdvancedSubtab
                }
            }
            .padding(.horizontal, 36)
            .padding(.top, 24)
            .padding(.bottom, 28)
            .frame(maxWidth: 920)
            .frame(maxWidth: .infinity)
        }
        .onAppear {
            runtime.refreshPermissions()
            DispatchQueue.main.async { hasMounted = true }
        }
        .alert(DockPreviewStrings.text(.resetConfirmTitle), isPresented: $showResetConfirm) {
            Button(DockPreviewStrings.text(.cancelButton), role: .cancel) {}
            Button(DockPreviewStrings.text(.resetDefaults), role: .destructive) {
                appState.resetDockPreviewToDefaults()
            }
        } message: {
            Text(DockPreviewStrings.text(.resetConfirmBody))
        }
        .alert(DockPreviewStrings.text(.allButtonsDisabledTitle), isPresented: $showAllButtonsDisabledAlert) {
            Button("OK") {
                appState.updateDockPreviewConfig { cfg in
                    cfg.hover.trafficLightVisibility = .never
                }
            }
            Button(DockPreviewStrings.text(.cancelButton), role: .cancel) {
                appState.updateDockPreviewConfig { cfg in
                    if cfg.hover.enabledTrafficLightButtons.isEmpty {
                        cfg.hover.enabledTrafficLightButtons = [.close, .minimize, .fullscreen]
                    }
                }
            }
        } message: {
            Text(DockPreviewStrings.text(.allButtonsDisabledBody))
        }
        .sheet(isPresented: $showAppPickerSheet) {
            DockPreviewAppPickerSheet(
                existingBundleIDs: Set(dCfg.filters.excludedBundleIds.map { $0.lowercased() }),
                tokens: tokens,
                onSelect: { bid in
                    appState.updateDockPreviewConfig { cfg in
                        cfg.filters.excludedBundleIds.append(bid)
                    }
                    showAppPickerSheet = false
                },
                onCancel: {
                    showAppPickerSheet = false
                }
            )
        }
    }

    // MARK: - Shared Screen Recording Banner

    private var screenRecordingBanner: some View {
        SCSectionCard(tokens: tokens, padding: 16) {
            HStack(spacing: 14) {
                Image(systemName: "rectangle.dashed.badge.record")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(tokens.statusWarningText)

                VStack(alignment: .leading, spacing: 3) {
                    Text(DockPreviewStrings.text(.screenRecBannerTitle))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(tokens.textPrimary)
                    Text(DockPreviewStrings.text(.screenRecBannerBody))
                        .font(.system(size: 12))
                        .foregroundStyle(tokens.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 8)

                HStack(spacing: 8) {
                    Button(DockPreviewStrings.text(.screenRecSkipButton)) {
                        appState.updateDockPreviewConfig { $0.screenRecordingSkipped = true }
                    }
                    .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))

                    Button(DockPreviewStrings.text(.screenRecGrantButton)) {
                        SideClickPermissionFlowBridge.shared.requestScreenRecording()
                    }
                    .buttonStyle(SCPrimaryButtonStyle(tokens: tokens))
                }
            }
        }
    }

    // MARK: - Live Interactive Preview Banner (Matches DockDoor Gradient Stage)

    private var livePreviewBannerCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                SCSectionOverline(title: DockPreviewStrings.text(.liveStageTitle), tokens: tokens)
                Spacer()
                ViewThatFits(in: .horizontal) {
                    SCSegmentedPillSwitch(
                        options: DockEdge.allCases,
                        selection: $demoEdge,
                        tokens: tokens,
                        titleProvider: { $0.localizedTitle }
                    )
                    Picker("", selection: $demoEdge) {
                        ForEach(DockEdge.allCases) { e in
                            Text(e.localizedTitle).tag(e)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                }
                ViewThatFits(in: .horizontal) {
                    SCSegmentedPillSwitch(
                        options: DockDemoStage.allCases,
                        selection: $demoStage,
                        tokens: tokens,
                        titleProvider: { $0.title }
                    )
                    Picker("", selection: $demoStage) {
                        ForEach(DockDemoStage.allCases) { s in
                            Text(s.title).tag(s)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                }
            }

            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.34, green: 0.29, blue: 0.13),
                                Color(red: 0.22, green: 0.25, blue: 0.21),
                                Color(red: 0.10, green: 0.29, blue: 0.33)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
                    }

                bannerStageContent
                    .padding(.vertical, 14)
                    .padding(.horizontal, 18)
            }
            .frame(minHeight: 168)
            .clipped()
            .animation(
                hasMounted ? SideClickTokens.Motion.resolve(SideClickTokens.Motion.gentle, reduceMotion: reduceMotion) : nil,
                value: demoEdge
            )
        }
    }

    @ViewBuilder
    private var bannerStageContent: some View {
        switch demoStage {
        case .windows:
            let sample1 = CmdTabWindowItem(
                windowID: 1,
                ownerPID: 1,
                bundleIdentifier: "com.apple.Safari",
                appName: "SideClick",
                title: "Window 1",
                bounds: CGRect(x: 0, y: 0, width: 1440, height: 900),
                spaceNumber: 1
            )
            let sample2 = CmdTabWindowItem(
                windowID: 2,
                ownerPID: 1,
                bundleIdentifier: "com.apple.Safari",
                appName: "SideClick",
                title: "Window 2",
                bounds: CGRect(x: 0, y: 0, width: 720, height: 1080),
                spaceNumber: 2
            )
            let icon = NSImage(systemSymbolName: "macwindow", accessibilityDescription: "SideClick")
            let models = [
                CmdTabOverlayItemModel(item: sample1, appIcon: icon, thumbnail: Self.sampleLandscapeThumb),
                CmdTabOverlayItemModel(item: sample2, appIcon: icon, thumbnail: Self.samplePortraitThumb)
            ]
            DockWindowPopoverView(
                appName: "SideClick",
                appIcon: icon,
                items: models,
                hoverConfig: scaledBannerHoverConfig(),
                themeConfig: appState.config.theme,
                hasScreenRecording: true,
                onFocus: { _ in },
                onClose: { _ in },
                onMinimize: { _ in },
                onToggleFullscreen: { _ in },
                onToggleHide: { _ in },
                onQuit: { _ in },
                onForceQuit: { _ in },
                onMaximize: { _ in },
                onNewWindow: { _ in },
                initialHoveredID: sample1.id,
                activeWindowID: sample1.windowID,
                dockEdge: demoEdge,
                reserveOuterShadowMargin: false,
                onHoverItem: { _ in },
                onContextMenuOpenChanged: { _ in }
            )
            .allowsHitTesting(true)
        case .media:
            HStack(spacing: 12) {
                Image(systemName: "music.note")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white.opacity(0.18)))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Midnight Drive")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                    Text("Apple Music")
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.75))
                }
                Spacer(minLength: 16)
                Image(systemName: "backward.fill").foregroundStyle(.white.opacity(0.85))
                Image(systemName: "play.circle.fill").font(.system(size: 26)).foregroundStyle(.white)
                Image(systemName: "forward.fill").foregroundStyle(.white.opacity(0.85))
            }
            .padding(14)
            .frame(maxWidth: 320)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.ultraThinMaterial))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color.white.opacity(0.24), lineWidth: 1))
        case .calendar:
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    RoundedRectangle(cornerRadius: 2).fill(Color.orange).frame(width: 3, height: 28)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Design Review").font(.system(size: 12, weight: .semibold)).foregroundStyle(.white)
                        Text("14:00 – 15:00").font(.system(size: 10.5)).foregroundStyle(.white.opacity(0.75))
                    }
                    Spacer()
                    Text(DockPreviewStrings.text(.calendarJoinButton))
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color.accentColor.opacity(0.85)))
                }
                HStack {
                    RoundedRectangle(cornerRadius: 2).fill(Color.green).frame(width: 3, height: 28)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Release Sync").font(.system(size: 12, weight: .semibold)).foregroundStyle(.white)
                        Text("16:30 – 17:00").font(.system(size: 10.5)).foregroundStyle(.white.opacity(0.75))
                    }
                    Spacer()
                }
            }
            .padding(14)
            .frame(maxWidth: 300)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.ultraThinMaterial))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color.white.opacity(0.24), lineWidth: 1))
        case .folder:
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Image(systemName: "folder.fill").foregroundStyle(.white)
                    Text("Downloads").font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                    Spacer()
                    Text("1.2 MB").font(.system(size: 10.5).monospacedDigit()).foregroundStyle(.white.opacity(0.7))
                }
                Divider().background(Color.white.opacity(0.15))
                HStack(spacing: 8) {
                    Image(systemName: "doc.fill").foregroundStyle(.white.opacity(0.85))
                    Text("ReleaseNotes.md").font(.system(size: 12)).foregroundStyle(.white)
                    Spacer()
                    Text("4 KB").font(.system(size: 10.5).monospacedDigit()).foregroundStyle(.white.opacity(0.7))
                }
                HStack(spacing: 8) {
                    Image(systemName: "photo.fill").foregroundStyle(.white.opacity(0.85))
                    Text("Screenshot.png").font(.system(size: 12)).foregroundStyle(.white)
                    Spacer()
                    Text("1.2 MB").font(.system(size: 10.5).monospacedDigit()).foregroundStyle(.white.opacity(0.7))
                }
            }
            .padding(14)
            .frame(maxWidth: 300)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.ultraThinMaterial))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color.white.opacity(0.24), lineWidth: 1))
        }
    }

    // MARK: - Subtab 1: Previews (DockDoor Dock Previews Page 1-to-1)

    private func scaledBannerHoverConfig() -> DockHoverPreviewConfig {
        var copy = dCfg.hover
        copy.previewWidthPx = min(195, max(120, Int(Double(dCfg.hover.previewWidthPx) * 0.62)))
        copy.previewHeightPx = min(122, max(78, Int(Double(dCfg.hover.previewHeightPx) * 0.62)))
        copy.maxRowsBottomDock = 1
        return copy
    }

    private var previewsSubtab: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Appearance & Traffic Light Controls
            SCSectionCard(tokens: tokens, padding: 20) {
                VStack(alignment: .leading, spacing: 12) {
                    SCSectionOverline(title: DockPreviewStrings.text(.appearanceSectionTitle), tokens: tokens)

                    SCSettingRow(title: DockPreviewStrings.text(.appHeaderStyleLabel), tokens: tokens) {
                        enumMenu(options: DockAppHeaderStyle.allCases, selection: dCfg.hover.appHeaderStyle, label: { $0.localizedTitle }) { val in
                            appState.updateDockPreviewConfig { $0.hover.appHeaderStyle = val }
                        }
                    }
                    SCHairlineDivider(tokens: tokens)
                    SCSettingRow(title: DockPreviewStrings.text(.controlsPositionLabel), tokens: tokens) {
                        enumMenu(options: DockControlsPosition.allCases, selection: dCfg.hover.controlsPosition, label: { $0.localizedTitle }) { val in
                            appState.updateDockPreviewConfig { $0.hover.controlsPosition = val }
                        }
                    }
                    SCHairlineDivider(tokens: tokens)
                    SCSettingRow(title: DockPreviewStrings.text(.windowTitleVisibilityLabel), tokens: tokens) {
                        enumMenu(options: DockWindowTitleVisibility.allCases, selection: dCfg.hover.windowTitleVisibility, label: { $0.localizedTitle }) { val in
                            appState.updateDockPreviewConfig { $0.hover.windowTitleVisibility = val }
                        }
                    }
                    SCHairlineDivider(tokens: tokens)
                    SCSettingRow(title: DockPreviewStrings.text(.trafficLightVisibilityLabel), tokens: tokens) {
                        enumMenu(options: DockTrafficLightVisibility.allCases, selection: dCfg.hover.effectiveTrafficLightVisibility, label: { $0.localizedTitle }) { val in
                            appState.updateDockPreviewConfig { cfg in
                                cfg.hover.trafficLightVisibility = val
                                cfg.hover.showTrafficLights = (val != .never)
                            }
                        }
                    }

                    if dCfg.hover.effectiveTrafficLightVisibility != .never {
                        SCHairlineDivider(tokens: tokens)
                        enabledTrafficLightButtonsControl

                        SCHairlineDivider(tokens: tokens)
                        toggleRow(DockPreviewStrings.text(.useMonochromeLabel), isOn: Binding(
                            get: { dCfg.hover.useMonochromeTrafficLights },
                            set: { v in appState.updateDockPreviewConfig { $0.hover.useMonochromeTrafficLights = v } }
                        ))
                        SCHairlineDivider(tokens: tokens)
                        SCThinSliderRow(
                            title: DockPreviewStrings.text(.buttonScaleLabel),
                            valueText: String(format: "%.2f×", dCfg.hover.trafficLightButtonScale),
                            value: Binding(
                                get: { dCfg.hover.trafficLightButtonScale },
                                set: { v in appState.updateDockPreviewConfig { $0.hover.trafficLightButtonScale = v } }
                            ),
                            range: DockHoverPreviewConfig.minTrafficLightScale...DockHoverPreviewConfig.maxTrafficLightScale,
                            step: 0.05,
                            tokens: tokens
                        )
                        SCHairlineDivider(tokens: tokens)
                        toggleRow(DockPreviewStrings.text(.disablePillStyleLabel), isOn: Binding(
                            get: { dCfg.hover.disableTrafficLightPillStyle },
                            set: { v in appState.updateDockPreviewConfig { $0.hover.disableTrafficLightPillStyle = v } }
                        ))
                    }

                    SCHairlineDivider(tokens: tokens)
                    toggleRow(DockPreviewStrings.text(.showCloseMinAllLabel), isOn: Binding(
                        get: { dCfg.hover.showCloseAllMinimizeAll },
                        set: { v in appState.updateDockPreviewConfig { $0.hover.showCloseAllMinimizeAll = v } }
                    ))
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(DockPreviewStrings.text(.embedControlsLabel), isOn: Binding(
                        get: { dCfg.hover.embedControlsInPreviewFrames },
                        set: { v in appState.updateDockPreviewConfig { $0.hover.embedControlsInPreviewFrames = v } }
                    ))
                    SCHairlineDivider(tokens: tokens)
                    SCThinSliderRow(
                        title: DockPreviewStrings.text(.maxRowsLabel),
                        valueText: "\(dCfg.hover.maxRowsBottomDock)",
                        value: Binding(
                            get: { Double(dCfg.hover.maxRowsBottomDock) },
                            set: { v in appState.updateDockPreviewConfig { $0.hover.maxRowsBottomDock = Int(v.rounded()) } }
                        ),
                        range: Double(DockHoverPreviewConfig.minMaxGridCount)...Double(DockHoverPreviewConfig.maxMaxGridCount),
                        step: 1,
                        tokens: tokens
                    )
                    SCHairlineDivider(tokens: tokens)
                    SCThinSliderRow(
                        title: DockPreviewStrings.text(.maxColumnsLabel),
                        valueText: "\(dCfg.hover.maxColumnsSideDock)",
                        value: Binding(
                            get: { Double(dCfg.hover.maxColumnsSideDock) },
                            set: { v in appState.updateDockPreviewConfig { $0.hover.maxColumnsSideDock = Int(v.rounded()) } }
                        ),
                        range: Double(DockHoverPreviewConfig.minMaxGridCount)...Double(DockHoverPreviewConfig.maxMaxGridCount),
                        step: 1,
                        tokens: tokens
                    )
                }
            }

            // Window Display
            SCSectionCard(tokens: tokens, padding: 20) {
                VStack(alignment: .leading, spacing: 12) {
                    SCSectionOverline(title: DockPreviewStrings.text(.windowDisplaySectionTitle), tokens: tokens)

                    toggleRow(DockPreviewStrings.text(.currentSpaceOnlyLabel), isOn: Binding(get: { dCfg.hover.showCurrentSpaceOnly }, set: { v in appState.updateDockPreviewConfig { $0.hover.showCurrentSpaceOnly = v } }))
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(DockPreviewStrings.text(.currentMonitorOnlyLabel), isOn: Binding(get: { dCfg.hover.showCurrentMonitorOnly }, set: { v in appState.updateDockPreviewConfig { $0.hover.showCurrentMonitorOnly = v } }))
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(DockPreviewStrings.text(.showMinimizedToggle), isOn: Binding(get: { dCfg.hover.showMinimizedWindows }, set: { v in appState.updateDockPreviewConfig { $0.hover.showMinimizedWindows = v } }))
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(DockPreviewStrings.text(.showHiddenToggle), isOn: Binding(get: { dCfg.hover.showHiddenWindows }, set: { v in appState.updateDockPreviewConfig { $0.hover.showHiddenWindows = v } }))
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(DockPreviewStrings.text(.showWindowlessLabel), isOn: Binding(get: { dCfg.hover.showWindowlessApps }, set: { v in appState.updateDockPreviewConfig { $0.hover.showWindowlessApps = v } }))
                    SCHairlineDivider(tokens: tokens)
                    SCSettingRow(
                        title: DockPreviewStrings.text(.hideEmptyPreviewsTitle),
                        subtitle: DockPreviewStrings.text(.hideEmptyPreviewsDesc),
                        tokens: tokens
                    ) {
                        Toggle("", isOn: Binding(get: { dCfg.hover.hideEmptyPreviews }, set: { v in appState.updateDockPreviewConfig { $0.hover.hideEmptyPreviews = v } }))
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .controlSize(.small)
                            .accessibilityLabel(DockPreviewStrings.text(.hideEmptyPreviewsTitle))
                    }
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(DockPreviewStrings.text(.ignoreSingleWindowLabel), isOn: Binding(get: { dCfg.hover.ignoreSingleWindowApps }, set: { v in appState.updateDockPreviewConfig { $0.hover.ignoreSingleWindowApps = v } }))
                    SCHairlineDivider(tokens: tokens)
                    SCSettingRow(title: DockPreviewStrings.text(.windowSortOrderLabel), tokens: tokens) {
                        enumMenu(options: DockWindowSortOrder.allCases, selection: dCfg.hover.windowSortOrder, label: { $0.localizedTitle }) { val in
                            appState.updateDockPreviewConfig { $0.hover.windowSortOrder = val }
                        }
                    }
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(DockPreviewStrings.text(.keepOnTerminateLabel), isOn: Binding(get: { dCfg.hover.keepPreviewOnAppTerminate }, set: { v in appState.updateDockPreviewConfig { $0.hover.keepPreviewOnAppTerminate = v } }))
                }
            }

            // Dock Interaction
            SCSectionCard(tokens: tokens, padding: 20) {
                VStack(alignment: .leading, spacing: 12) {
                    SCSectionOverline(title: DockPreviewStrings.text(.dockInteractionSectionTitle), tokens: tokens)

                    toggleRow(DockPreviewStrings.text(.middleClickCloseToggle), isOn: Binding(get: { dCfg.hover.middleClickToClose }, set: { v in appState.updateDockPreviewConfig { $0.hover.middleClickToClose = v } }))
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(DockPreviewStrings.text(.hoverPeekToggle), isOn: Binding(get: { dCfg.hover.hoverPeekWindow }, set: { v in appState.updateDockPreviewConfig { $0.hover.hoverPeekWindow = v } }))
                    SCHairlineDivider(tokens: tokens)
                    SCSettingRow(title: DockPreviewStrings.text(.quickQuitToggle), subtitle: DockPreviewStrings.text(.quickQuitSubtitle), tokens: tokens) {
                        Toggle("", isOn: Binding(get: { dCfg.dockGestures.quickQuitEnabled }, set: { v in appState.updateDockPreviewConfig { $0.dockGestures.quickQuitEnabled = v } }))
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .controlSize(.small)
                            .accessibilityLabel(DockPreviewStrings.text(.quickQuitToggle))
                    }
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(DockPreviewStrings.text(.quitOnLastWindowLabel), isOn: Binding(get: { dCfg.hover.quitAppWhenClosingLastWindow }, set: { v in appState.updateDockPreviewConfig { $0.hover.quitAppWhenClosingLastWindow = v } }))
                    SCHairlineDivider(tokens: tokens)
                    SCThinSliderRow(
                        title: DockPreviewStrings.text(.windowBufferLabel),
                        valueText: "\(dCfg.hover.windowBufferPx) px",
                        value: Binding(
                            get: { Double(dCfg.hover.windowBufferPx) },
                            set: { v in appState.updateDockPreviewConfig { $0.hover.windowBufferPx = Int(v.rounded()) } }
                        ),
                        range: Double(DockHoverPreviewConfig.minWindowBufferPx)...Double(DockHoverPreviewConfig.maxWindowBufferPx),
                        step: 1,
                        tokens: tokens
                    )
                    SCHairlineDivider(tokens: tokens)
                    SCThinSliderRow(
                        title: DockPreviewStrings.text(.hoverDelayLabel),
                        valueText: "\(dCfg.hover.hoverDelayMs) ms",
                        value: Binding(
                            get: { Double(dCfg.hover.hoverDelayMs) },
                            set: { v in appState.updateDockPreviewConfig { $0.hover.hoverDelayMs = Int(v.rounded()) } }
                        ),
                        range: Double(DockHoverPreviewConfig.minHoverDelayMs)...Double(DockHoverPreviewConfig.maxHoverDelayMs),
                        step: 20,
                        tokens: tokens
                    )
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(DockPreviewStrings.text(.onlyDelayInitialLabel), isOn: Binding(get: { dCfg.hover.onlyDelayInitialOpen }, set: { v in appState.updateDockPreviewConfig { $0.hover.onlyDelayInitialOpen = v } }))
                    SCHairlineDivider(tokens: tokens)
                    SCThinSliderRow(
                        title: DockPreviewStrings.text(.fadeOutDurationLabel),
                        valueText: String(format: "%.2f s", Double(dCfg.hover.fadeOutDurationMs) / 1000.0),
                        value: Binding(
                            get: { Double(dCfg.hover.fadeOutDurationMs) },
                            set: { v in appState.updateDockPreviewConfig { $0.hover.fadeOutDurationMs = Int(v.rounded()) } }
                        ),
                        range: Double(DockHoverPreviewConfig.minFadeOutDurationMs)...Double(DockHoverPreviewConfig.maxFadeOutDurationMs),
                        step: 50,
                        tokens: tokens
                    )
                    SCHairlineDivider(tokens: tokens)
                    SCThinSliderRow(
                        title: DockPreviewStrings.text(.dismissDelayLabel),
                        valueText: "\(dCfg.hover.dismissDelayMs) ms",
                        value: Binding(
                            get: { Double(dCfg.hover.dismissDelayMs) },
                            set: { v in appState.updateDockPreviewConfig { $0.hover.dismissDelayMs = Int(v.rounded()) } }
                        ),
                        range: Double(DockHoverPreviewConfig.minDismissDelayMs)...Double(DockHoverPreviewConfig.maxDismissDelayMs),
                        step: 20,
                        tokens: tokens
                    )
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(DockPreviewStrings.text(.preventReappearFadeLabel), isOn: Binding(get: { dCfg.hover.preventReappearDuringFadeOut }, set: { v in appState.updateDockPreviewConfig { $0.hover.preventReappearDuringFadeOut = v } }))
                }
            }
        }
    }

    // Enabled Traffic Light Buttons multi-select menu + interactive toggle chips
    private var enabledTrafficLightButtonsControl: some View {
        let enabledSet = Set(dCfg.hover.enabledTrafficLightButtons)
        let summaryText: String = {
            let names = DockTrafficLightButton.allCases.filter { enabledSet.contains($0) }.map(\.localizedTitle)
            if names.count <= 3 {
                return names.isEmpty ? "—" : names.joined(separator: ", ")
            }
            return "\(names.count) / \(DockTrafficLightButton.allCases.count)"
        }()

        return VStack(alignment: .leading, spacing: 10) {
            SCSettingRow(title: DockPreviewStrings.text(.enabledButtonsLabel), tokens: tokens) {
                Menu {
                    ForEach(DockTrafficLightButton.allCases) { btn in
                        Toggle(btn.localizedTitle, isOn: trafficLightToggleBinding(for: btn))
                    }
                } label: {
                    SCInlineDropdownLabel(value: summaryText, tokens: tokens)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 112), spacing: 8)], alignment: .leading, spacing: 8) {
                ForEach(DockTrafficLightButton.allCases) { btn in
                    let isOn = enabledSet.contains(btn)
                    Button {
                        toggleTrafficLightButton(btn, newValue: !isOn)
                    } label: {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(isOn ? btn.accentColor : tokens.textMuted.opacity(0.35))
                                .frame(width: 9, height: 9)
                            Text(btn.localizedTitle)
                                .font(.system(size: 11.5, weight: isOn ? .semibold : .regular))
                                .foregroundStyle(isOn ? tokens.textPrimary : tokens.textSecondary)
                                .lineLimit(1)
                            Spacer(minLength: 0)
                            if isOn {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 9.5, weight: .bold))
                                    .foregroundStyle(tokens.accentText)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(isOn ? tokens.accentSoft : tokens.surfaceControl.opacity(0.65))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(isOn ? tokens.accent.opacity(0.45) : tokens.borderSubtle, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
        }
    }

    private func trafficLightToggleBinding(for button: DockTrafficLightButton) -> Binding<Bool> {
        Binding(
            get: { dCfg.hover.enabledTrafficLightButtons.contains(button) },
            set: { newValue in toggleTrafficLightButton(button, newValue: newValue) }
        )
    }

    private func toggleTrafficLightButton(_ button: DockTrafficLightButton, newValue: Bool) {
        var next = Set(dCfg.hover.enabledTrafficLightButtons)
        if newValue {
            next.insert(button)
        } else {
            next.remove(button)
        }
        let ordered = DockTrafficLightButton.allCases.filter { next.contains($0) }
        appState.updateDockPreviewConfig { cfg in
            cfg.hover.enabledTrafficLightButtons = ordered
        }
        if ordered.isEmpty {
            showAllButtonsDisabledAlert = true
        }
    }

    // MARK: - Subtab 2: Appearance (Matches DockDoor Appearance Page)

    private var appearanceSubtab: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Window Preview Size
            SCSectionCard(tokens: tokens, padding: 20) {
                VStack(alignment: .leading, spacing: 12) {
                    SCSectionOverline(title: DockPreviewStrings.text(.previewSizeSectionTitle), tokens: tokens)

                    toggleRow(DockPreviewStrings.text(.lockAspectRatioLabel), isOn: Binding(
                        get: { dCfg.hover.lockAspectRatio16x10 },
                        set: { locked in
                            appState.updateDockPreviewConfig { cfg in
                                cfg.hover.lockAspectRatio16x10 = locked
                                if locked {
                                    cfg.hover.previewHeightPx = max(DockHoverPreviewConfig.minPreviewHeightPx, min(DockHoverPreviewConfig.maxPreviewHeightPx, Int((Double(cfg.hover.previewWidthPx) * 10.0 / 16.0).rounded())))
                                }
                            }
                        }
                    ))
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(DockPreviewStrings.text(.dynamicSizingLabel), isOn: Binding(
                        get: { dCfg.hover.dynamicImageSizing },
                        set: { v in appState.updateDockPreviewConfig { $0.hover.dynamicImageSizing = v } }
                    ))
                    SCHairlineDivider(tokens: tokens)
                    SCThinSliderRow(
                        title: DockPreviewStrings.text(.previewWidthLabel),
                        valueText: "\(dCfg.hover.previewWidthPx) px",
                        value: Binding(
                            get: { Double(dCfg.hover.previewWidthPx) },
                            set: { v in
                                appState.updateDockPreviewConfig { cfg in
                                    let w = Int(v.rounded())
                                    cfg.hover.previewWidthPx = w
                                    if cfg.hover.lockAspectRatio16x10 {
                                        cfg.hover.previewHeightPx = max(DockHoverPreviewConfig.minPreviewHeightPx, min(DockHoverPreviewConfig.maxPreviewHeightPx, Int((Double(w) * 10.0 / 16.0).rounded())))
                                    }
                                }
                            }
                        ),
                        range: Double(DockHoverPreviewConfig.minPreviewWidthPx)...Double(DockHoverPreviewConfig.maxPreviewWidthPx),
                        step: 2,
                        tokens: tokens
                    )
                    SCHairlineDivider(tokens: tokens)
                    SCThinSliderRow(
                        title: DockPreviewStrings.text(.previewHeightLabel),
                        valueText: "\(dCfg.hover.previewHeightPx) px",
                        value: Binding(
                            get: { Double(dCfg.hover.previewHeightPx) },
                            set: { v in
                                appState.updateDockPreviewConfig { cfg in
                                    let h = Int(v.rounded())
                                    cfg.hover.previewHeightPx = h
                                    if cfg.hover.lockAspectRatio16x10 {
                                        cfg.hover.previewWidthPx = max(DockHoverPreviewConfig.minPreviewWidthPx, min(DockHoverPreviewConfig.maxPreviewWidthPx, Int((Double(h) * 16.0 / 10.0).rounded())))
                                    }
                                }
                            }
                        ),
                        range: Double(DockHoverPreviewConfig.minPreviewHeightPx)...Double(DockHoverPreviewConfig.maxPreviewHeightPx),
                        step: 2,
                        tokens: tokens
                    )
                    let ratioText = String(format: "%.2f : 1", Double(dCfg.hover.previewWidthPx) / max(1.0, Double(dCfg.hover.previewHeightPx)))
                    Text("\(DockPreviewStrings.text(.aspectRatioNote)) \(dCfg.hover.lockAspectRatio16x10 ? "16:10" : ratioText)")
                        .font(.system(size: 11))
                        .foregroundStyle(tokens.textMuted)
                }
            }

            // Background
            SCSectionCard(tokens: tokens, padding: 20) {
                VStack(alignment: .leading, spacing: 12) {
                    SCSectionOverline(title: DockPreviewStrings.text(.backgroundSectionTitle), tokens: tokens)

                    SCSettingRow(title: DockPreviewStrings.text(.bgStyleLabel), tokens: tokens) {
                        enumMenu(options: DockPreviewBackgroundStyle.allCases, selection: dCfg.hover.backgroundStyle, label: { $0.localizedTitle }) { val in
                            appState.updateDockPreviewConfig { $0.hover.backgroundStyle = val }
                        }
                    }
                    SCHairlineDivider(tokens: tokens)
                    SCThinSliderRow(
                        title: DockPreviewStrings.text(.bgOpacityLabel),
                        valueText: String(format: "%.2f", dCfg.hover.backgroundOpacity),
                        value: Binding(
                            get: { dCfg.hover.backgroundOpacity },
                            set: { v in appState.updateDockPreviewConfig { $0.hover.backgroundOpacity = v } }
                        ),
                        range: DockHoverPreviewConfig.minBackgroundOpacity...DockHoverPreviewConfig.maxBackgroundOpacity,
                        step: 0.05,
                        tokens: tokens
                    )
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(DockPreviewStrings.text(.refractionLabel), isOn: Binding(get: { dCfg.hover.refractionEnabled }, set: { v in appState.updateDockPreviewConfig { $0.hover.refractionEnabled = v } }))
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(DockPreviewStrings.text(.shadowBeneathLabel), isOn: Binding(get: { dCfg.hover.showShadowBeneathPreviews }, set: { v in appState.updateDockPreviewConfig { $0.hover.showShadowBeneathPreviews = v } }))
                }
            }

            // General Appearance
            SCSectionCard(tokens: tokens, padding: 20) {
                VStack(alignment: .leading, spacing: 12) {
                    SCSectionOverline(title: DockPreviewStrings.text(.generalAppearanceSectionTitle), tokens: tokens)

                    SCThinSliderRow(
                        title: DockPreviewStrings.text(.spacingScaleLabel),
                        valueText: String(format: "%.2f×", dCfg.hover.spacingScale),
                        value: Binding(
                            get: { dCfg.hover.spacingScale },
                            set: { v in appState.updateDockPreviewConfig { $0.hover.spacingScale = v } }
                        ),
                        range: DockHoverPreviewConfig.minSpacingScale...DockHoverPreviewConfig.maxSpacingScale,
                        step: 0.05,
                        tokens: tokens
                    )
                    SCHairlineDivider(tokens: tokens)
                    SCThinSliderRow(
                        title: DockPreviewStrings.text(.unselectedOpacityLabel),
                        valueText: String(format: "%.2f", dCfg.hover.unselectedContentOpacity),
                        value: Binding(
                            get: { dCfg.hover.unselectedContentOpacity },
                            set: { v in appState.updateDockPreviewConfig { $0.hover.unselectedContentOpacity = v } }
                        ),
                        range: DockHoverPreviewConfig.minUnselectedOpacity...DockHoverPreviewConfig.maxUnselectedOpacity,
                        step: 0.05,
                        tokens: tokens
                    )
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(DockPreviewStrings.text(.roundedCornersLabel), isOn: Binding(get: { dCfg.hover.roundedCorners }, set: { v in appState.updateDockPreviewConfig { $0.hover.roundedCorners = v } }))
                    if dCfg.hover.roundedCorners {
                        SCHairlineDivider(tokens: tokens)
                        SCThinSliderRow(
                            title: DockPreviewStrings.text(.cornerRadiusLabel),
                            valueText: "\(Int(dCfg.hover.cornerRadiusPt.rounded())) pt",
                            value: Binding(
                                get: { dCfg.hover.cornerRadiusPt },
                                set: { v in appState.updateDockPreviewConfig { $0.hover.cornerRadiusPt = v } }
                            ),
                            range: DockHoverPreviewConfig.minCornerRadiusPt...DockHoverPreviewConfig.maxCornerRadiusPt,
                            step: 1,
                            tokens: tokens
                        )
                    }
                    SCHairlineDivider(tokens: tokens)
                    SCSettingRow(title: DockPreviewStrings.text(.titleOverflowLabel), tokens: tokens) {
                        enumMenu(options: DockTitleOverflowStyle.allCases, selection: dCfg.hover.titleOverflow, label: { $0.localizedTitle }) { val in
                            appState.updateDockPreviewConfig { $0.hover.titleOverflow = val }
                        }
                    }
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(DockPreviewStrings.text(.distinguishMinHiddenLabel), isOn: Binding(get: { dCfg.hover.distinguishMinimizedHidden }, set: { v in appState.updateDockPreviewConfig { $0.hover.distinguishMinimizedHidden = v } }))
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(DockPreviewStrings.text(.controlsOnMinHiddenLabel), isOn: Binding(get: { dCfg.hover.showControlsOnMinimizedHidden }, set: { v in appState.updateDockPreviewConfig { $0.hover.showControlsOnMinimizedHidden = v } }))
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(DockPreviewStrings.text(.showSpaceNumberLabel), isOn: Binding(get: { dCfg.hover.showSpaceNumberOnPreviews }, set: { v in appState.updateDockPreviewConfig { $0.hover.showSpaceNumberOnPreviews = v } }))
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(DockPreviewStrings.text(.quitForWindowlessLabel), isOn: Binding(get: { dCfg.hover.showQuitForWindowlessApps }, set: { v in appState.updateDockPreviewConfig { $0.hover.showQuitForWindowlessApps = v } }))
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(DockPreviewStrings.text(.hideCardBgLabel), isOn: Binding(get: { dCfg.hover.hidePreviewCardBackground }, set: { v in appState.updateDockPreviewConfig { $0.hover.hidePreviewCardBackground = v } }))
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(DockPreviewStrings.text(.hideContainerBgLabel), isOn: Binding(get: { dCfg.hover.hideHoverContainerBackground }, set: { v in appState.updateDockPreviewConfig { $0.hover.hideHoverContainerBackground = v } }))
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(DockPreviewStrings.text(.showActiveBorderLabel), isOn: Binding(get: { dCfg.hover.showActiveWindowBorder }, set: { v in appState.updateDockPreviewConfig { $0.hover.showActiveWindowBorder = v } }))
                }
            }

            // Compact Mode & Highlight
            SCSectionCard(tokens: tokens, padding: 20) {
                VStack(alignment: .leading, spacing: 12) {
                    SCSectionOverline(title: DockPreviewStrings.text(.compactModeSectionTitle), tokens: tokens)

                    SCSettingRow(title: DockPreviewStrings.text(.displayModeLabel), tokens: tokens) {
                        enumMenu(options: DockPreviewDisplayMode.allCases, selection: dCfg.hover.displayMode, label: { $0.localizedTitle }) { val in
                            appState.updateDockPreviewConfig { $0.hover.displayMode = val }
                        }
                    }
                    if dCfg.hover.displayMode == .auto {
                        SCHairlineDivider(tokens: tokens)
                        SCThinSliderRow(
                            title: DockPreviewStrings.text(.autoCompactThresholdLabel),
                            valueText: "\(dCfg.hover.autoCompactThreshold)",
                            value: Binding(
                                get: { Double(dCfg.hover.autoCompactThreshold) },
                                set: { v in appState.updateDockPreviewConfig { $0.hover.autoCompactThreshold = Int(v.rounded()) } }
                            ),
                            range: Double(DockHoverPreviewConfig.minCompactThreshold)...Double(DockHoverPreviewConfig.maxCompactThreshold),
                            step: 1,
                            tokens: tokens
                        )
                    }
                    SCHairlineDivider(tokens: tokens)
                    SCSettingRow(title: DockPreviewStrings.text(.compactItemSizeLabel), tokens: tokens) {
                        enumMenu(options: DockPreviewCardSize.allCases, selection: dCfg.hover.compactItemSize, label: { $0.localizedTitle }) { val in
                            appState.updateDockPreviewConfig { $0.hover.compactItemSize = val }
                        }
                    }
                    SCHairlineDivider(tokens: tokens)
                    SCSettingRow(title: DockPreviewStrings.text(.compactTitleFormatLabel), tokens: tokens) {
                        enumMenu(options: DockCompactTitleFormat.allCases, selection: dCfg.hover.compactTitleFormat, label: { $0.localizedTitle }) { val in
                            appState.updateDockPreviewConfig { $0.hover.compactTitleFormat = val }
                        }
                    }
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(DockPreviewStrings.text(.hideCompactLightsLabel), isOn: Binding(get: { dCfg.hover.hideCompactTrafficLights }, set: { v in appState.updateDockPreviewConfig { $0.hover.hideCompactTrafficLights = v } }))
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(DockPreviewStrings.text(.customHoverHighlightLabel), isOn: Binding(get: { dCfg.hover.useCustomHoverHighlight }, set: { v in appState.updateDockPreviewConfig { $0.hover.useCustomHoverHighlight = v } }))
                    SCHairlineDivider(tokens: tokens)
                    SCThinSliderRow(
                        title: DockPreviewStrings.text(.highlightOpacityLabel),
                        valueText: String(format: "%.2f", dCfg.hover.hoverHighlightOpacity),
                        value: Binding(
                            get: { dCfg.hover.hoverHighlightOpacity },
                            set: { v in appState.updateDockPreviewConfig { $0.hover.hoverHighlightOpacity = v } }
                        ),
                        range: DockHoverPreviewConfig.minHoverHighlightOpacity...DockHoverPreviewConfig.maxHoverHighlightOpacity,
                        step: 0.05,
                        tokens: tokens
                    )
                }
            }

            // Active App Dock Indicator
            SCSectionCard(tokens: tokens, padding: 20) {
                VStack(alignment: .leading, spacing: 12) {
                    SCSectionOverline(title: DockPreviewStrings.text(.indicatorSectionTitle), tokens: tokens)
                    toggleRow(DockPreviewStrings.text(.indicatorEnableToggle), isOn: Binding(get: { dCfg.activeIndicator.isEnabled }, set: { v in appState.updateDockPreviewConfig { $0.activeIndicator.isEnabled = v } }))
                    if dCfg.activeIndicator.isEnabled {
                        SCHairlineDivider(tokens: tokens)
                        SCSettingRow(title: DockPreviewStrings.text(.indicatorStyleLabel), tokens: tokens) {
                            enumMenu(options: DockIndicatorStyle.allCases, selection: dCfg.activeIndicator.style, label: { $0.localizedTitle }) { val in
                                appState.updateDockPreviewConfig { $0.activeIndicator.style = val }
                            }
                        }
                        SCHairlineDivider(tokens: tokens)
                        SCThinSliderRow(
                            title: DockPreviewStrings.text(.indicatorThicknessLabel),
                            valueText: "\(Int(dCfg.activeIndicator.thicknessPt.rounded())) pt",
                            value: Binding(
                                get: { dCfg.activeIndicator.thicknessPt },
                                set: { v in appState.updateDockPreviewConfig { $0.activeIndicator.thicknessPt = v } }
                            ),
                            range: DockActiveIndicatorConfig.minThicknessPt...DockActiveIndicatorConfig.maxThicknessPt,
                            step: 1,
                            tokens: tokens
                        )
                        if dCfg.activeIndicator.style != .dot {
                            SCHairlineDivider(tokens: tokens)
                            SCThinSliderRow(
                                title: DockPreviewStrings.text(.indicatorLengthLabel),
                                valueText: "\(Int(dCfg.activeIndicator.lengthPt.rounded())) pt",
                                value: Binding(
                                    get: { dCfg.activeIndicator.lengthPt },
                                    set: { v in appState.updateDockPreviewConfig { $0.activeIndicator.lengthPt = v } }
                                ),
                                range: DockActiveIndicatorConfig.minLengthPt...DockActiveIndicatorConfig.maxLengthPt,
                                step: 2,
                                tokens: tokens
                            )
                        }
                        SCHairlineDivider(tokens: tokens)
                        toggleRow(DockPreviewStrings.text(.indicatorUseAccentToggle), isOn: Binding(get: { dCfg.activeIndicator.useAccentColor }, set: { v in appState.updateDockPreviewConfig { $0.activeIndicator.useAccentColor = v } }))
                        SCHairlineDivider(tokens: tokens)
                        toggleRow(DockPreviewStrings.text(.indicatorHideFullscreenToggle), isOn: Binding(get: { dCfg.activeIndicator.hideInFullscreen }, set: { v in appState.updateDockPreviewConfig { $0.activeIndicator.hideInFullscreen = v } }))
                    }
                }
            }
        }
    }

    // MARK: - Subtab 3: Widgets (Folder Pop, Media + Lyrics, Calendar)

    private var widgetsSubtab: some View {
        VStack(alignment: .leading, spacing: 16) {
            SCSectionCard(tokens: tokens, padding: 20) {
                VStack(alignment: .leading, spacing: 12) {
                    SCSectionOverline(title: DockPreviewStrings.text(.folderSectionTitle), tokens: tokens)
                    toggleRow(DockPreviewStrings.text(.folderEnableToggle), isOn: Binding(get: { dCfg.folderPop.isEnabled }, set: { v in appState.updateDockPreviewConfig { $0.folderPop.isEnabled = v } }))
                    if dCfg.folderPop.isEnabled {
                        SCHairlineDivider(tokens: tokens)
                        SCSettingRow(title: DockPreviewStrings.text(.folderSortLabel), tokens: tokens) {
                            enumMenu(options: DockFolderSortBy.allCases, selection: dCfg.folderPop.defaultSort, label: { $0.localizedTitle }) { val in
                                appState.updateDockPreviewConfig { $0.folderPop.defaultSort = val }
                            }
                        }
                        SCHairlineDivider(tokens: tokens)
                        toggleRow(DockPreviewStrings.text(.folderSortAscendingToggle), isOn: Binding(get: { dCfg.folderPop.sortAscending }, set: { v in appState.updateDockPreviewConfig { $0.folderPop.sortAscending = v } }))
                        SCHairlineDivider(tokens: tokens)
                        toggleRow(DockPreviewStrings.text(.folderShowHiddenToggle), isOn: Binding(get: { dCfg.folderPop.showHiddenFiles }, set: { v in appState.updateDockPreviewConfig { $0.folderPop.showHiddenFiles = v } }))
                        SCHairlineDivider(tokens: tokens)
                        SCThinSliderRow(
                            title: DockPreviewStrings.text(.folderMaxItemsLabel),
                            valueText: "\(dCfg.folderPop.maxItems)",
                            value: Binding(
                                get: { Double(dCfg.folderPop.maxItems) },
                                set: { v in appState.updateDockPreviewConfig { $0.folderPop.maxItems = Int(v.rounded()) } }
                            ),
                            range: Double(DockFolderPopConfig.minItems)...Double(DockFolderPopConfig.maxItemsAllowed),
                            step: 4,
                            tokens: tokens
                        )
                    }
                }
            }

            SCSectionCard(tokens: tokens, padding: 20) {
                VStack(alignment: .leading, spacing: 12) {
                    SCSectionOverline(title: DockPreviewStrings.text(.mediaSectionTitle), tokens: tokens)
                    toggleRow(DockPreviewStrings.text(.mediaEnableToggle), isOn: Binding(get: { dCfg.mediaWidget.isEnabled }, set: { v in appState.updateDockPreviewConfig { $0.mediaWidget.isEnabled = v } }))
                    if dCfg.mediaWidget.isEnabled {
                        SCHairlineDivider(tokens: tokens)
                        toggleRow(DockPreviewStrings.text(.mediaMusicToggle), isOn: Binding(get: { dCfg.mediaWidget.showAppleMusic }, set: { v in appState.updateDockPreviewConfig { $0.mediaWidget.showAppleMusic = v } }))
                        SCHairlineDivider(tokens: tokens)
                        toggleRow(DockPreviewStrings.text(.mediaSpotifyToggle), isOn: Binding(get: { dCfg.mediaWidget.showSpotify }, set: { v in appState.updateDockPreviewConfig { $0.mediaWidget.showSpotify = v } }))
                        SCHairlineDivider(tokens: tokens)
                        SCSettingRow(
                            title: DockPreviewStrings.text(.mediaLyricsToggle),
                            subtitle: DockPreviewStrings.text(.mediaLyricsPrivacyNote),
                            tokens: tokens
                        ) {
                            Toggle("", isOn: Binding(get: { dCfg.mediaWidget.allowOnlineLyrics }, set: { v in appState.updateDockPreviewConfig { $0.mediaWidget.allowOnlineLyrics = v } }))
                                .labelsHidden()
                                .toggleStyle(.switch)
                                .controlSize(.small)
                                .accessibilityLabel(DockPreviewStrings.text(.mediaLyricsToggle))
                        }
                    }
                }
            }

            SCSectionCard(tokens: tokens, padding: 20) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        SCSectionOverline(title: DockPreviewStrings.text(.calendarSectionTitle), tokens: tokens)
                        Spacer()
                        switch runtime.calendarAuthStatus {
                        case .authorized:
                            SCStatusPill(title: DockPreviewStrings.text(.calendarAuthGranted), color: tokens.statusPositive, textColor: tokens.statusPositiveText, tokens: tokens)
                        case .denied:
                            SCStatusPill(title: DockPreviewStrings.text(.calendarAuthDenied), color: tokens.statusDanger, textColor: tokens.statusDangerText, tokens: tokens)
                        case .notDetermined:
                            Button(DockPreviewStrings.text(.calendarGrantButton)) {
                                Task { @MainActor in await runtime.requestCalendarPermission() }
                            }
                            .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
                        }
                    }

                    toggleRow(DockPreviewStrings.text(.calendarEnableToggle), isOn: Binding(
                        get: { dCfg.calendarWidget.isEnabled },
                        set: { on in
                            appState.updateDockPreviewConfig { $0.calendarWidget.isEnabled = on }
                            if on && runtime.calendarAuthStatus == .notDetermined {
                                Task { @MainActor in await runtime.requestCalendarPermission() }
                            }
                        }
                    ))
                    if dCfg.calendarWidget.isEnabled {
                        SCHairlineDivider(tokens: tokens)
                        toggleRow(DockPreviewStrings.text(.calendarAllDayToggle), isOn: Binding(get: { dCfg.calendarWidget.showAllDayEvents }, set: { v in appState.updateDockPreviewConfig { $0.calendarWidget.showAllDayEvents = v } }))
                        SCHairlineDivider(tokens: tokens)
                        toggleRow(DockPreviewStrings.text(.calendarJoinToggle), isOn: Binding(get: { dCfg.calendarWidget.showJoinMeetingButton }, set: { v in appState.updateDockPreviewConfig { $0.calendarWidget.showJoinMeetingButton = v } }))
                        SCHairlineDivider(tokens: tokens)
                        SCThinSliderRow(
                            title: DockPreviewStrings.text(.calendarMaxEventsLabel),
                            valueText: "\(dCfg.calendarWidget.maxEvents)",
                            value: Binding(
                                get: { Double(dCfg.calendarWidget.maxEvents) },
                                set: { v in appState.updateDockPreviewConfig { $0.calendarWidget.maxEvents = Int(v.rounded()) } }
                            ),
                            range: Double(DockCalendarWidgetConfig.minEvents)...Double(DockCalendarWidgetConfig.maxEventsAllowed),
                            step: 1,
                            tokens: tokens
                        )
                    }
                }
            }
        }
    }

    // MARK: - Subtab 4: Gestures & Snap

    private var gesturesSnapSubtab: some View {
        VStack(alignment: .leading, spacing: 16) {
            SCSectionCard(tokens: tokens, padding: 20) {
                VStack(alignment: .leading, spacing: 12) {
                    SCSectionOverline(title: DockPreviewStrings.text(.dockGesturesSectionTitle), tokens: tokens)
                    SCSettingRow(title: DockPreviewStrings.text(.dockScrollLabel), tokens: tokens) {
                        enumMenu(options: DockScrollAction.allCases, selection: dCfg.dockGestures.scrollAction, label: { $0.localizedTitle }) { val in
                            appState.updateDockPreviewConfig { $0.dockGestures.scrollAction = val }
                        }
                    }
                    SCHairlineDivider(tokens: tokens)
                    SCSettingRow(
                        title: DockPreviewStrings.text(.quickQuitToggle),
                        subtitle: DockPreviewStrings.text(.quickQuitSubtitle),
                        tokens: tokens
                    ) {
                        Toggle("", isOn: Binding(get: { dCfg.dockGestures.quickQuitEnabled }, set: { v in appState.updateDockPreviewConfig { $0.dockGestures.quickQuitEnabled = v } }))
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .controlSize(.small)
                            .accessibilityLabel(DockPreviewStrings.text(.quickQuitToggle))
                    }
                }
            }

            SCSectionCard(tokens: tokens, padding: 20) {
                VStack(alignment: .leading, spacing: 12) {
                    SCSectionOverline(title: DockPreviewStrings.text(.windowSnapSectionTitle), tokens: tokens)
                    toggleRow(DockPreviewStrings.text(.windowSnapEnableToggle), isOn: Binding(get: { dCfg.windowSnap.isEnabled }, set: { v in appState.updateDockPreviewConfig { $0.windowSnap.isEnabled = v } }))
                    if dCfg.windowSnap.isEnabled {
                        SCHairlineDivider(tokens: tokens)
                        SCSettingRow(title: DockPreviewStrings.text(.moveModifierLabel), tokens: tokens) {
                            enumMenu(options: WindowSnapModifier.allCases, selection: dCfg.windowSnap.moveModifier, label: { $0.displayTitle }) { val in
                                appState.updateDockPreviewConfig { cfg in
                                    if cfg.windowSnap.resizeModifier == val {
                                        cfg.windowSnap.resizeModifier = cfg.windowSnap.moveModifier
                                    }
                                    cfg.windowSnap.moveModifier = val
                                }
                            }
                        }
                        SCHairlineDivider(tokens: tokens)
                        SCSettingRow(title: DockPreviewStrings.text(.resizeModifierLabel), tokens: tokens) {
                            enumMenu(options: WindowSnapModifier.allCases, selection: dCfg.windowSnap.resizeModifier, label: { $0.displayTitle }) { val in
                                appState.updateDockPreviewConfig { cfg in
                                    if cfg.windowSnap.moveModifier == val {
                                        cfg.windowSnap.moveModifier = cfg.windowSnap.resizeModifier
                                    }
                                    cfg.windowSnap.resizeModifier = val
                                }
                            }
                        }
                        SCHairlineDivider(tokens: tokens)
                        toggleRow(DockPreviewStrings.text(.edgeSnapToggle), isOn: Binding(get: { dCfg.windowSnap.edgeSnapEnabled }, set: { v in appState.updateDockPreviewConfig { $0.windowSnap.edgeSnapEnabled = v } }))
                        SCHairlineDivider(tokens: tokens)
                        SCSettingRow(title: DockPreviewStrings.text(.snapGridPresetLabel), tokens: tokens) {
                            enumMenu(options: WindowSnapGridPreset.allCases, selection: dCfg.windowSnap.gridPreset, label: { $0.localizedTitle }) { val in
                                appState.updateDockPreviewConfig { $0.windowSnap.gridPreset = val }
                            }
                        }
                        SCHairlineDivider(tokens: tokens)
                        SCThinSliderRow(
                            title: DockPreviewStrings.text(.windowGapLabel),
                            valueText: "\(Int(dCfg.windowSnap.windowGapPt.rounded())) pt",
                            value: Binding(
                                get: { dCfg.windowSnap.windowGapPt },
                                set: { v in appState.updateDockPreviewConfig { $0.windowSnap.windowGapPt = v } }
                            ),
                            range: WindowSnapConfig.minGapPt...WindowSnapConfig.maxGapPt,
                            step: 2,
                            tokens: tokens
                        )
                    }
                }
            }
        }
    }

    // MARK: - Subtab 5: Filters, Advanced Tuning, Automation & Permissions

    private var filtersAdvancedSubtab: some View {
        let exampleScript = "osascript -e 'tell application \"SideClick\" to show previews'"

        return VStack(alignment: .leading, spacing: 16) {
            // Advanced Tuning
            SCSectionCard(tokens: tokens, padding: 20) {
                VStack(alignment: .leading, spacing: 12) {
                    SCSectionOverline(title: DockPreviewStrings.text(.advancedTuningSectionTitle), tokens: tokens)
                    toggleRow(DockPreviewStrings.text(.showSmallWindowsLabel), isOn: Binding(get: { dCfg.hover.showSmallWindowsUnder100px }, set: { v in appState.updateDockPreviewConfig { $0.hover.showSmallWindowsUnder100px = v } }))
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(DockPreviewStrings.text(.openNewOnWindowlessLabel), isOn: Binding(get: { dCfg.hover.openNewWindowOnWindowlessClick }, set: { v in appState.updateDockPreviewConfig { $0.hover.openNewWindowOnWindowlessClick = v } }))
                    SCHairlineDivider(tokens: tokens)
                    SCThinSliderRow(
                        title: DockPreviewStrings.text(.imageCacheLifespanLabel),
                        valueText: "\(dCfg.hover.imageCacheLifespanSec) s",
                        value: Binding(
                            get: { Double(dCfg.hover.imageCacheLifespanSec) },
                            set: { v in appState.updateDockPreviewConfig { $0.hover.imageCacheLifespanSec = Int(v.rounded()) } }
                        ),
                        range: Double(DockHoverPreviewConfig.minImageCacheLifespanSec)...Double(DockHoverPreviewConfig.maxImageCacheLifespanSec),
                        step: 5,
                        tokens: tokens
                    )
                }
            }

            // Excluded Apps
            SCSectionCard(tokens: tokens, padding: 20) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            SCSectionOverline(title: DockPreviewStrings.text(.excludedAppsTitle), tokens: tokens)
                            Text(DockPreviewStrings.text(.excludedAppsSubtitle))
                                .font(.system(size: 12))
                                .foregroundStyle(tokens.textMuted)
                        }
                        Spacer()
                        Button {
                            showAppPickerSheet = true
                        } label: {
                            Label(DockPreviewStrings.text(.pickAppButton), systemImage: "plus")
                        }
                        .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
                    }

                    if dCfg.filters.excludedBundleIds.isEmpty {
                        Text(DockPreviewStrings.text(.excludedAppsEmpty))
                            .font(.system(size: 12))
                            .foregroundStyle(tokens.textMuted)
                    } else {
                        ForEach(dCfg.filters.excludedBundleIds, id: \.self) { bid in
                            let resolvedAppName = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bid)
                                .flatMap { Bundle(url: $0)?.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? $0.deletingPathExtension().lastPathComponent }
                                ?? bid
                            HStack(spacing: 10) {
                                SCAppIconBadge(
                                    displayName: resolvedAppName,
                                    bundleIdentifier: bid,
                                    filePath: nil,
                                    size: 22
                                )
                                Text(resolvedAppName)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(tokens.textPrimary)
                                    .lineLimit(1)
                                Spacer()
                                Button {
                                    appState.updateDockPreviewConfig { cfg in
                                        cfg.filters.excludedBundleIds.removeAll { $0 == bid }
                                    }
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundStyle(tokens.textMuted)
                                        .frame(width: 24, height: 24)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("\(DockPreviewStrings.text(.removeButton)) \(resolvedAppName)")
                            }
                        }
                    }
                }
            }

            // Excluded Window Titles
            SCSectionCard(tokens: tokens, padding: 20) {
                VStack(alignment: .leading, spacing: 12) {
                    SCSectionOverline(title: DockPreviewStrings.text(.excludedTitlesTitle), tokens: tokens)
                    Text(DockPreviewStrings.text(.excludedTitlesSubtitle))
                        .font(.system(size: 12))
                        .foregroundStyle(tokens.textMuted)

                    HStack(spacing: 8) {
                        TextField(DockPreviewStrings.text(.excludedTitlesPlaceholder), text: $newTitleFilter)
                            .textFieldStyle(.roundedBorder)
                        Button(DockPreviewStrings.text(.addButton)) {
                            let trimmed = newTitleFilter.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !trimmed.isEmpty else { return }
                            appState.updateDockPreviewConfig { cfg in
                                if !cfg.filters.excludedTitleSubstrings.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) {
                                    cfg.filters.excludedTitleSubstrings.append(trimmed)
                                }
                            }
                            newTitleFilter = ""
                        }
                        .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
                    }

                    if dCfg.filters.excludedTitleSubstrings.isEmpty {
                        Text(DockPreviewStrings.text(.excludedTitlesEmpty))
                            .font(.system(size: 12))
                            .foregroundStyle(tokens.textMuted)
                    } else {
                        ForEach(dCfg.filters.excludedTitleSubstrings, id: \.self) { phrase in
                            HStack {
                                Text(phrase)
                                    .font(.system(size: 12))
                                    .foregroundStyle(tokens.textPrimary)
                                Spacer()
                                Button {
                                    appState.updateDockPreviewConfig { cfg in
                                        cfg.filters.excludedTitleSubstrings.removeAll { $0 == phrase }
                                    }
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundStyle(tokens.textMuted)
                                        .frame(width: 24, height: 24)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("\(DockPreviewStrings.text(.removeButton)) \(phrase)")
                            }
                        }
                    }
                }
            }

            // AppleScript Automation
            SCSectionCard(tokens: tokens, padding: 20) {
                VStack(alignment: .leading, spacing: 12) {
                    SCSectionOverline(title: DockPreviewStrings.text(.automationSectionTitle), tokens: tokens)
                    SCSettingRow(
                        title: DockPreviewStrings.text(.automationEnableToggle),
                        subtitle: DockPreviewStrings.text(.automationSubtitle),
                        tokens: tokens
                    ) {
                        Toggle("", isOn: Binding(get: { dCfg.automationEnabled }, set: { v in appState.updateDockPreviewConfig { $0.automationEnabled = v } }))
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .controlSize(.small)
                            .accessibilityLabel(DockPreviewStrings.text(.automationEnableToggle))
                    }
                    HStack(spacing: 10) {
                        Text(exampleScript)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(tokens.textSecondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 7).fill(tokens.surfaceControl))
                        Button(didCopyExample ? DockPreviewStrings.text(.automationCopiedNotice) : DockPreviewStrings.text(.automationCopyButton)) {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(exampleScript, forType: .string)
                            didCopyExample = true
                            Task { @MainActor in
                                try? await Task.sleep(for: .milliseconds(1600))
                                didCopyExample = false
                            }
                        }
                        .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
                    }
                }
            }

            // Shared Permissions
            SCSectionCard(tokens: tokens, padding: 20) {
                VStack(alignment: .leading, spacing: 12) {
                    SCSectionOverline(title: DockPreviewStrings.text(.permissionsSectionTitle), tokens: tokens)

                    SCSettingRow(
                        title: DockPreviewStrings.text(.permAccessibilityTitle),
                        subtitle: DockPreviewStrings.text(.permAccessibilityDesc),
                        tokens: tokens
                    ) {
                        if appState.permissionStatus.minimumGranted {
                            SCStatusPill(title: DockPreviewStrings.text(.permGranted), color: tokens.statusPositive, textColor: tokens.statusPositiveText, tokens: tokens)
                        } else {
                            Button {
                                SideClickPermissionFlowBridge.shared.requestAccessibility()
                            } label: {
                                SCStatusPill(title: DockPreviewStrings.text(.permNeeded), color: tokens.statusWarning, textColor: tokens.statusWarningText, tokens: tokens)
                                    .frame(minHeight: 24)
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint(L10n.text(.mappingsOpenPermissions))
                        }
                    }

                    SCHairlineDivider(tokens: tokens)

                    SCSettingRow(
                        title: DockPreviewStrings.text(.permScreenRecTitle),
                        subtitle: DockPreviewStrings.text(.permScreenRecDesc),
                        tokens: tokens
                    ) {
                        switch runtime.screenRecordingStatus {
                        case .granted:
                            SCStatusPill(title: DockPreviewStrings.text(.permGranted), color: tokens.statusPositive, textColor: tokens.statusPositiveText, tokens: tokens)
                        case .skipped:
                            Button(DockPreviewStrings.text(.screenRecReenableButton)) {
                                appState.updateDockPreviewConfig { $0.screenRecordingSkipped = false }
                                SideClickPermissionFlowBridge.shared.requestScreenRecording()
                            }
                            .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
                        case .notGranted:
                            Button(DockPreviewStrings.text(.screenRecGrantButton)) {
                                SideClickPermissionFlowBridge.shared.requestScreenRecording()
                            }
                            .buttonStyle(SCPrimaryButtonStyle(tokens: tokens))
                        }
                    }

                    SCHairlineDivider(tokens: tokens)

                    SCSettingRow(
                        title: DockPreviewStrings.text(.permCalendarTitle),
                        subtitle: DockPreviewStrings.text(.permCalendarDesc),
                        tokens: tokens
                    ) {
                        switch runtime.calendarAuthStatus {
                        case .authorized:
                            SCStatusPill(title: DockPreviewStrings.text(.permGranted), color: tokens.statusPositive, textColor: tokens.statusPositiveText, tokens: tokens)
                        case .denied:
                            SCStatusPill(title: DockPreviewStrings.text(.calendarAuthDenied), color: tokens.statusDanger, textColor: tokens.statusDangerText, tokens: tokens)
                        case .notDetermined:
                            Button(DockPreviewStrings.text(.calendarGrantButton)) {
                                Task { @MainActor in await runtime.requestCalendarPermission() }
                            }
                            .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
                        }
                    }
                }
            }

            HStack {
                Spacer()
                Button(DockPreviewStrings.text(.resetDefaults)) {
                    showResetConfirm = true
                }
                .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
            }
        }
    }

    // MARK: - Helpers

    private func toggleRow(_ title: String, isOn: Binding<Bool>) -> some View {
        SCSettingRow(title: title, tokens: tokens) {
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .accessibilityLabel(title)
        }
    }

    private func enumMenu<T: Hashable>(
        options: [T],
        selection: T,
        label: @escaping (T) -> String,
        onSelect: @escaping (T) -> Void
    ) -> some View {
        Menu {
            ForEach(options, id: \.self) { opt in
                Button { onSelect(opt) } label: {
                    if opt == selection {
                        Label(label(opt), systemImage: "checkmark")
                    } else {
                        Text(label(opt))
                    }
                }
            }
        } label: {
            SCInlineDropdownLabel(value: label(selection), tokens: tokens)
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
    }
}

// MARK: - Crisp Procedural Sample Thumbnails for Settings Live Preview Banner

private enum DockPreviewSampleArt {
    static func makeLandscape(width: Int, height: Int) -> CGImage? {
        guard let cs = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(
                  data: nil,
                  width: width,
                  height: height,
                  bitsPerComponent: 8,
                  bytesPerRow: 0,
                  space: cs,
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else { return nil }

        let w = CGFloat(width), h = CGFloat(height)
        // Sky gradient
        let skyColors = [
            CGColor(red: 0.14, green: 0.42, blue: 0.88, alpha: 1.0),
            CGColor(red: 0.56, green: 0.78, blue: 0.99, alpha: 1.0)
        ] as CFArray
        if let grad = CGGradient(colorsSpace: cs, colors: skyColors, locations: [0.0, 1.0]) {
            ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: h), end: CGPoint(x: 0, y: h * 0.35), options: [])
        }
        // Soft clouds
        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.82))
        ctx.fillEllipse(in: CGRect(x: w * 0.52, y: h * 0.62, width: w * 0.28, height: h * 0.16))
        ctx.fillEllipse(in: CGRect(x: w * 0.66, y: h * 0.66, width: w * 0.22, height: h * 0.14))
        ctx.fillEllipse(in: CGRect(x: w * 0.18, y: h * 0.68, width: w * 0.24, height: h * 0.12))
        // Rolling meadow hill
        let hillPath = CGMutablePath()
        hillPath.move(to: CGPoint(x: 0, y: 0))
        hillPath.addLine(to: CGPoint(x: 0, y: h * 0.44))
        hillPath.addQuadCurve(to: CGPoint(x: w, y: h * 0.34), control: CGPoint(x: w * 0.42, y: h * 0.62))
        hillPath.addLine(to: CGPoint(x: w, y: 0))
        hillPath.closeSubpath()
        ctx.addPath(hillPath)
        ctx.clip()
        let hillColors = [
            CGColor(red: 0.45, green: 0.76, blue: 0.14, alpha: 1.0),
            CGColor(red: 0.19, green: 0.45, blue: 0.08, alpha: 1.0)
        ] as CFArray
        if let grad = CGGradient(colorsSpace: cs, colors: hillColors, locations: [0.0, 1.0]) {
            ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: h * 0.56), end: CGPoint(x: 0, y: 0), options: [])
        }
        return ctx.makeImage()
    }

    static func makePortrait(width: Int, height: Int) -> CGImage? {
        guard let landscape = makeLandscape(width: height, height: width),
              let cs = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(
                  data: nil,
                  width: width,
                  height: height,
                  bitsPerComponent: 8,
                  bytesPerRow: 0,
                  space: cs,
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else { return nil }
        ctx.translateBy(x: CGFloat(width), y: 0)
        ctx.rotate(by: .pi / 2)
        ctx.draw(landscape, in: CGRect(x: 0, y: 0, width: height, height: width))
        return ctx.makeImage()
    }
}

// MARK: - App Picker Sheet

private struct DockPreviewAppPickerSheet: View {
    let existingBundleIDs: Set<String>
    let tokens: SideClickTokens
    let onSelect: (String) -> Void
    let onCancel: () -> Void

    @State private var query: String = ""
    @State private var apps: [DiscoveredAppInfo] = []
    @State private var isLoading: Bool = true

    private var filtered: [DiscoveredAppInfo] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return apps }
        return apps.filter { $0.appName.localizedStandardContains(q) || $0.bundleIdentifier.localizedStandardContains(q) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(DockPreviewStrings.text(.pickAppButton))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(tokens.textPrimary)
                Spacer()
                Button(DockPreviewStrings.text(.cancelButton), action: onCancel)
                    .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
            }

            TextField(DockPreviewStrings.text(.excludedTitlesPlaceholder), text: $query)
                .textFieldStyle(.roundedBorder)

            if isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 160)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 4) {
                        ForEach(filtered) { entry in
                            let already = existingBundleIDs.contains(entry.bundleIdentifier.lowercased())
                            Button {
                                guard !already else { return }
                                onSelect(entry.bundleIdentifier)
                            } label: {
                                HStack(spacing: 10) {
                                    SCAppIconBadge(
                                        displayName: entry.appName,
                                        bundleIdentifier: entry.bundleIdentifier,
                                        filePath: entry.bundlePath,
                                        size: 22
                                    )
                                    Text(entry.appName)
                                        .font(.system(size: 13))
                                        .foregroundStyle(already ? tokens.textMuted : tokens.textPrimary)
                                        .lineLimit(1)
                                    Spacer()
                                    if already {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundStyle(tokens.accentText)
                                    }
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 6)
                                .background(RoundedRectangle(cornerRadius: 7).fill(tokens.surfaceControl.opacity(0.45)))
                            }
                            .buttonStyle(.plain)
                            .disabled(already)
                        }
                    }
                }
            }
        }
        .padding(20)
        .frame(width: 400, height: 420)
        .background(tokens.surfaceCanvas)
        .task {
            let ownPID = ProcessInfo.processInfo.processIdentifier
            let running = NSWorkspace.shared.runningApplications
                .filter { $0.activationPolicy == .regular && $0.processIdentifier != ownPID }
                .compactMap { app -> FrontmostAppInfo? in
                    guard let bid = app.bundleIdentifier else { return nil }
                    return FrontmostAppInfo(bundleIdentifier: bid, appName: app.localizedName ?? bid, bundlePath: app.bundleURL?.path)
                }
            let loaded = await Task.detached(priority: .userInitiated) {
                let installed = InstalledApplicationScanner.scanInstalledApplications()
                return InstalledApplicationScanner.merge(running: running, installed: installed)
            }.value
            apps = loaded
            isLoading = false
        }
    }
}

// MARK: - Localized Titles

extension DockEdge {
    var localizedTitle: String {
        switch self {
        case .bottom: return DockPreviewStrings.text(.edgeBottom)
        case .left: return DockPreviewStrings.text(.edgeLeft)
        case .right: return DockPreviewStrings.text(.edgeRight)
        }
    }
}

extension DockPreviewDisplayMode {
    var localizedTitle: String {
        switch self {
        case .cards: return DockPreviewStrings.text(.modeCards)
        case .compactList: return DockPreviewStrings.text(.modeCompactList)
        case .auto: return DockPreviewStrings.text(.modeAuto)
        }
    }
}

extension DockPreviewCardSize {
    var localizedTitle: String {
        switch self {
        case .small: return DockPreviewStrings.text(.sizeSmall)
        case .medium: return DockPreviewStrings.text(.sizeMedium)
        case .large: return DockPreviewStrings.text(.sizeLarge)
        }
    }
}

extension DockIndicatorStyle {
    var localizedTitle: String {
        switch self {
        case .pill: return DockPreviewStrings.text(.indicatorPill)
        case .bar: return DockPreviewStrings.text(.indicatorBar)
        case .dot: return DockPreviewStrings.text(.indicatorDot)
        }
    }
}

extension DockFolderSortBy {
    var localizedTitle: String {
        switch self {
        case .modified: return DockPreviewStrings.text(.sortModified)
        case .name: return DockPreviewStrings.text(.sortName)
        case .size: return DockPreviewStrings.text(.sortSize)
        case .kind: return DockPreviewStrings.text(.sortKind)
        }
    }
}

extension DockScrollAction {
    var localizedTitle: String {
        switch self {
        case .disabled: return DockPreviewStrings.text(.scrollOff)
        case .hideOrShow: return DockPreviewStrings.text(.scrollHideShow)
        case .cycleWindows: return DockPreviewStrings.text(.scrollCycleWindows)
        case .adjustVolume: return DockPreviewStrings.text(.scrollVolume)
        }
    }
}

extension WindowSnapGridPreset {
    var localizedTitle: String {
        switch self {
        case .halvesAndQuarters: return DockPreviewStrings.text(.gridHalvesQuarters)
        case .thirds: return DockPreviewStrings.text(.gridThirds)
        case .fullGrid: return DockPreviewStrings.text(.gridFull)
        }
    }
}

extension WindowSnapModifier {
    var displayTitle: String {
        switch self {
        case .commandOption: return "⌘⌥"
        case .controlOption: return "⌃⌥"
        case .optionShift: return "⌥⇧"
        case .commandShift: return "⌘⇧"
        }
    }
}

extension DockTrafficLightButton {
    var localizedTitle: String {
        switch self {
        case .quit: return DockPreviewStrings.text(.btnQuit)
        case .close: return DockPreviewStrings.text(.btnClose)
        case .minimize: return DockPreviewStrings.text(.btnMinimize)
        case .fullscreen: return DockPreviewStrings.text(.btnFullscreen)
        case .maximize: return DockPreviewStrings.text(.btnMaximize)
        case .hide: return DockPreviewStrings.text(.btnHide)
        case .newWindow: return DockPreviewStrings.text(.btnNewWindow)
        }
    }

    var accentColor: Color {
        switch self {
        case .quit: return Color(red: 0.88, green: 0.22, blue: 0.42)
        case .close: return Color(red: 1.00, green: 0.30, blue: 0.28)
        case .minimize: return Color(red: 1.00, green: 0.80, blue: 0.20)
        case .fullscreen: return Color(red: 0.26, green: 0.84, blue: 0.36)
        case .maximize: return Color(red: 0.22, green: 0.62, blue: 0.96)
        case .hide: return Color(red: 0.62, green: 0.44, blue: 0.95)
        case .newWindow: return Color(red: 0.20, green: 0.78, blue: 0.76)
        }
    }
}

extension DockTrafficLightVisibility {
    var localizedTitle: String {
        switch self {
        case .never: return DockPreviewStrings.text(.tlVisNever)
        case .dimmedOnPreviewHover: return DockPreviewStrings.text(.tlVisDimmedOnHover)
        case .fullOpacityOnPreviewHover: return DockPreviewStrings.text(.tlVisFullOnHover)
        case .alwaysVisible: return DockPreviewStrings.text(.tlVisAlways)
        }
    }
}

extension DockAppHeaderStyle {
    var localizedTitle: String {
        switch self {
        case .hidden: return DockPreviewStrings.text(.headerHidden)
        case .iconAndName: return DockPreviewStrings.text(.headerIconAndName)
        case .embedded: return DockPreviewStrings.text(.headerEmbedded)
        }
    }
}

extension DockControlsPosition {
    var localizedTitle: String {
        switch self {
        case .topLeftControls: return DockPreviewStrings.text(.posTopLeft)
        case .topRightControls: return DockPreviewStrings.text(.posTopRight)
        case .bottomLeftControls: return DockPreviewStrings.text(.posBottomLeft)
        case .bottomRightControls: return DockPreviewStrings.text(.posBottomRight)
        }
    }
}

extension DockWindowTitleVisibility {
    var localizedTitle: String {
        switch self {
        case .hidden: return DockPreviewStrings.text(.titleVisHidden)
        case .onHover: return DockPreviewStrings.text(.titleVisOnHover)
        case .alwaysVisible: return DockPreviewStrings.text(.titleVisAlways)
        }
    }
}

extension DockPreviewBackgroundStyle {
    var localizedTitle: String {
        switch self {
        case .liquidGlass: return DockPreviewStrings.text(.bgLiquidGlass)
        case .frosted: return DockPreviewStrings.text(.bgFrosted)
        case .solid: return DockPreviewStrings.text(.bgSolid)
        }
    }
}

extension DockTitleOverflowStyle {
    var localizedTitle: String {
        switch self {
        case .truncateMiddle: return DockPreviewStrings.text(.overflowMiddle)
        case .truncateTail: return DockPreviewStrings.text(.overflowTail)
        case .truncateHead: return DockPreviewStrings.text(.overflowHead)
        }
    }
}

extension DockWindowSortOrder {
    var localizedTitle: String {
        switch self {
        case .recentlyUsed: return DockPreviewStrings.text(.sortRecentlyUsed)
        case .title: return DockPreviewStrings.text(.sortTitle)
        case .creationOrder: return DockPreviewStrings.text(.sortCreationOrder)
        }
    }
}

extension DockCompactTitleFormat {
    var localizedTitle: String {
        switch self {
        case .appAndTitle: return DockPreviewStrings.text(.formatAppAndTitle)
        case .titleOnly: return DockPreviewStrings.text(.formatTitleOnly)
        }
    }
}
