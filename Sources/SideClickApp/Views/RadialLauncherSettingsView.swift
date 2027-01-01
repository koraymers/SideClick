import AppKit
import SideClickCore
import SwiftUI

private enum WheelTriggerModeOption: String, CaseIterable, Identifiable, Hashable {
    case hold
    case tap
    var id: String { rawValue }
    var title: String {
        switch self {
        case .hold: return StudioV2Strings.text(.holdModeShort)
        case .tap: return StudioV2Strings.text(.tapModeShort)
        }
    }
}

/// SideClick v2.0 Studio Workspace 3: App Wheel (Screen 05 — 1:1 with `code.js`).
/// ZERO `Form {}`: interactive radial donut preview + single calm grouped controls card + footer CTAs.
struct RadialLauncherSettingsView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var selectedSliceIndex: Int? = 0
    @State private var isAdvancedExpanded: Bool = false

    private var cfg: RadialLauncherConfig { appState.config.radialLauncher }
    private var dyn: AppWheelDynamicModesConfig { appState.config.appWheelDynamicModes }
    private var tokens: SideClickTokens {
        SideClickTokens.resolve(theme: appState.config.theme, colorScheme: colorScheme, contrast: contrast)
    }

    private var modeSelection: Binding<WheelTriggerModeOption> {
        Binding(
            get: { cfg.activationMode == .holdAndRelease ? .hold : .tap },
            set: { opt in
                appState.updateRadialLauncher {
                    $0.activationMode = (opt == .hold ? .holdAndRelease : .tapToToggle)
                }
            }
        )
    }

    private var currentHapticLabel: String {
        if !cfg.enableHapticFeedback { return L10n.text(.scrollModNone) }
        if RadialHapticPreset.light.matches(cfg.hapticIntensity) { return L10n.text(.wheelHapticLight) }
        if RadialHapticPreset.medium.matches(cfg.hapticIntensity) { return L10n.text(.wheelHapticMedium) }
        return L10n.text(.wheelHapticStrong)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                // Header with master enable switch
                SCWorkspaceHeader(
                    title: StudioV2Strings.text(.wsAppWheel),
                    subtitle: StudioV2Strings.text(.wsAppWheelSubtitle),
                    tokens: tokens
                ) {
                    Toggle("", isOn: Binding(
                        get: { cfg.isEnabled },
                        set: { on in appState.updateRadialLauncher { $0.isEnabled = on } }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .controlSize(.small)
                    .accessibilityLabel(L10n.text(.wheelEnableToggle))
                }

                // 2-Column Split: Radial Donut Preview | Grouped Wheel Controls
                HStack(alignment: .top, spacing: 24) {
                    wheelPreviewCard
                        .frame(width: 332)
                    wheelControlsCard
                        .frame(maxWidth: .infinity)
                }

                // Collapsed Advanced Disclosure
                advancedDisclosure

                // Footer Row: Reset Defaults + Preview Wheel primary CTA
                HStack {
                    Button {
                        appState.resetRadialAllSettings()
                    } label: {
                        Label(StudioV2Strings.text(.resetDefaults), systemImage: "arrow.counterclockwise")
                    }
                    .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))

                    Spacer()

                    Button {
                        appState.testOpenAppWheel()
                    } label: {
                        Label(L10n.text(.wheelTestButton), systemImage: "dial.medium.fill")
                    }
                    .buttonStyle(SCPrimaryButtonStyle(tokens: tokens))
                    .disabled(!cfg.isEnabled)
                }
            }
            .padding(.horizontal, 36)
            .padding(.top, 24)
            .padding(.bottom, 28)
            .frame(maxWidth: 920)
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - Left: Interactive Radial Donut Preview

    private var wheelPreviewCard: some View {
        let items = cfg.items
        let sliceCount = max(6, items.count)
        let activeIdx = selectedSliceIndex.flatMap { $0 < sliceCount ? $0 : nil }

        return SCSectionCard(tokens: tokens, padding: 20) {
            VStack(spacing: 16) {
                ZStack {
                    Canvas { context, size in
                        let center = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
                        let outerR: CGFloat = 108
                        let innerR: CGFloat = 44

                        // Outer ring
                        let outerCircle = Path(ellipseIn: CGRect(x: center.x - outerR, y: center.y - outerR, width: outerR * 2, height: outerR * 2))
                        context.fill(outerCircle, with: .color(tokens.surfaceCanvas))
                        context.stroke(outerCircle, with: .color(tokens.borderStrong), lineWidth: 1.4)

                        // Active slice arc highlight
                        if let idx = activeIdx {
                            let step = (2.0 * Double.pi) / Double(sliceCount)
                            let startAngle = Angle.radians(-Double.pi / 2.0 + Double(idx) * step)
                            let endAngle = Angle.radians(startAngle.radians + step)
                            var wedge = Path()
                            wedge.move(to: center)
                            wedge.addArc(center: center, radius: outerR, startAngle: startAngle, endAngle: endAngle, clockwise: false)
                            wedge.closeSubpath()
                            context.fill(wedge, with: .color(tokens.accentSoft))

                            var arc = Path()
                            arc.addArc(center: center, radius: outerR, startAngle: startAngle, endAngle: endAngle, clockwise: false)
                            context.stroke(arc, with: .color(tokens.accent), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        }

                        // Wedge dividers
                        for i in 0..<sliceCount {
                            let ang = -Double.pi / 2.0 + (Double(i) / Double(sliceCount)) * 2.0 * Double.pi
                            var line = Path()
                            line.move(to: CGPoint(x: center.x + CGFloat(cos(ang)) * innerR, y: center.y + CGFloat(sin(ang)) * innerR))
                            line.addLine(to: CGPoint(x: center.x + CGFloat(cos(ang)) * outerR, y: center.y + CGFloat(sin(ang)) * outerR))
                            context.stroke(line, with: .color(tokens.borderSubtle), lineWidth: 1.1)
                        }

                        // Center hub
                        let hub = Path(ellipseIn: CGRect(x: center.x - innerR, y: center.y - innerR, width: innerR * 2, height: innerR * 2))
                        context.fill(hub, with: .color(tokens.surfaceControl))
                        context.stroke(hub, with: .color(tokens.borderStrong), lineWidth: 1.2)

                        let dotR: CGFloat = 8
                        context.fill(
                            Path(ellipseIn: CGRect(x: center.x - dotR, y: center.y - dotR, width: dotR * 2, height: dotR * 2)),
                            with: .color(tokens.accent)
                        )
                    }
                    .frame(width: 240, height: 240)

                    // Interactive wedge app icons
                    ForEach(0..<items.count, id: \.self) { idx in
                        let step = (2.0 * Double.pi) / Double(sliceCount)
                        let mid = -Double.pi / 2.0 + (Double(idx) + 0.5) * step
                        let r: CGFloat = items.count > 8 ? 82 : 76
                        let iconSize: CGFloat = items.count > 8 ? 22 : 28
                        let item = items[idx]
                        Button {
                            selectedSliceIndex = idx
                        } label: {
                            SCAppIconBadge(
                                displayName: item.displayName,
                                bundleIdentifier: item.bundleIdentifier,
                                filePath: item.path,
                                size: iconSize
                            )
                            .scaleEffect((activeIdx == idx && !reduceMotion) ? 1.08 : 1.0)
                            .animation(
                                SideClickTokens.Motion.resolve(SideClickTokens.Motion.wheelSliceHover, reduceMotion: reduceMotion),
                                value: activeIdx
                            )
                        }
                        .buttonStyle(.plain)
                        .offset(x: CGFloat(cos(mid)) * r, y: CGFloat(sin(mid)) * r)
                        .help(item.displayName)
                    }
                }
                .frame(height: 246)

                // Selected slice inline controls or quiet hint
                if let idx = activeIdx, idx < items.count {
                    let item = items[idx]
                    HStack(spacing: 8) {
                        SCAppIconBadge(displayName: item.displayName, bundleIdentifier: item.bundleIdentifier, filePath: item.path, size: 20)
                        Text(item.displayName)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(tokens.textPrimary)
                            .lineLimit(1)
                        Spacer()
                        Button {
                            appState.removeRadialItem(id: item.id)
                            selectedSliceIndex = items.count > 1 ? max(0, idx - 1) : nil
                        } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 11))
                                .foregroundStyle(tokens.statusDangerText)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(tokens.surfaceControl))
                } else {
                    Text(L10n.text(.wheelHeaderSubtitle))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(tokens.textSecondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(tokens.surfaceControl))
                }

                // Quick add strip
                HStack(spacing: 8) {
                    Button {
                        appState.addRadialAppWithPanel()
                    } label: {
                        Label(L10n.text(.wheelAddAppButton), systemImage: "plus")
                    }
                    .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))

                    Button {
                        appState.addRadialFileOrFolderWithPanel()
                    } label: {
                        Image(systemName: "folder.badge.plus")
                    }
                    .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
                    .help(L10n.text(.wheelAddFileOrFolderButton))
                }
            }
        }
    }

    // MARK: - Right: Grouped Wheel Controls Card

    private var wheelControlsCard: some View {
        SCSectionCard(tokens: tokens, padding: 22) {
            VStack(alignment: .leading, spacing: 12) {
                SCSettingRow(
                    title: L10n.text(.wheelActivationModeLabel),
                    subtitle: cfg.activationMode == .holdAndRelease
                        ? L10n.text(.wheelModeHoldAndRelease)
                        : L10n.text(.wheelModeTapToToggle),
                    tokens: tokens
                ) {
                    SCSegmentedPillSwitch(
                        options: WheelTriggerModeOption.allCases,
                        selection: modeSelection,
                        tokens: tokens,
                        titleProvider: { $0.title }
                    )
                }

                SCHairlineDivider(tokens: tokens)

                SCSettingRow(
                    title: L10n.text(.wheelTriggerKeyLabel),
                    subtitle: L10n.text(.wheelMiddleClickToggle),
                    tokens: tokens
                ) {
                    HStack(spacing: 10) {
                        Menu {
                            Button(L10n.text(.wheelTriggerFnOption)) { _ = appState.setRadialTrigger(.fnKey) }
                            Button(L10n.text(.wheelTriggerDisabledOption)) { _ = appState.setRadialTrigger(.disabled) }
                        } label: {
                            SCKbdCap(
                                text: cfg.trigger.isFnKey ? "Fn" : (cfg.trigger.customKeyCombo?.displayTitle ?? "—"),
                                tokens: tokens,
                                isActive: true
                            )
                        }
                        .menuStyle(.borderlessButton)
                        .fixedSize()

                        Toggle("", isOn: Binding(
                            get: { cfg.middleClickOpensWheel },
                            set: { on in appState.updateRadialLauncher { $0.middleClickOpensWheel = on } }
                        ))
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .controlSize(.small)
                        .help(L10n.text(.wheelMiddleClickToggle))
                    }
                }

                SCHairlineDivider(tokens: tokens)

                SCSettingRow(
                    title: L10n.text(.wheelClipboardRingToggle),
                    subtitle: L10n.text(.wheelClipboardRingDesc),
                    tokens: tokens
                ) {
                    Toggle("", isOn: Binding(
                        get: { dyn.clipboardRingEnabled },
                        set: { on in appState.updateDynamicWheelModes { $0.clipboardRingEnabled = on } }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .controlSize(.small)
                }

                SCHairlineDivider(tokens: tokens)

                SCSettingRow(
                    title: L10n.text(.wheelDownloadsRingToggle),
                    subtitle: L10n.text(.wheelDownloadsRingDesc),
                    tokens: tokens
                ) {
                    HStack(spacing: 8) {
                        if appState.downloadsAccessStatus == .permissionDenied {
                            Button(StudioV2Strings.text(.setupNeeded)) {
                                appState.grantDownloadsPermissionInline()
                            }
                            .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
                        }
                        Toggle("", isOn: Binding(
                            get: { dyn.downloadsRingEnabled },
                            set: { on in appState.updateDynamicWheelModes { $0.downloadsRingEnabled = on } }
                        ))
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .controlSize(.small)
                    }
                }

                SCHairlineDivider(tokens: tokens)

                SCSettingRow(
                    title: L10n.text(.wheelEnableHapticToggle),
                    subtitle: L10n.text(.wheelHapticIntensityLabel),
                    tokens: tokens
                ) {
                    Menu {
                        Button(L10n.text(.scrollModNone)) {
                            appState.updateRadialLauncher { $0.enableHapticFeedback = false }
                        }
                        ForEach(RadialHapticPreset.allCases) { preset in
                            Button(preset.title) {
                                appState.updateRadialLauncher {
                                    $0.enableHapticFeedback = true
                                    $0.hapticIntensity = preset.intensity
                                }
                            }
                        }
                    } label: {
                        SCInlineDropdownLabel(value: currentHapticLabel, tokens: tokens)
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                }

                SCHairlineDivider(tokens: tokens)

                SCSettingRow(
                    title: L10n.text(.wheelShowWithAnimationToggle),
                    subtitle: cfg.instantAppearance ? nil : L10n.text(.wheelAnimationSpeedLabel),
                    tokens: tokens
                ) {
                    HStack(spacing: 10) {
                        if !cfg.instantAppearance {
                            Menu {
                                ForEach(RadialAnimationSpeed.allCases) { spd in
                                    Button(spd.title) {
                                        appState.updateRadialLauncher { $0.animationSpeed = spd }
                                    }
                                }
                            } label: {
                                SCInlineDropdownLabel(value: cfg.animationSpeed.title, tokens: tokens)
                            }
                            .menuStyle(.borderlessButton)
                            .fixedSize()
                        }

                        Toggle("", isOn: Binding(
                            get: { !cfg.instantAppearance },
                            set: { show in appState.updateRadialLauncher { $0.instantAppearance = !show } }
                        ))
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .controlSize(.small)
                    }
                }
            }
        }
    }

    // MARK: - Collapsed Advanced

    private var advancedDisclosure: some View {
        SCAdvancedDisclosure(
            title: StudioV2Strings.text(.advanced),
            summary: "\(L10n.text(.wheelPositionModeLabel)), \(L10n.text(.wheelDiameterLabel)), \(L10n.text(.wheelSourceCustom))",
            badgeText: "\(cfg.items.count)",
            tokens: tokens,
            isExpanded: $isAdvancedExpanded
        ) {
            HStack(spacing: 24) {
                SCSettingRow(title: L10n.text(.wheelPositionModeLabel), tokens: tokens) {
                    Menu {
                        ForEach(RadialPositionMode.allCases) { mode in
                            Button(mode.title) { appState.updateRadialLauncher { $0.positionMode = mode } }
                        }
                    } label: {
                        SCInlineDropdownLabel(value: cfg.positionMode.title, tokens: tokens)
                    }
                    .menuStyle(.borderlessButton).fixedSize()
                }

                SCSettingRow(title: L10n.text(.wheelDisplayModeLabel), tokens: tokens) {
                    Menu {
                        ForEach(RadialWheelSizePreset.allCases) { preset in
                            Button(preset.title) { appState.applyRadialSizePreset(preset) }
                        }
                    } label: {
                        SCInlineDropdownLabel(value: "\(Int(cfg.diameter)) pt", tokens: tokens)
                    }
                    .menuStyle(.borderlessButton).fixedSize()
                }
            }

            SCHairlineDivider(tokens: tokens)

            HStack(spacing: 10) {
                Button(L10n.text(.wheelImportPaletteTooltip)) {
                    appState.importRadialPaletteWithPanel()
                }
                .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))

                Button(L10n.text(.wheelExportPaletteTooltip)) {
                    appState.exportRadialPaletteWithPanel()
                }
                .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))

                if dyn.clipboardRingEnabled {
                    Button(L10n.text(.wheelClipboardClearButton)) {
                        appState.clearClipboardHistory()
                    }
                    .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
                }
            }
        }
    }
}
