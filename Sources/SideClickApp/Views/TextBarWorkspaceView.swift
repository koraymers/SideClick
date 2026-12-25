import SideClickCore
import SwiftUI

/// Responsive 2-column Studio v2.0 workspace for SideClick Text Bar (`Faz 1–5`).
/// Breakpoints reconciled by UI Design System Architect & UI Auditor:
/// - `w >= 800`: Main + `280pt` Inspector
/// - `740 <= w < 800`: Main + `272pt` Inspector
/// - `w < 740`: Single-column vertical stack
struct TextBarWorkspaceView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast

    @State private var expandedGroupIDs: Set<UUID> = []
    @State private var showCustomActionSheet: Bool = false
    @State private var editingCustomAction: TextBarCustomAction? = nil
    @State private var showAIProvidersSheet: Bool = false
    @State private var showAdvancedOffset: Bool = false
    @State private var showResetConfirm: Bool = false
    @State private var newGroupName: String = ""
    @State private var showAddGroupAlert: Bool = false

    private var tokens: SideClickTokens {
        SideClickTokens.resolve(
            theme: appState.config.theme,
            colorScheme: colorScheme,
            contrast: colorSchemeContrast
        )
    }

    private var statusPresentation: (title: String, color: Color, textColor: Color) {
        if !appState.permissionStatus.minimumGranted {
            return (TextBarStrings.text(.statusSetupNeeded), tokens.statusWarning, tokens.statusWarningText)
        }
        if appState.config.isPaused {
            return (TextBarStrings.text(.statusPaused), tokens.textMuted, tokens.textSecondary)
        }
        if appState.config.textBar.isEnabled {
            return (TextBarStrings.text(.statusActive), tokens.statusPositive, tokens.statusPositiveText)
        }
        return (TextBarStrings.text(.statusOff), tokens.textMuted, tokens.textSecondary)
    }

    var body: some View {
        let status = statusPresentation

        GeometryReader { geo in
            let w = geo.size.width
            let useSideBySide = (w >= 740)
            let inspectorWidth: CGFloat = (w >= 800) ? 280 : 272

            VStack(spacing: 0) {
                SCWorkspaceHeader(
                    title: TextBarStrings.text(.workspaceTitle),
                    subtitle: TextBarStrings.text(.workspaceSubtitle),
                    tokens: tokens
                ) {
                    HStack(spacing: 10) {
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
                            }
                            .buttonStyle(.plain)
                            .help(L10n.text(.mappingsOpenPermissions))
                            .accessibilityLabel(status.title)
                            .accessibilityHint(L10n.text(.mappingsOpenPermissions))
                        } else {
                            SCStatusPill(
                                title: status.title,
                                color: status.color,
                                textColor: status.textColor,
                                tokens: tokens
                            )
                        }
                        Toggle("", isOn: textBarBinding.isEnabled)
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .controlSize(.small)
                            .accessibilityLabel(TextBarStrings.text(.enableTextBar))
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 20)
                .padding(.bottom, 14)

                Rectangle().fill(tokens.borderSubtle).frame(height: 1)

                if useSideBySide {
                    HStack(spacing: 0) {
                        ScrollView {
                            mainColumnContent
                                .padding(20)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                        Rectangle().fill(tokens.borderSubtle).frame(width: 1)

                        ScrollView {
                            inspectorContent
                                .padding(16)
                        }
                        .frame(width: inspectorWidth)
                        .background(tokens.surfaceRail.opacity(0.65))
                    }
                } else {
                    ScrollView {
                        VStack(spacing: 16) {
                            mainColumnContent
                            inspectorContent
                        }
                        .padding(20)
                    }
                }
            }
        }
        .sheet(isPresented: $showCustomActionSheet) {
            TextBarCustomActionSheet(
                config: textBarBinding,
                tokens: tokens,
                existingAction: editingCustomAction,
                onDismiss: {
                    showCustomActionSheet = false
                    editingCustomAction = nil
                }
            )
        }
        .sheet(isPresented: $showAIProvidersSheet) {
            TextBarAIProvidersSheet(
                config: textBarBinding,
                tokens: tokens,
                onDismiss: { showAIProvidersSheet = false }
            )
        }
        .alert(TextBarStrings.text(.addNewGroup), isPresented: $showAddGroupAlert) {
            TextField(TextBarStrings.text(.addNewGroup), text: $newGroupName)
            Button(TextBarStrings.text(.cancelAction), role: .cancel) { newGroupName = "" }
            Button(TextBarStrings.text(.saveActionButton)) {
                let clean = newGroupName.trimmingCharacters(in: .whitespacesAndNewlines)
                if !clean.isEmpty {
                    let group = TextBarGroup(name: clean, icon: "folder")
                    appState.updateTextBarConfig { cfg in
                        cfg.groups.append(group)
                        cfg.order.insert(.group(id: group.id), at: 0)
                    }
                }
                newGroupName = ""
            }
        }
        .confirmationDialog(
            TextBarStrings.text(.resetConfirmTitle),
            isPresented: $showResetConfirm,
            titleVisibility: .visible
        ) {
            Button(TextBarStrings.text(.resetConfirmAction), role: .destructive) {
                appState.updateTextBarConfig { cfg in
                    let keepEnabled = cfg.isEnabled
                    let keepProviders = cfg.aiProviders
                    let keepDefaultProvider = cfg.defaultAIProviderID
                    cfg = TextBarConfig(
                        isEnabled: keepEnabled,
                        aiProviders: keepProviders,
                        defaultAIProviderID: keepDefaultProvider
                    )
                }
            }
            Button(TextBarStrings.text(.cancelAction), role: .cancel) {}
        } message: {
            Text(TextBarStrings.text(.resetConfirmBody))
        }
    }

    private var textBarBinding: Binding<TextBarConfig> {
        Binding(
            get: { appState.config.textBar },
            set: { newValue in
                appState.updateTextBarConfig { cfg in
                    cfg = newValue
                }
            }
        )
    }

    // MARK: - Main Column (Preview, Auto Suggestions, Widget Order)

    private var mainColumnContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            TextBarPreviewBannerView(
                config: textBarBinding,
                tokens: tokens,
                onTestBar: { appState.textBarRuntime.presentPreviewTestBar() }
            )

            autoSuggestionsCard
            widgetOrderCard
        }
    }

    private var autoSuggestionsCard: some View {
        SCSectionCard(tokens: tokens) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(TextBarStrings.text(.autoSuggestSection))
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(tokens.textPrimary)
                    Text(TextBarStrings.text(.autoSuggestSubtitle))
                        .font(.system(size: 11.5))
                        .foregroundStyle(tokens.textMuted)
                }
                Spacer()
                Toggle("", isOn: textBarBinding.autoSuggestEnabled)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }

            if appState.config.textBar.autoSuggestEnabled {
                Divider().opacity(0.45)

                VStack(spacing: 8) {
                    suggestionToggleRow(.suggestColorPreview, icon: "eyedropper", isOn: textBarBinding.suggestColorPreview)
                    suggestionToggleRow(.suggestSpelling, icon: "checkmark.seal", isOn: textBarBinding.suggestSpelling)
                    suggestionToggleRow(.suggestUnits, icon: "ruler", isOn: textBarBinding.suggestUnits)
                    suggestionToggleRow(.suggestCurrency, icon: "dollarsign.arrow.circlepath", isOn: textBarBinding.suggestCurrency)
                    suggestionToggleRow(.suggestConvertTime, icon: "clock", isOn: textBarBinding.suggestConvertTime)
                    suggestionToggleRow(.suggestWordCount, icon: "text.word.spacing", isOn: textBarBinding.showWordCount)
                    suggestionToggleRow(.suggestCharacterCount, icon: "character.cursor.ibeam", isOn: textBarBinding.showCharacterCount)

                    Divider().opacity(0.35)

                    HStack(spacing: 16) {
                        Toggle(TextBarStrings.text(.dividerAfterSuggestion), isOn: textBarBinding.dividerAfterSuggestion)
                            .toggleStyle(.checkbox)
                            .font(.system(size: 12))
                        Toggle(TextBarStrings.text(.showOriginalInConversion), isOn: textBarBinding.showOriginalInConversion)
                            .toggleStyle(.checkbox)
                            .font(.system(size: 12))
                        Spacer()
                    }
                    .foregroundStyle(tokens.textSecondary)
                }
            }
        }
    }

    private func suggestionToggleRow(_ key: TextBarStringKey, icon: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(tokens.textSecondary)
                .frame(width: 18)
            Text(TextBarStrings.text(key))
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(tokens.textPrimary)
            Spacer()
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.mini)
        }
    }

    private var widgetOrderCard: some View {
        let entries = appState.config.textBar.order

        return SCSectionCard(tokens: tokens) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(TextBarStrings.text(.widgetOrderSection))
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(tokens.textPrimary)
                    Text(TextBarStrings.text(.widgetOrderSubtitle))
                        .font(.system(size: 11.5))
                        .foregroundStyle(tokens.textMuted)
                }
                Spacer()

                Button {
                    showAIProvidersSheet = true
                } label: {
                    Label(TextBarStrings.text(.aiProvidersButton), systemImage: "sparkles")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(tokens.accentText)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(tokens.accentSoft)
                        )
                }
                .buttonStyle(.plain)

                // UI Auditor consolidated `+ Add ▾` menu
                Menu {
                    Button(TextBarStrings.text(.addNewAction)) {
                        editingCustomAction = nil
                        showCustomActionSheet = true
                    }
                    Button(TextBarStrings.text(.addNewGroup)) {
                        showAddGroupAlert = true
                    }
                    Divider()
                    Button(TextBarStrings.text(.addGapDivider)) {
                        appState.updateTextBarConfig { cfg in
                            cfg.order.append(.divider(id: UUID(), style: .gap))
                        }
                    }
                    Button(TextBarStrings.text(.addLineDivider)) {
                        appState.updateTextBarConfig { cfg in
                            cfg.order.append(.divider(id: UUID(), style: .line))
                        }
                    }
                } label: {
                    Label(TextBarStrings.text(.addMenuTitle), systemImage: "plus")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(tokens.textPrimary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(tokens.surfaceControl)
                        )
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }

            Divider().opacity(0.45)

            VStack(spacing: 4) {
                ForEach(Array(entries.enumerated()), id: \.element.id) { idx, entry in
                    orderRow(entry: entry, index: idx, total: entries.count)
                }
            }
        }
    }

    @ViewBuilder
    private func orderRow(entry: TextBarOrderEntry, index: Int, total: Int) -> some View {
        switch entry {
        case .action(let actionID):
            let def = TextBarBuiltInRegistry.definition(for: actionID, customActions: appState.config.textBar.customActions)
            let isCustom = appState.config.textBar.customActions.contains { $0.id == actionID }
            let isEnabled = !appState.config.textBar.disabledActionIDs.contains(actionID)
            let iconOnly = (appState.config.textBar.actionDisplayStyles[actionID] == .iconOnly)

            HStack(spacing: 8) {
                Image(systemName: def?.iconName ?? "bolt")
                    .font(.system(size: 12.5))
                    .foregroundStyle(tokens.textSecondary)
                    .frame(width: 18)

                Text(def?.localizedTitle() ?? actionID)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(isEnabled ? tokens.textPrimary : tokens.textMuted)
                    .lineLimit(1)

                if isCustom {
                    Text(TextBarStrings.text(.customBadge))
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(tokens.accentText)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(tokens.accentSoft))
                }

                Spacer()

                // Icon-only toggle (UI Auditor: replaces segmented Button Style)
                Button {
                    appState.updateTextBarConfig { cfg in
                        cfg.actionDisplayStyles[actionID] = iconOnly ? .iconWithLabel : .iconOnly
                    }
                } label: {
                    Image(systemName: iconOnly ? "square.grid.2x2.fill" : "textformat")
                        .font(.system(size: 11))
                        .foregroundStyle(iconOnly ? tokens.accentText : tokens.textMuted)
                        .frame(width: 24, height: 22)
                }
                .buttonStyle(.plain)
                .help(TextBarStrings.text(.styleIconOnly))

                if isCustom {
                    Button {
                        editingCustomAction = appState.config.textBar.customActions.first { $0.id == actionID }
                        showCustomActionSheet = true
                    } label: {
                        Image(systemName: "pencil")
                            .font(.system(size: 11))
                            .foregroundStyle(tokens.textSecondary)
                            .frame(width: 22, height: 22)
                    }
                    .buttonStyle(.plain)
                }

                moveButtons(index: index, total: total)

                Toggle("", isOn: Binding(
                    get: { isEnabled },
                    set: { on in
                        appState.updateTextBarConfig { cfg in
                            if on { cfg.disabledActionIDs.remove(actionID) }
                            else { cfg.disabledActionIDs.insert(actionID) }
                        }
                    }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.mini)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(tokens.surfaceCanvas.opacity(0.6))
            )

        case .group(let groupID):
            if let group = appState.config.textBar.groups.first(where: { $0.id == groupID }) {
                let isExpanded = expandedGroupIDs.contains(groupID)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Button {
                            if isExpanded { expandedGroupIDs.remove(groupID) }
                            else { expandedGroupIDs.insert(groupID) }
                        } label: {
                            Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(tokens.textMuted)
                                .frame(width: 16, height: 20)
                        }
                        .buttonStyle(.plain)

                        Image(systemName: group.icon)
                            .font(.system(size: 12.5))
                            .foregroundStyle(tokens.accentText)
                            .frame(width: 18)

                        Text(group.localizedName())
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(tokens.textPrimary)

                        Text("\(group.memberActionIDs.count)")
                            .font(.system(size: 10.5).monospacedDigit())
                            .foregroundStyle(tokens.textMuted)

                        Spacer()
                        moveButtons(index: index, total: total)
                    }

                    if isExpanded {
                        VStack(spacing: 3) {
                            ForEach(group.memberActionIDs, id: \.self) { memberID in
                                let def = TextBarBuiltInRegistry.definition(for: memberID, customActions: appState.config.textBar.customActions)
                                let memberOn = !appState.config.textBar.disabledActionIDs.contains(memberID)
                                HStack(spacing: 8) {
                                    Image(systemName: def?.iconName ?? "bolt")
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(tokens.textSecondary)
                                        .frame(width: 16)
                                    Text(def?.localizedTitle() ?? memberID)
                                        .font(.system(size: 12))
                                        .foregroundStyle(memberOn ? tokens.textPrimary : tokens.textMuted)
                                    Spacer()
                                    Toggle("", isOn: Binding(
                                        get: { memberOn },
                                        set: { on in
                                            appState.updateTextBarConfig { cfg in
                                                if on { cfg.disabledActionIDs.remove(memberID) }
                                                else { cfg.disabledActionIDs.insert(memberID) }
                                            }
                                        }
                                    ))
                                    .labelsHidden()
                                    .toggleStyle(.switch)
                                    .controlSize(.mini)
                                }
                                .padding(.leading, 28)
                                .padding(.trailing, 8)
                                .padding(.vertical, 3)
                            }
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(tokens.surfaceControl.opacity(0.65))
                )
            }

        case .divider(let divID, let style):
            HStack(spacing: 8) {
                Image(systemName: style == .line ? "minus" : "space")
                    .font(.system(size: 11))
                    .foregroundStyle(tokens.textMuted)
                    .frame(width: 18)
                Text(style.localizedTitle())
                    .font(.system(size: 11.5))
                    .foregroundStyle(tokens.textMuted)
                Spacer()
                moveButtons(index: index, total: total)
                Button {
                    appState.updateTextBarConfig { cfg in
                        cfg.order.removeAll { $0 == .divider(id: divID, style: style) }
                    }
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 11))
                        .foregroundStyle(tokens.textMuted)
                        .frame(width: 22, height: 22)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
        }
    }

    private func moveButtons(index: Int, total: Int) -> some View {
        HStack(spacing: 2) {
            Button {
                guard index > 0 else { return }
                appState.updateTextBarConfig { cfg in
                    cfg.order.swapAt(index, index - 1)
                }
            } label: {
                Image(systemName: "chevron.up")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(index > 0 ? tokens.textSecondary : tokens.textMuted.opacity(0.35))
                    .frame(width: 20, height: 20)
            }
            .buttonStyle(.plain)
            .disabled(index == 0)
            .accessibilityLabel(TextBarStrings.text(.moveUp))

            Button {
                guard index < total - 1 else { return }
                appState.updateTextBarConfig { cfg in
                    cfg.order.swapAt(index, index + 1)
                }
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(index < total - 1 ? tokens.textSecondary : tokens.textMuted.opacity(0.35))
                    .frame(width: 20, height: 20)
            }
            .buttonStyle(.plain)
            .disabled(index >= total - 1)
            .accessibilityLabel(TextBarStrings.text(.moveDown))
        }
    }

    // MARK: - Right Inspector (280pt / 272pt)

    private var inspectorContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Privacy Gate & Web Search Engine (Master switch lives in the workspace header)
            SCSectionCard(tokens: tokens, padding: 14) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(TextBarStrings.text(.allowOnline))
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(tokens.textPrimary)
                        Text(TextBarStrings.text(.allowOnlineSubtitle))
                            .font(.system(size: 11))
                            .foregroundStyle(tokens.textMuted)
                    }
                    Spacer()
                    Toggle("", isOn: textBarBinding.allowOnlineActions)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                }

                labeledPicker(
                    TextBarStrings.text(.searchEngineLabel),
                    selection: textBarBinding.preferredSearchEngine
                ) {
                    ForEach(TextBarSearchEngine.allCases) { engine in
                        Text(engine.displayName).tag(engine)
                    }
                }

                Text(TextBarStrings.text(.privacySummary))
                    .font(.system(size: 10.5))
                    .foregroundStyle(tokens.textMuted)
            }

            // Trigger
            SCSectionCard(tokens: tokens, padding: 14) {
                inspectorHeader(TextBarStrings.text(.triggerSection))
                labeledPicker(TextBarStrings.text(.mouseTriggerLabel), selection: textBarBinding.mouseSelectionMode) {
                    ForEach(TextBarTriggerMode.allCases) { mode in
                        Text(mode.localizedTitle()).tag(mode)
                    }
                }
                labeledPicker(TextBarStrings.text(.keyboardTriggerLabel), selection: textBarBinding.keyboardSelectionMode) {
                    ForEach(TextBarTriggerMode.allCases) { mode in
                        Text(mode.localizedTitle()).tag(mode)
                    }
                }
                Toggle(TextBarStrings.text(.instantAppearance), isOn: textBarBinding.instantAppearance)
                    .font(.system(size: 12))
                Button(TextBarStrings.text(.sideButtonLinkButton)) {
                    appState.selectedWorkspace = .buttons
                }
                .buttonStyle(.plain)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(tokens.accentText)
            }

            // Appearance (5 Themes, Glass 0–3, Font Size XS–L, Global Icon-only)
            SCSectionCard(tokens: tokens, padding: 14) {
                inspectorHeader(TextBarStrings.text(.appearanceSection))
                labeledPicker(TextBarStrings.text(.themeLabel), selection: textBarBinding.theme) {
                    ForEach(TextBarTheme.allCases) { t in
                        Text(t.localizedTitle()).tag(t)
                    }
                }
                if appState.config.textBar.theme == .liquidGlass {
                    SCThinSliderRow(
                        title: TextBarStrings.text(.glassTransparency),
                        valueText: "\(appState.config.textBar.glassTransparencyLevel)",
                        value: Binding(
                            get: { Double(appState.config.textBar.glassTransparencyLevel) },
                            set: { v in appState.updateTextBarConfig { $0.glassTransparencyLevel = Int(v.rounded()) } }
                        ),
                        range: 0...3,
                        step: 1,
                        tokens: tokens
                    )
                }
                VStack(alignment: .leading, spacing: 5) {
                    Text(TextBarStrings.text(.fontSizeLabel))
                        .font(.system(size: 12))
                        .foregroundStyle(tokens.textSecondary)
                    SCSegmentedPillSwitch(
                        options: TextBarFontSize.allCases,
                        selection: textBarBinding.fontSize,
                        tokens: tokens,
                        titleProvider: { $0.shortLabel }
                    )
                }
                Toggle(TextBarStrings.text(.globalIconOnly), isOn: textBarBinding.globalIconOnly)
                    .font(.system(size: 12))
            }

            // Placement
            SCSectionCard(tokens: tokens, padding: 14) {
                inspectorHeader(TextBarStrings.text(.placementSection))
                labeledPicker(TextBarStrings.text(.placementLabel), selection: textBarBinding.placement) {
                    ForEach(TextBarPlacement.allCases) { p in
                        Text(p.localizedTitle()).tag(p)
                    }
                }
                Toggle(TextBarStrings.text(.hoverSubmenus), isOn: textBarBinding.openDropdownsOnHover)
                    .font(.system(size: 12))

                DisclosureGroup(TextBarStrings.text(.advancedOffset), isExpanded: $showAdvancedOffset) {
                    VStack(spacing: 8) {
                        SCThinSliderRow(
                            title: TextBarStrings.text(.offsetX),
                            valueText: "\(Int(appState.config.textBar.offsetX)) pt",
                            value: textBarBinding.offsetX,
                            range: -120...120,
                            step: 2,
                            tokens: tokens
                        )
                        SCThinSliderRow(
                            title: TextBarStrings.text(.offsetY),
                            valueText: "\(Int(appState.config.textBar.offsetY)) pt",
                            value: textBarBinding.offsetY,
                            range: -120...120,
                            step: 2,
                            tokens: tokens
                        )
                    }
                    .padding(.top, 6)
                }
                .font(.system(size: 12))
            }

            // Shortcuts Summary
            SCSectionCard(tokens: tokens, padding: 14) {
                inspectorHeader(TextBarStrings.text(.shortcutsSection))
                shortcutRow(TextBarStrings.text(.shortcutShowBar), combo: appState.config.textBar.showWidgetHotkey)
                shortcutRow(TextBarStrings.text(.shortcutSearch), combo: appState.config.textBar.searchActionsHotkey)
                shortcutRow(TextBarStrings.text(.shortcutReopen), combo: appState.config.textBar.reopenLastResultHotkey)
            }

            // Reset
            Button {
                showResetConfirm = true
            } label: {
                Text(TextBarStrings.text(.resetDefaults))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(tokens.statusDangerText)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(tokens.statusDanger.opacity(tokens.isDark ? 0.12 : 0.06))
                    )
            }
            .buttonStyle(.plain)
        }
    }

    private func inspectorHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(tokens.textSecondary)
    }

    private func labeledPicker<Selection: Hashable, Content: View>(
        _ title: String,
        selection: Binding<Selection>,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(tokens.textSecondary)
                .lineLimit(1)
            Picker("", selection: selection, content: content)
                .labelsHidden()
                .pickerStyle(.menu)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func shortcutRow(_ title: String, combo: KeyCombo?) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 12))
                .foregroundStyle(tokens.textPrimary)
            Spacer()
            if let combo {
                SCKbdCap(text: combo.displayTitle, tokens: tokens)
            } else {
                Text("—")
                    .font(.system(size: 12))
                    .foregroundStyle(tokens.textMuted)
            }
        }
    }
}
