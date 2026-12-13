import Carbon.HIToolbox
import SideClickCore
import Testing

@Suite("RuleMatcher Tests")
struct RuleMatcherTests {
    @Test("Left and right mouse buttons are never matched")
    func leftAndRightMouseButtonsAreNeverMatched() {
        let dangerousMappings = [
            ButtonMapping(trigger: MouseTrigger(buttonNumber: 0), action: .disabled),
            ButtonMapping(trigger: MouseTrigger(buttonNumber: 1), action: .disabled)
        ]
        let config = AppConfig(isPaused: false, mappings: dangerousMappings)

        #expect(RuleMatcher.match(buttonNumber: 0, modifiers: [], in: config) == nil)
        #expect(RuleMatcher.match(buttonNumber: 1, modifiers: [], in: config) == nil)
    }

    @Test("Paused config returns no match")
    func pausedConfigReturnsNoMatch() {
        let mapping = ButtonMapping(
            trigger: MouseTrigger(buttonNumber: 3),
            action: .systemAction(.navigateBack)
        )
        let config = AppConfig(isPaused: true, mappings: [mapping])

        #expect(RuleMatcher.match(buttonNumber: 3, modifiers: [], in: config) == nil)
    }

    @Test("Disabled mapping is ignored")
    func disabledMappingIsIgnored() {
        let mapping = ButtonMapping(
            trigger: MouseTrigger(buttonNumber: 3),
            action: .systemAction(.navigateBack),
            isEnabled: false
        )
        let config = AppConfig(isPaused: false, mappings: [mapping])

        #expect(RuleMatcher.match(buttonNumber: 3, modifiers: [], in: config) == nil)
    }

    @Test("Exact modifier match distinguishes plain and modified triggers")
    func exactModifierMatchDistinguishesPlainAndModifiedTriggers() {
        let plainMapping = ButtonMapping(
            trigger: MouseTrigger(buttonNumber: 3, modifiers: []),
            action: .systemAction(.navigateBack)
        )
        let commandMapping = ButtonMapping(
            trigger: MouseTrigger(buttonNumber: 3, modifiers: [.command]),
            action: .keyCombo(KeyCombo(keyCode: UInt16(kVK_ANSI_C), modifiers: [.command]))
        )
        let config = AppConfig(isPaused: false, mappings: [plainMapping, commandMapping])

        let plainMatch = RuleMatcher.match(buttonNumber: 3, modifiers: [], in: config)
        #expect(plainMatch?.id == plainMapping.id)

        let commandMatch = RuleMatcher.match(buttonNumber: 3, modifiers: [.command], in: config)
        #expect(commandMatch?.id == commandMapping.id)

        let shiftMatch = RuleMatcher.match(buttonNumber: 3, modifiers: [.shift], in: config)
        #expect(shiftMatch == nil)
    }

    @Test("KeyCombo and MouseTrigger display titles format properly")
    func keyComboAndTriggerDisplayTitles() {
        let combo = KeyCombo(keyCode: UInt16(kVK_ANSI_T), modifiers: [.command, .shift])
        #expect(combo.displayTitle == "⇧⌘T")

        let trigger = MouseTrigger(buttonNumber: 2, modifiers: [.command])
        #expect(trigger.localizedTitle(language: .turkish) == "⌘ + Orta Tık (Tekerlek)")
        #expect(trigger.localizedTitle(language: .english) == "⌘ + Middle Click (Wheel)")
    }
}
