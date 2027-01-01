import AppKit
import os
import SideClickCore
import SwiftUI
import UniformTypeIdentifiers

struct CmdTabOverlayItemModel: Identifiable, Equatable {
    let item: CmdTabWindowItem
    let appIcon: NSImage?
    let thumbnail: CGImage?

    var id: String { item.id }

    static func == (lhs: CmdTabOverlayItemModel, rhs: CmdTabOverlayItemModel) -> Bool {
        lhs.item == rhs.item && lhs.thumbnail === rhs.thumbnail
    }
}

/// Clean-room 5-layout floating Cmd+Tab HUD (`Deck`, `Stage`, `List + Preview`, `App Icons`, `Titles`)
/// with sliding selection plates, ambient hero tinting, centered filmstrip, shrink-out card removal,
/// Dock unread badges, browser-tab indicators, file drag-and-drop, and full Reduce Motion compliance.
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
    var isMirror: Bool = false
    var removingIDs: Set<String> = []
    var totalSearchCount: Int? = nil
    var heroTransitionDirection: Int = 0
    var onDropFiles: (([URL], CmdTabWindowItem) -> Void)? = nil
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var selectionNS
    @State private var hoveredID: String?
    @State private var dropTargetedID: String?

    private var effectiveScheme: ColorScheme {
        switch appearance.theme {
        case .system: return themeConfig.preferredColorScheme ?? systemScheme
        case .light: return .light
        case .dark: return .dark
        }
    }

    private var isDark: Bool { effectiveScheme == .dark }

    private var fontColor: Color {
        isDark ? Color.white.opacity(0.88) : Color.black.opacity(0.84)
    }

    private var animPolicy: (motion: Bool, fades: Bool) {
        CmdTabDeckLayoutEngine.resolveAnimationPolicy(
            settingEnabled: appearance.panelAnimations,
            reduceMotion: reduceMotion
        )
    }

    private var deckSelectionAnimation: Animation? {
        animPolicy.motion ? .timingCurve(0.30, 1.22, 0.45, 1.0, duration: 0.24) : nil
    }

    private var listSelectionAnimation: Animation? {
        animPolicy.motion ? .timingCurve(0.20, 0.90, 0.30, 1.0, duration: 0.16) : nil
    }

    private var heroTransition: AnyTransition {
        if animPolicy.motion {
            let edge: Edge = heroTransitionDirection >= 0 ? .trailing : .leading
            return .asymmetric(
                insertion: .move(edge: edge).combined(with: .opacity),
                removal: .move(edge: edge == .trailing ? .leading : .trailing).combined(with: .opacity)
            )
        }
        return animPolicy.fades ? .opacity : .identity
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

    private var outerCornerRadius: CGFloat { 26 }

    private var outerPadding: CGFloat {
        switch effectiveStyle {
        case .thumbnails, .stage, .list, .titles: return 18
        case .appIcons: return resolvedSize == .large ? 26 : 22
        }
    }

    private var viewportMaxWidth: CGFloat {
        let usable = (NSScreen.main ?? NSScreen.screens.first).map(CmdTabOverlayPanelController.usableFrame)
        let screenW = usable?.width ?? 1440
        return max(340, screenW * 0.90 - outerPadding * 2)
    }

    private var viewportMaxHeight: CGFloat {
        let usable = (NSScreen.main ?? NSScreen.screens.first).map(CmdTabOverlayPanelController.usableFrame)
        let screenH = usable?.height ?? 900
        let searchSpace: CGFloat = isSearching ? 54 : 0
        return max(200, screenH * 0.86 - outerPadding * 2 - searchSpace)
    }

    private var accentColor: Color {
        themeConfig.accentColor.swiftUIColor(isDark: isDark)
    }

    private var selectedModel: CmdTabOverlayItemModel? {
        guard items.indices.contains(selectedIndex) else { return items.first }
        return items[selectedIndex]
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: outerCornerRadius, style: .continuous)

        VStack(alignment: .center, spacing: 12) {
            if isSearching && !isMirror {
                searchBarView
                    .frame(width: min(viewportMaxWidth, 420), height: 34)
            }

            if items.isEmpty {
                emptyState
            } else {
                switch effectiveStyle {
                case .thumbnails:
                    deckBalancedGrid
                case .stage:
                    stageLayout
                case .list:
                    listWithPreviewLayout
                case .appIcons:
                    appIconsRowGrid
                case .titles:
                    titlesList
                }
            }

            if controls.showSearchHint && !items.isEmpty {
                footerHints
            }
        }
        .padding(.horizontal, outerPadding)
        .padding(.top, outerPadding)
        .padding(.bottom, effectiveStyle == .appIcons ? max(14, outerPadding - 2) : outerPadding)
        .frame(minWidth: isSearching ? min(viewportMaxWidth, 420) + outerPadding * 2 : nil)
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
                                    .init(color: Color.white.opacity(isDark ? 0.34 : 0.65), location: 0.00),
                                    .init(color: Color.white.opacity(isDark ? 0.10 : 0.25), location: 0.30),
                                    .init(color: Color.white.opacity(isDark ? 0.04 : 0.10), location: 0.55),
                                    .init(color: Color.white.opacity(isDark ? 0.24 : 0.45), location: 1.00)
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
                .overlay {
                    shape.strokeBorder(
                        LinearGradient(
                            stops: [
                                .init(color: Color.white.opacity(isDark ? 0.22 : 0.55), location: 0.0),
                                .init(color: Color.white.opacity(isDark ? 0.05 : 0.18), location: 0.5),
                                .init(color: Color.white.opacity(isDark ? 0.14 : 0.36), location: 1.0)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.8
                    )
                }
            }
        }
        .environment(\.colorScheme, effectiveScheme)
    }

    // MARK: - Search Bar with Live Counter

    private var searchBarView: some View {
        let countText: String = {
            let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return "" }
            let denom = max(totalSearchCount ?? items.count, items.count)
            return "\(items.count) / \(denom)"
        }()

        return HStack(spacing: 8) {
            AltTabSearchField(
                text: $searchQuery,
                placeholder: CmdTabStrings.text(.searchPlaceholder),
                isDark: isDark
            )
            if !countText.isEmpty {
                Text(countText)
                    .font(.system(size: 11, weight: .semibold).monospacedDigit())
                    .foregroundStyle(fontColor.opacity(0.65))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(fontColor.opacity(0.10)))
                    .fixedSize()
            }
        }
    }

    private var emptyState: some View {
        Text(isSearching ? CmdTabStrings.text(.noSearchResults) : CmdTabStrings.text(.noWindowsFound))
            .font(.system(size: 13))
            .foregroundStyle(isDark ? Color.white.opacity(0.60) : Color.black.opacity(0.55))
            .frame(minWidth: 260, minHeight: 60)
    }

    // MARK: - Layout 1: Deck (Balanced Rows + Glowing Sliding Plate + Lift)

    private var deckBalancedGrid: some View {
        let aspects = items.map { model -> CGFloat in
            let item = model.item
            if item.isWindowlessApp || item.isBrowserTab || item.bounds.width < 10 || item.bounds.height < 10 {
                return 1.6
            }
            return item.bounds.width / item.bounds.height
        }
        let deckLayout = CmdTabDeckLayoutEngine.computeDeck(
            aspects: aspects,
            size: appearance.size,
            available: CGSize(width: viewportMaxWidth, height: viewportMaxHeight)
        )

        let gridBody = VStack(alignment: .center, spacing: CmdTabDeckLayoutEngine.interCellSpacing) {
            ForEach(Array(deckLayout.rows.enumerated()), id: \.offset) { _, rowRange in
                HStack(alignment: .center, spacing: CmdTabDeckLayoutEngine.interCellSpacing) {
                    ForEach(Array(rowRange), id: \.self) { idx in
                        if items.indices.contains(idx) {
                            let model = items[idx]
                            let tileSize = deckLayout.frames[idx].size
                            deckCell(
                                model: model,
                                index: idx,
                                tileSize: tileSize,
                                iconSize: deckLayout.iconSize,
                                fontSize: deckLayout.titleSize,
                                isSelected: idx == selectedIndex
                            )
                        }
                    }
                }
            }
        }
        .animation(deckSelectionAnimation, value: selectedIndex)

        if deckLayout.contentSize.height > deckLayout.viewportHeight + 1 {
            return AnyView(
                ScrollView(.vertical, showsIndicators: true) {
                    gridBody.padding(6)
                }
                .frame(maxWidth: viewportMaxWidth + 12, maxHeight: deckLayout.viewportHeight + 12)
            )
        }
        return AnyView(gridBody.padding(6))
    }

    private func deckCell(
        model: CmdTabOverlayItemModel,
        index: Int,
        tileSize: CGSize,
        iconSize: CGFloat,
        fontSize: CGFloat,
        isSelected: Bool
    ) -> some View {
        let item = model.item
        let isHovered = (hoveredID == item.id)
        let isDropTarget = (dropTargetedID == item.id)
        let isRemoving = removingIDs.contains(item.id)
        let inset = CmdTabDeckLayoutEngine.cellInset
        let innerW = max(48, tileSize.width - inset * 2)
        let thumbH = max(40, tileSize.height - inset * 2 - CmdTabDeckLayoutEngine.headerGap - iconSize)
        let plateShape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        let thumbShape = RoundedRectangle(cornerRadius: 9, style: .continuous)
        let liftScale: CGFloat = (isSelected && animPolicy.motion) ? 1.025 : 1.0

        return VStack(alignment: .leading, spacing: CmdTabDeckLayoutEngine.headerGap) {
            HStack(spacing: 6) {
                appIconWithDockBadge(model.appIcon, badge: appearance.showDockBadges ? item.dockBadge : nil, size: iconSize)
                highlightedTitleText(item.formattedTitle(mode: appearance.titleDisplay), fontSize: fontSize)
                    .lineLimit(1)
                    .truncationMode(truncationMode)
                Spacer(minLength: 4)
                statusSymbolRow(for: item, fontHeight: fontSize)
            }
            .frame(height: max(iconSize, fontSize + 2))

            ZStack(alignment: .topLeading) {
                ZStack {
                    if let cgImage = model.thumbnail, hasScreenRecording, !item.isWindowlessApp, !item.isBrowserTab {
                        Image(decorative: cgImage, scale: 1.0)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(maxWidth: innerW, maxHeight: thumbH)
                            .clipShape(thumbShape)
                    } else {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(fontColor.opacity(0.06))
                            .overlay {
                                VStack(spacing: 5) {
                                    appIconView(model.appIcon, size: min(innerW, thumbH) * 0.48)
                                    if item.isWindowlessApp {
                                        Text(CmdTabStrings.text(.badgeNoWindow))
                                            .font(.system(size: 10.5, weight: .medium))
                                            .foregroundStyle(fontColor.opacity(0.55))
                                            .lineLimit(1)
                                    } else if let host = item.browserTab?.host, !host.isEmpty {
                                        Text(host)
                                            .font(.system(size: 10.5, weight: .medium))
                                            .foregroundStyle(fontColor.opacity(0.65))
                                            .lineLimit(1)
                                            .truncationMode(.middle)
                                            .padding(.horizontal, 8)
                                    }
                                }
                            }
                    }
                }
                .frame(width: innerW, height: thumbH)
                .shadow(
                    color: Color.black.opacity(isSelected ? 0.34 : 0.20),
                    radius: isSelected ? 11 : 5,
                    x: 0,
                    y: isSelected ? 4 : 2
                )
                .scaleEffect(liftScale)
                .animation(animPolicy.motion ? .timingCurve(0.30, 1.30, 0.50, 1.0, duration: 0.20) : nil, value: isSelected)

                if appearance.showTrafficLightsOnHover && isHovered && !item.isWindowlessApp && !item.isBrowserTab {
                    AltTabTrafficLights(
                        isMinimized: item.isMinimized,
                        isFullscreen: item.isFullscreen,
                        onQuit: { onQuitItem(item) },
                        onClose: { onCloseItem(item) },
                        onMinimize: { onMinimizeItem(item) },
                        onFullscreen: { onToggleFullscreenItem(item) }
                    )
                    .padding(5)
                }

                if isDropTarget {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(accentColor, style: StrokeStyle(lineWidth: 2, dash: [5, 3]))
                        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(accentColor.opacity(0.16)))
                        .overlay {
                            Text(CmdTabStrings.text(.dropToOpenHint))
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(fontColor)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(.ultraThinMaterial))
                        }
                }
            }
            .frame(width: innerW, height: thumbH)
        }
        .padding(inset)
        .frame(width: tileSize.width, height: tileSize.height)
        .background {
            ZStack {
                if isSelected {
                    plateShape
                        .fill(accentColor.opacity(0.18))
                        .overlay(plateShape.strokeBorder(accentColor.opacity(0.95), lineWidth: 2.5))
                        .shadow(color: accentColor.opacity(0.42), radius: 10, x: 0, y: 0)
                        .matchedGeometryEffect(id: "deckSelectionPlate", in: selectionNS)
                } else if isHovered || isDropTarget {
                    plateShape
                        .fill(fontColor.opacity(isDropTarget ? 0.14 : 0.08))
                        .overlay(plateShape.strokeBorder(isDropTarget ? accentColor : .clear, lineWidth: 1.5))
                }
            }
        }
        .opacity(isRemoving ? 0.0 : 1.0)
        .scaleEffect(isRemoving && animPolicy.motion ? 0.86 : 1.0)
        .animation(animPolicy.fades ? .easeIn(duration: 0.18) : nil, value: isRemoving)
        .overlay {
            MiddleClickBridge(
                isEnabled: controls.middleClickToClose && !item.isWindowlessApp && !item.isBrowserTab,
                onMiddleClick: { onCloseItem(item) },
                onRightClickState: onContextMenuOpenChanged
            )
        }
        .contentShape(plateShape)
        .onHover { hovering in
            hoveredID = hovering ? item.id : (hoveredID == item.id ? nil : hoveredID)
            if hovering && controls.mouseHoverEnabled {
                onSelectIndex(index)
            }
        }
        .onTapGesture { onActivateIndex(index) }
        .onDrop(of: [.fileURL], isTargeted: dropBinding(for: item)) { providers in
            handleFileDrop(providers: providers, onto: item)
        }
        .contextMenu { windowContextMenu(for: item, index: index) }
    }

    // MARK: - Layout 2: Stage (Hero Stage + Centered Filmstrip Carousel)

    private var stageLayout: some View {
        let stageW = min(max(viewportMaxWidth * 0.72, 520), viewportMaxWidth)
        let stripItemW: CGFloat = resolvedSize == .small ? 104 : (resolvedSize == .medium ? 128 : 148)
        let stripItemH: CGFloat = resolvedSize == .small ? 66 : (resolvedSize == .medium ? 80 : 92)
        let stageH = max(170, min(stageW * 0.44, viewportMaxHeight - stripItemH - 86))

        return VStack(spacing: 14) {
            if let current = selectedModel {
                heroStageView(model: current, index: selectedIndex, width: stageW, height: stageH)
            }

            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(Array(items.enumerated()), id: \.element.id) { idx, model in
                            stageFilmstripCell(
                                model: model,
                                index: idx,
                                size: CGSize(width: stripItemW, height: stripItemH),
                                isSelected: idx == selectedIndex
                            )
                            .id(model.id)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 8)
                }
                .frame(width: stageW, height: stripItemH + 16)
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0.0),
                            .init(color: .black, location: 0.05),
                            .init(color: .black, location: 0.95),
                            .init(color: .clear, location: 1.0)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .onChange(of: selectedIndex) { newIdx in
                    guard items.indices.contains(newIdx) else { return }
                    let targetID = items[newIdx].id
                    if animPolicy.motion {
                        withAnimation(.timingCurve(0.20, 0.90, 0.30, 1.0, duration: 0.24)) {
                            proxy.scrollTo(targetID, anchor: .center)
                        }
                    } else {
                        proxy.scrollTo(targetID, anchor: .center)
                    }
                }
            }
        }
    }

    private func stageFilmstripCell(
        model: CmdTabOverlayItemModel,
        index: Int,
        size: CGSize,
        isSelected: Bool
    ) -> some View {
        let item = model.item
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        let isDropTarget = (dropTargetedID == item.id)

        return ZStack(alignment: .bottomLeading) {
            if let cg = model.thumbnail, hasScreenRecording, !item.isWindowlessApp, !item.isBrowserTab {
                Image(decorative: cg, scale: 1.0)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: size.width, height: size.height)
                    .clipShape(shape)
            } else {
                shape
                    .fill(fontColor.opacity(0.08))
                    .overlay {
                        appIconView(model.appIcon, size: min(size.height * 0.56, 40))
                    }
            }

            if model.thumbnail != nil && hasScreenRecording && !item.isWindowlessApp {
                appIconWithDockBadge(model.appIcon, badge: appearance.showDockBadges ? item.dockBadge : nil, size: 22)
                    .padding(6)
            }
        }
        .frame(width: size.width, height: size.height)
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(isSelected || isDropTarget ? accentColor : fontColor.opacity(0.14), lineWidth: isSelected ? 2.5 : 0.75)
                .padding(-3)
        }
        .opacity(isSelected ? 1.0 : 0.62)
        .animation(animPolicy.fades ? .easeOut(duration: 0.18) : nil, value: isSelected)
        .contentShape(shape)
        .onHover { hovering in
            if hovering && controls.mouseHoverEnabled {
                onSelectIndex(index)
            }
        }
        .onTapGesture { onActivateIndex(index) }
        .onDrop(of: [.fileURL], isTargeted: dropBinding(for: item)) { providers in
            handleFileDrop(providers: providers, onto: item)
        }
        .contextMenu { windowContextMenu(for: item, index: index) }
    }

    // MARK: - Layout 3: List + Live Preview

    private var listWithPreviewLayout: some View {
        let widthScale = CGFloat(
            min(
                max(appearance.listPanelWidthScale, CmdTabAppearanceConfig.minListPanelWidthScale),
                CmdTabAppearanceConfig.maxListPanelWidthScale
            )
        )
        let listW = min(max(viewportMaxWidth * 0.36 * widthScale, 260), min(viewportMaxWidth * 0.48, 560))
        let remainingW = max(320, viewportMaxWidth - listW - 20)
        let heroW = min(max(remainingW * min(widthScale, 1.25), 320), min(remainingW, 920))
        let rowH: CGFloat = resolvedSize == .small ? 36 : (resolvedSize == .medium ? 42 : 48)
        let iconSz: CGFloat = resolvedSize == .small ? 20 : (resolvedSize == .medium ? 24 : 28)
        let heroH = max(210, min(heroW * 0.56, viewportMaxHeight - 66))
        let totalH = max(min(CGFloat(items.count) * (rowH + 2), viewportMaxHeight), heroH + 62)

        return HStack(alignment: .center, spacing: 18) {
            ScrollViewReader { proxy in
                ScrollView(.vertical, showsIndicators: true) {
                    VStack(spacing: 2) {
                        ForEach(Array(items.enumerated()), id: \.element.id) { idx, model in
                            compactSelectableRow(
                                model: model,
                                index: idx,
                                width: listW,
                                rowHeight: rowH,
                                iconSize: iconSz,
                                fontSize: resolvedSize == .small ? 12.5 : 13.5,
                                showSubtitle: true,
                                selectionID: "listSelectionPlate"
                            )
                            .id(model.id)
                        }
                    }
                    .animation(listSelectionAnimation, value: selectedIndex)
                }
                .frame(width: listW, height: totalH)
                .onChange(of: selectedIndex) { newIdx in
                    guard items.indices.contains(newIdx) else { return }
                    proxy.scrollTo(items[newIdx].id, anchor: .center)
                }
            }

            if let current = selectedModel {
                heroStageView(model: current, index: selectedIndex, width: heroW, height: heroH)
            }
        }
    }

    // MARK: - Shared Hero Stage View (Stage & List Layouts)

    private func heroStageView(
        model: CmdTabOverlayItemModel,
        index: Int,
        width: CGFloat,
        height: CGFloat
    ) -> some View {
        let item = model.item
        let stageShape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        let ambientTint: Color = model.thumbnail.flatMap { Self.averageColor(from: $0) } ?? fontColor.opacity(0.05)
        let isDropTarget = (dropTargetedID == item.id)

        return VStack(alignment: .leading, spacing: 10) {
            ZStack {
                stageShape
                    .fill(ambientTint.opacity(isDark ? 0.28 : 0.20))
                    .overlay(stageShape.strokeBorder(isDropTarget ? accentColor : fontColor.opacity(0.10), lineWidth: isDropTarget ? 2 : 1))
                    .animation(animPolicy.fades ? .easeOut(duration: 0.24) : nil, value: model.id)

                Group {
                    if let cg = model.thumbnail, hasScreenRecording, !item.isWindowlessApp, !item.isBrowserTab {
                        Image(decorative: cg, scale: 1.0)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                            .shadow(color: Color.black.opacity(0.32), radius: 14, x: 0, y: 6)
                            .padding(14)
                    } else {
                        VStack(spacing: 10) {
                            appIconView(model.appIcon, size: min(96, height * 0.42))
                            if item.isWindowlessApp {
                                Text(CmdTabStrings.text(.badgeNoWindow))
                                    .font(.system(size: 12.5, weight: .medium))
                                    .foregroundStyle(fontColor.opacity(0.65))
                            } else if let host = item.browserTab?.host, !host.isEmpty {
                                Text(host)
                                    .font(.system(size: 12.5, weight: .medium))
                                    .foregroundStyle(fontColor.opacity(0.75))
                            }
                        }
                    }
                }
                .id(model.id)
                .transition(heroTransition)
            }
            .frame(width: width, height: height)
            .clipped()
            .animation(animPolicy.motion ? .timingCurve(0.20, 0.90, 0.30, 1.0, duration: 0.20) : (animPolicy.fades ? .easeOut(duration: 0.16) : nil), value: model.id)
            .contentShape(stageShape)
            .onTapGesture { onActivateIndex(index) }
            .onDrop(of: [.fileURL], isTargeted: dropBinding(for: item)) { providers in
                handleFileDrop(providers: providers, onto: item)
            }

            // Info bar underneath hero
            HStack(spacing: 10) {
                appIconWithDockBadge(model.appIcon, badge: appearance.showDockBadges ? item.dockBadge : nil, size: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.formattedTitle(mode: .windowTitle))
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(fontColor)
                        .lineLimit(1)
                        .truncationMode(truncationMode)
                    HStack(spacing: 6) {
                        Text(item.browserTab?.host ?? item.appName)
                            .font(.system(size: 12))
                            .foregroundStyle(fontColor.opacity(0.65))
                            .lineLimit(1)
                        statusSymbolRow(for: item, fontHeight: 12)
                    }
                }
                Spacer(minLength: 8)
                if items.count > 1 {
                    Text("\(index + 1) / \(items.count)")
                        .font(.system(size: 12, weight: .medium).monospacedDigit())
                        .foregroundStyle(fontColor.opacity(0.55))
                }
            }
            .frame(width: width, height: 42)
        }
    }

    // MARK: - Layout 4: App Icons

    private var appIconMetrics: (iconSize: CGFloat, fontSize: CGFloat, inset: CGFloat) {
        switch resolvedSize {
        case .small: return (68, 13, 5)
        case .medium: return (104, 14, 5)
        case .large, .auto: return (136, 15.5, 6)
        }
    }

    private var appIconsRowGrid: some View {
        let m = appIconMetrics
        let tileW = m.iconSize + m.inset * 2
        let maxPerRow = max(1, Int((viewportMaxWidth + 2) / (tileW + 2)))
        let rows: [[(Int, CmdTabOverlayItemModel)]] = stride(from: 0, to: items.count, by: maxPerRow).map { start in
            let end = min(start + maxPerRow, items.count)
            return (start..<end).map { ($0, items[$0]) }
        }
        let activeLabelIndex = hoveredID.flatMap { hid in items.firstIndex(where: { $0.id == hid }) } ?? selectedIndex

        return VStack(spacing: m.fontSize + 14) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 2) {
                    ForEach(row, id: \.1.id) { idx, model in
                        let isSelected = (idx == selectedIndex)
                        let isHovered = (hoveredID == model.id)
                        let isDropTarget = (dropTargetedID == model.id)
                        let showLabel = (idx == activeLabelIndex)
                        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)

                        ZStack(alignment: .bottom) {
                            appIconWithDockBadge(model.appIcon, badge: appearance.showDockBadges ? model.item.dockBadge : nil, size: m.iconSize)
                                .shadow(color: Color.black.opacity(0.25), radius: 3, x: 0, y: 1.5)
                                .padding(m.inset)
                                .background(
                                    shape.fill(isSelected ? accentColor.opacity(0.20) : (isHovered || isDropTarget ? fontColor.opacity(0.10) : .clear))
                                )
                                .overlay(
                                    shape.strokeBorder(isSelected || isDropTarget ? accentColor : .clear, lineWidth: isSelected ? 2.5 : 1.5)
                                )
                                .overlay(alignment: .bottom) {
                                    if model.item.isWindowlessApp {
                                        windowlessPill(large: resolvedSize == .large)
                                            .offset(y: 6)
                                    }
                                }
                                .animation(animPolicy.fades ? .easeOut(duration: 0.14) : nil, value: isSelected)

                            if showLabel {
                                highlightedTitleText(
                                    model.item.formattedTitle(mode: appearance.titleDisplay),
                                    fontSize: m.fontSize
                                )
                                .lineLimit(1)
                                .truncationMode(truncationMode)
                                .frame(maxWidth: min(tileW * 2.0, viewportMaxWidth))
                                .fixedSize(horizontal: true, vertical: false)
                                .offset(y: m.fontSize + 10)
                            }
                        }
                        .frame(width: tileW, height: tileW)
                        .overlay {
                            MiddleClickBridge(
                                isEnabled: controls.middleClickToClose && !model.item.isWindowlessApp && !model.item.isBrowserTab,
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
                        .onTapGesture { onActivateIndex(idx) }
                        .onDrop(of: [.fileURL], isTargeted: dropBinding(for: model.item)) { providers in
                            handleFileDrop(providers: providers, onto: model.item)
                        }
                        .contextMenu { windowContextMenu(for: model.item, index: idx) }
                    }
                }
            }
        }
        .padding(.bottom, m.fontSize + 10)
    }

    // MARK: - Layout 5: Titles List

    private var titlesMetrics: (iconSize: CGFloat, fontSize: CGFloat, width: CGFloat) {
        switch resolvedSize {
        case .small: return (18, 13, 440)
        case .medium: return (24, 14, 540)
        case .large, .auto: return (28, 15.5, 620)
        }
    }

    private var titlesList: some View {
        let m = titlesMetrics
        let width = min(m.width, viewportMaxWidth)

        return ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: items.count > 10) {
                VStack(spacing: 2) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { idx, model in
                        compactSelectableRow(
                            model: model,
                            index: idx,
                            width: width,
                            rowHeight: max(30, m.iconSize + 14),
                            iconSize: m.iconSize,
                            fontSize: m.fontSize,
                            showSubtitle: false,
                            selectionID: "titlesSelectionPlate"
                        )
                        .id(model.id)
                    }
                }
                .animation(listSelectionAnimation, value: selectedIndex)
            }
            .frame(maxWidth: width, maxHeight: min(CGFloat(items.count) * (max(30, m.iconSize + 14) + 2), viewportMaxHeight))
            .onChange(of: selectedIndex) { newIdx in
                guard items.indices.contains(newIdx) else { return }
                proxy.scrollTo(items[newIdx].id, anchor: .center)
            }
        }
    }

    private func compactSelectableRow(
        model: CmdTabOverlayItemModel,
        index: Int,
        width: CGFloat,
        rowHeight: CGFloat,
        iconSize: CGFloat,
        fontSize: CGFloat,
        showSubtitle: Bool,
        selectionID: String
    ) -> some View {
        let item = model.item
        let isSelected = (index == selectedIndex)
        let isHovered = (hoveredID == item.id)
        let isDropTarget = (dropTargetedID == item.id)
        let isRemoving = removingIDs.contains(item.id)
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)

        return HStack(spacing: 8) {
            appIconWithDockBadge(model.appIcon, badge: appearance.showDockBadges ? item.dockBadge : nil, size: iconSize)

            VStack(alignment: .leading, spacing: 1) {
                highlightedTitleText(
                    showSubtitle ? item.formattedTitle(mode: .windowTitle) : item.formattedTitle(mode: appearance.titleDisplay),
                    fontSize: fontSize
                )
                .lineLimit(1)
                .truncationMode(truncationMode)
                if showSubtitle {
                    Text(item.browserTab?.host ?? item.appName)
                        .font(.system(size: max(10.5, fontSize - 2.5)))
                        .foregroundStyle(fontColor.opacity(0.58))
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }

            Spacer(minLength: 6)

            statusSymbolRow(for: item, fontHeight: fontSize)

            if index < 9 {
                Text("\(index + 1)")
                    .font(.system(size: 10.5, weight: .semibold).monospacedDigit())
                    .foregroundStyle(fontColor.opacity(isSelected ? 0.85 : 0.45))
                    .frame(width: 18, height: 18)
                    .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(fontColor.opacity(0.08)))
            }
        }
        .padding(.horizontal, 10)
        .frame(width: width, height: rowHeight)
        .background {
            if isSelected {
                shape
                    .fill(accentColor.opacity(0.20))
                    .overlay(shape.strokeBorder(accentColor.opacity(0.90), lineWidth: 2))
                    .matchedGeometryEffect(id: selectionID, in: selectionNS)
            } else if isHovered || isDropTarget {
                shape
                    .fill(fontColor.opacity(isDropTarget ? 0.14 : 0.08))
                    .overlay(shape.strokeBorder(isDropTarget ? accentColor : .clear, lineWidth: 1.5))
            }
        }
        .opacity(isRemoving ? 0.0 : 1.0)
        .scaleEffect(isRemoving && animPolicy.motion ? 0.92 : 1.0)
        .animation(animPolicy.fades ? .easeIn(duration: 0.16) : nil, value: isRemoving)
        .overlay {
            MiddleClickBridge(
                isEnabled: controls.middleClickToClose && !item.isWindowlessApp && !item.isBrowserTab,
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
        .onTapGesture { onActivateIndex(index) }
        .onDrop(of: [.fileURL], isTargeted: dropBinding(for: item)) { providers in
            handleFileDrop(providers: providers, onto: item)
        }
        .contextMenu { windowContextMenu(for: item, index: index) }
    }

    // MARK: - Helpers: Status Icons, Dock Badges, Drop, Ambient Color

    @ViewBuilder
    private func statusSymbolRow(for item: CmdTabWindowItem, fontHeight: CGFloat) -> some View {
        let symSize = round(fontHeight * 0.85)
        if appearance.showStatusIcons || appearance.showSpaceBadges || item.isBrowserTab {
            HStack(spacing: 3) {
                if item.isBrowserTab {
                    Image(systemName: "globe")
                        .font(.system(size: symSize))
                        .foregroundStyle(fontColor.opacity(0.75))
                        .accessibilityLabel(CmdTabStrings.text(.tabBadgeLabel))
                }
                if appearance.showStatusIcons {
                    if item.isMinimized {
                        Image(systemName: "minus.circle")
                            .font(.system(size: symSize))
                            .foregroundStyle(fontColor.opacity(0.78))
                    }
                    if item.isFullscreen {
                        Image(systemName: "plus.circle")
                            .font(.system(size: symSize))
                            .foregroundStyle(fontColor.opacity(0.78))
                    }
                    if item.isHidden {
                        Image(systemName: "circle.slash")
                            .font(.system(size: symSize))
                            .foregroundStyle(fontColor.opacity(0.78))
                    }
                }
                if appearance.showSpaceBadges, let space = item.spaceNumber {
                    let sym = (0...19).contains(space) ? "\(space).circle" : "star.circle"
                    Image(systemName: sym)
                        .font(.system(size: symSize))
                        .foregroundStyle(fontColor.opacity(0.78))
                }
            }
        }
    }

    private func appIconWithDockBadge(_ image: NSImage?, badge: String?, size: CGFloat) -> some View {
        ZStack(alignment: .topTrailing) {
            appIconView(image, size: size)
            if let badge, !badge.isEmpty {
                let small = size < 44
                Text(badge)
                    .font(.system(size: small ? 8.5 : 11, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, small ? 4 : 6)
                    .frame(minWidth: small ? 13 : 18, minHeight: small ? 13 : 18)
                    .background(Capsule().fill(Color.red))
                    .offset(x: small ? 4 : 6, y: small ? -3 : -4)
            }
        }
        .frame(width: size, height: size)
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

    private func dropBinding(for item: CmdTabWindowItem) -> Binding<Bool> {
        Binding(
            get: { dropTargetedID == item.id },
            set: { targeted in
                guard onDropFiles != nil, !item.isBrowserTab else { return }
                if targeted {
                    dropTargetedID = item.id
                } else if dropTargetedID == item.id {
                    dropTargetedID = nil
                }
            }
        )
    }

    private func handleFileDrop(providers: [NSItemProvider], onto item: CmdTabWindowItem) -> Bool {
        guard let onDropFiles, !item.isBrowserTab, !providers.isEmpty else { return false }
        let group = DispatchGroup()
        let collected = OSAllocatedUnfairLock<[URL]>(initialState: [])
        for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            group.enter()
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { data, _ in
                defer { group.leave() }
                if let url = data as? URL, url.isFileURL {
                    collected.withLock { $0.append(url) }
                } else if let rawData = data as? Data,
                          let str = String(data: rawData, encoding: .utf8),
                          let url = URL(string: str), url.isFileURL {
                    collected.withLock { $0.append(url) }
                }
            }
        }
        group.notify(queue: .main) {
            let urls = collected.withLock { $0 }
            if !urls.isEmpty {
                onDropFiles(urls, item)
            }
        }
        return true
    }

    private static func averageColor(from image: CGImage) -> Color? {
        var pixel = [UInt8](repeating: 0, count: 4)
        guard let cs = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(
                  data: &pixel,
                  width: 1,
                  height: 1,
                  bitsPerComponent: 8,
                  bytesPerRow: 4,
                  space: cs,
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else { return nil }
        ctx.interpolationQuality = .medium
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        let alpha = Double(pixel[3]) / 255.0
        guard alpha > 0.05 else { return nil }
        return Color(
            red: min(1, Double(pixel[0]) / 255.0 / alpha),
            green: min(1, Double(pixel[1]) / 255.0 / alpha),
            blue: min(1, Double(pixel[2]) / 255.0 / alpha)
        )
    }

    @ViewBuilder
    private func windowContextMenu(for item: CmdTabWindowItem, index: Int) -> some View {
        Button(CmdTabStrings.text(.ctxFocus)) {
            onContextMenuOpenChanged(false)
            onActivateIndex(index)
        }
        if !item.isWindowlessApp && !item.isBrowserTab {
            Button(CmdTabStrings.text(item.isMinimized ? .ctxRestore : .ctxMinimize)) {
                onContextMenuOpenChanged(false)
                onMinimizeItem(item)
            }
            Button(CmdTabStrings.text(item.isFullscreen ? .ctxExitFullscreen : .ctxFullscreen)) {
                onContextMenuOpenChanged(false)
                onToggleFullscreenItem(item)
            }
        }
        if !item.isBrowserTab {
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

// MARK: - 4 Hover-Only Traffic Light Buttons (16pt, 8pt gap, NO dark scrim)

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

// MARK: - Pure Frosted Vibrancy Backdrop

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
