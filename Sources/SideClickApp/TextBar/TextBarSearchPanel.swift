import AppKit
import SideClickCore
import SwiftUI

/// `⌃⌥K` 420pt quick search `NSPanel` for Text Bar actions.
/// Honors CJK IME marked text (`!hasMarkedText()`), 3-stage Escape, and instant zero-animation filtering.
@MainActor
final class TextBarSearchPanelController {
    private weak var runtime: TextBarRuntime?
    private var panel: NSPanel?
    private nonisolated(unsafe) var outsideClickMonitor: Any?

    deinit {
        if let outsideClickMonitor {
            NSEvent.removeMonitor(outsideClickMonitor)
        }
    }

    func attach(runtime: TextBarRuntime) {
        self.runtime = runtime
    }

    func show(near point: CGPoint) {
        guard let runtime else { return }
        let p = ensurePanel()
        let host = NSHostingView(rootView: TextBarSearchPanelView(runtime: runtime))
        p.contentView = host
        let size = NSSize(width: 420, height: 340)
        let screen = NSScreen.screens.first { $0.frame.contains(point) } ?? NSScreen.main
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        var x = point.x - size.width / 2
        var y = point.y - size.height - 16
        x = min(max(x, visible.minX + 12), visible.maxX - size.width - 12)
        y = min(max(y, visible.minY + 12), visible.maxY - size.height - 12)
        p.setFrame(NSRect(x: x, y: y, width: size.width, height: size.height), display: true)
        p.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        installOutsideClickMonitor()
    }

    func hide() {
        removeOutsideClickMonitor()
        panel?.orderOut(nil)
        panel?.contentView = nil
    }

    func announceCleared() {
        NSAccessibility.post(
            element: NSApp as Any,
            notification: .announcementRequested,
            userInfo: [.announcement: TextBarStrings.text(.searchClearedAnnouncement)]
        )
    }

    private func ensurePanel() -> NSPanel {
        if let panel { return panel }
        let p = TextBarKeyablePanel(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 340),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        p.level = .statusBar
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        p.hidesOnDeactivate = false
        p.becomesKeyOnlyIfNeeded = false
        self.panel = p
        return p
    }

    private func installOutsideClickMonitor() {
        removeOutsideClickMonitor()
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, let p = self.panel, p.isVisible else { return }
                if !p.frame.contains(NSEvent.mouseLocation) {
                    self.runtime?.closeSearch()
                }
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

private struct TextBarSearchPanelView: View {
    @ObservedObject var runtime: TextBarRuntime
    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var isSearchFocused: Bool
    @State private var selectedIndex: Int = 0

    private var tokens: SideClickTokens {
        SideClickTokens.resolve(theme: runtime.liveThemeConfig, colorScheme: colorScheme)
    }

    private var filteredActions: [(id: String, title: String, icon: String, category: String)] {
        let query = runtime.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let disabled = runtime.liveTextBarConfig.disabledActionIDs
        let builtIns = TextBarBuiltInRegistry.allActions.compactMap { def -> (String, String, String, String)? in
            guard !disabled.contains(def.id) else { return nil }
            let title = runtime.actionDisplayTitle(id: def.id)
            let icon = runtime.actionIconName(id: def.id)
            return (def.id, title, icon, TextBarStrings.localizedCategoryTitle(def.category))
        }
        let customs = runtime.liveTextBarConfig.customActions.compactMap { act -> (String, String, String, String)? in
            guard !disabled.contains(act.id) else { return nil }
            return (act.id, act.name, act.icon, TextBarStrings.text(.customBadge))
        }
        let combined = builtIns + customs
        guard !query.isEmpty else { return combined }
        return combined.filter {
            $0.1.lowercased().contains(query) || $0.3.lowercased().contains(query)
        }
    }

    var body: some View {
        let results = filteredActions
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(tokens.textMuted)
                TextField(TextBarStrings.text(.searchPlaceholder), text: $runtime.searchQuery)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14))
                    .foregroundStyle(tokens.textPrimary)
                    .focused($isSearchFocused)
                    .onSubmit {
                        if results.indices.contains(selectedIndex) {
                            runtime.runAction(id: results[selectedIndex].id)
                        }
                    }
                    .onChange(of: runtime.searchQuery) { _ in
                        var tx = Transaction()
                        tx.animation = nil
                        withTransaction(tx) {
                            selectedIndex = 0
                        }
                    }

                if !runtime.searchQuery.isEmpty {
                    Button {
                        runtime.searchQuery = ""
                        selectedIndex = 0
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(tokens.textMuted)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(TextBarStrings.text(.cancelAction))
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)

            Rectangle()
                .fill(tokens.borderSubtle)
                .frame(height: 1)

            if results.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 20))
                        .foregroundStyle(tokens.textMuted)
                    Text(TextBarStrings.text(.searchEmptyTitle))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(tokens.textSecondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView(.vertical, showsIndicators: true) {
                        LazyVStack(spacing: 2) {
                            ForEach(Array(results.enumerated()), id: \.element.id) { idx, item in
                                let isSelected = (idx == selectedIndex)
                                Button {
                                    runtime.runAction(id: item.id)
                                } label: {
                                    HStack(spacing: 10) {
                                        Image(systemName: item.icon)
                                            .font(.system(size: 13, weight: .medium))
                                            .foregroundStyle(isSelected ? tokens.accentText : tokens.textSecondary)
                                            .frame(width: 20)
                                        Text(item.title)
                                            .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                                            .foregroundStyle(tokens.textPrimary)
                                            .lineLimit(1)
                                        Spacer()
                                        Text(item.category)
                                            .font(.system(size: 11))
                                            .foregroundStyle(tokens.textMuted)
                                    }
                                    .padding(.horizontal, 12)
                                    .frame(height: 32)
                                    .background(
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .fill(isSelected ? tokens.accentSoft : Color.clear)
                                    )
                                    .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                                }
                                .buttonStyle(.plain)
                                .id(idx)
                            }
                        }
                        .padding(6)
                    }
                    .onChange(of: selectedIndex) { newValue in
                        proxy.scrollTo(newValue, anchor: .center)
                    }
                }
            }

            Rectangle()
                .fill(tokens.borderSubtle)
                .frame(height: 1)

            HStack {
                if (runtime.activeContext?.selectedText.isEmpty ?? true) {
                    Text(TextBarStrings.text(.searchNoTextHint))
                        .font(.system(size: 11))
                        .foregroundStyle(tokens.textMuted)
                } else {
                    Text(TextBarStrings.text(.searchFooterHint))
                        .font(.system(size: 11))
                        .foregroundStyle(tokens.textMuted)
                }
                Spacer()
                SCKbdCap(text: "ESC", tokens: tokens)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(tokens.surfaceRail)
        }
        .background(tokens.surfaceCard)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(tokens.borderStrong, lineWidth: 1)
        }
        .shadow(color: Color.black.opacity(tokens.isDark ? 0.48 : 0.18), radius: 16, x: 0, y: 6)
        .padding(10)
        .onAppear {
            isSearchFocused = true
        }
        .background(
            SearchKeyEventMonitor(
                onEscape: {
                    let hasIME = (NSApp.keyWindow?.firstResponder as? NSTextView)?.hasMarkedText() ?? false
                    runtime.handleEscape(hasMarkedIMEText: hasIME)
                },
                onMoveUp: {
                    selectedIndex = max(0, selectedIndex - 1)
                },
                onMoveDown: {
                    selectedIndex = min(max(0, results.count - 1), selectedIndex + 1)
                }
            )
        )
    }
}

/// Local window-scoped key monitor (NOT global!) to handle `↑/↓/Esc` inside the focused search panel.
private struct SearchKeyEventMonitor: NSViewRepresentable {
    let onEscape: () -> Void
    let onMoveUp: () -> Void
    let onMoveDown: () -> Void

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        context.coordinator.install(onEscape: onEscape, onMoveUp: onMoveUp, onMoveDown: onMoveDown)
        DispatchQueue.main.async {
            context.coordinator.ownerWindowNumber = view.window?.windowNumber
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.ownerWindowNumber = nsView.window?.windowNumber
        context.coordinator.onEscape = onEscape
        context.coordinator.onMoveUp = onMoveUp
        context.coordinator.onMoveDown = onMoveDown
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator {
        private nonisolated(unsafe) var monitor: Any?
        nonisolated(unsafe) var ownerWindowNumber: Int?
        var onEscape: (() -> Void)?
        var onMoveUp: (() -> Void)?
        var onMoveDown: (() -> Void)?

        func install(onEscape: @escaping () -> Void, onMoveUp: @escaping () -> Void, onMoveDown: @escaping () -> Void) {
            self.onEscape = onEscape
            self.onMoveUp = onMoveUp
            self.onMoveDown = onMoveDown
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard let self, let winNum = self.ownerWindowNumber, event.windowNumber == winNum else {
                    return event
                }
                // Let CJK IME field editor handle Escape and arrow keys while composing marked text.
                let hasMarkedIME = MainActor.assumeIsolated {
                    (NSApp.keyWindow?.firstResponder as? NSTextView)?.hasMarkedText() ?? false
                }
                if hasMarkedIME {
                    return event
                }
                switch event.keyCode {
                case 53: // Escape
                    self.onEscape?()
                    return nil
                case 126: // Up arrow
                    self.onMoveUp?()
                    return nil
                case 125: // Down arrow
                    self.onMoveDown?()
                    return nil
                default:
                    return event
                }
            }
        }

        deinit {
            if let monitor {
                NSEvent.removeMonitor(monitor)
            }
        }
    }
}
