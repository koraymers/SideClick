import AppKit
import SideClickCore
import SwiftUI

struct CmdTabOverlayItemModel: Identifiable, Equatable {
    let item: CmdTabWindowItem
    let appIcon: NSImage?
    let thumbnail: CGImage?

    var id: String { item.id }

    static func == (lhs: CmdTabOverlayItemModel, rhs: CmdTabOverlayItemModel) -> Bool {
        lhs.item == rhs.item && lhs.thumbnail === rhs.thumbnail
    }
}

/// Clean-room 1-to-1 AltTab-style floating Cmd+Tab HUD:
/// - Pure frosted vibrancy (`mediumLight` rawValue 8 / `dark` rawValue 2), NO opaque tint veil, NO outer stroke
/// - Native `23pt` continuous outer corner radius, `panel.hasShadow = true`
/// - Variable-width centered masonry rows for Thumbnails (`1pt` inter-cell gap, `12pt` inset, `3pt` accent selection)
/// - Native macOS `⌘Tab`-style App Icons (`70/110/150pt` icons, single active label directly beneath hovered/selected icon)
/// - Compact Titles list (`1pt` gap, `7pt` inset, `2pt` accent border, trailing monochrome SF Symbol status icons)
/// - 4 hover-only macOS Traffic Lights (`Quit`, `Close`, `Minimize`, `Fullscreen`, `16×16pt`, `8pt` gap, zero dark scrim)
struct CmdTabOverlayView: View {
    let items: [CmdTabOverlayItemModel]
    let selectedIndex: Int
    let isSearching: Bool
    @Binding var searchQuery: String
    let appearance: CmdTabAppearanceConfig
    let controls: CmdTabControlsConfig
    let themeConfig: ThemeConfig
    let hasScreenRecording: Bool
    var useLiquidGlass: Bool = false
    let onSelectIndex: (Int) -> Void
    let onActivateIndex: (Int) -> Void
    let onCloseItem: (CmdTabWindowItem) -> Void
    let onMinimizeItem: (CmdTabWindowItem) -> Void
    let onToggleFullscreenItem: (CmdTabWindowItem) -> Void
    let onToggleHideItem: (CmdTabWindowItem) -> Void
    let onQuitItem: (CmdTabWindowItem) -> Void
    let onForceQuitItem: (CmdTabWindowItem) -> Void
    let onContextMenuOpenChanged: (Bool) -> Void
    let onDismiss: () -> Void
    let onClearSearch: () -> Void

    @Environment(\.colorScheme) private var systemScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var hoveredID: String?

    private var effectiveScheme: ColorScheme {
        switch appearance.theme {
        case .system: return themeConfig.preferredColorScheme ?? systemScheme
        case .light: return .light
        case .dark: return .dark
        }
    }

    private var isDark: Bool { effectiveScheme == .dark }

    private var fontColor: Color {
        isDark ? Color.white.opacity(0.85) : Color.black.opacity(0.80)
    }

    private var tokens: SideClickTokens {
        SideClickTokens.resolve(
            theme: themeConfig,
            colorScheme: effectiveScheme,
            contrast: contrast,
            reduceTransparency: reduceTransparency
        )
    }

    private var effectiveStyle: CmdTabAppearanceStyle {
        if DockPreviewGeometryEngine.shouldUseCompactCmdTab(
            style: appearance.style,
            windowCount: items.count,
            autoCompactThreshold: appearance.autoCompactThreshold
        ) {
            return .titles
        }
        return appearance.style
    }

    private var resolvedSize: CmdTabAppearanceSize {
        if appearance.size != .auto { return appearance.size }
        if items.count <= 6 { return .large }
        if items.count <= 14 { return .medium }
        return .small
    }

    private var outerCornerRadius: CGFloat { 23 }

    private var outerPadding: CGFloat {
        switch effectiveStyle {
        case .thumbnails, .titles: return 18
        case .appIcons: return resolvedSize == .large ? 28 : 25
        }
    }

    private var viewportMaxWidth: CGFloat {
        let screenW = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame.width ?? 1440
        return max(320, screenW * 0.90 - outerPadding * 2)
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: outerCornerRadius, style: .continuous)

        VStack(alignment: .center, spacing: 10) {
            if isSearching {
                AltTabSearchField(
                    text: $searchQuery,
                    placeholder: CmdTabStrings.text(.searchPlaceholder),
                    isDark: isDark
                )
                .frame(width: min(viewportMaxWidth, 320), height: 30)
            }

            if items.isEmpty {
                emptyState
            } else {
                switch effectiveStyle {
                case .thumbnails:
                    thumbnailsMasonryGrid
                case .appIcons:
                    appIconsRowGrid
                case .titles:
                    titlesList
                }
            }

            if controls.showSearchHint {
                footerHints
            }
        }
        .padding(.horizontal, outerPadding)
        .padding(.top, outerPadding)
        .padding(.bottom, effectiveStyle == .appIcons ? max(12, outerPadding - 2) : outerPadding)
        .frame(minWidth: isSearching ? min(viewportMaxWidth, 320) + outerPadding * 2 : nil)
        .background {
            if reduceTransparency {
                shape.fill(isDark ? Color(white: 0.14) : Color(white: 0.96))
            } else if useLiquidGlass {
                shape.fill(.ultraThinMaterial)
                    .clipShape(shape)
                    .overlay {
                        shape.strokeBorder(
                            LinearGradient(
                                stops: [
                                    .init(color: Color.white.opacity(0.35), location: 0.00),
                                    .init(color: Color.white.opacity(0.12), location: 0.25),
                                    .init(color: Color.white.opacity(0.05), location: 0.50),
                                    .init(color: Color.white.opacity(0.12), location: 0.75),
                                    .init(color: Color.white.opacity(0.28), location: 1.00)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.0
                        )
                    }
            } else {
                AltTabFrostedBackdrop(isDark: isDark, cornerRadius: outerCornerRadius)
                    .clipShape(shape)
            }
        }
        .environment(\.colorScheme, effectiveScheme)
        .transaction { $0.disablesAnimations = true }
    }

    private var emptyState: some View {
        Text(isSearching ? CmdTabStrings.text(.noSearchResults) : CmdTabStrings.text(.noWindowsFound))
            .font(.system(size: 13))
            .foregroundStyle(isDark ? Color.white.opacity(0.60) : Color.black.opacity(0.55))
            .frame(minWidth: 240, minHeight: 54)
    }

    // MARK: - Layout 1: Thumbnails Variable-Width Masonry Grid

    private var thumbnailMetrics: (iconSize: CGFloat, fontSize: CGFloat, rowHeight: CGFloat, minW: CGFloat, maxW: CGFloat) {
        switch resolvedSize {
        case .small: return (16, 13, 146, 132, 240)
        case .medium: return (24, 14, 186, 168, 300)
        case .large, .auto: return (28, 16, 232, 200, 360)
        }
    }

    private func computeThumbnailTileSize(for item: CmdTabWindowItem) -> CGSize {
        let m = thumbnailMetrics
        let maxThumbH = m.rowHeight - 24 - 5 - m.iconSize
        if item.isWindowlessApp || item.bounds.width < 10 || item.bounds.height < 10 {
            let side = min(maxThumbH + 24, m.minW)
            return CGSize(width: max(side, m.minW), height: m.rowHeight)
        }
        let ratio = min(max(item.bounds.width / item.bounds.height, 0.55), 2.2)
        let idealThumbW = maxThumbH * ratio
        let clampedThumbW = min(max(idealThumbW, m.minW - 24), m.maxW - 24)
        return CGSize(width: round(clampedThumbW + 24), height: m.rowHeight)
    }

    private func makeMasonryRows(indexed: [(Int, CmdTabOverlayItemModel)], maxWidth: CGFloat, spacing: CGFloat) -> [[(Int, CmdTabOverlayItemModel, CGSize)]] {
        var rows: [[(Int, CmdTabOverlayItemModel, CGSize)]] = []
        var current: [(Int, CmdTabOverlayItemModel, CGSize)] = []
        var currentW: CGFloat = 0

        for entry in indexed {
            let sz = computeThumbnailTileSize(for: entry.1.item)
            let needed = current.isEmpty ? sz.width : (currentW + spacing + sz.width)
            if !current.isEmpty && needed > maxWidth {
                rows.append(current)
                current = [(entry.0, entry.1, sz)]
                currentW = sz.width
            } else {
                current.append((entry.0, entry.1, sz))
                currentW = needed
            }
        }
        if !current.isEmpty { rows.append(current) }
        return rows
    }

    private var thumbnailsMasonryGrid: some View {
        let indexed = Array(items.enumerated())
        let rows = makeMasonryRows(indexed: indexed, maxWidth: viewportMaxWidth, spacing: 1)

        return VStack(alignment: .center, spacing: 1) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(alignment: .center, spacing: 1) {
                    ForEach(row, id: \.1.id) { idx, model, tileSize in
                        altTabThumbnailTile(model: model, index: idx, tileSize: tileSize, isSelected: idx == selectedIndex)
                    }
                }
            }
        }
    }

    private func altTabThumbnailTile(
        model: CmdTabOverlayItemModel,
        index: Int,
        tileSize: CGSize,
        isSelected: Bool
    ) -> some View {
        let item = model.item
        let isHovered = (hoveredID == item.id)
        let m = thumbnailMetrics
        let innerW = tileSize.width - 24
        let thumbH = tileSize.height - 24 - 5 - m.iconSize
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)

        let tileFill: Color = isSelected
            ? Color.accentColor.opacity(0.20)
            : (isHovered ? Color.accentColor.opacity(0.10) : .clear)
        let tileBorder: Color = isSelected
            ? Color.accentColor
            : (isHovered ? Color.accentColor.opacity(0.70) : .clear)

        return VStack(alignment: .leading, spacing: 5) {
            // Header row: [AppIcon] + 2pt + [Title] ... [Monochrome SF Symbol Status Icons]
            HStack(spacing: 2) {
                appIconView(model.appIcon, size: m.iconSize)
                    .shadow(color: Color.gray.opacity(0.40), radius: 2, x: 0.1, y: 1.0)

                highlightedTitleText(item.formattedTitle(mode: appearance.titleDisplay), fontSize: m.fontSize)
                    .lineLimit(1)
                    .truncationMode(truncationMode)
                    .padding(.leading, 2)

                Spacer(minLength: 4)

                statusSymbolRow(for: item, fontHeight: m.fontSize)
            }
            .frame(height: max(m.iconSize, m.fontSize + 2))

            // Thumbnail area: uncropped .fit, 0pt clip, shadow only, NO card box behind it
            ZStack(alignment: .topLeading) {
                Group {
                    if let cgImage = model.thumbnail, hasScreenRecording, !item.isWindowlessApp {
                        Image(decorative: cgImage, scale: 1.0)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(maxWidth: innerW, maxHeight: thumbH)
                            .shadow(color: Color.gray.opacity(0.40), radius: 3, x: 0.8, y: 2.2)
                    } else {
                        VStack(spacing: 4) {
                            appIconView(model.appIcon, size: min(innerW, thumbH) * 0.72)
                                .shadow(color: Color.gray.opacity(0.40), radius: 3, x: 0.8, y: 2.2)
                            if item.isWindowlessApp {
                                windowlessPill(large: resolvedSize == .large)
                            }
                        }
                    }
                }
                .frame(width: innerW, height: thumbH, alignment: .center)

                // AltTab 4 hover-only macOS Traffic Lights (NO dark scrim!)
                if appearance.showTrafficLightsOnHover && isHovered && !item.isWindowlessApp {
                    AltTabTrafficLights(
                        isMinimized: item.isMinimized,
                        isFullscreen: item.isFullscreen,
                        onQuit: { onQuitItem(item) },
                        onClose: { onCloseItem(item) },
                        onMinimize: { onMinimizeItem(item) },
                        onFullscreen: { onToggleFullscreenItem(item) }
                    )
                    .padding(.leading, 3)
                    .padding(.top, 2)
                }
            }
            .frame(width: innerW, height: thumbH)
        }
        .padding(12)
        .frame(width: tileSize.width, height: tileSize.height)
        .background(shape.fill(tileFill))
        .overlay(shape.strokeBorder(tileBorder, lineWidth: 3))
        .overlay {
            MiddleClickBridge(
                isEnabled: controls.middleClickToClose && !item.isWindowlessApp,
                onMiddleClick: { onCloseItem(item) },
                onRightClickState: onContextMenuOpenChanged
            )
        }
        .contentShape(shape)
        .onHover { hovering in
            hoveredID = hovering ? item.id : (hoveredID == item.id ? nil : hoveredID)
            if hovering && controls.mouseHoverEnabled {
                onSelectIndex(index)
            }
        }
        .onTapGesture {
            onActivateIndex(index)
        }
        .contextMenu {
            windowContextMenu(for: item, index: index)
        }
    }

    // MARK: - Layout 2: App Icons (Native macOS Cmd+Tab Style)

    private var appIconMetrics: (iconSize: CGFloat, fontSize: CGFloat, inset: CGFloat) {
        switch resolvedSize {
        case .small: return (70, 13, 5)
        case .medium: return (110, 14, 5)
        case .large, .auto: return (150, 16, 5)
        }
    }

    private var appIconsRowGrid: some View {
        let m = appIconMetrics
        let tileW = m.iconSize + m.inset * 2
        let maxPerRow = max(1, Int((viewportMaxWidth + 1) / (tileW + 1)))
        let rows: [[(Int, CmdTabOverlayItemModel)]] = stride(from: 0, to: items.count, by: maxPerRow).map { start in
            let end = min(start + maxPerRow, items.count)
            return (start..<end).map { ($0, items[$0]) }
        }
        let activeLabelIndex = hoveredID.flatMap { hid in items.firstIndex(where: { $0.id == hid }) } ?? selectedIndex

        return VStack(spacing: m.fontSize + 14) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 1) {
                    ForEach(row, id: \.1.id) { idx, model in
                        let isSelected = (idx == selectedIndex)
                        let isHovered = (hoveredID == model.id)
                        let showLabel = (idx == activeLabelIndex)
                        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)

                        let tileFill: Color = isSelected
                            ? Color.accentColor.opacity(0.20)
                            : (isHovered ? Color.accentColor.opacity(0.10) : .clear)
                        let tileBorder: Color = isSelected
                            ? Color.accentColor
                            : (isHovered ? Color.accentColor.opacity(0.70) : .clear)

                        ZStack(alignment: .bottom) {
                            appIconView(model.appIcon, size: m.iconSize)
                                .shadow(color: Color.gray.opacity(0.35), radius: 2, x: 0, y: 1)
                                .padding(m.inset)
                                .background(shape.fill(tileFill))
                                .overlay(shape.strokeBorder(tileBorder, lineWidth: 3))
                                .overlay(alignment: .bottom) {
                                    if model.item.isWindowlessApp {
                                        windowlessPill(large: resolvedSize == .large)
                                            .offset(y: 6)
                                    }
                                }

                            if showLabel {
                                highlightedTitleText(
                                    model.item.formattedTitle(mode: appearance.titleDisplay),
                                    fontSize: m.fontSize
                                )
                                .lineLimit(1)
                                .truncationMode(truncationMode)
                                .frame(width: min(tileW * 2.0, viewportMaxWidth))
                                .fixedSize(horizontal: true, vertical: false)
                                .offset(y: m.fontSize + 10)
                            }
                        }
                        .frame(width: tileW, height: tileW)
                        .overlay {
                            MiddleClickBridge(
                                isEnabled: controls.middleClickToClose && !model.item.isWindowlessApp,
                                onMiddleClick: { onCloseItem(model.item) },
                                onRightClickState: onContextMenuOpenChanged
                            )
                        }
                        .contentShape(shape)
                        .onHover { hovering in
                            hoveredID = hovering ? model.id : (hoveredID == model.id ? nil : hoveredID)
                            if hovering && controls.mouseHoverEnabled {
                                onSelectIndex(idx)
                            }
                        }
                        .onTapGesture {
                            onActivateIndex(idx)
                        }
                        .contextMenu {
                            windowContextMenu(for: model.item, index: idx)
                        }
                    }
                }
            }
        }
        .padding(.bottom, m.fontSize + 10)
    }

    // MARK: - Layout 3: Titles List (AltTab Compact List)

    private var titlesMetrics: (iconSize: CGFloat, fontSize: CGFloat, width: CGFloat) {
        switch resolvedSize {
        case .small: return (18, 13, 420)
        case .medium: return (24, 14, 520)
        case .large, .auto: return (30, 16, 620)
        }
    }

    private var titlesList: some View {
        let m = titlesMetrics
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)

        return VStack(spacing: 1) {
            ForEach(Array(items.enumerated()), id: \.element.id) { idx, model in
                let item = model.item
                let isSelected = (idx == selectedIndex)
                let isHovered = (hoveredID == item.id)

                let rowFill: Color = isSelected
                    ? Color.accentColor.opacity(0.20)
                    : (isHovered ? Color.accentColor.opacity(0.10) : .clear)
                let rowBorder: Color = isSelected
                    ? Color.accentColor
                    : (isHovered ? Color.accentColor.opacity(0.70) : .clear)

                HStack(spacing: 2) {
                    appIconView(model.appIcon, size: m.iconSize)
                        .shadow(color: Color.gray.opacity(0.35), radius: 1.5, x: 0, y: 1)

                    highlightedTitleText(item.formattedTitle(mode: appearance.titleDisplay), fontSize: m.fontSize)
                        .lineLimit(1)
                        .truncationMode(truncationMode)
                        .padding(.leading, 4)

                    Spacer(minLength: 10)

                    statusSymbolRow(for: item, fontHeight: m.fontSize)
                }
                .padding(7)
                .frame(width: min(m.width, viewportMaxWidth))
                .background(shape.fill(rowFill))
                .overlay(shape.strokeBorder(rowBorder, lineWidth: 2))
                .overlay {
                    MiddleClickBridge(
                        isEnabled: controls.middleClickToClose && !item.isWindowlessApp,
                        onMiddleClick: { onCloseItem(item) },
                        onRightClickState: onContextMenuOpenChanged
                    )
                }
                .contentShape(shape)
                .onHover { hovering in
                    hoveredID = hovering ? item.id : (hoveredID == item.id ? nil : hoveredID)
                    if hovering && controls.mouseHoverEnabled {
                        onSelectIndex(idx)
                    }
                }
                .onTapGesture {
                    onActivateIndex(idx)
                }
                .contextMenu {
                    windowContextMenu(for: item, index: idx)
                }
            }
        }
    }

    // MARK: - Monochrome SF Symbol Status Icons (Right-to-Left AltTab Order)

    @ViewBuilder
    private func statusSymbolRow(for item: CmdTabWindowItem, fontHeight: CGFloat) -> some View {
        let symSize = round(fontHeight * 0.85)
        if appearance.showStatusIcons || appearance.showSpaceBadges {
            HStack(spacing: 3) {
                if appearance.showStatusIcons {
                    if item.isMinimized {
                        Image(systemName: "minus.circle")
                            .font(.system(size: symSize))
                            .foregroundStyle(fontColor)
                    }
                    if item.isFullscreen {
                        Image(systemName: "plus.circle")
                            .font(.system(size: symSize))
                            .foregroundStyle(fontColor)
                    }
                    if item.isHidden {
                        Image(systemName: "circle.slash")
                            .font(.system(size: symSize))
                            .foregroundStyle(fontColor)
                    }
                }
                if appearance.showSpaceBadges, let space = item.spaceNumber {
                    let sym = (0...19).contains(space) ? "\(space).circle" : "star.circle"
                    Image(systemName: sym)
                        .font(.system(size: symSize))
                        .foregroundStyle(fontColor)
                }
            }
        }
    }

    private func windowlessPill(large: Bool) -> some View {
        RoundedRectangle(cornerRadius: 2, style: .continuous)
            .fill(fontColor.opacity(0.50))
            .frame(width: large ? 12 : 10, height: 5)
    }

    private func highlightedTitleText(_ title: String, fontSize: CGFloat) -> Text {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isSearching, !query.isEmpty,
              let range = title.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) else {
            return Text(title)
                .font(.system(size: fontSize, weight: .regular))
                .foregroundColor(fontColor)
        }
        var attr = AttributedString(title)
        attr.font = .system(size: fontSize, weight: .regular)
        attr.foregroundColor = fontColor
        if let attrRange = Range(range, in: attr) {
            attr[attrRange].backgroundColor = Color.yellow.opacity(0.50)
            attr[attrRange].foregroundColor = Color(white: 0.12)
        }
        return Text(attr)
    }

    @ViewBuilder
    private func windowContextMenu(for item: CmdTabWindowItem, index: Int) -> some View {
        Button(CmdTabStrings.text(.ctxFocus)) {
            onContextMenuOpenChanged(false)
            onActivateIndex(index)
        }
        if !item.isWindowlessApp {
            Button(CmdTabStrings.text(item.isMinimized ? .ctxRestore : .ctxMinimize)) {
                onContextMenuOpenChanged(false)
                onMinimizeItem(item)
            }
            Button(CmdTabStrings.text(item.isFullscreen ? .ctxExitFullscreen : .ctxFullscreen)) {
                onContextMenuOpenChanged(false)
                onToggleFullscreenItem(item)
            }
        }
        Button(CmdTabStrings.text(item.isHidden ? .ctxShowApp : .ctxHideApp)) {
            onContextMenuOpenChanged(false)
            onToggleHideItem(item)
        }
        Divider()
        if !item.isWindowlessApp {
            Button(CmdTabStrings.text(.ctxCloseWindow)) {
                onContextMenuOpenChanged(false)
                onCloseItem(item)
            }
        }
        Button(CmdTabStrings.text(.ctxQuitApp)) {
            onContextMenuOpenChanged(false)
            onQuitItem(item)
        }
        if NSEvent.modifierFlags.contains(.option) {
            Button(CmdTabStrings.text(.ctxForceQuitApp), role: .destructive) {
                onContextMenuOpenChanged(false)
                onForceQuitItem(item)
            }
        }
    }

    private var footerHints: some View {
        HStack(spacing: 8) {
            hintChip("↩", CmdTabStrings.text(.hintFocus))
            hintChip("S", CmdTabStrings.text(.hintSearch))
            if controls.actionKeysEnabled {
                hintChip("W", CmdTabStrings.text(.hintClose))
                hintChip("M", CmdTabStrings.text(.hintMinimize))
                hintChip("H", CmdTabStrings.text(.hintHide))
                hintChip("Q", CmdTabStrings.text(.hintQuit))
            }
            Spacer(minLength: 4)
            hintChip("⎋", CmdTabStrings.text(.cancelButton))
        }
        .padding(.top, 2)
    }

    private func hintChip(_ key: String, _ label: String) -> some View {
        HStack(spacing: 3) {
            Text(key)
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .foregroundStyle(fontColor)
                .padding(.horizontal, 4)
                .padding(.vertical, 1)
                .background(RoundedRectangle(cornerRadius: 4).fill(fontColor.opacity(0.10)))
            Text(label)
                .font(.system(size: 10))
                .foregroundStyle(fontColor.opacity(0.75))
                .lineLimit(1)
        }
    }

    @ViewBuilder
    private func appIconView(_ image: NSImage?, size: CGFloat) -> some View {
        if let image {
            Image(nsImage: image)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: size, height: size)
        } else {
            Image(systemName: "app.fill")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: size, height: size)
                .foregroundStyle(fontColor.opacity(0.65))
        }
    }

    private var truncationMode: Text.TruncationMode {
        switch appearance.titleTruncation {
        case .end: return .tail
        case .middle: return .middle
        case .start: return .head
        }
    }
}

// MARK: - AltTab 4 Hover-Only Traffic Light Buttons (16pt, 8pt gap, NO dark scrim)

private struct AltTabTrafficLights: View {
    let isMinimized: Bool
    let isFullscreen: Bool
    let onQuit: () -> Void
    let onClose: () -> Void
    let onMinimize: () -> Void
    let onFullscreen: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            AltTabTrafficDot(
                top: Color(red: 0.77, green: 0.35, blue: 1.0),
                bottom: Color(red: 0.74, green: 0.32, blue: 1.0),
                stroke: Color(red: 0.62, green: 0.23, blue: 0.88),
                symbolColor: Color(red: 0.25, green: 0.0, blue: 0.40),
                symbol: "power",
                label: CmdTabStrings.text(.hintQuit),
                action: onQuit
            )
            AltTabTrafficDot(
                top: Color(red: 1.0, green: 0.388, blue: 0.357),
                bottom: Color(red: 1.0, green: 0.373, blue: 0.337),
                stroke: Color(red: 0.886, green: 0.243, blue: 0.216),
                symbolColor: Color(red: 0.302, green: 0.0, blue: 0.0),
                symbol: "xmark",
                label: CmdTabStrings.text(.hintClose),
                action: onClose
            )
            AltTabTrafficDot(
                top: Color(red: 1.0, green: 0.773, blue: 0.184),
                bottom: Color(red: 1.0, green: 0.741, blue: 0.180),
                stroke: Color(red: 0.875, green: 0.616, blue: 0.094),
                symbolColor: Color(red: 0.600, green: 0.345, blue: 0.004),
                symbol: "minus",
                label: CmdTabStrings.text(isMinimized ? .ctxRestore : .hintMinimize),
                action: onMinimize
            )
            AltTabTrafficDot(
                top: Color(red: 0.153, green: 0.816, blue: 0.255),
                bottom: Color(red: 0.153, green: 0.788, blue: 0.247),
                stroke: Color(red: 0.180, green: 0.690, blue: 0.235),
                symbolColor: Color(red: 0.004, green: 0.392, blue: 0.0),
                symbol: isFullscreen ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right",
                label: CmdTabStrings.text(isFullscreen ? .ctxExitFullscreen : .ctxFullscreen),
                action: onFullscreen
            )
        }
    }
}

private struct AltTabTrafficDot: View {
    let top: Color
    let bottom: Color
    let stroke: Color
    let symbolColor: Color
    let symbol: String
    let label: String
    let action: () -> Void

    @State private var isHovered = false
    @State private var isPressed = false

    var body: some View {
        ZStack {
            Circle()
                .fill(LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom))
                .overlay(Circle().strokeBorder(stroke, lineWidth: 0.5))
                .overlay(
                    Circle().fill(isPressed ? Color.black.opacity(0.50) : (isHovered ? Color.black.opacity(0.25) : .clear))
                )
            Image(systemName: symbol)
                .font(.system(size: 7.5, weight: .bold))
                .foregroundStyle(symbolColor)
        }
        .frame(width: 16, height: 16)
        .contentShape(Circle().inset(by: -3))
        .onHover { isHovered = $0 }
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in isPressed = true }
                .onEnded { _ in
                    isPressed = false
                    action()
                }
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { action() }
    }
}

// MARK: - Native Centered NSSearchField

private struct AltTabSearchField: NSViewRepresentable {
    @Binding var text: String
    let placeholder: String
    let isDark: Bool

    func makeCoordinator() -> Coordinator { Coordinator(text: $text) }

    func makeNSView(context: Context) -> NSSearchField {
        let field = NSSearchField()
        field.bezelStyle = .roundedBezel
        field.controlSize = .large
        field.usesSingleLineMode = true
        field.placeholderString = placeholder
        field.delegate = context.coordinator
        field.stringValue = text
        return field
    }

    func updateNSView(_ nsView: NSSearchField, context: Context) {
        if nsView.stringValue != text {
            nsView.stringValue = text
        }
        nsView.placeholderString = placeholder
        nsView.appearance = NSAppearance(named: isDark ? .vibrantDark : .vibrantLight)
    }

    final class Coordinator: NSObject, NSSearchFieldDelegate {
        @Binding var text: String
        init(text: Binding<String>) { _text = text }
        func controlTextDidChange(_ obj: Notification) {
            if let field = obj.object as? NSSearchField {
                text = field.stringValue
            }
        }
    }
}

// MARK: - Pure Frosted Vibrancy Backdrop (AltTab Materials: rawValue 8 Light / 2 Dark)

private struct AltTabFrostedBackdrop: NSViewRepresentable {
    let isDark: Bool
    let cornerRadius: CGFloat

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.blendingMode = .behindWindow
        view.state = .active
        updateAppearance(view)
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        updateAppearance(nsView)
    }

    private func updateAppearance(_ view: NSVisualEffectView) {
        view.material = isDark ? .hudWindow : .popover
        view.appearance = NSAppearance(named: isDark ? .vibrantDark : .vibrantLight)
        view.wantsLayer = true
        view.layer?.cornerRadius = cornerRadius
        view.layer?.cornerCurve = .continuous
        view.layer?.masksToBounds = true
    }
}

// MARK: - Middle-Click Bridge (shared with Dock Preview cards)

struct MiddleClickBridge: NSViewRepresentable {
    let isEnabled: Bool
    let onMiddleClick: () -> Void
    let onRightClickState: ((Bool) -> Void)?

    func makeNSView(context: Context) -> MiddleClickNSView {
        let view = MiddleClickNSView()
        view.isEnabled = isEnabled
        view.onMiddleClick = onMiddleClick
        view.onRightClickState = onRightClickState
        return view
    }

    func updateNSView(_ nsView: MiddleClickNSView, context: Context) {
        nsView.isEnabled = isEnabled
        nsView.onMiddleClick = onMiddleClick
        nsView.onRightClickState = onRightClickState
    }

    final class MiddleClickNSView: NSView {
        var isEnabled: Bool = false
        var onMiddleClick: (() -> Void)?
        var onRightClickState: ((Bool) -> Void)?

        override func hitTest(_ point: NSPoint) -> NSView? {
            guard let event = NSApp.currentEvent else { return nil }
            let localPoint = convert(point, from: superview)
            guard bounds.contains(localPoint) else { return nil }
            if event.type == .rightMouseDown {
                onRightClickState?(true)
                return nil
            }
            if isEnabled && event.type == .otherMouseDown && event.buttonNumber == 2 {
                return self
            }
            return nil
        }

        override func otherMouseDown(with event: NSEvent) {
            if isEnabled && event.buttonNumber == 2 {
                onMiddleClick?()
                return
            }
            super.otherMouseDown(with: event)
        }
    }
}
