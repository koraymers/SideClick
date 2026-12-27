import AppKit
import SideClickCore
import SwiftUI
import UniformTypeIdentifiers

private enum WindowManagerSubtab: String, CaseIterable, Identifiable {
    case shortcuts
    case snapAreas
    case behavior
    case appsAndPresets

    var id: String { rawValue }

    var title: String {
        switch self {
        case .shortcuts: return WindowManagerStrings.text(.subtabShortcuts)
        case .snapAreas: return WindowManagerStrings.text(.subtabSnapAreas)
        case .behavior: return WindowManagerStrings.text(.subtabBehavior)
        case .appsAndPresets: return WindowManagerStrings.text(.subtabAppsAndPresets)
        }
    }
}

/// Studio v2.0 Workspace for SideClick's clean-room Window Manager (`Pencere Yöneticisi`).
struct WindowManagerWorkspaceView: View {
    @EnvironmentObject private var appState: AppState
    @ObservedObject var runtime: WindowManagerRuntime
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var selectedSubtab: WindowManagerSubtab = .shortcuts
    @State private var previewAction: WindowManagerAction = .leftHalf
    @State private var searchText: String = ""
    @State private var expandMore: Bool = false
    @State private var expandExtra: Bool = false
    @State private var showAppPicker: Bool = false
    @State private var customBundleID: String = ""
    @State private var importErrorMessage: String?

    private var tokens: SideClickTokens {
        SideClickTokens.resolve(
            theme: appState.config.theme,
            colorScheme: colorScheme,
            contrast: contrast
        )
    }

    private var wm: WindowManagerConfig {
        appState.config.windowManager
    }

    private var statusPresentation: (title: String, color: Color, textColor: Color) {
        if !appState.permissionStatus.minimumGranted {
            return (WindowManagerStrings.text(.statusSetupNeeded), tokens.statusWarning, tokens.statusWarningText)
        }
        if appState.config.isPaused {
            return (WindowManagerStrings.text(.statusPaused), tokens.textMuted, tokens.textSecondary)
        }
        if wm.isEnabled {
            return (WindowManagerStrings.text(.statusActive), tokens.statusPositive, tokens.statusPositiveText)
        }
        return (WindowManagerStrings.text(.statusOff), tokens.textMuted, tokens.textSecondary)
    }

    var body: some View {
        let status = statusPresentation

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                SCWorkspaceHeader(
                    title: WindowManagerStrings.text(.workspaceTitle),
                    subtitle: WindowManagerStrings.text(.workspaceSubtitle),
                    tokens: tokens
                ) {
                    HStack(spacing: 10) {
                        Button(WindowManagerStrings.text(.simulateFootprint)) {
                            runtime.simulateFootprint()
                        }
                        .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))

                        if !appState.permissionStatus.minimumGranted {
                            Button {
                                SideClickPermissionFlowBridge.shared.requestAccessibility()
                            } label: {
                                SCStatusPill(title: status.title, color: status.color, textColor: status.textColor, tokens: tokens)
                                    .frame(minHeight: 24)
                            }
                            .buttonStyle(.plain)
                        } else {
                            SCStatusPill(title: status.title, color: status.color, textColor: status.textColor, tokens: tokens)
                        }

                        Toggle("", isOn: Binding(
                            get: { wm.isEnabled },
                            set: { on in appState.updateWindowManagerConfig { $0.isEnabled = on } }
                        ))
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .accessibilityLabel(WindowManagerStrings.text(.enableToggle))
                    }
                }

                ViewThatFits(in: .horizontal) {
                    SCSegmentedPillSwitch(
                        options: WindowManagerSubtab.allCases,
                        selection: $selectedSubtab,
                        tokens: tokens,
                        titleProvider: { $0.title }
                    )
                    Picker(WindowManagerStrings.text(.workspaceTitle), selection: $selectedSubtab) {
                        ForEach(WindowManagerSubtab.allCases) { tab in
                            Text(tab.title).tag(tab)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                }

                switch selectedSubtab {
                case .shortcuts:
                    shortcutsSubtab
                case .snapAreas:
                    snapAreasSubtab
                case .behavior:
                    behaviorSubtab
                case .appsAndPresets:
                    appsAndPresetsSubtab
                }
            }
            .padding(.horizontal, 36)
            .padding(.top, 24)
            .padding(.bottom, 28)
            .frame(maxWidth: 920)
            .frame(maxWidth: .infinity)
        }
        .sheet(isPresented: $showAppPicker) {
            ignoredAppPickerSheet
        }
        .alert(
            L10n.text(.appName),
            isPresented: Binding(
                get: { importErrorMessage != nil },
                set: { if !$0 { importErrorMessage = nil } }
            )
        ) {
            Button(L10n.text(.close)) { importErrorMessage = nil }
        } message: {
            Text(importErrorMessage ?? "")
        }
    }

    // MARK: - Subtab 1: Shortcuts & Live Layout Simulator

    private var shortcutsSubtab: some View {
        VStack(alignment: .leading, spacing: 14) {
            SCSectionCard(tokens: tokens) {
                LiveActionPreviewStage(action: previewAction, config: wm, tokens: tokens)
            }

            SCSectionCard(tokens: tokens, padding: 12) {
                HStack(spacing: 8) {
                    Button(WindowManagerStrings.text(.presetStandard)) {
                        appState.updateWindowManagerConfig {
                            $0.shortcuts = WindowManagerConfig.presetShortcuts(for: .standard)
                        }
                    }
                    .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))

                    Button(WindowManagerStrings.text(.presetClassic)) {
                        appState.updateWindowManagerConfig {
                            $0.shortcuts = WindowManagerConfig.presetShortcuts(for: .classic)
                        }
                    }
                    .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))

                    Button(WindowManagerStrings.text(.presetClearAll)) {
                        appState.updateWindowManagerConfig {
                            $0.shortcuts = [:]
                        }
                    }
                    .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))

                    Spacer(minLength: 8)

                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 11))
                            .foregroundStyle(tokens.textMuted)
                        TextField(WindowManagerStrings.text(.searchPlaceholder), text: $searchText)
                            .textFieldStyle(.plain)
                            .font(.system(size: 12))
                            .frame(width: 150)
                        if !searchText.isEmpty {
                            Button { searchText = "" } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 11))
                                    .foregroundStyle(tokens.textMuted)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(tokens.surfaceControl)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .stroke(tokens.borderSubtle, lineWidth: 1)
                    )
                }
            }

            shortcutTierCard(title: WindowManagerStrings.text(.tierStandard), tier: .standard, isExpanded: .constant(true), collapsible: false)
            shortcutTierCard(title: WindowManagerStrings.text(.tierMore), tier: .more, isExpanded: $expandMore, collapsible: true)
            shortcutTierCard(title: WindowManagerStrings.text(.tierExtra), tier: .extra, isExpanded: $expandExtra, collapsible: true)
        }
    }

    private func shortcutTierCard(
        title: String,
        tier: WindowManagerActionTier,
        isExpanded: Binding<Bool>,
        collapsible: Bool
    ) -> some View {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let groups = WindowManagerAction.groups(in: tier)
        let matchingActions = groups.flatMap { WindowManagerAction.actions(in: $0) }.filter { action in
            query.isEmpty || WindowManagerStrings.actionTitle(action).lowercased().contains(query)
        }
        let open = !query.isEmpty || !collapsible || isExpanded.wrappedValue

        return Group {
            if !matchingActions.isEmpty {
                SCSectionCard(tokens: tokens) {
                    if collapsible {
                        Button {
                            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.16)) {
                                isExpanded.wrappedValue.toggle()
                            }
                        } label: {
                            HStack {
                                Text(title)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(tokens.textPrimary)
                                Text("\(matchingActions.count)")
                                    .font(.system(size: 11, weight: .medium).monospacedDigit())
                                    .foregroundStyle(tokens.textMuted)
                                Spacer()
                                Image(systemName: open ? "chevron.down" : "chevron.right")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(tokens.textMuted)
                            }
                            .contentShape(SwiftUI.Rectangle())
                        }
                        .buttonStyle(.plain)
                    } else {
                        Text(title)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(tokens.textPrimary)
                    }

                    if open {
                        VStack(spacing: 6) {
                            ForEach(matchingActions) { action in
                                shortcutRow(for: action)
                            }
                        }
                        .padding(.top, 4)
                    }
                }
            }
        }
    }

    private func shortcutRow(for action: WindowManagerAction) -> some View {
        let isFocused = (previewAction == action)
        return HStack(spacing: 10) {
            Button {
                previewAction = action
            } label: {
                HStack(spacing: 10) {
                    WindowActionMiniGlyph(action: action, accent: isFocused ? tokens.accent : tokens.textSecondary)
                    Text(WindowManagerStrings.actionTitle(action))
                        .font(.system(size: 13, weight: isFocused ? .semibold : .regular))
                        .foregroundStyle(tokens.textPrimary)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                }
                .contentShape(SwiftUI.Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { hovering in
                if hovering { previewAction = action }
            }

            ShortcutRecorderView(
                keyCombo: Binding(
                    get: { wm.shortcuts[action] },
                    set: { newCombo in
                        appState.updateWindowManagerConfig { cfg in
                            if let newCombo {
                                cfg.shortcuts[action] = newCombo
                            } else {
                                cfg.shortcuts.removeValue(forKey: action)
                            }
                        }
                    }
                )
            )
            .frame(width: 270)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isFocused ? tokens.accentSoft : Color.clear)
        )
    }

    // MARK: - Subtab 2: Snap Areas & Interactive Drag Simulator

    private var snapAreasSubtab: some View {
        VStack(alignment: .leading, spacing: 14) {
            SCSectionCard(tokens: tokens) {
                InteractiveDragSnapSimulator(config: wm, tokens: tokens)
            }

            SCSectionCard(tokens: tokens) {
                VStack(alignment: .leading, spacing: 10) {
                    Toggle(WindowManagerStrings.text(.snapByDragging), isOn: boolBinding(\.dragSnapEnabled))
                    Toggle(WindowManagerStrings.text(.unsnapRestore), isOn: boolBinding(\.unsnapRestore))
                    Toggle(WindowManagerStrings.text(.unsnapRestoreSizeChange), isOn: boolBinding(\.unsnapRestoreFromSizeChange))
                        .disabled(!wm.unsnapRestore)
                    Toggle(WindowManagerStrings.text(.snapBeforeEdges), isOn: boolBinding(\.snapBeforeReachingEdges))
                    Toggle(WindowManagerStrings.text(.hapticFeedback), isOn: boolBinding(\.hapticFeedbackOnSnap))
                    Toggle(WindowManagerStrings.text(.animateFootprint), isOn: boolBinding(\.animateFootprint))
                    Toggle(WindowManagerStrings.text(.preventMissionControlDrag), isOn: boolBinding(\.preventMissionControlDrag))

                    Divider()

                    HStack {
                        Text(WindowManagerStrings.text(.footprintStyle))
                        Spacer()
                        Picker("", selection: Binding(
                            get: { wm.footprintStyle },
                            set: { v in appState.updateWindowManagerConfig { $0.footprintStyle = v } }
                        )) {
                            Text(WindowManagerStrings.text(.styleLiquidGlass)).tag(WindowFootprintStyle.liquidGlass)
                            Text(WindowManagerStrings.text(.styleFrosted)).tag(WindowFootprintStyle.frosted)
                            Text(WindowManagerStrings.text(.styleSolid)).tag(WindowFootprintStyle.solid)
                        }
                        .labelsHidden()
                        .frame(width: 170)
                    }

                    HStack {
                        Text(WindowManagerStrings.text(.footprintAppearance))
                        Spacer()
                        Picker("", selection: Binding(
                            get: { wm.footprintAppearance },
                            set: { v in appState.updateWindowManagerConfig { $0.footprintAppearance = v } }
                        )) {
                            Text(WindowManagerStrings.text(.appearanceSystem)).tag(WindowFootprintAppearance.system)
                            Text(WindowManagerStrings.text(.appearanceLight)).tag(WindowFootprintAppearance.light)
                            Text(WindowManagerStrings.text(.appearanceDark)).tag(WindowFootprintAppearance.dark)
                        }
                        .labelsHidden()
                        .frame(width: 170)
                    }

                    sliderRow(
                        label: WindowManagerStrings.text(.footprintOpacity),
                        value: Binding(
                            get: { wm.footprintOpacity },
                            set: { v in appState.updateWindowManagerConfig { $0.footprintOpacity = v } }
                        ),
                        range: 0.05...0.90,
                        formatted: "\(Int(wm.footprintOpacity * 100))%"
                    )

                    sliderRow(
                        label: WindowManagerStrings.text(.footprintBorder),
                        value: Binding(
                            get: { wm.footprintBorderWidth },
                            set: { v in appState.updateWindowManagerConfig { $0.footprintBorderWidth = v } }
                        ),
                        range: 0...6,
                        formatted: String(format: "%.1f pt", wm.footprintBorderWidth)
                    )
                }
            }

            SCSectionCard(tokens: tokens) {
                Text(WindowManagerStrings.text(.landscapeSnapAreas))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(tokens.textPrimary)
                snapZoneGrid(orientation: .landscape)
            }

            SCSectionCard(tokens: tokens) {
                Text(WindowManagerStrings.text(.portraitSnapAreas))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(tokens.textPrimary)
                snapZoneGrid(orientation: .portrait)
            }
        }
    }

    private func snapZoneGrid(orientation: SnapDisplayOrientation) -> some View {
        Grid(alignment: .center, horizontalSpacing: 12, verticalSpacing: 12) {
            GridRow {
                snapPicker(orientation: orientation, dir: .topLeft)
                snapPicker(orientation: orientation, dir: .top)
                snapPicker(orientation: orientation, dir: .topRight)
            }
            GridRow {
                snapPicker(orientation: orientation, dir: .left)
                MacDesktopMiniGraphic(isPortrait: orientation == .portrait, tokens: tokens)
                snapPicker(orientation: orientation, dir: .right)
            }
            GridRow {
                snapPicker(orientation: orientation, dir: .bottomLeft)
                snapPicker(orientation: orientation, dir: .bottom)
                snapPicker(orientation: orientation, dir: .bottomRight)
            }
        }
    }

    private func snapPicker(orientation: SnapDisplayOrientation, dir: SnapEdgeDirection) -> some View {
        let current = orientation == .landscape
            ? (wm.landscapeSnapAreas[dir] ?? .none)
            : (wm.portraitSnapAreas[dir] ?? .none)

        let compounds = CompoundSnapKind.allCases.filter {
            $0.compatibleOrientations.contains(orientation) && $0.compatibleDirections.contains(dir)
        }
        let actions = WindowManagerAction.allCases.filter(\.isDragSnappable)

        return Picker("", selection: Binding<SnapZoneAssignment>(
            get: { current },
            set: { newValue in
                appState.updateWindowManagerConfig { cfg in
                    if orientation == .landscape {
                        cfg.landscapeSnapAreas[dir] = newValue
                    } else {
                        cfg.portraitSnapAreas[dir] = newValue
                    }
                }
            }
        )) {
            Text(WindowManagerStrings.text(.snapAreaNone)).tag(SnapZoneAssignment.none)
            if !compounds.isEmpty {
                Divider()
                ForEach(compounds) { kind in
                    Text(WindowManagerStrings.compoundTitle(kind)).tag(SnapZoneAssignment.compound(kind))
                }
            }
            Divider()
            ForEach(actions) { act in
                Text(WindowManagerStrings.actionTitle(act)).tag(SnapZoneAssignment.action(act))
            }
        }
        .labelsHidden()
        .frame(maxWidth: .infinity)
    }

    // MARK: - Subtab 3: Behavior

    private var behaviorSubtab: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Repeated commands & Cycle sizes
            SCSectionCard(tokens: tokens) {
                Text(WindowManagerStrings.text(.repeatedCommandsTitle))
                    .font(.system(size: 14, weight: .semibold))
                Picker("", selection: Binding(
                    get: { wm.repeatMode },
                    set: { m in appState.updateWindowManagerConfig { $0.repeatMode = m } }
                )) {
                    Text(WindowManagerStrings.text(.repeatResize)).tag(WindowRepeatMode.resize)
                    Text(WindowManagerStrings.text(.repeatAcrossMonitor)).tag(WindowRepeatMode.acrossMonitor)
                    Text(WindowManagerStrings.text(.repeatAcrossAndResize)).tag(WindowRepeatMode.acrossAndResize)
                    Text(WindowManagerStrings.text(.repeatNone)).tag(WindowRepeatMode.none)
                }
                .labelsHidden()

                if wm.repeatMode.resizes {
                    HStack(spacing: 8) {
                        ForEach(WindowCycleFraction.ordered) { frac in
                            let on = wm.cycleFractions.contains(frac)
                            Button {
                                appState.updateWindowManagerConfig { cfg in
                                    if on {
                                        if cfg.cycleFractions.count > 1 {
                                            cfg.cycleFractions.removeAll { $0 == frac }
                                        }
                                    } else {
                                        cfg.cycleFractions.append(frac)
                                    }
                                }
                            } label: {
                                Text(frac.shortLabel)
                                    .font(.system(size: 11, weight: .semibold).monospacedDigit())
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(
                                        Capsule().fill(on ? tokens.accent : tokens.surfaceControl)
                                    )
                                    .foregroundStyle(on ? tokens.onAccent : tokens.textPrimary)
                            }
                            .buttonStyle(.plain)
                        }
                        Spacer()
                    }

                    HStack {
                        Text(WindowManagerStrings.text(.cornerCycleExpand))
                        Spacer()
                        Picker("", selection: Binding(
                            get: { wm.cornerCycleExpansion },
                            set: { v in appState.updateWindowManagerConfig { $0.cornerCycleExpansion = v } }
                        )) {
                            Text(WindowManagerStrings.text(.expandHorizontal)).tag(CornerCycleExpansion.horizontal)
                            Text(WindowManagerStrings.text(.expandVertical)).tag(CornerCycleExpansion.vertical)
                            Text(WindowManagerStrings.text(.expandOrientation)).tag(CornerCycleExpansion.displayOrientation)
                        }
                        .labelsHidden()
                        .frame(width: 200)
                    }

                    Toggle(WindowManagerStrings.text(.cooperativeCornerResize), isOn: boolBinding(\.cooperativeCornerResize))
                }
            }

            // Gaps & Side Split Ratios
            SCSectionCard(tokens: tokens) {
                Text(WindowManagerStrings.text(.windowGapsTitle))
                    .font(.system(size: 14, weight: .semibold))
                sliderRow(
                    label: WindowManagerStrings.text(.windowGapsTitle),
                    value: Binding(
                        get: { wm.gapSizePx },
                        set: { v in appState.updateWindowManagerConfig { $0.gapSizePx = v.rounded() } }
                    ),
                    range: 0...100,
                    formatted: "\(Int(wm.gapSizePx)) px"
                )
                if wm.gapSizePx > 0 {
                    Toggle(WindowManagerStrings.text(.skipTopGap), isOn: boolBinding(\.skipTopGap))
                }

                Divider()

                Text(WindowManagerStrings.text(.sideSplitRatioTitle))
                    .font(.system(size: 14, weight: .semibold))
                sliderRow(
                    label: WindowManagerStrings.text(.horizontalSplit),
                    value: Binding(
                        get: { Double(wm.horizontalSplitRatioPercent) },
                        set: { v in appState.updateWindowManagerConfig { $0.horizontalSplitRatioPercent = Int(v.rounded()) } }
                    ),
                    range: 15...85,
                    formatted: "\(wm.horizontalSplitRatioPercent)%"
                )
                sliderRow(
                    label: WindowManagerStrings.text(.verticalSplit),
                    value: Binding(
                        get: { Double(wm.verticalSplitRatioPercent) },
                        set: { v in appState.updateWindowManagerConfig { $0.verticalSplitRatioPercent = Int(v.rounded()) } }
                    ),
                    range: 15...85,
                    formatted: "\(wm.verticalSplitRatioPercent)%"
                )
            }

            // Maximize & Title Bar / Across Displays
            SCSectionCard(tokens: tokens) {
                Text(WindowManagerStrings.text(.maximizeSettingsTitle))
                    .font(.system(size: 14, weight: .semibold))
                Toggle(WindowManagerStrings.text(.doubleClickTitleBar), isOn: boolBinding(\.doubleClickTitleBar))
                Toggle(WindowManagerStrings.text(.repeatedMaximizeRestores), isOn: boolBinding(\.repeatedMaximizeRestores))
                Toggle(WindowManagerStrings.text(.greenButtonMaximizes), isOn: boolBinding(\.greenButtonMaximizes))

                Divider()

                Text(WindowManagerStrings.text(.acrossDisplaysTitle))
                    .font(.system(size: 14, weight: .semibold))
                Toggle(WindowManagerStrings.text(.useCursorScreen), isOn: boolBinding(\.useCursorScreenDetection))
                Toggle(WindowManagerStrings.text(.moveCursorAcrossDisplays), isOn: boolBinding(\.moveCursorAcrossDisplays))
                Toggle(WindowManagerStrings.text(.preserveMaximizeAcrossDisplays), isOn: boolBinding(\.preserveMaximizeAcrossDisplays))
                Toggle(WindowManagerStrings.text(.centerAcrossDisplays), isOn: boolBinding(\.centerAcrossDisplays))
            }

            // Stacked Windows & Stack Badge
            SCSectionCard(tokens: tokens) {
                Text(WindowManagerStrings.text(.stackedWindowsTitle))
                    .font(.system(size: 14, weight: .semibold))
                Toggle(WindowManagerStrings.text(.cyclingOverlapOffset), isOn: boolBinding(\.cyclingOverlapOffset))
                Toggle(WindowManagerStrings.text(.stackSameSizeOnly), isOn: boolBinding(\.stackSameSizeOnly))
                Toggle(WindowManagerStrings.text(.stackBadgeEnabled), isOn: boolBinding(\.stackBadgeEnabled))
                HStack {
                    Text(WindowManagerStrings.text(.stackBadgeToggleShortcut))
                    Spacer()
                    ShortcutRecorderView(keyCombo: Binding(
                        get: { wm.stackBadgeToggleShortcut },
                        set: { v in appState.updateWindowManagerConfig { $0.stackBadgeToggleShortcut = v } }
                    ))
                    .frame(width: 260)
                }
            }

            // Todo Mode
            SCSectionCard(tokens: tokens) {
                HStack {
                    Text(WindowManagerStrings.text(.todoModeTitle))
                        .font(.system(size: 14, weight: .semibold))
                    Spacer()
                    Toggle("", isOn: boolBinding(\.todoModeEnabled))
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .accessibilityLabel(WindowManagerStrings.text(.todoEnabled))
                }
                if wm.todoModeEnabled {
                    HStack {
                        Text(WindowManagerStrings.text(.todoAppLabel))
                        Spacer()
                        Text(wm.todoAppName ?? "—")
                            .foregroundStyle(tokens.textSecondary)
                        Button(WindowManagerStrings.text(.todoUseFrontmost)) {
                            let front = appState.frontmostApp
                            if let bid = front.bundleIdentifier, !bid.isEmpty, bid != Bundle.main.bundleIdentifier {
                                appState.updateWindowManagerConfig {
                                    $0.todoAppBundleID = bid
                                    $0.todoAppName = front.appName
                                }
                            }
                        }
                        .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
                    }

                    HStack {
                        Text(WindowManagerStrings.text(.todoWidthLabel))
                        Spacer()
                        Slider(
                            value: Binding(
                                get: { wm.todoWidth },
                                set: { v in appState.updateWindowManagerConfig { $0.todoWidth = v.rounded() } }
                            ),
                            in: wm.todoWidthUnit == .percent ? 12...50 : 180...800
                        )
                        .frame(width: 180)
                        Text("\(Int(wm.todoWidth)) \(wm.todoWidthUnit == .percent ? "%" : "px")")
                            .font(.system(size: 12).monospacedDigit())
                            .frame(width: 56, alignment: .trailing)
                        Picker("", selection: Binding(
                            get: { wm.todoWidthUnit },
                            set: { u in
                                appState.updateWindowManagerConfig {
                                    $0.todoWidthUnit = u
                                    $0.todoWidth = u == .percent ? 25 : 400
                                }
                            }
                        )) {
                            Text("px").tag(TodoWidthUnit.pixels)
                            Text("%").tag(TodoWidthUnit.percent)
                        }
                        .labelsHidden()
                        .frame(width: 64)
                    }

                    HStack {
                        Text(WindowManagerStrings.text(.todoSideLabel))
                        Spacer()
                        Picker("", selection: Binding(
                            get: { wm.todoSide },
                            set: { s in appState.updateWindowManagerConfig { $0.todoSide = s } }
                        )) {
                            Text(WindowManagerStrings.text(.todoSideLeft)).tag(TodoSide.left)
                            Text(WindowManagerStrings.text(.todoSideRight)).tag(TodoSide.right)
                        }
                        .labelsHidden()
                        .frame(width: 140)
                    }

                    HStack {
                        Text(WindowManagerStrings.text(.todoToggleShortcut))
                        Spacer()
                        ShortcutRecorderView(keyCombo: Binding(
                            get: { wm.todoToggleShortcut },
                            set: { v in appState.updateWindowManagerConfig { $0.todoToggleShortcut = v } }
                        ))
                        .frame(width: 260)
                    }

                    HStack {
                        Text(WindowManagerStrings.text(.todoReflowShortcut))
                        Spacer()
                        ShortcutRecorderView(keyCombo: Binding(
                            get: { wm.todoReflowShortcut },
                            set: { v in appState.updateWindowManagerConfig { $0.todoReflowShortcut = v } }
                        ))
                        .frame(width: 260)
                    }
                }
            }

            // Layout Helper
            SCSectionCard(tokens: tokens) {
                HStack {
                    Text(WindowManagerStrings.text(.layoutHelperTitle))
                        .font(.system(size: 14, weight: .semibold))
                    Spacer()
                    Toggle("", isOn: boolBinding(\.layoutHelperEnabled))
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .accessibilityLabel(WindowManagerStrings.text(.layoutHelperEnabled))
                }
                if WindowAXBridge.isStageManagerEnabled() {
                    Text(WindowManagerStrings.text(.layoutHelperStageManagerWarning))
                        .font(.system(size: 11))
                        .foregroundStyle(tokens.statusWarningText)
                }
                Toggle(WindowManagerStrings.text(.layoutHelperKeyboard), isOn: boolBinding(\.layoutHelperForKeyboard))
                    .disabled(!wm.layoutHelperEnabled)
                Toggle(WindowManagerStrings.text(.layoutHelperDenseGrids), isOn: boolBinding(\.layoutHelperDenseGrids))
                    .disabled(!wm.layoutHelperEnabled)
                LayoutHelperAnimatedDiagram(tokens: tokens)
                if !CmdTabScreenRecordingPermission.hasLiveGrant() {
                    HStack {
                        Text(WindowManagerStrings.text(.layoutHelperThumbnailsHint))
                            .font(.system(size: 11))
                            .foregroundStyle(tokens.textSecondary)
                        Spacer()
                        Button(WindowManagerStrings.text(.layoutHelperEnableThumbnails)) {
                            SideClickPermissionFlowBridge.shared.requestScreenRecording()
                        }
                        .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
                    }
                }
            }

            // Stage Manager & Extras
            SCSectionCard(tokens: tokens) {
                Text(WindowManagerStrings.text(.stageManagerTitle))
                    .font(.system(size: 14, weight: .semibold))
                sliderRow(
                    label: WindowManagerStrings.text(.stageManagerReserve),
                    value: Binding(
                        get: { wm.stageManagerReservePx },
                        set: { v in appState.updateWindowManagerConfig { $0.stageManagerReservePx = v.rounded() } }
                    ),
                    range: 0...400,
                    formatted: "\(Int(wm.stageManagerReservePx)) px"
                )

                Divider()

                Text(WindowManagerStrings.text(.extrasTitle))
                    .font(.system(size: 14, weight: .semibold))
                Toggle(WindowManagerStrings.text(.animateWindows), isOn: boolBinding(\.animateWindows))
                Toggle(WindowManagerStrings.text(.halvesPreserveOtherAxis), isOn: boolBinding(\.halvesPreserveOtherAxisSize))
                Toggle(WindowManagerStrings.text(.fitBesideSnapped), isOn: boolBinding(\.fitBesideSnappedWindows))
                Toggle(WindowManagerStrings.text(.showMinSizeWarning), isOn: boolBinding(\.showMinimumSizeWarning))
                Toggle(WindowManagerStrings.text(.showExtraInMenu), isOn: boolBinding(\.showExtraInMenu))
                Toggle(WindowManagerStrings.text(.mouseUnderCursor), isOn: boolBinding(\.mouseShortcutsUseWindowUnderCursor))
                Toggle(WindowManagerStrings.text(.combinedDisplayMode), isOn: boolBinding(\.combinedDisplayMode))

                Stepper(
                    "\(WindowManagerStrings.text(.widthStepLabel)): \(wm.widthStepPx) px",
                    value: Binding(
                        get: { wm.widthStepPx },
                        set: { v in appState.updateWindowManagerConfig { $0.widthStepPx = v } }
                    ),
                    in: 5...300,
                    step: 5
                )
                Stepper(
                    "\(WindowManagerStrings.text(.gridRowsLabel)): \(wm.tileGridRows)",
                    value: Binding(
                        get: { wm.tileGridRows },
                        set: { v in appState.updateWindowManagerConfig { $0.tileGridRows = v } }
                    ),
                    in: 1...8
                )
                Stepper(
                    "\(WindowManagerStrings.text(.gridColumnsLabel)): \(wm.tileGridColumns)",
                    value: Binding(
                        get: { wm.tileGridColumns },
                        set: { v in appState.updateWindowManagerConfig { $0.tileGridColumns = v } }
                    ),
                    in: 1...8
                )
                sliderRow(
                    label: WindowManagerStrings.text(.almostMaximizeSize),
                    value: Binding(
                        get: { Double(wm.almostMaximizeWidthPercent) },
                        set: { v in
                            appState.updateWindowManagerConfig {
                                $0.almostMaximizeWidthPercent = Int(v.rounded())
                                $0.almostMaximizeHeightPercent = Int(v.rounded())
                            }
                        }
                    ),
                    range: 50...99,
                    formatted: "\(wm.almostMaximizeWidthPercent)%"
                )
            }
        }
    }

    // MARK: - Subtab 4: Apps & Presets

    private var appsAndPresetsSubtab: some View {
        VStack(alignment: .leading, spacing: 14) {
            SCSectionCard(tokens: tokens) {
                HStack {
                    Text(WindowManagerStrings.text(.ignoredAppsTitle))
                        .font(.system(size: 14, weight: .semibold))
                    Spacer()
                    Button(WindowManagerStrings.text(.addIgnoredApp)) {
                        showAppPicker = true
                    }
                    .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
                }

                Toggle(WindowManagerStrings.text(.ignoreDragSnapToo), isOn: boolBinding(\.ignoreDragSnapForIgnoredApps))

                if wm.ignoredAppBundleIDs.isEmpty {
                    Text(WindowManagerStrings.text(.ignoredAppsEmpty))
                        .font(.system(size: 12))
                        .foregroundStyle(tokens.textMuted)
                } else {
                    VStack(spacing: 6) {
                        ForEach(wm.ignoredAppBundleIDs, id: \.self) { bid in
                            HStack {
                                Text(bid)
                                    .font(.system(size: 12, design: .monospaced))
                                    .foregroundStyle(tokens.textPrimary)
                                Spacer()
                                Button {
                                    appState.toggleWindowManagerIgnoredApp(bundleID: bid)
                                } label: {
                                    Image(systemName: "trash")
                                        .foregroundStyle(tokens.statusDangerText)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(L10n.text(.delete))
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

            SCSectionCard(tokens: tokens) {
                Text(WindowManagerStrings.text(.importExportTitle))
                    .font(.system(size: 14, weight: .semibold))

                Toggle(WindowManagerStrings.text(.allowAnyShortcut), isOn: boolBinding(\.allowAnyShortcut))

                HStack(spacing: 10) {
                    Button(WindowManagerStrings.text(.importButton)) {
                        importWindowManagerConfig()
                    }
                    .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))

                    Button(WindowManagerStrings.text(.exportButton)) {
                        exportWindowManagerConfig()
                    }
                    .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))

                    Spacer()

                    Button(WindowManagerStrings.text(.restoreDefaultsButton)) {
                        appState.resetWindowManagerToDefaults()
                    }
                    .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
                }
            }

            SCSectionCard(tokens: tokens, padding: 12) {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "info.circle.fill")
                        .foregroundStyle(tokens.accent)
                    Text(WindowManagerStrings.text(.previewCoordinationNote))
                        .font(.system(size: 12))
                        .foregroundStyle(tokens.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    // MARK: - Helpers

    private var ignoredAppPickerSheet: some View {
        let running = NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && $0.bundleIdentifier != nil && $0.bundleIdentifier != Bundle.main.bundleIdentifier }
            .sorted { ($0.localizedName ?? "") < ($1.localizedName ?? "") }

        return VStack(alignment: .leading, spacing: 12) {
            Text(WindowManagerStrings.text(.addIgnoredApp))
                .font(.system(size: 16, weight: .semibold))

            HStack {
                TextField("com.example.app", text: $customBundleID)
                    .textFieldStyle(.roundedBorder)
                Button(L10n.text(.add)) {
                    let clean = customBundleID.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !clean.isEmpty {
                        appState.toggleWindowManagerIgnoredApp(bundleID: clean)
                        customBundleID = ""
                        showAppPicker = false
                    }
                }
                .buttonStyle(SCPrimaryButtonStyle(tokens: tokens))
            }

            Divider()

            ScrollView {
                VStack(spacing: 4) {
                    ForEach(running, id: \.processIdentifier) { app in
                        if let bid = app.bundleIdentifier {
                            Button {
                                if !wm.ignoredAppBundleIDs.contains(bid) {
                                    appState.toggleWindowManagerIgnoredApp(bundleID: bid)
                                }
                                showAppPicker = false
                            } label: {
                                HStack(spacing: 8) {
                                    if let icon = app.icon {
                                        Image(nsImage: icon).resizable().scaledToFit().frame(width: 18, height: 18)
                                    }
                                    Text(app.localizedName ?? bid)
                                        .foregroundStyle(tokens.textPrimary)
                                    Spacer()
                                    Text(bid)
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundStyle(tokens.textMuted)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 6)
                                .contentShape(SwiftUI.Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .frame(height: 220)

            HStack {
                Spacer()
                Button(L10n.text(.close)) { showAppPicker = false }
                    .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
            }
        }
        .padding(18)
        .frame(width: 440)
    }

    private func boolBinding(_ keyPath: WritableKeyPath<WindowManagerConfig, Bool>) -> Binding<Bool> {
        Binding(
            get: { wm[keyPath: keyPath] },
            set: { val in appState.updateWindowManagerConfig { $0[keyPath: keyPath] = val } }
        )
    }

    private func sliderRow(label: String, value: Binding<Double>, range: ClosedRange<Double>, formatted: String) -> some View {
        HStack(spacing: 12) {
            Text(label)
                .font(.system(size: 13))
            Spacer()
            Slider(value: value, in: range)
                .frame(width: 180)
            Text(formatted)
                .font(.system(size: 12).monospacedDigit())
                .foregroundStyle(tokens.textSecondary)
                .frame(width: 60, alignment: .trailing)
        }
    }

    private func exportWindowManagerConfig() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "sideclick-window-manager.json"
        if panel.runModal() == .OK, let url = panel.url {
            do {
                let encoder = JSONEncoder()
                encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
                let data = try encoder.encode(WindowManagerConfigSanitizer.sanitize(wm))
                try data.write(to: url, options: [.atomic])
            } catch {
                importErrorMessage = error.localizedDescription
            }
        }
    }

    private func importWindowManagerConfig() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            do {
                let data = try ConfigStore(fileURL: url).readBoundedData(from: url)
                var decoded = try JSONDecoder().decode(WindowManagerConfig.self, from: data)
                WindowManagerConfigSanitizer.resetUntrustedConsentFlags(&decoded)
                let clean = WindowManagerConfigSanitizer.sanitize(decoded)
                appState.updateWindowManagerConfig { $0 = clean }
            } catch {
                importErrorMessage = error.localizedDescription
            }
        }
    }
}
