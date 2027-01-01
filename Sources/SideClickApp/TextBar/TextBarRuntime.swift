import AppKit
import AVFoundation
import Carbon.HIToolbox
import Combine
import Foundation
import SideClickCore

/// Central runtime coordinating SideClick Text Bar's passive selection monitor,
/// floating bar/submenu/search/result/paste panels, built-in + custom safe actions,
/// AI BYOK calls, Apple Vision OCR, Sequence Paste, and Snippets.
@MainActor
public final class TextBarRuntime: ObservableObject {
    @Published public var activeContext: TextBarSelectionContext?
    @Published public var activeLayout: TextBarLayoutResult?
    @Published public var activeSubmenuGroupID: UUID?
    @Published public var isOverflowSubmenuOpen: Bool = false
    @Published public var isBarVisible: Bool = false
    @Published public var isSearchOpen: Bool = false
    @Published public var searchQuery: String = ""
    @Published public var searchOpenedStandalone: Bool = false

    @Published public var resultSession: TextBarResultSession?
    @Published public var lastCompletedResult: TextBarResultSession?
    @Published public var isResultPinned: Bool = false
    @Published public var isResultExpanded: Bool = false

    @Published public var sequenceQueue: [TextBarSequenceItem] = []
    @Published public var sequenceIndex: Int = 0

    @Published public var liveThemeConfig: ThemeConfig = ThemeConfig()
    @Published public var liveTextBarConfig: TextBarConfig = TextBarConfig()

    // Panel controllers (lazy-attached when wired in AppState)
    let stripController = TextBarPanelController()
    let searchController = TextBarSearchPanelController()
    let resultController = TextBarResultPopupController()
    let pasteController = PasteWidgetPanelController()

    private let selectionMonitor = TextSelectionMonitor()
    private nonisolated(unsafe) let speechSynthesizer = AVSpeechSynthesizer()
    private nonisolated(unsafe) var activeAsyncTask: Task<Void, Never>?
    private var resultGeneration: UInt64 = 0
    private var lastClipboardHistoryProvider: (() -> [ClipboardHistoryEntry])?
    private var configProvider: (() -> AppConfig)?
    private var configUpdater: (((inout AppConfig) -> Void) -> Void)?
    private var isPausedProvider: (() -> Bool)?

    public init() {
        selectionMonitor.onSelectionDetected = { [weak self] context in
            self?.presentBar(for: context)
        }
        selectionMonitor.onDismissRequested = { [weak self] in
            self?.dismissBar(animated: true)
        }
    }

    public func attach(
        configProvider: @escaping () -> AppConfig,
        configUpdater: @escaping ((inout AppConfig) -> Void) -> Void,
        isPausedProvider: @escaping () -> Bool,
        clipboardHistoryProvider: @escaping () -> [ClipboardHistoryEntry]
    ) {
        self.configProvider = configProvider
        self.configUpdater = configUpdater
        self.isPausedProvider = isPausedProvider
        self.lastClipboardHistoryProvider = clipboardHistoryProvider

        stripController.attach(runtime: self)
        searchController.attach(runtime: self)
        resultController.attach(runtime: self)
        pasteController.attach(runtime: self)
        syncConfiguration()
    }

    public func syncConfiguration() {
        guard let config = configProvider?() else { return }
        self.liveThemeConfig = config.theme
        self.liveTextBarConfig = config.textBar
        let isPaused = isPausedProvider?() ?? false
        let enabled = config.textBar.isEnabled && !isPaused
        let mouseAuto = config.textBar.mouseSelectionMode == .auto
        selectionMonitor.configure(
            enabled: enabled,
            mouseAuto: mouseAuto,
            excludedBundleIDs: config.textBar.excludedBundleIDs
        )
        if !enabled {
            dismissBar(animated: false)
        } else if let ctx = activeContext {
            recomputeLayout(for: ctx)
        }
    }

    public func shutdown() {
        activeAsyncTask?.cancel()
        activeAsyncTask = nil
        speechSynthesizer.stopSpeaking(at: .immediate)
        selectionMonitor.stop()
        stripController.hide(animated: false)
        searchController.hide()
        resultController.hide()
        pasteController.hide()
    }

    deinit {
        activeAsyncTask?.cancel()
        speechSynthesizer.stopSpeaking(at: .immediate)
    }

    /// Enforces both `excludedBundleIDs` and per-app `AppException.textBarEnabled == false`
    /// across EVERY trigger path (mouse drag, hotkey, search, individual action hotkey).
    public func isAppAllowedForTextBar(bundleID: String?) -> Bool {
        guard let bid = bundleID?.lowercased(), !bid.isEmpty else { return true }
        if liveTextBarConfig.excludedBundleIDs.contains(where: { $0.lowercased() == bid }) {
            return false
        }
        if let appCfg = configProvider?(),
           let exc = appCfg.exceptions.apps.first(where: { $0.bundleIdentifier.lowercased() == bid }),
           !exc.textBarEnabled {
            return false
        }
        return true
    }

    // MARK: - Trigger Entry Points

    public func triggerFromHotkeyOrMouse() {
        guard let config = configProvider?(), config.textBar.isEnabled, !(isPausedProvider?() ?? false) else { return }
        let front = NSWorkspace.shared.frontmostApplication
        guard isAppAllowedForTextBar(bundleID: front?.bundleIdentifier) else { return }
        if let ctx = TextSelectionMonitor.readCurrentSelectionContext() {
            presentBar(for: ctx)
        } else {
            let fallback = TextBarSelectionContext(
                selectedText: "",
                selectionRect: nil,
                mouseLocation: NSEvent.mouseLocation,
                sourceAppName: front?.localizedName,
                sourceBundleID: front?.bundleIdentifier,
                sourcePID: front?.processIdentifier
            )
            presentBar(for: fallback)
        }
    }

    public func presentPreviewTestBar() {
        let sample = TextBarPreviewSample.color
        let ctx = TextBarSelectionContext(
            selectedText: sample.sampleText,
            selectionRect: nil,
            mouseLocation: NSEvent.mouseLocation,
            sourceAppName: "SideClick",
            sourceBundleID: Bundle.main.bundleIdentifier,
            sourcePID: ProcessInfo.processInfo.processIdentifier
        )
        presentBar(for: ctx, ignoreEnabledGate: true)
    }

    public func presentBar(for context: TextBarSelectionContext, ignoreEnabledGate: Bool = false) {
        if !ignoreEnabledGate {
            guard let config = configProvider?(), config.textBar.isEnabled, !(isPausedProvider?() ?? false) else { return }
            guard isAppAllowedForTextBar(bundleID: context.sourceBundleID) else { return }
        }
        syncSnapshot()
        activeContext = context
        activeSubmenuGroupID = nil
        isOverflowSubmenuOpen = false
        recomputeLayout(for: context)
        isBarVisible = true
        stripController.show(near: context, config: liveTextBarConfig)
    }

    public func dismissBar(animated: Bool = true) {
        activeSubmenuGroupID = nil
        isOverflowSubmenuOpen = false
        if isSearchOpen && !searchOpenedStandalone {
            isSearchOpen = false
            searchQuery = ""
            searchController.hide()
        }
        isBarVisible = false
        stripController.hide(animated: animated)
    }

    public func openSearch(standalone: Bool) {
        syncSnapshot()
        let front = NSWorkspace.shared.frontmostApplication
        guard isAppAllowedForTextBar(bundleID: front?.bundleIdentifier) else { return }
        if standalone || activeContext == nil {
            activeContext = TextSelectionMonitor.readCurrentSelectionContext() ?? TextBarSelectionContext(
                selectedText: "",
                selectionRect: nil,
                mouseLocation: NSEvent.mouseLocation,
                sourceAppName: front?.localizedName,
                sourceBundleID: front?.bundleIdentifier,
                sourcePID: front?.processIdentifier
            )
        }
        searchOpenedStandalone = standalone
        searchQuery = ""
        isSearchOpen = true
        searchController.show(near: activeContext?.mouseLocation ?? NSEvent.mouseLocation)
    }

    public func closeSearch() {
        isSearchOpen = false
        searchQuery = ""
        searchController.hide()
    }

    public func reopenLastResult() {
        guard let last = lastCompletedResult else { return }
        resultSession = last
        resultController.show(near: activeContext?.mouseLocation ?? NSEvent.mouseLocation)
    }

    public func handleEscape(hasMarkedIMEText: Bool) {
        let outcome = TextBarEscapeDecision.resolve(
            hasMarkedIMEText: hasMarkedIMEText,
            isSearchOpen: isSearchOpen,
            searchQuery: searchQuery,
            searchOpenedStandalone: searchOpenedStandalone,
            hasOpenSubmenu: activeSubmenuGroupID != nil || isOverflowSubmenuOpen
        )
        switch outcome {
        case .passThroughToIME:
            break
        case .clearSearchQuery:
            searchQuery = ""
            searchController.announceCleared()
        case .closeSearchKeepStrip:
            closeSearch()
        case .closeSearchDismissAll:
            closeSearch()
            dismissBar(animated: true)
        case .closeSubmenu:
            activeSubmenuGroupID = nil
            isOverflowSubmenuOpen = false
            stripController.closeSubmenu()
        case .dismissBar:
            dismissBar(animated: true)
        }
    }

    public func recomputeLayout(for context: TextBarSelectionContext) {
        let suggestion = TextSuggestionEngine.detectLeadingSuggestion(
            in: context.selectedText,
            config: liveTextBarConfig
        )
        activeLayout = TextBarLayoutEngine.computeLayout(
            config: liveTextBarConfig,
            selectedText: context.selectedText,
            leadingSuggestion: suggestion
        )
    }

    public func clipboardEntries() -> [ClipboardHistoryEntry] {
        lastClipboardHistoryProvider?() ?? []
    }

    // MARK: - Action Execution

    public func runAction(id actionID: String, suggestionMatch: TextBarSuggestionMatch? = nil, overrideText: String? = nil) {
        syncSnapshot()
        let baseContext = activeContext
        let resolvedText = overrideText ?? baseContext?.selectedText ?? ""
        let context: TextBarSelectionContext
        if let baseContext {
            if let overrideText {
                context = TextBarSelectionContext(
                    selectedText: overrideText,
                    selectionRect: baseContext.selectionRect,
                    mouseLocation: baseContext.mouseLocation,
                    sourceAppName: baseContext.sourceAppName,
                    sourceBundleID: baseContext.sourceBundleID,
                    sourcePID: baseContext.sourcePID,
                    sourceWindowID: baseContext.sourceWindowID
                )
            } else {
                context = baseContext
            }
        } else {
            context = TextBarSelectionContext(selectedText: resolvedText)
        }
        let text = context.selectedText

        // Close bar & search before performing action (except for inline UI launches that open their own panel)
        if actionID != "save.sequencePaste" {
            closeSearch()
        }

        // Suggestion shortcut replacement
        if let match = suggestionMatch {
            switch match.kind {
            case .colorPreview:
                presentResult(
                    title: TextBarStrings.text(.suggestColorPreview),
                    sourceBadge: "Local",
                    original: text,
                    result: match.replacementText ?? match.displayText,
                    canReplace: context.sourcePID != nil,
                    sourceActionID: actionID
                )
                dismissBar(animated: true)
                return
            case .units, .currency, .convertTime:
                presentResult(
                    title: match.kind == .units ? TextBarStrings.text(.suggestUnits)
                        : (match.kind == .currency ? TextBarStrings.text(.suggestCurrency) : TextBarStrings.text(.suggestConvertTime)),
                    sourceBadge: "Local",
                    original: text,
                    result: match.replacementText ?? match.displayText,
                    canReplace: context.sourcePID != nil,
                    sourceActionID: actionID
                )
                dismissBar(animated: true)
                return
            case .spelling:
                if let replacement = match.replacementText {
                    presentResult(
                        title: TextBarStrings.text(.suggestSpelling),
                        sourceBadge: "Local",
                        original: text,
                        result: replacement,
                        showCorrections: true,
                        canReplace: context.sourcePID != nil,
                        sourceActionID: actionID
                    )
                    dismissBar(animated: true)
                    return
                }
            case .wordCount, .characterCount:
                copyToPasteboard(text)
                dismissBar(animated: true)
                return
            }
        }

        // Custom actions (Option 1: 5 safe types, zero shell!) — built-ins take precedence to prevent shadowing
        let isBuiltIn = TextBarBuiltInRegistry.allActions.contains { $0.id == actionID }
        if !isBuiltIn, let custom = liveTextBarConfig.customActions.first(where: { $0.id == actionID }) {
            runCustomAction(custom, context: context)
            return
        }

        // Local transforms
        if let transformed = TextTransformService.apply(actionID: actionID, to: text) {
            presentResult(
                title: actionDisplayTitle(id: actionID),
                sourceBadge: "Local",
                original: text,
                result: transformed,
                showCorrections: true,
                canReplace: context.sourcePID != nil,
                sourceActionID: actionID
            )
            dismissBar(animated: true)
            return
        }

        switch actionID {
        case "root.copy":
            copyToPasteboard(text)
            dismissBar(animated: true)
        case "root.cut":
            copyToPasteboard(text)
            postKeyToSource(keyCode: 7, modifiers: [.command], targetPID: context.sourcePID)
            dismissBar(animated: true)
        case "root.paste":
            dismissBar(animated: false)
            postKeyToSource(keyCode: 9, modifiers: [.command], targetPID: context.sourcePID)
        case "root.pasteEnter":
            dismissBar(animated: false)
            let targetPID = context.sourcePID
            postKeyToSource(keyCode: 9, modifiers: [.command], targetPID: targetPID)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
                guard !IsSecureEventInputEnabled() else { return }
                if let targetPID,
                   NSWorkspace.shared.frontmostApplication?.processIdentifier != targetPID {
                    return
                }
                ActionDispatcher.postKeyCombo(keyCode: 36, modifiers: [])
            }
        case "root.pastePlain":
            if let plain = NSPasteboard.general.string(forType: .string) {
                copyToPasteboard(plain)
            }
            dismissBar(animated: false)
            postKeyToSource(keyCode: 9, modifiers: [.command], targetPID: context.sourcePID)
        case "root.webSearch":
            guard liveTextBarConfig.allowOnlineActions else {
                presentError(title: actionDisplayTitle(id: actionID), message: TextBarStrings.text(.aiOfflineError), original: text, sourceActionID: actionID)
                dismissBar(animated: true)
                return
            }
            if let url = TextTransformService.buildWebSearchURL(
                query: text,
                engine: liveTextBarConfig.preferredSearchEngine
            ) {
                NSWorkspace.shared.open(url)
            }
            dismissBar(animated: true)
        case "root.openLink", "tools.openLink":
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            let lower = trimmed.lowercased()
            let candidate = (lower.hasPrefix("https://") || lower.hasPrefix("http://")) ? trimmed : "https://\(trimmed)"
            if let url = URL(string: candidate),
               let scheme = url.scheme?.lowercased(),
               (scheme == "https" || scheme == "http"),
               let host = url.host, !host.isEmpty {
                NSWorkspace.shared.open(url)
            }
            dismissBar(animated: true)
        case "language.dictionary":
            let encoded = TextTransformService.strictPercentEncode(text.trimmingCharacters(in: .whitespacesAndNewlines))
            if !encoded.isEmpty, let url = URL(string: "dict://\(encoded)") {
                NSWorkspace.shared.open(url)
            }
            dismissBar(animated: true)
        case "language.say":
            if speechSynthesizer.isSpeaking {
                speechSynthesizer.stopSpeaking(at: .immediate)
            } else if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                let utterance = AVSpeechUtterance(string: text)
                speechSynthesizer.speak(utterance)
            }
            dismissBar(animated: true)
        case "save.createNote", "save.addToNote":
            openInNoteApp(text: text, app: liveTextBarConfig.preferredNoteApp)
            dismissBar(animated: true)
        case "save.addToSnippets":
            let snippetTitle = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(32))
            if !snippetTitle.isEmpty {
                configUpdater? { cfg in
                    cfg.textBar.snippets.insert(TextBarSnippet(title: snippetTitle, body: text), at: 0)
                }
                syncSnapshot()
            }
            dismissBar(animated: true)
        case "save.sequencePaste":
            let items = text
                .components(separatedBy: .newlines)
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
                .map { TextBarSequenceItem(text: $0) }
            if !items.isEmpty {
                sequenceQueue = items
                sequenceIndex = 0
            }
            dismissBar(animated: true)
            pasteController.show(tab: .sequence, near: context.mouseLocation)
        case "save.airDrop":
            let picker = NSSharingService(named: .sendViaAirDrop)
            picker?.perform(withItems: [text])
            dismissBar(animated: true)
        case "tools.screenshotOCR":
            dismissBar(animated: false)
            runVisionOCR(near: context.mouseLocation)
        case "tools.currency":
            if let m = TextSuggestionEngine.detectCurrency(text, showOriginal: liveTextBarConfig.showOriginalInConversion) {
                presentResult(title: actionDisplayTitle(id: actionID), sourceBadge: "Local", original: text, result: m.displayText, canReplace: context.sourcePID != nil, sourceActionID: actionID)
            }
            dismissBar(animated: true)
        case "tools.units":
            if let m = TextSuggestionEngine.detectUnit(text, showOriginal: liveTextBarConfig.showOriginalInConversion) {
                presentResult(title: actionDisplayTitle(id: actionID), sourceBadge: "Local", original: text, result: m.displayText, canReplace: context.sourcePID != nil, sourceActionID: actionID)
            }
            dismissBar(animated: true)
        case "tools.convertTime":
            if let m = TextSuggestionEngine.detectTime(text) {
                presentResult(title: actionDisplayTitle(id: actionID), sourceBadge: "Local", original: text, result: m.displayText, canReplace: context.sourcePID != nil, sourceActionID: actionID)
            }
            dismissBar(animated: true)
        case "tools.colorPreview":
            if let m = TextSuggestionEngine.detectColor(text) {
                presentResult(title: actionDisplayTitle(id: actionID), sourceBadge: "Local", original: text, result: "\(m.displayText)\n\(m.replacementText ?? "")", canReplace: context.sourcePID != nil, sourceActionID: actionID)
            }
            dismissBar(animated: true)
        case "tools.maps":
            guard liveTextBarConfig.allowOnlineActions else {
                presentError(title: actionDisplayTitle(id: actionID), message: TextBarStrings.text(.aiOfflineError), original: text, sourceActionID: actionID)
                dismissBar(animated: true)
                return
            }
            var comps = URLComponents(string: "https://maps.apple.com/")
            comps?.queryItems = [URLQueryItem(name: "q", value: text)]
            if let url = comps?.url {
                NSWorkspace.shared.open(url)
            }
            dismissBar(animated: true)
        case "tools.calendar":
            if let url = URL(string: "ical://") {
                NSWorkspace.shared.open(url)
            }
            dismissBar(animated: true)
        case "tools.addContact":
            copyToPasteboard(text)
            if let url = URL(string: "addressbook://") {
                NSWorkspace.shared.open(url)
            }
            dismissBar(animated: true)
        case "tools.copyWithSource":
            copyToPasteboard(TextTransformService.formatCopyWithSource(text: text, appName: context.sourceAppName))
            dismissBar(animated: true)
        case "ai.ask":
            dismissBar(animated: true)
            presentResult(
                title: actionDisplayTitle(id: actionID),
                sourceBadge: activeProviderBadge(),
                original: text,
                result: text,
                showCorrections: false,
                canReplace: context.sourcePID != nil,
                isAIAction: true,
                sourceActionID: actionID
            )
        case "ai.fixGrammar":
            dismissBar(animated: true)
            runAIAction(
                actionID: actionID,
                title: actionDisplayTitle(id: actionID),
                prompt: "Fix grammar and spelling errors while keeping tone and meaning identical. Return only the corrected text:\n\n{{selected_text}}",
                selectedText: text,
                showCorrections: true,
                canReplace: context.sourcePID != nil
            )
        case "ai.summarize":
            dismissBar(animated: true)
            runAIAction(
                actionID: actionID,
                title: actionDisplayTitle(id: actionID),
                prompt: "Summarize the following text clearly in 2-3 concise sentences:\n\n{{selected_text}}",
                selectedText: text,
                showCorrections: false,
                canReplace: context.sourcePID != nil
            )
        case "ai.writeFormally":
            dismissBar(animated: true)
            runAIAction(
                actionID: actionID,
                title: actionDisplayTitle(id: actionID),
                prompt: "Rewrite the following text in a clear, polite, formal tone. Return only the rewritten text:\n\n{{selected_text}}",
                selectedText: text,
                showCorrections: true,
                canReplace: context.sourcePID != nil
            )
        case "language.translate":
            dismissBar(animated: true)
            runTranslateAction(
                actionID: actionID,
                text: text,
                canReplace: context.sourcePID != nil
            )
        default:
            dismissBar(animated: true)
        }
    }

    public func enableOnlineActionsAndRetryCurrentAction() {
        configUpdater? { cfg in
            cfg.textBar.allowOnlineActions = true
        }
        syncSnapshot()
        retryCurrentResultAction()
    }

    public func retryCurrentResultAction() {
        guard let session = resultSession, session.canRetry else { return }
        if let instruction = session.followUpInstruction {
            guard !session.originalText.isEmpty else { return }
            runAIAction(
                actionID: session.sourceActionID,
                title: session.title,
                prompt: "\(instruction)\n\n{{selected_text}}",
                selectedText: session.originalText,
                showCorrections: session.showCorrections,
                canReplace: session.canReplaceInSource,
                preferredProviderID: session.preferredProviderID,
                clearDraftOnSuccess: true,
                baseOriginalText: session.baseOriginalText,
                followUpInstruction: instruction
            )
            return
        }
        if session.sourceActionID == "tools.screenshotOCR" {
            runAction(id: session.sourceActionID)
            return
        }
        let sourceText = session.baseOriginalText
        guard !sourceText.isEmpty else { return }
        if session.sourceActionID == "language.translate" {
            runTranslateAction(
                actionID: session.sourceActionID,
                text: sourceText,
                canReplace: session.canReplaceInSource
            )
        } else {
            runAction(id: session.sourceActionID, overrideText: sourceText)
        }
    }

    private func runTranslateAction(actionID: String, text: String, canReplace: Bool) {
        let targetLang = AppLanguage.current
        let title = actionDisplayTitle(id: actionID)
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmed.isEmpty else {
            presentError(
                title: title,
                message: TextBarStrings.translateEmptyInputError(),
                original: text,
                sourceActionID: actionID
            )
            return
        }

        let detected = TextTranslationService.detectLanguageCode(for: trimmed)
        let initialBadge = TextTranslationService.badgeText(sourceCode: detected, targetLanguage: targetLang)
        let allowOnline = liveTextBarConfig.allowOnlineActions

        guard allowOnline else {
            resultGeneration &+= 1
            activeAsyncTask?.cancel()
            activeAsyncTask = nil
            resultSession = TextBarResultSession(
                title: title,
                sourceBadge: initialBadge,
                originalText: trimmed,
                resultText: "",
                isLoading: false,
                errorMessage: TextBarStrings.translateOnlineNeededError(),
                showCorrections: false,
                canReplaceInSource: canReplace,
                followUpDraft: "",
                isAIAction: false,
                sourceActionID: actionID,
                needsOnlinePermission: true
            )
            resultController.show(near: activeContext?.mouseLocation ?? NSEvent.mouseLocation)
            return
        }

        presentLoading(
            title: title,
            sourceBadge: initialBadge,
            original: trimmed,
            showCorrections: false,
            canReplace: canReplace,
            isAI: false,
            sourceActionID: actionID
        )

        let gen = resultGeneration
        activeAsyncTask?.cancel()
        activeAsyncTask = Task { [weak self] in
            guard let self else { return }
            let outcome = await TextTranslationService.translate(
                text: trimmed,
                targetLanguage: targetLang,
                allowOnlineActions: true
            )
            guard !Task.isCancelled, self.resultGeneration == gen else { return }
            switch outcome {
            case .success(let result):
                self.finishAsyncResult(
                    result.translatedText,
                    sourceBadge: result.engineLabel,
                    expectedGeneration: gen
                )
            case .failure(.emptyInput):
                self.failAsyncResult(TextBarStrings.translateEmptyInputError(), expectedGeneration: gen)
            case .failure(.onlineActionsDisabled):
                self.failAsyncResult(
                    TextBarStrings.translateOnlineNeededError(),
                    needsOnlinePermission: true,
                    expectedGeneration: gen
                )
            case .failure(.networkFailed):
                self.failAsyncResult(TextBarStrings.translateFailedError(), expectedGeneration: gen)
            }
        }
    }

    public func runFollowUpPrompt(_ instruction: String) {
        guard var session = resultSession else { return }
        let trimmed = instruction.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let inputText = session.resultText.isEmpty ? session.originalText : session.resultText
        guard !inputText.isEmpty else { return }
        // Preserve draft only on failure; clear immediately when dispatched
        session.followUpDraft = trimmed
        resultSession = session
        runAIAction(
            actionID: session.sourceActionID,
            title: session.title,
            prompt: "\(trimmed)\n\n{{selected_text}}",
            selectedText: inputText,
            showCorrections: true,
            canReplace: session.canReplaceInSource,
            preferredProviderID: session.preferredProviderID,
            clearDraftOnSuccess: true,
            baseOriginalText: session.baseOriginalText,
            followUpInstruction: trimmed
        )
    }

    public func cancelActiveAsyncAction() {
        resultGeneration &+= 1
        activeAsyncTask?.cancel()
        activeAsyncTask = nil
        if var session = resultSession, session.isLoading {
            session.isLoading = false
            resultSession = session
        }
    }

    public func copyResult() {
        guard let text = resultSession?.resultText, !text.isEmpty else { return }
        copyToPasteboard(text)
    }

    public func replaceWithResult() {
        guard let session = resultSession, !session.resultText.isEmpty, session.canReplaceInSource else { return }
        copyToPasteboard(session.resultText)
        let pid = activeContext?.sourcePID
        resultController.hide()
        postKeyToSource(keyCode: 9, modifiers: [.command], targetPID: pid)
    }

    public func pasteTextIntoSource(_ text: String) {
        copyToPasteboard(text)
        let pid = activeContext?.sourcePID
        pasteController.hide()
        postKeyToSource(keyCode: 9, modifiers: [.command], targetPID: pid)
    }

    public func pasteNextInSequence() {
        guard sequenceIndex < sequenceQueue.count else { return }
        let item = sequenceQueue[sequenceIndex]
        // UI Auditor requirement: keep pasted items visible & checked at 0.65 opacity
        sequenceQueue[sequenceIndex].isPasted = true
        sequenceIndex += 1
        pasteTextIntoSource(item.text)
    }

    public func restartSequenceQueue() {
        for i in sequenceQueue.indices {
            sequenceQueue[i].isPasted = false
        }
        sequenceIndex = 0
    }

    public func clearSequenceQueue() {
        sequenceQueue.removeAll()
        sequenceIndex = 0
    }

    public func openPasteWidget(tab: PasteWidgetTab = .recent) {
        pasteController.show(tab: tab, near: activeContext?.mouseLocation ?? NSEvent.mouseLocation)
    }

    // MARK: - Custom Safe Actions (Option 1)

    private func runCustomAction(_ custom: TextBarCustomAction, context: TextBarSelectionContext) {
        dismissBar(animated: true)
        switch custom.kind {
        case .aiPrompt:
            runAIAction(
                actionID: custom.id,
                title: custom.name,
                prompt: custom.payload,
                selectedText: context.selectedText,
                showCorrections: custom.showAsCorrections,
                canReplace: context.sourcePID != nil,
                preferredProviderID: custom.providerID
            )
        case .openURL:
            guard liveTextBarConfig.allowOnlineActions else {
                presentError(title: custom.name, message: TextBarStrings.text(.aiOfflineError), original: context.selectedText, sourceActionID: custom.id)
                return
            }
            if let url = TextTransformService.resolveURLTemplate(custom.payload, selectedText: context.selectedText) {
                NSWorkspace.shared.open(url)
            }
        case .javaScript:
            presentLoading(title: custom.name, sourceBadge: "Local JS", original: context.selectedText, showCorrections: custom.showAsCorrections, canReplace: context.sourcePID != nil, isAI: false, sourceActionID: custom.id)
            let script = custom.payload
            let input = context.selectedText
            let gen = resultGeneration
            activeAsyncTask?.cancel()
            activeAsyncTask = Task { [weak self] in
                let result = await Task.detached(priority: .userInitiated) {
                    TextTransformService.evaluateSandboxedJS(script: script, selectedText: input)
                }.value
                guard !Task.isCancelled, let self, self.resultGeneration == gen else { return }
                switch result {
                case .success(let output):
                    self.finishAsyncResult(output, expectedGeneration: gen)
                case .failure(let error):
                    self.failAsyncResult(error.localizedDescription, expectedGeneration: gen)
                }
            }
        case .pressShortcut:
            if let combo = custom.shortcutCombo {
                postKeyToSource(keyCode: combo.keyCode, modifiers: combo.modifiers, targetPID: context.sourcePID)
            }
        case .appleShortcut:
            let name = custom.payload.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { return }
            var comps = URLComponents()
            comps.scheme = "shortcuts"
            comps.host = "run-shortcut"
            comps.queryItems = [
                URLQueryItem(name: "name", value: name),
                URLQueryItem(name: "input", value: "text"),
                URLQueryItem(name: "text", value: context.selectedText)
            ]
            if let url = comps.url {
                NSWorkspace.shared.open(url)
            }
        }
    }

    private func runVisionOCR(near point: CGPoint) {
        presentLoading(
            title: TextBarBuiltInRegistry.definition(for: "tools.screenshotOCR")?.localizedTitle() ?? "OCR",
            sourceBadge: "Vision",
            original: "",
            showCorrections: false,
            canReplace: false,
            isAI: false,
            sourceActionID: "tools.screenshotOCR"
        )
        let gen = resultGeneration
        activeAsyncTask?.cancel()
        activeAsyncTask = Task { [weak self] in
            let recognized = await VisionOCRService.captureInteractiveRegionAndRecognize()
            guard !Task.isCancelled, let self, self.resultGeneration == gen else { return }
            if let recognized {
                self.finishAsyncResult(recognized, expectedGeneration: gen)
                self.resultController.show(near: point)
            } else {
                self.failAsyncResult(TextBarStrings.text(.searchEmptyTitle), expectedGeneration: gen)
            }
        }
    }

    private func runAIAction(
        actionID: String,
        title: String,
        prompt: String,
        selectedText: String,
        showCorrections: Bool,
        canReplace: Bool,
        preferredProviderID: String? = nil,
        clearDraftOnSuccess: Bool = false,
        baseOriginalText: String? = nil,
        followUpInstruction: String? = nil
    ) {
        guard let provider = resolveAIProvider(preferredID: preferredProviderID) else {
            presentError(
                title: title,
                message: TextBarStrings.text(.aiMissingKeyError),
                original: selectedText,
                sourceActionID: actionID,
                baseOriginalText: baseOriginalText,
                followUpInstruction: followUpInstruction,
                preferredProviderID: preferredProviderID
            )
            return
        }
        let existingDraft = resultSession?.followUpDraft ?? ""
        presentLoading(
            title: title,
            sourceBadge: provider.kind.localizedTitle(),
            original: selectedText,
            showCorrections: showCorrections,
            canReplace: canReplace,
            isAI: true,
            sourceActionID: actionID,
            preservedDraft: existingDraft,
            baseOriginalText: baseOriginalText,
            followUpInstruction: followUpInstruction,
            preferredProviderID: preferredProviderID
        )

        let allowOnline = liveTextBarConfig.allowOnlineActions
        let gen = resultGeneration
        activeAsyncTask?.cancel()
        activeAsyncTask = Task { [weak self] in
            let result = await AIProviderService.runPrompt(
                prompt: prompt,
                selectedText: selectedText,
                provider: provider,
                allowOnlineActions: allowOnline
            )
            guard !Task.isCancelled, let self, self.resultGeneration == gen else { return }
            switch result {
            case .success(let output):
                self.finishAsyncResult(output, clearDraft: clearDraftOnSuccess, expectedGeneration: gen)
            case .failure(let error):
                self.failAsyncResult(error.localizedUserMessage, expectedGeneration: gen)
            }
        }
    }

    private func resolveAIProvider(preferredID: String?) -> TextBarAIProviderConfig? {
        if let preferredID,
           let match = liveTextBarConfig.aiProviders.first(where: { $0.id == preferredID && $0.isEnabled }) {
            return match
        }
        if let defaultID = liveTextBarConfig.defaultAIProviderID,
           let match = liveTextBarConfig.aiProviders.first(where: { $0.id == defaultID && $0.isEnabled }) {
            return match
        }
        return liveTextBarConfig.aiProviders.first(where: \.isEnabled)
    }

    private func activeProviderBadge() -> String {
        resolveAIProvider(preferredID: nil)?.kind.localizedTitle() ?? "Local"
    }

    private func presentLoading(
        title: String,
        sourceBadge: String,
        original: String,
        showCorrections: Bool,
        canReplace: Bool,
        isAI: Bool,
        sourceActionID: String,
        preservedDraft: String = "",
        baseOriginalText: String? = nil,
        followUpInstruction: String? = nil,
        preferredProviderID: String? = nil
    ) {
        resultGeneration &+= 1
        activeAsyncTask?.cancel()
        activeAsyncTask = nil
        resultSession = TextBarResultSession(
            title: title,
            sourceBadge: sourceBadge,
            originalText: original,
            resultText: "",
            isLoading: true,
            errorMessage: nil,
            showCorrections: showCorrections,
            canReplaceInSource: canReplace,
            followUpDraft: preservedDraft,
            isAIAction: isAI,
            sourceActionID: sourceActionID,
            baseOriginalText: baseOriginalText,
            followUpInstruction: followUpInstruction,
            preferredProviderID: preferredProviderID
        )
        resultController.show(near: activeContext?.mouseLocation ?? NSEvent.mouseLocation)
    }

    private func presentResult(
        title: String,
        sourceBadge: String,
        original: String,
        result: String,
        showCorrections: Bool = false,
        canReplace: Bool,
        isAIAction: Bool = false,
        sourceActionID: String,
        baseOriginalText: String? = nil,
        followUpInstruction: String? = nil,
        preferredProviderID: String? = nil
    ) {
        resultGeneration &+= 1
        activeAsyncTask?.cancel()
        activeAsyncTask = nil
        let session = TextBarResultSession(
            title: title,
            sourceBadge: sourceBadge,
            originalText: original,
            resultText: result,
            isLoading: false,
            errorMessage: nil,
            showCorrections: showCorrections,
            canReplaceInSource: canReplace,
            followUpDraft: "",
            isAIAction: isAIAction,
            sourceActionID: sourceActionID,
            baseOriginalText: baseOriginalText,
            followUpInstruction: followUpInstruction,
            preferredProviderID: preferredProviderID
        )
        resultSession = session
        lastCompletedResult = session
        resultController.show(near: activeContext?.mouseLocation ?? NSEvent.mouseLocation)
    }

    private func presentError(
        title: String,
        message: String,
        original: String,
        sourceActionID: String,
        baseOriginalText: String? = nil,
        followUpInstruction: String? = nil,
        preferredProviderID: String? = nil
    ) {
        resultGeneration &+= 1
        activeAsyncTask?.cancel()
        activeAsyncTask = nil
        let session = TextBarResultSession(
            title: title,
            sourceBadge: "Text Bar",
            originalText: original,
            resultText: "",
            isLoading: false,
            errorMessage: message,
            showCorrections: false,
            canReplaceInSource: false,
            followUpDraft: resultSession?.followUpDraft ?? "",
            isAIAction: false,
            sourceActionID: sourceActionID,
            baseOriginalText: baseOriginalText,
            followUpInstruction: followUpInstruction,
            preferredProviderID: preferredProviderID
        )
        resultSession = session
        resultController.show(near: activeContext?.mouseLocation ?? NSEvent.mouseLocation)
    }

    private func finishAsyncResult(_ output: String, sourceBadge: String? = nil, clearDraft: Bool = false, expectedGeneration: UInt64) {
        guard expectedGeneration == resultGeneration, var session = resultSession else { return }
        session.resultText = output
        session.isLoading = false
        session.errorMessage = nil
        session.needsOnlinePermission = false
        if clearDraft { session.followUpDraft = "" }
        if let sourceBadge, !sourceBadge.isEmpty {
            session = TextBarResultSession(
                title: session.title,
                sourceBadge: sourceBadge,
                originalText: session.originalText,
                resultText: session.resultText,
                isLoading: false,
                errorMessage: nil,
                showCorrections: session.showCorrections,
                canReplaceInSource: session.canReplaceInSource,
                followUpDraft: session.followUpDraft,
                isAIAction: session.isAIAction,
                sourceActionID: session.sourceActionID,
                needsOnlinePermission: false,
                baseOriginalText: session.baseOriginalText,
                followUpInstruction: session.followUpInstruction,
                preferredProviderID: session.preferredProviderID
            )
        }
        resultSession = session
        lastCompletedResult = session
    }

    private func failAsyncResult(_ message: String, needsOnlinePermission: Bool = false, expectedGeneration: UInt64) {
        guard expectedGeneration == resultGeneration, var session = resultSession else { return }
        session.isLoading = false
        session.errorMessage = message
        session.needsOnlinePermission = needsOnlinePermission
        // Draft stays preserved so user can retry without retyping
        resultSession = session
    }

    public func actionDisplayTitle(id: String) -> String {
        if let customLabel = liveTextBarConfig.actionCustomLabels[id], !customLabel.isEmpty {
            return customLabel
        }
        return TextBarBuiltInRegistry.definition(for: id, customActions: liveTextBarConfig.customActions)?.localizedTitle() ?? id
    }

    public func actionIconName(id: String) -> String {
        if let customIcon = liveTextBarConfig.actionCustomIcons[id], !customIcon.isEmpty {
            return customIcon
        }
        return TextBarBuiltInRegistry.definition(for: id, customActions: liveTextBarConfig.customActions)?.iconName ?? "bolt"
    }

    private func syncSnapshot() {
        guard let cfg = configProvider?() else { return }
        liveThemeConfig = cfg.theme
        liveTextBarConfig = cfg.textBar
    }

    private func copyToPasteboard(_ text: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
    }

    private func postKeyToSource(keyCode: UInt16, modifiers: ModifierFlags, targetPID: pid_t?) {
        if let pid = targetPID,
           let app = NSRunningApplication(processIdentifier: pid) {
            app.activate(options: .activateIgnoringOtherApps)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            // Re-verify Secure Event Input and destination PID before posting synthetic keystrokes
            guard !IsSecureEventInputEnabled() else { return }
            if let targetPID,
               NSWorkspace.shared.frontmostApplication?.processIdentifier != targetPID {
                return
            }
            ActionDispatcher.postKeyCombo(keyCode: keyCode, modifiers: modifiers)
        }
    }

    private func openInNoteApp(text: String, app: TextBarNoteApp) {
        var comps = URLComponents()
        switch app {
        case .appleNotes:
            copyToPasteboard(text)
            comps.scheme = "notes"
        case .obsidian:
            comps.scheme = "obsidian"
            comps.host = "new"
            comps.queryItems = [URLQueryItem(name: "content", value: text)]
        case .bear:
            comps.scheme = "bear"
            comps.host = "x-callback-url"
            comps.path = "/create"
            comps.queryItems = [URLQueryItem(name: "text", value: text)]
        case .upNote:
            comps.scheme = "upnote"
            comps.host = "x-callback-url"
            comps.path = "/note/new"
            comps.queryItems = [URLQueryItem(name: "text", value: text)]
        }
        if let url = comps.url {
            NSWorkspace.shared.open(url)
        }
    }
}
