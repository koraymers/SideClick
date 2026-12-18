import Carbon.HIToolbox
import Foundation
import SideClickCore
import Testing

private enum RecordedMacroAction: Equatable, Sendable {
    case sendShortcut(KeyCombo)
    case openOrFocusApp(bundleIdentifier: String, displayName: String)
    case typeText(String)
    case builtInAction(SystemAction)
    case runMacOSShortcut(String)
}

private final class MockMacroStepPerformer: MacroStepPerformer, @unchecked Sendable {
    private let lock = NSLock()
    private var recordedStorage: [RecordedMacroAction] = []
    private let onBuiltInActionHook: (@Sendable (SystemAction) async -> Void)?

    init(onBuiltInActionHook: (@Sendable (SystemAction) async -> Void)? = nil) {
        self.onBuiltInActionHook = onBuiltInActionHook
    }

    var recorded: [RecordedMacroAction] {
        lock.lock()
        let copy = recordedStorage
        lock.unlock()
        return copy
    }

    private func append(_ action: RecordedMacroAction) {
        lock.lock()
        recordedStorage.append(action)
        lock.unlock()
    }

    func sendShortcut(_ combo: KeyCombo) async {
        append(.sendShortcut(combo))
    }

    func openOrFocusApp(bundleIdentifier: String, displayName: String) async {
        append(.openOrFocusApp(bundleIdentifier: bundleIdentifier, displayName: displayName))
    }

    func typeText(_ text: String) async {
        append(.typeText(text))
    }

    func performBuiltInAction(_ action: SystemAction) async {
        append(.builtInAction(action))
        if let hook = onBuiltInActionHook {
            await hook(action)
        }
    }

    func runMacOSShortcut(name: String) async {
        append(.runMacOSShortcut(name))
    }
}

private final class WarningCollector: @unchecked Sendable {
    private let lock = NSLock()
    private var eventsStorage: [MacroWarningEvent] = []

    var events: [MacroWarningEvent] {
        lock.lock()
        let copy = eventsStorage
        lock.unlock()
        return copy
    }

    func record(_ event: MacroWarningEvent) {
        lock.lock()
        eventsStorage.append(event)
        lock.unlock()
    }
}

private final class MockEscapeMonitorHub: @unchecked Sendable {
    final class Token: MacroEscapeMonitorToken, @unchecked Sendable {
        private let onStop: @Sendable () -> Void
        init(onStop: @escaping @Sendable () -> Void) {
            self.onStop = onStop
        }
        func stop() {
            onStop()
        }
    }

    private let lock = NSLock()
    private var handler: (@Sendable () -> Void)?
    private var installCountStorage = 0
    private var stopCountStorage = 0

    var installCount: Int {
        lock.lock()
        let count = installCountStorage
        lock.unlock()
        return count
    }

    var stopCount: Int {
        lock.lock()
        let count = stopCountStorage
        lock.unlock()
        return count
    }

    func install(onEscape: @escaping @Sendable () -> Void) -> any MacroEscapeMonitorToken {
        lock.lock()
        installCountStorage += 1
        handler = onEscape
        lock.unlock()
        return Token { [weak self] in
            guard let self else { return }
            self.lock.lock()
            self.stopCountStorage += 1
            self.handler = nil
            self.lock.unlock()
        }
    }

    func simulateEscapePress() {
        lock.lock()
        let current = handler
        lock.unlock()
        current?()
    }
}

@Suite("Phase 3 Multi-Step Macros (US-6.1 & US-6.2) Tests")
struct Phase3MacrosTests {
    private static let bannedTechnicalJargon: [String] = [
        "hid++",
        "iohidmanager",
        "cgevent",
        "event tap",
        "eventtap",
        "delta",
        "bundle id",
        "bundleid",
        "pid",
        "tcc",
        "quartz",
        "iokit",
        "spi"
    ]

    // MARK: - 1. Default OFF & Codable Resilience

    @Test("MacroConfig defaults OFF with empty macro list and round-trips cleanly via JSON Codable")
    func macroConfigDefaultsOffAndCodable() throws {
        let defaults = MacroConfig()
        #expect(defaults.isEnabled == false)
        #expect(defaults.macros.isEmpty)

        // Decoding partial/empty JSON preserves OFF defaults
        let emptyDecoded = try JSONDecoder().decode(MacroConfig.self, from: Data("{}".utf8))
        #expect(emptyDecoded == MacroConfig())
        #expect(emptyDecoded.isEnabled == false)

        // Full Codable round-trip
        let templates = MacroDefinition.starterTemplates(language: .english)
        var configured = MacroConfig(isEnabled: true, macros: templates)
        let encoded = try JSONEncoder().encode(configured)
        let decoded = try JSONDecoder().decode(MacroConfig.self, from: encoded)
        #expect(decoded == configured)
        #expect(decoded.macro(id: templates[0].id) == templates[0])

        configured.resetToDefaults()
        #expect(configured == MacroConfig())
        #expect(configured.isEnabled == false)
    }

    // MARK: - 2. Starter Templates & Danger Detection

    @Test("At least 3 starter templates exist, are localized and non-empty across all 8 languages, with accurate danger flags")
    func starterTemplatesLocalizedAndNonEmpty() {
        for language in AppLanguage.allCases {
            let templates = MacroDefinition.starterTemplates(language: language)
            #expect(templates.count >= 3)

            var uniqueTitles = Set<String>()
            for template in templates {
                let cleanName = template.name.trimmingCharacters(in: .whitespacesAndNewlines)
                #expect(!cleanName.isEmpty)
                #expect(!template.steps.isEmpty)
                #expect(template.steps.count <= MacroDefinition.maxSteps)
                #expect(template.isEnabled == true)
                uniqueTitles.insert(cleanName)
            }
            #expect(uniqueTitles.count == templates.count)

            // Copy & Switch is safe; Quick Note Snippet (.typeText) and Mute & Lock (.lockScreen) are marked dangerous
            #expect(templates[0].isDangerous == false)
            #expect(templates[1].isDangerous == true)
            #expect(templates[2].isDangerous == true)
        }

        // Force Quit is also flagged as dangerous
        let forceQuitMacro = MacroDefinition(
            name: "Force Quit Helper",
            steps: [.builtInAction(.forceQuit)]
        )
        #expect(forceQuitMacro.isDangerous == true)
    }

    // MARK: - 3. Sanitization & Safe Apple Shortcuts URL Encoding

    @Test("Sanitization clamps wait to 100...2000ms, caps steps at 50, caps typeText at 500 chars, and sanitizes Apple Shortcut names")
    func sanitizationBoundsAndShortcutsURL() {
        let tooShortWait = MacroStepKind.wait(milliseconds: 10).sanitized()
        #expect(tooShortWait == .wait(milliseconds: 100))

        let tooLongWait = MacroStepKind.wait(milliseconds: 9_999).sanitized()
        #expect(tooLongWait == .wait(milliseconds: 2000))

        let hugeText = String(repeating: "a", count: 800) + "\0ignored"
        let sanitizedTextStep = MacroStepKind.typeText(hugeText).sanitized()
        if case .typeText(let cleanText) = sanitizedTextStep {
            #expect(cleanText.count == 500)
            #expect(!cleanText.contains("\0"))
        } else {
            Issue.record("Expected .typeText after sanitization")
        }

        let longShortcutName = "  " + String(repeating: "S", count: 160) + "\n"
        let sanitizedShortcut = MacroStepKind.macOSShortcut(name: longShortcutName).sanitized()
        if case .macOSShortcut(let cleanName) = sanitizedShortcut {
            #expect(cleanName.count == 120)
            #expect(!cleanName.contains("\n"))
        } else {
            Issue.record("Expected .macOSShortcut after sanitization")
        }

        // MacroDefinition.sanitized drops empty Apple Shortcut names and caps total steps at 50
        var oversizedSteps: [MacroStepItem] = [
            .macOSShortcut(name: "   \n\t  "),
            .wait(milliseconds: 25),
            .wait(milliseconds: 5000)
        ]
        for idx in 0..<60 {
            oversizedSteps.append(.typeText("Step \(idx)"))
        }
        let dirtyMacro = MacroDefinition(name: "   ", steps: oversizedSteps)
        let cleanMacro = dirtyMacro.sanitized(fallbackLanguage: .english)
        #expect(!cleanMacro.name.isEmpty)
        #expect(cleanMacro.steps.count == MacroDefinition.maxSteps)
        #expect(cleanMacro.steps[0].kind == .wait(milliseconds: 100))
        #expect(cleanMacro.steps[1].kind == .wait(milliseconds: 2000))

        // Safe Apple Shortcuts URL construction (no shell, strict percent-encoding preventing query injection)
        #expect(SystemMacroStepPerformer.makeShortcutsURL(for: "   \n  ") == nil)
        let encodedURL = SystemMacroStepPerformer.makeShortcutsURL(for: "Morning Focus & Notes=1")
        #expect(encodedURL?.scheme == "shortcuts")
        #expect(encodedURL?.host == "run-shortcut")
        #expect(encodedURL?.absoluteString == "shortcuts://run-shortcut?name=Morning%20Focus%20%26%20Notes%3D1")
    }

    // MARK: - 4. All 6 Step Types Execution

    @Test("MacroExecutionEngine executes all 6 step types in order via mock performer")
    func executesAllSixStepTypesInOrder() async {
        let performer = MockMacroStepPerformer()
        let escapeHub = MockEscapeMonitorHub()
        let engine = MacroExecutionEngine(
            performer: performer,
            secureInputChecker: { false },
            escapeMonitorInstaller: { escapeHub.install(onEscape: $0) }
        )

        let combo = KeyCombo(keyCode: UInt16(kVK_ANSI_K), modifiers: [.command])
        let macro = MacroDefinition(
            name: "All Six Steps",
            steps: [
                .sendShortcut(combo),
                .wait(milliseconds: 100),
                .openOrFocusApp(bundleIdentifier: "com.apple.Notes", displayName: "Notes"),
                .typeText("Hello SideClick"),
                .builtInAction(.volumeMute),
                .macOSShortcut(name: "Daily Briefing")
            ]
        )

        let outcome = await engine.execute(macro)
        #expect(outcome == .completed(stepsExecuted: 6))
        #expect(await engine.isExecuting == false)
        #expect(escapeHub.installCount == 1)
        #expect(escapeHub.stopCount == 1)

        #expect(performer.recorded == [
            .sendShortcut(combo),
            .openOrFocusApp(bundleIdentifier: "com.apple.Notes", displayName: "Notes"),
            .typeText("Hello SideClick"),
            .builtInAction(.volumeMute),
            .runMacOSShortcut("Daily Briefing")
        ])
    }

    // MARK: - 5. Disabled, Empty, and 50-Step Limit Guards

    @Test("MacroExecutionEngine rejects disabled, empty, and >50-step macros cleanly")
    func rejectsDisabledEmptyAndOverLimitMacros() async {
        let performer = MockMacroStepPerformer()
        let warnings = WarningCollector()
        let escapeHub = MockEscapeMonitorHub()
        let engine = MacroExecutionEngine(
            performer: performer,
            secureInputChecker: { false },
            escapeMonitorInstaller: { escapeHub.install(onEscape: $0) },
            onWarning: { warnings.record($0) }
        )

        let validMacro = MacroDefinition(name: "Valid", steps: [.builtInAction(.copy)])
        #expect(await engine.execute(validMacro, configEnabled: false) == .rejectedDisabledOrEmpty)

        let disabledMacro = MacroDefinition(name: "Off", steps: [.builtInAction(.copy)], isEnabled: false)
        #expect(await engine.execute(disabledMacro) == .rejectedDisabledOrEmpty)

        let emptyMacro = MacroDefinition(name: "Empty", steps: [])
        #expect(await engine.execute(emptyMacro) == .rejectedDisabledOrEmpty)

        let fiftyOneSteps = (0..<51).map { _ in MacroStepItem.builtInAction(.copy) }
        let overLimitMacro = MacroDefinition(name: "Too Long", steps: fiftyOneSteps)
        #expect(await engine.execute(overLimitMacro) == .rejectedStepLimitExceeded)
        #expect(warnings.events == [.stepLimitExceeded(count: 51, limit: 50)])
        #expect(performer.recorded.isEmpty)
    }

    // MARK: - 6. Secure Input Protection

    @Test("Secure Input active skips .typeText and .sendShortcut cleanly with .skippedSecureInput and HUD warning")
    func secureInputSkipsTypeTextAndSendShortcut() async {
        let performer = MockMacroStepPerformer()
        let warnings = WarningCollector()
        let escapeHub = MockEscapeMonitorHub()
        let engine = MacroExecutionEngine(
            performer: performer,
            secureInputChecker: { true },
            escapeMonitorInstaller: { escapeHub.install(onEscape: $0) },
            onWarning: { warnings.record($0) }
        )

        let typingMacro = MacroDefinition(
            name: "Type Into Field",
            steps: [
                .builtInAction(.copy),
                .typeText("secret-snippet")
            ]
        )
        let typeOutcome = await engine.execute(typingMacro)
        #expect(typeOutcome == .skippedSecureInput(atStep: 1))
        #expect(performer.recorded == [.builtInAction(.copy)])

        let shortcutMacro = MacroDefinition(
            name: "Shortcut In Password",
            steps: [
                .sendShortcut(KeyCombo(keyCode: UInt16(kVK_ANSI_V), modifiers: [.command]))
            ]
        )
        let shortcutOutcome = await engine.execute(shortcutMacro)
        #expect(shortcutOutcome == .skippedSecureInput(atStep: 0))
        #expect(performer.recorded == [.builtInAction(.copy)])

        #expect(warnings.events == [
            .pausedSecureInput(stepIndex: 1),
            .pausedSecureInput(stepIndex: 0)
        ])

        let hud = MacroWarningEvent.pausedSecureInput(stepIndex: 0).hudNotification(language: .english)
        #expect(hud.title == MacrosStrings.text(.safetyNoticeSecureInputPaused, language: .english))
        #expect(hud.tone == .warning)
    }

    // MARK: - 7. Fast Cancellation (< 50ms) & Escape Monitor

    @Test("cancelActiveMacro() aborts a 2000ms wait in under 50ms and cleans up Escape monitor")
    func cancelActiveMacroAborts2000msWaitUnder50ms() async {
        let performer = MockMacroStepPerformer()
        let warnings = WarningCollector()
        let escapeHub = MockEscapeMonitorHub()
        let engine = MacroExecutionEngine(
            performer: performer,
            secureInputChecker: { false },
            escapeMonitorInstaller: { escapeHub.install(onEscape: $0) },
            onWarning: { warnings.record($0) }
        )

        let longWaitMacro = MacroDefinition(
            name: "Long Wait",
            steps: [
                .builtInAction(.copy),
                .wait(milliseconds: 2000),
                .builtInAction(.paste)
            ]
        )

        let runTask = Task {
            await engine.execute(longWaitMacro)
        }

        // Wait briefly until step 0 runs and engine enters the 2000ms wait
        while !(await engine.isExecuting) {
            try? await Task.sleep(nanoseconds: 2_000_000)
        }
        try? await Task.sleep(nanoseconds: 25_000_000)

        let cancelStartNanos = DispatchTime.now().uptimeNanoseconds
        await engine.cancelActiveMacro(byEscapeKey: true)
        let outcome = await runTask.value
        let elapsedMs = Double(DispatchTime.now().uptimeNanoseconds &- cancelStartNanos) / 1_000_000.0

        #expect(outcome == .cancelled(stepsExecuted: 1))
        #expect(elapsedMs < 50.0, "Expected cancellation in < 50ms, took \(elapsedMs)ms")
        #expect(performer.recorded == [.builtInAction(.copy)])
        #expect(warnings.events == [.stoppedByEscape])
        #expect(escapeHub.stopCount == 1)
        #expect(await engine.isExecuting == false)
    }

    // MARK: - 8. Anti-Recursion Guard

    @Test("Anti-recursion rejects nested or concurrent macro invocation cleanly")
    func antiRecursionRejectsNestedInvocation() async {
        let warnings = WarningCollector()
        let escapeHub = MockEscapeMonitorHub()

        actor EngineBox {
            var engine: MacroExecutionEngine?
            var nestedOutcome: MacroExecutionOutcome?
            func setEngine(_ engine: MacroExecutionEngine) { self.engine = engine }
            func runNested(_ macro: MacroDefinition) async {
                guard let engine else { return }
                nestedOutcome = await engine.execute(macro)
            }
            func getNestedOutcome() -> MacroExecutionOutcome? { nestedOutcome }
        }

        let box = EngineBox()
        let nestedMacro = MacroDefinition(name: "Nested", steps: [.builtInAction(.paste)])

        let performer = MockMacroStepPerformer { action in
            if action == .copy {
                await box.runNested(nestedMacro)
            }
        }

        let engine = MacroExecutionEngine(
            performer: performer,
            secureInputChecker: { false },
            escapeMonitorInstaller: { escapeHub.install(onEscape: $0) },
            onWarning: { warnings.record($0) }
        )
        await box.setEngine(engine)

        let outerMacro = MacroDefinition(
            name: "Outer",
            steps: [
                .builtInAction(.copy),
                .builtInAction(.switchApp)
            ]
        )

        let outerOutcome = await engine.execute(outerMacro)
        let nestedOutcome = await box.getNestedOutcome()

        #expect(outerOutcome == .completed(stepsExecuted: 2))
        #expect(nestedOutcome == .rejectedRecursion)
        #expect(warnings.events == [.recursionRejected])
        #expect(performer.recorded == [.builtInAction(.copy), .builtInAction(.switchApp)])
        #expect(await engine.isExecuting == false)
    }

    // MARK: - 9. 8-Language Localization & Zero Jargon Guard

    @Test("MacrosStrings is complete and jargon-free across all 8 languages")
    func macrosStringsEightLanguageCompletenessAndZeroJargon() {
        #expect(AppLanguage.allCases.count == 8)
        #expect(!MacrosStringKey.allCases.isEmpty)

        // Spot-check key English strings
        #expect(MacrosStrings.text(.tabMacros, language: .english) == "Macros")
        #expect(MacrosStrings.text(.createMacroTitle, language: .english) == "Create Macro")
        #expect(MacrosStrings.text(.safetyNoticeStoppedByEscape, language: .english) == "Stopped by Escape key")
        #expect(MacrosStrings.text(.safetyNoticeSecureInputPaused, language: .english) == "Paused because a password field is active")
        #expect(MacrosStrings.text(.safetyNoticeStepLimit, language: .english) == "Macro limit: 50 steps")
        #expect(MacrosStrings.text(.resetToDefaultsTitle, language: .english) == "Reset to Defaults")

        for language in AppLanguage.allCases {
            for key in MacrosStringKey.allCases {
                let value = MacrosStrings.text(key, language: language)
                let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                #expect(
                    !trimmed.isEmpty,
                    "Empty MacrosStrings value for key '\(key.rawValue)' in '\(language.rawValue)'"
                )
                let lowered = trimmed.lowercased()
                for jargon in Self.bannedTechnicalJargon {
                    #expect(
                        !lowered.contains(jargon),
                        "Banned jargon '\(jargon)' found in key '\(key.rawValue)' (\(language.rawValue)): \(value)"
                    )
                }
            }

            let oneStep = MacrosStrings.stepCountSummary(1, language: language)
            let fiveSteps = MacrosStrings.stepCountSummary(5, language: language)
            let waitSummary = MacrosStrings.waitMillisecondsSummary(250, language: language)
            #expect(oneStep.contains("1"))
            #expect(fiveSteps.contains("5"))
            #expect(waitSummary.contains("250"))
        }
    }
}
