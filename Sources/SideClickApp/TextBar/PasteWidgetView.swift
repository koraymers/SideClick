import AppKit
import SideClickCore
import SwiftUI

public enum PasteWidgetTab: String, CaseIterable, Identifiable, Sendable {
    case recent
    case snippets
    case sequence

    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .recent: return TextBarStrings.text(.pasteTabRecent)
        case .snippets: return TextBarStrings.text(.pasteTabSnippets)
        case .sequence: return TextBarStrings.text(.pasteTabSequence)
        }
    }
}

/// `420pt` Paste Widget `NSPanel` (`min(520, screenHeight * 0.60)`).
/// Hosts `Recent`, `Snippets` (with `{Date}`, `{Time}`, `{Clipboard}` placeholders),
/// and `Sequence Paste` (keeping pasted items checked at `0.65` opacity).
@MainActor
final class PasteWidgetPanelController {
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

    func show(tab: PasteWidgetTab, near point: CGPoint) {
        guard let runtime else { return }
        let p = ensurePanel()
        let screen = NSScreen.screens.first { $0.frame.contains(point) } ?? NSScreen.main
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let height = min(520, visible.height * 0.60)
        let size = NSSize(width: 420, height: height)

        let host = NSHostingView(rootView: PasteWidgetView(runtime: runtime, initialTab: tab) { [weak self] in
            self?.hide()
        })
        p.contentView = host
        let x = min(max(point.x - size.width / 2, visible.minX + 12), visible.maxX - size.width - 12)
        let y = min(max(point.y - size.height / 2, visible.minY + 12), visible.maxY - size.height - 12)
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

    private func ensurePanel() -> NSPanel {
        if let panel { return panel }
        let p = TextBarKeyablePanel(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 420),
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
        self.panel = p
        return p
    }

    private func installOutsideClickMonitor() {
        removeOutsideClickMonitor()
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, let p = self.panel, p.isVisible else { return }
                if !p.frame.contains(NSEvent.mouseLocation) {
                    self.hide()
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

private struct PasteWidgetView: View {
    @ObservedObject var runtime: TextBarRuntime
    @Environment(\.colorScheme) private var colorScheme
    let initialTab: PasteWidgetTab
    let onClose: () -> Void

    @State private var activeTab: PasteWidgetTab = .recent
    @State private var filterText: String = ""

    private var tokens: SideClickTokens {
        SideClickTokens.resolve(theme: runtime.liveThemeConfig, colorScheme: colorScheme)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                SCSegmentedPillSwitch(
                    options: PasteWidgetTab.allCases,
                    selection: $activeTab,
                    tokens: tokens,
                    titleProvider: { $0.title }
                )
                Spacer()
                Button { onClose() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(tokens.textSecondary)
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(TextBarStrings.text(.cancelAction))
            }
            .padding(12)

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12.5))
                    .foregroundStyle(tokens.textMuted)
                TextField(TextBarStrings.text(.pasteFilterPlaceholder), text: $filterText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12.5))
                    .foregroundStyle(tokens.textPrimary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(tokens.surfaceControl)
            )
            .padding(.horizontal, 12)
            .padding(.bottom, 10)

            Rectangle().fill(tokens.borderSubtle).frame(height: 1)

            Group {
                switch activeTab {
                case .recent:
                    recentTabContent
                case .snippets:
                    snippetsTabContent
                case .sequence:
                    sequenceTabContent
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(tokens.surfaceCard)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(tokens.borderStrong, lineWidth: 1)
        }
        .shadow(color: Color.black.opacity(tokens.isDark ? 0.45 : 0.18), radius: 16, x: 0, y: 6)
        .padding(10)
        .onAppear { activeTab = initialTab }
    }

    private var recentTabContent: some View {
        let query = filterText.lowercased()
        let entries = runtime.clipboardEntries().filter {
            query.isEmpty || $0.fullText.lowercased().contains(query)
        }
        return Group {
            if entries.isEmpty {
                emptyState(TextBarStrings.text(.pasteRecentEmpty), icon: "doc.on.clipboard")
            } else {
                ScrollView {
                    LazyVStack(spacing: 3) {
                        ForEach(Array(entries.enumerated()), id: \.element.id) { idx, entry in
                            Button {
                                runtime.pasteTextIntoSource(entry.fullText)
                            } label: {
                                HStack(spacing: 10) {
                                    if idx < 9 {
                                        SCKbdCap(text: "\(idx + 1)", tokens: tokens)
                                    }
                                    Text(entry.previewText.replacingOccurrences(of: "\n", with: " "))
                                        .font(.system(size: 12.5))
                                        .foregroundStyle(tokens.textPrimary)
                                        .lineLimit(2)
                                    Spacer()
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(tokens.surfaceCanvas.opacity(0.65))
                                )
                                .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(10)
                }
            }
        }
    }

    private var snippetsTabContent: some View {
        let query = filterText.lowercased()
        let snippets = runtime.liveTextBarConfig.snippets.filter {
            query.isEmpty || $0.title.lowercased().contains(query) || $0.body.lowercased().contains(query)
        }
        return Group {
            if snippets.isEmpty {
                emptyState(TextBarStrings.text(.pasteSnippetsEmpty), icon: "bookmark")
            } else {
                ScrollView {
                    LazyVStack(spacing: 3) {
                        ForEach(Array(snippets.enumerated()), id: \.element.id) { idx, snippet in
                            Button {
                                let clip = NSPasteboard.general.string(forType: .string) ?? ""
                                let resolved = TextTransformService.resolveSnippetPlaceholders(snippet.body, clipboardText: clip)
                                runtime.pasteTextIntoSource(resolved)
                            } label: {
                                HStack(spacing: 10) {
                                    if idx < 9 {
                                        SCKbdCap(text: "\(idx + 1)", tokens: tokens)
                                    }
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(snippet.title)
                                            .font(.system(size: 12.5, weight: .semibold))
                                            .foregroundStyle(tokens.textPrimary)
                                        Text(snippet.body.replacingOccurrences(of: "\n", with: " "))
                                            .font(.system(size: 11.5))
                                            .foregroundStyle(tokens.textMuted)
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(tokens.surfaceCanvas.opacity(0.65))
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(10)
                }
            }
        }
    }

    private var sequenceTabContent: some View {
        VStack(spacing: 0) {
            if runtime.sequenceQueue.isEmpty {
                emptyState(TextBarStrings.text(.pasteSequenceEmpty), icon: "list.number")
            } else {
                ScrollView {
                    LazyVStack(spacing: 3) {
                        ForEach(Array(runtime.sequenceQueue.enumerated()), id: \.element.id) { idx, item in
                            let isCurrent = (idx == runtime.sequenceIndex && !item.isPasted)
                            // UI Auditor requirement: keep pasted items visible & checked at 0.65 opacity
                            HStack(spacing: 10) {
                                Image(systemName: item.isPasted ? "checkmark.circle.fill" : (isCurrent ? "arrow.right.circle.fill" : "circle"))
                                    .font(.system(size: 13))
                                    .foregroundStyle(item.isPasted ? tokens.statusPositiveText : (isCurrent ? tokens.accentText : tokens.textMuted))
                                Text(item.text)
                                    .font(.system(size: 12.5, weight: isCurrent ? .semibold : .regular))
                                    .foregroundStyle(tokens.textPrimary)
                                    .strikethrough(item.isPasted)
                                    .lineLimit(1)
                                Spacer()
                                if item.isPasted {
                                    Text(TextBarStrings.text(.pastePastedLabel))
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(tokens.textMuted)
                                }
                            }
                            .opacity(item.isPasted ? 0.65 : 1.0)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(isCurrent ? tokens.accentSoft : tokens.surfaceCanvas.opacity(0.55))
                            )
                        }
                    }
                    .padding(10)
                }
            }

            Rectangle().fill(tokens.borderSubtle).frame(height: 1)
            HStack(spacing: 8) {
                Button(TextBarStrings.text(.pasteQueueClear)) {
                    runtime.clearSequenceQueue()
                }
                .buttonStyle(.plain)
                .font(.system(size: 12))
                .foregroundStyle(tokens.textSecondary)
                .disabled(runtime.sequenceQueue.isEmpty)

                Button(TextBarStrings.text(.pasteQueueRestart)) {
                    runtime.restartSequenceQueue()
                }
                .buttonStyle(.plain)
                .font(.system(size: 12))
                .foregroundStyle(tokens.textSecondary)
                .disabled(runtime.sequenceQueue.isEmpty)

                Spacer()

                Button(TextBarStrings.text(.pasteQueueNext)) {
                    runtime.pasteNextInSequence()
                }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(tokens.onAccent)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(runtime.sequenceIndex < runtime.sequenceQueue.count ? tokens.accent : tokens.accent.opacity(0.35))
                )
                .disabled(runtime.sequenceIndex >= runtime.sequenceQueue.count)
            }
            .padding(10)
            .background(tokens.surfaceRail)
        }
    }

    private func emptyState(_ text: String, icon: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 20))
                .foregroundStyle(tokens.textMuted)
            Text(text)
                .font(.system(size: 12.5))
                .foregroundStyle(tokens.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
