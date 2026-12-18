import SideClickCore
import SwiftUI

struct MacrosSettingsView: View {
    @EnvironmentObject private var appState: AppState

    private var macroConfig: MacroConfig {
        appState.config.macros
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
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

                    Button {
                        appState.resetMacrosToDefaults()
                    } label: {
                        Label(QuickWinsStrings.text(.resetToDefaultsTitle), systemImage: "arrow.counterclockwise")
                    }
                    .controlSize(.small)
                }

                GroupBox {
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
                    .padding(6)
                }

                GroupBox {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(MacrosStrings.text(.starterTemplatesSectionTitle))
                            .font(.headline)
                        HStack(spacing: 10) {
                            ForEach(MacroDefinition.starterTemplates()) { template in
                                Button {
                                    appState.addMacroTemplate(template)
                                } label: {
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack {
                                            Text(template.name)
                                                .font(.callout.weight(.semibold))
                                            Spacer()
                                            Text("\(template.steps.count)")
                                                .font(.caption2.monospacedDigit())
                                                .foregroundStyle(.secondary)
                                        }
                                        Text(MacrosStrings.text(.useTemplateButtonTitle))
                                            .font(.caption2)
                                            .foregroundStyle(Color.accentColor)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(8)
                                    .background(Color.secondary.opacity(0.08))
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(6)
                }

                if macroConfig.macros.isEmpty {
                    GroupBox {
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
                            GroupBox {
                                HStack(spacing: 12) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack(spacing: 6) {
                                            Text(macro.name)
                                                .font(.headline)
                                            if macro.isDangerous {
                                                Text(MacrosStrings.text(.dangerousMacroBadge))
                                                    .font(.caption2.weight(.semibold))
                                                    .padding(.horizontal, 6)
                                                    .padding(.vertical, 2)
                                                    .background(Color.orange.opacity(0.18))
                                                    .foregroundStyle(.orange)
                                                    .clipShape(Capsule())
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
                                        appState.deleteMacro(id: macro.id)
                                    } label: {
                                        Image(systemName: "trash")
                                    }
                                    .controlSize(.small)
                                }
                                .padding(4)
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
    }
}
