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

/// Studio v2.0 floating Cmd+Tab HUD supporting Thumbnails, App Icons, Titles, Auto-Compact List,
/// `0.92` glass backing, traffic-light contrast scrim, middle-click close, and native context menu.
struct CmdTabOverlayView: View {
    let items: [CmdTabOverlayItemModel]
    let selectedIndex: Int
    let isSearching: Bool
    @Binding var searchQuery: String
    let appearance: CmdTabAppearanceConfig
    let controls: CmdTabControlsConfig
    let themeConfig: ThemeConfig
    let hasScreenRecording: Bool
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var hoveredID: String?

    private var effectiveScheme: ColorScheme {
        switch appearance.theme {
        case .system: return themeConfig.preferredColorScheme ?? systemScheme
        case .light: return .light
        case .dark: return .dark
        }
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

    private var cardWidth: CGFloat {
        switch effectiveStyle {
        case .thumbnails:
            switch appearance.size {
            case .small: return 164
            case .medium: return 208
            case .large: return 256
            case .auto: return items.count <= 4 ? 236 : (items.count <= 8 ? 196 : 168)
            }
        case .appIcons:
            switch appearance.size {
            case .small: return 78
            case .medium: return 94
            case .large: return 114
            case .auto: return 94
            }
        case .titles:
            switch appearance.size {
            case .small: return 380
            case .medium: return 460
            case .large: return 540
            case .auto: return 460
            }
        }
    }

    private var columnsCount: Int {
        switch effectiveStyle {
        case .titles:
            return 1
        case .appIcons:
            return min(max(1, items.count), 8)
        case .thumbnails:
            switch appearance.size {
            case .small: return min(max(1, items.count), 6)
            case .medium: return min(max(1, items.count), 5)
            case .large: return min(max(1, items.count), 4)
            case .auto: return min(max(1, items.count), 5)
            }
        }
    }

    var body: some View {
        let isLight = (effectiveScheme == .light)
        let bgColor = reduceTransparency
            ? tokens.surfaceCard
            : (isLight ? Color.white.opacity(0.92) : Color(red: 0x1B / 255.0, green: 0x1D / 255.0, blue: 0x24 / 255.0).opacity(0.92))

        VStack(alignment: .leading, spacing: 12) {
            if isSearching {
                searchBar
            }

            if items.isEmpty {
                emptyState
            } else {
                switch effectiveStyle {
                case .thumbnails:
                    thumbnailsGrid
                case .appIcons:
                    appIconsGrid
                case .titles:
                    titlesList
                }
            }

            if controls.showSearchHint {
                footerHints
            }
        }
        .padding(16)
        .background(
            ZStack {
                if !reduceTransparency {
                    CmdTabBlurBackdrop(material: isLight ? .hudWindow : .popover)
                }
                RoundedRectangle(cornerRadius: SideClickTokens.Radius.xl, style: .continuous)
                    .fill(bgColor)
            }
            .clipShape(RoundedRectangle(cornerRadius: SideClickTokens.Radius.xl, style: .continuous))
        )
        .overlay {
            RoundedRectangle(cornerRadius: SideClickTokens.Radius.xl, style: .continuous)
                .stroke(isLight ? Color.black.opacity(0.10) : Color.white.opacity(0.14), lineWidth: 1)
        }
        .shadow(color: Color.black.opacity(isLight ? 0.18 : 0.45), radius: 28, x: 0, y: 12)
        .padding(12)
        .environment(\.colorScheme, effectiveScheme)
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(tokens.accentText)

            TextField(CmdTabStrings.text(.searchPlaceholder), text: $searchQuery)
                .textFieldStyle(.plain)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(tokens.textPrimary)

            if !searchQuery.isEmpty {
                Button(action: onClearSearch) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(tokens.textSecondary)
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(CmdTabStrings.text(.hintSearch))
            }

            Text("\(items.count)")
                .font(.system(size: 11, weight: .semibold).monospacedDigit())
                .foregroundStyle(tokens.textSecondary)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(Capsule().fill(tokens.surfaceControl))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous)
                .fill(tokens.surfaceControl)
        )
        .overlay {
            RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous)
                .stroke(tokens.accentBorder, lineWidth: 1)
        }
    }

    private var emptyState: some View {
        HStack(spacing: 10) {
            Image(systemName: isSearching ? "magnifyingglass" : "macwindow")
                .font(.system(size: 16))
                .foregroundStyle(tokens.textSecondary)
            Text(isSearching ? CmdTabStrings.text(.noSearchResults) : CmdTabStrings.text(.noWindowsFound))
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(tokens.textSecondary)
        }
        .frame(minWidth: 320, minHeight: 72)
        .frame(maxWidth: .infinity)
    }

    private var thumbnailsGrid: some View {
        let cols = Array(repeating: GridItem(.fixed(cardWidth), spacing: 12), count: columnsCount)
        return LazyVGrid(columns: cols, spacing: 12) {
            ForEach(Array(items.enumerated()), id: \.element.id) { idx, model in
                thumbnailCard(model: model, index: idx, isSelected: idx == selectedIndex)
            }
        }
    }

    private func thumbnailCard(model: CmdTabOverlayItemModel, index: Int, isSelected: Bool) -> some View {
        let item = model.item
        let isHovered = (hoveredID == item.id)
        let previewHeight = (cardWidth - 12) * 0.62

        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                iconView(model.appIcon, size: 18)

                Text(item.formattedTitle(mode: appearance.titleDisplay))
                    .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(tokens.textPrimary)
                    .lineLimit(1)
                    .truncationMode(truncationMode)

                Spacer(minLength: 2)

                if appearance.showSpaceBadges, let space = item.spaceNumber {
                    Text("S\(space)")
                        .font(.system(size: 9.5, weight: .semibold).monospacedDigit())
                        .foregroundStyle(tokens.textSecondary)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(RoundedRectangle(cornerRadius: 4).fill(tokens.surfaceControl))
                }
            }

            ZStack {
                RoundedRectangle(cornerRadius: SideClickTokens.Radius.xs, style: .continuous)
                    .fill(tokens.surfaceControl)

                if let cgImage = model.thumbnail, hasScreenRecording {
                    Image(decorative: cgImage, scale: 1.0)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: cardWidth - 12, height: previewHeight)
                        .clipShape(RoundedRectangle(cornerRadius: SideClickTokens.Radius.xs, style: .continuous))
                } else {
                    iconView(model.appIcon, size: min(52, previewHeight * 0.52))
                        .opacity(item.isMinimized || item.isHidden ? 0.62 : 0.94)
                }

                if appearance.showStatusIcons {
                    VStack {
                        Spacer()
                        HStack {
                            statusBadges(for: item)
                            Spacer()
                        }
                    }
                    .padding(6)
                }

                if appearance.showTrafficLightsOnHover && (isHovered || isSelected) && !item.isWindowlessApp {
                    VStack {
                        HStack {
                            trafficLightCluster(for: item)
                            Spacer()
                        }
                        Spacer()
                    }
                    .padding(6)
                }
            }
            .frame(width: cardWidth - 12, height: previewHeight)
            .clipShape(RoundedRectangle(cornerRadius: SideClickTokens.Radius.xs, style: .continuous))
        }
        .padding(6)
        .background(
            RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous)
                .fill(isSelected ? tokens.accentSoft : (isHovered ? tokens.surfaceControl.opacity(0.6) : Color.clear))
        )
        .overlay {
            RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous)
                .stroke(isSelected ? tokens.accent : tokens.borderSubtle.opacity(0.7), lineWidth: isSelected ? 2 : 1)
        }
        .overlay {
            MiddleClickBridge(
                isEnabled: controls.middleClickToClose && !item.isWindowlessApp,
                onMiddleClick: { onCloseItem(item) },
                onRightClickState: onContextMenuOpenChanged
            )
        }
        .contentShape(RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous))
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
        .animation(SideClickTokens.Motion.resolve(SideClickTokens.Motion.snappy, reduceMotion: reduceMotion), value: isSelected)
    }

    private var appIconsGrid: some View {
        let cols = Array(repeating: GridItem(.fixed(cardWidth), spacing: 10), count: columnsCount)
        return VStack(spacing: 10) {
            LazyVGrid(columns: cols, spacing: 10) {
                ForEach(Array(items.enumerated()), id: \.element.id) { idx, model in
                    let isSelected = (idx == selectedIndex)
                    VStack(spacing: 4) {
                        ZStack(alignment: .bottomTrailing) {
                            iconView(model.appIcon, size: cardWidth - 28)
                                .opacity(model.item.isMinimized || model.item.isHidden ? 0.65 : 1.0)
                            if appearance.showStatusIcons && (model.item.isMinimized || model.item.isHidden || model.item.isFullscreen) {
                                Circle()
                                    .fill(tokens.accent)
                                    .frame(width: 10, height: 10)
                                    .overlay(Circle().stroke(tokens.surfaceCard, lineWidth: 1.5))
                            }
                        }
                        Text(model.item.appName)
                            .font(.system(size: 10.5, weight: isSelected ? .semibold : .regular))
                            .foregroundStyle(isSelected ? tokens.textPrimary : tokens.textSecondary)
                            .lineLimit(1)
                            .truncationMode(truncationMode)
                    }
                    .padding(8)
                    .frame(width: cardWidth)
                    .background(
                        RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous)
                            .fill(isSelected ? tokens.accentSoft : Color.clear)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous)
                            .stroke(isSelected ? tokens.accent : Color.clear, lineWidth: 2)
                    }
                    .overlay {
                        MiddleClickBridge(
                            isEnabled: controls.middleClickToClose && !model.item.isWindowlessApp,
                            onMiddleClick: { onCloseItem(model.item) },
                            onRightClickState: onContextMenuOpenChanged
                        )
                    }
                    .contentShape(RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous))
                    .onHover { hovering in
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

            if items.indices.contains(selectedIndex) {
                Text(items[selectedIndex].item.formattedTitle(mode: appearance.titleDisplay))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(tokens.textPrimary)
                    .lineLimit(1)
                    .truncationMode(truncationMode)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
        }
    }

    private var titlesList: some View {
        VStack(spacing: 4) {
            ForEach(Array(items.enumerated()), id: \.element.id) { idx, model in
                let item = model.item
                let isSelected = (idx == selectedIndex)
                let isHovered = (hoveredID == item.id)

                HStack(spacing: 10) {
                    iconView(model.appIcon, size: 22)

                    Text(item.formattedTitle(mode: appearance.titleDisplay))
                        .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(tokens.textPrimary)
                        .lineLimit(1)
                        .truncationMode(truncationMode)

                    Spacer(minLength: 8)

                    if appearance.showStatusIcons {
                        statusBadges(for: item)
                    }

                    if appearance.showSpaceBadges, let space = item.spaceNumber {
                        Text("S\(space)")
                            .font(.system(size: 10, weight: .semibold).monospacedDigit())
                            .foregroundStyle(tokens.textSecondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(RoundedRectangle(cornerRadius: 5).fill(tokens.surfaceControl))
                    }

                    if (isHovered || isSelected) && !item.isWindowlessApp {
                        Button {
                            onCloseItem(item)
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(tokens.textSecondary)
                                .frame(width: 24, height: 24)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(CmdTabStrings.text(.hintClose))
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .frame(width: cardWidth)
                .background(
                    RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous)
                        .fill(isSelected ? tokens.accentSoft : (isHovered ? tokens.surfaceControl : Color.clear))
                )
                .overlay {
                    RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous)
                        .stroke(isSelected ? tokens.accent : Color.clear, lineWidth: 1.5)
                }
                .overlay {
                    MiddleClickBridge(
                        isEnabled: controls.middleClickToClose && !item.isWindowlessApp,
                        onMiddleClick: { onCloseItem(item) },
                        onRightClickState: onContextMenuOpenChanged
                    )
                }
                .contentShape(RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous))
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

    private func trafficLightCluster(for item: CmdTabWindowItem) -> some View {
        HStack(spacing: 2) {
            trafficLightButton(color: Color(red: 1.0, green: 0.37, blue: 0.34), symbol: "xmark", label: CmdTabStrings.text(.hintClose)) {
                onCloseItem(item)
            }
            trafficLightButton(color: Color(red: 1.0, green: 0.74, blue: 0.18), symbol: "minus", label: CmdTabStrings.text(.hintMinimize)) {
                onMinimizeItem(item)
            }
            trafficLightButton(color: Color(red: 0.16, green: 0.78, blue: 0.25), symbol: "arrow.up.left.and.arrow.down.right", label: CmdTabStrings.text(.ctxFullscreen)) {
                onToggleFullscreenItem(item)
            }
        }
        .padding(.horizontal, 3)
        .background(Capsule().fill(Color.black.opacity(0.32)))
    }

    private func statusBadges(for item: CmdTabWindowItem) -> some View {
        HStack(spacing: 4) {
            if item.isMinimized {
                miniBadge(CmdTabStrings.text(.badgeMinimized))
            }
            if item.isHidden {
                miniBadge(CmdTabStrings.text(.badgeHidden))
            }
            if item.isFullscreen {
                miniBadge(CmdTabStrings.text(.badgeFullscreen))
            }
            if item.isWindowlessApp {
                miniBadge(CmdTabStrings.text(.badgeNoWindow))
            }
        }
    }

    private func miniBadge(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 9.5, weight: .semibold))
            .foregroundStyle(tokens.textPrimary)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(Capsule().fill(tokens.surfaceCard.opacity(0.95)))
    }

    private func trafficLightButton(color: Color, symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(color)
                    .frame(width: 14, height: 14)
                Image(systemName: symbol)
                    .font(.system(size: 7.5, weight: .bold))
                    .foregroundStyle(Color.black.opacity(0.80))
            }
            .frame(width: 24, height: 24)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var footerHints: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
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
            HStack(spacing: 8) {
                hintChip("↩", CmdTabStrings.text(.hintFocus))
                hintChip("S", CmdTabStrings.text(.hintSearch))
                if controls.actionKeysEnabled {
                    hintChip("W", CmdTabStrings.text(.hintClose))
                    hintChip("Q", CmdTabStrings.text(.hintQuit))
                }
                Spacer(minLength: 4)
                hintChip("⎋", CmdTabStrings.text(.cancelButton))
            }
        }
        .padding(.top, 2)
    }

    private func hintChip(_ key: String, _ label: String) -> some View {
        HStack(spacing: 4) {
            Text(key)
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .foregroundStyle(tokens.textPrimary)
                .padding(.horizontal, 4)
                .padding(.vertical, 1)
                .background(RoundedRectangle(cornerRadius: 4).fill(tokens.surfaceControl))
            Text(label)
                .font(.system(size: 10))
                .foregroundStyle(tokens.textSecondary)
                .lineLimit(1)
        }
    }

    @ViewBuilder
    private func iconView(_ image: NSImage?, size: CGFloat) -> some View {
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
                .foregroundStyle(tokens.textSecondary)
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

/// Transparent hit-test bridge catching middle-click (`otherMouseDown` button 2) without blocking left/right clicks.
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

private struct CmdTabBlurBackdrop: NSViewRepresentable {
    let material: NSVisualEffectView.Material

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
    }
}
