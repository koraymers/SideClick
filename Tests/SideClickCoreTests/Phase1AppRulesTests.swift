import Carbon.HIToolbox
import CoreGraphics
import Foundation
import SideClickCore
import Testing

@Suite("Phase 1: Per-App Rules, Starter Templates, EventSource & Corrupt Backup")
struct Phase1AppRulesTests {
    private func makeTempDirectory() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("SideClickPhase1RulesTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    // MARK: - 1. AppRuleEngine Precedence & Zero-I/O Snapshot

    @Test("AppRuleEngine enforces App > Global precedence, Global inheritance, and explicit .disabled suppression")
    func appRuleEnginePrecedenceAndInheritance() {
        let globalMappings: [ButtonMapping] = [
            ButtonMapping(trigger: MouseTrigger(buttonNumber: 2), action: .systemAction(.missionControl)),
            ButtonMapping(trigger: MouseTrigger(buttonNumber: 3), action: .systemAction(.navigateBack)),
            ButtonMapping(trigger: MouseTrigger(buttonNumber: 4), action: .systemAction(.navigateForward)),
            ButtonMapping(trigger: MouseTrigger(buttonNumber: 5), action: .systemAction(.copy)),
            // Modified trigger should not overwrite plain button 2
            ButtonMapping(trigger: MouseTrigger(buttonNumber: 2, modifiers: [.command]), action: .systemAction(.showDesktop)),
            // Disabled global rule should be ignored
            ButtonMapping(trigger: MouseTrigger(buttonNumber: 6), action: .systemAction(.paste), isEnabled: false)
        ]

        let figmaProfile = AppButtonProfile(
            bundleIdentifier: "com.figma.Desktop",
            displayName: "Figma",
            buttonOverrides: [
                // Explicit .disabled suppresses Global button 2
                2: .disabled,
                // Custom override replaces Global button 3
                3: .custom(.systemAction(.undo)),
                // Explicit .inheritGlobal keeps Global button 4
                4: .inheritGlobal
                // Omitted button 5 also inherits Global button 5
            ],
            templateId: "figma"
        )

        let config = AppConfig(isPaused: false, mappings: globalMappings)

        // Matching App Profile -> App > Global
        let figmaSnapshot = AppRuleEngine.resolveSnapshot(
            bundleIdentifier: "com.figma.Desktop",
            globalMappings: globalMappings,
            appProfiles: [figmaProfile],
            config: config
        )

        #expect(figmaSnapshot.frontmostBundleId == "com.figma.Desktop")
        #expect(figmaSnapshot.isGlobalFallback == false)
        #expect(figmaSnapshot.disabledButtons.contains(2))
        #expect(figmaSnapshot.resolvedButtonActions[2] == nil)
        #expect(figmaSnapshot.action(forButton: 2) == nil)
        #expect(figmaSnapshot.resolvedButtonActions[3] == .systemAction(.undo))
        #expect(figmaSnapshot.action(forButton: 3) == .systemAction(.undo))
        #expect(figmaSnapshot.resolvedButtonActions[4] == .systemAction(.navigateForward))
        #expect(figmaSnapshot.action(forButton: 4) == .systemAction(.navigateForward))
        #expect(figmaSnapshot.resolvedButtonActions[5] == .systemAction(.copy))
        #expect(figmaSnapshot.action(forButton: 5) == .systemAction(.copy))
        #expect(figmaSnapshot.resolvedButtonActions[6] == nil)

        // Case-insensitive bundle identifier match
        let caseInsensitiveSnapshot = AppRuleEngine.resolveSnapshot(
            bundleIdentifier: "COM.FIGMA.DESKTOP",
            globalMappings: globalMappings,
            appProfiles: [figmaProfile],
            config: config
        )
        #expect(caseInsensitiveSnapshot.isGlobalFallback == false)
        #expect(caseInsensitiveSnapshot.action(forButton: 3) == .systemAction(.undo))

        // Unmatched App -> Global fallback
        let notesSnapshot = AppRuleEngine.resolveSnapshot(
            bundleIdentifier: "com.apple.Notes",
            globalMappings: globalMappings,
            appProfiles: [figmaProfile],
            config: config
        )
        #expect(notesSnapshot.isGlobalFallback == true)
        #expect(notesSnapshot.disabledButtons.isEmpty)
        #expect(notesSnapshot.action(forButton: 2) == .systemAction(.missionControl))
        #expect(notesSnapshot.action(forButton: 3) == .systemAction(.navigateBack))
        #expect(notesSnapshot.action(forButton: 4) == .systemAction(.navigateForward))
        #expect(notesSnapshot.action(forButton: 5) == .systemAction(.copy))
    }

    @Test("AppRuleEngine protects left/right clicks and honors pause state & live snapshot updates")
    func appRuleEngineSafetyAndLiveUpdates() {
        let globalMappings: [ButtonMapping] = [
            ButtonMapping(trigger: MouseTrigger(buttonNumber: 0), action: .disabled),
            ButtonMapping(trigger: MouseTrigger(buttonNumber: 1), action: .disabled),
            ButtonMapping(trigger: MouseTrigger(buttonNumber: 3), action: .systemAction(.navigateBack))
        ]
        let unsafeProfile = AppButtonProfile(
            bundleIdentifier: "com.apple.Safari",
            displayName: "Safari",
            buttonOverrides: [
                0: .custom(.systemAction(.copy)),
                1: .custom(.systemAction(.paste)),
                3: .custom(.systemAction(.reloadPage))
            ]
        )

        let engine = AppRuleEngine(
            config: AppConfig(isPaused: false, mappings: globalMappings),
            appProfiles: [unsafeProfile],
            frontmostBundleId: "com.apple.Safari"
        )

        #expect(engine.resolveAction(forButton: 0) == nil)
        #expect(engine.resolveAction(forButton: 1) == nil)
        #expect(engine.resolveAction(forButton: 3) == .systemAction(.reloadPage))
        #expect(engine.currentSnapshot().isGlobalFallback == false)

        // Switching to another app immediately swaps to Global fallback
        engine.updateFrontmostApp(bundleIdentifier: "com.apple.TextEdit")
        #expect(engine.currentSnapshot().isGlobalFallback == true)
        #expect(engine.resolveAction(forButton: 3) == .systemAction(.navigateBack))

        // Pausing config suppresses all action resolution
        engine.updateRules(config: AppConfig(isPaused: true, mappings: globalMappings))
        #expect(engine.currentSnapshot().effectivePolicy.buttonRemappingEnabled == false)
        #expect(engine.resolveAction(forButton: 3) == nil)
    }

    @Test("AppButtonProfile encodes and decodes cleanly through JSON")
    func appButtonProfileCodableRoundTrip() throws {
        let profile = AppButtonProfile(
            bundleIdentifier: "com.microsoft.VSCode",
            displayName: "Visual Studio Code",
            buttonOverrides: [
                2: .disabled,
                3: .inheritGlobal,
                4: .custom(.keyCombo(KeyCombo(keyCode: UInt16(kVK_ANSI_Minus), modifiers: [.control, .shift])))
            ],
            templateId: "vscode"
        )

        let data = try JSONEncoder().encode(profile)
        let decoded = try JSONDecoder().decode(AppButtonProfile.self, from: data)
        #expect(decoded == profile)
    }

    // MARK: - 2. EventSourceClassifier

    @Test("EventSourceClassifier accurately distinguishes local hardware, remote sessions, and synthetic events")
    func eventSourceClassifierCases() {
        let hidState = Int64(CGEventSourceStateID.hidSystemState.rawValue)
        let combinedState = Int64(CGEventSourceStateID.combinedSessionState.rawValue)
        let privateState = Int64(CGEventSourceStateID.privateState.rawValue)

        #expect(
            EventSourceClassifier.classify(
                eventSourceStateID: hidState,
                userData: 0,
                isRemoteSession: false
            ) == .localHardware
        )
        #expect(
            EventSourceClassifier.classify(
                eventSourceStateID: combinedState,
                userData: 0,
                isRemoteSession: false
            ) == .localHardware
        )
        #expect(
            EventSourceClassifier.classify(
                eventSourceStateID: combinedState,
                userData: 0,
                isRemoteSession: true
            ) == .remoteSession
        )
        #expect(
            EventSourceClassifier.classify(
                eventSourceStateID: privateState,
                userData: 0,
                isRemoteSession: false
            ) == .synthetic
        )
        // SideClick synthetic tag always takes precedence to prevent feedback loops
        #expect(
            EventSourceClassifier.classify(
                eventSourceStateID: hidState,
                userData: SideClickConstants.syntheticEventTag,
                isRemoteSession: true
            ) == .synthetic
        )
    }

    // MARK: - 3. AppStarterTemplateCatalog (External JSON + Built-in Fallback)

    @Test("AppStarterTemplateCatalog decodes all 8 external Resources/Templates JSON files and built-in fallback")
    func starterTemplatesDecodeAndApply() {
        let expectedIDs = ["chrome", "safari", "arc", "figma", "vscode", "xcode", "finder", "video-editors"]

        // 1. Load directly from Resources/Templates in repository root
        let repoRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // SideClickCoreTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // repo root
        let templatesDir = repoRoot.appendingPathComponent("Resources/Templates", isDirectory: true)
        let diskTemplates = AppStarterTemplateCatalog.loadTemplates(from: templatesDir)

        #expect(diskTemplates.count == 8)
        #expect(diskTemplates.map(\.id) == expectedIDs)

        // 2. Fallback to built-in JSON strings decoded via JSONDecoder when directory is absent
        let missingDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("SideClick-MissingTemplates-\(UUID().uuidString)", isDirectory: true)
        let fallbackTemplates = AppStarterTemplateCatalog.loadTemplates(from: missingDir)

        #expect(fallbackTemplates.count == 8)
        #expect(fallbackTemplates.map(\.id) == expectedIDs)
        #expect(diskTemplates == fallbackTemplates)

        // 3. Validate every template has valid metadata, localized summary, and safe remappable buttons
        for template in diskTemplates {
            #expect(!template.id.isEmpty)
            #expect(!template.name.isEmpty)
            #expect(!template.bundleIdentifiers.isEmpty)
            #expect(!template.buttonOverrides.isEmpty)
            #expect(AppRulesStringKey(rawValue: template.summaryKey) != nil)
            for buttonNumber in template.buttonOverrides.keys {
                #expect(MouseButtonLabel.isRemappable(buttonNumber))
            }
            for lang in AppLanguage.allCases {
                #expect(!template.localizedSummary(language: lang).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }

        // 4. Video editors template covers both Final Cut Pro and Premiere Pro
        let videoEditors = AppStarterTemplateCatalog.template(withID: "video-editors", in: diskTemplates)
        #expect(videoEditors != nil)
        #expect(videoEditors?.bundleIdentifiers.contains("com.apple.FinalCut") == true)
        #expect(videoEditors?.bundleIdentifiers.contains("com.adobe.PremierePro") == true)

        // 5. applyTemplate(_:to:) produces a working AppButtonProfile
        if let vscode = AppStarterTemplateCatalog.template(withID: "vscode", in: diskTemplates) {
            let appliedProfile = AppStarterTemplateCatalog.applyTemplate(vscode, to: "com.microsoft.VSCode")
            #expect(appliedProfile.bundleIdentifier == "com.microsoft.VSCode")
            #expect(appliedProfile.displayName == "Visual Studio Code")
            #expect(appliedProfile.templateId == "vscode")
            #expect(appliedProfile.buttonOverrides.count == vscode.buttonOverrides.count)

            let snapshot = AppRuleEngine.resolveSnapshot(
                bundleIdentifier: "com.microsoft.VSCode",
                globalMappings: AppConfig.defaultMappings,
                appProfiles: [appliedProfile],
                config: AppConfig()
            )
            #expect(snapshot.isGlobalFallback == false)
            #expect(snapshot.action(forButton: 2) == .systemAction(.findInPage))
            #expect(snapshot.action(forButton: 3) == .keyCombo(KeyCombo(keyCode: 27, modifiers: [.control])))
            #expect(snapshot.action(forButton: 4) == .keyCombo(KeyCombo(keyCode: 27, modifiers: [.control, .shift])))

            // Applying onto an existing profile preserves its UUID and non-conflicting overrides
            let existing = AppButtonProfile(
                bundleIdentifier: "com.microsoft.VSCode",
                displayName: "My VS Code",
                buttonOverrides: [7: .disabled]
            )
            let merged = AppStarterTemplateCatalog.applyTemplate(vscode, to: existing)
            #expect(merged.id == existing.id)
            #expect(merged.displayName == "My VS Code")
            #expect(merged.templateId == "vscode")
            #expect(merged.buttonOverrides[7] == .disabled)
            #expect(merged.buttonOverrides[2] == .custom(.systemAction(.findInPage)))
        }
    }

    // MARK: - 4. ConfigStore Corrupt Backup Recovery (US-2.1)

    @Test("ConfigStore.corruptBackupURL formats deterministic UTC ISO-like filename")
    func corruptBackupURLFormatting() throws {
        var components = DateComponents()
        components.calendar = Calendar(identifier: .iso8601)
        components.timeZone = TimeZone(secondsFromGMT: 0)
        components.year = 2026
        components.month = 12
        components.day = 18
        components.hour = 22
        components.minute = 15
        components.second = 0
        let fixedDate = try #require(components.date)

        let configURL = URL(fileURLWithPath: "/tmp/SideClick/config.json")
        let backupURL = ConfigStore.corruptBackupURL(for: configURL, date: fixedDate)
        #expect(backupURL.deletingLastPathComponent().path == "/tmp/SideClick")
        #expect(backupURL.lastPathComponent == "config.corrupt.2026-12-18T22-15-00Z.json")
    }

    @Test("ConfigStore.load backs up corrupted config.json before restoring defaults")
    func configStoreCreatesCorruptBackupBeforeFallback() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let configURL = dir.appendingPathComponent("config.json")
        let corruptPayload = Data("{ this is definitely not valid json !!! }".utf8)
        try corruptPayload.write(to: configURL)

        let store = ConfigStore(fileURL: configURL)
        let loaded = store.load()

        // Falls back to default config
        #expect(loaded.schemaVersion == AppConfig.currentSchemaVersion)
        #expect(loaded.mappings.count == AppConfig.defaultMappings.count)

        // Original corrupt file was preserved in the same directory
        let backupURL = try #require(store.lastCorruptBackupURL)
        #expect(backupURL.deletingLastPathComponent() == dir)
        #expect(backupURL.lastPathComponent.hasPrefix("config.corrupt."))
        #expect(backupURL.lastPathComponent.hasSuffix(".json"))
        #expect(FileManager.default.fileExists(atPath: backupURL.path))

        let preservedBytes = try Data(contentsOf: backupURL)
        #expect(preservedBytes == corruptPayload)

        // Subsequent load reads the freshly saved valid defaults cleanly
        let reloaded = store.load()
        #expect(reloaded.schemaVersion == AppConfig.currentSchemaVersion)
        #expect(store.lastCorruptBackupURL == nil)
    }

    // MARK: - 5. 8-Language Jargon-Free AppRulesStrings

    @Test("AppRulesStrings covers all 8 languages with non-empty, jargon-free copy")
    func appRulesStringsLocalizationAndJargonGuard() {
        #expect(AppLanguage.allCases.count == 8)

        for key in AppRulesStringKey.allCases {
            for lang in AppLanguage.allCases {
                let value = AppRulesStrings.text(key, language: lang)
                let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                #expect(!trimmed.isEmpty, "Missing AppRulesStringKey.\(key.rawValue) for \(lang.rawValue)")

                #expect(
                    !AppRulesStrings.containsBannedJargon(trimmed),
                    "Banned jargon found in AppRulesStringKey.\(key.rawValue) (\(lang.rawValue)): \(trimmed)"
                )
            }
        }

        for lang in AppLanguage.allCases {
            let customize = AppRulesStrings.customizeForApp("Figma", language: lang)
            #expect(customize.contains("Figma"))
            #expect(!customize.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            #expect(!AppRulesStrings.containsBannedJargon(customize))

            let backupNotice = AppRulesStrings.corruptBackupSavedMessage(
                filename: "config.corrupt.2026-12-18T22-15-00Z.json",
                language: lang
            )
            #expect(backupNotice.contains("config.corrupt.2026-12-18T22-15-00Z.json"))
            let noticeWithoutFilename = backupNotice
                .replacingOccurrences(of: "config.corrupt.2026-12-18T22-15-00Z.json", with: "")
            #expect(
                !AppRulesStrings.containsBannedJargon(noticeWithoutFilename),
                "Banned jargon found in corruptBackupSavedMessage (\(lang.rawValue)): \(backupNotice)"
            )
        }
    }
}
