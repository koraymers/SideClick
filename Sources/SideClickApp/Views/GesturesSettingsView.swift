import SideClickCore
import SwiftUI

struct GesturesSettingsView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var showAdvanced: Bool = false
    @State private var showResetConfirm: Bool = false
    @State private var pendingPreset: GestureBinding?

    private var gestures: GestureConfig {
        appState.config.gestures
    }

    private var tokens: SideClickTokens {
        SideClickTokens.resolve(theme: appState.config.theme, colorScheme: colorScheme, contrast: contrast)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SideClickTokens.Space.lg) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(GesturesStrings.text(.tabTitle))
                            .font(.title2.weight(.semibold))
                        Text(GesturesStrings.text(.tabSubtitle))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        appState.previewGestureCompass()
                    } label: {
                        Label(CompassHUDStrings.text(.previewCompass), systemImage: "safari")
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
                    VStack(alignment: .leading, spacing: SideClickTokens.Space.md) {
                        Toggle(GesturesStrings.text(.enableGesturesTitle), isOn: Binding(
                            get: { gestures.isEnabled },
                            set: { enabled in appState.updateGestures { $0.isEnabled = enabled } }
                        ))
                        Text(GesturesStrings.text(.enableGesturesSubtitle))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)

                        HStack(spacing: 10) {
                            Text(GesturesStrings.text(.presetsSectionTitle))
                                .font(.callout.weight(.medium))
                            Spacer()
                            Button(GesturesStrings.text(.spacesPresetTitle)) {
                                if gestures.bindings.isEmpty {
                                    appState.updateGestures {
                                        $0.isEnabled = true
                                        $0.bindings = [GestureBinding.spacesPreset]
                                    }
                                } else {
                                    pendingPreset = GestureBinding.spacesPreset
                                }
                            }
                            .controlSize(.small)
                            Button(GesturesStrings.text(.browserPresetTitle)) {
                                if gestures.bindings.isEmpty {
                                    appState.updateGestures {
                                        $0.isEnabled = true
                                        $0.bindings = [GestureBinding.browserPreset]
                                    }
                                } else {
                                    pendingPreset = GestureBinding.browserPreset
                                }
                            }
                            .controlSize(.small)
                        }
                    }
                }

                SCSectionCard(tokens: tokens) {
                    VStack(alignment: .leading, spacing: SideClickTokens.Space.md) {
                        Toggle(GesturesStrings.text(.showCompassHUDTitle), isOn: Binding(
                            get: { gestures.showCompassHUD },
                            set: { val in appState.updateGestures { $0.showCompassHUD = val } }
                        ))
                        Toggle(GesturesStrings.text(.showMotionTrailTitle), isOn: Binding(
                            get: { gestures.showMotionTrail },
                            set: { val in appState.updateGestures { $0.showMotionTrail = val } }
                        ))
                        Toggle(GesturesStrings.text(.autoScrollEnableTitle), isOn: Binding(
                            get: { gestures.autoScrollEnabled },
                            set: { val in appState.updateGestures { $0.autoScrollEnabled = val } }
                        ))
                        Text(GesturesStrings.text(.autoScrollSubtitle))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                SCSectionCard(tokens: tokens) {
                    DisclosureGroup(QuickWinsStrings.text(.advancedDisclosureHeader), isExpanded: $showAdvanced) {
                        VStack(alignment: .leading, spacing: 12) {
                            let formattedSensitivity = "\(gestures.autoScrollSensitivity.formatted(.number.precision(.fractionLength(1))))×"
                            HStack {
                                Text(GesturesStrings.text(.autoScrollSensitivityTitle))
                                Spacer()
                                Text(formattedSensitivity)
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                            Slider(
                                value: Binding(
                                    get: { gestures.autoScrollSensitivity },
                                    set: { val in appState.updateGestures { $0.autoScrollSensitivity = val } }
                                ),
                                in: 0.4...2.5,
                                step: 0.1
                            )
                            .accessibilityLabel(GesturesStrings.text(.autoScrollSensitivityTitle))
                            .accessibilityValue(formattedSensitivity)

                            Toggle(GesturesStrings.text(.dragScrollEnableTitle), isOn: Binding(
                                get: { gestures.dragScrollEnabled },
                                set: { val in appState.updateGestures { $0.dragScrollEnabled = val } }
                            ))
                            Text(GesturesStrings.text(.dragScrollSubtitle))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)

                            Toggle(GesturesStrings.text(.smoothSpacesTitle), isOn: Binding(
                                get: { gestures.smoothSpacesTransitionEnabled },
                                set: { val in appState.updateGestures { $0.smoothSpacesTransitionEnabled = val } }
                            ))
                        }
                        .padding(.top, 8)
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
                appState.resetGesturesToDefaults()
            }
            Button(L10n.text(.cancel), role: .cancel) {}
        }
        .confirmationDialog(
            L10n.text(.presetConfirmTitle),
            isPresented: Binding(
                get: { pendingPreset != nil },
                set: { if !$0 { pendingPreset = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button(L10n.text(.editorReplaceConflictingShortcut), role: .destructive) {
                if let preset = pendingPreset {
                    appState.updateGestures {
                        $0.isEnabled = true
                        $0.bindings = [preset]
                    }
                }
                pendingPreset = nil
            }
            Button(L10n.text(.cancel), role: .cancel) {
                pendingPreset = nil
            }
        }
    }
}
