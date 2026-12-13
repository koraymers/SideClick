import SideClickCore
import SwiftUI

struct MappingsListView: View {
    @EnvironmentObject private var appState: AppState
    @State private var editorContext: MappingEditorContext?
    @State private var pendingPreset: MappingPreset?

    private var theme: ThemeConfig {
        appState.config.theme
    }

    private var accentColor: Color {
        theme.accentColor.swiftUIColor
    }

    var body: some View {
        VStack(spacing: 0) {
            if !appState.permissionStatus.minimumGranted {
                permissionWarningBanner
            }

            if appState.config.mappings.isEmpty {
                emptyStateView
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(appState.config.mappings) { mapping in
                            mappingRow(mapping)
                        }
                    }
                    .padding(16)
                }
            }

            Divider()

            footerBar
        }
        .sheet(item: $editorContext) { context in
            MappingEditorSheet(existingMapping: context.mapping)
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

    private var permissionWarningBanner: some View {
        HStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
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
        .background(Color.orange.opacity(0.14))
    }

    private var emptyStateView: some View {
        VStack(spacing: 12) {
            Image(systemName: "computermouse")
                .font(.system(size: 42))
                .foregroundStyle(.secondary)
            Text(L10n.text(.mappingsEmptyTitle))
                .font(.title3.weight(.semibold))
            Text(L10n.text(.mappingsEmptySubtitle))
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 400)
            HStack(spacing: 10) {
                Button {
                    editorContext = MappingEditorContext(mapping: nil)
                } label: {
                    Label(L10n.text(.mappingsAddFirst), systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)

                presetMenuButton
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }

    private func mappingRow(_ mapping: ButtonMapping) -> some View {
        HStack(spacing: 12) {
            Toggle("", isOn: Binding(
                get: { mapping.isEnabled },
                set: { _ in appState.toggleMapping(id: mapping.id) }
            ))
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.small)

            // Fare buton rozeti
            Text(MouseButtonLabel.shortBadge(for: mapping.trigger.buttonNumber))
                .font(.system(.caption, design: .monospaced).weight(.bold))
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(accentColor.opacity(mapping.isEnabled ? 0.20 : 0.07))
                .foregroundStyle(mapping.isEnabled ? accentColor : .secondary)
                .clipShape(RoundedRectangle(cornerRadius: 7))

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

            // Aksiyon rozeti (sağ ok kaldırıldı)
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
            .background(Color.secondary.opacity(0.13))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .opacity(mapping.isEnabled ? 1.0 : 0.55)

            // Kolay tıklanabilir Edit / Düzenle butonu
            Button {
                editorContext = MappingEditorContext(mapping: mapping)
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
            .tint(.red)
            .controlSize(.regular)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frostedCard(theme: theme)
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
                editorContext = MappingEditorContext(mapping: nil)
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
}
