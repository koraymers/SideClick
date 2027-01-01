import Carbon.HIToolbox
import Foundation
import SideClickCore
import Testing

@Suite("ConfigStore & Policy Tests")
struct ConfigStoreTests {
    private func makeTempDirectory() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("SideClickTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    @Test("Load creates default config when missing")
    func loadCreatesDefaultConfigWhenMissing() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let fileURL = dir.appendingPathComponent("config.json")
        let store = ConfigStore(fileURL: fileURL)

        let loaded = store.load()
        #expect(loaded.schemaVersion == AppConfig.currentSchemaVersion)
        #expect(loaded.isPaused == false)
        #expect(loaded.mappings.count == AppConfig.defaultMappings.count)
        #expect(loaded.scroll.smoothScrollEnabled == true)
        #expect(loaded.exceptions.mode == .blacklist)
        #expect(FileManager.default.fileExists(atPath: fileURL.path))
    }

    @Test("Save and reload preserves mappings, scroll settings, and exceptions")
    func saveAndReloadPreservesAllFields() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let fileURL = dir.appendingPathComponent("config.json")
        let store = ConfigStore(fileURL: fileURL)

        let custom = AppConfig(
            schemaVersion: AppConfig.currentSchemaVersion,
            isPaused: true,
            mappings: [
                ButtonMapping(
                    trigger: MouseTrigger(buttonNumber: 4, modifiers: [.command, .option]),
                    action: .keyCombo(KeyCombo(keyCode: UInt16(kVK_ANSI_V), modifiers: [.command])),
                    isEnabled: true,
                    note: "Yapıştır"
                ),
                ButtonMapping(
                    trigger: MouseTrigger(buttonNumber: 5),
                    action: .systemAction(.toggleSmoothScroll),
                    isEnabled: true,
                    note: "Yumuşak kaydırma aç/kapat"
                )
            ],
            scroll: ScrollConfig(
                smoothScrollEnabled: true,
                reverseScrollEnabled: true,
                reverseHorizontalEnabled: true,
                blockHorizontalEnabled: false,
                step: 42.0,
                speed: 4.5,
                duration: 2.8,
                horizontalToggleKey: .shift,
                dashKey: .option,
                dashMultiplier: 4.0,
                blockSmoothKey: .control
            ),
            exceptions: ExceptionConfig(
                mode: .blacklist,
                apps: [
                    AppException(
                        bundleIdentifier: "com.microsoft.VSCode",
                        appName: "Visual Studio Code",
                        smoothScrollEnabled: false,
                        reverseScrollEnabled: true,
                        buttonRemappingEnabled: true,
                        customStep: 20.0
                    )
                ]
            )
        )

        try store.save(custom)
        let reloaded = store.load()
        #expect(reloaded == custom)
    }

    @Test("Legacy v1 JSON without scroll/exceptions decodes cleanly with defaults")
    func legacyV1ConfigDecodesWithDefaults() throws {
        let legacyJSON = """
        {
          "schemaVersion": 1,
          "isPaused": false,
          "mappings": []
        }
        """
        let data = Data(legacyJSON.utf8)
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = ConfigStore(fileURL: dir.appendingPathComponent("config.json"))
        let imported = try store.importConfig(from: data)

        #expect(imported.schemaVersion == AppConfig.currentSchemaVersion)
        #expect(imported.scroll == ScrollConfig())
        #expect(imported.exceptions == ExceptionConfig())
    }

    @Test("EffectiveAppPolicy resolves Blacklist and Whitelist modes accurately")
    func effectiveAppPolicyBlacklistAndWhitelist() {
        let codeException = AppException(
            bundleIdentifier: "com.microsoft.VSCode",
            appName: "VS Code",
            smoothScrollEnabled: false,
            reverseScrollEnabled: true,
            buttonRemappingEnabled: false,
            customStep: 18.0
        )

        let blacklistConfig = AppConfig(
            isPaused: false,
            scroll: ScrollConfig(smoothScrollEnabled: true, reverseScrollEnabled: true, step: 35.0),
            exceptions: ExceptionConfig(mode: .blacklist, apps: [codeException])
        )

        let vsCodePolicy = EffectiveAppPolicy.resolve(bundleIdentifier: "com.microsoft.VSCode", config: blacklistConfig)
        #expect(vsCodePolicy.smoothScrollEnabled == false)
        #expect(vsCodePolicy.reverseScrollEnabled == true)
        #expect(vsCodePolicy.buttonRemappingEnabled == false)
        #expect(vsCodePolicy.step == 18.0)

        let safariPolicy = EffectiveAppPolicy.resolve(bundleIdentifier: "com.apple.Safari", config: blacklistConfig)
        #expect(safariPolicy.smoothScrollEnabled == true)
        #expect(safariPolicy.buttonRemappingEnabled == true)
        #expect(safariPolicy.step == 35.0)

        var whitelistConfig = blacklistConfig
        whitelistConfig.exceptions.mode = .whitelist

        let safariWhitelistPolicy = EffectiveAppPolicy.resolve(bundleIdentifier: "com.apple.Safari", config: whitelistConfig)
        #expect(safariWhitelistPolicy.smoothScrollEnabled == false)
        #expect(safariWhitelistPolicy.reverseScrollEnabled == false)
        #expect(safariWhitelistPolicy.buttonRemappingEnabled == false)
    }

    @Test("Import filters out protected left and right buttons")
    func importFiltersOutProtectedLeftAndRightButtons() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let fileURL = dir.appendingPathComponent("config.json")
        let store = ConfigStore(fileURL: fileURL)

        let unsafeConfig = AppConfig(
            isPaused: false,
            mappings: [
                ButtonMapping(trigger: MouseTrigger(buttonNumber: 0), action: .disabled),
                ButtonMapping(trigger: MouseTrigger(buttonNumber: 1), action: .disabled),
                ButtonMapping(trigger: MouseTrigger(buttonNumber: 3), action: .systemAction(.navigateBack))
            ]
        )

        let data = try JSONEncoder().encode(unsafeConfig)
        let imported = try store.importConfig(from: data)

        #expect(imported.mappings.count == 1)
        #expect(imported.mappings.first?.trigger.buttonNumber == 3)
    }

    @Test("Import and load clamp extreme numeric config fields and cap collection sizes")
    func importClampsExtremeNumericsAndCapsCollections() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = ConfigStore(fileURL: dir.appendingPathComponent("config.json"))

        let longNote = String(repeating: "A", count: 1200)
        var manyMappings: [ButtonMapping] = [
            ButtonMapping(trigger: MouseTrigger(buttonNumber: 0), action: .disabled)
        ]
        for idx in 0..<320 {
            manyMappings.append(ButtonMapping(trigger: MouseTrigger(buttonNumber: 3), action: .systemAction(.copy), note: idx == 0 ? longNote : ""))
        }

        var manyApps: [AppException] = [
            AppException(bundleIdentifier: "com.example.dup", appName: "First", customStep: 1e30, customSpeed: -50.0, customDuration: 999.0),
            AppException(bundleIdentifier: "com.example.dup", appName: "Duplicate", customStep: 50.0)
        ]
        for idx in 0..<320 {
            manyApps.append(AppException(bundleIdentifier: "com.example.app.\(idx)", appName: "App \(idx)"))
        }

        let crafted = AppConfig(
            isPaused: false,
            mappings: manyMappings,
            scroll: ScrollConfig(step: 1e30, speed: -99.0, duration: 1e10, dashMultiplier: 1e30),
            exceptions: ExceptionConfig(mode: .blacklist, apps: manyApps),
            theme: ThemeConfig(glassIntensity: 1e30)
        )

        let raw = try JSONEncoder().encode(crafted)
        let imported = try store.importConfig(from: raw)

        #expect(imported.theme.glassIntensity == 1.0)
        #expect(imported.scroll.step == 100.0)
        #expect(imported.scroll.speed == 1.0)
        #expect(imported.scroll.duration == 5.0)
        #expect(imported.scroll.dashMultiplier == 8.0)
        #expect(imported.mappings.count == ConfigStore.maxMappingsCount)
        #expect(imported.mappings.first?.note.count == ConfigStore.maxStringLength)
        #expect(imported.exceptions.apps.count == ConfigStore.maxExceptionsCount)
        #expect(imported.exceptions.apps.first?.customStep == 100.0)
        #expect(imported.exceptions.apps.first?.customSpeed == 1.0)
        #expect(imported.exceptions.apps.first?.customDuration == 5.0)
    }

    @Test("Import and bounded reader reject oversized payloads and non-regular files")
    func importRejectsOversizedAndNonRegularFiles() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = ConfigStore(fileURL: dir.appendingPathComponent("config.json"))

        let oversizedData = Data(repeating: 0x20, count: ConfigStore.maxConfigFileBytes + 1)
        #expect(throws: ConfigStoreError.fileTooLarge(maxBytes: ConfigStore.maxConfigFileBytes)) {
            _ = try store.importConfig(from: oversizedData)
        }

        let oversizedFile = dir.appendingPathComponent("huge.json")
        try oversizedData.write(to: oversizedFile)
        #expect(throws: ConfigStoreError.fileTooLarge(maxBytes: ConfigStore.maxConfigFileBytes)) {
            _ = try store.readBoundedData(from: oversizedFile)
        }

        #expect(throws: ConfigStoreError.fileNotRegular) {
            _ = try store.readBoundedData(from: dir)
        }
    }

    @Test("ScrollEngine safeInt32 and transformTick never trap on extreme values")
    func scrollEngineSafeBoundsOnExtremeValues() {
        #expect(ScrollEngine.safeInt32(.infinity) == 0)
        #expect(ScrollEngine.safeInt32(.nan) == 0)
        #expect(ScrollEngine.safeInt32(1e30) == 10_000)
        #expect(ScrollEngine.safeInt32(-1e30) == -10_000)

        let stepNaN = ScrollEngine.computeSmoothingStep(remaining: .nan, duration: .infinity)
        #expect(stepNaN.emit == 0.0 && stepNaN.nextRemaining == 0.0)

        let extremeScroll = ScrollConfig(smoothScrollEnabled: false, reverseScrollEnabled: true, dashKey: .option, dashMultiplier: 1e30)
        let policy = EffectiveAppPolicy.resolve(bundleIdentifier: nil, config: AppConfig(scroll: extremeScroll))
        let tick = ScrollTickInput(rawLineY: 1e20, rawLineX: -1e20, isContinuous: false, modifiers: [.option])
        let decision = ScrollEngine.transformTick(tick, scrollConfig: extremeScroll, policy: policy)
        #expect(decision == .emitDirectLine(deltaY: -10_000, deltaX: -10_000, isDashActive: true, isHorizontalToggled: false))
    }

    @Test("readBoundedData enforces the 1 MiB default and the 2 MiB backup limit at exact boundaries")
    func readBoundedDataHonorsExactLimits() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = ConfigStore(fileURL: dir.appendingPathComponent("config.json"))
        let configLimit = 1_048_576
        let backupLimit = 2_097_152
        #expect(ConfigStore.maxConfigFileBytes == configLimit)
        #expect(SideClickBackupEnvelope.maxBackupBytes == backupLimit)

        func makeFile(bytes: Int) throws -> URL {
            let url = dir.appendingPathComponent("sized-\(bytes).json")
            try Data(repeating: 0x20, count: bytes).write(to: url)
            return url
        }

        let atConfigLimit = try makeFile(bytes: configLimit)
        let overConfigLimit = try makeFile(bytes: configLimit + 1)
        let atBackupLimit = try makeFile(bytes: backupLimit)
        let overBackupLimit = try makeFile(bytes: backupLimit + 1)

        // Default limit
        #expect(try store.readBoundedData(from: atConfigLimit).count == configLimit)
        #expect(throws: ConfigStoreError.fileTooLarge(maxBytes: configLimit)) {
            _ = try store.readBoundedData(from: overConfigLimit)
        }

        // Backup limit
        #expect(try store.readBoundedData(from: overConfigLimit, maxBytes: backupLimit).count == configLimit + 1)
        #expect(try store.readBoundedData(from: atBackupLimit, maxBytes: backupLimit).count == backupLimit)
        #expect(throws: ConfigStoreError.fileTooLarge(maxBytes: backupLimit)) {
            _ = try store.readBoundedData(from: overBackupLimit, maxBytes: backupLimit)
        }

        // A larger limit never relaxes the regular-file check.
        #expect(throws: ConfigStoreError.fileNotRegular) {
            _ = try store.readBoundedData(from: dir, maxBytes: backupLimit)
        }
    }

    @Test("ShortcutCaptureSession refuses capture when inactive or Secure Event Input is active")
    func shortcutCaptureSecurityGuards() {
        #expect(ShortcutCaptureSession.shouldAcceptCapture(isAppActive: true, isSecureInputEnabled: false) == true)
        #expect(ShortcutCaptureSession.shouldAcceptCapture(isAppActive: false, isSecureInputEnabled: false) == false)
        #expect(ShortcutCaptureSession.shouldAcceptCapture(isAppActive: true, isSecureInputEnabled: true) == false)

        let inactiveSession = ShortcutCaptureSession(isActiveAppCheck: { false }, isSecureInputCheck: { false })
        #expect(inactiveSession.start() == false)

        let secureInputSession = ShortcutCaptureSession(isActiveAppCheck: { true }, isSecureInputCheck: { true })
        #expect(secureInputSession.start() == false)
    }
}
