import SideClickCore
import SwiftUI

struct PointerSettingsView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    @State private var showAdvanced: Bool = false
    @State private var showResetConfirm: Bool = false

    private var pointer: PointerConfig {
        appState.config.pointer
    }

    private var tokens: SideClickTokens {
        SideClickTokens.resolve(
            theme: appState.config.theme,
            colorScheme: colorScheme,
            contrast: contrast
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SideClickTokens.Space.lg) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(PointerStrings.text(.pointerHeaderTitle))
                            .font(.title2.weight(.semibold))
                        Text(PointerStrings.text(.pointerHeaderSubtitle))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        showResetConfirm = true
                    } label: {
                        Label(PointerStrings.text(.resetToDefaultsTitle), systemImage: "arrow.counterclockwise")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .accessibilityHint(PointerStrings.text(.resetToDefaultsAccessibilityHint))
                }

                SCSectionCard(tokens: tokens, highlighted: pointer.isEnabled) {
                    Toggle(PointerStrings.text(.pointerEnableToggle), isOn: Binding(
                        get: { pointer.isEnabled },
                        set: { val in appState.updatePointer { $0.isEnabled = val } }
                    ))
                    .font(.headline)
                } content: {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(PointerStrings.text(.presetsSectionTitle))
                            .font(.callout.weight(.medium))

                        LazyVGrid(
                            columns: [GridItem(.adaptive(minimum: 150), spacing: 10)],
                            spacing: 10
                        ) {
                            ForEach(PointerPreset.allCases) { preset in
                                let isSelected = (pointer.preset == preset)
                                Button {
                                    appState.applyPointerPreset(preset)
                                } label: {
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack(spacing: 6) {
                                            Text(preset.localizedTitle())
                                                .font(.callout.weight(.semibold))
                                                .foregroundStyle(.primary)
                                                .lineLimit(1)
                                            Spacer()
                                            if isSelected {
                                                Image(systemName: "checkmark.circle.fill")
                                                    .font(.caption)
                                                    .foregroundStyle(tokens.accent)
                                                    .accessibilityHidden(true)
                                            }
                                        }
                                        Text(preset.localizedDescription())
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(2)
                                            .multilineTextAlignment(.leading)
                                    }
                                    .frame(maxWidth: .infinity, minHeight: 74, alignment: .topLeading)
                                    .padding(10)
                                    .background(
                                        RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous)
                                            .fill(isSelected ? tokens.accentSoft : tokens.surfaceControl)
                                    )
                                    .overlay {
                                        RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous)
                                            .strokeBorder(
                                                isSelected ? tokens.accent : tokens.borderSubtle,
                                                lineWidth: isSelected ? 1.5 : 1
                                            )
                                    }
                                }
                                .buttonStyle(.plain)
                                .help("\(preset.localizedTitle()) — \(preset.localizedDescription())")
                                .accessibilityElement(children: .combine)
                                .accessibilityLabel("\(preset.localizedTitle()), \(preset.localizedDescription())")
                                .accessibilityAddTraits(isSelected ? .isSelected : [])
                            }
                        }
                    }
                }

                SCSectionCard(tokens: tokens, highlighted: pointer.sniperModeEnabled) {
                    Text(PointerStrings.text(.precisionModeSectionTitle))
                        .font(.headline)
                } content: {
                    VStack(alignment: .leading, spacing: 10) {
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
                                    .font(.callout.monospacedDigit())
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
                            .tint(tokens.accent)
                            .accessibilityLabel(PointerStrings.text(.slowdownAmountLabel))
                            .accessibilityValue(PointerStrings.slowdownSummary(reductionPercent: pointer.sniperReductionPercent))
                            .accessibilityHint(PointerStrings.text(.slowdownAmountAccessibilityHint))
                        }
                    }
                }

                SCSectionCard(tokens: tokens) {
                    DisclosureGroup(QuickWinsStrings.text(.advancedDisclosureHeader), isExpanded: $showAdvanced) {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text(PointerStrings.text(.pointerSpeedLabel))
                                Spacer()
                                Text(pointer.speedMultiplier.formatted(.number.precision(.fractionLength(2))) + "×")
                                    .font(.callout.monospacedDigit())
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
                            .tint(tokens.accent)
                            .accessibilityLabel(PointerStrings.text(.pointerSpeedLabel))
                            .accessibilityValue(pointer.speedMultiplier.formatted(.number.precision(.fractionLength(2))) + "×")
                            .accessibilityHint(PointerStrings.text(.pointerSpeedAccessibilityHint))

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
                                    Text(pointer.accelerationCurve.formatted(.number.precision(.fractionLength(2))))
                                        .font(.callout.monospacedDigit())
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
                                .tint(tokens.accent)
                                .accessibilityLabel(PointerStrings.text(.pointerAccelerationLabel))
                                .accessibilityValue(pointer.accelerationCurve.formatted(.number.precision(.fractionLength(2))))
                                .accessibilityHint(PointerStrings.text(.pointerAccelerationAccessibilityHint))
                            }
                        }
                        .padding(.top, 8)
                    }
                    .font(.headline)
                }

                Label(PointerStrings.text(.externalMouseOnlyNotice), systemImage: "computermouse")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(SideClickTokens.Space.lg)
        }
        .confirmationDialog(
            PointerStrings.text(.resetToDefaultsTitle),
            isPresented: $showResetConfirm,
            titleVisibility: .visible
        ) {
            Button(PointerStrings.text(.resetToDefaultsTitle), role: .destructive) {
                appState.resetPointerToDefaults()
            }
            Button(L10n.text(.cancel), role: .cancel) {}
        }
    }
}
