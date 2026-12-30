import AppKit
import SideClickCore
import SwiftUI

private enum ScrollDirectionOption: String, CaseIterable, Identifiable, Hashable {
    case natural
    case classic
    var id: String { rawValue }
    var title: String {
        switch self {
        case .natural: return StudioV2Strings.text(.directionNatural)
        case .classic: return StudioV2Strings.text(.directionClassic)
        }
    }
}

/// SideClick v2.0 Studio Workspace 2: Point & Scroll (Screen 04 — 1:1 with `code.js`).
/// ZERO `Form {}`: calm 2-column Logi Options+ studio grid (`Pointing` | `Scrolling`)
/// with thin sliders, inline dropdowns, recessed Live Scroll Test pad, and collapsed `Advanced` disclosure.
struct PointAndScrollWorkspaceView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.openWindow) private var openWindow
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var isAdvancedExpanded: Bool = false

    private var tokens: SideClickTokens {
        SideClickTokens.resolve(theme: appState.config.theme, colorScheme: colorScheme, contrast: contrast)
    }

    private var scroll: ScrollConfig { appState.config.scroll }
    private var pointer: PointerConfig { appState.config.pointer }

    private var matchedScrollPreset: ScrollPreset? {
        ScrollPreset.allCases.first { $0.matches(scroll) }
    }

    private var directionSelection: Binding<ScrollDirectionOption> {
        Binding(
            get: { scroll.reverseScrollEnabled ? .natural : .classic },
            set: { opt in
                appState.updateScrollConfig { $0.reverseScrollEnabled = (opt == .natural) }
            }
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                SCWorkspaceHeader(
                    title: StudioV2Strings.text(.wsPointAndScroll),
                    subtitle: StudioV2Strings.text(.wsPointAndScrollSubtitle),
                    tokens: tokens
                ) {
                    Button {
                        appState.resetScrollDefaults()
                        appState.resetPointerToDefaults()
                    } label: {
                        Label(StudioV2Strings.text(.resetDefaults), systemImage: "arrow.counterclockwise")
                    }
                    .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
                }

                // Calm 2-Column Studio Grid (Pointing | Scrolling)
                HStack(alignment: .top, spacing: 24) {
                    pointingCard
                        .frame(maxWidth: .infinity)
                    scrollingCard
                        .frame(maxWidth: .infinity)
                }

                // Collapsed Progressive Disclosure (`Advanced`)
                advancedDisclosure
            }
            .padding(.horizontal, 36)
            .padding(.top, 24)
            .padding(.bottom, 28)
            .frame(maxWidth: 920)
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - Left Card: POINTING

    private var pointingCard: some View {
        SCSectionCard(tokens: tokens, padding: 22) {
            VStack(alignment: .leading, spacing: 14) {
                SCSectionOverline(title: StudioV2Strings.text(.pointingSection), tokens: tokens)

                SCThinSliderRow(
                    title: PointerStrings.text(.pointerSpeedLabel),
                    valueText: String(format: "%.2f×", pointer.speedMultiplier),
                    value: Binding(
                        get: { pointer.speedMultiplier },
                        set: { val in
                            appState.updatePointer {
                                $0.isEnabled = true
                                $0.speedMultiplier = val
                            }
                        }
                    ),
                    range: PointerConfig.speedMultiplierRange,
                    step: 0.05,
                    tokens: tokens
                )

                SCHairlineDivider(tokens: tokens)

                SCSettingRow(
                    title: PointerStrings.text(.disableAccelerationToggle),
                    subtitle: PointerStrings.text(.disableAccelerationDesc),
                    tokens: tokens
                ) {
                    Menu {
                        Button(PointerStrings.text(.presetMacDefaultTitle)) {
                            appState.applyPointerPreset(.macDefault)
                        }
                        Button(PointerStrings.text(.presetLikeWindowsTitle)) {
                            appState.applyPointerPreset(.likeWindows)
                        }
                        Button(PointerStrings.text(.presetPrecisionTitle)) {
                            appState.applyPointerPreset(.precisionNoAccel)
                        }
                    } label: {
                        SCInlineDropdownLabel(
                            value: pointer.disableAcceleration ? PointerStrings.text(.presetPrecisionTitle) : pointer.preset.title,
                            tokens: tokens
                        )
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                }

                SCHairlineDivider(tokens: tokens)

                SCSettingRow(
                    title: PointerStrings.text(.precisionModeToggle),
                    subtitle: PointerStrings.text(.precisionModeDesc),
                    tokens: tokens
                ) {
                    Toggle("", isOn: Binding(
                        get: { pointer.sniperModeEnabled },
                        set: { on in
                            appState.updatePointer {
                                if on { $0.isEnabled = true }
                                $0.sniperModeEnabled = on
                            }
                        }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .controlSize(.small)
                }

                SCHairlineDivider(tokens: tokens)

                SCSettingRow(
                    title: L10n.text(.scrollPresetsSectionTitle),
                    subtitle: matchedScrollPreset?.subtitle ?? L10n.text(.scrollPresetCustomDesc),
                    tokens: tokens
                ) {
                    Menu {
                        ForEach(ScrollPreset.allCases) { preset in
                            Button(preset.title) {
                                appState.applyScrollPreset(preset)
                            }
                        }
                    } label: {
                        SCInlineDropdownLabel(
                            value: matchedScrollPreset?.title ?? L10n.text(.scrollPresetCustomTitle),
                            tokens: tokens
                        )
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                }
            }
        }
    }

    // MARK: - Right Card: SCROLLING

    private var scrollingCard: some View {
        SCSectionCard(tokens: tokens, padding: 22) {
            VStack(alignment: .leading, spacing: 14) {
                SCSectionOverline(title: StudioV2Strings.text(.scrollingSection), tokens: tokens)

                SCSettingRow(
                    title: L10n.text(.scrollSmoothToggle),
                    subtitle: L10n.text(.scrollSectionBasicFooter),
                    tokens: tokens
                ) {
                    Toggle("", isOn: Binding(
                        get: { scroll.smoothScrollEnabled },
                        set: { on in appState.updateScrollConfig { $0.smoothScrollEnabled = on } }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .controlSize(.small)
                }

                SCHairlineDivider(tokens: tokens)

                SCSettingRow(
                    title: L10n.text(.scrollReverseToggle),
                    tokens: tokens
                ) {
                    SCSegmentedPillSwitch(
                        options: ScrollDirectionOption.allCases,
                        selection: directionSelection,
                        tokens: tokens,
                        titleProvider: { $0.title }
                    )
                }

                SCHairlineDivider(tokens: tokens)

                SCThinSliderRow(
                    title: L10n.text(.scrollStep),
                    valueText: "\(Int(scroll.step.rounded())) px",
                    value: Binding(
                        get: { scroll.step },
                        set: { val in appState.updateScrollConfig { $0.step = val } }
                    ),
                    range: 10...100,
                    step: 1,
                    tokens: tokens
                )

                SCHairlineDivider(tokens: tokens)

                // Recessed Inline Live Scroll Test Pad (Screen 04 1:1)
                Button {
                    DockVisibilityController.showInDock()
                    openWindow(id: SideClickWindowID.monitor)
                    NSApp.activate(ignoringOtherApps: true)
                } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(StudioV2Strings.text(.liveScrollTest))
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(tokens.textPrimary)
                            Text(StudioV2Strings.text(.liveScrollTestHint))
                                .font(.system(size: 11))
                                .foregroundStyle(tokens.textMuted)
                                .lineLimit(1)
                        }
                        Spacer()
                        HStack(spacing: 4) {
                            Circle()
                                .fill(tokens.accent)
                                .frame(width: 6, height: 6)
                            Circle()
                                .fill(tokens.borderStrong)
                                .frame(width: 6, height: 6)
                            Circle()
                                .fill(tokens.borderStrong)
                                .frame(width: 6, height: 6)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(tokens.surfaceControl)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(tokens.borderSubtle, lineWidth: 1)
                    }
                }
                .buttonStyle(.plain)
                .help(L10n.text(.monitorDetachedHelp))
            }
        }
    }

    // MARK: - Collapsed Advanced Disclosure

    private var advancedDisclosure: some View {
        SCAdvancedDisclosure(
            title: StudioV2Strings.text(.advanced),
            summary: "\(L10n.text(.scrollSpeed)), \(L10n.text(.scrollDuration)), \(L10n.text(.scrollSectionHotkeys))",
            badgeText: matchedScrollPreset?.title ?? L10n.text(.scrollPresetCustomTitle),
            tokens: tokens,
            isExpanded: $isAdvancedExpanded
        ) {
            // Speed & Duration sliders
            HStack(alignment: .top, spacing: 24) {
                SCThinSliderRow(
                    title: L10n.text(.scrollSpeed),
                    valueText: String(format: "%.1f×", scroll.speed),
                    value: Binding(
                        get: { scroll.speed },
                        set: { val in appState.updateScrollConfig { $0.speed = val } }
                    ),
                    range: 1.0...10.0,
                    step: 0.1,
                    tokens: tokens
                )
                SCThinSliderRow(
                    title: L10n.text(.scrollDuration),
                    valueText: String(format: "%.1f", scroll.duration),
                    value: Binding(
                        get: { scroll.duration },
                        set: { val in appState.updateScrollConfig { $0.duration = val } }
                    ),
                    range: 0.5...5.0,
                    step: 0.1,
                    tokens: tokens
                )
            }

            SCHairlineDivider(tokens: tokens)

            HStack(spacing: 24) {
                SCSettingRow(title: L10n.text(.scrollReverseHorizontalToggle), tokens: tokens) {
                    Toggle("", isOn: Binding(
                        get: { scroll.reverseHorizontalEnabled },
                        set: { on in appState.updateScrollConfig { $0.reverseHorizontalEnabled = on } }
                    ))
                    .toggleStyle(.switch).labelsHidden().controlSize(.small)
                }
                SCSettingRow(title: L10n.text(.scrollBlockHorizontalToggle), tokens: tokens) {
                    Toggle("", isOn: Binding(
                        get: { scroll.blockHorizontalEnabled },
                        set: { on in appState.updateScrollConfig { $0.blockHorizontalEnabled = on } }
                    ))
                    .toggleStyle(.switch).labelsHidden().controlSize(.small)
                }
            }

            SCHairlineDivider(tokens: tokens)

            HStack(spacing: 24) {
                SCSettingRow(title: L10n.text(.scrollToggleHorizontalKey), tokens: tokens) {
                    Menu {
                        ForEach(ScrollModifierKey.allCases) { k in
                            Button(k.title) { appState.updateScrollConfig { $0.horizontalToggleKey = k } }
                        }
                    } label: {
                        SCInlineDropdownLabel(value: scroll.horizontalToggleKey.title, tokens: tokens)
                    }
                    .menuStyle(.borderlessButton).fixedSize()
                }
                SCSettingRow(title: L10n.text(.scrollDashKey), tokens: tokens) {
                    Menu {
                        ForEach(ScrollModifierKey.allCases) { k in
                            Button(k.title) { appState.updateScrollConfig { $0.dashKey = k } }
                        }
                    } label: {
                        SCInlineDropdownLabel(value: scroll.dashKey.title, tokens: tokens)
                    }
                    .menuStyle(.borderlessButton).fixedSize()
                }
                SCSettingRow(title: L10n.text(.scrollBlockSmoothKey), tokens: tokens) {
                    Menu {
                        ForEach(ScrollModifierKey.allCases) { k in
                            Button(k.title) { appState.updateScrollConfig { $0.blockSmoothKey = k } }
                        }
                    } label: {
                        SCInlineDropdownLabel(value: scroll.blockSmoothKey.title, tokens: tokens)
                    }
                    .menuStyle(.borderlessButton).fixedSize()
                }
            }
        }
    }
}
