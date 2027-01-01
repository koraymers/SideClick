import AppKit
import SideClickCore
import SwiftUI

/// Resizable `440×320pt` Result Popup for transforms, OCR, JavaScript, and AI outputs.
/// Includes Pin, Refresh, Expand, Close, `Result | Changes` diff, editable `TextEditor`,
/// `shimmerLoop` (stopped under Reduce Motion) + **Cancel/Stop** for ALL async actions (WCAG 2.2.2),
/// `Ask AI` follow-up bar with quick chips & preserved draft, `Copy ⇧⌘C`, and `Replace ⇧⌘Return`.
@MainActor
final class TextBarResultPopupController {
    private weak var runtime: TextBarRuntime?
    private var panel: NSPanel?
    private var hostingView: NSHostingView<TextBarResultPopupView>?
    private var shownAtUptime: TimeInterval = 0
    private nonisolated(unsafe) var outsideClickMonitor: Any?
    private nonisolated(unsafe) var willCloseObserver: NSObjectProtocol?

    deinit {
        if let outsideClickMonitor {
            NSEvent.removeMonitor(outsideClickMonitor)
        }
        if let willCloseObserver {
            NotificationCenter.default.removeObserver(willCloseObserver)
        }
    }

    func attach(runtime: TextBarRuntime) {
        self.runtime = runtime
    }

    func show(near point: CGPoint) {
        guard let runtime else { return }
        let p = ensurePanel()
        if let hostingView {
            hostingView.rootView = TextBarResultPopupView(runtime: runtime, onClose: { [weak self] in
                self?.hide()
            })
        } else {
            let host = NSHostingView(rootView: TextBarResultPopupView(runtime: runtime, onClose: { [weak self] in
                self?.hide()
            }))
            self.hostingView = host
            p.contentView = host
        }

        let baseSize = runtime.isResultExpanded ? NSSize(width: 620, height: 480) : NSSize(width: 440, height: 320)
        if !p.isVisible {
            let screen = NSScreen.screens.first { $0.frame.contains(point) } ?? NSScreen.main
            let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
            let x = min(max(point.x - baseSize.width / 2, visible.minX + 16), visible.maxX - baseSize.width - 16)
            let y = min(max(point.y - baseSize.height / 2, visible.minY + 16), visible.maxY - baseSize.height - 16)
            p.setFrame(NSRect(x: x, y: y, width: baseSize.width, height: baseSize.height), display: true)
        }
        shownAtUptime = ProcessInfo.processInfo.systemUptime
        p.orderFrontRegardless()
        p.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        installOutsideClickMonitor()
    }

    func toggleExpanded() {
        guard let runtime, let p = panel else { return }
        runtime.isResultExpanded.toggle()
        let target = runtime.isResultExpanded ? NSSize(width: 620, height: 480) : NSSize(width: 440, height: 320)
        var frame = p.frame
        frame.origin.y += frame.height - target.height
        frame.size = target
        p.setFrame(frame, display: true, animate: !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
    }

    func hide() {
        removeOutsideClickMonitor()
        panel?.orderOut(nil)
        panel?.contentView = nil
        hostingView = nil
    }

    private func ensurePanel() -> NSPanel {
        if let panel { return panel }
        let p = TextBarKeyablePanel(
            contentRect: NSRect(x: 0, y: 0, width: 440, height: 320),
            styleMask: [.titled, .closable, .resizable, .fullSizeContentView, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        p.titleVisibility = .hidden
        p.titlebarAppearsTransparent = true
        p.isMovableByWindowBackground = true
        p.level = .floating
        p.hidesOnDeactivate = false
        p.minSize = NSSize(width: 360, height: 240)
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        willCloseObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification,
            object: p,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.removeOutsideClickMonitor()
            }
        }
        self.panel = p
        return p
    }

    private func installOutsideClickMonitor() {
        removeOutsideClickMonitor()
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self,
                      let runtime = self.runtime,
                      runtime.liveTextBarConfig.resultCloseOnOutsideClick,
                      !runtime.isResultPinned,
                      let p = self.panel, p.isVisible else { return }
                // Ignore the click that just opened this popup (e.g. clicking inside a submenu).
                guard (ProcessInfo.processInfo.systemUptime - self.shownAtUptime) > 0.25 else { return }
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

private enum ResultViewTab: String, CaseIterable, Identifiable {
    case result
    case changes
    var id: String { rawValue }
    var title: String {
        switch self {
        case .result: return TextBarStrings.text(.resultTabResult)
        case .changes: return TextBarStrings.text(.resultTabChanges)
        }
    }
}

private struct TextBarResultPopupView: View {
    @ObservedObject var runtime: TextBarRuntime
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let onClose: () -> Void

    @State private var activeTab: ResultViewTab = .result
    @State private var didCopy = false
    @State private var shimmerPhase: CGFloat = -1.0

    private var tokens: SideClickTokens {
        SideClickTokens.resolve(theme: runtime.liveThemeConfig, colorScheme: colorScheme)
    }

    var body: some View {
        let session = runtime.resultSession
        VStack(spacing: 0) {
            headerBar(session: session)
            Rectangle().fill(tokens.borderSubtle).frame(height: 1)

            if let session {
                if session.showCorrections {
                    HStack {
                        SCSegmentedPillSwitch(
                            options: ResultViewTab.allCases,
                            selection: $activeTab,
                            tokens: tokens,
                            titleProvider: { $0.title }
                        )
                        Spacer()
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 10)
                }

                contentArea(session: session)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(14)

                if let error = session.errorMessage, !error.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(tokens.statusWarningText)
                            Text(error)
                                .font(.system(size: 12))
                                .foregroundStyle(tokens.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer()
                        }
                        if session.needsOnlinePermission {
                            Button(TextBarStrings.translateEnableOnlineAndRetry()) {
                                runtime.enableOnlineActionsAndRetryCurrentAction()
                            }
                            .buttonStyle(SCPrimaryButtonStyle(tokens: tokens))
                        } else if session.canRetry {
                            Button(TextBarStrings.retryActionLabel()) {
                                runtime.retryCurrentResultAction()
                            }
                            .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(tokens.statusWarning.opacity(tokens.isDark ? 0.14 : 0.08))
                }

                if session.isAIAction {
                    followUpBar(session: session)
                }

                Rectangle().fill(tokens.borderSubtle).frame(height: 1)
                footerBar(session: session)
            }
        }
        .background(tokens.surfaceCanvas)
        .onAppear {
            if let session = runtime.resultSession, session.showCorrections {
                activeTab = .changes
            }
        }
        .onChange(of: runtime.resultSession?.isLoading ?? false) { loading in
            shimmerPhase = -1.0
            if loading && !reduceMotion {
                withAnimation(TextBarMotionTokens.shimmerLoop) {
                    shimmerPhase = 1.0
                }
            }
        }
    }

    private func headerBar(session: TextBarResultSession?) -> some View {
        HStack(spacing: 8) {
            Text(session?.title ?? TextBarStrings.text(.workspaceTitle))
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(tokens.textPrimary)
                .lineLimit(1)

            if let badge = session?.sourceBadge, !badge.isEmpty {
                SCStatusPill(title: badge, color: tokens.accent, textColor: tokens.accentText, tokens: tokens)
            }

            Spacer()

            if let session, !session.isLoading, session.canRetry {
                Button {
                    runtime.retryCurrentResultAction()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(tokens.textSecondary)
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
                .help(TextBarStrings.retryActionLabel())
                .accessibilityLabel(TextBarStrings.retryActionLabel())
            }

            Button {
                let anim = SideClickTokens.Motion.resolve(SideClickTokens.Motion.tabIndicator, reduceMotion: reduceMotion)
                if let anim {
                    withAnimation(anim) { runtime.isResultPinned.toggle() }
                } else {
                    runtime.isResultPinned.toggle()
                }
            } label: {
                Image(systemName: runtime.isResultPinned ? "pin.fill" : "pin")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(runtime.isResultPinned ? tokens.accentText : tokens.textSecondary)
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.plain)
            .help(runtime.isResultPinned ? TextBarStrings.text(.resultPinned) : TextBarStrings.text(.resultPin))
            .accessibilityLabel(runtime.isResultPinned ? TextBarStrings.text(.resultPinned) : TextBarStrings.text(.resultPin))

            Button {
                runtime.resultController.toggleExpanded()
            } label: {
                Image(systemName: runtime.isResultExpanded ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(tokens.textSecondary)
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.plain)
            .help(TextBarStrings.text(.resultExpand))
            .accessibilityLabel(TextBarStrings.text(.resultExpand))

            Button {
                onClose()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(tokens.textSecondary)
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.plain)
            .help(TextBarStrings.text(.cancelAction))
            .accessibilityLabel(TextBarStrings.text(.cancelAction))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(tokens.surfaceRail)
    }

    @ViewBuilder
    private func contentArea(session: TextBarResultSession) -> some View {
        if session.isLoading {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(TextBarStrings.text(.resultWorking))
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(tokens.textSecondary)
                    Spacer()
                    Button {
                        runtime.cancelActiveAsyncAction()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "stop.fill")
                                .font(.system(size: 9))
                            Text(TextBarStrings.text(.resultStop))
                                .font(.system(size: 12, weight: .medium))
                        }
                        .foregroundStyle(tokens.statusDangerText)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(tokens.statusDanger.opacity(tokens.isDark ? 0.14 : 0.08))
                        )
                    }
                    .buttonStyle(.plain)
                }

                ForEach(0..<3, id: \.self) { idx in
                    shimmerBar(widthFraction: idx == 2 ? 0.65 : 1.0)
                }
                Spacer()
            }
            .onAppear {
                shimmerPhase = -1.0
                guard !reduceMotion else { return }
                withAnimation(TextBarMotionTokens.shimmerLoop) {
                    shimmerPhase = 1.0
                }
            }
            .onDisappear {
                shimmerPhase = -1.0
            }
        } else if activeTab == .changes && session.showCorrections {
            let segments = TextTransformService.diffWords(original: session.originalText, revised: session.resultText)
            let hasDiff = segments.contains { $0.kind != .unchanged }
            ScrollView {
                if !hasDiff {
                    Text(TextBarStrings.text(.resultNoChanges))
                        .font(.system(size: 13))
                        .foregroundStyle(tokens.textMuted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    Text(buildDiffAttributedString(segments))
                        .font(.system(size: 13))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(tokens.surfaceCard)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(tokens.borderSubtle, lineWidth: 1)
            }
        } else if runtime.liveTextBarConfig.resultEditable {
            TextEditor(text: Binding(
                get: { runtime.resultSession?.resultText ?? "" },
                set: { runtime.resultSession?.resultText = $0 }
            ))
            .font(.system(size: 13))
            .foregroundStyle(tokens.textPrimary)
            .scrollContentBackground(.hidden)
            .padding(8)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(tokens.surfaceCard)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(tokens.borderSubtle, lineWidth: 1)
            }
        } else {
            ScrollView {
                Text(session.resultText)
                    .font(.system(size: 13))
                    .foregroundStyle(tokens.textPrimary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(tokens.surfaceCard)
            )
        }
    }

    private func shimmerBar(widthFraction: CGFloat) -> some View {
        GeometryReader { geo in
            let w = geo.size.width * widthFraction
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(tokens.surfaceControl)
                .frame(width: w, height: 12)
                .overlay {
                    if !reduceMotion {
                        LinearGradient(
                            colors: [.clear, tokens.textPrimary.opacity(0.08), .clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .offset(x: shimmerPhase * w)
                        .mask(RoundedRectangle(cornerRadius: 5, style: .continuous).frame(width: w, height: 12))
                    }
                }
        }
        .frame(height: 12)
    }

    private func followUpBar(session: TextBarResultSession) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                quickChip(TextBarStrings.text(.resultQuickShorter), disabled: session.isLoading)
                quickChip(TextBarStrings.text(.resultQuickClearer), disabled: session.isLoading)
                quickChip(TextBarStrings.text(.resultQuickFormal), disabled: session.isLoading)
            }
            HStack(spacing: 8) {
                TextField(TextBarStrings.text(.resultFollowUpPlaceholder), text: Binding(
                    get: { runtime.resultSession?.followUpDraft ?? "" },
                    set: { runtime.resultSession?.followUpDraft = $0 }
                ))
                .textFieldStyle(.plain)
                .font(.system(size: 12.5))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(tokens.surfaceCard)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(tokens.borderSubtle, lineWidth: 1)
                }
                .onSubmit {
                    guard !session.isLoading else { return }
                    runtime.runFollowUpPrompt(runtime.resultSession?.followUpDraft ?? "")
                }

                Button(TextBarStrings.text(.resultSend)) {
                    runtime.runFollowUpPrompt(runtime.resultSession?.followUpDraft ?? "")
                }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(tokens.onAccent)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(tokens.accent)
                )
                .disabled(session.isLoading)
            }
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 10)
    }

    private func quickChip(_ label: String, disabled: Bool) -> some View {
        Button(label) {
            guard !disabled else { return }
            runtime.runFollowUpPrompt(label)
        }
        .buttonStyle(.plain)
        .font(.system(size: 11, weight: .medium))
        .foregroundStyle(tokens.textSecondary)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(
            Capsule().fill(tokens.surfaceControl)
        )
        .disabled(disabled)
        .opacity(disabled ? 0.55 : 1.0)
    }

    private func footerBar(session: TextBarResultSession) -> some View {
        VStack(alignment: .trailing, spacing: 4) {
            HStack(spacing: 8) {
                if !session.canReplaceInSource {
                    Text(TextBarStrings.text(.resultReplaceInactiveHint))
                        .font(.system(size: 11))
                        .foregroundStyle(tokens.textMuted)
                }
                Spacer()
                Button {
                    runtime.copyResult()
                    didCopy = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { didCopy = false }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: didCopy ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 11))
                        Text(didCopy ? TextBarStrings.text(.resultCopied) : TextBarStrings.text(.resultCopy))
                            .font(.system(size: 12, weight: .medium))
                        if runtime.liveTextBarConfig.resultCopyReplaceShortcuts {
                            Text("⇧⌘C")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(tokens.textMuted)
                        }
                    }
                    .foregroundStyle(tokens.textPrimary)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(tokens.surfaceControl)
                    )
                }
                .buttonStyle(.plain)
                .optionalKeyboardShortcut(
                    enabled: runtime.liveTextBarConfig.resultCopyReplaceShortcuts,
                    key: "c",
                    modifiers: [.shift, .command]
                )
                .disabled(session.resultText.isEmpty)

                Button {
                    runtime.replaceWithResult()
                } label: {
                    HStack(spacing: 5) {
                        Text(TextBarStrings.text(.resultReplace))
                            .font(.system(size: 12, weight: .semibold))
                        if runtime.liveTextBarConfig.resultCopyReplaceShortcuts {
                            Text("⇧⌘↩")
                                .font(.system(size: 10, design: .monospaced))
                                .opacity(0.85)
                        }
                    }
                    .foregroundStyle(tokens.onAccent)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(session.canReplaceInSource && !session.resultText.isEmpty ? tokens.accent : tokens.accent.opacity(0.35))
                    )
                }
                .buttonStyle(.plain)
                .optionalKeyboardShortcut(
                    enabled: runtime.liveTextBarConfig.resultCopyReplaceShortcuts,
                    key: .return,
                    modifiers: [.shift, .command]
                )
                .disabled(!session.canReplaceInSource || session.resultText.isEmpty)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(tokens.surfaceRail)
    }

    private func buildDiffAttributedString(_ segments: [TextBarDiffSegment]) -> AttributedString {
        var result = AttributedString("")
        for seg in segments {
            var part = AttributedString(seg.text)
            switch seg.kind {
            case .unchanged:
                part.foregroundColor = tokens.textPrimary
            case .removed:
                part.foregroundColor = tokens.statusDangerText
                part.strikethroughStyle = .single
            case .added:
                part.foregroundColor = tokens.statusPositiveText
                part.underlineStyle = .single
            }
            result += part
        }
        return result
    }
}

private extension View {
    @ViewBuilder
    func optionalKeyboardShortcut(enabled: Bool, key: KeyEquivalent, modifiers: EventModifiers) -> some View {
        if enabled {
            self.keyboardShortcut(key, modifiers: modifiers)
        } else {
            self
        }
    }
}
