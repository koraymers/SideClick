import AppKit
import Carbon.HIToolbox
import CoreGraphics
import Foundation

/// Abstraction for executing individual macro steps, enabling deterministic unit testing without posting real OS events.
public protocol MacroStepPerformer: Sendable {
    func sendShortcut(_ combo: KeyCombo) async
    func openOrFocusApp(bundleIdentifier: String, displayName: String) async
    func typeText(_ text: String) async
    func performBuiltInAction(_ action: SystemAction) async
    func runMacOSShortcut(name: String) async
}

/// Live macOS implementation of `MacroStepPerformer`.
/// Strictly avoids shell execution (`/bin/sh`, `Process`) and tags all synthetic keyboard events with `SideClickConstants.syntheticEventTag`.
public struct SystemMacroStepPerformer: MacroStepPerformer {
    private static let unicodeChunkSize: Int = 16

    private let onInternalAction: (@Sendable (SystemAction) -> Void)?
    private let secureInputChecker: @Sendable () -> Bool

    public init(
        onInternalAction: (@Sendable (SystemAction) -> Void)? = nil,
        secureInputChecker: @escaping @Sendable () -> Bool = { IsSecureEventInputEnabled() }
    ) {
        self.onInternalAction = onInternalAction
        self.secureInputChecker = secureInputChecker
    }

    public func sendShortcut(_ combo: KeyCombo) async {
        guard !Task.isCancelled, !secureInputChecker() else { return }
        ActionDispatcher.postKeyCombo(keyCode: combo.keyCode, modifiers: combo.modifiers)
    }

    public func openOrFocusApp(bundleIdentifier: String, displayName: String) async {
        let cleanID = MacroStepKind.sanitizeAppIdentifier(bundleIdentifier)
        guard !cleanID.isEmpty, !Task.isCancelled else { return }

        await MainActor.run {
            let lowerID = cleanID.lowercased()
            let runningMatch = NSWorkspace.shared.runningApplications.first { app in
                !app.isTerminated && app.bundleIdentifier?.lowercased() == lowerID
            }

            if let runningMatch {
                if runningMatch.isHidden {
                    runningMatch.unhide()
                }
                runningMatch.activate(options: [.activateIgnoringOtherApps, .activateAllWindows])
                if let bundleURL = runningMatch.bundleURL {
                    let config = NSWorkspace.OpenConfiguration()
                    config.activates = true
                    NSWorkspace.shared.openApplication(at: bundleURL, configuration: config) { _, _ in }
                }
                return
            }

            if let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: cleanID) {
                let config = NSWorkspace.OpenConfiguration()
                config.activates = true
                NSWorkspace.shared.openApplication(at: appURL, configuration: config) { _, _ in }
            }
        }
    }

    public func typeText(_ text: String) async {
        let cleanText = MacroStepKind.sanitizeTypeText(text)
        guard !cleanText.isEmpty, !Task.isCancelled, !secureInputChecker() else { return }

        let normalized = cleanText
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let lines = normalized.split(separator: "\n", omittingEmptySubsequences: false)

        guard let source = CGEventSource(stateID: .hidSystemState) else { return }

        for (lineIndex, line) in lines.enumerated() {
            if Task.isCancelled || secureInputChecker() {
                return
            }

            let utf16Units = Array(line.utf16)
            var offset = 0
            while offset < utf16Units.count {
                if Task.isCancelled || secureInputChecker() {
                    return
                }
                var end = min(offset + Self.unicodeChunkSize, utf16Units.count)
                if end < utf16Units.count && UTF16.isLeadSurrogate(utf16Units[end - 1]) && end > offset + 1 {
                    end -= 1
                }
                let slice = Array(utf16Units[offset..<end])
                postUnicodeSlice(slice, source: source)
                offset = end
            }

            if lineIndex < lines.count - 1 {
                if Task.isCancelled || secureInputChecker() {
                    return
                }
                ActionDispatcher.postKeyCombo(keyCode: UInt16(kVK_Return), modifiers: [])
            }
        }
    }

    public func performBuiltInAction(_ action: SystemAction) async {
        guard !Task.isCancelled else { return }
        ActionDispatcher.dispatch(.systemAction(action), onInternalAction: onInternalAction)
    }

    public func runMacOSShortcut(name: String) async {
        guard !Task.isCancelled, let url = Self.makeShortcutsURL(for: name) else { return }
        await MainActor.run {
            _ = NSWorkspace.shared.open(url)
        }
    }

    /// Constructs a strictly percent-encoded `shortcuts://run-shortcut?name=...` URL without shell interpolation or query injection.
    public static func makeShortcutsURL(for rawName: String) -> URL? {
        let sanitized = MacroStepKind.sanitizeShortcutName(rawName)
        guard !sanitized.isEmpty else { return nil }

        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        guard let encodedName = sanitized.addingPercentEncoding(withAllowedCharacters: allowed) else {
            return nil
        }

        return URL(string: "shortcuts://run-shortcut?name=\(encodedName)")
    }

    private func postUnicodeSlice(_ units: [UniChar], source: CGEventSource) {
        guard !units.isEmpty,
              let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: true),
              let keyUp = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: false) else {
            return
        }

        units.withUnsafeBufferPointer { buffer in
            guard let baseAddress = buffer.baseAddress else { return }
            keyDown.keyboardSetUnicodeString(stringLength: units.count, unicodeString: baseAddress)
            keyUp.keyboardSetUnicodeString(stringLength: units.count, unicodeString: baseAddress)
        }

        keyDown.flags = []
        keyUp.flags = []
        keyDown.setIntegerValueField(.eventSourceUserData, value: SideClickConstants.syntheticEventTag)
        keyUp.setIntegerValueField(.eventSourceUserData, value: SideClickConstants.syntheticEventTag)
        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)
    }
}

/// Safety warning events surfaced by `MacroExecutionEngine` for frosted-glass OSD HUD feedback.
public enum MacroWarningEvent: Equatable, Sendable {
    case stoppedByEscape
    case pausedSecureInput(stepIndex: Int)
    case stepLimitExceeded(count: Int, limit: Int)
    case recursionRejected

    public func localizedMessage(language: AppLanguage = AppLanguage.current) -> String {
        switch self {
        case .stoppedByEscape:
            return MacrosStrings.text(.safetyNoticeStoppedByEscape, language: language)
        case .pausedSecureInput:
            return MacrosStrings.text(.safetyNoticeSecureInputPaused, language: language)
        case .stepLimitExceeded:
            return MacrosStrings.text(.safetyNoticeStepLimit, language: language)
        case .recursionRejected:
            return MacrosStrings.text(.safetyNoticeNoRecursion, language: language)
        }
    }

    public func hudNotification(language: AppLanguage = AppLanguage.current) -> OSDHudNotification {
        let symbolName: String
        switch self {
        case .stoppedByEscape:
            symbolName = "escape"
        case .pausedSecureInput:
            symbolName = "lock.shield"
        case .stepLimitExceeded:
            symbolName = "exclamationmark.triangle"
        case .recursionRejected:
            symbolName = "arrow.triangle.2.circlepath"
        }

        return OSDHudNotification(
            symbolName: symbolName,
            title: localizedMessage(language: language),
            subtitle: MacrosStrings.text(.tabMacros, language: language),
            tone: .warning,
            durationSeconds: 1.5
        )
    }
}

/// Deterministic outcome of a `MacroExecutionEngine.execute` call (`US-6.2`).
public enum MacroExecutionOutcome: Equatable, Sendable {
    case completed(stepsExecuted: Int)
    case cancelled(stepsExecuted: Int)
    case skippedSecureInput(atStep: Int)
    case rejectedRecursion
    case rejectedDisabledOrEmpty
    case rejectedStepLimitExceeded
}

/// Token representing a temporary Escape-key cancellation monitor active ONLY while a macro runs.
public protocol MacroEscapeMonitorToken: Sendable {
    func stop()
}

/// Factory signature for installing a temporary Escape-key monitor during macro execution.
public typealias MacroEscapeMonitorInstaller = @Sendable (@escaping @Sendable () -> Void) -> any MacroEscapeMonitorToken

/// Safe temporary `NSEvent` Escape monitor (NEVER modifies the continuous `CGEventTap` mask).
public enum SystemMacroEscapeMonitor {
    private final class AppKitEscapeMonitorToken: MacroEscapeMonitorToken, @unchecked Sendable {
        private let lock = NSLock()
        private var isStopped = false
        private var localMonitor: Any?
        private var globalMonitor: Any?

        init(onEscape: @escaping @Sendable () -> Void) {
            let installBlock = { @MainActor [weak self] in
                guard let self, NSApp != nil else { return }
                let escapeKeyCode = UInt16(kVK_Escape)

                let local = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                    if event.keyCode == escapeKeyCode {
                        onEscape()
                        return nil
                    }
                    return event
                }
                let global = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { event in
                    if event.keyCode == escapeKeyCode {
                        onEscape()
                    }
                }

                self.lock.lock()
                if self.isStopped {
                    self.lock.unlock()
                    if let local { NSEvent.removeMonitor(local) }
                    if let global { NSEvent.removeMonitor(global) }
                    return
                }
                self.localMonitor = local
                self.globalMonitor = global
                self.lock.unlock()
            }

            if Thread.isMainThread {
                MainActor.assumeIsolated {
                    installBlock()
                }
            } else {
                Task { @MainActor in
                    installBlock()
                }
            }
        }

        func stop() {
            lock.lock()
            if isStopped {
                lock.unlock()
                return
            }
            isStopped = true
            let local = localMonitor
            let global = globalMonitor
            localMonitor = nil
            globalMonitor = nil
            lock.unlock()

            guard local != nil || global != nil else { return }
            let removeBlock = { @MainActor in
                if let local { NSEvent.removeMonitor(local) }
                if let global { NSEvent.removeMonitor(global) }
            }

            if Thread.isMainThread {
                MainActor.assumeIsolated {
                    removeBlock()
                }
            } else {
                Task { @MainActor in
                    removeBlock()
                }
            }
        }
    }

    public static func install(onEscape: @escaping @Sendable () -> Void) -> any MacroEscapeMonitorToken {
        AppKitEscapeMonitorToken(onEscape: onEscape)
    }
}

/// Interruptible, anti-recursion, Secure-Input-aware execution engine for Multi-Step Macros (`US-6.2`).
public actor MacroExecutionEngine {
    /// Maximum slice duration for wait steps so cancellation responds well within `<= 50 ms`.
    public static let waitChunkMilliseconds: UInt64 = 15

    private let performer: any MacroStepPerformer
    private let secureInputChecker: @Sendable () -> Bool
    private let escapeMonitorInstaller: MacroEscapeMonitorInstaller
    private let onWarning: (@Sendable (MacroWarningEvent) -> Void)?
    private let waitChunkNanoseconds: UInt64

    private var isRunning: Bool = false
    private var activeTask: Task<MacroExecutionOutcome, Never>?
    private var activeEscapeMonitor: (any MacroEscapeMonitorToken)?
    private var cancelledByEscape: Bool = false

    public init(
        performer: any MacroStepPerformer = SystemMacroStepPerformer(),
        secureInputChecker: @escaping @Sendable () -> Bool = { IsSecureEventInputEnabled() },
        escapeMonitorInstaller: @escaping MacroEscapeMonitorInstaller = SystemMacroEscapeMonitor.install,
        onWarning: (@Sendable (MacroWarningEvent) -> Void)? = nil
    ) {
        self.performer = performer
        self.secureInputChecker = secureInputChecker
        self.escapeMonitorInstaller = escapeMonitorInstaller
        self.onWarning = onWarning
        self.waitChunkNanoseconds = Self.waitChunkMilliseconds * 1_000_000
    }

    /// Indicates whether a macro is currently running.
    public var isExecuting: Bool {
        isRunning
    }

    /// Immediately cancels the currently running macro, guaranteeing wait abort within `<= 50 ms`.
    public func cancelActiveMacro(byEscapeKey: Bool = false) {
        guard isRunning else { return }
        if byEscapeKey && !cancelledByEscape {
            cancelledByEscape = true
            onWarning?(.stoppedByEscape)
        }
        activeTask?.cancel()
    }

    /// Executes a macro sequentially with anti-recursion, 50-step limit, Secure Input guards, and Escape-key abort.
    public func execute(
        _ macro: MacroDefinition,
        configEnabled: Bool = true
    ) async -> MacroExecutionOutcome {
        // 1. Strictly prevent recursive / overlapping macro execution.
        if isRunning {
            onWarning?(.recursionRejected)
            return .rejectedRecursion
        }

        // 2. Respect OFF-by-default config and macro enabled/non-empty state.
        guard configEnabled, macro.isEnabled, !macro.steps.isEmpty else {
            return .rejectedDisabledOrEmpty
        }

        // 3. Enforce strict 50-step upper bound before execution.
        if macro.steps.count > MacroDefinition.maxSteps {
            onWarning?(.stepLimitExceeded(count: macro.steps.count, limit: MacroDefinition.maxSteps))
            return .rejectedStepLimitExceeded
        }

        isRunning = true
        cancelledByEscape = false

        let escapeToken = escapeMonitorInstaller { [weak self] in
            guard let self else { return }
            Task {
                await self.cancelActiveMacro(byEscapeKey: true)
            }
        }
        activeEscapeMonitor = escapeToken

        defer {
            activeEscapeMonitor?.stop()
            activeEscapeMonitor = nil
            activeTask = nil
            isRunning = false
            cancelledByEscape = false
        }

        let sanitizedSteps = macro.steps.map { $0.kind.sanitized() }
        let performer = self.performer
        let secureInputChecker = self.secureInputChecker
        let onWarning = self.onWarning
        let chunkNanos = self.waitChunkNanoseconds

        let task = Task.detached(priority: .userInitiated) { () -> MacroExecutionOutcome in
            var stepsExecuted = 0

            for (index, step) in sanitizedSteps.enumerated() {
                if Task.isCancelled {
                    return .cancelled(stepsExecuted: stepsExecuted)
                }

                // Always honor macOS Secure Input (password fields) before .typeText and .sendShortcut.
                if step.requiresSecureInputCheck && secureInputChecker() {
                    onWarning?(.pausedSecureInput(stepIndex: index))
                    return .skippedSecureInput(atStep: index)
                }

                switch step {
                case .sendShortcut(let combo):
                    await performer.sendShortcut(combo)

                case .wait(let milliseconds):
                    let clampedMs = MacroStepKind.clampWaitMilliseconds(milliseconds)
                    let targetNanos = UInt64(clampedMs) * 1_000_000
                    let startNanos = DispatchTime.now().uptimeNanoseconds
                    while true {
                        if Task.isCancelled {
                            return .cancelled(stepsExecuted: stepsExecuted)
                        }
                        let elapsed = DispatchTime.now().uptimeNanoseconds &- startNanos
                        if elapsed >= targetNanos {
                            break
                        }
                        let remaining = targetNanos - elapsed
                        let slice = min(remaining, chunkNanos)
                        do {
                            try await Task.sleep(nanoseconds: slice)
                        } catch {
                            return .cancelled(stepsExecuted: stepsExecuted)
                        }
                    }

                case .openOrFocusApp(let bundleIdentifier, let displayName):
                    if !bundleIdentifier.isEmpty {
                        await performer.openOrFocusApp(
                            bundleIdentifier: bundleIdentifier,
                            displayName: displayName
                        )
                    }

                case .typeText(let text):
                    if !text.isEmpty {
                        await performer.typeText(text)
                    }

                case .builtInAction(let action):
                    await performer.performBuiltInAction(action)

                case .macOSShortcut(let name):
                    if !name.isEmpty {
                        await performer.runMacOSShortcut(name: name)
                    }
                }

                if Task.isCancelled {
                    return .cancelled(stepsExecuted: stepsExecuted)
                }

                stepsExecuted += 1
            }

            return .completed(stepsExecuted: stepsExecuted)
        }

        activeTask = task

        return await withTaskCancellationHandler {
            await task.value
        } onCancel: {
            task.cancel()
        }
    }
}
