import Carbon.HIToolbox
import Foundation
import SideClickCore
import Testing

@Suite("Predefined Actions & Presets Tests")
struct PredefinedActionsTests {
    @Test("All SystemActions have non-empty metadata and belong to groupedByCategory")
    func allSystemActionsAreCategorizedWithValidMetadata() {
        let grouped = SystemAction.groupedByCategory
        let flattened = grouped.flatMap(\.actions)

        #expect(flattened.count == SystemAction.allCases.count)
        #expect(Set(flattened).count == SystemAction.allCases.count)

        for action in SystemAction.allCases {
            #expect(!action.title.isEmpty)
            #expect(!action.category.isEmpty)
            #expect(!action.sfSymbolName.isEmpty)
        }
    }

    @Test("Only SideClick control actions are marked as internal")
    func internalSideClickActionsFlaggedAccurately() {
        let expectedInternal: Set<SystemAction> = [
            .toggleSmoothScroll,
            .toggleReverseScroll,
            .openMonitor,
            .openAppWheel,
            .openCmdTab,
            .openTextBar,
            .openTextBarSearch,
            .wmLeftHalf,
            .wmRightHalf,
            .wmTopHalf,
            .wmBottomHalf,
            .wmMaximize,
            .wmAlmostMaximize,
            .wmCenter,
            .wmRestore,
            .wmNextDisplay,
            .wmPreviousDisplay,
            .wmTileAll,
            .wmCycleStacked
        ]
        let actualInternal = Set(SystemAction.allCases.filter(\.isInternalSideClickAction))
        #expect(actualInternal == expectedInternal)
    }

    @Test("All MappingPresets use safe remappable buttons and unique triggers")
    func mappingPresetsAreSafeAndConflictFree() {
        #expect(MappingPreset.allCases.count >= 3)

        for preset in MappingPreset.allCases {
            #expect(!preset.title.isEmpty)
            #expect(!preset.subtitle.isEmpty)
            #expect(!preset.mappings.isEmpty)

            var seenTriggers = Set<MouseTrigger>()
            for mapping in preset.mappings {
                #expect(MouseButtonLabel.isRemappable(mapping.trigger.buttonNumber))
                #expect(seenTriggers.insert(mapping.trigger).inserted)
            }
        }
    }

    @Test("ShortcutAction variants round-trip through JSON encoding/decoding")
    func shortcutActionCodableRoundTrip() throws {
        let samples: [ShortcutAction] = [
            .keyCombo(KeyCombo(keyCode: UInt16(kVK_ANSI_C), modifiers: [.command])),
            .systemAction(.doubleClick),
            .systemAction(.brightnessUp),
            .systemAction(.toggleSmoothScroll),
            .disabled
        ]

        let data = try JSONEncoder().encode(samples)
        let decoded = try JSONDecoder().decode([ShortcutAction].self, from: data)
        #expect(decoded == samples)
    }

    @Test("KeyCodeLookup detects modifier keys and formats special keys")
    func keyCodeLookupBehavior() {
        #expect(KeyCodeLookup.isModifierKeyCode(UInt16(kVK_Command)) == true)
        #expect(KeyCodeLookup.isModifierKeyCode(UInt16(kVK_Shift)) == true)
        #expect(KeyCodeLookup.isModifierKeyCode(UInt16(kVK_ANSI_A)) == false)
        #expect(KeyCodeLookup.displayName(for: UInt16(kVK_Space)) == "Space")
        #expect(KeyCodeLookup.displayName(for: UInt16(kVK_Return)) == "↩")
    }

    @Test("ShortcutCaptureSession parses macOS hardware media, volume (F10/F11/F12) and brightness keys")
    func systemDefinedMediaKeyParsing() {
        let volUpDown = ShortcutCaptureSession.parseSystemDefinedKey(data1: (0 << 16) | 0x0A00)
        #expect(volUpDown?.action == .volumeUp)
        #expect(volUpDown?.isKeyDown == true)

        let volDownDown = ShortcutCaptureSession.parseSystemDefinedKey(data1: (1 << 16) | 0x0A00)
        #expect(volDownDown?.action == .volumeDown)
        #expect(volDownDown?.isKeyDown == true)

        let muteUp = ShortcutCaptureSession.parseSystemDefinedKey(data1: (7 << 16) | 0x0B00)
        #expect(muteUp?.action == .volumeMute)
        #expect(muteUp?.isKeyDown == false)

        let playPause = ShortcutCaptureSession.parseSystemDefinedKey(data1: (16 << 16) | 0x0A00)
        #expect(playPause?.action == .mediaPlayPause)
        #expect(playPause?.isKeyDown == true)

        let brightnessUp = ShortcutCaptureSession.parseSystemDefinedKey(data1: (2 << 16) | 0x0A00)
        #expect(brightnessUp?.action == .brightnessUp)
        #expect(brightnessUp?.isKeyDown == true)

        let unknownKey = ShortcutCaptureSession.parseSystemDefinedKey(data1: (99 << 16) | 0x0A00)
        #expect(unknownKey == nil)
    }
}
