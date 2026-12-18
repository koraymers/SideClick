import SideClickCore
import SwiftUI

struct GesturesSettingsView: View {
    @EnvironmentObject private var appState: AppState
    @State private var showAdvanced: Bool = false

    private var gestures: GestureConfig {
        appState.config.gestures
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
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

                    Button {
                        appState.resetGesturesToDefaults()
                    } label: {
                        Label(QuickWinsStrings.text(.resetToDefaultsTitle), systemImage: "arrow.counterclockwise")
                    }
                    .controlSize(.small)
                }

                GroupBox {
                    VStack(alignment: .leading, spacing: 10) {
                        Toggle(GesturesStrings.text(.enableGesturesTitle), isOn: Binding(
                            get: { gestures.isEnabled },
                            set: { enabled in appState.updateGestures { $0.isEnabled = enabled } }
                        ))
                        Text(GesturesStrings.text(.enableGesturesSubtitle))
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        Divider()

                        HStack(spacing: 10) {
                            Text(GesturesStrings.text(.presetsSectionTitle))
                                .font(.callout.weight(.medium))
                            Spacer()
                            Button(GesturesStrings.text(.spacesPresetTitle)) {
                                appState.updateGestures {
                                    $0.isEnabled = true
                                    $0.bindings = [GestureBinding.spacesPreset]
                                }
                            }
                            .controlSize(.small)
                            Button(GesturesStrings.text(.browserPresetTitle)) {
                                appState.updateGestures {
                                    $0.isEnabled = true
                                    $0.bindings = [GestureBinding.browserPreset]
                                }
                            }
                            .controlSize(.small)
                        }
                    }
                    .padding(6)
                }

                GroupBox {
                    VStack(alignment: .leading, spacing: 10) {
                        Toggle(GesturesStrings.text(.showCompassHUDTitle), isOn: Binding(
                            get: { gestures.showCompassHUD },
                            set: { val in appState.updateGestures { $0.showCompassHUD = val } }
                        ))
                        Toggle(GesturesStrings.text(.showMotionTrailTitle), isOn: Binding(
                            get: { gestures.showMotionTrail },
                            set: { val in appState.updateGestures { $0.showMotionTrail = val } }
                        ))
                        Divider()
                        Toggle(GesturesStrings.text(.autoScrollEnableTitle), isOn: Binding(
                            get: { gestures.autoScrollEnabled },
                            set: { val in appState.updateGestures { $0.autoScrollEnabled = val } }
                        ))
                        Text(GesturesStrings.text(.autoScrollSubtitle))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(6)
                }

                DisclosureGroup(QuickWinsStrings.text(.advancedDisclosureHeader), isExpanded: $showAdvanced) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text(GesturesStrings.text(.autoScrollSensitivityTitle))
                            Spacer()
                            Text(String(format: "%.1fx", gestures.autoScrollSensitivity))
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

                        Toggle(GesturesStrings.text(.dragScrollEnableTitle), isOn: Binding(
                            get: { gestures.dragScrollEnabled },
                            set: { val in appState.updateGestures { $0.dragScrollEnabled = val } }
                        ))
                        Text(GesturesStrings.text(.dragScrollSubtitle))
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        Toggle(GesturesStrings.text(.smoothSpacesTitle), isOn: Binding(
                            get: { gestures.smoothSpacesTransitionEnabled },
                            set: { val in appState.updateGestures { $0.smoothSpacesTransitionEnabled = val } }
                        ))
                    }
                    .padding(.top, 8)
                }
                .padding(12)
                .background(.quaternary.opacity(0.3), in: RoundedRectangle(cornerRadius: 10))
            }
            .padding(20)
        }
    }
}
