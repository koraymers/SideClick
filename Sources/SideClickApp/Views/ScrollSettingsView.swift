import SideClickCore
import SwiftUI

struct ScrollSettingsView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    @State private var isAdvancedExpanded: Bool = false
    @State private var isCustomPresetSelected: Bool = false
    @State private var showResetConfirm: Bool = false

    private var scroll: ScrollConfig {
        appState.config.scroll
    }

    private var theme: ThemeConfig {
        appState.config.theme
    }

    private var tokens: SideClickTokens {
        SideClickTokens.resolve(theme: theme, colorScheme: colorScheme, contrast: contrast)
    }

    private var matchedPredefinedPreset: ScrollPreset? {
        ScrollPreset.allCases.first { $0.matches(scroll) }
    }

    private var isCustomModeActive: Bool {
        isCustomPresetSelected || matchedPredefinedPreset == nil
    }

    private var readoutForegroundStyle: Color {
        contrast == .increased ? .primary : .secondary
    }

    private var readoutBadgeFill: Color {
        tokens.surfaceControl
    }

    private var readoutBadgeStroke: Color {
        tokens.borderSubtle
    }

    private func performAnimated(_ updates: () -> Void) {
        if reduceMotion {
            updates()
        } else {
            withAnimation(.easeInOut(duration: 0.22)) {
                updates()
            }
        }
    }

    var body: some View {
        Form {
            // Quick Scroll Presets (Default, iPhone Feel, Trackpad Smooth, Fast, Classic + Custom)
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
                    .foregroundStyle(readoutForegroundStyle)
            }

            // Progressive disclosure for all numeric scroll tuning sliders (US-3.1)
            Section {
                DisclosureGroup(
                    isExpanded: Binding(
                        get: { isAdvancedExpanded },
                        set: { expanded in
                            performAnimated {
                                isAdvancedExpanded = expanded
                            }
                        }
                    )
                ) {
                    advancedPhysicsSliders
                        .padding(.top, 10)
                        .padding(.bottom, 4)
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "slider.horizontal.3")
                            .font(.callout)
                            .foregroundStyle(theme.accentColor.swiftUIColor)
                            .accessibilityHidden(true)

                        Text(QuickWinsStrings.text(.advancedDisclosureHeader))
                            .font(.headline)
                            .foregroundStyle(.primary)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(QuickWinsStrings.text(.advancedDisclosureHeader))
                    .accessibilityHint(QuickWinsStrings.text(.advancedDisclosureAccessibilityHint))
                }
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
                    .foregroundStyle(readoutForegroundStyle)
            }

            Section {
                HStack {
                    Button {
                        appState.selectedTab = .monitor
                    } label: {
                        Label(L10n.text(.scrollTestInMonitor), systemImage: "waveform.path.ecg")
                    }

                    Spacer()

                    Button {
                        showResetConfirm = true
                    } label: {
                        Label(
                            QuickWinsStrings.text(.resetToDefaultsTitle),
                            systemImage: "arrow.counterclockwise"
                        )
                    }
                    .accessibilityLabel(QuickWinsStrings.text(.resetToDefaultsAccessibilityLabel))
                    .accessibilityHint(QuickWinsStrings.text(.resetToDefaultsAccessibilityHint))
                }
            }

            // Phase 4: US-9.1–9.8 Advanced Scroll Filters & US-10.1–10.2 Tilt / Screen-Edge Scroll (all default OFF)
            Section(AdvancedScrollStrings.text(.sectionTitle)) {
                Toggle(AdvancedScrollStrings.text(.endOfPageBounceTitle), isOn: Binding(
                    get: { appState.config.advancedScroll.endOfPageBounceEnabled },
                    set: { val in appState.updateAdvancedScroll { $0.endOfPageBounceEnabled = val } }
                ))
                Toggle(AdvancedScrollStrings.text(.instantGlideStopTitle), isOn: Binding(
                    get: { appState.config.advancedScroll.glideStopOnDirectionChangeEnabled },
                    set: { val in appState.updateAdvancedScroll { $0.glideStopOnDirectionChangeEnabled = val } }
                ))
                Toggle(AdvancedScrollStrings.text(.remoteDesktopGuardTitle), isOn: Binding(
                    get: { appState.config.advancedScroll.remoteDesktopDoubleReversalGuardEnabled },
                    set: { val in appState.updateAdvancedScroll { $0.remoteDesktopDoubleReversalGuardEnabled = val } }
                ))
                Toggle(AdvancedScrollStrings.text(.ignoreAutomatedScrollTitle), isOn: Binding(
                    get: { appState.config.advancedScroll.ignoreSyntheticScrollEnabled },
                    set: { val in appState.updateAdvancedScroll { $0.ignoreSyntheticScrollEnabled = val } }
                ))
                Toggle(AdvancedScrollStrings.text(.stickyScrollModifiersTitle), isOn: Binding(
                    get: { appState.config.advancedScroll.stickyScrollModifiersEnabled },
                    set: { val in appState.updateAdvancedScroll { $0.stickyScrollModifiersEnabled = val } }
                ))
                Toggle(AdvancedScrollStrings.text(.commandScrollPinchZoomTitle), isOn: Binding(
                    get: { appState.config.advancedScroll.commandScrollPinchZoomEnabled },
                    set: { val in appState.updateAdvancedScroll { $0.commandScrollPinchZoomEnabled = val } }
                ))
                Toggle(AdvancedScrollStrings.text(.reversePulseFilterTitle), isOn: Binding(
                    get: { appState.config.advancedScroll.reversePulseFilterEnabled },
                    set: { val in appState.updateAdvancedScroll { $0.reversePulseFilterEnabled = val } }
                ))
            }

            Section(TiltEdgeStrings.text(.screenEdgeSectionTitle)) {
                Toggle(TiltEdgeStrings.text(.tiltWheelEnableTitle), isOn: Binding(
                    get: { appState.config.horizontalTilt.isEnabled },
                    set: { val in appState.updateHorizontalTilt { $0.isEnabled = val } }
                ))
                Toggle(TiltEdgeStrings.text(.screenEdgeEnableTitle), isOn: Binding(
                    get: { appState.config.screenEdgeScroll.isEnabled },
                    set: { val in appState.updateScreenEdgeScroll { $0.isEnabled = val } }
                ))
                if appState.config.screenEdgeScroll.isEnabled {
                    Toggle(TiltEdgeStrings.text(.menuBarScrollBrightnessTitle), isOn: Binding(
                        get: { appState.config.screenEdgeScroll.menuBarScrollBrightness },
                        set: { val in appState.updateScreenEdgeScroll { $0.menuBarScrollBrightness = val } }
                    ))
                    Toggle(TiltEdgeStrings.text(.leftEdgeScrollVolumeTitle), isOn: Binding(
                        get: { appState.config.screenEdgeScroll.leftEdgeScrollVolume },
                        set: { val in appState.updateScreenEdgeScroll { $0.leftEdgeScrollVolume = val } }
                    ))
                    Toggle(TiltEdgeStrings.text(.rightEdgeScrollVolumeTitle), isOn: Binding(
                        get: { appState.config.screenEdgeScroll.rightEdgeScrollVolume },
                        set: { val in appState.updateScreenEdgeScroll { $0.rightEdgeScrollVolume = val } }
                    ))
                    Toggle(TiltEdgeStrings.text(.disableInFullscreenTitle), isOn: Binding(
                        get: { appState.config.screenEdgeScroll.disableInFullscreen },
                        set: { val in appState.updateScreenEdgeScroll { $0.disableInFullscreen = val } }
                    ))
                }
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .onAppear {
            let isCustom = (matchedPredefinedPreset == nil)
            isCustomPresetSelected = isCustom
            isAdvancedExpanded = isCustom
        }
        .confirmationDialog(
            QuickWinsStrings.text(.resetToDefaultsTitle),
            isPresented: $showResetConfirm,
            titleVisibility: .visible
        ) {
            Button(QuickWinsStrings.text(.resetToDefaultsTitle), role: .destructive) {
                performAnimated {
                    isCustomPresetSelected = false
                    isAdvancedExpanded = false
                }
                appState.resetScrollDefaults()
                appState.resetAdvancedScrollAndEdgeDefaults()
            }
            Button(L10n.text(.cancel), role: .cancel) {}
        }
    }

    @ViewBuilder
    private var advancedPhysicsSliders: some View {
        let safeStep = ConfigStore.clampFinite(
            scroll.step,
            to: 10.0...100.0,
            default: ScrollPreset.iphoneWeighted.step
        )
        let roundedStep = Int(safeStep.rounded())
        let safeSpeed = ConfigStore.clampFinite(
            scroll.speed,
            to: 1.0...10.0,
            default: ScrollPreset.iphoneWeighted.speed
        )
        let safeDuration = ConfigStore.clampFinite(
            scroll.duration,
            to: 0.5...5.0,
            default: ScrollPreset.iphoneWeighted.duration
        )
        let safeDashMultiplier = ConfigStore.clampFinite(
            scroll.dashMultiplier,
            to: 1.5...8.0,
            default: 3.0
        )

        VStack(alignment: .leading, spacing: 14) {
            if !scroll.smoothScrollEnabled {
                Text(QuickWinsStrings.text(.advancedSmoothDisabledHint))
                    .font(.caption)
                    .foregroundStyle(readoutForegroundStyle)
                    .fixedSize(horizontal: false, vertical: true)
            }

            advancedSliderRow(
                title: L10n.text(.scrollStep),
                readout: "\(roundedStep) px",
                accessibilityValue: QuickWinsStrings.stepAccessibilityValue(roundedStep),
                accessibilityHint: QuickWinsStrings.text(.sliderStepAccessibilityHint),
                value: Binding(
                    get: { safeStep },
                    set: { value in
                        appState.updateScrollConfig {
                            $0.step = ConfigStore.clampFinite(
                                value,
                                to: 10.0...100.0,
                                default: ScrollPreset.iphoneWeighted.step
                            )
                        }
                    }
                ),
                range: 10...100,
                step: 1,
                isDisabled: !scroll.smoothScrollEnabled
            )

            advancedSliderRow(
                title: L10n.text(.scrollSpeed),
                readout: safeSpeed.formatted(.number.precision(.fractionLength(1))) + "×",
                accessibilityValue: QuickWinsStrings.multiplierAccessibilityValue(safeSpeed),
                accessibilityHint: QuickWinsStrings.text(.sliderSpeedAccessibilityHint),
                value: Binding(
                    get: { safeSpeed },
                    set: { value in
                        appState.updateScrollConfig {
                            $0.speed = ConfigStore.clampFinite(
                                value,
                                to: 1.0...10.0,
                                default: ScrollPreset.iphoneWeighted.speed
                            )
                        }
                    }
                ),
                range: 1.0...10.0,
                step: 0.2,
                isDisabled: !scroll.smoothScrollEnabled
            )

            advancedSliderRow(
                title: L10n.text(.scrollDuration),
                readout: safeDuration.formatted(.number.precision(.fractionLength(1))),
                accessibilityValue: safeDuration.formatted(.number.precision(.fractionLength(1))),
                accessibilityHint: QuickWinsStrings.text(.sliderDurationAccessibilityHint),
                value: Binding(
                    get: { safeDuration },
                    set: { value in
                        appState.updateScrollConfig {
                            $0.duration = ConfigStore.clampFinite(
                                value,
                                to: 0.5...5.0,
                                default: ScrollPreset.iphoneWeighted.duration
                            )
                        }
                    }
                ),
                range: 0.5...5.0,
                step: 0.1,
                isDisabled: !scroll.smoothScrollEnabled
            )

            Divider()

            if scroll.dashKey == .none {
                Text(QuickWinsStrings.text(.advancedDashDisabledHint))
                    .font(.caption)
                    .foregroundStyle(readoutForegroundStyle)
                    .fixedSize(horizontal: false, vertical: true)
            }

            advancedSliderRow(
                title: L10n.text(.scrollDashMultiplier),
                readout: safeDashMultiplier.formatted(.number.precision(.fractionLength(1))) + "×",
                accessibilityValue: QuickWinsStrings.multiplierAccessibilityValue(safeDashMultiplier),
                accessibilityHint: QuickWinsStrings.text(.sliderDashMultiplierAccessibilityHint),
                value: Binding(
                    get: { safeDashMultiplier },
                    set: { value in
                        appState.updateScrollConfig {
                            $0.dashMultiplier = ConfigStore.clampFinite(
                                value,
                                to: 1.5...8.0,
                                default: 3.0
                            )
                        }
                    }
                ),
                range: 1.5...8.0,
                step: 0.5,
                isDisabled: scroll.dashKey == .none
            )
        }
    }

    private func advancedSliderRow(
        title: String,
        readout: String,
        accessibilityValue: String,
        accessibilityHint: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        step: Double,
        isDisabled: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title)
                    .foregroundStyle(.primary)

                Spacer()

                Text(readout)
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(readoutForegroundStyle)
                    .lineLimit(1)
                    .frame(minWidth: 62, alignment: .trailing)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(readoutBadgeFill, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .stroke(readoutBadgeStroke, lineWidth: contrast == .increased ? 1.25 : 0.75)
                    }
            }
            .accessibilityHidden(true)

            Slider(value: value, in: range, step: step)
                .accessibilityLabel(title)
                .accessibilityValue(accessibilityValue)
                .accessibilityHint(accessibilityHint)
        }
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.55 : 1.0)
    }

    private func scrollPresetCard(_ preset: ScrollPreset) -> some View {
        let isSelected = !isCustomPresetSelected && preset.matches(scroll)
        let accent = theme.accentColor.swiftUIColor

        return Button {
            performAnimated {
                isCustomPresetSelected = false
                isAdvancedExpanded = false
            }
            appState.applyScrollPreset(preset)
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Image(systemName: preset.sfSymbolName)
                        .font(.callout)
                        .foregroundStyle(isSelected ? accent : readoutForegroundStyle)
                        .accessibilityHidden(true)
                    Spacer()
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(accent)
                            .accessibilityHidden(true)
                    }
                }

                Text(preset.title)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Text(preset.subtitle)
                    .font(.caption)
                    .foregroundStyle(readoutForegroundStyle)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            .padding(10)
            .frame(maxWidth: .infinity, minHeight: 82, alignment: .topLeading)
            .frostedCard(theme: theme, highlighted: isSelected)
            .overlay {
                if contrast == .increased {
                    RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous)
                        .stroke(
                            isSelected ? accent : Color(nsColor: .separatorColor),
                            lineWidth: isSelected ? 2 : 1.25
                        )
                }
            }
        }
        .buttonStyle(.plain)
        .help("\(preset.title) — \(preset.subtitle)")
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(preset.title), \(preset.subtitle)")
        .accessibilityValue(isSelected ? QuickWinsStrings.text(.presetSelectedAccessibilityValue) : "")
        .accessibilityHint(QuickWinsStrings.text(.presetCardAccessibilityHint))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var customScrollPresetCard: some View {
        let isSelected = isCustomModeActive
        let accent = theme.accentColor.swiftUIColor
        let title = L10n.text(.scrollPresetCustomTitle)
        let subtitle = L10n.text(.scrollPresetCustomDesc)

        return Button {
            performAnimated {
                isCustomPresetSelected = true
                isAdvancedExpanded = true
            }
            if !scroll.smoothScrollEnabled {
                appState.updateScrollConfig { $0.smoothScrollEnabled = true }
            }
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.callout)
                        .foregroundStyle(isSelected ? accent : readoutForegroundStyle)
                        .accessibilityHidden(true)
                    Spacer()
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(accent)
                            .accessibilityHidden(true)
                    }
                }

                Text(title)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(readoutForegroundStyle)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            .padding(10)
            .frame(maxWidth: .infinity, minHeight: 82, alignment: .topLeading)
            .frostedCard(theme: theme, highlighted: isSelected)
            .overlay {
                if contrast == .increased {
                    RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous)
                        .stroke(
                            isSelected ? accent : Color(nsColor: .separatorColor),
                            lineWidth: isSelected ? 2 : 1.25
                        )
                }
            }
        }
        .buttonStyle(.plain)
        .help("\(title) — \(subtitle)")
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title), \(subtitle)")
        .accessibilityValue(isSelected ? QuickWinsStrings.text(.presetSelectedAccessibilityValue) : "")
        .accessibilityHint(QuickWinsStrings.text(.presetCardAccessibilityHint))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
