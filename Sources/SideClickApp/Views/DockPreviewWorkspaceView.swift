import AppKit
import SideClickCore
import SwiftUI

private enum DockPreviewSubtab: String, CaseIterable, Identifiable {
    case previews
    case widgets
    case gesturesSnap
    case filtersAutomation

    var id: String { rawValue }

    var title: String {
        switch self {
        case .previews: return DockPreviewStrings.text(.subtabPreviews)
        case .widgets: return DockPreviewStrings.text(.subtabWidgets)
        case .gesturesSnap: return DockPreviewStrings.text(.subtabGesturesSnap)
        case .filtersAutomation: return DockPreviewStrings.text(.subtabFiltersAutomation)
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
/// Zero `Form {}`, 100% tokenized Light/Dark, 8-language overflow-safe via `ViewThatFits`.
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
    @State private var didCopyExample: Bool = false
    @State private var hasMounted: Bool = false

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
            VStack(alignment: .leading, spacing: 20) {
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

                interactiveStageCard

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
                case .widgets:
                    widgetsSubtab
                case .gesturesSnap:
                    gesturesSnapSubtab
                case .filtersAutomation:
                    filtersAutomationSubtab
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

    // MARK: - Interactive Live Dock Mockup Stage

    private var interactiveStageCard: some View {
        SCSectionCard(tokens: tokens, padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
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

                SCDottedGridStage(tokens: tokens, isHighlighted: dCfg.isEnabled, minHeight: 204) {
                    dockStageLayout
                        .padding(18)
                }
                .animation(
                    hasMounted ? SideClickTokens.Motion.resolve(SideClickTokens.Motion.gentle, reduceMotion: reduceMotion) : nil,
                    value: demoEdge
                )
            }
        }
    }

    @ViewBuilder
    private var dockStageLayout: some View {
        switch demoEdge {
        case .bottom:
            VStack(spacing: 10) {
                Spacer(minLength: 0)
                demoPopoverCard
                mockDockBar(horizontal: true)
            }
        case .left:
            HStack(spacing: 12) {
                mockDockBar(horizontal: false)
                demoPopoverCard
                Spacer(minLength: 0)
            }
        case .right:
            HStack(spacing: 12) {
                Spacer(minLength: 0)
                demoPopoverCard
                mockDockBar(horizontal: false)
            }
        }
    }

    private func mockDockBar(horizontal: Bool) -> some View {
        let icons = ["safari.fill", "folder.fill", "music.note", "calendar", "gearshape.fill"]
        let activeIdx = demoStage == .windows ? 0 : (demoStage == .folder ? 1 : (demoStage == .media ? 2 : 3))

        let container = Group {
            ForEach(Array(icons.enumerated()), id: \.offset) { idx, symbol in
                let isActive = (idx == activeIdx)
                let iconView = Image(systemName: symbol)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(isActive ? tokens.accentText : tokens.textSecondary)
                    .frame(width: 28, height: 28)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(isActive ? tokens.accentSoft : tokens.surfaceControl)
                    )

                if dCfg.activeIndicator.isEnabled && isActive {
                    let indicatorColor = dCfg.activeIndicator.useAccentColor ? tokens.accent : tokens.textPrimary
                    let thick = max(2, CGFloat(dCfg.activeIndicator.thicknessPt))
                    let len = dCfg.activeIndicator.style == .dot
                        ? max(4, min(8, thick + 2))
                        : min(26, CGFloat(dCfg.activeIndicator.lengthPt))

                    if horizontal {
                        VStack(spacing: 3) {
                            iconView
                            Capsule()
                                .fill(indicatorColor)
                                .frame(width: len, height: dCfg.activeIndicator.style == .dot ? len : thick)
                        }
                    } else {
                        HStack(spacing: 3) {
                            if demoEdge == .left {
                                Capsule()
                                    .fill(indicatorColor)
                                    .frame(width: dCfg.activeIndicator.style == .dot ? len : thick, height: len)
                            }
                            iconView
                            if demoEdge == .right {
                                Capsule()
                                    .fill(indicatorColor)
                                    .frame(width: dCfg.activeIndicator.style == .dot ? len : thick, height: len)
                            }
                        }
                    }
                } else {
                    iconView
                }
            }
        }

        return Group {
            if horizontal {
                HStack(spacing: 8) { container }
            } else {
                VStack(spacing: 8) { container }
            }
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(tokens.surfaceCard)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(tokens.borderSubtle, lineWidth: 1)
        }
    }

    @ViewBuilder
    private var demoPopoverCard: some View {
        switch demoStage {
        case .windows:
            HStack(spacing: 8) {
                mockWindowMiniCard(title: "SideClick Docs")
                mockWindowMiniCard(title: "PR #8 — CI Checks")
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous).fill(tokens.surfaceCard))
            .overlay(RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous).stroke(tokens.borderSubtle, lineWidth: 1))
        case .media:
            HStack(spacing: 10) {
                Image(systemName: "music.note")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(tokens.accentText)
                    .frame(width: 34, height: 34)
                    .background(RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm).fill(tokens.accentSoft))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Midnight Drive")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(tokens.textPrimary)
                    Text("Apple Music")
                        .font(.system(size: 10.5))
                        .foregroundStyle(tokens.textSecondary)
                }
                Spacer(minLength: 10)
                Image(systemName: "play.circle.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(tokens.accent)
            }
            .padding(10)
            .frame(width: 240)
            .background(RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous).fill(tokens.surfaceCard))
            .overlay(RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous).stroke(tokens.borderSubtle, lineWidth: 1))
        case .calendar:
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Circle().fill(tokens.accent).frame(width: 6, height: 6)
                    Text("Design Review • 14:00")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(tokens.textPrimary)
                    Spacer()
                    Text(DockPreviewStrings.text(.calendarJoinButton))
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(tokens.accentText)
                }
                HStack {
                    Circle().fill(tokens.statusPositive).frame(width: 6, height: 6)
                    Text("Release Sync • 16:30")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(tokens.textPrimary)
                    Spacer()
                }
            }
            .padding(10)
            .frame(width: 240)
            .background(RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous).fill(tokens.surfaceCard))
            .overlay(RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous).stroke(tokens.borderSubtle, lineWidth: 1))
        case .folder:
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Image(systemName: "doc.fill").font(.system(size: 11)).foregroundStyle(tokens.accentText)
                    Text("ReleaseNotes.md").font(.system(size: 11.5)).foregroundStyle(tokens.textPrimary)
                    Spacer()
                    Text("4 KB").font(.system(size: 10).monospacedDigit()).foregroundStyle(tokens.textSecondary)
                }
                HStack(spacing: 6) {
                    Image(systemName: "photo.fill").font(.system(size: 11)).foregroundStyle(tokens.textSecondary)
                    Text("Screenshot.png").font(.system(size: 11.5)).foregroundStyle(tokens.textPrimary)
                    Spacer()
                    Text("1.2 MB").font(.system(size: 10).monospacedDigit()).foregroundStyle(tokens.textSecondary)
                }
            }
            .padding(10)
            .frame(width: 240)
            .background(RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous).fill(tokens.surfaceCard))
            .overlay(RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous).stroke(tokens.borderSubtle, lineWidth: 1))
        }
    }

    private func mockWindowMiniCard(title: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: SideClickTokens.Radius.xs, style: .continuous)
                    .fill(tokens.surfaceControl)
                    .frame(width: 116, height: 64)
                if dCfg.hover.showTrafficLights {
                    HStack(spacing: 3) {
                        Circle().fill(Color.red.opacity(0.85)).frame(width: 6, height: 6)
                        Circle().fill(Color.yellow.opacity(0.85)).frame(width: 6, height: 6)
                        Circle().fill(Color.green.opacity(0.85)).frame(width: 6, height: 6)
                    }
                    .padding(5)
                }
            }
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(tokens.textPrimary)
                .lineLimit(1)
        }
        .padding(5)
        .background(RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous).fill(tokens.surfaceControl.opacity(0.45)))
    }

    // MARK: - Subtab 1: Previews & Active Indicator

    private var previewsSubtab: some View {
        VStack(alignment: .leading, spacing: 16) {
            SCSectionCard(tokens: tokens, padding: 20) {
                VStack(alignment: .leading, spacing: 12) {
                    SCSectionOverline(title: DockPreviewStrings.text(.hoverSectionTitle), tokens: tokens)

                    SCSettingRow(title: DockPreviewStrings.text(.displayModeLabel), tokens: tokens) {
                        let modeBinding = Binding<DockPreviewDisplayMode>(
                            get: { dCfg.hover.displayMode },
                            set: { v in appState.updateDockPreviewConfig { $0.hover.displayMode = v } }
                        )
                        ViewThatFits(in: .horizontal) {
                            SCSegmentedPillSwitch(
                                options: DockPreviewDisplayMode.allCases,
                                selection: modeBinding,
                                tokens: tokens,
                                titleProvider: { $0.localizedTitle }
                            )
                            Picker("", selection: modeBinding) {
                                ForEach(DockPreviewDisplayMode.allCases) { m in Text(m.localizedTitle).tag(m) }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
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

                    SCSettingRow(title: DockPreviewStrings.text(.cardSizeLabel), tokens: tokens) {
                        let sizeBinding = Binding<DockPreviewCardSize>(
                            get: { dCfg.hover.cardSize },
                            set: { v in appState.updateDockPreviewConfig { $0.hover.cardSize = v } }
                        )
                        ViewThatFits(in: .horizontal) {
                            SCSegmentedPillSwitch(
                                options: DockPreviewCardSize.allCases,
                                selection: sizeBinding,
                                tokens: tokens,
                                titleProvider: { $0.localizedTitle }
                            )
                            Picker("", selection: sizeBinding) {
                                ForEach(DockPreviewCardSize.allCases) { s in Text(s.localizedTitle).tag(s) }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                        }
                    }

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
                    toggleRow(DockPreviewStrings.text(.showTrafficLightsToggle), isOn: Binding(get: { dCfg.hover.showTrafficLights }, set: { v in appState.updateDockPreviewConfig { $0.hover.showTrafficLights = v } }))
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(DockPreviewStrings.text(.showMinimizedToggle), isOn: Binding(get: { dCfg.hover.showMinimizedWindows }, set: { v in appState.updateDockPreviewConfig { $0.hover.showMinimizedWindows = v } }))
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(DockPreviewStrings.text(.showHiddenToggle), isOn: Binding(get: { dCfg.hover.showHiddenWindows }, set: { v in appState.updateDockPreviewConfig { $0.hover.showHiddenWindows = v } }))
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(DockPreviewStrings.text(.middleClickCloseToggle), isOn: Binding(get: { dCfg.hover.middleClickToClose }, set: { v in appState.updateDockPreviewConfig { $0.hover.middleClickToClose = v } }))
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(DockPreviewStrings.text(.hoverPeekToggle), isOn: Binding(get: { dCfg.hover.hoverPeekWindow }, set: { v in appState.updateDockPreviewConfig { $0.hover.hoverPeekWindow = v } }))
                }
            }

            SCSectionCard(tokens: tokens, padding: 20) {
                VStack(alignment: .leading, spacing: 12) {
                    SCSectionOverline(title: DockPreviewStrings.text(.indicatorSectionTitle), tokens: tokens)
                    toggleRow(DockPreviewStrings.text(.indicatorEnableToggle), isOn: Binding(get: { dCfg.activeIndicator.isEnabled }, set: { v in appState.updateDockPreviewConfig { $0.activeIndicator.isEnabled = v } }))
                    if dCfg.activeIndicator.isEnabled {
                        SCHairlineDivider(tokens: tokens)
                        SCSettingRow(title: DockPreviewStrings.text(.indicatorStyleLabel), tokens: tokens) {
                            let styleBinding = Binding<DockIndicatorStyle>(
                                get: { dCfg.activeIndicator.style },
                                set: { v in appState.updateDockPreviewConfig { $0.activeIndicator.style = v } }
                            )
                            ViewThatFits(in: .horizontal) {
                                SCSegmentedPillSwitch(
                                    options: DockIndicatorStyle.allCases,
                                    selection: styleBinding,
                                    tokens: tokens,
                                    titleProvider: { $0.localizedTitle }
                                )
                                Picker("", selection: styleBinding) {
                                    ForEach(DockIndicatorStyle.allCases) { s in Text(s.localizedTitle).tag(s) }
                                }
                                .labelsHidden()
                                .pickerStyle(.menu)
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

    // MARK: - Subtab 2: Widgets (Folder Pop, Media + Lyrics, Calendar)

    private var widgetsSubtab: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Folder Pop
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

            // Media Controls + Opt-In Synced Lyrics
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

            // Calendar Agenda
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

    // MARK: - Subtab 3: Gestures & Snap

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
                            let gridBinding = Binding<WindowSnapGridPreset>(
                                get: { dCfg.windowSnap.gridPreset },
                                set: { v in appState.updateDockPreviewConfig { $0.windowSnap.gridPreset = v } }
                            )
                            ViewThatFits(in: .horizontal) {
                                SCSegmentedPillSwitch(
                                    options: WindowSnapGridPreset.allCases,
                                    selection: gridBinding,
                                    tokens: tokens,
                                    titleProvider: { $0.localizedTitle }
                                )
                                Picker("", selection: gridBinding) {
                                    ForEach(WindowSnapGridPreset.allCases) { p in Text(p.localizedTitle).tag(p) }
                                }
                                .labelsHidden()
                                .pickerStyle(.menu)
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

    // MARK: - Subtab 4: Filters, Automation & Shared Permissions

    private var filtersAutomationSubtab: some View {
        let exampleScript = "osascript -e 'tell application \"SideClick\" to show previews'"

        return VStack(alignment: .leading, spacing: 16) {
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
