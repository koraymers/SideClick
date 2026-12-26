import AppKit
import SideClickCore
import SwiftUI

// MARK: - Shared Floating Glass Shell (0.92 backing tint, Reduce Transparency safe, WCAG AA)

struct DockGlassShell<Content: View>: View {
    let themeConfig: ThemeConfig
    var padding: CGFloat = 10
    @ViewBuilder let content: () -> Content

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private var effectiveScheme: ColorScheme {
        themeConfig.preferredColorScheme ?? colorScheme
    }

    private var tokens: SideClickTokens {
        SideClickTokens.resolve(theme: themeConfig, colorScheme: effectiveScheme, contrast: contrast, reduceTransparency: reduceTransparency)
    }

    var body: some View {
        let isLight = (effectiveScheme == .light)
        let backingColor = reduceTransparency
            ? tokens.surfaceCard
            : (isLight
               ? Color.white.opacity(0.92)
               : Color(red: 0x1B / 255.0, green: 0x1D / 255.0, blue: 0x24 / 255.0).opacity(0.92))

        content()
            .padding(padding)
            .background(
                ZStack {
                    if !reduceTransparency {
                        DockBlurBackdrop(material: isLight ? .hudWindow : .popover)
                    }
                    RoundedRectangle(cornerRadius: SideClickTokens.Radius.xl, style: .continuous)
                        .fill(backingColor)
                }
                .clipShape(RoundedRectangle(cornerRadius: SideClickTokens.Radius.xl, style: .continuous))
            )
            .overlay {
                RoundedRectangle(cornerRadius: SideClickTokens.Radius.xl, style: .continuous)
                    .stroke(isLight ? Color.black.opacity(0.10) : Color.white.opacity(0.14), lineWidth: 1)
            }
            .shadow(color: Color.black.opacity(isLight ? 0.16 : 0.42), radius: 22, x: 0, y: 8)
            .padding(10)
            .environment(\.colorScheme, effectiveScheme)
    }
}

private struct DockBlurBackdrop: NSViewRepresentable {
    let material: NSVisualEffectView.Material

    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = material
        v.blendingMode = .behindWindow
        v.state = .active
        return v
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
    }
}

// MARK: - 1. Native Command+Tab Enhancement Strip View

struct CmdTabEnhancementStripView: View {
    let appName: String
    let items: [CmdTabOverlayItemModel]
    let themeConfig: ThemeConfig
    let hasScreenRecording: Bool
    let onActivate: (CmdTabWindowItem) -> Void
    let onClose: (CmdTabWindowItem) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    private var effectiveScheme: ColorScheme { themeConfig.preferredColorScheme ?? colorScheme }
    private var tokens: SideClickTokens {
        SideClickTokens.resolve(theme: themeConfig, colorScheme: effectiveScheme, contrast: contrast, reduceTransparency: reduceTransparency)
    }

    var body: some View {
        DockGlassShell(themeConfig: themeConfig, padding: 10) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text(appName)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(tokens.textPrimary)
                        .lineLimit(1)
                    Text("\(items.count)")
                        .font(.system(size: 10, weight: .semibold).monospacedDigit())
                        .foregroundStyle(tokens.textSecondary)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(tokens.surfaceControl))
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 4)

                HStack(spacing: 8) {
                    ForEach(Array(items.prefix(6))) { model in
                        let item = model.item
                        VStack(alignment: .leading, spacing: 4) {
                            ZStack(alignment: .topLeading) {
                                RoundedRectangle(cornerRadius: SideClickTokens.Radius.xs, style: .continuous)
                                    .fill(tokens.surfaceControl)
                                if let cg = model.thumbnail, hasScreenRecording {
                                    Image(decorative: cg, scale: 1.0)
                                        .resizable()
                                        .aspectRatio(contentMode: .fill)
                                        .frame(width: 148, height: 88)
                                        .clipShape(RoundedRectangle(cornerRadius: SideClickTokens.Radius.xs, style: .continuous))
                                } else if let icon = model.appIcon {
                                    Image(nsImage: icon)
                                        .resizable()
                                        .aspectRatio(contentMode: .fit)
                                        .frame(width: 34, height: 34)
                                        .frame(width: 148, height: 88)
                                }
                                if !item.isWindowlessApp {
                                    Button {
                                        onClose(item)
                                    } label: {
                                        Image(systemName: "xmark")
                                            .font(.system(size: 7.5, weight: .bold))
                                            .foregroundStyle(Color.white.opacity(0.95))
                                            .frame(width: 18, height: 18)
                                            .background(Circle().fill(Color.black.opacity(0.68)))
                                            .frame(width: 24, height: 24)
                                            .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .padding(4)
                                    .accessibilityLabel(DockPreviewStrings.text(.ctxCloseWindow))
                                }
                            }
                            .frame(width: 148, height: 88)

                            Text(item.title)
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(tokens.textPrimary)
                                .lineLimit(1)
                                .frame(width: 148, alignment: .leading)
                        }
                        .padding(6)
                        .background(
                            RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous)
                                .fill(tokens.surfaceControl.opacity(0.42))
                        )
                        .contentShape(RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous))
                        .onTapGesture {
                            onActivate(item)
                        }
                        .accessibilityAddTraits(.isButton)
                        .accessibilityAction { onActivate(item) }
                    }
                }
            }
        }
        .transaction { $0.disablesAnimations = true }
    }
}

// MARK: - 2. Dock Icon Hover Window Cards / Compact List View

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
    let onHoverItem: (CmdTabWindowItem?) -> Void
    let onContextMenuOpenChanged: (Bool) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var hoveredID: String?

    private var effectiveScheme: ColorScheme { themeConfig.preferredColorScheme ?? colorScheme }
    private var tokens: SideClickTokens {
        SideClickTokens.resolve(theme: themeConfig, colorScheme: effectiveScheme, contrast: contrast, reduceTransparency: reduceTransparency)
    }

    private var resolvedMode: DockPreviewDisplayMode {
        let base = DockPreviewGeometryEngine.resolvedDisplayMode(
            configMode: hoverConfig.displayMode,
            windowCount: items.count,
            threshold: hoverConfig.autoCompactThreshold
        )
        if !hasScreenRecording && hoverConfig.displayMode == .auto {
            return .compactList
        }
        return base
    }

    private var cardWidth: CGFloat {
        switch hoverConfig.cardSize {
        case .small: return 172
        case .medium: return 212
        case .large: return 256
        }
    }

    var body: some View {
        DockGlassShell(themeConfig: themeConfig, padding: 10) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 7) {
                    if let appIcon {
                        Image(nsImage: appIcon)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 18, height: 18)
                    }
                    Text(appName)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(tokens.textPrimary)
                        .lineLimit(1)
                    Spacer(minLength: 8)
                    Text("\(items.count)")
                        .font(.system(size: 10.5, weight: .semibold).monospacedDigit())
                        .foregroundStyle(tokens.textSecondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(tokens.surfaceControl))
                }
                .padding(.horizontal, 4)

                if items.isEmpty {
                    Text(DockPreviewStrings.text(.noWindowsForApp))
                        .font(.system(size: 12))
                        .foregroundStyle(tokens.textSecondary)
                        .padding(.vertical, 10)
                        .padding(.horizontal, 6)
                } else if resolvedMode == .compactList {
                    compactList
                } else {
                    windowCardsRow
                }
            }
        }
    }

    private var windowCardsRow: some View {
        let previewHeight = (cardWidth - 12) * 0.62
        return HStack(spacing: 8) {
            ForEach(Array(items.prefix(6))) { model in
                let item = model.item
                let isHovered = (hoveredID == item.id)

                VStack(alignment: .leading, spacing: 5) {
                    ZStack {
                        RoundedRectangle(cornerRadius: SideClickTokens.Radius.xs, style: .continuous)
                            .fill(tokens.surfaceControl)

                        if let cg = model.thumbnail, hasScreenRecording {
                            Image(decorative: cg, scale: 1.0)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                                .frame(width: cardWidth - 12, height: previewHeight)
                                .clipShape(RoundedRectangle(cornerRadius: SideClickTokens.Radius.xs, style: .continuous))
                        } else if let icon = model.appIcon {
                            Image(nsImage: icon)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(width: 40, height: 40)
                        }

                        if hoverConfig.showTrafficLights && isHovered && !item.isWindowlessApp {
                            VStack {
                                HStack {
                                    trafficLights(for: item)
                                    Spacer()
                                }
                                Spacer()
                            }
                            .padding(5)
                        }

                        if item.isMinimized || item.isHidden {
                            VStack {
                                Spacer()
                                HStack {
                                    Text(DockPreviewStrings.text(item.isMinimized ? .badgeMinimized : .badgeHidden))
                                        .font(.system(size: 9.5, weight: .semibold))
                                        .foregroundStyle(tokens.textPrimary)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Capsule().fill(tokens.surfaceCard.opacity(0.95)))
                                    Spacer()
                                }
                            }
                            .padding(5)
                        }
                    }
                    .frame(width: cardWidth - 12, height: previewHeight)

                    Text(item.title)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(tokens.textPrimary)
                        .lineLimit(1)
                        .frame(width: cardWidth - 12, alignment: .leading)
                }
                .padding(6)
                .background(
                    RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous)
                        .fill(isHovered ? tokens.accentSoft : tokens.surfaceControl.opacity(0.45))
                )
                .overlay {
                    RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous)
                        .stroke(isHovered ? tokens.accent : tokens.borderSubtle, lineWidth: isHovered ? 1.5 : 1)
                }
                .overlay {
                    MiddleClickBridge(
                        isEnabled: hoverConfig.middleClickToClose && !item.isWindowlessApp,
                        onMiddleClick: { onClose(item) },
                        onRightClickState: onContextMenuOpenChanged
                    )
                }
                .contentShape(RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous))
                .onHover { inside in
                    hoveredID = inside ? item.id : (hoveredID == item.id ? nil : hoveredID)
                    onHoverItem(inside ? item : nil)
                }
                .onTapGesture {
                    onFocus(item)
                }
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { onFocus(item) }
                .contextMenu {
                    contextMenu(for: item)
                }
            }
        }
    }

    private var compactList: some View {
        VStack(spacing: 3) {
            ForEach(Array(items.prefix(12))) { model in
                let item = model.item
                let isHovered = (hoveredID == item.id)

                HStack(spacing: 8) {
                    if let icon = model.appIcon {
                        Image(nsImage: icon)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 18, height: 18)
                    }
                    Text(item.title)
                        .font(.system(size: 12, weight: isHovered ? .semibold : .medium))
                        .foregroundStyle(tokens.textPrimary)
                        .lineLimit(1)
                    Spacer(minLength: 10)
                    if item.isMinimized {
                        Text(DockPreviewStrings.text(.badgeMinimized))
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(tokens.textSecondary)
                    }
                    if isHovered && !item.isWindowlessApp {
                        Button {
                            onClose(item)
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundStyle(tokens.textSecondary)
                                .frame(width: 24, height: 24)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(DockPreviewStrings.text(.ctxCloseWindow))
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .frame(minWidth: 260, maxWidth: 360)
                .background(
                    RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous)
                        .fill(isHovered ? tokens.accentSoft : Color.clear)
                )
                .overlay {
                    MiddleClickBridge(
                        isEnabled: hoverConfig.middleClickToClose && !item.isWindowlessApp,
                        onMiddleClick: { onClose(item) },
                        onRightClickState: onContextMenuOpenChanged
                    )
                }
                .contentShape(RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous))
                .onHover { inside in
                    hoveredID = inside ? item.id : (hoveredID == item.id ? nil : hoveredID)
                    onHoverItem(inside ? item : nil)
                }
                .onTapGesture {
                    onFocus(item)
                }
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { onFocus(item) }
                .contextMenu {
                    contextMenu(for: item)
                }
            }
        }
    }

    private func trafficLights(for item: CmdTabWindowItem) -> some View {
        HStack(spacing: 2) {
            dotButton(color: Color(red: 1.0, green: 0.37, blue: 0.34), symbol: "xmark", label: DockPreviewStrings.text(.ctxCloseWindow)) {
                onClose(item)
            }
            dotButton(color: Color(red: 1.0, green: 0.74, blue: 0.18), symbol: "minus", label: DockPreviewStrings.text(.ctxMinimize)) {
                onMinimize(item)
            }
            dotButton(color: Color(red: 0.16, green: 0.78, blue: 0.25), symbol: "arrow.up.left.and.arrow.down.right", label: DockPreviewStrings.text(.ctxFullscreen)) {
                onToggleFullscreen(item)
            }
        }
        .padding(.horizontal, 3)
        .background(Capsule().fill(Color.black.opacity(0.32)))
    }

    private func dotButton(color: Color, symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack {
                Circle().fill(color).frame(width: 14, height: 14)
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

    @ViewBuilder
    private func contextMenu(for item: CmdTabWindowItem) -> some View {
        Button(DockPreviewStrings.text(.ctxFocus)) {
            onContextMenuOpenChanged(false)
            onFocus(item)
        }
        if !item.isWindowlessApp {
            Button(DockPreviewStrings.text(item.isMinimized ? .ctxRestore : .ctxMinimize)) {
                onContextMenuOpenChanged(false)
                onMinimize(item)
            }
            Button(DockPreviewStrings.text(item.isFullscreen ? .ctxExitFullscreen : .ctxFullscreen)) {
                onContextMenuOpenChanged(false)
                onToggleFullscreen(item)
            }
        }
        Button(DockPreviewStrings.text(item.isHidden ? .ctxShowApp : .ctxHideApp)) {
            onContextMenuOpenChanged(false)
            onToggleHide(item)
        }
        Divider()
        if !item.isWindowlessApp {
            Button(DockPreviewStrings.text(.ctxCloseWindow)) {
                onContextMenuOpenChanged(false)
                onClose(item)
            }
        }
        Button(DockPreviewStrings.text(.ctxQuitApp)) {
            onContextMenuOpenChanged(false)
            onQuit(item)
        }
        if NSEvent.modifierFlags.contains(.option) {
            Button(DockPreviewStrings.text(.ctxForceQuitApp), role: .destructive) {
                onContextMenuOpenChanged(false)
                onForceQuit(item)
            }
        }
    }
}

// MARK: - 3. Folder Pop View

struct DockFolderPopoverView: View {
    let folderTitle: String
    let items: [DockFolderItem]
    @Binding var sortBy: DockFolderSortBy
    let themeConfig: ThemeConfig
    let onOpen: (URL) -> Void
    let onReveal: (URL) -> Void
    let onCopyPath: (URL) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    private var effectiveScheme: ColorScheme { themeConfig.preferredColorScheme ?? colorScheme }
    private var tokens: SideClickTokens {
        SideClickTokens.resolve(theme: themeConfig, colorScheme: effectiveScheme, contrast: contrast, reduceTransparency: reduceTransparency)
    }

    var body: some View {
        DockGlassShell(themeConfig: themeConfig, padding: 12) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "folder.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(tokens.accentText)
                    Text(folderTitle)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(tokens.textPrimary)
                        .lineLimit(1)
                    Spacer()
                }

                // Sort pills (overflow-safe across all 8 languages, >= 24pt height)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 4) {
                        ForEach(DockFolderSortBy.allCases) { opt in
                            let selected = (sortBy == opt)
                            Button {
                                sortBy = opt
                            } label: {
                                Text(opt.localizedTitle)
                                    .font(.system(size: 10.5, weight: selected ? .semibold : .medium))
                                    .foregroundStyle(selected ? tokens.onAccent : tokens.textSecondary)
                                    .lineLimit(1)
                                    .padding(.horizontal, 8)
                                    .frame(minHeight: 24)
                                    .background(Capsule().fill(selected ? tokens.accent : tokens.surfaceControl))
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(selected ? .isSelected : [])
                        }
                    }
                    Picker(DockPreviewStrings.text(.folderSortLabel), selection: $sortBy) {
                        ForEach(DockFolderSortBy.allCases) { opt in
                            Text(opt.localizedTitle).tag(opt)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                }

                if items.isEmpty {
                    Text(DockPreviewStrings.text(.folderEmpty))
                        .font(.system(size: 12))
                        .foregroundStyle(tokens.textSecondary)
                        .padding(.vertical, 12)
                } else {
                    ScrollView {
                        VStack(spacing: 2) {
                            ForEach(items) { item in
                                HStack(spacing: 8) {
                                    Image(nsImage: NSWorkspace.shared.icon(forFile: item.url.path))
                                        .resizable()
                                        .aspectRatio(contentMode: .fit)
                                        .frame(width: 18, height: 18)
                                    Text(item.name)
                                        .font(.system(size: 12))
                                        .foregroundStyle(tokens.textPrimary)
                                        .lineLimit(1)
                                    Spacer(minLength: 8)
                                    Text(item.isDirectory ? item.kind : ByteCountFormatter.string(fromByteCount: item.fileSize, countStyle: .file))
                                        .font(.system(size: 10.5).monospacedDigit())
                                        .foregroundStyle(tokens.textSecondary)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous).fill(tokens.surfaceControl.opacity(0.3)))
                                .contentShape(Rectangle())
                                .onTapGesture { onOpen(item.url) }
                                .accessibilityAddTraits(.isButton)
                                .accessibilityAction { onOpen(item.url) }
                                .contextMenu {
                                    Button(DockPreviewStrings.text(.folderOpen)) { onOpen(item.url) }
                                    Button(DockPreviewStrings.text(.folderReveal)) { onReveal(item.url) }
                                    Button(DockPreviewStrings.text(.folderCopyPath)) { onCopyPath(item.url) }
                                }
                            }
                        }
                    }
                    .frame(width: 300, height: min(CGFloat(max(items.count, 1)) * 30, 260))
                }
            }
        }
    }
}

// MARK: - 4. Media Controls & Opt-In Synced Lyrics Drawer View

struct DockMediaPopoverView: View {
    let track: DockMediaTrackState?
    let lyrics: [DockLyricLine]
    let isLoadingLyrics: Bool
    let allowOnlineLyrics: Bool
    let themeConfig: ThemeConfig
    let onPlayPause: () -> Void
    let onPrevious: () -> Void
    let onNext: () -> Void
    let onSeek: (Double) -> Void
    let onRequestLyrics: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var showLyricsDrawer: Bool = false

    private var effectiveScheme: ColorScheme { themeConfig.preferredColorScheme ?? colorScheme }
    private var tokens: SideClickTokens {
        SideClickTokens.resolve(theme: themeConfig, colorScheme: effectiveScheme, contrast: contrast, reduceTransparency: reduceTransparency)
    }

    var body: some View {
        DockGlassShell(themeConfig: themeConfig, padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous)
                            .fill(tokens.accentSoft)
                            .frame(width: 44, height: 44)
                        Image(systemName: "music.note")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(tokens.accentText)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(track?.title ?? DockPreviewStrings.text(.mediaNothingPlaying))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(tokens.textPrimary)
                            .lineLimit(1)
                        if let artist = track?.artist, !artist.isEmpty {
                            Text(artist)
                                .font(.system(size: 11.5))
                                .foregroundStyle(tokens.textSecondary)
                                .lineLimit(1)
                        }
                    }

                    Spacer(minLength: 6)

                    Button {
                        let anim = SideClickTokens.Motion.resolve(
                            showLyricsDrawer ? SideClickTokens.Motion.lyricsDrawerCollapse : SideClickTokens.Motion.lyricsDrawerExpand,
                            reduceMotion: reduceMotion
                        )
                        if let anim {
                            withAnimation(anim) { showLyricsDrawer.toggle() }
                        } else {
                            showLyricsDrawer.toggle()
                        }
                        if showLyricsDrawer && allowOnlineLyrics && lyrics.isEmpty {
                            onRequestLyrics()
                        }
                    } label: {
                        Text(DockPreviewStrings.text(.mediaLyricsButton))
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(showLyricsDrawer ? tokens.onAccent : tokens.textSecondary)
                            .padding(.horizontal, 10)
                            .frame(minHeight: 24)
                            .background(Capsule().fill(showLyricsDrawer ? tokens.accent : tokens.surfaceControl))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }

                if let track, track.durationSeconds > 1 {
                    Slider(
                        value: Binding(
                            get: { min(max(track.positionSeconds, 0), track.durationSeconds) },
                            set: { onSeek($0) }
                        ),
                        in: 0...track.durationSeconds
                    )
                    .tint(tokens.accent)
                }

                HStack(spacing: 18) {
                    Spacer()
                    Button(action: onPrevious) {
                        Image(systemName: "backward.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(tokens.textPrimary)
                            .frame(width: 28, height: 28)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(DockPreviewStrings.text(.mediaPrevious))

                    Button(action: onPlayPause) {
                        Image(systemName: track?.isPlaying == true ? "pause.circle.fill" : "play.circle.fill")
                            .font(.system(size: 28))
                            .foregroundStyle(tokens.accent)
                            .frame(width: 32, height: 32)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(DockPreviewStrings.text(.mediaPlayPause))

                    Button(action: onNext) {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(tokens.textPrimary)
                            .frame(width: 28, height: 28)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(DockPreviewStrings.text(.mediaNext))
                    Spacer()
                }

                if showLyricsDrawer {
                    SCHairlineDivider(tokens: tokens)
                    lyricsSection
                }
            }
            .frame(width: 288)
        }
    }

    @ViewBuilder
    private var lyricsSection: some View {
        if !allowOnlineLyrics {
            Text(DockPreviewStrings.text(.mediaLyricsOffNote))
                .font(.system(size: 11))
                .foregroundStyle(tokens.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        } else if isLoadingLyrics {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(DockPreviewStrings.text(.mediaLyricsLoading))
                    .font(.system(size: 11))
                    .foregroundStyle(tokens.textSecondary)
            }
        } else if lyrics.isEmpty {
            Text(DockPreviewStrings.text(.mediaLyricsNotFound))
                .font(.system(size: 11))
                .foregroundStyle(tokens.textSecondary)
        } else {
            let elapsed = track?.positionSeconds ?? 0
            let activeIdx = DockPreviewGeometryEngine.activeLineIndex(in: lyrics, at: elapsed)
            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(lyrics.enumerated()), id: \.element.id) { idx, line in
                        Text(line.text)
                            .font(.system(size: idx == activeIdx ? 12 : 11, weight: idx == activeIdx ? .semibold : .regular))
                            .foregroundStyle(idx == activeIdx ? tokens.textPrimary : tokens.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 120)
        }
    }
}

// MARK: - 5. Calendar Agenda Popover View

struct DockCalendarPopoverView: View {
    let authStatus: DockCalendarAuthStatus
    let events: [DockCalendarAgendaEvent]
    let themeConfig: ThemeConfig
    let onRequestAccess: () -> Void
    let onJoinMeeting: (URL) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    private var effectiveScheme: ColorScheme { themeConfig.preferredColorScheme ?? colorScheme }
    private var tokens: SideClickTokens {
        SideClickTokens.resolve(theme: themeConfig, colorScheme: effectiveScheme, contrast: contrast, reduceTransparency: reduceTransparency)
    }

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.timeStyle = .short
        f.dateStyle = .none
        return f
    }()

    var body: some View {
        DockGlassShell(themeConfig: themeConfig, padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "calendar")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(tokens.accentText)
                    Text(DockPreviewStrings.text(.calendarSectionTitle))
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(tokens.textPrimary)
                    Spacer()
                }

                if authStatus != .authorized {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(authStatus == .denied
                             ? DockPreviewStrings.text(.calendarAuthDenied)
                             : DockPreviewStrings.text(.calendarAuthNeeded))
                            .font(.system(size: 12))
                            .foregroundStyle(tokens.textSecondary)
                        if authStatus == .notDetermined {
                            Button(DockPreviewStrings.text(.calendarGrantButton), action: onRequestAccess)
                                .buttonStyle(SCPrimaryButtonStyle(tokens: tokens))
                        }
                    }
                    .padding(.vertical, 6)
                } else if events.isEmpty {
                    Text(DockPreviewStrings.text(.calendarNoEvents))
                        .font(.system(size: 12))
                        .foregroundStyle(tokens.textSecondary)
                        .padding(.vertical, 8)
                } else {
                    VStack(spacing: 6) {
                        ForEach(events) { ev in
                            HStack(alignment: .center, spacing: 8) {
                                Circle()
                                    .fill(tokens.accent)
                                    .frame(width: 7, height: 7)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(ev.title)
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundStyle(tokens.textPrimary)
                                        .lineLimit(1)
                                    Text(ev.isAllDay
                                         ? DockPreviewStrings.text(.calendarAllDayBadge)
                                         : "\(Self.timeFormatter.string(from: ev.startDate)) – \(Self.timeFormatter.string(from: ev.endDate))")
                                        .font(.system(size: 10.5).monospacedDigit())
                                        .foregroundStyle(tokens.textSecondary)
                                }
                                Spacer(minLength: 6)
                                if let url = ev.meetingURL {
                                    Button(DockPreviewStrings.text(.calendarJoinButton)) {
                                        onJoinMeeting(url)
                                    }
                                    .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
                                }
                            }
                        }
                    }
                }
            }
            .frame(width: 288)
        }
    }
}
