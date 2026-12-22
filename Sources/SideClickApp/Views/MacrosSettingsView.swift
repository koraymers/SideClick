import SideClickCore
import SwiftUI

struct MacrosSettingsView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var showResetConfirm = false
    @State private var pendingDeleteMacro: MacroDefinition?

    private var macroConfig: MacroConfig {
        appState.config.macros
    }

    private var tokens: SideClickTokens {
        SideClickTokens.resolve(theme: appState.config.theme, colorScheme: colorScheme, contrast: contrast)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SideClickTokens.Space.lg) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(MacrosStrings.text(.macrosHeaderTitle))
                            .font(.title2.weight(.semibold))
                        Text(MacrosStrings.text(.macrosHeaderSubtitle))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        appState.cancelActiveMacro()
                    } label: {
                        Label(MacrosStrings.text(.stopMacroTitle), systemImage: "stop.fill")
                    }
                    .controlSize(.small)

                    Button(role: .destructive) {
                        showResetConfirm = true
                    } label: {
                        Label(QuickWinsStrings.text(.resetToDefaultsTitle), systemImage: "arrow.counterclockwise")
                    }
                    .controlSize(.small)
                }

                SCSectionCard(tokens: tokens) {
                    VStack(alignment: .leading, spacing: 10) {
                        Toggle(MacrosStrings.text(.macrosEnableToggle), isOn: Binding(
                            get: { macroConfig.isEnabled },
                            set: { val in appState.updateMacros { $0.isEnabled = val } }
                        ))
                        Label(MacrosStrings.text(.safetyNoticeEscapeHint), systemImage: "escape")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Label(MacrosStrings.text(.safetyNoticeSecureInputInfo), systemImage: "lock.shield")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                SCSectionCard(tokens: tokens) {
                    Text(MacrosStrings.text(.starterTemplatesSectionTitle))
                        .font(.headline)
                } content: {
                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: 160), spacing: 10)],
                        alignment: .leading,
                        spacing: 10
                    ) {
                        ForEach(MacroDefinition.starterTemplates()) { template in
                            Button {
                                appState.addMacroTemplate(template)
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(template.name)
                                            .font(.callout.weight(.semibold))
                                            .lineLimit(1)
                                            .help(template.name)
                                        Spacer()
                                        Text("\(template.steps.count)")
                                            .font(.caption.monospacedDigit())
                                            .foregroundStyle(.secondary)
                                    }
                                    Text(MacrosStrings.text(.useTemplateButtonTitle))
                                        .font(.caption)
                                        .foregroundStyle(tokens.accent)
                                }
                                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                                .padding(10)
                                .background(tokens.surfaceControl)
                                .clipShape(RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous))
                                .overlay {
                                    RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous)
                                        .strokeBorder(tokens.borderSubtle, lineWidth: 1)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if macroConfig.macros.isEmpty {
                    SCSectionCard(tokens: tokens) {
                        VStack(spacing: 6) {
                            Text(MacrosStrings.text(.noMacrosTitle))
                                .font(.headline)
                            Text(MacrosStrings.text(.noMacrosSubtitle))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(18)
                    }
                } else {
                    VStack(spacing: 8) {
                        ForEach(macroConfig.macros) { macro in
                            SCSectionCard(tokens: tokens) {
                                HStack(spacing: 12) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack(spacing: 6) {
                                            Text(macro.name)
                                                .font(.body.weight(.semibold))
                                            if macro.isDangerous {
                                                SCStatusPill(
                                                    title: MacrosStrings.text(.dangerousMacroBadge),
                                                    color: tokens.statusWarning,
                                                    tokens: tokens
                                                )
                                            }
                                        }
                                        Text("\(macro.steps.count) / \(MacroDefinition.maxSteps)")
                                            .font(.caption.monospacedDigit())
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Button {
                                        appState.runMacro(id: macro.id)
                                    } label: {
                                        Label(MacrosStrings.text(.runMacroTitle), systemImage: "play.fill")
                                    }
                                    .controlSize(.small)
                                    .disabled(!macroConfig.isEnabled || appState.config.isPaused)

                                    Button(role: .destructive) {
                                        pendingDeleteMacro = macro
                                    } label: {
                                        Image(systemName: "trash")
                                    }
                                    .buttonStyle(.bordered)
                                    .tint(tokens.statusDanger)
                                    .controlSize(.small)
                                    .help("\(MacrosStrings.text(.deleteMacroTitle)) \(macro.name)")
                                    .accessibilityLabel("\(MacrosStrings.text(.deleteMacroTitle)) \(macro.name)")
                                }
                            }
                        }
                    }
                }
            }
            .padding(SideClickTokens.Space.lg)
        }
        .confirmationDialog(
            QuickWinsStrings.text(.resetToDefaultsTitle),
            isPresented: $showResetConfirm,
            titleVisibility: .visible
        ) {
            Button(QuickWinsStrings.text(.resetToDefaultsTitle), role: .destructive) {
                appState.resetMacrosToDefaults()
            }
            Button(L10n.text(.cancel), role: .cancel) {}
        }
        .confirmationDialog(
            pendingDeleteMacro.map { "\(MacrosStrings.text(.deleteMacroTitle)): \($0.name)" } ?? MacrosStrings.text(.deleteMacroTitle),
            isPresented: Binding(
                get: { pendingDeleteMacro != nil },
                set: { if !$0 { pendingDeleteMacro = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button(MacrosStrings.text(.deleteMacroTitle), role: .destructive) {
                if let macro = pendingDeleteMacro {
                    appState.deleteMacro(id: macro.id)
                }
                pendingDeleteMacro = nil
            }
            Button(L10n.text(.cancel), role: .cancel) {
                pendingDeleteMacro = nil
            }
        }
    }
}
