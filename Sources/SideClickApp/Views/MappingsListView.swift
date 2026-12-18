import SideClickCore
import SwiftUI

struct MappingsListView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @State private var editorContext: MappingEditorContext?
    @State private var pendingPreset: MappingPreset?

    private var theme: ThemeConfig {
        appState.config.theme
    }

    private var tokens: SideClickTokens {
        SideClickTokens.resolve(theme: theme, colorScheme: colorScheme)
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
                        }
                    )

                    // 2. Kısayol Kuralları Listesi (veya boş durum)
                    if appState.config.mappings.isEmpty {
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
            EmptyView()
        } content: {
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
                    .buttonStyle(.borderedProminent)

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
            Toggle("", isOn: Binding(
                get: { mapping.isEnabled },
                set: { _ in appState.toggleMapping(id: mapping.id) }
            ))
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.small)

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
                }
            }

            Spacer(minLength: 8)

            // Aksiyon rozeti
            HStack(spacing: 6) {
                Image(systemName: mapping.action.sfSymbolName)
                    .font(.caption)
                    .foregroundStyle(accentColor)
                Text(mapping.action.displayTitle)
                    .font(.system(.callout, design: .rounded).weight(.medium))
                    .lineLimit(1)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous)
                    .fill(tokens.surfaceControl)
            )
            .overlay {
                RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous)
                    .stroke(tokens.borderSubtle, lineWidth: 1)
            }
            .opacity(mapping.isEnabled ? 1.0 : 0.55)

            // Kolay tıklanabilir Edit / Düzenle butonu
            Button {
                editorContext = MappingEditorContext(mapping: mapping, initialButtonNumber: mapping.trigger.buttonNumber)
            } label: {
                Text(L10n.text(.edit))
                    .font(.callout.weight(.medium))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
            }
            .buttonStyle(.bordered)
            .controlSize(.regular)

            // Kolay tıklanabilir Kırmızı Sil butonu
            Button {
                appState.deleteMapping(id: mapping.id)
            } label: {
                Text(L10n.text(.delete))
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
            }
            .buttonStyle(.borderedProminent)
            .tint(tokens.statusDanger)
            .controlSize(.regular)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background {
            RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous)
                .fill(isPressed ? tokens.accentSoft.opacity(0.6) : tokens.surfaceCard)
        }
        .overlay {
            RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous)
                .stroke(isPressed ? tokens.accent : tokens.borderSubtle, lineWidth: isPressed ? 1.5 : 1)
        }
        .animation(.easeOut(duration: 0.14), value: isPressed)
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
            } else {
                Text(L10n.text(.mappingsSafetyFooter))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            presetMenuButton

            Button {
                editorContext = MappingEditorContext(mapping: nil, initialButtonNumber: 3)
            } label: {
                Label(L10n.text(.mappingsAddNew), systemImage: "plus")
            }
            .buttonStyle(.borderedProminent)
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
