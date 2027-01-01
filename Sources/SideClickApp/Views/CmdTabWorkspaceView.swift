import AppKit
import Carbon.HIToolbox
import SideClickCore
import SwiftUI

private enum CmdTabSubtab: String, CaseIterable, Identifiable {
    case appearance
    case shortcuts
    case exceptions
    case permissions

    var id: String { rawValue }

    var title: String {
        switch self {
        case .appearance: return CmdTabStrings.text(.subtabAppearance)
        case .shortcuts: return CmdTabStrings.text(.subtabShortcuts)
        case .exceptions: return CmdTabStrings.text(.subtabExceptions)
        case .permissions: return CmdTabStrings.text(.subtabPermissions)
        }
    }
}

/// SideClick Studio v2.0 Workspace for clean-room native Cmd+Tab Window Switcher.
/// Zero `Form {}`, 100% tokenized Light/Dark, 8-language jargon-free copy.
struct CmdTabWorkspaceView: View {
    @EnvironmentObject private var appState: AppState
    @ObservedObject var runtime: CmdTabRuntime
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    @State private var selectedSubtab: CmdTabSubtab = .appearance
    @State private var showResetConfirm: Bool = false
    @State private var showAppPickerSheet: Bool = false
    @State private var recordingSlotID: UUID?
    @State private var keyRecordMonitor: Any?
    @State private var deniedBrowserNames: [String] = []
    @State private var customBrowsersDraft: String = ""
    @State private var didLoadCustomBrowsersDraft: Bool = false

    private var tokens: SideClickTokens {
        SideClickTokens.resolve(
            theme: appState.config.theme,
            colorScheme: colorScheme,
            contrast: contrast
        )
    }

    private var cCfg: CmdTabConfig { appState.config.cmdTab }

    private var statusPresentation: (title: String, color: Color, textColor: Color) {
        if !appState.permissionStatus.minimumGranted {
            return (CmdTabStrings.text(.statusSetupNeeded), tokens.statusWarning, tokens.statusWarningText)
        }
        if appState.config.isPaused {
            return (CmdTabStrings.text(.statusPaused), tokens.textMuted, tokens.textSecondary)
        }
        if cCfg.isEnabled {
            return (CmdTabStrings.text(.statusActive), tokens.statusPositive, tokens.statusPositiveText)
        }
        return (CmdTabStrings.text(.statusOff), tokens.textMuted, tokens.textSecondary)
    }

    private var shouldShowScreenRecBanner: Bool {
        guard cCfg.isEnabled else { return false }
        let s = cCfg.appearance.style
        let needsPreviews = (s == .thumbnails || s == .stage || s == .list) || cCfg.appearance.previewSelectedWindow
        return needsPreviews && runtime.screenRecordingStatus == .notGranted
    }

    var body: some View {
        let status = statusPresentation

        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Header
                SCWorkspaceHeader(
                    title: CmdTabStrings.text(.workspaceTitle),
                    subtitle: CmdTabStrings.text(.workspaceSubtitle),
                    tokens: tokens
                ) {
                    HStack(spacing: 10) {
                        Button(CmdTabStrings.text(.testButton)) {
                            appState.cmdTabRuntime.summonPreview()
                        }
                        .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))

                        if !appState.permissionStatus.minimumGranted {
                            Button {
                                SideClickPermissionFlowBridge.shared.requestAccessibility()
                            } label: {
                                SCStatusPill(
                                    title: status.title,
                                    color: status.color,
                                    textColor: status.textColor,
                                    tokens: tokens
                                )
                                .frame(minHeight: 24)
                                .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .help(L10n.text(.mappingsOpenPermissions))
                            .accessibilityHint(L10n.text(.mappingsOpenPermissions))
                        } else {
                            SCStatusPill(
                                title: status.title,
                                color: status.color,
                                textColor: status.textColor,
                                tokens: tokens
                            )
                        }

                        Toggle("", isOn: Binding(
                            get: { cCfg.isEnabled },
                            set: { on in
                                appState.updateCmdTabConfig { cfg in
                                    let wasOff = !cfg.isEnabled
                                    cfg.isEnabled = on
                                    if on && wasOff && cfg.nativeMode == .off {
                                        cfg.nativeMode = runtime.canOverrideNativeCommandTab ? .replace : .enhance
                                    }
                                }
                            }
                        ))
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .accessibilityLabel(CmdTabStrings.text(.enableToggle))
                    }
                }

                // Explain & offer one-click activation whenever Cmd+Tab is ON but macOS Command+Tab Mode is still Off
                if cCfg.isEnabled && cCfg.nativeMode == .off {
                    nativeModeOffBanner
                }

                // Just-in-Time Screen Recording Banner (only when thumbnails/preview active & not granted)
                if shouldShowScreenRecBanner {
                    screenRecordingBanner
                }

                // Live miniature HUD preview
                livePreviewCard

                // Subtab Switcher
                ViewThatFits(in: .horizontal) {
                    SCSegmentedPillSwitch(
                        options: CmdTabSubtab.allCases,
                        selection: $selectedSubtab,
                        tokens: tokens,
                        titleProvider: { $0.title }
                    )
                    Picker(CmdTabStrings.text(.workspaceTitle), selection: $selectedSubtab) {
                        ForEach(CmdTabSubtab.allCases) { tab in
                            Text(tab.title).tag(tab)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                }

                // Subtab Body
                switch selectedSubtab {
                case .appearance:
                    appearanceTab
                case .shortcuts:
                    shortcutsAndControlsTab
                case .exceptions:
                    exceptionsTab
                case .permissions:
                    permissionsTab
                }
            }
            .padding(.horizontal, 36)
            .padding(.top, 24)
            .padding(.bottom, 28)
            .frame(maxWidth: 920)
            .frame(maxWidth: .infinity)
        }
        .onAppear {
            appState.cmdTabRuntime.refreshPermissions()
        }
        .onDisappear {
            stopShortcutRecording()
        }
        .alert(CmdTabStrings.text(.resetConfirmTitle), isPresented: $showResetConfirm) {
            Button(CmdTabStrings.text(.cancelButton), role: .cancel) {}
            Button(CmdTabStrings.text(.resetDefaults), role: .destructive) {
                appState.resetCmdTabToDefaults()
            }
        } message: {
            Text(CmdTabStrings.text(.resetConfirmBody))
        }
        .sheet(isPresented: $showAppPickerSheet) {
            CmdTabAppPickerSheet(
                existingBundleIDs: Set(cCfg.exceptions.map { $0.bundleIdentifier.lowercased() }),
                tokens: tokens,
                onSelect: { bundleID, displayName in
                    appState.updateCmdTabConfig { cfg in
                        cfg.exceptions.append(
                            CmdTabAppException(bundleIdentifier: bundleID, displayName: displayName, hidePolicy: .always)
                        )
                    }
                    showAppPickerSheet = false
                },
                onCancel: {
                    showAppPickerSheet = false
                }
            )
        }
    }

    // MARK: - Native Command+Tab Mode Off Banner

    private var nativeModeOffBanner: some View {
        SCSectionCard(tokens: tokens, padding: 16) {
            HStack(alignment: .center, spacing: 14) {
                Image(systemName: "command.square")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(tokens.accentText)

                VStack(alignment: .leading, spacing: 3) {
                    Text(CmdTabStrings.text(.nativeOffBannerTitle))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(tokens.textPrimary)
                    Text(CmdTabStrings.text(.nativeOffBannerBody))
                        .font(.system(size: 12))
                        .foregroundStyle(tokens.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 8)

                Button(CmdTabStrings.text(.nativeOffBannerAction)) {
                    appState.updateCmdTabConfig { cfg in
                        cfg.nativeMode = runtime.canOverrideNativeCommandTab ? .replace : .enhance
                    }
                }
                .buttonStyle(SCPrimaryButtonStyle(tokens: tokens))
            }
        }
    }

    // MARK: - Just-in-Time Screen Recording Banner

    private var screenRecordingBanner: some View {
        SCSectionCard(tokens: tokens, padding: 16) {
            HStack(alignment: .center, spacing: 14) {
                Image(systemName: "rectangle.dashed.badge.record")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(tokens.statusWarningText)

                VStack(alignment: .leading, spacing: 3) {
                    Text(CmdTabStrings.text(.screenRecBannerTitle))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(tokens.textPrimary)
                    Text(CmdTabStrings.text(.screenRecBannerBody))
                        .font(.system(size: 12))
                        .foregroundStyle(tokens.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 8)

                HStack(spacing: 8) {
                    Button(CmdTabStrings.text(.screenRecSkipButton)) {
                        appState.updateCmdTabConfig { $0.screenRecordingSkipped = true }
                    }
                    .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))

                    Button(CmdTabStrings.text(.screenRecGrantButton)) {
                        SideClickPermissionFlowBridge.shared.requestScreenRecording()
                    }
                    .buttonStyle(SCPrimaryButtonStyle(tokens: tokens))
                }
            }
        }
    }

    // MARK: - Live Miniature HUD Preview

    private enum PreviewThumbKind {
        case browser
        case editor
        case files
    }

    private static let sampleSafariThumb = makeSampleWindowThumb(kind: .browser)
    private static let sampleCodeThumb = makeSampleWindowThumb(kind: .editor)
    private static let sampleFinderThumb = makeSampleWindowThumb(kind: .files)

    private static func makeSampleWindowThumb(kind: PreviewThumbKind) -> CGImage? {
        let w = 320
        let h = 200
        guard let cs = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(
                  data: nil,
                  width: w,
                  height: h,
                  bitsPerComponent: 8,
                  bytesPerRow: 0,
                  space: cs,
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else {
            return nil
        }

        let fw = CGFloat(w)
        let fh = CGFloat(h)
        let rect = CGRect(x: 0, y: 0, width: fw, height: fh)
        let bgPath = CGPath(roundedRect: rect, cornerWidth: 10, cornerHeight: 10, transform: nil)
        ctx.addPath(bgPath)
        ctx.clip()

        let bodyColor: CGColor
        let barColor: CGColor
        switch kind {
        case .browser:
            bodyColor = CGColor(red: 0.96, green: 0.97, blue: 0.99, alpha: 1.0)
            barColor = CGColor(red: 0.89, green: 0.91, blue: 0.95, alpha: 1.0)
        case .editor:
            bodyColor = CGColor(red: 0.11, green: 0.12, blue: 0.16, alpha: 1.0)
            barColor = CGColor(red: 0.16, green: 0.17, blue: 0.22, alpha: 1.0)
        case .files:
            bodyColor = CGColor(red: 0.94, green: 0.95, blue: 0.97, alpha: 1.0)
            barColor = CGColor(red: 0.87, green: 0.89, blue: 0.93, alpha: 1.0)
        }

        ctx.setFillColor(bodyColor)
        ctx.fill(rect)
        ctx.setFillColor(barColor)
        ctx.fill(CGRect(x: 0, y: fh - 26, width: fw, height: 26))

        // Miniature window traffic dots
        let dotColors = [
            CGColor(red: 1.0, green: 0.37, blue: 0.34, alpha: 1.0),
            CGColor(red: 1.0, green: 0.74, blue: 0.18, alpha: 1.0),
            CGColor(red: 0.16, green: 0.79, blue: 0.25, alpha: 1.0)
        ]
        for (idx, color) in dotColors.enumerated() {
            ctx.setFillColor(color)
            ctx.fillEllipse(in: CGRect(x: 12 + CGFloat(idx) * 14, y: fh - 17, width: 8, height: 8))
        }

        switch kind {
        case .browser:
            // Address bar
            ctx.setFillColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.85))
            ctx.addPath(CGPath(roundedRect: CGRect(x: 78, y: fh - 20, width: 164, height: 14), cornerWidth: 4, cornerHeight: 4, transform: nil))
            ctx.fillPath()
            // Hero block + content cards
            ctx.setFillColor(CGColor(red: 0.24, green: 0.45, blue: 0.92, alpha: 0.20))
            ctx.addPath(CGPath(roundedRect: CGRect(x: 20, y: 98, width: fw - 40, height: 56), cornerWidth: 6, cornerHeight: 6, transform: nil))
            ctx.fillPath()
            ctx.setFillColor(CGColor(red: 0.24, green: 0.45, blue: 0.92, alpha: 0.55))
            ctx.fill(CGRect(x: 34, y: 128, width: 130, height: 10))
            ctx.setFillColor(CGColor(red: 0.45, green: 0.50, blue: 0.60, alpha: 0.30))
            ctx.fill(CGRect(x: 34, y: 112, width: 180, height: 7))
            for col in 0..<3 {
                ctx.setFillColor(CGColor(red: 0.86, green: 0.89, blue: 0.94, alpha: 1.0))
                ctx.addPath(CGPath(roundedRect: CGRect(x: 20 + CGFloat(col) * 96, y: 20, width: 86, height: 64), cornerWidth: 6, cornerHeight: 6, transform: nil))
                ctx.fillPath()
            }
        case .editor:
            // Sidebar
            ctx.setFillColor(CGColor(red: 0.09, green: 0.10, blue: 0.13, alpha: 1.0))
            ctx.fill(CGRect(x: 0, y: 0, width: 64, height: fh - 26))
            for row in 0..<5 {
                ctx.setFillColor(CGColor(red: 0.55, green: 0.60, blue: 0.72, alpha: row == 1 ? 0.65 : 0.25))
                ctx.fill(CGRect(x: 12, y: fh - 50 - CGFloat(row) * 20, width: 40, height: 6))
            }
            // Abstract code lines
            let lines: [(CGFloat, CGFloat, CGColor)] = [
                (0, 120, CGColor(red: 0.54, green: 0.71, blue: 0.98, alpha: 0.85)),
                (14, 170, CGColor(red: 0.80, green: 0.65, blue: 0.97, alpha: 0.75)),
                (28, 136, CGColor(red: 0.65, green: 0.89, blue: 0.63, alpha: 0.75)),
                (28, 96, CGColor(red: 0.78, green: 0.82, blue: 0.90, alpha: 0.45)),
                (14, 152, CGColor(red: 0.98, green: 0.70, blue: 0.53, alpha: 0.75)),
                (28, 118, CGColor(red: 0.54, green: 0.71, blue: 0.98, alpha: 0.70)),
                (0, 88, CGColor(red: 0.78, green: 0.82, blue: 0.90, alpha: 0.40))
            ]
            for (idx, line) in lines.enumerated() {
                ctx.setFillColor(line.2)
                ctx.addPath(CGPath(roundedRect: CGRect(x: 82 + line.0, y: fh - 52 - CGFloat(idx) * 18, width: line.1, height: 6), cornerWidth: 3, cornerHeight: 3, transform: nil))
                ctx.fillPath()
            }
        case .files:
            // Sidebar + file grid
            ctx.setFillColor(CGColor(red: 0.88, green: 0.90, blue: 0.94, alpha: 1.0))
            ctx.fill(CGRect(x: 0, y: 0, width: 76, height: fh - 26))
            for row in 0..<4 {
                ctx.setFillColor(CGColor(red: 0.45, green: 0.50, blue: 0.60, alpha: row == 0 ? 0.50 : 0.25))
                ctx.fill(CGRect(x: 12, y: fh - 50 - CGFloat(row) * 20, width: 52, height: 6))
            }
            for row in 0..<2 {
                for col in 0..<3 {
                    let fx = 96 + CGFloat(col) * 70
                    let fy = 104 - CGFloat(row) * 66
                    ctx.setFillColor(CGColor(red: 0.30, green: 0.63, blue: 0.98, alpha: 0.82))
                    ctx.addPath(CGPath(roundedRect: CGRect(x: fx, y: fy, width: 46, height: 34), cornerWidth: 4, cornerHeight: 4, transform: nil))
                    ctx.fillPath()
                    ctx.setFillColor(CGColor(red: 0.40, green: 0.45, blue: 0.55, alpha: 0.32))
                    ctx.fill(CGRect(x: fx + 4, y: fy - 12, width: 38, height: 5))
                }
            }
        }

        return ctx.makeImage()
    }

    private var livePreviewCard: some View {
        let styleSymbol: String = {
            switch cCfg.appearance.style {
            case .thumbnails: return "square.grid.2x2"
            case .stage: return "rectangle.topthird.inset.filled"
            case .list: return "sidebar.left"
            case .appIcons: return "circle.grid.3x3"
            case .titles: return "list.bullet"
            }
        }()
        let hudIsDark: Bool = {
            switch cCfg.appearance.theme {
            case .dark: return true
            case .light: return false
            case .system: return tokens.isDark
            }
        }()
        let hudBg = hudIsDark ? Color.black.opacity(0.62) : Color.white.opacity(0.82)
        let hudBorder = hudIsDark ? Color.white.opacity(0.18) : Color.black.opacity(0.12)
        let cardFill = hudIsDark ? Color.white.opacity(0.10) : Color.black.opacity(0.06)

        return SCSectionCard(tokens: tokens) {
            HStack(spacing: 16) {
                MacDesktopMiniFrame(tokens: tokens) { size in
                    ZStack {
                        VStack(spacing: 0) {
                            compactMiniHUD(
                                isDark: hudIsDark,
                                cardFill: cardFill,
                                hudSize: CGSize(width: size.width * 0.86, height: size.height * 0.62)
                            )
                        }
                        .padding(6)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(hudBg)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(hudBorder, lineWidth: 0.75)
                        )
                        .shadow(color: Color.black.opacity(0.28), radius: 6, x: 0, y: 3)
                    }
                    .frame(width: size.width, height: size.height)
                }
                .frame(width: 248, height: 152)

                VStack(alignment: .leading, spacing: 8) {
                    Text(CmdTabStrings.text(.livePreviewTitle))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(tokens.textPrimary)

                    HStack(spacing: 8) {
                        Image(systemName: styleSymbol)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(tokens.accentText)
                            .frame(width: 22, height: 22)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(tokens.accentSoft)
                            )
                        Text(cCfg.appearance.style.localizedTitle)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(tokens.accentText)
                    }

                    Text("\(cCfg.appearance.size.localizedTitle) · \(cCfg.appearance.titleDisplay.localizedTitle) · \(cCfg.appearance.windowDisplayDelayMs) ms")
                        .font(.system(size: 12))
                        .foregroundStyle(tokens.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)

                    Button(CmdTabStrings.text(.testButton)) {
                        appState.cmdTabRuntime.summonPreview()
                    }
                    .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
                }

                Spacer(minLength: 0)
            }
        }
    }

    @ViewBuilder
    private func compactMiniHUD(isDark: Bool, cardFill: Color, hudSize: CGSize) -> some View {
        let accents: [Color] = [
            Color(red: 0.28, green: 0.54, blue: 0.96),
            tokens.accent,
            Color(red: 0.34, green: 0.72, blue: 0.52)
        ]
        let fgPrimary = isDark ? Color.white : Color.black.opacity(0.86)
        let fgMuted = isDark ? Color.white.opacity(0.55) : Color.black.opacity(0.45)

        switch cCfg.appearance.style {
        case .thumbnails:
            HStack(spacing: 5) {
                ForEach(0..<3, id: \.self) { idx in
                    let isSel = idx == 1
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 3) {
                            RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                                .fill(accents[idx])
                                .frame(width: 9, height: 9)
                            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                                .fill(fgPrimary.opacity(0.65))
                                .frame(width: 24, height: 3.5)
                            Spacer(minLength: 0)
                            if cCfg.appearance.showDockBadges && idx == 0 {
                                Circle().fill(Color.red).frame(width: 5, height: 5)
                            }
                        }
                        ZStack(alignment: .topTrailing) {
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(accents[idx].opacity(isDark ? 0.34 : 0.22))
                                .frame(height: hudSize.height * 0.50)
                            if cCfg.appearance.showTrafficLightsOnHover && isSel {
                                HStack(spacing: 2) {
                                    Circle().fill(Color.red).frame(width: 3.5, height: 3.5)
                                    Circle().fill(Color.yellow).frame(width: 3.5, height: 3.5)
                                }
                                .padding(3)
                            }
                            if cCfg.appearance.showSpaceBadges && idx == 2 {
                                RoundedRectangle(cornerRadius: 2, style: .continuous)
                                    .fill(Color.black.opacity(0.55))
                                    .frame(width: 8, height: 6)
                                    .padding(2)
                                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                            }
                        }
                    }
                    .padding(4)
                    .background(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(isSel ? tokens.accent.opacity(0.22) : cardFill)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .stroke(isSel ? tokens.accent : Color.clear, lineWidth: 1.2)
                    )
                }
            }
            .frame(width: hudSize.width * 0.94)

        case .stage:
            VStack(spacing: 5) {
                ZStack(alignment: .topTrailing) {
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(tokens.accent.opacity(isDark ? 0.35 : 0.22))
                        .frame(width: hudSize.width * 0.80, height: hudSize.height * 0.54)
                        .overlay(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .stroke(tokens.accent.opacity(0.8), lineWidth: 1)
                        )
                    if cCfg.appearance.showTrafficLightsOnHover {
                        HStack(spacing: 2) {
                            Circle().fill(Color.red).frame(width: 4, height: 4)
                            Circle().fill(Color.yellow).frame(width: 4, height: 4)
                        }
                        .padding(4)
                    }
                }
                HStack(spacing: 4) {
                    ForEach(0..<4, id: \.self) { idx in
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(idx == 1 ? tokens.accent : cardFill)
                            .frame(width: 24, height: 14)
                    }
                }
            }
            .frame(width: hudSize.width * 0.94)

        case .list:
            HStack(spacing: 6) {
                VStack(spacing: 4) {
                    ForEach(0..<4, id: \.self) { idx in
                        let isSel = idx == 1
                        HStack(spacing: 4) {
                            RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                                .fill(accents[idx % accents.count])
                                .frame(width: 10, height: 10)
                            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                                .fill(isSel ? fgPrimary : fgMuted)
                                .frame(height: 4)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 4)
                        .padding(.vertical, 3)
                        .background(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(isSel ? tokens.accent.opacity(0.28) : Color.clear)
                        )
                    }
                }
                .frame(width: hudSize.width * 0.42)

                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(tokens.accent.opacity(isDark ? 0.34 : 0.22))
                    .overlay(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .stroke(tokens.accent.opacity(0.75), lineWidth: 1)
                    )
                    .frame(width: hudSize.width * 0.48, height: hudSize.height * 0.72)
            }
            .frame(width: hudSize.width * 0.94)

        case .appIcons:
            HStack(spacing: 10) {
                ForEach(0..<3, id: \.self) { idx in
                    let isSel = idx == 1
                    ZStack(alignment: .topTrailing) {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(accents[idx])
                            .frame(width: 30, height: 30)
                        if cCfg.appearance.showDockBadges && idx == 0 {
                            Circle().fill(Color.red).frame(width: 7, height: 7).offset(x: 2, y: -2)
                        }
                    }
                    .padding(4)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(isSel ? tokens.accent.opacity(0.26) : Color.clear)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .stroke(isSel ? tokens.accent : Color.clear, lineWidth: 1.2)
                    )
                }
            }
            .frame(width: hudSize.width * 0.88, height: hudSize.height * 0.62)

        case .titles:
            VStack(spacing: 4) {
                ForEach(0..<3, id: \.self) { idx in
                    let isSel = idx == 1
                    HStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                            .fill(accents[idx])
                            .frame(width: 11, height: 11)
                        RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                            .fill(isSel ? fgPrimary : fgMuted)
                            .frame(width: idx == 1 ? 82 : 66, height: 4.5)
                        Spacer(minLength: 0)
                        if cCfg.appearance.showStatusIcons && idx == 2 {
                            Circle().fill(fgMuted).frame(width: 5, height: 5)
                        }
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(isSel ? tokens.accent.opacity(0.28) : cardFill.opacity(0.5))
                    )
                }
            }
            .frame(width: hudSize.width * 0.90)
        }
    }

    // MARK: - Subtab 1: Shortcuts & Controls

    private var shortcutsAndControlsTab: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Native Command+Tab Override
            // Native Command+Tab 3-way Mode (Off | Enhance | Replace)
            SCSectionCard(tokens: tokens, padding: 20) {
                VStack(alignment: .leading, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(CmdTabStrings.text(.nativeModeTitle))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(tokens.textPrimary)
                        Text(CmdTabStrings.text(.nativeModeSubtitle))
                            .font(.system(size: 11.5))
                            .foregroundStyle(tokens.textMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    let modeBinding = Binding<CmdTabNativeMode>(
                        get: { cCfg.nativeMode },
                        set: { mode in
                            let safeMode: CmdTabNativeMode = (mode == .replace && !runtime.canOverrideNativeCommandTab) ? .off : mode
                            appState.updateCmdTabConfig { $0.nativeMode = safeMode }
                        }
                    )

                    ViewThatFits(in: .horizontal) {
                        SCSegmentedPillSwitch(
                            options: CmdTabNativeMode.allCases,
                            selection: modeBinding,
                            tokens: tokens,
                            titleProvider: { $0.localizedTitle }
                        )
                        Picker(CmdTabStrings.text(.nativeModeTitle), selection: modeBinding) {
                            ForEach(CmdTabNativeMode.allCases) { mode in
                                Text(mode.localizedTitle).tag(mode)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                    }

                    if cCfg.nativeMode == .enhance {
                        SCHairlineDivider(tokens: tokens)
                        SCSettingRow(
                            title: CmdTabStrings.text(.stripPositionLabel),
                            subtitle: nil,
                            tokens: tokens
                        ) {
                            let posBinding = Binding<CmdTabStripPosition>(
                                get: { cCfg.enhancementStripPosition },
                                set: { pos in appState.updateCmdTabConfig { $0.enhancementStripPosition = pos } }
                            )
                            ViewThatFits(in: .horizontal) {
                                SCSegmentedPillSwitch(
                                    options: CmdTabStripPosition.allCases,
                                    selection: posBinding,
                                    tokens: tokens,
                                    titleProvider: { $0.localizedTitle }
                                )
                                Picker(CmdTabStrings.text(.stripPositionLabel), selection: posBinding) {
                                    ForEach(CmdTabStripPosition.allCases) { pos in
                                        Text(pos.localizedTitle).tag(pos)
                                    }
                                }
                                .labelsHidden()
                                .pickerStyle(.menu)
                            }
                        }
                    }

                    Text(CmdTabStrings.text(.overrideCmdTabSafetyNote))
                        .font(.system(size: 11))
                        .foregroundStyle(tokens.textMuted)
                }
            }

            // Trigger Shortcuts
            SCSectionCard(tokens: tokens, padding: 20) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        SCSectionOverline(title: CmdTabStrings.text(.shortcutSlotsTitle), tokens: tokens)
                        Spacer()
                        if cCfg.shortcuts.count < CmdTabConfig.maxShortcuts {
                            Button {
                                appState.updateCmdTabConfig { cfg in
                                    cfg.shortcuts.append(
                                        CmdTabShortcutSlot(
                                            name: "\(CmdTabStrings.text(.shortcutSlotDefaultName)) \(cfg.shortcuts.count + 1)",
                                            isEnabled: true,
                                            trigger: KeyCombo(keyCode: UInt16(kVK_Space), modifiers: [.option, .shift])
                                        )
                                    )
                                }
                            } label: {
                                Label(CmdTabStrings.text(.addShortcutButton), systemImage: "plus")
                            }
                            .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
                        }
                    }

                    ForEach(Array(cCfg.shortcuts.enumerated()), id: \.element.id) { idx, slot in
                        if idx > 0 { SCHairlineDivider(tokens: tokens) }
                        shortcutSlotEditor(slot: slot, canDelete: cCfg.shortcuts.count > 1)
                    }
                }
            }

            // Active Controls & Trackpad
            SCSectionCard(tokens: tokens, padding: 20) {
                VStack(alignment: .leading, spacing: 12) {
                    SCSectionOverline(title: CmdTabStrings.text(.activeControlsTitle), tokens: tokens)

                    toggleRow(CmdTabStrings.text(.arrowKeysToggle), isOn: Binding(get: { cCfg.controls.arrowKeysEnabled }, set: { v in appState.updateCmdTabConfig { $0.controls.arrowKeysEnabled = v } }))
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(CmdTabStrings.text(.vimKeysToggle), isOn: Binding(get: { cCfg.controls.vimKeysEnabled }, set: { v in appState.updateCmdTabConfig { $0.controls.vimKeysEnabled = v } }))
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(CmdTabStrings.text(.mouseHoverToggle), isOn: Binding(get: { cCfg.controls.mouseHoverEnabled }, set: { v in appState.updateCmdTabConfig { $0.controls.mouseHoverEnabled = v } }))
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(CmdTabStrings.text(.middleClickCloseToggle), isOn: Binding(get: { cCfg.controls.middleClickToClose }, set: { v in appState.updateCmdTabConfig { $0.controls.middleClickToClose = v } }))
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(CmdTabStrings.text(.scrollWheelToggle), isOn: Binding(get: { cCfg.controls.scrollWheelEnabled }, set: { v in appState.updateCmdTabConfig { $0.controls.scrollWheelEnabled = v } }))
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(CmdTabStrings.text(.actionKeysToggle), isOn: Binding(get: { cCfg.controls.actionKeysEnabled }, set: { v in appState.updateCmdTabConfig { $0.controls.actionKeysEnabled = v } }))
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(CmdTabStrings.text(.showHintsToggle), isOn: Binding(get: { cCfg.controls.showSearchHint }, set: { v in appState.updateCmdTabConfig { $0.controls.showSearchHint = v } }))
                    SCHairlineDivider(tokens: tokens)
                    SCSettingRow(title: CmdTabStrings.text(.cursorFollowLabel), subtitle: nil, tokens: tokens) {
                        enumMenu(
                            options: CmdTabCursorFollowFocus.allCases,
                            selection: cCfg.controls.cursorFollowFocus,
                            label: { $0.localizedTitle }
                        ) { picked in
                            appState.updateCmdTabConfig { $0.controls.cursorFollowFocus = picked }
                        }
                    }
                }
            }

            // Trackpad Gesture
            SCSectionCard(tokens: tokens, padding: 20) {
                VStack(alignment: .leading, spacing: 12) {
                    SCSectionOverline(title: CmdTabStrings.text(.trackpadTitle), tokens: tokens)
                    SCSettingRow(title: CmdTabStrings.text(.trackpadGestureLabel), subtitle: nil, tokens: tokens) {
                        enumMenu(
                            options: CmdTabTrackpadGesture.allCases,
                            selection: cCfg.trackpadGesture,
                            label: { $0.localizedTitle }
                        ) { picked in
                            appState.updateCmdTabConfig { $0.trackpadGesture = picked }
                        }
                    }
                    if cCfg.trackpadGesture != .disabled {
                        SCHairlineDivider(tokens: tokens)
                        toggleRow(CmdTabStrings.text(.trackpadHapticsToggle), isOn: Binding(get: { cCfg.trackpadHapticFeedback }, set: { v in appState.updateCmdTabConfig { $0.trackpadHapticFeedback = v } }))
                    }
                }
            }
        }
    }

    private func shortcutSlotEditor(slot: CmdTabShortcutSlot, canDelete: Bool) -> some View {
        let isRecording = (recordingSlotID == slot.id)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Toggle("", isOn: Binding(
                    get: { slot.isEnabled },
                    set: { on in mutateSlot(id: slot.id) { $0.isEnabled = on } }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .accessibilityLabel(slot.name)

                Text(slot.name)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(tokens.textPrimary)

                Spacer()

                Button {
                    if isRecording {
                        stopShortcutRecording()
                    } else {
                        startShortcutRecording(for: slot.id)
                    }
                } label: {
                    Text(isRecording ? CmdTabStrings.text(.recordingShortcutPrompt) : slot.trigger.displayTitle)
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundStyle(isRecording ? tokens.onAccent : tokens.textPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(isRecording ? tokens.accent : tokens.surfaceControl)
                        )
                        .overlay {
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .stroke(isRecording ? tokens.accent : tokens.borderSubtle, lineWidth: 1)
                        }
                }
                .buttonStyle(.plain)

                if canDelete {
                    Button {
                        appState.updateCmdTabConfig { cfg in
                            cfg.shortcuts.removeAll { $0.id == slot.id }
                        }
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 12))
                            .foregroundStyle(tokens.textMuted)
                            .frame(width: 28, height: 28)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(CmdTabStrings.text(.deleteButton))
                    .accessibilityLabel(CmdTabStrings.text(.deleteButton))
                }
            }

            // Compact filter matrix
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                filterRow(CmdTabStrings.text(.releaseBehaviorLabel)) {
                    enumMenu(options: CmdTabShortcutStyle.allCases, selection: slot.shortcutStyle, label: { $0.localizedTitle }) { val in
                        mutateSlot(id: slot.id) { $0.shortcutStyle = val }
                    }
                }
                filterRow(CmdTabStrings.text(.appsFilterLabel)) {
                    enumMenu(options: CmdTabAppsFilter.allCases, selection: slot.appsToShow, label: { $0.localizedTitle }) { val in
                        mutateSlot(id: slot.id) { $0.appsToShow = val }
                    }
                }
                filterRow(CmdTabStrings.text(.spacesFilterLabel)) {
                    enumMenu(options: CmdTabSpacesFilter.allCases, selection: slot.spacesToShow, label: { $0.localizedTitle }) { val in
                        mutateSlot(id: slot.id) { $0.spacesToShow = val }
                    }
                }
                filterRow(CmdTabStrings.text(.screensFilterLabel)) {
                    enumMenu(options: CmdTabScreensFilter.allCases, selection: slot.screensToShow, label: { $0.localizedTitle }) { val in
                        mutateSlot(id: slot.id) { $0.screensToShow = val }
                    }
                }
                filterRow(CmdTabStrings.text(.minimizedLabel)) {
                    enumMenu(options: CmdTabShowHow.allCases, selection: slot.showMinimized, label: { $0.localizedTitle }) { val in
                        mutateSlot(id: slot.id) { $0.showMinimized = val }
                    }
                }
                filterRow(CmdTabStrings.text(.hiddenLabel)) {
                    enumMenu(options: CmdTabShowHow.allCases, selection: slot.showHidden, label: { $0.localizedTitle }) { val in
                        mutateSlot(id: slot.id) { $0.showHidden = val }
                    }
                }
                filterRow(CmdTabStrings.text(.fullscreenLabel)) {
                    enumMenu(options: CmdTabShowHow.allCases, selection: slot.showFullscreen, label: { $0.localizedTitle }) { val in
                        mutateSlot(id: slot.id) { $0.showFullscreen = val }
                    }
                }
                filterRow(CmdTabStrings.text(.windowlessLabel)) {
                    enumMenu(options: CmdTabShowHow.allCases, selection: slot.showWindowlessApps, label: { $0.localizedTitle }) { val in
                        mutateSlot(id: slot.id) { $0.showWindowlessApps = val }
                    }
                }
                filterRow(CmdTabStrings.text(.groupByAppLabel)) {
                    enumMenu(options: CmdTabGroupApps.allCases, selection: slot.groupByApp, label: { $0.localizedTitle }) { val in
                        mutateSlot(id: slot.id) { $0.groupByApp = val }
                    }
                }
                filterRow(CmdTabStrings.text(.windowOrderLabel)) {
                    enumMenu(options: CmdTabWindowOrder.allCases, selection: slot.windowOrder, label: { $0.localizedTitle }) { val in
                        mutateSlot(id: slot.id) { $0.windowOrder = val }
                    }
                }
            }
            .padding(.top, 2)
        }
    }

    private func filterRow<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 11.5))
                .foregroundStyle(tokens.textSecondary)
                .lineLimit(1)
            Spacer(minLength: 4)
            content()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(tokens.surfaceControl.opacity(0.6))
        )
    }

    // MARK: - Subtab 2: Appearance

    private var appearanceTab: some View {
        VStack(alignment: .leading, spacing: 16) {
            SCSectionCard(tokens: tokens, padding: 20) {
                VStack(alignment: .leading, spacing: 14) {
                    SCSectionOverline(title: CmdTabStrings.text(.styleLabel), tokens: tokens)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], spacing: 10) {
                        styleTile(.thumbnails, symbol: "rectangle.grid.2x2", title: CmdTabStrings.text(.styleThumbnails), subtitle: CmdTabStrings.text(.styleThumbnailsSub))
                        styleTile(.stage, symbol: "rectangle.topthird.inset.filled", title: CmdTabStrings.text(.styleStage), subtitle: CmdTabStrings.text(.styleStageSub))
                        styleTile(.list, symbol: "sidebar.left", title: CmdTabStrings.text(.styleList), subtitle: CmdTabStrings.text(.styleListSub))
                        styleTile(.appIcons, symbol: "square.grid.3x2", title: CmdTabStrings.text(.styleAppIcons), subtitle: CmdTabStrings.text(.styleAppIconsSub))
                        styleTile(.titles, symbol: "list.bullet", title: CmdTabStrings.text(.styleTitles), subtitle: CmdTabStrings.text(.styleTitlesSub))
                    }
                }
            }

            SCSectionCard(tokens: tokens, padding: 20) {
                VStack(alignment: .leading, spacing: 12) {
                    SCSettingRow(title: CmdTabStrings.text(.sizeLabel), subtitle: nil, tokens: tokens) {
                        let sizeBinding = Binding<CmdTabAppearanceSize>(
                            get: { cCfg.appearance.size },
                            set: { v in appState.updateCmdTabConfig { $0.appearance.size = v } }
                        )
                        ViewThatFits(in: .horizontal) {
                            SCSegmentedPillSwitch(
                                options: CmdTabAppearanceSize.allCases,
                                selection: sizeBinding,
                                tokens: tokens,
                                titleProvider: { $0.localizedTitle }
                            )
                            Picker(CmdTabStrings.text(.sizeLabel), selection: sizeBinding) {
                                ForEach(CmdTabAppearanceSize.allCases) { sz in
                                    Text(sz.localizedTitle).tag(sz)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                        }
                    }
                    SCHairlineDivider(tokens: tokens)
                    SCSettingRow(title: CmdTabStrings.text(.themeLabel), subtitle: nil, tokens: tokens) {
                        let themeBinding = Binding<CmdTabThemeMode>(
                            get: { cCfg.appearance.theme },
                            set: { v in appState.updateCmdTabConfig { $0.appearance.theme = v } }
                        )
                        ViewThatFits(in: .horizontal) {
                            SCSegmentedPillSwitch(
                                options: CmdTabThemeMode.allCases,
                                selection: themeBinding,
                                tokens: tokens,
                                titleProvider: { $0.localizedTitle }
                            )
                            Picker(CmdTabStrings.text(.themeLabel), selection: themeBinding) {
                                ForEach(CmdTabThemeMode.allCases) { mode in
                                    Text(mode.localizedTitle).tag(mode)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                        }
                    }
                    SCHairlineDivider(tokens: tokens)
                    SCSettingRow(title: CmdTabStrings.text(.showOnScreenLabel), subtitle: nil, tokens: tokens) {
                        enumMenu(options: CmdTabShowOnScreen.allCases, selection: cCfg.appearance.showOnScreen, label: { $0.localizedTitle }) { val in
                            appState.updateCmdTabConfig { $0.appearance.showOnScreen = val }
                        }
                    }
                    SCHairlineDivider(tokens: tokens)
                    SCSettingRow(title: CmdTabStrings.text(.titleDisplayLabel), subtitle: nil, tokens: tokens) {
                        enumMenu(options: CmdTabTitleDisplay.allCases, selection: cCfg.appearance.titleDisplay, label: { $0.localizedTitle }) { val in
                            appState.updateCmdTabConfig { $0.appearance.titleDisplay = val }
                        }
                    }
                    SCHairlineDivider(tokens: tokens)
                    SCSettingRow(title: CmdTabStrings.text(.titleTruncationLabel), subtitle: nil, tokens: tokens) {
                        enumMenu(options: CmdTabTitleTruncation.allCases, selection: cCfg.appearance.titleTruncation, label: { $0.localizedTitle }) { val in
                            appState.updateCmdTabConfig { $0.appearance.titleTruncation = val }
                        }
                    }
                    SCHairlineDivider(tokens: tokens)
                    SCThinSliderRow(
                        title: CmdTabStrings.text(.displayDelayLabel),
                        valueText: "\(cCfg.appearance.windowDisplayDelayMs) ms",
                        value: Binding(
                            get: { Double(cCfg.appearance.windowDisplayDelayMs) },
                            set: { v in appState.updateCmdTabConfig { $0.appearance.windowDisplayDelayMs = Int(v.rounded()) } }
                        ),
                        range: Double(CmdTabConfig.minDisplayDelayMs)...Double(CmdTabConfig.maxDisplayDelayMs),
                        step: 10,
                        tokens: tokens
                    )
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(CmdTabStrings.text(.autoCompactToggle), isOn: Binding(
                        get: { cCfg.appearance.autoCompactThreshold != nil },
                        set: { on in
                            appState.updateCmdTabConfig {
                                $0.appearance.autoCompactThreshold = on ? 6 : nil
                            }
                        }
                    ))
                    if let threshold = cCfg.appearance.autoCompactThreshold {
                        SCThinSliderRow(
                            title: CmdTabStrings.text(.autoCompactThresholdLabel),
                            valueText: "\(threshold)",
                            value: Binding(
                                get: { Double(threshold) },
                                set: { v in appState.updateCmdTabConfig { $0.appearance.autoCompactThreshold = Int(v.rounded()) } }
                            ),
                            range: Double(CmdTabAppearanceConfig.minAutoCompactThreshold)...Double(CmdTabAppearanceConfig.maxAutoCompactThreshold),
                            step: 1,
                            tokens: tokens
                        )
                    }
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(CmdTabStrings.text(.statusIconsToggle), isOn: Binding(get: { cCfg.appearance.showStatusIcons }, set: { v in appState.updateCmdTabConfig { $0.appearance.showStatusIcons = v } }))
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(CmdTabStrings.text(.spaceBadgesToggle), isOn: Binding(get: { cCfg.appearance.showSpaceBadges }, set: { v in appState.updateCmdTabConfig { $0.appearance.showSpaceBadges = v } }))
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(CmdTabStrings.text(.trafficLightsToggle), isOn: Binding(get: { cCfg.appearance.showTrafficLightsOnHover }, set: { v in appState.updateCmdTabConfig { $0.appearance.showTrafficLightsOnHover = v } }))
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(CmdTabStrings.text(.previewSelectedToggle), isOn: Binding(get: { cCfg.appearance.previewSelectedWindow }, set: { v in appState.updateCmdTabConfig { $0.appearance.previewSelectedWindow = v } }))
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(CmdTabStrings.text(.fadeOutToggle), isOn: Binding(get: { cCfg.appearance.fadeOutAnimation }, set: { v in appState.updateCmdTabConfig { $0.appearance.fadeOutAnimation = v } }))
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(CmdTabStrings.text(.animationsToggle), isOn: Binding(get: { cCfg.appearance.panelAnimations }, set: { v in appState.updateCmdTabConfig { $0.appearance.panelAnimations = v } }))
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(CmdTabStrings.text(.dockBadgesToggle), isOn: Binding(get: { cCfg.appearance.showDockBadges }, set: { v in appState.updateCmdTabConfig { $0.appearance.showDockBadges = v } }))
                    SCHairlineDivider(tokens: tokens)
                    toggleRow(CmdTabStrings.text(.liveRefreshToggle), isOn: Binding(get: { cCfg.appearance.liveThumbnailRefresh }, set: { v in appState.updateCmdTabConfig { $0.appearance.liveThumbnailRefresh = v } }))
                    if cCfg.appearance.style == .list {
                        SCHairlineDivider(tokens: tokens)
                        SCThinSliderRow(
                            title: CmdTabStrings.text(.listPanelWidthLabel),
                            valueText: "\(Int((cCfg.appearance.listPanelWidthScale * 100).rounded()))%",
                            value: Binding(
                                get: { cCfg.appearance.listPanelWidthScale },
                                set: { v in
                                    let clamped = min(max(v, CmdTabAppearanceConfig.minListPanelWidthScale), CmdTabAppearanceConfig.maxListPanelWidthScale)
                                    appState.updateCmdTabConfig { $0.appearance.listPanelWidthScale = clamped }
                                }
                            ),
                            range: CmdTabAppearanceConfig.minListPanelWidthScale...CmdTabAppearanceConfig.maxListPanelWidthScale,
                            step: 0.05,
                            tokens: tokens
                        )
                    }
                    SCHairlineDivider(tokens: tokens)
                    SCSettingRow(
                        title: CmdTabStrings.text(.backgroundPrewarmToggle),
                        subtitle: CmdTabStrings.text(.backgroundPrewarmSubtitle),
                        tokens: tokens
                    ) {
                        Toggle("", isOn: Binding(get: { cCfg.appearance.backgroundPrewarm }, set: { v in appState.updateCmdTabConfig { $0.appearance.backgroundPrewarm = v } }))
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .controlSize(.small)
                            .accessibilityLabel(CmdTabStrings.text(.backgroundPrewarmToggle))
                    }
                    SCHairlineDivider(tokens: tokens)
                    VStack(alignment: .leading, spacing: 6) {
                        SCSettingRow(
                            title: CmdTabStrings.text(.browserTabsToggle),
                            subtitle: CmdTabStrings.text(.browserTabsSubtitle),
                            tokens: tokens
                        ) {
                            Toggle("", isOn: Binding(
                                get: { cCfg.appearance.searchBrowserTabs },
                                set: { enabled in
                                    appState.updateCmdTabConfig { $0.appearance.searchBrowserTabs = enabled }
                                    if enabled {
                                        let customIDs = cCfg.appearance.customChromiumBrowserBundleIDs
                                        Task { @MainActor in
                                            deniedBrowserNames = await CmdTabBrowserTabsService.requestAutomationForRunningBrowsers(customChromiumBundleIDs: customIDs)
                                        }
                                    } else {
                                        deniedBrowserNames = []
                                    }
                                }
                            ))
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .controlSize(.small)
                            .accessibilityLabel(CmdTabStrings.text(.browserTabsToggle))
                        }
                        if cCfg.appearance.searchBrowserTabs {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(CmdTabStrings.text(.customBrowsersLabel))
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(tokens.textSecondary)
                                HStack(spacing: 8) {
                                    TextField("company.thebrowser.Browser, net.imput.helium", text: $customBrowsersDraft)
                                        .textFieldStyle(.roundedBorder)
                                        .font(.system(size: 12, design: .monospaced))
                                        .onSubmit {
                                            applyCustomBrowsersDraft()
                                        }
                                        .accessibilityLabel(CmdTabStrings.text(.customBrowsersLabel))
                                    Button(CmdTabStrings.text(.customBrowsersApplyButton)) {
                                        applyCustomBrowsersDraft()
                                    }
                                    .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
                                }
                                Text(CmdTabStrings.text(.customBrowsersHint))
                                    .font(.system(size: 11))
                                    .foregroundStyle(tokens.textMuted)
                            }
                            .padding(.top, 4)
                            .onAppear {
                                if !didLoadCustomBrowsersDraft {
                                    customBrowsersDraft = cCfg.appearance.customChromiumBrowserBundleIDs.joined(separator: ", ")
                                    didLoadCustomBrowsersDraft = true
                                }
                            }
                        }
                        if cCfg.appearance.searchBrowserTabs && !deniedBrowserNames.isEmpty {
                            HStack(spacing: 8) {
                                Text(String(format: CmdTabStrings.text(.browserTabsDeniedNote), deniedBrowserNames.joined(separator: ", ")))
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(tokens.statusWarningText)
                                Spacer(minLength: 4)
                                Button(CmdTabStrings.text(.openAutomationButton)) {
                                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation") {
                                        NSWorkspace.shared.open(url)
                                    }
                                }
                                .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
                            }
                        }
                    }
                }
            }
        }
    }

    private func styleTile(_ style: CmdTabAppearanceStyle, symbol: String, title: String, subtitle: String) -> some View {
        let isSelected = (cCfg.appearance.style == style)
        return Button {
            appState.updateCmdTabConfig { $0.appearance.style = style }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(isSelected ? tokens.accentText : tokens.textSecondary)
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(tokens.textPrimary)
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(tokens.textMuted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isSelected ? tokens.accentSoft : tokens.surfaceControl)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(isSelected ? tokens.accent : tokens.borderSubtle, lineWidth: isSelected ? 2 : 1)
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Subtab 3: Exceptions

    private var exceptionsTab: some View {
        SCSectionCard(tokens: tokens, padding: 20) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        SCSectionOverline(title: CmdTabStrings.text(.exceptionsTitle), tokens: tokens)
                        Text(CmdTabStrings.text(.exceptionsSubtitle))
                            .font(.system(size: 12))
                            .foregroundStyle(tokens.textMuted)
                    }
                    Spacer()
                    Button {
                        showAppPickerSheet = true
                    } label: {
                        Label(CmdTabStrings.text(.pickAppButton), systemImage: "plus")
                    }
                    .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
                }

                if cCfg.exceptions.isEmpty {
                    Text(CmdTabStrings.text(.exceptionsEmpty))
                        .font(.system(size: 12))
                        .foregroundStyle(tokens.textMuted)
                        .padding(.vertical, 10)
                } else {
                    ForEach(Array(cCfg.exceptions.enumerated()), id: \.element.id) { idx, ex in
                        if idx > 0 { SCHairlineDivider(tokens: tokens) }
                        HStack(spacing: 12) {
                            SCAppIconBadge(
                                displayName: ex.displayName,
                                bundleIdentifier: ex.bundleIdentifier,
                                filePath: nil,
                                size: 24
                            )
                            Text(ex.displayName)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(tokens.textPrimary)
                                .lineLimit(1)
                            Spacer()
                            enumMenu(options: CmdTabHidePolicy.allCases, selection: ex.hidePolicy, label: { $0.localizedTitle }) { val in
                                mutateException(id: ex.id) { $0.hidePolicy = val }
                            }
                            enumMenu(options: CmdTabIgnorePolicy.allCases, selection: ex.ignoreShortcutPolicy, label: { $0.localizedTitle }) { val in
                                mutateException(id: ex.id) { $0.ignoreShortcutPolicy = val }
                            }
                            Button {
                                appState.updateCmdTabConfig { cfg in
                                    cfg.exceptions.removeAll { $0.id == ex.id }
                                }
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(tokens.textMuted)
                                    .frame(width: 28, height: 28)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(CmdTabStrings.text(.deleteButton)) \(ex.displayName)")
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
        }
    }

    // MARK: - Subtab 4: Permissions & Status

    private var permissionsTab: some View {
        VStack(alignment: .leading, spacing: 16) {
            SCSectionCard(tokens: tokens, padding: 20) {
                VStack(alignment: .leading, spacing: 12) {
                    SCSectionOverline(title: CmdTabStrings.text(.permissionsCardTitle), tokens: tokens)

                    SCSettingRow(
                        title: CmdTabStrings.text(.permAccessibilityTitle),
                        subtitle: CmdTabStrings.text(.permAccessibilityDesc),
                        tokens: tokens
                    ) {
                        if appState.permissionStatus.minimumGranted {
                            SCStatusPill(
                                title: CmdTabStrings.text(.permGranted),
                                color: tokens.statusPositive,
                                textColor: tokens.statusPositiveText,
                                tokens: tokens
                            )
                        } else {
                            Button {
                                SideClickPermissionFlowBridge.shared.requestAccessibility()
                            } label: {
                                SCStatusPill(
                                    title: CmdTabStrings.text(.permNeeded),
                                    color: tokens.statusWarning,
                                    textColor: tokens.statusWarningText,
                                    tokens: tokens
                                )
                                .frame(minHeight: 24)
                                .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint(L10n.text(.mappingsOpenPermissions))
                        }
                    }

                    SCHairlineDivider(tokens: tokens)

                    SCSettingRow(
                        title: CmdTabStrings.text(.permScreenRecTitle),
                        subtitle: CmdTabStrings.text(.permScreenRecDesc),
                        tokens: tokens
                    ) {
                        switch runtime.screenRecordingStatus {
                        case .granted:
                            SCStatusPill(
                                title: CmdTabStrings.text(.permGranted),
                                color: tokens.statusPositive,
                                textColor: tokens.statusPositiveText,
                                tokens: tokens
                            )
                        case .skipped:
                            Button(CmdTabStrings.text(.screenRecReenableButton)) {
                                appState.updateCmdTabConfig { $0.screenRecordingSkipped = false }
                                SideClickPermissionFlowBridge.shared.requestScreenRecording()
                            }
                            .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
                        case .notGranted:
                            Button(CmdTabStrings.text(.screenRecGrantButton)) {
                                SideClickPermissionFlowBridge.shared.requestScreenRecording()
                            }
                            .buttonStyle(SCPrimaryButtonStyle(tokens: tokens))
                        }
                    }
                }
            }

            SCSectionCard(tokens: tokens, padding: 20) {
                VStack(alignment: .leading, spacing: 10) {
                    SCSectionOverline(title: CmdTabStrings.text(.bridgeCardTitle), tokens: tokens)
                    Text(runtime.bridgeAvailable ? CmdTabStrings.text(.bridgeSpacesReady) : CmdTabStrings.text(.bridgeSpacesFallback))
                        .font(.system(size: 12))
                        .foregroundStyle(tokens.textSecondary)
                    Text(CmdTabStrings.text(.bridgeNativeCmdTabNote))
                        .font(.system(size: 11.5))
                        .foregroundStyle(tokens.textMuted)
                }
            }

            HStack {
                Spacer()
                Button(CmdTabStrings.text(.resetDefaults)) {
                    showResetConfirm = true
                }
                .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
            }
        }
    }

    // MARK: - Helpers

    private func applyCustomBrowsersDraft() {
        let sanitized = CmdTabBrowserTabsService.parseCustomBundleIDsCSV(customBrowsersDraft)
        appState.updateCmdTabConfig { $0.appearance.customChromiumBrowserBundleIDs = sanitized }
        customBrowsersDraft = sanitized.joined(separator: ", ")
        if cCfg.appearance.searchBrowserTabs && !sanitized.isEmpty {
            Task { @MainActor in
                deniedBrowserNames = await CmdTabBrowserTabsService.requestAutomationForRunningBrowsers(customChromiumBundleIDs: sanitized)
            }
        }
    }

    private func toggleRow(_ title: String, isOn: Binding<Bool>) -> some View {
        SCSettingRow(title: title, subtitle: nil, tokens: tokens) {
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .accessibilityLabel(title)
        }
    }

    private func enumMenu<T: Hashable>(
        options: [T],
        selection: T,
        label: @escaping (T) -> String,
        onSelect: @escaping (T) -> Void
    ) -> some View {
        Menu {
            ForEach(options, id: \.self) { opt in
                Button {
                    onSelect(opt)
                } label: {
                    if opt == selection {
                        Label(label(opt), systemImage: "checkmark")
                    } else {
                        Text(label(opt))
                    }
                }
            }
        } label: {
            SCInlineDropdownLabel(value: label(selection), tokens: tokens)
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
    }

    private func mutateSlot(id: UUID, _ mutate: (inout CmdTabShortcutSlot) -> Void) {
        appState.updateCmdTabConfig { cfg in
            if let idx = cfg.shortcuts.firstIndex(where: { $0.id == id }) {
                mutate(&cfg.shortcuts[idx])
            }
        }
    }

    private func mutateException(id: UUID, _ mutate: (inout CmdTabAppException) -> Void) {
        appState.updateCmdTabConfig { cfg in
            if let idx = cfg.exceptions.firstIndex(where: { $0.id == id }) {
                mutate(&cfg.exceptions[idx])
            }
        }
    }

    private func startShortcutRecording(for slotID: UUID) {
        stopShortcutRecording()
        recordingSlotID = slotID
        keyRecordMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { event in
            let code = UInt16(event.keyCode)
            if code == UInt16(kVK_Escape) {
                stopShortcutRecording()
                return nil
            }
            guard !KeyCodeLookup.isModifierKeyCode(code) else { return nil }
            let mods = ModifierFlags(nsEventFlags: event.modifierFlags).intersection(.allSupported)
            let combo = KeyCombo(keyCode: code, modifiers: mods)
            guard GlobalHotkeyManager.isValidGlobalHotkey(combo) else {
                NSSound.beep()
                return nil
            }
            mutateSlot(id: slotID) { $0.trigger = combo }
            stopShortcutRecording()
            return nil
        }
    }

    private func stopShortcutRecording() {
        if let keyRecordMonitor {
            NSEvent.removeMonitor(keyRecordMonitor)
            self.keyRecordMonitor = nil
        }
        recordingSlotID = nil
    }
}

// MARK: - Installed App Picker Sheet (reusing InstalledApplicationScanner)

private struct CmdTabAppPickerSheet: View {
    let existingBundleIDs: Set<String>
    let tokens: SideClickTokens
    let onSelect: (_ bundleID: String, _ displayName: String) -> Void
    let onCancel: () -> Void

    @State private var query: String = ""
    @State private var apps: [DiscoveredAppInfo] = []
    @State private var isLoading: Bool = true

    private var filteredRunning: [DiscoveredAppInfo] {
        filter(apps.filter(\.isRunning))
    }

    private var filteredInstalled: [DiscoveredAppInfo] {
        filter(apps.filter { !$0.isRunning })
    }

    private func filter(_ list: [DiscoveredAppInfo]) -> [DiscoveredAppInfo] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return list }
        return list.filter { $0.appName.localizedStandardContains(q) || $0.bundleIdentifier.localizedStandardContains(q) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(CmdTabStrings.text(.pickAppButton))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(tokens.textPrimary)
                Spacer()
                Button(CmdTabStrings.text(.cancelButton), action: onCancel)
                    .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
            }

            TextField(CmdTabStrings.text(.searchPlaceholder), text: $query)
                .textFieldStyle(.roundedBorder)

            if isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 160)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 4) {
                        if !filteredRunning.isEmpty {
                            SCSectionOverline(title: CmdTabStrings.text(.runningAppsHeader), tokens: tokens)
                                .padding(.top, 4)
                            ForEach(filteredRunning) { entry in
                                appRow(entry)
                            }
                        }
                        if !filteredInstalled.isEmpty {
                            SCSectionOverline(title: CmdTabStrings.text(.installedAppsHeader), tokens: tokens)
                                .padding(.top, 10)
                            ForEach(filteredInstalled) { entry in
                                appRow(entry)
                            }
                        }
                        Text(CmdTabStrings.text(.customFolderNote))
                            .font(.system(size: 11))
                            .foregroundStyle(tokens.textMuted)
                            .padding(.top, 10)
                    }
                }
            }
        }
        .padding(20)
        .frame(width: 420, height: 460)
        .background(tokens.surfaceCanvas)
        .task {
            let ownPID = ProcessInfo.processInfo.processIdentifier
            let running = NSWorkspace.shared.runningApplications
                .filter { $0.activationPolicy == .regular && $0.processIdentifier != ownPID }
                .compactMap { app -> FrontmostAppInfo? in
                    guard let bid = app.bundleIdentifier else { return nil }
                    return FrontmostAppInfo(
                        bundleIdentifier: bid,
                        appName: app.localizedName ?? bid,
                        bundlePath: app.bundleURL?.path
                    )
                }
            let loaded = await Task.detached(priority: .userInitiated) {
                let installed = InstalledApplicationScanner.scanInstalledApplications()
                return InstalledApplicationScanner.merge(running: running, installed: installed)
            }.value
            apps = loaded
            isLoading = false
        }
    }

    private func appRow(_ entry: DiscoveredAppInfo) -> some View {
        let alreadyAdded = existingBundleIDs.contains(entry.bundleIdentifier.lowercased())
        return Button {
            guard !alreadyAdded else { return }
            onSelect(entry.bundleIdentifier, entry.appName)
        } label: {
            HStack(spacing: 10) {
                SCAppIconBadge(
                    displayName: entry.appName,
                    bundleIdentifier: entry.bundleIdentifier,
                    filePath: entry.bundlePath,
                    size: 22
                )
                Text(entry.appName)
                    .font(.system(size: 13))
                    .foregroundStyle(alreadyAdded ? tokens.textMuted : tokens.textPrimary)
                    .lineLimit(1)
                Spacer()
                if alreadyAdded {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(tokens.accentText)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 7).fill(tokens.surfaceControl.opacity(0.45)))
        }
        .buttonStyle(.plain)
        .disabled(alreadyAdded)
    }
}

// MARK: - Localized Enum Titles

extension CmdTabAppearanceStyle {
    var localizedTitle: String {
        switch self {
        case .thumbnails: return CmdTabStrings.text(.styleThumbnails)
        case .stage: return CmdTabStrings.text(.styleStage)
        case .list: return CmdTabStrings.text(.styleList)
        case .appIcons: return CmdTabStrings.text(.styleAppIcons)
        case .titles: return CmdTabStrings.text(.styleTitles)
        }
    }
}

extension CmdTabAppearanceSize {
    var localizedTitle: String {
        switch self {
        case .auto: return CmdTabStrings.text(.sizeAuto)
        case .small: return CmdTabStrings.text(.sizeSmall)
        case .medium: return CmdTabStrings.text(.sizeMedium)
        case .large: return CmdTabStrings.text(.sizeLarge)
        }
    }
}

extension CmdTabThemeMode {
    var localizedTitle: String {
        switch self {
        case .system: return CmdTabStrings.text(.themeSystem)
        case .light: return CmdTabStrings.text(.themeLight)
        case .dark: return CmdTabStrings.text(.themeDark)
        }
    }
}

extension CmdTabShowOnScreen {
    var localizedTitle: String {
        switch self {
        case .active: return CmdTabStrings.text(.screenActive)
        case .mouse: return CmdTabStrings.text(.screenMouse)
        case .main: return CmdTabStrings.text(.screenMain)
        case .everyScreen: return CmdTabStrings.text(.screenEvery)
        }
    }
}

extension CmdTabTitleDisplay {
    var localizedTitle: String {
        switch self {
        case .windowTitle: return CmdTabStrings.text(.titleWindow)
        case .appName: return CmdTabStrings.text(.titleApp)
        case .appAndWindowTitle: return CmdTabStrings.text(.titleBoth)
        }
    }
}

extension CmdTabTitleTruncation {
    var localizedTitle: String {
        switch self {
        case .end: return CmdTabStrings.text(.truncateEnd)
        case .middle: return CmdTabStrings.text(.truncateMiddle)
        case .start: return CmdTabStrings.text(.truncateStart)
        }
    }
}

extension CmdTabShortcutStyle {
    var localizedTitle: String {
        switch self {
        case .focusOnRelease: return CmdTabStrings.text(.releaseFocus)
        case .doNothingOnRelease: return CmdTabStrings.text(.releaseStayOpen)
        case .searchOnRelease: return CmdTabStrings.text(.releaseSearch)
        }
    }
}

extension CmdTabAppsFilter {
    var localizedTitle: String {
        switch self {
        case .all: return CmdTabStrings.text(.appsAll)
        case .active: return CmdTabStrings.text(.appsActive)
        case .nonActive: return CmdTabStrings.text(.appsNonActive)
        }
    }
}

extension CmdTabSpacesFilter {
    var localizedTitle: String {
        switch self {
        case .all: return CmdTabStrings.text(.spacesAll)
        case .active: return CmdTabStrings.text(.spacesActive)
        }
    }
}

extension CmdTabScreensFilter {
    var localizedTitle: String {
        switch self {
        case .all: return CmdTabStrings.text(.screensAll)
        case .active: return CmdTabStrings.text(.screensActive)
        }
    }
}

extension CmdTabShowHow {
    var localizedTitle: String {
        switch self {
        case .show: return CmdTabStrings.text(.showHowShow)
        case .showAtEnd: return CmdTabStrings.text(.showHowEnd)
        case .hide: return CmdTabStrings.text(.showHowHide)
        }
    }
}

extension CmdTabGroupApps {
    var localizedTitle: String {
        switch self {
        case .allWindows: return CmdTabStrings.text(.groupAllWindows)
        case .onePerApp: return CmdTabStrings.text(.groupOnePerApp)
        }
    }
}

extension CmdTabWindowOrder {
    var localizedTitle: String {
        switch self {
        case .recentlyFocused: return CmdTabStrings.text(.orderRecent)
        case .alphabetical: return CmdTabStrings.text(.orderAlphabetical)
        case .creation: return CmdTabStrings.text(.orderCreation)
        case .space: return CmdTabStrings.text(.orderSpace)
        }
    }
}

extension CmdTabCursorFollowFocus {
    var localizedTitle: String {
        switch self {
        case .never: return CmdTabStrings.text(.cursorFollowNever)
        case .differentScreen: return CmdTabStrings.text(.cursorFollowDifferentScreen)
        case .always: return CmdTabStrings.text(.cursorFollowAlways)
        }
    }
}

extension CmdTabTrackpadGesture {
    var localizedTitle: String {
        switch self {
        case .disabled: return CmdTabStrings.text(.trackpadDisabled)
        case .threeFingerHorizontal: return CmdTabStrings.text(.trackpadThreeFinger)
        case .fourFingerHorizontal: return CmdTabStrings.text(.trackpadFourFinger)
        }
    }
}

extension CmdTabHidePolicy {
    var localizedTitle: String {
        switch self {
        case .never: return CmdTabStrings.text(.hideNever)
        case .always: return CmdTabStrings.text(.hideAlways)
        case .whenNoOpenWindow: return CmdTabStrings.text(.hideWhenNoWindow)
        }
    }
}

extension CmdTabIgnorePolicy {
    var localizedTitle: String {
        switch self {
        case .never: return CmdTabStrings.text(.ignoreNever)
        case .always: return CmdTabStrings.text(.ignoreAlways)
        case .whenFullscreen: return CmdTabStrings.text(.ignoreWhenFullscreen)
        }
    }
}

extension CmdTabNativeMode {
    var localizedTitle: String {
        switch self {
        case .off: return CmdTabStrings.text(.nativeModeOff)
        case .enhance: return CmdTabStrings.text(.nativeModeEnhance)
        case .replace: return CmdTabStrings.text(.nativeModeReplace)
        }
    }
}

extension CmdTabStripPosition {
    var localizedTitle: String {
        switch self {
        case .auto: return CmdTabStrings.text(.stripAuto)
        case .above: return CmdTabStrings.text(.stripAbove)
        case .below: return CmdTabStrings.text(.stripBelow)
        }
    }
}
