import SideClickCore
import SwiftUI

/// SideClick v2.0 Studio Workspace 4: Automations (Screen 06 — 1:1 with `code.js`).
/// ZERO `Form {}`: top `Gestures | Macros` segmented pill switch, 4-direction gesture cross-pad,
/// clean feedback controls, and airy saved macro list with quick run/delete & starter templates.
struct AutomationsWorkspaceView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isAdvancedExpanded: Bool = false
    @State private var showTriggerPopover: Bool = false
    @State private var editingDirection: GestureDirection? = nil

    private var tokens: SideClickTokens {
        SideClickTokens.resolve(theme: appState.config.theme, colorScheme: colorScheme, contrast: contrast)
    }

    private var gCfg: GestureConfig { appState.config.gestures }
    private var mCfg: MacroConfig { appState.config.macros }

    private var primaryBinding: GestureBinding {
        gCfg.bindings.first ?? GestureBinding(
            buttonNumber: 5,
            sectorMode: .fourWay,
            deadzonePt: 25,
            directions: [
                .up: .systemAction(.missionControl),
                .down: .systemAction(.appExpose),
                .left: .systemAction(.spaceLeft),
                .right: .systemAction(.spaceRight)
            ],
            isEnabled: true
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                SCWorkspaceHeader(
                    title: StudioV2Strings.text(.wsAutomations),
                    subtitle: StudioV2Strings.text(.wsAutomationsSubtitle),
                    tokens: tokens
                ) {
                    SCSegmentedPillSwitch(
                        options: AutomationsSubtab.allCases,
                        selection: $appState.automationsSubtab,
                        tokens: tokens,
                        titleProvider: { $0.title }
                    )
                }

                if appState.automationsSubtab == .gestures {
                    gesturesSection
                } else {
                    macrosSection
                }
            }
            .padding(.horizontal, 36)
            .padding(.top, 24)
            .padding(.bottom, 28)
            .frame(maxWidth: 920)
            .frame(maxWidth: .infinity)
        }
        .onChange(of: appState.automationsSubtab) { subtab in
            if appState.selectedWorkspace == .automations {
                appState.selectedTab = (subtab == .gestures ? .gestures : .macros)
            }
        }
    }

    // MARK: - Gestures (4-Direction Cross-Pad + Feedback Controls)

    private var gesturesSection: some View {
        VStack(alignment: .leading, spacing: 20) {
            SCSectionCard(tokens: tokens, padding: 24) {
                HStack(alignment: .center, spacing: 28) {
                    gestureCrossPad
                        .frame(width: 332, height: 226)

                    VStack(alignment: .leading, spacing: 12) {
                        SCSectionOverline(title: GesturesStrings.text(.tabTitle), tokens: tokens)

                        SCSettingRow(
                            title: GesturesStrings.text(.enableGesturesTitle),
                            subtitle: GesturesStrings.text(.enableGesturesSubtitle),
                            tokens: tokens
                        ) {
                            Toggle("", isOn: Binding(
                                get: { gCfg.isEnabled },
                                set: { on in appState.updateGestures { $0.isEnabled = on } }
                            ))
                            .toggleStyle(.switch).labelsHidden().controlSize(.small)
                        }

                        SCHairlineDivider(tokens: tokens)

                        SCSettingRow(
                            title: GesturesStrings.text(.showCompassHUDTitle),
                            subtitle: GesturesStrings.text(.showCompassHUDSubtitle),
                            tokens: tokens
                        ) {
                            Toggle("", isOn: Binding(
                                get: { gCfg.showCompassHUD },
                                set: { on in appState.updateGestures { $0.showCompassHUD = on } }
                            ))
                            .toggleStyle(.switch).labelsHidden().controlSize(.small)
                        }

                        SCHairlineDivider(tokens: tokens)

                        SCSettingRow(
                            title: GesturesStrings.text(.showMotionTrailTitle),
                            subtitle: GesturesStrings.text(.showMotionTrailSubtitle),
                            tokens: tokens
                        ) {
                            Toggle("", isOn: Binding(
                                get: { gCfg.showMotionTrail },
                                set: { on in appState.updateGestures { $0.showMotionTrail = on } }
                            ))
                            .toggleStyle(.switch).labelsHidden().controlSize(.small)
                        }

                        SCHairlineDivider(tokens: tokens)

                        SCThinSliderRow(
                            title: GesturesStrings.text(.movementThresholdTitle),
                            valueText: "\(Int(primaryBinding.deadzonePt.rounded())) px",
                            value: Binding(
                                get: { primaryBinding.deadzonePt },
                                set: { val in
                                    updatePrimaryBinding { $0.deadzonePt = val }
                                }
                            ),
                            range: GestureBinding.minDeadzonePt...GestureBinding.maxDeadzonePt,
                            step: 1,
                            tokens: tokens
                        )
                    }
                    .frame(maxWidth: .infinity)
                }
            }

            // Saved Macros Preview Strip right below Gestures (matching Screen 06 of code.js!)
            macrosPreviewStrip

            SCAdvancedDisclosure(
                title: StudioV2Strings.text(.advanced),
                summary: "\(GesturesStrings.text(.sectorModeLabel)), \(GesturesStrings.text(.wheelCombosTitle))",
                tokens: tokens,
                isExpanded: $isAdvancedExpanded
            ) {
                HStack(spacing: 24) {
                    SCSettingRow(title: GesturesStrings.text(.sectorModeLabel), tokens: tokens) {
                        Menu {
                            ForEach(GestureSectorMode.allCases) { mode in
                                Button(mode.title) { updatePrimaryBinding { $0.sectorMode = mode } }
                            }
                        } label: {
                            SCInlineDropdownLabel(value: primaryBinding.sectorMode.title, tokens: tokens)
                        }
                        .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                    }

                    Button {
                        appState.previewGestureCompass()
                    } label: {
                        Label(GesturesStrings.text(.showCompassHUDTitle), systemImage: "safari")
                    }
                    .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))

                    Spacer()

                    Button(StudioV2Strings.text(.resetDefaults)) {
                        appState.resetGesturesToDefaults()
                    }
                    .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
                }
            }
        }
    }

    private var gestureCrossPad: some View {
        ZStack {
            // Subtle connecting cross axes
            Rectangle()
                .fill(tokens.borderSubtle)
                .frame(width: 1.5, height: 150)
            Rectangle()
                .fill(tokens.borderSubtle)
                .frame(width: 240, height: 1.5)

            // Center HOLD Pill (Button + Popover preserves exact Studio Violet card styling)
            Button {
                showTriggerPopover = true
            } label: {
                VStack(spacing: 1) {
                    Text("HOLD")
                        .font(.system(size: 10, weight: .semibold))
                        .tracking(0.8)
                        .foregroundStyle(tokens.onAccent)
                    Text(MouseButtonLabel.shortBadge(for: primaryBinding.buttonNumber))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(tokens.onAccent)
                }
                .frame(width: 96, height: 56)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(tokens.accent)
                )
                .shadow(
                    color: tokens.isDark ? .clear : tokens.accent.opacity(0.28),
                    radius: 8,
                    x: 0,
                    y: 3
                )
                .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
            .popover(isPresented: $showTriggerPopover, arrowEdge: .bottom) {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach([2, 3, 4, 5, 6], id: \.self) { btn in
                        let isSelected = (primaryBinding.buttonNumber == btn)
                        Button {
                            updatePrimaryBinding { $0.buttonNumber = btn }
                            showTriggerPopover = false
                        } label: {
                            HStack {
                                Text(MouseButtonLabel.title(for: btn))
                                    .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                                    .foregroundStyle(isSelected ? tokens.onAccent : tokens.textPrimary)
                                Spacer()
                                if isSelected {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(tokens.onAccent)
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(isSelected ? tokens.accent : Color.clear)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(10)
                .frame(width: 220)
            }

            directionCard(.up, width: 152)
                .offset(y: -80)
            directionCard(.down, width: 152)
                .offset(y: 80)
            directionCard(.left, width: 102)
                .offset(x: -112)
            directionCard(.right, width: 102)
                .offset(x: 112)
        }
    }

    private func directionCard(_ dir: GestureDirection, width: CGFloat) -> some View {
        let actionTitle = primaryBinding.directions[dir]?.displayTitle ?? GesturesStrings.text(.unassignedAction)
        let isEditing = Binding<Bool>(
            get: { editingDirection == dir },
            set: { open in editingDirection = open ? dir : (editingDirection == dir ? nil : editingDirection) }
        )
        let choices: [SystemAction] = [
            .missionControl, .appExpose, .showDesktop, .spaceLeft, .spaceRight,
            .navigateBack, .navigateForward, .openAppWheel, .smartZoom
        ]
        return Button {
            editingDirection = dir
        } label: {
            StudioFloatingCalloutCard(
                title: dir.title,
                subtitle: actionTitle,
                tokens: tokens,
                isActive: editingDirection == dir,
                width: width
            )
        }
        .buttonStyle(.plain)
        .popover(isPresented: isEditing, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 4) {
                Button {
                    updatePrimaryBinding { $0.directions.removeValue(forKey: dir) }
                    editingDirection = nil
                } label: {
                    Text(GesturesStrings.text(.unassignedAction))
                        .font(.system(size: 13))
                        .foregroundStyle(tokens.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.plain)

                SCHairlineDivider(tokens: tokens)

                ForEach(choices, id: \.self) { sys in
                    let selected = (primaryBinding.directions[dir] == .systemAction(sys))
                    Button {
                        updatePrimaryBinding { $0.directions[dir] = .systemAction(sys) }
                        editingDirection = nil
                    } label: {
                        HStack {
                            Text(sys.title)
                                .font(.system(size: 13, weight: selected ? .semibold : .regular))
                                .foregroundStyle(selected ? tokens.onAccent : tokens.textPrimary)
                            Spacer()
                            if selected {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(tokens.onAccent)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(selected ? tokens.accent : Color.clear)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(10)
            .frame(width: 240)
        }
    }

    // MARK: - Macros Preview Strip (Screen 06 Bottom) & Full Macros Tab

    private var macrosPreviewStrip: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                SCSectionOverline(title: MacrosStrings.text(.tabMacros), tokens: tokens)
                Spacer()
                Button {
                    appState.automationsSubtab = .macros
                } label: {
                    Label(MacrosStrings.text(.createMacroTitle), systemImage: "plus")
                }
                .buttonStyle(SCPrimaryButtonStyle(tokens: tokens))
            }

            macroListCard(compact: true)
        }
    }

    private var macrosSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                SCSettingRow(
                    title: MacrosStrings.text(.macrosEnableToggle),
                    subtitle: MacrosStrings.text(.macrosHeaderSubtitle),
                    tokens: tokens
                ) {
                    Toggle("", isOn: Binding(
                        get: { mCfg.isEnabled },
                        set: { on in appState.updateMacros { $0.isEnabled = on } }
                    ))
                    .toggleStyle(.switch).labelsHidden().controlSize(.small)
                }
                Spacer()
                Button {
                    appState.addMacroTemplate(MacroDefinition.starterTemplates().first ?? MacroDefinition(name: MacrosStrings.text(.untitledMacroName), steps: []))
                } label: {
                    Label(MacrosStrings.text(.createMacroTitle), systemImage: "plus")
                }
                .buttonStyle(SCPrimaryButtonStyle(tokens: tokens))
            }

            macroListCard(compact: false)

            // Starter templates
            VStack(alignment: .leading, spacing: 10) {
                SCSectionOverline(title: MacrosStrings.text(.starterTemplatesSectionTitle), tokens: tokens)
                HStack(spacing: 12) {
                    ForEach(MacroDefinition.starterTemplates()) { tpl in
                        Button {
                            appState.addMacroTemplate(tpl)
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(tpl.name)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(tokens.textPrimary)
                                    Text("\(tpl.steps.count) steps")
                                        .font(.system(size: 11))
                                        .foregroundStyle(tokens.textMuted)
                                }
                                Spacer()
                                Image(systemName: "plus.circle")
                                    .foregroundStyle(tokens.accentText)
                            }
                            .padding(12)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(tokens.surfaceCard))
                            .overlay { RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(tokens.borderSubtle, lineWidth: 1) }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func macroListCard(compact: Bool) -> some View {
        SCSectionCard(tokens: tokens, padding: 16) {
            if mCfg.macros.isEmpty {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(MacrosStrings.text(.noMacrosTitle))
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(tokens.textPrimary)
                        Text(MacrosStrings.text(.noMacrosSubtitle))
                            .font(.system(size: 11))
                            .foregroundStyle(tokens.textMuted)
                    }
                    Spacer()
                }
                .padding(.vertical, 6)
            } else {
                let items = compact ? Array(mCfg.macros.prefix(3)) : mCfg.macros
                ForEach(Array(items.enumerated()), id: \.element.id) { idx, macro in
                    if idx > 0 { SCHairlineDivider(tokens: tokens) }
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(macro.name)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(tokens.textPrimary)
                            Text(macro.steps.map { $0.kind.summaryText }.joined(separator: " → "))
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(tokens.textMuted)
                                .lineLimit(1)
                        }
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { macro.isEnabled },
                            set: { on in
                                appState.updateMacros { cfg in
                                    if let i = cfg.macros.firstIndex(where: { $0.id == macro.id }) {
                                        cfg.macros[i].isEnabled = on
                                    }
                                }
                            }
                        ))
                        .toggleStyle(.switch).labelsHidden().controlSize(.small)

                        Menu {
                            Button(MacrosStrings.text(.runMacroTitle)) {
                                appState.runMacro(id: macro.id)
                            }
                            Button(MacrosStrings.text(.deleteMacroTitle), role: .destructive) {
                                appState.deleteMacro(id: macro.id)
                            }
                        } label: {
                            Image(systemName: "ellipsis")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(tokens.textMuted)
                                .frame(width: 24, height: 24)
                        }
                        .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                    }
                    .padding(.vertical, 6)
                }
            }
        }
    }

    private func updatePrimaryBinding(_ mutate: (inout GestureBinding) -> Void) {
        appState.updateGestures { cfg in
            if cfg.bindings.isEmpty {
                var b = primaryBinding
                mutate(&b)
                cfg.bindings = [b]
            } else {
                mutate(&cfg.bindings[0])
            }
        }
    }
}

private extension MacroStepKind {
    var summaryText: String {
        switch self {
        case .sendShortcut(let combo): return combo.displayTitle
        case .wait(let ms): return "\(ms)ms"
        case .openOrFocusApp(_, let name): return name
        case .typeText(let text): return "\"\(text.prefix(12))\""
        case .builtInAction(let action): return action.title
        case .macOSShortcut(let name): return name
        }
    }
}
