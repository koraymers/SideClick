import SideClickCore
import SwiftUI

struct ScrollSettingsView: View {
    @EnvironmentObject private var appState: AppState
    @State private var isCustomPresetExpanded: Bool = false

    private var scroll: ScrollConfig {
        appState.config.scroll
    }

    private var theme: ThemeConfig {
        appState.config.theme
    }

    private var matchedPredefinedPreset: ScrollPreset? {
        ScrollPreset.allCases.first { $0.matches(scroll) }
    }

    private var isCustomModeActive: Bool {
        isCustomPresetExpanded || matchedPredefinedPreset == nil
    }

    var body: some View {
        Form {
            // Hızlı Kaydırma Profilleri (Default, iPhone gibi ağır, Trackpad akıcı, Hızlı, Klasik + Custom)
            Section(L10n.text(.scrollPresetsSectionTitle)) {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 135), spacing: 10)],
                    spacing: 10
                ) {
                    ForEach(ScrollPreset.allCases) { preset in
                        scrollPresetCard(preset)
                    }
                    customScrollPresetCard
                }
                .padding(.vertical, 4)
            }

            Section {
                Toggle(L10n.text(.scrollSmoothToggle), isOn: Binding(
                    get: { scroll.smoothScrollEnabled },
                    set: { value in appState.updateScrollConfig { $0.smoothScrollEnabled = value } }
                ))

                Toggle(L10n.text(.scrollReverseToggle), isOn: Binding(
                    get: { scroll.reverseScrollEnabled },
                    set: { value in appState.updateScrollConfig { $0.reverseScrollEnabled = value } }
                ))

                Toggle(L10n.text(.scrollReverseHorizontalToggle), isOn: Binding(
                    get: { scroll.reverseHorizontalEnabled },
                    set: { value in appState.updateScrollConfig { $0.reverseHorizontalEnabled = value } }
                ))

                Toggle(L10n.text(.scrollBlockHorizontalToggle), isOn: Binding(
                    get: { scroll.blockHorizontalEnabled },
                    set: { value in appState.updateScrollConfig { $0.blockHorizontalEnabled = value } }
                ))
            } header: {
                Text(L10n.text(.scrollSectionBasic))
            } footer: {
                Text(L10n.text(.scrollSectionBasicFooter))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if isCustomModeActive {
                Section(L10n.text(.scrollSectionPhysics)) {
                    let safeStep = ConfigStore.clampFinite(scroll.step, to: 10.0...100.0, default: ScrollPreset.iphoneWeighted.step)
                    let safeSpeed = ConfigStore.clampFinite(scroll.speed, to: 1.0...10.0, default: ScrollPreset.iphoneWeighted.speed)
                    let safeDuration = ConfigStore.clampFinite(scroll.duration, to: 0.5...5.0, default: ScrollPreset.iphoneWeighted.duration)

                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(L10n.text(.scrollStep))
                            Spacer()
                            Text("\(Int(safeStep.rounded())) px")
                                .font(.callout.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        Slider(
                            value: Binding(
                                get: { safeStep },
                                set: { value in appState.updateScrollConfig { $0.step = ConfigStore.clampFinite(value, to: 10.0...100.0, default: ScrollPreset.iphoneWeighted.step) } }
                            ),
                            in: 10...100,
                            step: 1
                        )
                    }
                    .disabled(!scroll.smoothScrollEnabled)

                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(L10n.text(.scrollSpeed))
                            Spacer()
                            Text(String(format: "%.1fx", safeSpeed))
                                .font(.callout.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        Slider(
                            value: Binding(
                                get: { safeSpeed },
                                set: { value in appState.updateScrollConfig { $0.speed = ConfigStore.clampFinite(value, to: 1.0...10.0, default: ScrollPreset.iphoneWeighted.speed) } }
                            ),
                            in: 1.0...10.0,
                            step: 0.2
                        )
                    }
                    .disabled(!scroll.smoothScrollEnabled)

                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(L10n.text(.scrollDuration))
                            Spacer()
                            Text(String(format: "%.1f", safeDuration))
                                .font(.callout.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        Slider(
                            value: Binding(
                                get: { safeDuration },
                                set: { value in appState.updateScrollConfig { $0.duration = ConfigStore.clampFinite(value, to: 0.5...5.0, default: ScrollPreset.iphoneWeighted.duration) } }
                            ),
                            in: 0.5...5.0,
                            step: 0.1
                        )
                    }
                    .disabled(!scroll.smoothScrollEnabled)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            Section {
                Picker(L10n.text(.scrollToggleHorizontalKey), selection: Binding(
                    get: { scroll.horizontalToggleKey },
                    set: { value in appState.updateScrollConfig { $0.horizontalToggleKey = value } }
                )) {
                    ForEach(ScrollModifierKey.allCases) { key in
                        Text(key.title).tag(key)
                    }
                }

                Picker(L10n.text(.scrollDashKey), selection: Binding(
                    get: { scroll.dashKey },
                    set: { value in appState.updateScrollConfig { $0.dashKey = value } }
                )) {
                    ForEach(ScrollModifierKey.allCases) { key in
                        Text(key.title).tag(key)
                    }
                }

                if scroll.dashKey != .none {
                    let safeDashMultiplier = ConfigStore.clampFinite(scroll.dashMultiplier, to: 1.5...8.0, default: 3.0)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(L10n.text(.scrollDashMultiplier))
                            Spacer()
                            Text(String(format: "%.1fx", safeDashMultiplier))
                                .font(.callout.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        Slider(
                            value: Binding(
                                get: { safeDashMultiplier },
                                set: { value in appState.updateScrollConfig { $0.dashMultiplier = ConfigStore.clampFinite(value, to: 1.5...8.0, default: 3.0) } }
                            ),
                            in: 1.5...8.0,
                            step: 0.5
                        )
                    }
                }

                Picker(L10n.text(.scrollBlockSmoothKey), selection: Binding(
                    get: { scroll.blockSmoothKey },
                    set: { value in appState.updateScrollConfig { $0.blockSmoothKey = value } }
                )) {
                    ForEach(ScrollModifierKey.allCases) { key in
                        Text(key.title).tag(key)
                    }
                }
            } header: {
                Text(L10n.text(.scrollSectionHotkeys))
            } footer: {
                Text(L10n.text(.scrollSectionHotkeysFooter))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                HStack {
                    Button {
                        appState.selectedTab = .monitor
                    } label: {
                        Label(L10n.text(.scrollTestInMonitor), systemImage: "waveform.path.ecg")
                    }

                    Spacer()

                    Button(L10n.text(.scrollResetDefaults)) {
                        withAnimation(.easeInOut(duration: 0.22)) {
                            isCustomPresetExpanded = false
                        }
                        appState.resetScrollDefaults()
                    }
                }
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .animation(.easeInOut(duration: 0.22), value: isCustomModeActive)
        .onAppear {
            isCustomPresetExpanded = (matchedPredefinedPreset == nil)
        }
    }

    private func scrollPresetCard(_ preset: ScrollPreset) -> some View {
        let isSelected = !isCustomPresetExpanded && preset.matches(scroll)
        let accent = theme.accentColor.swiftUIColor

        return Button {
            withAnimation(.easeInOut(duration: 0.22)) {
                isCustomPresetExpanded = false
            }
            appState.applyScrollPreset(preset)
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Image(systemName: preset.sfSymbolName)
                        .font(.callout)
                        .foregroundStyle(isSelected ? accent : .secondary)
                    Spacer()
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(accent)
                    }
                }

                Text(preset.title)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Text(preset.subtitle)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            .padding(10)
            .frame(maxWidth: .infinity, minHeight: 78, alignment: .topLeading)
            .frostedCard(theme: theme, highlighted: isSelected)
        }
        .buttonStyle(.plain)
    }

    private var customScrollPresetCard: some View {
        let isSelected = isCustomModeActive
        let accent = theme.accentColor.swiftUIColor

        return Button {
            withAnimation(.easeInOut(duration: 0.22)) {
                isCustomPresetExpanded = true
            }
            if !scroll.smoothScrollEnabled {
                appState.updateScrollConfig { $0.smoothScrollEnabled = true }
            }
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.callout)
                        .foregroundStyle(isSelected ? accent : .secondary)
                    Spacer()
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(accent)
                    }
                }

                Text(L10n.text(.scrollPresetCustomTitle))
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Text(L10n.text(.scrollPresetCustomDesc))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            .padding(10)
            .frame(maxWidth: .infinity, minHeight: 78, alignment: .topLeading)
            .frostedCard(theme: theme, highlighted: isSelected)
        }
        .buttonStyle(.plain)
    }
}
