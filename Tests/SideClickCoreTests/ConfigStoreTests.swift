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

        let data = try store.exportData(for: unsafeConfig)
        let imported = try store.importConfig(from: data)

        #expect(imported.mappings.count == 1)
        #expect(imported.mappings.first?.trigger.buttonNumber == 3)
    }
}
