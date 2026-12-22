import SideClickCore
import SwiftUI

struct MappingsListView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var editorContext: MappingEditorContext?
    @State private var pendingPreset: MappingPreset?
    @State private var pendingDeleteProfile: AppButtonProfile?
    @State private var pendingDeleteMapping: ButtonMapping?

    private var theme: ThemeConfig {
        appState.config.theme
    }

    private var tokens: SideClickTokens {
        SideClickTokens.resolve(theme: theme, colorScheme: colorScheme, contrast: colorSchemeContrast)
    }

    private var accentColor: Color {
        tokens.accent
    }

    private var mouseMapModel: VisualMouseMapModel {
        VisualMouseMapModel.build(
            from: appState.config.mappings,
            livePressedButtons: appState.livePressedButtons,
            detectedHardwareButtons: appState.combinedDetectedButtons,
            discoveredButtons: appState.sessionDiscoveredButtons
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            if !appState.permissionStatus.minimumGranted {
                permissionWarningBanner
            }

            ScrollView {
                VStack(spacing: SideClickTokens.Space.lg) {
                    // 0. US-2.3 & US-2.5: Uygulama Bazlı Profil Çubuğu (App Pills) + Başlangıç Şablonları
                    appProfilePillsBar

                    // 1. İnteraktif Fare Şeması (Visual Mouse Map — bağlı fare tuşlarına göre dinamik)
                    VisualMouseMapView(
                        model: mouseMapModel,
                        detectedMouse: appState.detectedPrimaryMouse,
                        activePressedButtons: appState.livePressedButtons,
                        activeShortcutsCount: appState.activeMappingsCount,
                        isHighlighted: !appState.config.isPaused,
                        theme: theme,
                        onSelectButton: { buttonNumber in
                            openEditorForButton(buttonNumber)
                        },
                        onSelectPreset: { preset in
                            if appState.config.mappings.isEmpty {
                                appState.applyPreset(preset)
                            } else {
                                pendingPreset = preset
                            }
                        },
                        onAddShortcut: {
                            editorContext = MappingEditorContext(
                                mapping: nil,
                                initialButtonNumber: mouseMapModel.preferredDefaultButtonNumber
                            )
                        },
                        onRescanMouse: {
                            appState.rescanMouseHardware()
                        }
                    )

                    // 2. Kısayol Kuralları Listesi (veya aktif uygulama profili geçersiz kılmaları)
                    if let activeProfile = selectedAppProfile {
                        appProfileOverridesSection(activeProfile)
                    } else if appState.config.mappings.isEmpty {
                        emptyStateCard
                    } else {
                        LazyVStack(spacing: SideClickTokens.Space.sm) {
                            ForEach(appState.config.mappings) { mapping in
                                mappingRow(mapping)
                            }
                        }
                    }
                }
                .padding(SideClickTokens.Space.lg)
            }

            Divider()

            footerBar
        }
        .onAppear {
            appState.rescanMouseHardware()
        }
        .sheet(item: $editorContext) { context in
            MappingEditorSheet(
                existingMapping: context.mapping,
                initialButtonNumber: context.initialButtonNumber
            )
            .environmentObject(appState)
            .tint(accentColor)
        }
        .alert(
            L10n.text(.presetConfirmTitle),
            isPresented: Binding(
                get: { pendingPreset != nil },
                set: { isPresented in
                    if !isPresented {
                        pendingPreset = nil
                    }
                }
            ),
            presenting: pendingPreset
        ) { preset in
            Button(L10n.text(.presetConfirmReplace), role: .destructive) {
                appState.applyPreset(preset)
                pendingPreset = nil
            }
            Button(L10n.text(.presetConfirmKeepExisting), role: .cancel) {
                pendingPreset = nil
            }
        } message: { preset in
            Text(L10n.presetConfirmMessage(
                presetTitle: preset.title,
                existingCount: appState.config.mappings.count
            ))
        }
        .confirmationDialog(
            pendingDeleteProfile.map { "\(L10n.text(.delete)): \($0.displayName)" } ?? L10n.text(.delete),
            isPresented: Binding(
                get: { pendingDeleteProfile != nil },
                set: { if !$0 { pendingDeleteProfile = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button(L10n.text(.delete), role: .destructive) {
                if let profile = pendingDeleteProfile {
                    appState.removeAppButtonProfile(bundleIdentifier: profile.bundleIdentifier)
                }
                pendingDeleteProfile = nil
            }
            Button(L10n.text(.cancel), role: .cancel) {
                pendingDeleteProfile = nil
            }
        }
        .confirmationDialog(
            pendingDeleteMapping.map { "\(L10n.text(.delete)): \($0.trigger.displayTitle)" } ?? L10n.text(.delete),
            isPresented: Binding(
                get: { pendingDeleteMapping != nil },
                set: { if !$0 { pendingDeleteMapping = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button(L10n.text(.delete), role: .destructive) {
                if let mapping = pendingDeleteMapping {
                    appState.deleteMapping(id: mapping.id)
                }
                pendingDeleteMapping = nil
            }
            Button(L10n.text(.cancel), role: .cancel) {
                pendingDeleteMapping = nil
            }
        }
    }

    private var selectedAppProfile: AppButtonProfile? {
        guard let id = appState.selectedProfileBundleId else { return nil }
        return appState.config.appButtonProfiles.first(where: {
            $0.bundleIdentifier.caseInsensitiveCompare(id) == .orderedSame
        })
    }

    private var appProfilePillsBar: some View {
        let isGlobalSelected = (appState.selectedProfileBundleId == nil)
        let isHighContrast = (colorSchemeContrast == .increased)

        return SCSectionCard(tokens: tokens) {
            HStack(alignment: .top, spacing: 8) {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 108, maximum: 180), spacing: 8, alignment: .leading)],
                    alignment: .leading,
                    spacing: 6
                ) {
                    Button {
                        appState.selectedProfileBundleId = nil
                    } label: {
                        Label(AppRulesStrings.text(.globalProfileTitle), systemImage: "globe")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(
                                isGlobalSelected
                                    ? tokens.accentSoft
                                    : tokens.surfaceControl
                            )
                            .foregroundStyle(.primary)
                            .clipShape(Capsule())
                            .overlay {
                                Capsule()
                                    .strokeBorder(
                                        isGlobalSelected
                                            ? accentColor.opacity(isHighContrast ? 0.90 : 0.45)
                                            : tokens.borderSubtle,
                                        lineWidth: isHighContrast ? 1.25 : 1
                                    )
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isGlobalSelected ? .isSelected : [])

                    ForEach(appState.config.appButtonProfiles) { profile in
                        let isSelected = appState.selectedProfileBundleId?.caseInsensitiveCompare(profile.bundleIdentifier) == .orderedSame
                        AppProfilePillView(
                            profile: profile,
                            isSelected: isSelected,
                            accentColor: accentColor,
                            dangerColor: tokens.statusDanger,
                            onSelect: {
                                appState.selectedProfileBundleId = profile.bundleIdentifier
                            },
                            onResetToGlobal: {
                                appState.resetAppProfileToGlobal(bundleIdentifier: profile.bundleIdentifier)
                            },
                            onDelete: {
                                pendingDeleteProfile = profile
                            }
                        )
                    }
                }

                Menu {
                    Section(AppRulesStrings.text(.starterTemplatesTitle)) {
                        ForEach(AppStarterTemplateCatalog.allTemplates) { template in
                            Button {
                                appState.applyStarterTemplate(template)
                            } label: {
                                Text(template.name)
                            }
                        }
                    }
                    let running = NSWorkspace.shared.runningApplications
                        .filter { $0.activationPolicy == .regular && $0.bundleIdentifier != Bundle.main.bundleIdentifier }
                        .compactMap { app -> (String, String)? in
                            guard let bid = app.bundleIdentifier, let name = app.localizedName else { return nil }
                            return (bid, name)
                        }
                    if !running.isEmpty {
                        Section(L10n.text(.exceptionsAddFromRunning)) {
                            ForEach(running.prefix(10), id: \.0) { bid, name in
                                Button(name) {
                                    appState.upsertAppButtonProfile(bundleIdentifier: bid, displayName: name)
                                }
                            }
                        }
                    }
                } label: {
                    Label(AppRulesStrings.text(.starterTemplatesTitle), systemImage: "plus.circle")
                        .font(.caption.weight(.medium))
                }
                .controlSize(.small)
                .fixedSize()
            }
        }
    }

    private func appProfileOverridesSection(_ profile: AppButtonProfile) -> some View {
        SCSectionCard(tokens: tokens) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(profile.displayName)
                        .font(.headline)
                    Text(AppRulesStrings.text(.perAppProfilesTitle))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    appState.resetAppProfileToGlobal(bundleIdentifier: profile.bundleIdentifier)
                } label: {
                    Label(AppRulesStrings.text(.resetToGlobal), systemImage: "arrow.counterclockwise")
                }
                .controlSize(.small)
                Button(role: .destructive) {
                    pendingDeleteProfile = profile
                } label: {
                    Label(L10n.text(.delete), systemImage: "trash")
                }
                .buttonStyle(.bordered)
                .tint(tokens.statusDanger)
                .controlSize(.small)
                .help("\(L10n.text(.delete)) \(profile.displayName)")
                .accessibilityLabel("\(L10n.text(.delete)) \(profile.displayName)")
            }
        } content: {
            let candidateButtons = [2, 3, 4, 5, 6]
            VStack(spacing: 8) {
                ForEach(candidateButtons, id: \.self) { buttonNum in
                    let override = profile.buttonOverrides[buttonNum] ?? .inheritGlobal
                    let globalMapping = appState.config.mappings.first(where: { $0.isEnabled && $0.trigger.buttonNumber == buttonNum && $0.trigger.modifiers.isEmpty })
                    HStack(spacing: 10) {
                        Text(MouseButtonLabel.shortBadge(for: buttonNum))
                            .font(.caption.weight(.bold).monospacedDigit())
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(override == .inheritGlobal ? Color.secondary.opacity(0.15) : accentColor.opacity(0.22))
                            .foregroundStyle(override == .inheritGlobal ? Color.secondary : accentColor)
                            .clipShape(Capsule())

                        VStack(alignment: .leading, spacing: 2) {
                            Text(MouseButtonLabel.title(for: buttonNum))
                                .font(.callout.weight(.medium))
                            switch override {
                            case .inheritGlobal:
                                Text("\(AppRulesStrings.text(.inheritedFromGlobal)): \(globalMapping?.action.displayTitle ?? L10n.text(.mouseMapUnassigned))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            case .disabled:
                                Text(AppRulesStrings.text(.disabledInThisApp))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            case .custom(let action):
                                Text("\(AppRulesStrings.text(.customInThisApp)): \(action.displayTitle)")
                                    .font(.caption)
                                    .foregroundStyle(accentColor)
                            }
                        }

                        Spacer()

                        if override != .inheritGlobal {
                            Button {
                                appState.setAppButtonOverride(bundleIdentifier: profile.bundleIdentifier, buttonNumber: buttonNum, override: .inheritGlobal)
                            } label: {
                                Image(systemName: "arrow.counterclockwise")
                            }
                            .buttonStyle(.borderless)
                            .help(AppRulesStrings.text(.resetToGlobal))
                            .accessibilityLabel("\(AppRulesStrings.text(.resetToGlobal)) \(MouseButtonLabel.title(for: buttonNum))")
                        }

                        Menu {
                            Button(AppRulesStrings.text(.inheritedFromGlobal)) {
                                appState.setAppButtonOverride(bundleIdentifier: profile.bundleIdentifier, buttonNumber: buttonNum, override: .inheritGlobal)
                            }
                            Button(AppRulesStrings.text(.disabledInThisApp)) {
                                appState.setAppButtonOverride(bundleIdentifier: profile.bundleIdentifier, buttonNumber: buttonNum, override: .disabled)
                            }
                            Divider()
                            ForEach([SystemAction.navigateBack, .navigateForward, .missionControl, .smartZoom, .lineStart, .lineEnd, .copy, .paste, .mediaPlayPause, .volumeUp, .volumeDown], id: \.self) { sysAct in
                                Button(sysAct.title) {
                                    appState.setAppButtonOverride(bundleIdentifier: profile.bundleIdentifier, buttonNumber: buttonNum, override: .custom(.systemAction(sysAct)))
                                }
                            }
                        } label: {
                            Text(L10n.text(.overrideActionMenuTitle))
                                .font(.caption)
                        }
                        .controlSize(.small)
                    }
                    .padding(.vertical, 4)
                    .opacity(override == .inheritGlobal ? 0.72 : 1.0)
                }
            }
        }
    }

    private func openEditorForButton(_ buttonNumber: Int) {
        let existing = appState.config.mappings.first(where: {
            $0.trigger.buttonNumber == buttonNumber && $0.trigger.modifiers.isEmpty
        }) ?? appState.config.mappings.first(where: {
            $0.trigger.buttonNumber == buttonNumber
        })
        editorContext = MappingEditorContext(mapping: existing, initialButtonNumber: buttonNumber)
    }

    private var permissionWarningBanner: some View {
        HStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(tokens.statusWarning)
                .accessibilityHidden(true)
            Text(L10n.text(.mappingsPermissionBanner))
                .font(.callout)
            Spacer()
            Button(L10n.text(.mappingsOpenPermissions)) {
                appState.selectedTab = .permissions
            }
            .controlSize(.small)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(tokens.statusWarning.opacity(0.14))
    }

    private var emptyStateCard: some View {
        SCSectionCard(tokens: tokens) {
            VStack(spacing: 10) {
                Text(L10n.text(.mappingsEmptyTitle))
                    .font(.headline)
                Text(L10n.text(.mappingsEmptySubtitle))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)
                HStack(spacing: 10) {
                    Button {
                        editorContext = MappingEditorContext(mapping: nil, initialButtonNumber: 3)
                    } label: {
                        Label(L10n.text(.mappingsAddFirst), systemImage: "plus")
                    }
                    .buttonStyle(.bordered)

                    presetMenuButton
                }
                .padding(.top, 4)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
        }
    }

    private func mappingRow(_ mapping: ButtonMapping) -> some View {
        let isPressed = appState.livePressedButtons.contains(mapping.trigger.buttonNumber)

        return HStack(spacing: 12) {
            Toggle(isOn: Binding(
                get: { mapping.isEnabled },
                set: { _ in appState.toggleMapping(id: mapping.id) }
            )) {
                Text("\(L10n.text(.editorMappingEnabled)): \(mapping.trigger.displayTitle)")
            }
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.small)
            .accessibilityLabel("\(mapping.trigger.displayTitle), \(mapping.action.displayTitle)")

            SCKbdCap(
                text: MouseButtonLabel.shortBadge(for: mapping.trigger.buttonNumber),
                tokens: tokens,
                isActive: mapping.isEnabled,
                isGlowing: isPressed
            )

            VStack(alignment: .leading, spacing: 3) {
                Text(mapping.trigger.displayTitle)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(mapping.isEnabled ? .primary : .secondary)
                if !mapping.note.isEmpty {
                    Text(mapping.note)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .help(mapping.note)
                }
            }

            Spacer(minLength: 8)

            // Aksiyon rozeti
            HStack(spacing: 6) {
                Image(systemName: mapping.action.sfSymbolName)
                    .font(.caption)
                    .foregroundStyle(accentColor)
                    .accessibilityHidden(true)
                Text(mapping.action.displayTitle)
                    .font(.system(.callout, design: .rounded).weight(.medium))
                    .lineLimit(1)
                    .help(mapping.action.displayTitle)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(tokens.surfaceControl)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .strokeBorder(tokens.borderSubtle, lineWidth: 1)
            }
            .opacity(mapping.isEnabled ? 1.0 : 0.55)

            // Kolay tıklanabilir Edit / Düzenle butonu
            Button {
                editorContext = MappingEditorContext(mapping: mapping, initialButtonNumber: mapping.trigger.buttonNumber)
            } label: {
                Text(L10n.text(.edit))
            }
            .buttonStyle(.bordered)
            .controlSize(.regular)
            .accessibilityLabel("\(L10n.text(.edit)) \(mapping.trigger.displayTitle)")

            // Kolay tıklanabilir Sil butonu
            Button(role: .destructive) {
                pendingDeleteMapping = mapping
            } label: {
                Text(L10n.text(.delete))
            }
            .buttonStyle(.bordered)
            .tint(tokens.statusDanger)
            .controlSize(.regular)
            .accessibilityLabel("\(L10n.text(.delete)) \(mapping.trigger.displayTitle)")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background {
            ZStack {
                if tokens.usesFrostedGlass {
                    RoundedRectangle(cornerRadius: SideClickTokens.Radius.lg, style: .continuous)
                        .fill(.ultraThinMaterial)
                }
                RoundedRectangle(cornerRadius: SideClickTokens.Radius.lg, style: .continuous)
                    .fill(isPressed ? tokens.accentSoft.opacity(0.6) : tokens.surfaceCard)
            }
        }
        .overlay {
            RoundedRectangle(cornerRadius: SideClickTokens.Radius.lg, style: .continuous)
                .strokeBorder(isPressed ? tokens.accent : tokens.borderSubtle, lineWidth: isPressed ? 1.5 : 1)
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: isPressed)
    }

    private var presetMenuButton: some View {
        Menu {
            ForEach(MappingPreset.allCases) { preset in
                Button("\(preset.title) — \(preset.subtitle)") {
                    if appState.config.mappings.isEmpty {
                        appState.applyPreset(preset)
                    } else {
                        pendingPreset = preset
                    }
                }
            }
        } label: {
            Label(L10n.text(.mappingsPresets), systemImage: "sparkles")
        }
    }

    private var footerBar: some View {
        HStack(spacing: 12) {
            if let last = appState.lastTriggeredSummary {
                Label("\(L10n.text(.mappingsLastTriggeredPrefix)) \(last)", systemImage: "bolt.fill")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .help(last)
            } else {
                Text(L10n.text(.mappingsSafetyFooter))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            Spacer()

            Button {
                editorContext = MappingEditorContext(mapping: nil, initialButtonNumber: 3)
            } label: {
                Label(L10n.text(.mappingsAddNew), systemImage: "plus")
            }
            .buttonStyle(.borderedProminent)
            .tint(tokens.accent)
            .fixedSize()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .background(.ultraThinMaterial)
    }
}

private struct MappingEditorContext: Identifiable {
    let id = UUID()
    let mapping: ButtonMapping?
    let initialButtonNumber: Int
}

private struct AppProfilePillView: View {
    let profile: AppButtonProfile
    let isSelected: Bool
    let accentColor: Color
    let dangerColor: Color
    let onSelect: () -> Void
    let onResetToGlobal: () -> Void
    let onDelete: () -> Void

    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHoveringDelete = false

    private var isHighContrast: Bool {
        colorSchemeContrast == .increased
    }

    var body: some View {
        HStack(spacing: 4) {
            Button(action: onSelect) {
                HStack(spacing: 4) {
                    Text(profile.displayName)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                        .help(profile.displayName)
                    if !profile.buttonOverrides.isEmpty {
                        Text("\(profile.buttonOverrides.count)")
                            .font(.caption.monospacedDigit())
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(accentColor.opacity(isHighContrast ? 0.34 : 0.22))
                            .clipShape(Capsule())
                    }
                }
                .padding(.leading, 10)
                .padding(.trailing, 2)
                .padding(.vertical, 5)
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .foregroundStyle(.primary)
            .accessibilityAddTraits(isSelected ? .isSelected : [])

            Button(role: .destructive, action: onDelete) {
                Image(systemName: "xmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(
                        isHoveringDelete
                            ? dangerColor
                            : (isHighContrast
                                ? dangerColor
                                : (isSelected ? accentColor.opacity(0.85) : Color.secondary))
                    )
                    .padding(.leading, 2)
                    .padding(.trailing, 7)
                    .padding(.vertical, 5)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .onHover { hovering in
                if reduceMotion {
                    isHoveringDelete = hovering
                } else {
                    withAnimation(.easeOut(duration: 0.12)) {
                        isHoveringDelete = hovering
                    }
                }
            }
            .help(L10n.text(.delete))
            .accessibilityLabel("\(L10n.text(.delete)) \(profile.displayName)")
        }
        .background(
            isSelected
                ? accentColor.opacity(isHighContrast ? 0.28 : 0.22)
                : Color.secondary.opacity(isHighContrast ? 0.20 : 0.12)
        )
        .clipShape(Capsule())
        .overlay {
            Capsule()
                .stroke(
                    isSelected
                        ? accentColor.opacity(isHighContrast ? 0.90 : 0.45)
                        : (isHighContrast ? Color.primary.opacity(0.45) : Color.secondary.opacity(0.20)),
                    lineWidth: isHighContrast ? 1.25 : 1
                )
        }
        .contextMenu {
            Button(action: onResetToGlobal) {
                Label(AppRulesStrings.text(.resetToGlobal), systemImage: "arrow.counterclockwise")
            }
            Divider()
            Button(role: .destructive, action: onDelete) {
                Label(L10n.text(.delete), systemImage: "trash")
            }
        }
    }
}
