import AppKit
import SideClickCore
import SwiftUI

// MARK: - DockDoor Concentric Radii & Shared Glass Chrome

enum DockDoorRadius {
    static let base: CGFloat = 20.0
    static let globalPaddingMultiplier: CGFloat = 0.7
    static let innerPadding: CGFloat = 6.0
    static let outerPadding: CGFloat = 20.0

    static let container: CGFloat = base + outerPadding * globalPaddingMultiplier // 34.0pt
    static let card: CGFloat = base + innerPadding * globalPaddingMultiplier      // 24.2pt
    static let image: CGFloat = max(0, card - innerPadding)                       // 18.2pt
}

/// Pure translucent DockDoor-style glass shell:
/// - `.ultraThinMaterial` (solid card fallback ONLY under Reduce Transparency)
/// - 5-stop diagonal specular rim-light gradient border `[0.35, 0.12, 0.05, 0.12, 0.28]`
/// - AppKit `.evenOdd` cutout outer shadow (shadow never muddies translucent glass interior)
/// - Optional `ambientColor` glow at `0.20` opacity for Media Controls
struct DockGlassShell<Content: View>: View {
    let themeConfig: ThemeConfig
    var cornerRadius: CGFloat = DockDoorRadius.container
    var padding: CGFloat = 14
    var ambientColor: Color? = nil
    var backgroundStyle: DockPreviewBackgroundStyle = .liquidGlass
    var backgroundOpacity: Double = 1.0
    var refractionEnabled: Bool = true
    var showShadow: Bool = true
    var hideBackground: Bool = false
    var reserveOuterShadowMargin: Bool = true
    @ViewBuilder let content: () -> Content

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private var effectiveScheme: ColorScheme {
        themeConfig.preferredColorScheme ?? colorScheme
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let isDark = (effectiveScheme == .dark)
        let solidFill = isDark ? Color(red: 0.12, green: 0.13, blue: 0.16) : Color.white

        content()
            .padding(padding)
            .background {
                if !hideBackground {
                    ZStack {
                        if reduceTransparency || backgroundStyle == .solid {
                            shape.fill(solidFill.opacity(backgroundOpacity))
                        } else {
                            // Always-active behind-window blur (SwiftUI materials go flat inside non-activating panels).
                            DockVisualEffectBlur(
                                material: backgroundStyle == .frosted ? .popover : .hudWindow,
                                isDark: isDark
                            )
                            .opacity(backgroundOpacity)
                            if backgroundStyle == .liquidGlass {
                                shape.fill(Color.white.opacity(isDark ? 0.045 : 0.12))
                            }
                        }
                        if let ambientColor {
                            RadialGradient(
                                colors: [
                                    ambientColor.opacity(0.24),
                                    ambientColor.opacity(0.10),
                                    .clear
                                ],
                                center: .topLeading,
                                startRadius: 10,
                                endRadius: 280
                            )
                        }
                    }
                    .clipShape(shape)
                }
            }
            .overlay {
                if !hideBackground {
                    let rimOpacity = refractionEnabled ? 1.0 : 0.45
                    shape.strokeBorder(
                        LinearGradient(
                            stops: [
                                .init(color: Color.white.opacity(0.35 * rimOpacity), location: 0.00),
                                .init(color: Color.white.opacity(0.12 * rimOpacity), location: 0.25),
                                .init(color: Color.white.opacity(0.05 * rimOpacity), location: 0.50),
                                .init(color: Color.white.opacity(0.12 * rimOpacity), location: 0.75),
                                .init(color: Color.white.opacity(0.28 * rimOpacity), location: 1.00)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.0
                    )
                }
            }
            .background {
                if showShadow && !hideBackground {
                    DockCutoutShadowView(cornerRadius: cornerRadius)
                }
            }
            .padding(reserveOuterShadowMargin ? 16 : 0)
            .environment(\.colorScheme, effectiveScheme)
    }
}

/// Behind-window blur that stays active even in non-activating panels.
struct DockVisualEffectBlur: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let isDark: Bool

    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.blendingMode = .behindWindow
        v.state = .active
        v.material = material
        v.appearance = NSAppearance(named: isDark ? .vibrantDark : .vibrantLight)
        return v
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.appearance = NSAppearance(named: isDark ? .vibrantDark : .vibrantLight)
    }
}

/// AppKit CALayer shadow clipped strictly OUTSIDE the glass shape via `.evenOdd` cutout mask.
private struct DockCutoutShadowView: NSViewRepresentable {
    let cornerRadius: CGFloat

    func makeNSView(context: Context) -> CutoutShadowNSView {
        let v = CutoutShadowNSView()
        v.cornerRadius = cornerRadius
        return v
    }

    func updateNSView(_ nsView: CutoutShadowNSView, context: Context) {
        if nsView.cornerRadius != cornerRadius {
            nsView.cornerRadius = cornerRadius
            nsView.needsLayout = true
        }
    }

    final class CutoutShadowNSView: NSView {
        var cornerRadius: CGFloat = DockDoorRadius.container
        private let shadowLayer = CALayer()
        private let maskLayer = CAShapeLayer()

        override init(frame frameRect: NSRect) {
            super.init(frame: frameRect)
            wantsLayer = true
            layer?.masksToBounds = false
            shadowLayer.shadowColor = NSColor.black.cgColor
            shadowLayer.shadowOpacity = 0.34
            shadowLayer.shadowRadius = 12.0
            shadowLayer.shadowOffset = CGSize(width: 0, height: -4.0)
            shadowLayer.backgroundColor = NSColor.clear.cgColor
            maskLayer.fillRule = .evenOdd
            shadowLayer.mask = maskLayer
            layer?.addSublayer(shadowLayer)
        }

        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        override func layout() {
            super.layout()
            shadowLayer.frame = bounds
            let insetBounds = bounds
            let outerPath = CGMutablePath()
            outerPath.addRect(insetBounds.insetBy(dx: -32, dy: -32))
            let hole = CGPath(
                roundedRect: insetBounds,
                cornerWidth: cornerRadius,
                cornerHeight: cornerRadius,
                transform: nil
            )
            outerPath.addPath(hole)
            maskLayer.path = outerPath
            shadowLayer.shadowPath = hole
        }
    }
}

/// Reusable DockDoor `.materialPill` chrome (blurred capsule + `primary@0.10` `1.5pt` border).
struct DockMaterialPill<Content: View>: View {
    var horizontalPadding: CGFloat = 8
    var verticalPadding: CGFloat = 4
    @ViewBuilder let content: () -> Content

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let cap = Capsule(style: .continuous)
        content()
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, verticalPadding)
            .background {
                if reduceTransparency {
                    cap.fill(Color(nsColor: .controlBackgroundColor))
                } else {
                    cap.fill(.ultraThinMaterial)
                }
            }
            .overlay(cap.strokeBorder(Color.primary.opacity(0.10), lineWidth: 1.5))
    }
}

// MARK: - Configurable Glossy Specular Traffic Light Orbs (DockDoor 1-to-1)

struct DockTrafficLightCluster: View {
    let enabledButtons: [DockTrafficLightButton]
    let visibility: DockTrafficLightVisibility
    let useMonochrome: Bool
    let scale: CGFloat
    let disablePillStyle: Bool
    let isCardHovered: Bool
    let isWindowless: Bool
    let showQuitForWindowless: Bool
    let isMinimized: Bool
    let isFullscreen: Bool
    let isHidden: Bool
    let onQuit: () -> Void
    let onClose: () -> Void
    let onMinimize: () -> Void
    let onFullscreen: () -> Void
    let onMaximize: () -> Void
    let onHide: () -> Void
    let onNewWindow: () -> Void

    @State private var isClusterHovered = false

    private var activeButtons: [DockTrafficLightButton] {
        let enabledSet = Set(enabledButtons)
        if isWindowless {
            var list: [DockTrafficLightButton] = []
            if showQuitForWindowless { list.append(.quit) }
            if enabledSet.contains(.newWindow) { list.append(.newWindow) }
            return list
        }
        return DockTrafficLightButton.allCases.filter { enabledSet.contains($0) }
    }

    private var clusterOpacity: Double {
        switch visibility {
        case .never:
            return 0.0
        case .dimmedOnPreviewHover:
            if isClusterHovered { return 1.0 }
            return isCardHovered ? 0.35 : 0.0
        case .fullOpacityOnPreviewHover:
            return (isCardHovered || isClusterHovered) ? 1.0 : 0.0
        case .alwaysVisible:
            return 1.0
        }
    }

    var body: some View {
        let buttons = activeButtons
        if visibility != .never && !buttons.isEmpty {
            let row = HStack(spacing: 6 * scale) {
                ForEach(buttons) { button in
                    orb(for: button)
                }
            }
            Group {
                if disablePillStyle {
                    row
                } else {
                    DockMaterialPill(horizontalPadding: 5 * scale, verticalPadding: 4 * scale) {
                        row
                    }
                }
            }
            .opacity(clusterOpacity)
            .allowsHitTesting(clusterOpacity > 0.05)
            .onHover { hovering in
                withAnimation(.timingCurve(0.23, 1.0, 0.32, 1.0, duration: 0.16)) {
                    isClusterHovered = hovering
                }
            }
        }
    }

    @ViewBuilder
    private func orb(for button: DockTrafficLightButton) -> some View {
        let monoFill = Color.secondary.opacity(0.65)
        let monoGlyph = Color.primary
        switch button {
        case .quit:
            DockTrafficLightOrb(
                baseColor: useMonochrome ? monoFill : Color(red: 0.88, green: 0.22, blue: 0.42),
                glyphColor: useMonochrome ? monoGlyph : Color(red: 0.29, green: 0.01, blue: 0.10),
                symbol: "power",
                label: DockPreviewStrings.text(.ctxQuitApp),
                scale: scale,
                action: onQuit
            )
        case .close:
            DockTrafficLightOrb(
                baseColor: useMonochrome ? monoFill : Color(red: 1.00, green: 0.30, blue: 0.28),
                glyphColor: useMonochrome ? monoGlyph : Color(red: 0.49, green: 0.02, blue: 0.04),
                symbol: "xmark",
                label: DockPreviewStrings.text(.ctxCloseWindow),
                scale: scale,
                action: onClose
            )
        case .minimize:
            DockTrafficLightOrb(
                baseColor: useMonochrome ? monoFill : Color(red: 1.00, green: 0.80, blue: 0.20),
                glyphColor: useMonochrome ? monoGlyph : Color(red: 0.60, green: 0.34, blue: 0.07),
                symbol: "minus",
                label: DockPreviewStrings.text(isMinimized ? .ctxRestore : .ctxMinimize),
                scale: scale,
                action: onMinimize
            )
        case .fullscreen:
            DockTrafficLightOrb(
                baseColor: useMonochrome ? monoFill : Color(red: 0.26, green: 0.84, blue: 0.36),
                glyphColor: useMonochrome ? monoGlyph : Color(red: 0.05, green: 0.40, blue: 0.05),
                symbol: isFullscreen ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right",
                label: DockPreviewStrings.text(isFullscreen ? .ctxExitFullscreen : .ctxFullscreen),
                scale: scale,
                action: onFullscreen
            )
        case .maximize:
            DockTrafficLightOrb(
                baseColor: useMonochrome ? monoFill : Color(red: 0.22, green: 0.62, blue: 0.96),
                glyphColor: useMonochrome ? monoGlyph : Color(red: 0.03, green: 0.20, blue: 0.46),
                symbol: "plus",
                label: DockPreviewStrings.text(.btnMaximize),
                scale: scale,
                action: onMaximize
            )
        case .hide:
            DockTrafficLightOrb(
                baseColor: useMonochrome ? monoFill : Color(red: 0.62, green: 0.44, blue: 0.95),
                glyphColor: useMonochrome ? monoGlyph : Color(red: 0.20, green: 0.08, blue: 0.42),
                symbol: isHidden ? "eye" : "eye.slash",
                label: DockPreviewStrings.text(isHidden ? .ctxShowApp : .ctxHideApp),
                scale: scale,
                action: onHide
            )
        case .newWindow:
            DockTrafficLightOrb(
                baseColor: useMonochrome ? monoFill : Color(red: 0.20, green: 0.78, blue: 0.76),
                glyphColor: useMonochrome ? monoGlyph : Color(red: 0.03, green: 0.29, blue: 0.28),
                symbol: "plus.rectangle",
                label: DockPreviewStrings.text(.btnNewWindow),
                scale: scale,
                action: onNewWindow
            )
        }
    }
}

private struct DockTrafficLightOrb: View {
    let baseColor: Color
    let glyphColor: Color
    let symbol: String
    let label: String
    let scale: CGFloat
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        let orbSize = 13.5 * scale
        let hitSize = max(17.0, orbSize + 3.5)
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [baseColor.opacity(0.86), baseColor],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay {
                    Circle().strokeBorder(
                        LinearGradient(
                            stops: [
                                .init(color: .white.opacity(0.72), location: 0.0),
                                .init(color: .white.opacity(0.18), location: 0.28),
                                .init(color: .clear, location: 0.50),
                                .init(color: .white.opacity(0.18), location: 0.78),
                                .init(color: .white.opacity(0.60), location: 1.0)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 0.96
                    )
                }
            Image(systemName: symbol)
                .font(.system(size: 7.0 * scale, weight: .bold))
                .foregroundStyle(glyphColor)
                .opacity(isHovered ? 1.0 : 0.76)
        }
        .frame(width: orbSize, height: orbSize)
        .frame(width: hitSize, height: hitSize)
        .contentShape(Circle().inset(by: -3))
        .onHover { isHovered = $0 }
        .onTapGesture { action() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { action() }
    }
}

// MARK: - 1. Native Command+Tab Enhancement Strip View (DockDoor Unified Card Anatomy)

struct CmdTabEnhancementStripView: View {
    /// Height of the native macOS ⌘Tab switcher; cards match its tile height (16:10).
    var switcherHeight: CGFloat? = nil
    var cmdTabSize: CmdTabAppearanceSize = .medium
    let appName: String
    let appIcon: NSImage?
    let items: [CmdTabOverlayItemModel]
    let themeConfig: ThemeConfig
    let hasScreenRecording: Bool
    let onActivate: (CmdTabWindowItem) -> Void
    let onClose: (CmdTabWindowItem) -> Void
    let onMinimize: (CmdTabWindowItem) -> Void
    let onFullscreen: (CmdTabWindowItem) -> Void
    let onQuit: (CmdTabWindowItem) -> Void

    var body: some View {
        let fallbackHeight: CGFloat = {
            switch cmdTabSize {
            case .small: return 118
            case .medium, .auto: return 148
            case .large: return 182
            }
        }()
        let tileHeight: CGFloat = {
            guard let switcherHeight, switcherHeight > 40 else { return fallbackHeight }
            return min(max(switcherHeight - 28, 96), 200)
        }()
        let hoverCfg = DockHoverPreviewConfig(
            displayMode: .cards,
            cardSize: .small,
            showTrafficLights: true,
            appHeaderStyle: .iconAndName,
            windowTitleVisibility: .onHover,
            trafficLightVisibility: .dimmedOnPreviewHover,
            enabledTrafficLightButtons: [.quit, .close, .minimize, .fullscreen],
            disableTrafficLightPillStyle: false,
            previewWidthPx: Int((tileHeight * 1.6).rounded()),
            previewHeightPx: Int(tileHeight.rounded()),
            backgroundStyle: .liquidGlass,
            backgroundOpacity: 1.0,
            refractionEnabled: true,
            showShadowBeneathPreviews: true
        )
        DockWindowPopoverView(
            appName: appName,
            appIcon: appIcon,
            items: items,
            hoverConfig: hoverCfg,
            themeConfig: themeConfig,
            hasScreenRecording: hasScreenRecording,
            onFocus: onActivate,
            onClose: onClose,
            onMinimize: onMinimize,
            onToggleFullscreen: onFullscreen,
            onToggleHide: { _ in },
            onQuit: onQuit,
            onForceQuit: onQuit,
            onHoverItem: { _ in },
            onContextMenuOpenChanged: { _ in }
        )
        .transaction { $0.disablesAnimations = true }
    }
}

// MARK: - 2. Dock Icon Hover Window Cards & Compact List View (DockDoor 1-to-1)

struct DockWindowPopoverView: View {
    let appName: String
    let appIcon: NSImage?
    let items: [CmdTabOverlayItemModel]
    let hoverConfig: DockHoverPreviewConfig
    let themeConfig: ThemeConfig
    let hasScreenRecording: Bool
    let onFocus: (CmdTabWindowItem) -> Void
    let onClose: (CmdTabWindowItem) -> Void
    let onMinimize: (CmdTabWindowItem) -> Void
    let onToggleFullscreen: (CmdTabWindowItem) -> Void
    let onToggleHide: (CmdTabWindowItem) -> Void
    let onQuit: (CmdTabWindowItem) -> Void
    let onForceQuit: (CmdTabWindowItem) -> Void
    var onMaximize: (CmdTabWindowItem) -> Void = { _ in }
    var onNewWindow: (CmdTabWindowItem) -> Void = { _ in }
    var initialHoveredID: String? = nil
    var activeWindowID: CGWindowID? = nil
    var dockEdge: DockEdge = .bottom
    var reserveOuterShadowMargin: Bool = true
    var isCapturingThumbnails: Bool = false
    let onHoverItem: (CmdTabWindowItem?) -> Void
    let onContextMenuOpenChanged: (Bool) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hoveredID: String?
    @State private var isHeaderHovered = false
    @State private var isCompactCardHovered = false

    private var resolvedMode: DockPreviewDisplayMode {
        let base = DockPreviewGeometryEngine.resolvedDisplayMode(
            configMode: hoverConfig.displayMode,
            windowCount: items.count,
            threshold: hoverConfig.autoCompactThreshold
        )
        if !hasScreenRecording && hoverConfig.displayMode == .auto && initialHoveredID == nil {
            return .compactList
        }
        return base
    }

    private var baseCardSize: CGSize {
        CGSize(
            width: CGFloat(hoverConfig.previewWidthPx),
            height: CGFloat(hoverConfig.previewHeightPx)
        )
    }

    private var baseRadius: CGFloat {
        hoverConfig.roundedCorners ? CGFloat(hoverConfig.cornerRadiusPt) : 4.0
    }

    private var containerCornerRadius: CGFloat {
        baseRadius + DockDoorRadius.outerPadding * DockDoorRadius.globalPaddingMultiplier
    }

    private var cardCornerRadius: CGFloat {
        hoverConfig.roundedCorners ? baseRadius + DockDoorRadius.innerPadding * DockDoorRadius.globalPaddingMultiplier : 4.0
    }

    private var imageCornerRadius: CGFloat {
        hoverConfig.roundedCorners ? max(0, cardCornerRadius - DockDoorRadius.innerPadding) : 2.0
    }

    private var cardSpacing: CGFloat {
        max(4.0, 16.0 * CGFloat(hoverConfig.spacingScale))
    }

    private var truncationMode: Text.TruncationMode {
        switch hoverConfig.titleOverflow {
        case .truncateMiddle: return .middle
        case .truncateTail: return .tail
        case .truncateHead: return .head
        }
    }

    private var highlightColor: Color {
        if hoverConfig.useCustomHoverHighlight {
            return themeConfig.accentColor.swiftUIColor(isDark: true)
        }
        return Color.accentColor
    }

    private var shouldUseCompactOpenCard: Bool {
        guard initialHoveredID == nil, !items.isEmpty else { return false }
        let allWindowless = items.allSatisfy { $0.item.isWindowlessApp }
        let allUncapturedAfterCapture = hasScreenRecording && !isCapturingThumbnails && items.allSatisfy { $0.thumbnail == nil }
        return allWindowless || allUncapturedAfterCapture
    }

    var body: some View {
        if shouldUseCompactOpenCard, let first = items.first {
            compactOpenAppCard(for: first, isWindowless: items.allSatisfy { $0.item.isWindowlessApp })
        } else {
            let shellPad: CGFloat = hoverConfig.hideHoverContainerBackground ? 4 : max(8, 14 * CGFloat(min(1.3, max(0.7, hoverConfig.spacingScale))))
            DockGlassShell(
                themeConfig: themeConfig,
                cornerRadius: containerCornerRadius,
                padding: shellPad,
                backgroundStyle: hoverConfig.backgroundStyle,
                backgroundOpacity: hoverConfig.backgroundOpacity,
                refractionEnabled: hoverConfig.refractionEnabled,
                showShadow: hoverConfig.showShadowBeneathPreviews,
                hideBackground: hoverConfig.hideHoverContainerBackground,
                reserveOuterShadowMargin: reserveOuterShadowMargin
            ) {
                VStack(alignment: .leading, spacing: 10) {
                    if hoverConfig.appHeaderStyle == .iconAndName {
                        appHeaderBar
                    }
                    if items.isEmpty {
                        Text(DockPreviewStrings.text(.noWindowsForApp))
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 12)
                    } else if resolvedMode == .compactList {
                        compactList
                    } else {
                        windowCardsGrid
                    }
                }
            }
            .onAppear {
                if hoveredID == nil, let initialHoveredID {
                    hoveredID = initialHoveredID
                }
            }
        }
    }

    private func compactOpenAppCard(for model: CmdTabOverlayItemModel, isWindowless: Bool) -> some View {
        let item = model.item
        let cardShape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        let statusText = isWindowless
            ? DockPreviewStrings.text(.emptyCardWindowlessStatus)
            : DockPreviewStrings.text(.emptyCardBackgroundStatus)
        let displayIcon = model.appIcon ?? appIcon

        return DockGlassShell(
            themeConfig: themeConfig,
            cornerRadius: 18,
            padding: 10,
            backgroundStyle: .liquidGlass,
            backgroundOpacity: 1.0,
            refractionEnabled: true,
            showShadow: true,
            hideBackground: false,
            reserveOuterShadowMargin: reserveOuterShadowMargin
        ) {
            HStack(spacing: 10) {
                Group {
                    if let displayIcon {
                        Image(nsImage: displayIcon)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                    } else {
                        Image(systemName: "app.dashed")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .foregroundStyle(.secondary)
                            .padding(4)
                    }
                }
                .frame(width: 32, height: 32)

                VStack(alignment: .leading, spacing: 2) {
                    Text(appName.isEmpty ? item.appName : appName)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(statusText)
                        .font(.system(size: 11.5, weight: .regular))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                Spacer(minLength: 6)

                Image(systemName: "arrow.up.forward.app")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(isCompactCardHovered ? .primary : .secondary)
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 2)
            .frame(minWidth: 210, maxWidth: 300)
            .background {
                if isCompactCardHovered {
                    cardShape.fill(Color.primary.opacity(0.06))
                }
            }
            .contentShape(cardShape)
            .onHover { inside in
                if reduceMotion {
                    isCompactCardHovered = inside
                } else {
                    withAnimation(.timingCurve(0.23, 1.0, 0.32, 1.0, duration: 0.175)) {
                        isCompactCardHovered = inside
                    }
                }
            }
            .onTapGesture {
                onFocus(item)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(appName.isEmpty ? item.appName : appName), \(statusText)")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction {
                onFocus(item)
            }
            .contextMenu {
                contextMenu(for: item)
            }
        }
    }

    private var appHeaderBar: some View {
        HStack(spacing: 6) {
            if let appIcon {
                Image(nsImage: appIcon)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 24, height: 24)
            }
            Text(appName)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.primary)
                .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
                .lineLimit(1)

            if (hoverConfig.showCloseAllMinimizeAll || isHeaderHovered) && items.contains(where: { !$0.item.isWindowlessApp }) {
                HStack(spacing: 4) {
                    Button(DockPreviewStrings.text(.minimizeAllAction)) {
                        for m in items where !m.item.isWindowlessApp { onMinimize(m.item) }
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.accentColor)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.accentColor.opacity(0.14)))

                    Button(DockPreviewStrings.text(.closeAllAction)) {
                        for m in items where !m.item.isWindowlessApp { onClose(m.item) }
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.red)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.red.opacity(0.14)))
                }
                .padding(.leading, 4)
            }
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
        .onHover { isHeaderHovered = $0 }
    }

    private var windowCardsGrid: some View {
        let visibleItems = Array(items.prefix(12))
        let rows = max(1, dockEdge == .bottom ? hoverConfig.maxRowsBottomDock : hoverConfig.maxColumnsSideDock)
        let perRow = max(1, Int(ceil(Double(visibleItems.count) / Double(rows))))
        let chunks = stride(from: 0, to: visibleItems.count, by: perRow).map {
            Array(visibleItems[$0..<min($0 + perRow, visibleItems.count)])
        }

        return VStack(alignment: .leading, spacing: cardSpacing) {
            ForEach(Array(chunks.enumerated()), id: \.offset) { _, rowItems in
                HStack(spacing: cardSpacing) {
                    ForEach(rowItems) { model in
                        windowCard(for: model)
                    }
                }
            }
        }
    }

    private func cardFrameSize(for model: CmdTabOverlayItemModel) -> CGSize {
        let base = baseCardSize
        if hoverConfig.dynamicImageSizing, model.item.bounds.width > 40, model.item.bounds.height > 40 {
            let ratio = model.item.bounds.width / model.item.bounds.height
            if ratio >= 1.0 {
                return CGSize(width: base.width, height: max(84, min(base.height, base.width / ratio)))
            } else {
                return CGSize(width: max(84, min(base.width, base.height * ratio)), height: base.height)
            }
        }
        return base
    }

    private func windowCard(for model: CmdTabOverlayItemModel) -> some View {
        let item = model.item
        let isHovered = (hoveredID == item.id || initialHoveredID == item.id && hoveredID == nil)
        let isActiveWindow = (activeWindowID != nil && item.windowID == activeWindowID)
        let size = cardFrameSize(for: model)
        let cardShape = RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous)
        let imgShape = RoundedRectangle(cornerRadius: imageCornerRadius, style: .continuous)
        let controlsOnTop = (hoverConfig.controlsPosition == .topLeftControls || hoverConfig.controlsPosition == .topRightControls)
        let controlsOnLeft = (hoverConfig.controlsPosition == .topLeftControls || hoverConfig.controlsPosition == .bottomLeftControls)
        let isDimmedState = hoverConfig.distinguishMinimizedHidden && (item.isMinimized || item.isHidden)
        let showControls = (!isDimmedState || hoverConfig.showControlsOnMinimizedHidden)
        let showTitle = (hoverConfig.windowTitleVisibility == .alwaysVisible) || (hoverConfig.windowTitleVisibility == .onHover && isHovered)

        let toolbar = cardToolbar(
            item: item,
            model: model,
            isHovered: isHovered,
            controlsOnLeft: controlsOnLeft,
            showControls: showControls,
            showTitle: showTitle
        )

        let thumbnailBlock = cardThumbnail(
            item: item,
            model: model,
            size: size,
            imgShape: imgShape,
            isDimmedState: isDimmedState,
            embeddedToolbar: hoverConfig.embedControlsInPreviewFrames ? AnyView(toolbar.padding(6)) : nil,
            controlsOnTop: controlsOnTop
        )

        let strokeColor: Color = {
            if isHovered { return highlightColor }
            if hoverConfig.showActiveWindowBorder && isActiveWindow { return highlightColor.opacity(0.85) }
            return Color.primary.opacity(0.10)
        }()
        let strokeWidth: CGFloat = isHovered ? 2.5 : (hoverConfig.showActiveWindowBorder && isActiveWindow ? 2.0 : 1.5)

        return VStack(alignment: .leading, spacing: 4) {
            if !hoverConfig.embedControlsInPreviewFrames && controlsOnTop {
                toolbar
            }
            thumbnailBlock
            if !hoverConfig.embedControlsInPreviewFrames && !controlsOnTop {
                toolbar
            }
        }
        .padding(6)
        .background {
            if !hoverConfig.hidePreviewCardBackground {
                ZStack {
                    cardShape.fill(.ultraThinMaterial)
                    if isHovered {
                        cardShape.fill(highlightColor.opacity(hoverConfig.hoverHighlightOpacity))
                    }
                }
            } else if isHovered {
                cardShape.fill(highlightColor.opacity(hoverConfig.hoverHighlightOpacity))
            }
        }
        .overlay {
            cardShape.strokeBorder(strokeColor, lineWidth: strokeWidth)
        }
        .opacity(isHovered ? 1.0 : hoverConfig.unselectedContentOpacity)
        .overlay {
            MiddleClickBridge(
                isEnabled: hoverConfig.middleClickToClose && !item.isWindowlessApp,
                onMiddleClick: { onClose(item) },
                onRightClickState: onContextMenuOpenChanged
            )
        }
        .contentShape(cardShape)
        .onHover { inside in
            withAnimation(.timingCurve(0.23, 1.0, 0.32, 1.0, duration: 0.175)) {
                if inside {
                    hoveredID = item.id
                } else if hoveredID == item.id {
                    hoveredID = nil
                }
            }
            onHoverItem(inside ? item : nil)
        }
        .onTapGesture { onFocus(item) }
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onFocus(item) }
        .contextMenu { contextMenu(for: item) }
    }

    private func cardToolbar(
        item: CmdTabWindowItem,
        model: CmdTabOverlayItemModel,
        isHovered: Bool,
        controlsOnLeft: Bool,
        showControls: Bool,
        showTitle: Bool
    ) -> some View {
        let cluster = Group {
            if showControls {
                DockTrafficLightCluster(
                    enabledButtons: hoverConfig.enabledTrafficLightButtons,
                    visibility: hoverConfig.effectiveTrafficLightVisibility,
                    useMonochrome: hoverConfig.useMonochromeTrafficLights,
                    scale: CGFloat(hoverConfig.trafficLightButtonScale),
                    disablePillStyle: hoverConfig.disableTrafficLightPillStyle,
                    isCardHovered: isHovered,
                    isWindowless: item.isWindowlessApp,
                    showQuitForWindowless: hoverConfig.showQuitForWindowlessApps,
                    isMinimized: item.isMinimized,
                    isFullscreen: item.isFullscreen,
                    isHidden: item.isHidden,
                    onQuit: { onQuit(item) },
                    onClose: { onClose(item) },
                    onMinimize: { onMinimize(item) },
                    onFullscreen: { onToggleFullscreen(item) },
                    onMaximize: { onMaximize(item) },
                    onHide: { onToggleHide(item) },
                    onNewWindow: { onNewWindow(item) }
                )
            }
        }

        let titlePill = Group {
            if showTitle || hoverConfig.appHeaderStyle == .embedded {
                let pillFont: Font = item.isWindowlessApp
                    ? .system(size: 11.5, weight: .regular).italic()
                    : .system(size: 11.5, weight: .regular)
                DockMaterialPill(horizontalPadding: 7, verticalPadding: 3) {
                    HStack(spacing: 4) {
                        if hoverConfig.appHeaderStyle == .embedded, let icon = model.appIcon {
                            Image(nsImage: icon)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(width: 13, height: 13)
                        }
                        Text(item.isWindowlessApp ? DockPreviewStrings.text(.badgeNoWindow) : item.title)
                            .font(pillFont)
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .truncationMode(truncationMode)
                    }
                }
            }
        }

        return HStack(spacing: 6) {
            if controlsOnLeft {
                cluster
                Spacer(minLength: 4)
                titlePill
            } else {
                titlePill
                Spacer(minLength: 4)
                cluster
            }
        }
        .frame(minHeight: max(18, CGFloat(14 * hoverConfig.trafficLightButtonScale)))
    }

    private func cardThumbnail(
        item: CmdTabWindowItem,
        model: CmdTabOverlayItemModel,
        size: CGSize,
        imgShape: RoundedRectangle,
        isDimmedState: Bool,
        embeddedToolbar: AnyView?,
        controlsOnTop: Bool
    ) -> some View {
        ZStack(alignment: controlsOnTop ? .top : .bottom) {
            ZStack {
                imgShape.fill(Color.primary.opacity(0.05))

                if let cg = model.thumbnail, hasScreenRecording, !item.isWindowlessApp {
                    Image(decorative: cg, scale: 1.0)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(maxWidth: size.width, maxHeight: size.height)
                        .clipShape(imgShape)
                        .opacity(isDimmedState ? 0.65 : 1.0)
                } else if let icon = model.appIcon {
                    Image(nsImage: icon)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .padding(24)
                        .frame(maxWidth: size.width, maxHeight: size.height)
                }

                if isDimmedState {
                    Image(systemName: "eye.slash")
                        .font(.system(size: 26, weight: .light))
                        .foregroundStyle(.primary)
                        .shadow(color: .black.opacity(0.35), radius: 2)
                }

                if hoverConfig.showSpaceNumberOnPreviews, let space = item.spaceNumber, space > 0 {
                    VStack {
                        Spacer()
                        HStack {
                            Spacer()
                            Text("\(space)")
                                .font(.system(size: 10, weight: .semibold).monospacedDigit())
                                .foregroundStyle(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(Color.black.opacity(0.60)))
                                .padding(6)
                        }
                    }
                }
            }
            if let embeddedToolbar {
                embeddedToolbar
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(imgShape)
    }

    private var compactList: some View {
        let cardShape = RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous)
        return VStack(spacing: max(3, 6 * CGFloat(hoverConfig.spacingScale))) {
            ForEach(Array(items.prefix(12))) { model in
                compactRow(for: model, cardShape: cardShape)
            }
        }
    }

    private func compactRow(for model: CmdTabOverlayItemModel, cardShape: RoundedRectangle) -> some View {
        let item = model.item
        let isHovered = (hoveredID == item.id)
        let isSpecial = hoverConfig.distinguishMinimizedHidden && (item.isWindowlessApp || item.isMinimized || item.isHidden)
        let subtitle: String = {
            if item.isWindowlessApp { return DockPreviewStrings.text(.badgeNoWindow) }
            if item.isMinimized { return DockPreviewStrings.text(.badgeMinimized) }
            if item.isHidden { return DockPreviewStrings.text(.badgeHidden) }
            return item.title
        }()
        let subtitleFont: Font = isSpecial ? .system(size: 11).italic() : .system(size: 11)
        let strokeColor: Color = isHovered ? highlightColor : Color.primary.opacity(0.10)
        let strokeWidth: CGFloat = isHovered ? 2.5 : 1.5
        let iconSize: CGFloat = hoverConfig.compactItemSize == .small ? 24 : (hoverConfig.compactItemSize == .large ? 38 : 32)
        let rowHeight: CGFloat = hoverConfig.compactItemSize == .small ? 40 : (hoverConfig.compactItemSize == .large ? 56 : 48)
        let showLights = !hoverConfig.hideCompactTrafficLights && hoverConfig.effectiveTrafficLightVisibility != .never

        return HStack(spacing: 10) {
            if let icon = model.appIcon {
                Image(nsImage: icon)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: iconSize, height: iconSize)
            }
            VStack(alignment: .leading, spacing: 2) {
                if hoverConfig.compactTitleFormat == .appAndTitle {
                    Text(item.appName)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(subtitleFont)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(truncationMode)
                } else {
                    Text(subtitle)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .truncationMode(truncationMode)
                }
            }
            Spacer(minLength: 8)
            if showLights {
                DockTrafficLightCluster(
                    enabledButtons: hoverConfig.enabledTrafficLightButtons,
                    visibility: hoverConfig.effectiveTrafficLightVisibility,
                    useMonochrome: hoverConfig.useMonochromeTrafficLights,
                    scale: CGFloat(hoverConfig.trafficLightButtonScale),
                    disablePillStyle: hoverConfig.disableTrafficLightPillStyle,
                    isCardHovered: isHovered,
                    isWindowless: item.isWindowlessApp,
                    showQuitForWindowless: hoverConfig.showQuitForWindowlessApps,
                    isMinimized: item.isMinimized,
                    isFullscreen: item.isFullscreen,
                    isHidden: item.isHidden,
                    onQuit: { onQuit(item) },
                    onClose: { onClose(item) },
                    onMinimize: { onMinimize(item) },
                    onFullscreen: { onToggleFullscreen(item) },
                    onMaximize: { onMaximize(item) },
                    onHide: { onToggleHide(item) },
                    onNewWindow: { onNewWindow(item) }
                )
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .frame(minWidth: 320, maxWidth: 360, minHeight: rowHeight)
        .background {
            if !hoverConfig.hidePreviewCardBackground {
                ZStack {
                    cardShape.fill(.ultraThinMaterial)
                    if isHovered {
                        cardShape.fill(highlightColor.opacity(hoverConfig.hoverHighlightOpacity))
                    }
                }
            } else if isHovered {
                cardShape.fill(highlightColor.opacity(hoverConfig.hoverHighlightOpacity))
            }
        }
        .overlay {
            cardShape.strokeBorder(strokeColor, lineWidth: strokeWidth)
        }
        .opacity(isHovered ? 1.0 : hoverConfig.unselectedContentOpacity)
        .overlay {
            MiddleClickBridge(
                isEnabled: hoverConfig.middleClickToClose && !item.isWindowlessApp,
                onMiddleClick: { onClose(item) },
                onRightClickState: onContextMenuOpenChanged
            )
        }
        .contentShape(cardShape)
        .onHover { inside in
            withAnimation(.timingCurve(0.23, 1.0, 0.32, 1.0, duration: 0.175)) {
                hoveredID = inside ? item.id : (hoveredID == item.id ? nil : hoveredID)
            }
            onHoverItem(inside ? item : nil)
        }
        .onTapGesture { onFocus(item) }
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onFocus(item) }
        .contextMenu { contextMenu(for: item) }
    }

    @ViewBuilder
    private func contextMenu(for item: CmdTabWindowItem) -> some View {
        Button(DockPreviewStrings.text(.ctxFocus)) { onContextMenuOpenChanged(false); onFocus(item) }
        if !item.isWindowlessApp {
            Button(DockPreviewStrings.text(item.isMinimized ? .ctxRestore : .ctxMinimize)) { onContextMenuOpenChanged(false); onMinimize(item) }
            Button(DockPreviewStrings.text(item.isFullscreen ? .ctxExitFullscreen : .ctxFullscreen)) { onContextMenuOpenChanged(false); onToggleFullscreen(item) }
        }
        Button(DockPreviewStrings.text(item.isHidden ? .ctxShowApp : .ctxHideApp)) { onContextMenuOpenChanged(false); onToggleHide(item) }
        Divider()
        if !item.isWindowlessApp {
            Button(DockPreviewStrings.text(.ctxCloseWindow)) { onContextMenuOpenChanged(false); onClose(item) }
        }
        Button(DockPreviewStrings.text(.ctxQuitApp)) { onContextMenuOpenChanged(false); onQuit(item) }
        if NSEvent.modifierFlags.contains(.option) {
            Button(DockPreviewStrings.text(.ctxForceQuitApp), role: .destructive) { onContextMenuOpenChanged(false); onForceQuit(item) }
        }
    }
}

// MARK: - 3. Folder Pop Popover (DockDoor 360pt 1-to-1)

struct DockFolderPopoverView: View {
    let folderURL: URL
    let folderTitle: String
    let totalBytes: Int64
    let canGoBack: Bool
    let items: [DockFolderItem]
    let sortBy: DockFolderSortBy
    let sortAscending: Bool
    let showHidden: Bool
    let themeConfig: ThemeConfig
    let onSelectSort: (DockFolderSortBy) -> Void
    let onToggleDirection: () -> Void
    let onToggleHidden: () -> Void
    let onBack: () -> Void
    let onOpenSubfolder: (URL, String) -> Void
    let onOpen: (URL) -> Void
    let onReveal: (URL) -> Void
    let onCopyPath: (URL) -> Void

    @State private var hoveredID: String?

    private static let relativeDateFormatter: RelativeDateTimeFormatter = {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .short
        return f
    }()

    var body: some View {
        DockGlassShell(
            themeConfig: themeConfig,
            cornerRadius: DockDoorRadius.container,
            padding: 14,
            backgroundStyle: .liquidGlass,
            backgroundOpacity: 1.0,
            refractionEnabled: true,
            showShadow: true
        ) {
            VStack(alignment: .leading, spacing: 10) {
                // Header (height 44pt: 38x38 native folder icon + title3 semibold + size summary + Open-in-Finder)
                HStack(spacing: 12) {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: folderURL.path))
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 38, height: 38)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(folderTitle)
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Text("Folder – \(ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file))")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 8)
                    Button {
                        onReveal(folderURL)
                    } label: {
                        Image(systemName: "arrow.up.forward.square")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(.primary)
                            .frame(width: 30, height: 30)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(DockPreviewStrings.text(.folderReveal))
                    .accessibilityLabel(DockPreviewStrings.text(.folderReveal))
                }
                .frame(height: 44)

                // Sort & Navigation Toolbar Pill Bar (cornerRadius 12, gray@0.12)
                HStack(spacing: 6) {
                    if canGoBack {
                        Button(action: onBack) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.primary)
                                .frame(width: 30, height: 28)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(DockPreviewStrings.text(.cancelButton))
                    }

                    Menu {
                        ForEach(DockFolderSortBy.allCases) { opt in
                            Button {
                                onSelectSort(opt)
                            } label: {
                                if opt == sortBy {
                                    Label(opt.localizedTitle, systemImage: "checkmark")
                                } else {
                                    Text(opt.localizedTitle)
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: sortIconName(sortBy))
                                .font(.caption.weight(.medium))
                            Text(sortBy.localizedTitle)
                                .font(.caption.weight(.medium))
                                .lineLimit(1)
                            Spacer(minLength: 4)
                            Image(systemName: "chevron.down")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                        .frame(maxWidth: .infinity, minHeight: 28)
                        .padding(.horizontal, 6)
                        .contentShape(Rectangle())
                    }
                    .menuStyle(.borderlessButton)

                    Button(action: onToggleDirection) {
                        Image(systemName: sortAscending ? "arrow.up" : "arrow.down")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.primary)
                            .frame(width: 30, height: 28)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(DockPreviewStrings.text(.folderSortAscendingToggle))
                    .accessibilityLabel(DockPreviewStrings.text(.folderSortAscendingToggle))

                    Button(action: onToggleHidden) {
                        Image(systemName: showHidden ? "eye" : "eye.slash")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(showHidden ? Color.accentColor : .primary)
                            .frame(width: 30, height: 28)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(DockPreviewStrings.text(.folderShowHiddenToggle))
                    .accessibilityLabel(DockPreviewStrings.text(.folderShowHiddenToggle))
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.gray.opacity(0.12)))

                // Scrollable File List (height 336pt, gray@0.08, r=16, 18pt vertical edge fade)
                if items.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "folder")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                        Text(DockPreviewStrings.text(.folderEmpty))
                            .font(.headline)
                            .foregroundStyle(.primary)
                    }
                    .frame(width: 360, height: 220)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.gray.opacity(0.08)))
                } else {
                    ScrollView(.vertical, showsIndicators: false) {
                        LazyVStack(spacing: 6) {
                            ForEach(items) { item in
                                let isHovered = (hoveredID == item.id)
                                let rowShape = RoundedRectangle(cornerRadius: 14, style: .continuous)
                                let relDate = item.modifiedAt == .distantPast
                                    ? ""
                                    : Self.relativeDateFormatter.localizedString(for: item.modifiedAt, relativeTo: Date())
                                let subtitle = relDate.isEmpty ? item.kind : "\(item.kind) – \(relDate)"

                                HStack(spacing: 10) {
                                    Image(nsImage: NSWorkspace.shared.icon(forFile: item.url.path))
                                        .resizable()
                                        .aspectRatio(contentMode: .fit)
                                        .frame(width: 28, height: 28)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.name)
                                            .font(.system(size: 13, weight: .medium))
                                            .foregroundStyle(.primary)
                                            .lineLimit(1)
                                            .truncationMode(.middle)
                                        Text(subtitle)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                            .truncationMode(.middle)
                                    }
                                    Spacer(minLength: 6)
                                    if item.isDirectory {
                                        Image(systemName: "chevron.right")
                                            .font(.caption2)
                                            .foregroundStyle(.tertiary)
                                    }
                                }
                                .padding(.horizontal, 10)
                                .frame(height: 48)
                                .background(rowShape.fill(Color.gray.opacity(isHovered ? 0.24 : 0.14)))
                                .overlay(rowShape.strokeBorder(Color.primary.opacity(isHovered ? 0.14 : 0.08), lineWidth: 1))
                                .contentShape(rowShape)
                                .onHover { inside in
                                    withAnimation(.timingCurve(0.23, 1.0, 0.32, 1.0, duration: 0.175)) {
                                        hoveredID = inside ? item.id : (hoveredID == item.id ? nil : hoveredID)
                                    }
                                }
                                .onTapGesture {
                                    if item.isDirectory {
                                        onOpenSubfolder(item.url, item.name)
                                    } else {
                                        onOpen(item.url)
                                    }
                                }
                                .onDrag {
                                    NSItemProvider(object: item.url as NSURL)
                                }
                                .accessibilityAddTraits(.isButton)
                                .accessibilityAction {
                                    if item.isDirectory { onOpenSubfolder(item.url, item.name) } else { onOpen(item.url) }
                                }
                                .contextMenu {
                                    Button(DockPreviewStrings.text(.folderOpen)) { onOpen(item.url) }
                                    Button(DockPreviewStrings.text(.folderReveal)) { onReveal(item.url) }
                                    Button(DockPreviewStrings.text(.folderCopyPath)) { onCopyPath(item.url) }
                                }
                            }
                        }
                        .padding(8)
                    }
                    .frame(width: 360, height: min(max(120, CGFloat(items.count) * 54 + 16), 336))
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.gray.opacity(0.08)))
                    .mask {
                        VStack(spacing: 0) {
                            LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 14)
                            Color.black
                            LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 18)
                        }
                    }
                }
            }
            .frame(width: 360)
        }
    }

    private func sortIconName(_ sort: DockFolderSortBy) -> String {
        switch sort {
        case .modified: return "calendar"
        case .name: return "textformat.abc"
        case .size: return "scalemass"
        case .kind: return "doc"
        }
    }
}

// MARK: - 4. Media Controls & Side-by-Side Synced Lyrics (DockDoor 1-to-1)

struct DockMediaPopoverView: View {
    let appName: String
    let appIcon: NSImage?
    @ObservedObject var service: DockMediaService
    let allowOnlineLyrics: Bool
    let themeConfig: ThemeConfig
    let onPlayPause: () -> Void
    let onPrevious: () -> Void
    let onNext: () -> Void
    let onSeek: (Double) -> Void
    let onRequestLyrics: () -> Void
    var onActivateApp: () -> Void = {}

    private var track: DockMediaTrackState? { service.currentTrack }
    private var artwork: NSImage? { service.currentArtwork }
    private var artworkAverageRGB: (r: Double, g: Double, b: Double)? { service.artworkAverageColor }
    private var lyrics: [DockLyricLine] { service.lyrics }
    private var isLoadingLyrics: Bool { service.isLoadingLyrics }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showLyrics: Bool = false
    @State private var artworkFlip: Double = 0

    private var ambientColor: Color? {
        guard let rgb = artworkAverageRGB else { return nil }
        return Color(red: rgb.r, green: rgb.g, blue: rgb.b)
    }

    var body: some View {
        DockGlassShell(
            themeConfig: themeConfig,
            cornerRadius: 30,
            padding: 14,
            ambientColor: ambientColor,
            backgroundStyle: .liquidGlass,
            backgroundOpacity: 1.0,
            refractionEnabled: true,
            showShadow: true,
            hideBackground: false
        ) {
            VStack(alignment: .leading, spacing: 8) {
                // Top compact row: Artwork + Title/Artist + Lyrics icon pinned top-right
                HStack(alignment: .top, spacing: 8) {
                    HStack(spacing: 8) {
                        artworkBox(size: 55, cornerRadius: 6, shadow: false)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(track?.title ?? DockPreviewStrings.text(.mediaNothingPlaying))
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                            Text((track?.artist.isEmpty == false ? track?.artist : appName) ?? appName)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, minHeight: 55, alignment: .leading)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { onActivateApp() }

                    lyricsToggleButton
                }

                progressBarRow
                playbackButtonsRow(spacing: 20)

                if showLyrics {
                    syncedLyricsPane
                        .frame(width: 280, height: 150)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .frame(width: 280)
        }
        .onChange(of: track?.cacheKey) { _ in
            guard !reduceMotion else { return }
            withAnimation(.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.30)) {
                artworkFlip += 360
            }
        }
    }

    private func artworkBox(size: CGFloat, cornerRadius: CGFloat, shadow: Bool) -> some View {
        ZStack(alignment: .bottomTrailing) {
            ZStack {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Color.secondary.opacity(0.16))
                if let artwork {
                    Image(nsImage: artwork)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: size, height: size)
                        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                } else if let appIcon {
                    Image(nsImage: appIcon)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: size * 0.72, height: size * 0.72)
                } else {
                    Image(systemName: "music.note")
                        .font(.system(size: size * 0.44, weight: .medium))
                        .foregroundStyle(Color.secondary.opacity(0.75))
                }
            }
            .frame(width: size, height: size)
            if artwork != nil, let appIcon {
                Image(nsImage: appIcon)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 14, height: 14)
                    .clipShape(RoundedRectangle(cornerRadius: 3.5, style: .continuous))
                    .shadow(color: .black.opacity(0.30), radius: 1.5, y: 0.5)
                    .offset(x: 2, y: 2)
            }
        }
        .frame(width: size, height: size)
        .shadow(color: shadow ? .black.opacity(0.20) : .clear, radius: 8, y: 4)
        .rotation3DEffect(.degrees(artworkFlip), axis: (x: 0, y: 1, z: 0))
    }

    private var progressBarRow: some View {
        Group {
            if let track, track.durationSeconds > 1 {
                TimelineView(.periodic(from: .now, by: track.isPlaying ? 0.5 : 2.0)) { context in
                    let delta = track.isPlaying ? max(0, context.date.timeIntervalSince(track.capturedAt)) : 0
                    let pos = min(max(track.positionSeconds + delta, 0), track.durationSeconds)
                    let rem = max(0, track.durationSeconds - pos)
                    HStack(spacing: 6) {
                        Text(Self.formatTime(pos))
                            .font(.system(size: 10, weight: .medium).monospacedDigit())
                            .foregroundStyle(.secondary)
                        DockMediaProgressBar(
                            progress: pos / track.durationSeconds,
                            onSeekRatio: { ratio in
                                onSeek(ratio * track.durationSeconds)
                            }
                        )
                        Text("-\(Self.formatTime(rem))")
                            .font(.system(size: 10, weight: .medium).monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private func playbackButtonsRow(spacing: CGFloat) -> some View {
        HStack(spacing: spacing) {
            Spacer(minLength: 0)
            MediaGlyphButton(symbol: "backward.fill", size: 15, label: DockPreviewStrings.text(.mediaPrevious), action: onPrevious)
            MediaGlyphButton(
                symbol: track?.isPlaying == true ? "pause.fill" : "play.fill",
                size: 21,
                label: DockPreviewStrings.text(.mediaPlayPause),
                isPrimary: true,
                action: onPlayPause
            )
            MediaGlyphButton(symbol: "forward.fill", size: 15, label: DockPreviewStrings.text(.mediaNext), action: onNext)
            Spacer(minLength: 0)
        }
    }

    private var lyricsToggleButton: some View {
        Button {
            let anim = SideClickTokens.Motion.resolve(
                showLyrics ? SideClickTokens.Motion.lyricsDrawerCollapse : SideClickTokens.Motion.lyricsDrawerExpand,
                reduceMotion: reduceMotion
            )
            if let anim {
                withAnimation(anim) { showLyrics.toggle() }
            } else {
                showLyrics.toggle()
            }
            if showLyrics && allowOnlineLyrics && lyrics.isEmpty {
                onRequestLyrics()
            }
        } label: {
            Image(systemName: showLyrics ? "quote.bubble.fill" : "quote.bubble")
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(showLyrics ? Color.accentColor : .secondary)
                .frame(width: 24, height: 24)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(showLyrics ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.07))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(Color.white.opacity(showLyrics ? 0.25 : 0.14), lineWidth: 0.75)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(DockPreviewStrings.text(.mediaLyricsButton))
        .accessibilityLabel(DockPreviewStrings.text(.mediaLyricsButton))
    }

    private var syncedLyricsPane: some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return ZStack {
            shape.fill(.ultraThinMaterial.opacity(0.32))
            if !allowOnlineLyrics {
                Text(DockPreviewStrings.text(.mediaLyricsOffNote))
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(8)
            } else if isLoadingLyrics {
                HStack(spacing: 6) {
                    ProgressView().controlSize(.mini)
                    Text(DockPreviewStrings.text(.mediaLyricsLoading))
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }
            } else if lyrics.isEmpty {
                Text(DockPreviewStrings.text(.mediaLyricsNotFound))
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(8)
            } else {
                let elapsed = track?.positionSeconds ?? 0
                let activeIdx = DockPreviewGeometryEngine.activeLineIndex(in: lyrics, at: elapsed)
                let activeID = activeIdx.map { lyrics[$0].id }

                ScrollViewReader { proxy in
                    ScrollView(.vertical, showsIndicators: false) {
                        LazyVStack(spacing: 5) {
                            Spacer().frame(height: 36)
                            ForEach(Array(lyrics.enumerated()), id: \.element.id) { idx, line in
                                let isActive = (idx == activeIdx)
                                Text(line.text)
                                    .font(.system(size: isActive ? 12 : 10.5, weight: isActive ? .semibold : .regular))
                                    .multilineTextAlignment(.center)
                                    .foregroundStyle(.primary)
                                    .opacity(isActive ? 1.0 : 0.42)
                                    .padding(.horizontal, 8)
                                    .id(line.id)
                            }
                            Spacer().frame(height: 36)
                        }
                    }
                    .onChange(of: activeID) { target in
                        guard let target else { return }
                        if reduceMotion {
                            proxy.scrollTo(target, anchor: .center)
                        } else {
                            withAnimation(.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.40)) {
                                proxy.scrollTo(target, anchor: .center)
                            }
                        }
                    }
                }
                .mask {
                    VStack(spacing: 0) {
                        LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 22)
                        Color.black
                        LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 22)
                    }
                }
            }
        }
        .clipShape(shape)
        .overlay(shape.strokeBorder(Color.white.opacity(0.14), lineWidth: 0.75))
    }

    private static func formatTime(_ secs: Double) -> String {
        let total = max(0, Int(secs.rounded()))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

private struct DockMediaProgressBar: View {
    let progress: Double
    let onSeekRatio: (Double) -> Void

    @State private var isHovered = false

    var body: some View {
        GeometryReader { geo in
            let w = max(1, geo.size.width)
            let clamped = min(max(progress, 0), 1)
            let trackH: CGFloat = isHovered ? 6 : 4

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.secondary.opacity(0.38))
                    .frame(height: trackH)
                Capsule()
                    .fill(Color.primary.opacity(0.84))
                    .frame(width: w * clamped, height: trackH)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onEnded { value in
                        onSeekRatio(min(max(value.location.x / w, 0), 1))
                    }
            )
            .onHover { hovering in
                withAnimation(.timingCurve(0.23, 1.0, 0.32, 1.0, duration: 0.15)) {
                    isHovered = hovering
                }
            }
        }
        .frame(height: 14)
    }
}

private struct MediaTransportButtonStyle: ButtonStyle {
    let isPrimary: Bool
    let isHovered: Bool

    func makeBody(configuration: Configuration) -> some View {
        let side: CGFloat = isPrimary ? 36 : 30
        configuration.label
            .frame(width: side, height: side)
            .background(
                Group {
                    if isPrimary {
                        Circle()
                            .fill(Color.primary.opacity(configuration.isPressed ? 0.24 : (isHovered ? 0.18 : 0.11)))
                    } else {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(Color.primary.opacity(configuration.isPressed ? 0.16 : (isHovered ? 0.10 : 0.0)))
                    }
                }
            )
            .scaleEffect(configuration.isPressed ? 0.93 : 1.0)
            .animation(.timingCurve(0.23, 1.0, 0.32, 1.0, duration: 0.12), value: configuration.isPressed)
            .contentShape(Rectangle())
    }
}

private struct MediaGlyphButton: View {
    let symbol: String
    let size: CGFloat
    let label: String
    var isPrimary: Bool = false
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .symbolRenderingMode(.hierarchical)
                .font(.system(size: size, weight: .semibold))
                .foregroundStyle(.primary)
                .offset(x: symbol == "play.fill" ? 1.5 : 0)
        }
        .buttonStyle(MediaTransportButtonStyle(isPrimary: isPrimary, isHovered: isHovered))
        .onHover { isHovered = $0 }
        .accessibilityLabel(label)
    }
}

// MARK: - 5. Calendar Agenda Popover (DockDoor 300pt, 60pt r=16 Cards)

struct DockCalendarPopoverView: View {
    let authStatus: DockCalendarAuthStatus
    let events: [DockCalendarAgendaEvent]
    let themeConfig: ThemeConfig
    let onRequestAccess: () -> Void
    let onJoinMeeting: (URL) -> Void

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.timeStyle = .short
        f.dateStyle = .none
        return f
    }()

    private static let dayHeaderFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEEE, MMM d"
        return f
    }()

    var body: some View {
        DockGlassShell(
            themeConfig: themeConfig,
            cornerRadius: DockDoorRadius.container,
            padding: 14,
            backgroundStyle: .liquidGlass,
            backgroundOpacity: 1.0,
            refractionEnabled: true,
            showShadow: true
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 6) {
                    Image(systemName: "calendar")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Color.red)
                        .frame(width: 24, height: 24)
                    Text(Self.dayHeaderFormatter.string(from: Date()))
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Spacer()
                }

                if authStatus != .authorized {
                    VStack(spacing: 10) {
                        Image(systemName: "calendar.badge.exclamationmark")
                            .font(.largeTitle.weight(.light))
                            .foregroundStyle(.secondary)
                        Text(authStatus == .denied
                             ? DockPreviewStrings.text(.calendarAuthDenied)
                             : DockPreviewStrings.text(.calendarAuthNeeded))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                        if authStatus == .notDetermined {
                            Button(DockPreviewStrings.text(.calendarGrantButton), action: onRequestAccess)
                                .buttonStyle(.borderedProminent)
                                .controlSize(.small)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 140)
                } else if events.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "calendar.badge.checkmark")
                            .font(.largeTitle.weight(.light))
                            .foregroundStyle(.secondary)
                        Text(DockPreviewStrings.text(.calendarNoEvents))
                            .font(.headline)
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity, minHeight: 140)
                } else {
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 10) {
                            ForEach(events) { ev in
                                let rowShape = RoundedRectangle(cornerRadius: 16, style: .continuous)
                                let barColor = Color(hex: ev.calendarHex) ?? Color.accentColor

                                HStack(alignment: .center, spacing: 10) {
                                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                                        .fill(barColor)
                                        .frame(width: 3, height: 34)

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(ev.title)
                                            .font(.system(size: 13, weight: .medium))
                                            .foregroundStyle(.primary)
                                            .lineLimit(1)
                                        Text(ev.isAllDay
                                             ? DockPreviewStrings.text(.calendarAllDayBadge)
                                             : "\(Self.timeFormatter.string(from: ev.startDate)) – \(Self.timeFormatter.string(from: ev.endDate))")
                                            .font(.caption.monospacedDigit())
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                        if let loc = ev.location, !loc.isEmpty {
                                            HStack(spacing: 3) {
                                                Image(systemName: "location.fill")
                                                    .font(.system(size: 8.5))
                                                    .foregroundStyle(.tertiary)
                                                Text(loc)
                                                    .font(.caption2)
                                                    .foregroundStyle(.tertiary)
                                                    .lineLimit(1)
                                            }
                                        }
                                    }

                                    Spacer(minLength: 6)

                                    if let url = ev.meetingURL {
                                        Button(DockPreviewStrings.text(.calendarJoinButton)) {
                                            onJoinMeeting(url)
                                        }
                                        .buttonStyle(.plain)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(Capsule().fill(Color.accentColor))
                                    }
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .frame(minHeight: 60)
                                .background(rowShape.fill(Color.gray.opacity(0.14)))
                                .overlay(rowShape.strokeBorder(Color.primary.opacity(0.10), lineWidth: 1))
                            }
                        }
                    }
                    .frame(maxHeight: 420)
                }
            }
            .frame(width: 300)
        }
    }
}

private extension Color {
    init?(hex: String) {
        let trimmed = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        guard trimmed.count == 6, let int = UInt64(trimmed, radix: 16) else { return nil }
        let r = Double((int >> 16) & 0xFF) / 255.0
        let g = Double((int >> 8) & 0xFF) / 255.0
        let b = Double(int & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}
