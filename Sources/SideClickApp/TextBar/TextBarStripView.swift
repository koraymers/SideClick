import AppKit
import SideClickCore
import SwiftUI

/// Pure SwiftUI Text Bar strip rendered identically in BOTH the live floating `NSPanel`
/// and the Studio Workspace `Widget Preview` (zero drift).
struct TextBarStripView: View {
    let layout: TextBarLayoutResult
    let config: TextBarConfig
    let studioTokens: SideClickTokens
    let reduceTransparency: Bool
    var isPreview: Bool = false
    var activeGroupID: UUID? = nil
    var isOverflowOpen: Bool = false
    var onTapSuggestion: ((TextBarSuggestionMatch) -> Void)? = nil
    var onTapAction: ((String) -> Void)? = nil
    var onHoverGroup: ((UUID?, CGRect) -> Void)? = nil
    var onTapGroup: ((UUID, CGRect) -> Void)? = nil
    var onTapOverflow: ((CGRect) -> Void)? = nil

    @State private var hoveredItemID: String?

    private var metrics: TextBarSizeMetrics {
        TextBarSizeMetrics.metrics(for: config.fontSize)
    }

    private var barTokens: TextBarThemeTokens {
        TextBarThemeTokens.resolve(
            barTheme: config.theme,
            studioTokens: studioTokens,
            glassLevel: config.glassTransparencyLevel,
            reduceTransparency: reduceTransparency,
            metrics: metrics
        )
    }

    var body: some View {
        let bt = barTokens
        let m = metrics

        HStack(spacing: m.itemSpacing) {
            if let suggestion = layout.leadingSuggestion {
                suggestionChip(suggestion, bt: bt, m: m)
                if layout.showDividerAfterSuggestion {
                    dividerView(style: .line, bt: bt, m: m)
                }
            }

            ForEach(layout.visibleItems) { item in
                switch item {
                case .suggestion(let match):
                    suggestionChip(match, bt: bt, m: m)
                case .action(let id, let title, let iconName):
                    actionButton(id: id, title: title, iconName: iconName, bt: bt, m: m)
                case .group(let id, let name, let iconName, _):
                    groupButton(id: id, name: name, iconName: iconName, bt: bt, m: m)
                case .divider(_, let style):
                    dividerView(style: style, bt: bt, m: m)
                }
            }

            if layout.hasOverflow {
                overflowButton(bt: bt, m: m)
            }

            if let countText = layout.countChipText {
                dividerView(style: .line, bt: bt, m: m)
                Text(countText)
                    .font(.system(size: max(10, m.fontSize - 1), weight: .medium, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(bt.foregroundSecondary)
                    .padding(.horizontal, 6)
                    .lineLimit(1)
                    .accessibilityLabel("Selection count \(countText)")
            }
        }
        .padding(.horizontal, 6)
        .frame(height: m.barHeight)
        .background {
            ZStack {
                if bt.usesBlur {
                    TextBarVisualEffectView(
                        material: bt.forcedColorScheme == .dark ? .hudWindow : .popover,
                        blendingMode: .behindWindow,
                        state: .active
                    )
                }
                if let scrim = bt.scrimColor {
                    scrim
                }
                bt.surfaceFill
            }
            .clipShape(RoundedRectangle(cornerRadius: bt.cornerRadius, style: .continuous))
        }
        .overlay {
            RoundedRectangle(cornerRadius: bt.cornerRadius, style: .continuous)
                .stroke(bt.outerBorderColor, lineWidth: 1)
                .overlay {
                    RoundedRectangle(cornerRadius: max(1, bt.cornerRadius - 1), style: .continuous)
                        .stroke(bt.innerRimColor, lineWidth: 1)
                        .padding(1)
                }
        }
        .shadow(
            color: Color.black.opacity(bt.shadowOpacity),
            radius: bt.shadowRadius,
            x: 0,
            y: bt.shadowY
        )
        .environment(\.colorScheme, bt.forcedColorScheme ?? (studioTokens.isDark ? .dark : .light))
    }

    private func suggestionChip(_ match: TextBarSuggestionMatch, bt: TextBarThemeTokens, m: TextBarSizeMetrics) -> some View {
        let itemID = "suggestion:\(match.kind.rawValue)"
        let isHovered = (hoveredItemID == itemID)

        return Button {
            onTapSuggestion?(match)
        } label: {
            HStack(spacing: 5) {
                if let hex = match.swatchHex, let color = Color.fromHex(hex) {
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(color)
                        .frame(width: 12, height: 12)
                        .overlay {
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .stroke(Color.white.opacity(0.45), lineWidth: 0.75)
                        }
                } else {
                    Image(systemName: match.kind.iconName)
                        .font(.system(size: m.iconSize - 0.5, weight: .semibold))
                        .foregroundStyle(bt.suggestionTint)
                }
                Text(match.displayText)
                    .font(.system(size: m.fontSize, weight: .semibold))
                    .foregroundStyle(bt.foregroundPrimary)
                    .lineLimit(1)
            }
            .padding(.horizontal, m.horizontalPadding)
            .frame(height: m.buttonHeight)
            .background(
                RoundedRectangle(cornerRadius: max(5, bt.cornerRadius - 4), style: .continuous)
                    .fill(isHovered ? bt.hoverFill : bt.selectedFill.opacity(0.65))
            )
            .contentShape(RoundedRectangle(cornerRadius: max(5, bt.cornerRadius - 4), style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            hoveredItemID = hovering ? itemID : (hoveredItemID == itemID ? nil : hoveredItemID)
        }
        .accessibilityLabel(match.displayText)
    }

    private func actionButton(id: String, title: String, iconName: String, bt: TextBarThemeTokens, m: TextBarSizeMetrics) -> some View {
        let itemID = "action:\(id)"
        let isHovered = (hoveredItemID == itemID)
        let style = resolvedStyle(for: id)
        let showIcon = (style == .iconWithLabel || style == .iconOnly)
        let showLabel = (style == .iconWithLabel || style == .labelOnly)
        let nativeHover = config.theme == .nativeMenu && isHovered

        return Button {
            onTapAction?(id)
        } label: {
            HStack(spacing: 4) {
                if showIcon {
                    Image(systemName: iconName)
                        .font(.system(size: m.iconSize, weight: .medium))
                        .foregroundStyle(nativeHover ? .white : bt.foregroundPrimary)
                }
                if showLabel {
                    Text(title)
                        .font(.system(size: m.fontSize, weight: .medium))
                        .foregroundStyle(nativeHover ? .white : bt.foregroundPrimary)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, style == .iconOnly ? 7 : m.horizontalPadding)
            .frame(minWidth: 24, minHeight: m.buttonHeight)
            .frame(height: m.buttonHeight)
            .background(
                RoundedRectangle(cornerRadius: max(5, bt.cornerRadius - 4), style: .continuous)
                    .fill(isHovered ? bt.hoverFill : Color.clear)
            )
            .contentShape(RoundedRectangle(cornerRadius: max(5, bt.cornerRadius - 4), style: .continuous))
        }
        .buttonStyle(.plain)
        .help(title)
        .onHover { hovering in
            hoveredItemID = hovering ? itemID : (hoveredItemID == itemID ? nil : hoveredItemID)
        }
        .accessibilityLabel(title)
    }

    private func groupButton(id: UUID, name: String, iconName: String, bt: TextBarThemeTokens, m: TextBarSizeMetrics) -> some View {
        let itemID = "group:\(id.uuidString)"
        let isHovered = (hoveredItemID == itemID)
        let isActive = (activeGroupID == id)
        let iconOnly = config.globalIconOnly
        let nativeHover = config.theme == .nativeMenu && (isHovered || isActive)

        return Button {
            onTapGroup?(id, .zero)
        } label: {
            HStack(spacing: 3) {
                Image(systemName: iconName)
                    .font(.system(size: m.iconSize, weight: .medium))
                    .foregroundStyle(nativeHover ? .white : bt.foregroundPrimary)
                if !iconOnly {
                    Text(name)
                        .font(.system(size: m.fontSize, weight: .medium))
                        .foregroundStyle(nativeHover ? .white : bt.foregroundPrimary)
                        .lineLimit(1)
                }
                Image(systemName: "chevron.down")
                    .font(.system(size: max(8, m.fontSize - 3), weight: .semibold))
                    .foregroundStyle(nativeHover ? .white.opacity(0.9) : bt.foregroundSecondary)
            }
            .padding(.horizontal, iconOnly ? 7 : m.horizontalPadding)
            .frame(minWidth: 24, minHeight: m.buttonHeight)
            .frame(height: m.buttonHeight)
            .background(
                RoundedRectangle(cornerRadius: max(5, bt.cornerRadius - 4), style: .continuous)
                    .fill(isActive ? bt.selectedFill : (isHovered ? bt.hoverFill : Color.clear))
            )
            .contentShape(RoundedRectangle(cornerRadius: max(5, bt.cornerRadius - 4), style: .continuous))
        }
        .buttonStyle(.plain)
        .help(name)
        .onHover { hovering in
            hoveredItemID = hovering ? itemID : (hoveredItemID == itemID ? nil : hoveredItemID)
            if hovering && config.openDropdownsOnHover && !isPreview {
                onHoverGroup?(id, .zero)
            }
        }
        .accessibilityLabel(name)
    }

    private func overflowButton(bt: TextBarThemeTokens, m: TextBarSizeMetrics) -> some View {
        let itemID = "overflow"
        let isHovered = (hoveredItemID == itemID)
        let nativeHover = config.theme == .nativeMenu && (isHovered || isOverflowOpen)

        return Button {
            onTapOverflow?(.zero)
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: m.iconSize, weight: .semibold))
                .foregroundStyle(nativeHover ? .white : bt.foregroundPrimary)
                .frame(width: 26, height: m.buttonHeight)
                .background(
                    RoundedRectangle(cornerRadius: max(5, bt.cornerRadius - 4), style: .continuous)
                        .fill(isOverflowOpen ? bt.selectedFill : (isHovered ? bt.hoverFill : Color.clear))
                )
                .contentShape(RoundedRectangle(cornerRadius: max(5, bt.cornerRadius - 4), style: .continuous))
        }
        .buttonStyle(.plain)
        .help(TextBarStrings.text(.moreLabel))
        .onHover { hovering in
            hoveredItemID = hovering ? itemID : (hoveredItemID == itemID ? nil : hoveredItemID)
        }
        .accessibilityLabel(TextBarStrings.text(.moreLabel))
    }

    private func dividerView(style: TextBarDividerStyle, bt: TextBarThemeTokens, m: TextBarSizeMetrics) -> some View {
        Group {
            if style == .gap {
                Color.clear.frame(width: 8, height: 1)
            } else {
                Rectangle()
                    .fill(bt.dividerColor)
                    .frame(width: 1, height: m.buttonHeight - 8)
                    .padding(.horizontal, 2)
            }
        }
        .accessibilityHidden(true)
    }

    private func resolvedStyle(for id: String) -> TextBarDisplayStyle {
        if config.globalIconOnly { return .iconOnly }
        return config.actionDisplayStyles[id] ?? .iconWithLabel
    }
}

/// Non-activating `.statusBar` floating `NSPanel` controller (single reused panel, `hasShadow = false`,
/// `8pt` SwiftUI inset, `dismissGeneration` guard, hover child submenu with aiming triangle grace).
@MainActor
final class TextBarPanelController {
    private weak var runtime: TextBarRuntime?
    private var panel: NSPanel?
    private var submenuPanel: NSPanel?
    private var dismissGeneration: UInt64 = 0
    private nonisolated(unsafe) var outsideClickMonitor: Any?
    private nonisolated(unsafe) var submenuCloseTask: Task<Void, Never>?

    deinit {
        submenuCloseTask?.cancel()
        if let outsideClickMonitor {
            NSEvent.removeMonitor(outsideClickMonitor)
        }
    }

    func attach(runtime: TextBarRuntime) {
        self.runtime = runtime
    }

    func show(near context: TextBarSelectionContext, config: TextBarConfig) {
        guard let runtime else { return }
        dismissGeneration &+= 1
        let panel = ensurePanel()
        let content = TextBarFloatingHostView(runtime: runtime) { [weak self] groupID in
            self?.openSubmenu(for: groupID, isOverflow: false)
        } onOpenOverflow: { [weak self] in
            self?.openSubmenu(for: nil, isOverflow: true)
        } onHoverChanged: { [weak self] hovering in
            if hovering {
                self?.cancelScheduledSubmenuClose()
            } else {
                self?.scheduleSubmenuClose()
            }
        }

        let hosting = TextBarClickThroughHostingView(rootView: content)
        panel.contentView = hosting
        hosting.layoutSubtreeIfNeeded()
        let fitting = hosting.fittingSize
        let size = NSSize(width: max(220, fitting.width), height: max(44, fitting.height))

        let origin = computeOrigin(for: size, context: context, config: config)
        let targetFrame = NSRect(origin: origin, size: size)
        panel.setFrame(targetFrame, display: true)

        if !panel.isVisible {
            panel.alphaValue = config.instantAppearance ? 1.0 : 0.0
            panel.orderFrontRegardless()
            if !config.instantAppearance && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                NSAnimationContext.runAnimationGroup { ctx in
                    ctx.duration = TextBarMotionTokens.enterDuration
                    ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.23, 1.0, 0.32, 1.0)
                    panel.animator().alphaValue = 1.0
                }
            } else {
                panel.alphaValue = 1.0
            }
        } else {
            // Cancel any in-flight fade-out animation immediately when re-showing.
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0
                panel.animator().alphaValue = 1.0
            }
            panel.alphaValue = 1.0
        }
        installOutsideClickMonitor()
    }

    func hide(animated: Bool) {
        closeSubmenu()
        removeOutsideClickMonitor()
        guard let panel, panel.isVisible else { return }
        dismissGeneration &+= 1
        let currentGen = dismissGeneration

        if animated && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = TextBarMotionTokens.exitDuration
                ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.23, 1.0, 0.32, 1.0)
                panel.animator().alphaValue = 0.0
            }, completionHandler: { [weak self] in
                Task { @MainActor [weak self] in
                    guard let self, self.dismissGeneration == currentGen else { return }
                    self.panel?.orderOut(nil)
                    self.panel?.contentView = nil
                }
            })
        } else {
            panel.orderOut(nil)
            panel.contentView = nil
        }
    }

    func openSubmenu(for groupID: UUID?, isOverflow: Bool) {
        guard let runtime, let parentPanel = panel, parentPanel.isVisible else { return }
        submenuCloseTask?.cancel()
        if let groupID {
            runtime.activeSubmenuGroupID = groupID
            runtime.isOverflowSubmenuOpen = false
        } else if isOverflow {
            runtime.activeSubmenuGroupID = nil
            runtime.isOverflowSubmenuOpen = true
        }

        let items: [(id: String, title: String, icon: String)]
        if let groupID, let group = runtime.liveTextBarConfig.groups.first(where: { $0.id == groupID }) {
            items = group.memberActionIDs
                .filter { !runtime.liveTextBarConfig.disabledActionIDs.contains($0) }
                .map { ($0, runtime.actionDisplayTitle(id: $0), runtime.actionIconName(id: $0)) }
        } else if isOverflow, let overflow = runtime.activeLayout?.overflowItems {
            var collected: [(String, String, String)] = []
            for entry in overflow {
                switch entry {
                case .action(let id, let title, let icon):
                    collected.append((id, title, icon))
                case .group(_, let name, let icon, let members):
                    for member in members {
                        collected.append((member, "\(name) · \(runtime.actionDisplayTitle(id: member))", icon))
                    }
                case .suggestion, .divider:
                    continue
                }
            }
            items = collected
        } else {
            closeSubmenu()
            return
        }

        guard !items.isEmpty else {
            closeSubmenu()
            return
        }

        let subPanel = ensureSubmenuPanel()
        let host = TextBarClickThroughHostingView(rootView: TextBarSubmenuHostView(runtime: runtime, items: items, onSelect: { [weak self] actionID in
            self?.closeSubmenu()
            runtime.runAction(id: actionID)
        }, onHoverChanged: { [weak self] hovering in
            if hovering {
                self?.cancelScheduledSubmenuClose()
            } else {
                self?.scheduleSubmenuClose()
            }
        }))
        subPanel.contentView = host
        host.layoutSubtreeIfNeeded()
        let size = NSSize(width: max(200, min(280, host.fittingSize.width)), height: min(360, host.fittingSize.height))

        let screen = screenForPoint(parentPanel.frame.origin) ?? NSScreen.main
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        var x = parentPanel.frame.midX - size.width / 2
        x = min(max(x, visible.minX + 8), visible.maxX - size.width - 8)
        let belowY = parentPanel.frame.minY - size.height + 12
        let aboveY = parentPanel.frame.maxY - 12
        let y = (belowY >= visible.minY + 8) ? belowY : min(aboveY, visible.maxY - size.height - 8)

        subPanel.setFrame(NSRect(x: x, y: y, width: size.width, height: size.height), display: true)
        subPanel.orderFrontRegardless()
    }

    func cancelScheduledSubmenuClose() {
        submenuCloseTask?.cancel()
        submenuCloseTask = nil
    }

    func scheduleSubmenuClose() {
        submenuCloseTask?.cancel()
        submenuCloseTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: TextBarMotionTokens.aimingGraceMilliseconds * 1_000_000)
            guard !Task.isCancelled, let self else { return }
            let loc = NSEvent.mouseLocation
            if let sp = self.submenuPanel, sp.isVisible, sp.frame.contains(loc) { return }
            if let p = self.panel, p.isVisible, p.frame.contains(loc) { return }
            if let p = self.panel, let sp = self.submenuPanel, sp.isVisible {
                let placement: TextBarAimingTriangle.Placement = (sp.frame.maxY <= p.frame.minY + 12) ? .below : .above
                let anchor = CGPoint(x: p.frame.midX, y: placement == .below ? p.frame.minY : p.frame.maxY)
                if TextBarAimingTriangle.contains(cursor: loc, anchorPointer: anchor, submenuFrame: sp.frame, placement: placement) {
                    return
                }
            }
            self.closeSubmenu()
        }
    }

    func closeSubmenu() {
        submenuCloseTask?.cancel()
        submenuCloseTask = nil
        submenuPanel?.orderOut(nil)
        submenuPanel?.contentView = nil
        runtime?.activeSubmenuGroupID = nil
        runtime?.isOverflowSubmenuOpen = false
    }

    private func ensurePanel() -> NSPanel {
        if let panel { return panel }
        let p = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 320, height: 48),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        p.level = .statusBar
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        p.ignoresMouseEvents = false
        p.hidesOnDeactivate = false
        self.panel = p
        return p
    }

    private func ensureSubmenuPanel() -> NSPanel {
        if let submenuPanel { return submenuPanel }
        let p = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 220, height: 180),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        p.level = .popUpMenu
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        p.ignoresMouseEvents = false
        p.hidesOnDeactivate = false
        self.submenuPanel = p
        return p
    }

    private func computeOrigin(for size: NSSize, context: TextBarSelectionContext, config: TextBarConfig) -> CGPoint {
        let anchorPoint = context.mouseLocation
        let screen = screenForPoint(anchorPoint) ?? NSScreen.main
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let rect = context.selectionRect ?? NSRect(x: anchorPoint.x, y: anchorPoint.y, width: 1, height: 16)

        var x = rect.midX - size.width / 2 + CGFloat(config.offsetX)
        x = min(max(x, visible.minX + 10), visible.maxX - size.width - 10)

        let aboveY = rect.maxY + 6 + CGFloat(config.offsetY)
        let belowY = rect.minY - size.height - 6 + CGFloat(config.offsetY)
        let y: CGFloat
        switch config.placement {
        case .above:
            y = min(aboveY, visible.maxY - size.height - 8)
        case .below:
            y = max(belowY, visible.minY + 8)
        case .auto:
            y = (aboveY + size.height <= visible.maxY - 8) ? aboveY : max(belowY, visible.minY + 8)
        }
        return CGPoint(x: x, y: y)
    }

    private func screenForPoint(_ point: CGPoint) -> NSScreen? {
        NSScreen.screens.first { $0.frame.contains(point) }
    }

    private func installOutsideClickMonitor() {
        removeOutsideClickMonitor()
        // Passive mouse-down only — zero keyDown monitoring
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let loc = NSEvent.mouseLocation
                if let p = self.panel, p.isVisible, p.frame.contains(loc) { return }
                if let sp = self.submenuPanel, sp.isVisible, sp.frame.contains(loc) { return }
                self.runtime?.dismissBar(animated: true)
            }
        }
    }

    private func removeOutsideClickMonitor() {
        if let monitor = outsideClickMonitor {
            NSEvent.removeMonitor(monitor)
            outsideClickMonitor = nil
        }
    }
}

private struct TextBarFloatingHostView: View {
    @ObservedObject var runtime: TextBarRuntime
    @ObservedObject private var displayObserver = AccessibilityDisplayObserver.shared
    @Environment(\.colorScheme) private var colorScheme
    let onOpenGroup: (UUID) -> Void
    let onOpenOverflow: () -> Void
    let onHoverChanged: (Bool) -> Void

    var body: some View {
        let studioTokens = SideClickTokens.resolve(theme: runtime.liveThemeConfig, colorScheme: colorScheme)
        if let layout = runtime.activeLayout {
            TextBarStripView(
                layout: layout,
                config: runtime.liveTextBarConfig,
                studioTokens: studioTokens,
                reduceTransparency: displayObserver.reduceTransparency,
                isPreview: false,
                activeGroupID: runtime.activeSubmenuGroupID,
                isOverflowOpen: runtime.isOverflowSubmenuOpen,
                onTapSuggestion: { match in
                    runtime.runAction(id: match.actionID, suggestionMatch: match)
                },
                onTapAction: { actionID in
                    runtime.runAction(id: actionID)
                },
                onHoverGroup: { groupID, _ in
                    if let groupID { onOpenGroup(groupID) }
                },
                onTapGroup: { groupID, _ in
                    onOpenGroup(groupID)
                },
                onTapOverflow: { _ in
                    onOpenOverflow()
                }
            )
            // Audited 8pt transparent inset so SwiftUI shadows are never clipped with `hasShadow = false`
            .padding(10)
            .onHover { hovering in
                onHoverChanged(hovering)
            }
        }
    }
}

private struct TextBarSubmenuHostView: View {
    @ObservedObject var runtime: TextBarRuntime
    @ObservedObject private var displayObserver = AccessibilityDisplayObserver.shared
    @Environment(\.colorScheme) private var colorScheme
    let items: [(id: String, title: String, icon: String)]
    let onSelect: (String) -> Void
    let onHoverChanged: (Bool) -> Void
    @State private var hoveredID: String?

    var body: some View {
        let studioTokens = SideClickTokens.resolve(theme: runtime.liveThemeConfig, colorScheme: colorScheme)
        let metrics = TextBarSizeMetrics.metrics(for: runtime.liveTextBarConfig.fontSize)
        let bt = TextBarThemeTokens.resolve(
            barTheme: runtime.liveTextBarConfig.theme,
            studioTokens: studioTokens,
            glassLevel: runtime.liveTextBarConfig.glassTransparencyLevel,
            reduceTransparency: displayObserver.reduceTransparency,
            metrics: metrics
        )

        let contentStack = VStack(alignment: .leading, spacing: 2) {
            ForEach(items, id: \.id) { item in
                let isHovered = (hoveredID == item.id)
                let nativeHover = runtime.liveTextBarConfig.theme == .nativeMenu && isHovered
                Button {
                    onSelect(item.id)
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: item.icon)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(nativeHover ? .white : bt.foregroundSecondary)
                            .frame(width: 18)
                        Text(item.title)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(nativeHover ? .white : bt.foregroundPrimary)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                    }
                    .padding(.horizontal, 10)
                    .frame(minHeight: 28)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(isHovered ? bt.hoverFill : Color.clear)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .buttonStyle(.plain)
                .onHover { hovering in
                    hoveredID = hovering ? item.id : (hoveredID == item.id ? nil : hoveredID)
                }
            }
        }
        .padding(6)

        Group {
            if items.count <= 10 {
                contentStack
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    contentStack
                }
            }
        }
        .background {
            ZStack {
                if bt.usesBlur {
                    TextBarVisualEffectView(
                        material: bt.forcedColorScheme == .dark ? .hudWindow : .popover,
                        blendingMode: .behindWindow,
                        state: .active
                    )
                }
                if let scrim = bt.scrimColor { scrim }
                bt.surfaceFill
            }
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(bt.outerBorderColor, lineWidth: 1)
        }
        .shadow(color: Color.black.opacity(bt.shadowOpacity), radius: bt.shadowRadius, x: 0, y: bt.shadowY)
        .padding(8)
        .onHover { hovering in
            onHoverChanged(hovering)
        }
        .environment(\.colorScheme, bt.forcedColorScheme ?? (studioTokens.isDark ? .dark : .light))
    }
}

private final class TextBarClickThroughHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }
}
