import SideClickCore
import SwiftUI

struct PointerSettingsView: View {
    @EnvironmentObject private var appState: AppState
    @State private var showAdvanced: Bool = false

    private var pointer: PointerConfig {
        appState.config.pointer
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(PointerStrings.text(.pointerHeaderTitle))
                            .font(.title2.weight(.semibold))
                        Text(PointerStrings.text(.pointerHeaderSubtitle))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        appState.resetPointerToDefaults()
                    } label: {
                        Label(PointerStrings.text(.resetToDefaultsTitle), systemImage: "arrow.counterclockwise")
                    }
                    .controlSize(.small)
                }

                GroupBox {
                    VStack(alignment: .leading, spacing: 12) {
                        Toggle(PointerStrings.text(.pointerEnableToggle), isOn: Binding(
                            get: { pointer.isEnabled },
                            set: { val in appState.updatePointer { $0.isEnabled = val } }
                        ))

                        Divider()

                        Text(PointerStrings.text(.presetsSectionTitle))
                            .font(.callout.weight(.medium))
                        HStack(spacing: 10) {
                            ForEach(PointerPreset.allCases) { preset in
                                Button {
                                    appState.applyPointerPreset(preset)
                                } label: {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(preset.localizedTitle())
                                            .font(.callout.weight(.semibold))
                                        Text(preset.localizedDescription())
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(2)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(8)
                                    .background(pointer.preset == preset ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.08))
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(6)
                }

                GroupBox {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(PointerStrings.text(.precisionModeSectionTitle))
                            .font(.headline)
                        Toggle(PointerStrings.text(.precisionModeToggle), isOn: Binding(
                            get: { pointer.sniperModeEnabled },
                            set: { val in appState.updatePointer { $0.sniperModeEnabled = val } }
                        ))
                        Text(PointerStrings.text(.precisionModeDesc))
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        if pointer.sniperModeEnabled {
                            HStack {
                                Text(PointerStrings.text(.slowdownAmountLabel))
                                Spacer()
                                Text("\(pointer.sniperReductionPercent)%")
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                            Slider(
                                value: Binding(
                                    get: { Double(pointer.sniperReductionPercent) },
                                    set: { val in appState.updatePointer { $0.sniperReductionPercent = Int(val.rounded()) } }
                                ),
                                in: 30...70,
                                step: 5
                            )
                        }
                    }
                    .padding(6)
                }

                DisclosureGroup(QuickWinsStrings.text(.advancedDisclosureHeader), isExpanded: $showAdvanced) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text(PointerStrings.text(.pointerSpeedLabel))
                            Spacer()
                            Text(String(format: "%.2fx", pointer.speedMultiplier))
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                        Slider(
                            value: Binding(
                                get: { pointer.speedMultiplier },
                                set: { val in appState.updatePointer { $0.speedMultiplier = val } }
                            ),
                            in: 0.25...3.0,
                            step: 0.05
                        )

                        Toggle(PointerStrings.text(.disableAccelerationToggle), isOn: Binding(
                            get: { pointer.disableAcceleration },
                            set: { val in appState.updatePointer { $0.disableAcceleration = val } }
                        ))
                        Text(PointerStrings.text(.disableAccelerationDesc))
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        if !pointer.disableAcceleration {
                            HStack {
                                Text(PointerStrings.text(.pointerAccelerationLabel))
                                Spacer()
                                Text(String(format: "%.2f", pointer.accelerationCurve))
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                            Slider(
                                value: Binding(
                                    get: { pointer.accelerationCurve },
                                    set: { val in appState.updatePointer { $0.accelerationCurve = val } }
                                ),
                                in: 0.0...3.0,
                                step: 0.05
                            )
                        }
                    }
                    .padding(.top, 8)
                }
                .padding(12)
                .background(.quaternary.opacity(0.3), in: RoundedRectangle(cornerRadius: 10))

                Label(PointerStrings.text(.externalMouseOnlyNotice), systemImage: "computermouse")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(20)
        }
    }
}
