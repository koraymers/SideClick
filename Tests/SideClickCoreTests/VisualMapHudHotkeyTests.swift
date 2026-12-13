import Carbon.HIToolbox
import Foundation
import SideClickCore
import Testing

@Suite("Visual Mouse Map, Mini OSD HUD & Global Pause Hotkey Tests")
struct VisualMapHudHotkeyTests {
    @Test("VisualMouseMapModel resolves button priority, variants, live extras, and ignores protected buttons")
    func visualMouseMapResolution() {
        let m4Disabled = ButtonMapping(
            trigger: MouseTrigger(buttonNumber: 3),
            action: .systemAction(.copy),
            isEnabled: false
        )
        let m4Modifier = ButtonMapping(
            trigger: MouseTrigger(buttonNumber: 3, modifiers: [.command]),
            action: .systemAction(.paste),
            isEnabled: true
        )
        let m5Plain = ButtonMapping(
            trigger: MouseTrigger(buttonNumber: 4),
            action: .systemAction(.navigateForward),
            isEnabled: true
        )
        let m5Mod = ButtonMapping(
            trigger: MouseTrigger(buttonNumber: 4, modifiers: [.shift]),
            action: .systemAction(.mediaNext),
            isEnabled: true
        )
        let extraButton6 = ButtonMapping(
            trigger: MouseTrigger(buttonNumber: 6),
            action: .systemAction(.missionControl),
            isEnabled: true
        )
        let unsafeLeft = ButtonMapping(
            trigger: MouseTrigger(buttonNumber: 0),
            action: .disabled,
            isEnabled: true
        )

        let model = VisualMouseMapModel.build(
            from: [m4Disabled, m4Modifier, m5Plain, m5Mod, extraButton6, unsafeLeft],
            livePressedButtons: [0, 1, 8, 32]
        )

        // M3 (button 2) atanmamış
        #expect(!model.middleButton.isAssigned)
        #expect(model.middleButton.shortBadge == "M3")

        // M4 (button 3): etkin modifier kuralı pasif plain kurala tercih edilir
        #expect(model.sideBackButton.primaryMapping?.id == m4Modifier.id)
        #expect(model.sideBackButton.totalBindingsCount == 2)
        #expect(model.sideBackButton.activeBindingsCount == 1)
        #expect(model.sideBackButton.additionalVariantsCount == 1)

        // M5 (button 4): etkin plain kural tercih edilir
        #expect(model.sideForwardButton.primaryMapping?.id == m5Plain.id)
        #expect(model.sideForwardButton.totalBindingsCount == 2)
        #expect(model.sideForwardButton.activeBindingsCount == 2)

        // Ekstra butonlar: yalnızca 6 (atanmış) ve 8 (canlı basılan) sıralı olarak yer alır; 0, 1, 32 elenir
        #expect(model.extraButtons.map(\.buttonNumber) == [6, 8])
        #expect(model.extraButtons[0].isAssigned)
        #expect(!model.extraButtons[1].isAssigned)
    }

    @Test("OSDHudNotification builders localize across all 6 languages and clamp duration")
    func osdHudNotificationsAndBounds() {
        for lang in AppLanguage.allCases {
            let smoothOn = OSDHudNotification.smoothScrollToggled(enabled: true, language: lang)
            let smoothOff = OSDHudNotification.smoothScrollToggled(enabled: false, language: lang)
            let revOn = OSDHudNotification.reverseScrollToggled(enabled: true, language: lang)
            let scrollPreset = OSDHudNotification.scrollPresetApplied(.iphoneWeighted, language: lang)
            let mappingPreset = OSDHudNotification.mappingPresetApplied(.productivityDeveloper, language: lang)
            let paused = OSDHudNotification.pauseStateChanged(isPaused: true, language: lang)
            let resumed = OSDHudNotification.pauseStateChanged(isPaused: false, language: lang)

            #expect(!smoothOn.title.isEmpty && smoothOn.tone == .positive)
            #expect(!smoothOff.title.isEmpty && smoothOff.tone == .neutral)
            #expect(!revOn.title.isEmpty && revOn.tone == .accent)
            #expect(!scrollPreset.title.isEmpty && !(scrollPreset.subtitle ?? "").isEmpty)
            #expect(!mappingPreset.title.isEmpty && !(mappingPreset.subtitle ?? "").isEmpty)
            #expect(!paused.title.isEmpty && paused.tone == .warning)
            #expect(!resumed.title.isEmpty && resumed.tone == .positive)
        }

        let nanDuration = OSDHudNotification(symbolName: "star", title: "Test", durationSeconds: .nan)
        let hugeDuration = OSDHudNotification(symbolName: "star", title: "Test", durationSeconds: 999)
        let tinyDuration = OSDHudNotification(symbolName: "star", title: "Test", durationSeconds: -5)
        #expect(nanDuration.durationSeconds == 1.05)
        #expect(hugeDuration.durationSeconds == 3.0)
        #expect(tinyDuration.durationSeconds == 0.4)
    }

    @Test("GlobalHotkeyManager validates combos and maps Carbon modifier masks accurately")
    func globalHotkeyValidationAndMasks() {
        let validCombo = KeyCombo(keyCode: UInt16(kVK_ANSI_P), modifiers: [.control, .option, .command])
        #expect(GlobalHotkeyManager.isValidGlobalHotkey(validCombo))

        let noModifier = KeyCombo(keyCode: UInt16(kVK_ANSI_A), modifiers: [])
        #expect(!GlobalHotkeyManager.isValidGlobalHotkey(noModifier))

        let modifierKeyOnly = KeyCombo(keyCode: UInt16(kVK_Command), modifiers: [.command])
        #expect(!GlobalHotkeyManager.isValidGlobalHotkey(modifierKeyOnly))

        let expectedMask = UInt32(cmdKey | shiftKey | optionKey | controlKey)
        #expect(GlobalHotkeyManager.carbonModifierMask(from: [.command, .shift, .option, .control]) == expectedMask)
        #expect(GlobalHotkeyManager.carbonModifierMask(from: []) == 0)
    }

    @Test("AppConfig v4 persists osdHudEnabled/pauseHotkey and sanitizes invalid pause hotkeys on import")
    func configStorePauseHotkeyAndHudSanitization() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("sideclick-v4-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = ConfigStore(fileURL: dir.appendingPathComponent("config.json"))

        // 1. Geçerli özel pauseHotkey + osdHudEnabled = false round-trip
        let customHotkey = KeyCombo(keyCode: UInt16(kVK_F6), modifiers: [.option, .command])
        let custom = AppConfig(osdHudEnabled: false, pauseHotkey: customHotkey)
        try store.save(custom)
        let loaded = store.load()
        #expect(loaded.osdHudEnabled == false)
        #expect(loaded.pauseHotkey == customHotkey)

        // 2. Explicit nil pauseHotkey (kısayol temizlendiğinde default'a geri dönmez)
        let cleared = AppConfig(osdHudEnabled: true, pauseHotkey: nil)
        try store.save(cleared)
        let loadedCleared = store.load()
        #expect(loadedCleared.pauseHotkey == nil)

        // 3. Güvenlik: dışarıdan import edilen modifiersız tek tuşlu pauseHotkey temizlenir
        let unsafeConfig = AppConfig(pauseHotkey: KeyCombo(keyCode: UInt16(kVK_ANSI_A), modifiers: []))
        let raw = try JSONEncoder().encode(unsafeConfig)
        let sanitized = try store.importConfig(from: raw)
        #expect(sanitized.pauseHotkey == nil)

        // 4. Geriye dönük uyumluluk: eski JSON varsayılan HUD + pauseHotkey alır
        let legacyJSON = Data(#"{"schemaVersion":3,"isPaused":false,"mappings":[]}"#.utf8)
        let migrated = try store.importConfig(from: legacyJSON)
        #expect(migrated.osdHudEnabled == true)
        #expect(migrated.pauseHotkey == AppConfig.defaultPauseHotkey)
    }
}
