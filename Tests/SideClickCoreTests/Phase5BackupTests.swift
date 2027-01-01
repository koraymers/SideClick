import Foundation
import SideClickCore
import Testing

@Suite("Phase 5 Full Backup & Selective Export/Import (US-12.1) Tests")
struct Phase5BackupTests {
    private static let bannedTechnicalSubstrings: [String] = [
        "hid++",
        "iohidmanager",
        "cgevent",
        "event tap",
        "eventtap",
        "delta",
        "bundle id",
        "bundleid",
        "quartz",
        "iokit",
        "applescript",
        "json"
    ]

    private static let bannedTechnicalAcronyms: [String] = [
        "pid",
        "tcc",
        "spi"
    ]

    // MARK: - Full & Selective Round-Trip Tests

    @Test("Full backup exports, inspects, and applies cleanly while enforcing clipboard/downloads opt-in safety")
    func fullBackupRoundTripAndPrivacyOptInSafety() throws {
        let exportedAt = Date(timeIntervalSince1970: 1_797_620_000)

        var source = AppConfig()
        source.osdHudEnabled = false
        source.mappings = [
            ButtonMapping(
                trigger: MouseTrigger(buttonNumber: 3),
                action: .systemAction(.copy),
                isEnabled: true,
                note: "Quick Copy"
            )
        ]
        source.appButtonProfiles = [
            AppButtonProfile(
                bundleIdentifier: "com.apple.Safari",
                displayName: "Safari",
                buttonOverrides: [
                    3: .custom(.systemAction(.previousTab)),
                    4: .custom(.systemAction(.nextTab))
                ]
            )
        ]
        source.gestures = GestureConfig(
            isEnabled: true,
            showCompassHUD: true,
            showMotionTrail: true,
            bindings: [.spacesPreset]
        )
        source.macros = MacroConfig(
            isEnabled: true,
            macros: [
                MacroDefinition(
                    name: "Copy & Switch",
                    steps: [
                        .builtInAction(.copy),
                        .wait(milliseconds: 150),
                        .builtInAction(.switchApp)
                    ]
                )
            ]
        )
        // Enable local-only privacy opt-ins on the source config to verify import resets them safely.
        source.appWheelDynamicModes = AppWheelDynamicModesConfig(
            clipboardRingEnabled: true,
            clipboardAutoPaste: true,
            clipboardMaxItems: 10,
            downloadsRingEnabled: true,
            downloadsMaxItems: 6
        )
        source.radialLauncher.sourceMode = .clipboard

        let data = try SideClickBackupCodec.exportBackup(
            from: source,
            scope: .fullBackup,
            appVersion: "1.2.0",
            exportedAt: exportedAt
        )

        let inspection = try SideClickBackupCodec.inspectImport(from: data)
        #expect(inspection.envelope.formatVersion == SideClickBackupEnvelope.currentFormatVersion)
        #expect(inspection.envelope.appVersion == "1.2.0")
        #expect(inspection.envelope.scope == .fullBackup)
        #expect(inspection.envelope.exportedAt == exportedAt)
        #expect(inspection.envelope.config != nil)
        #expect(inspection.envelope.appProfiles == nil)
        #expect(inspection.envelope.gestures == nil)
        #expect(inspection.envelope.macros == nil)
        #expect(inspection.dangerousFindings.isEmpty)
        #expect(inspection.requiresExplicitConfirmation == false)

        let current = AppConfig()
        let imported = try SideClickBackupCodec.applyImport(
            inspection,
            onto: current,
            userConfirmedDangerousActions: false
        )

        #expect(imported.osdHudEnabled == false)
        #expect(imported.mappings == source.mappings)
        #expect(imported.appButtonProfiles == source.appButtonProfiles)
        #expect(imported.gestures == source.gestures)
        #expect(imported.macros == source.macros)
        // Privacy opt-in safety: imported config must NEVER auto-enable clipboard/downloads access.
        #expect(imported.appWheelDynamicModes.clipboardRingEnabled == false)
        #expect(imported.appWheelDynamicModes.clipboardAutoPaste == false)
        #expect(imported.appWheelDynamicModes.downloadsRingEnabled == false)
        #expect(imported.appWheelDynamicModes.clipboardMaxItems == 10)
        #expect(imported.appWheelDynamicModes.downloadsMaxItems == 6)
        #expect(imported.radialLauncher.sourceMode == .customItems)
    }

    @Test("Selective export (.appProfilesOnly, .gesturesOnly, .macrosOnly) round-trips and updates only its scoped section")
    func selectiveExportsRoundTripCleanly() throws {
        let profile = AppButtonProfile(
            bundleIdentifier: "com.microsoft.VSCode",
            displayName: "VS Code",
            buttonOverrides: [
                3: .custom(.systemAction(.navigateBack)),
                4: .disabled
            ],
            templateId: "vscode"
        )
        let gestureConfig = GestureConfig(
            isEnabled: true,
            showCompassHUD: true,
            showMotionTrail: false,
            bindings: [.browserPreset],
            autoScrollEnabled: true,
            autoScrollButtonNumber: 2,
            autoScrollSensitivity: 1.5
        )
        let macroConfig = MacroConfig(
            isEnabled: true,
            macros: [
                MacroDefinition(
                    name: "Quick Save",
                    steps: [
                        .builtInAction(.save),
                        .wait(milliseconds: 120)
                    ]
                )
            ]
        )

        var source = AppConfig()
        source.appButtonProfiles = [profile]
        source.gestures = gestureConfig
        source.macros = macroConfig

        var baseline = AppConfig()
        baseline.osdHudEnabled = false
        baseline.scroll.reverseScrollEnabled = true

        // 1. Per-App Profiles Only
        let profilesData = try SideClickBackupCodec.exportBackup(from: source, scope: .appProfilesOnly)
        let profilesInspection = try SideClickBackupCodec.inspectImport(from: profilesData)
        #expect(profilesInspection.envelope.scope == .appProfilesOnly)
        #expect(profilesInspection.envelope.config == nil)
        #expect(profilesInspection.envelope.appProfiles == [profile])
        #expect(profilesInspection.envelope.gestures == nil)
        #expect(profilesInspection.envelope.macros == nil)
        #expect(profilesInspection.requiresExplicitConfirmation == false)

        let mergedProfiles = try SideClickBackupCodec.applyImport(
            profilesInspection,
            onto: baseline,
            userConfirmedDangerousActions: false
        )
        #expect(mergedProfiles.appButtonProfiles == [profile])
        #expect(mergedProfiles.gestures == baseline.gestures)
        #expect(mergedProfiles.macros == baseline.macros)
        #expect(mergedProfiles.osdHudEnabled == false)
        #expect(mergedProfiles.scroll.reverseScrollEnabled == true)

        // 2. Gestures Only
        let gesturesData = try SideClickBackupCodec.exportBackup(from: source, scope: .gesturesOnly)
        let gesturesInspection = try SideClickBackupCodec.inspectImport(from: gesturesData)
        #expect(gesturesInspection.envelope.scope == .gesturesOnly)
        #expect(gesturesInspection.envelope.config == nil)
        #expect(gesturesInspection.envelope.appProfiles == nil)
        #expect(gesturesInspection.envelope.gestures == gestureConfig)
        #expect(gesturesInspection.envelope.macros == nil)

        let mergedGestures = try SideClickBackupCodec.applyImport(
            gesturesInspection,
            onto: baseline,
            userConfirmedDangerousActions: false
        )
        #expect(mergedGestures.gestures == gestureConfig)
        #expect(mergedGestures.appButtonProfiles == baseline.appButtonProfiles)
        #expect(mergedGestures.macros == baseline.macros)
        #expect(mergedGestures.scroll.reverseScrollEnabled == true)

        // 3. Macros Only
        let macrosData = try SideClickBackupCodec.exportBackup(from: source, scope: .macrosOnly)
        let macrosInspection = try SideClickBackupCodec.inspectImport(from: macrosData)
        #expect(macrosInspection.envelope.scope == .macrosOnly)
        #expect(macrosInspection.envelope.config == nil)
        #expect(macrosInspection.envelope.appProfiles == nil)
        #expect(macrosInspection.envelope.gestures == nil)
        #expect(macrosInspection.envelope.macros == macroConfig)

        let mergedMacros = try SideClickBackupCodec.applyImport(
            macrosInspection,
            onto: baseline,
            userConfirmedDangerousActions: false
        )
        #expect(mergedMacros.macros == macroConfig)
        #expect(mergedMacros.appButtonProfiles == baseline.appButtonProfiles)
        #expect(mergedMacros.gestures == baseline.gestures)
        #expect(mergedMacros.osdHudEnabled == false)
    }

    // MARK: - Privacy Guarantee Tests

    @Test("Exported backup JSON never includes clipboard history or downloads history fields")
    func exportedBackupNeverContainsHistoryFields() throws {
        var config = AppConfig()
        config.appWheelDynamicModes.clipboardRingEnabled = true
        config.appWheelDynamicModes.downloadsRingEnabled = true

        for scope in BackupExportScope.allCases {
            let data = try SideClickBackupCodec.exportBackup(from: config, scope: scope)
            let jsonObject = try JSONSerialization.jsonObject(with: data, options: [])
            let allKeys = Self.collectAllJSONKeys(from: jsonObject).map { $0.lowercased() }

            let forbiddenHistoryKeys: [String] = [
                "clipboardhistory",
                "clipboardentries",
                "clipboarditems",
                "pasteboardhistory",
                "downloadshistory",
                "downloadsentries",
                "recentdownloads",
                "downloadsitems"
            ]

            for forbidden in forbiddenHistoryKeys {
                #expect(!allKeys.contains(forbidden), "Backup scope \(scope.rawValue) must never export key '\(forbidden)'")
            }
        }
    }

    // MARK: - Dangerous Action Detection & Confirmation Gate Tests

    @Test("inspectImport detects Force Quit, Lock Screen, and Type Text across mappings, profiles, gestures, and macros without executing anything")
    func inspectImportDetectsAllDangerousActions() throws {
        var config = AppConfig()
        config.mappings = [
            ButtonMapping(
                trigger: MouseTrigger(buttonNumber: 3),
                action: .systemAction(.forceQuit),
                isEnabled: true,
                note: "Emergency Quit"
            )
        ]
        config.appButtonProfiles = [
            AppButtonProfile(
                bundleIdentifier: "com.apple.Finder",
                displayName: "Finder",
                buttonOverrides: [
                    4: .custom(.systemAction(.lockScreen))
                ]
            )
        ]
        config.gestures = GestureConfig(
            isEnabled: true,
            bindings: [
                GestureBinding(
                    buttonNumber: 2,
                    directions: [.up: .systemAction(.forceQuit)],
                    wheelDownAction: .systemAction(.lockScreen),
                    isEnabled: true
                )
            ]
        )
        config.macros = MacroConfig(
            isEnabled: true,
            macros: [
                MacroDefinition(
                    name: "Snippet & Lock",
                    steps: [
                        .typeText("Hello from SideClick"),
                        .wait(milliseconds: 100),
                        .builtInAction(.lockScreen),
                        .builtInAction(.forceQuit)
                    ]
                )
            ]
        )

        let data = try SideClickBackupCodec.exportBackup(from: config, scope: .fullBackup)
        let inspection = try SideClickBackupCodec.inspectImport(from: data)

        #expect(inspection.requiresExplicitConfirmation == true)
        let kinds = Set(inspection.dangerousFindings.map(\.kind))
        #expect(kinds == Set([.forceQuit, .lockScreen, .typeText]))
        #expect(inspection.dangerousFindings.count == 7)
        #expect(Set(inspection.dangerousFindings.map(\.id)).count == inspection.dangerousFindings.count)

        // Verify selective scopes also detect their respective dangerous actions
        let profilesData = try SideClickBackupCodec.exportBackup(from: config, scope: .appProfilesOnly)
        let profilesInspection = try SideClickBackupCodec.inspectImport(from: profilesData)
        #expect(profilesInspection.requiresExplicitConfirmation == true)
        #expect(profilesInspection.dangerousFindings.map(\.kind) == [.lockScreen])

        let gesturesData = try SideClickBackupCodec.exportBackup(from: config, scope: .gesturesOnly)
        let gesturesInspection = try SideClickBackupCodec.inspectImport(from: gesturesData)
        #expect(gesturesInspection.requiresExplicitConfirmation == true)
        #expect(Set(gesturesInspection.dangerousFindings.map(\.kind)) == Set([.forceQuit, .lockScreen]))

        let macrosData = try SideClickBackupCodec.exportBackup(from: config, scope: .macrosOnly)
        let macrosInspection = try SideClickBackupCodec.inspectImport(from: macrosData)
        #expect(macrosInspection.requiresExplicitConfirmation == true)
        #expect(Set(macrosInspection.dangerousFindings.map(\.kind)) == Set([.typeText, .lockScreen, .forceQuit]))
    }

    @Test("applyImport refuses unconfirmed dangerous backups and applies cleanly once explicitly confirmed")
    func applyImportEnforcesDangerousActionConfirmation() throws {
        var dangerousSource = AppConfig()
        dangerousSource.macros = MacroConfig(
            isEnabled: true,
            macros: [
                MacroDefinition(
                    name: "Type Signature",
                    steps: [.typeText("Best regards, SideClick")]
                )
            ]
        )

        let data = try SideClickBackupCodec.exportBackup(from: dangerousSource, scope: .macrosOnly)
        let inspection = try SideClickBackupCodec.inspectImport(from: data)
        #expect(inspection.requiresExplicitConfirmation == true)

        let current = AppConfig()

        // Must refuse when not confirmed
        #expect(throws: SideClickBackupError.dangerousActionsConfirmationRequired) {
            _ = try SideClickBackupCodec.applyImport(
                inspection,
                onto: current,
                userConfirmedDangerousActions: false
            )
        }

        // Defense-in-depth: tampered inspection with empty findings must STILL be rejected
        let tamperedInspection = BackupImportInspection(
            envelope: inspection.envelope,
            dangerousFindings: []
        )
        #expect(throws: SideClickBackupError.dangerousActionsConfirmationRequired) {
            _ = try SideClickBackupCodec.applyImport(
                tamperedInspection,
                onto: current,
                userConfirmedDangerousActions: false
            )
        }

        // Must apply cleanly when explicitly confirmed
        let applied = try SideClickBackupCodec.applyImport(
            inspection,
            onto: current,
            userConfirmedDangerousActions: true
        )
        #expect(applied.macros == dangerousSource.macros)
    }

    // MARK: - Size, Format Version & Structural Validation Tests

    @Test("applyImport rejects backups whose merged settings could not be reloaded after saving", arguments: [
        BackupExportScope.fullBackup, .macrosOnly
    ])
    func applyImportRejectsSettingsAboveStorageLimit(scope: BackupExportScope) throws {
        func makeConfig(macroCount: Int) -> AppConfig {
            let text = String(repeating: "a", count: MacroStepKind.maxTypeTextLength)
            var config = AppConfig()
            config.macros = MacroConfig(
                isEnabled: true,
                macros: (0..<macroCount).map { index in
                    MacroDefinition(
                        name: "Macro \(index)",
                        steps: (0..<MacroDefinition.maxSteps).map { _ in MacroStepItem(kind: .typeText(text)) }
                    )
                }
            )
            return config
        }

        // Valid as a backup (<= 2 MiB), but above the 1 MiB settings file limit once merged.
        let oversized = try SideClickBackupCodec.exportBackup(from: makeConfig(macroCount: 44), scope: scope)
        #expect(oversized.count > ConfigStore.maxConfigFileBytes)
        let oversizedInspection = try SideClickBackupCodec.inspectImport(from: oversized)
        #expect(throws: SideClickBackupError.fileTooLarge) {
            _ = try SideClickBackupCodec.applyImport(
                oversizedInspection,
                onto: AppConfig(),
                userConfirmedDangerousActions: true
            )
        }

        // Large settings below the limit still import and survive a save and reload.
        let accepted = try SideClickBackupCodec.exportBackup(from: makeConfig(macroCount: 20), scope: scope)
        let applied = try SideClickBackupCodec.applyImport(
            SideClickBackupCodec.inspectImport(from: accepted),
            onto: AppConfig(),
            userConfirmedDangerousActions: true
        )
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = ConfigStore(fileURL: dir.appendingPathComponent("config.json"))
        try store.save(applied)
        #expect(store.load() == applied)
        #expect(store.lastCorruptBackupURL == nil)
    }

    @Test("inspectImport rejects oversized (> 2 MB), future-version, invalid, and missing-payload envelopes")
    func validationRejectsUnsafeEnvelopes() throws {
        // 1. Oversized (> 2 MB)
        let oversized = Data(repeating: 0x20, count: SideClickBackupEnvelope.maxBackupBytes + 1)
        #expect(throws: SideClickBackupError.fileTooLarge) {
            _ = try SideClickBackupCodec.inspectImport(from: oversized)
        }

        // 2. Future format version (even with unknown future schema fields)
        let futureVersionJSON = Data("""
        {
          "formatVersion": 99,
          "exportedAt": "2030-01-01T00:00:00Z",
          "appVersion": "9.0.0",
          "scope": "futureScopeV99"
        }
        """.utf8)
        #expect(throws: SideClickBackupError.unsupportedFormatVersion(99)) {
            _ = try SideClickBackupCodec.inspectImport(from: futureVersionJSON)
        }

        // 3. Invalid zero/negative format version
        let zeroVersionJSON = Data("""
        {
          "formatVersion": 0,
          "exportedAt": "2026-01-01T00:00:00Z",
          "appVersion": "1.2.0",
          "scope": "fullBackup"
        }
        """.utf8)
        #expect(throws: SideClickBackupError.unsupportedFormatVersion(0)) {
            _ = try SideClickBackupCodec.inspectImport(from: zeroVersionJSON)
        }

        // 4. Malformed / empty data
        #expect(throws: SideClickBackupError.invalidData) {
            _ = try SideClickBackupCodec.inspectImport(from: Data())
        }
        #expect(throws: SideClickBackupError.invalidData) {
            _ = try SideClickBackupCodec.inspectImport(from: Data("not-valid-json".utf8))
        }

        // 5. Missing payload for declared scope
        let missingMacrosPayload = Data("""
        {
          "formatVersion": 1,
          "exportedAt": "2026-12-18T19:56:18Z",
          "appVersion": "1.2.0",
          "scope": "macrosOnly"
        }
        """.utf8)
        #expect(throws: SideClickBackupError.missingPayloadForScope) {
            _ = try SideClickBackupCodec.inspectImport(from: missingMacrosPayload)
        }
    }

    // MARK: - 8-Language Jargon-Free Localization Tests

    @Test("BackupStrings provides non-empty, jargon-free translations across all 8 supported languages")
    func backupStringsEightLanguageAndJargonGuard() {
        #expect(AppLanguage.allCases.count == 8)

        // Verify required English copy verbatim
        #expect(BackupStrings.text(.exportFullBackup, language: .english) == "Export Full Backup")
        #expect(BackupStrings.text(.selectiveExport, language: .english) == "Selective Export")
        #expect(BackupStrings.text(.importBackup, language: .english) == "Import Backup")
        #expect(BackupStrings.text(.scopeFullSettingsBackup, language: .english) == "Full Settings Backup")
        #expect(BackupStrings.text(.scopeAppProfilesOnly, language: .english) == "Per-App Profiles Only")
        #expect(BackupStrings.text(.scopeGesturesOnly, language: .english) == "Gestures Only")
        #expect(BackupStrings.text(.scopeMacrosOnly, language: .english) == "Macros Only")
        #expect(BackupStrings.text(.reviewSensitiveActionsTitle, language: .english) == "Review Sensitive Actions Before Importing")
        #expect(BackupStrings.text(.reviewSensitiveActionsMessage, language: .english) == "This backup includes actions that can type text, lock your screen, or force quit apps. Review before importing.")
        #expect(BackupStrings.text(.importAnyway, language: .english) == "Import Anyway")
        #expect(BackupStrings.text(.cancelImport, language: .english) == "Cancel Import")
        #expect(BackupStrings.text(.privacyHistoryExcludedNote, language: .english) == "Clipboard and Downloads history are never included in backups.")
        #expect(BackupStrings.text(.backupImportedSuccessfully, language: .english) == "Backup Imported Successfully")
        #expect(BackupStrings.text(.invalidBackupFile, language: .english) == "Invalid Backup File")

        for language in AppLanguage.allCases {
            for key in BackupStringKey.allCases {
                let text = BackupStrings.text(key, language: language)
                let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
                #expect(!trimmed.isEmpty, "Missing translation for \(key.rawValue) in \(language.rawValue)")

                let lowercased = trimmed.lowercased()
                for banned in Self.bannedTechnicalSubstrings {
                    #expect(
                        !lowercased.contains(banned),
                        "Banned jargon '\(banned)' found in \(key.rawValue) (\(language.rawValue)): \(trimmed)"
                    )
                }

                let tokens = lowercased.split { !$0.isLetter && !$0.isNumber }.map(String.init)
                for acronym in Self.bannedTechnicalAcronyms {
                    #expect(
                        !tokens.contains(acronym),
                        "Banned technical acronym '\(acronym)' found in \(key.rawValue) (\(language.rawValue)): \(trimmed)"
                    )
                }
            }

            // Ensure scope and dangerous action titles also resolve cleanly in all 8 languages
            for scope in BackupExportScope.allCases {
                #expect(!scope.localizedTitle(language: language).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            for kind in DangerousActionKind.allCases {
                #expect(!kind.localizedTitle(language: language).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }

    // MARK: - Helpers

    private static func collectAllJSONKeys(from value: Any) -> [String] {
        var keys: [String] = []
        if let dict = value as? [String: Any] {
            for (k, v) in dict {
                keys.append(k)
                keys.append(contentsOf: collectAllJSONKeys(from: v))
            }
        } else if let array = value as? [Any] {
            for element in array {
                keys.append(contentsOf: collectAllJSONKeys(from: element))
            }
        }
        return keys
    }
}
