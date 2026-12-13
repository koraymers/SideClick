import AppKit
import Carbon.HIToolbox
import CoreGraphics
import SideClickCore
import Testing

@Suite("Permissions, Modifiers, KeyCodes & Core Helpers Tests")
struct PermissionsAndCoreHelpersTests {
    @Test("PermissionStatus evaluates minimumGranted, allGranted, and needsInputMonitoring truth table")
    func permissionStatusTruthTable() {
        let none = PermissionStatus(accessibilityGranted: false, postEventGranted: false, inputMonitoringGranted: false, canCreateEventTap: false)
        #expect(!none.minimumGranted)
        #expect(!none.allGranted)
        #expect(none.needsInputMonitoring)

        // macOS 27 'Uygulama Seç' senaryosu: AX false olsa bile canlı CGEventTap çalışıyorsa hazır sayılır
        let scopedTap = PermissionStatus(accessibilityGranted: false, postEventGranted: false, inputMonitoringGranted: false, canCreateEventTap: true)
        #expect(scopedTap.minimumGranted)
        #expect(scopedTap.allGranted)
        #expect(!scopedTap.needsInputMonitoring)

        let postOnly = PermissionStatus(accessibilityGranted: false, postEventGranted: true, inputMonitoringGranted: false, canCreateEventTap: false)
        #expect(postOnly.minimumGranted)
        #expect(!postOnly.allGranted)
        #expect(postOnly.needsInputMonitoring)

        let full = PermissionStatus(accessibilityGranted: true, postEventGranted: true, inputMonitoringGranted: true, canCreateEventTap: true)
        #expect(full.minimumGranted)
        #expect(full.allGranted)
        #expect(!full.needsInputMonitoring)

        // Onboarding açılış kararı: izinler zaten verildiyse veya daha önce tamamlandıysa tekrar açılmaz
        #expect(none.shouldPresentOnboarding(hasCompletedOnboarding: false) == true)
        #expect(none.shouldPresentOnboarding(hasCompletedOnboarding: true) == false)
        #expect(scopedTap.shouldPresentOnboarding(hasCompletedOnboarding: false) == false)
        #expect(full.shouldPresentOnboarding(hasCompletedOnboarding: false) == false)
        #expect(full.shouldPresentOnboarding(hasCompletedOnboarding: true) == false)
    }

    @Test("ModifierFlags converts to/from CGEventFlags and NSEvent.ModifierFlags accurately")
    func modifierFlagsConversionsAndSpecificity() {
        let all: ModifierFlags = [.control, .option, .shift, .command]
        #expect(all.displaySymbols == "⌃⌥⇧⌘")
        #expect(all.specificityCount == 4)

        let cg = all.cgEventFlags
        #expect(ModifierFlags(cgEventFlags: cg) == all)

        let ns: NSEvent.ModifierFlags = [.command, .shift]
        let fromNS = ModifierFlags(nsEventFlags: ns)
        #expect(fromNS == [.command, .shift])
        #expect(fromNS.displaySymbols == "⇧⌘")
        #expect(fromNS.specificityCount == 2)

        let empty: ModifierFlags = []
        #expect(empty.displaySymbols == "")
        #expect(empty.specificityCount == 0)
        #expect(ModifierFlags(cgEventFlags: []).isEmpty)
    }

    @Test("KeyCodeLookup maps letters, digits, function keys, numpad, arrows, and unknown codes")
    func keyCodeLookupFullCoverage() {
        #expect(KeyCodeLookup.displayName(for: UInt16(kVK_ANSI_A)) == "A")
        #expect(KeyCodeLookup.displayName(for: UInt16(kVK_ANSI_Z)) == "Z")
        #expect(KeyCodeLookup.displayName(for: UInt16(kVK_ANSI_0)) == "0")
        #expect(KeyCodeLookup.displayName(for: UInt16(kVK_ANSI_9)) == "9")
        #expect(KeyCodeLookup.displayName(for: UInt16(kVK_F1)) == "F1")
        #expect(KeyCodeLookup.displayName(for: UInt16(kVK_F11)) == "F11")
        #expect(KeyCodeLookup.displayName(for: UInt16(kVK_F12)) == "F12")
        #expect(KeyCodeLookup.displayName(for: UInt16(kVK_F20)) == "F20")
        #expect(KeyCodeLookup.displayName(for: UInt16(kVK_LeftArrow)) == "←")
        #expect(KeyCodeLookup.displayName(for: UInt16(kVK_RightArrow)) == "→")
        #expect(KeyCodeLookup.displayName(for: UInt16(kVK_UpArrow)) == "↑")
        #expect(KeyCodeLookup.displayName(for: UInt16(kVK_DownArrow)) == "↓")
        #expect(KeyCodeLookup.displayName(for: UInt16(kVK_Delete)) == "⌫")
        #expect(KeyCodeLookup.displayName(for: UInt16(kVK_ForwardDelete)) == "⌦")
        #expect(KeyCodeLookup.displayName(for: UInt16(kVK_Escape)) == "⎋")
        #expect(KeyCodeLookup.displayName(for: UInt16(kVK_ANSI_Keypad5)) == "Num5")
        #expect(KeyCodeLookup.displayName(for: UInt16(kVK_ANSI_KeypadDecimal)) == "Num.")
        #expect(KeyCodeLookup.displayName(for: UInt16(kVK_ANSI_KeypadEquals)) == "Num=")
        #expect(KeyCodeLookup.displayName(for: UInt16(kVK_ISO_Section)) == "§")
        #expect(KeyCodeLookup.displayName(for: 160) == "Mission Control")
        #expect(KeyCodeLookup.displayName(for: 177) == "Spotlight")
        #expect(KeyCodeLookup.displayName(for: 999) == "Key(999)")
        #expect(KeyCodeLookup.functionKeysF1ToF12.count == 12)
        for (idx, item) in KeyCodeLookup.functionKeysF1ToF12.enumerated() {
            #expect(item.label == "F\(idx + 1)")
            #expect(KeyCodeLookup.displayName(for: item.keyCode) == "F\(idx + 1)")
        }

        let modifierKeyCodes: [Int] = [
            kVK_Command, kVK_RightCommand, kVK_Shift, kVK_RightShift,
            kVK_Option, kVK_RightOption, kVK_Control, kVK_RightControl,
            kVK_CapsLock, kVK_Function
        ]
        for code in modifierKeyCodes {
            #expect(KeyCodeLookup.isModifierKeyCode(UInt16(code)) == true)
        }
        #expect(KeyCodeLookup.isModifierKeyCode(UInt16(kVK_F12)) == false)
    }

    @Test("MouseButtonLabel short badges and bounds")
    func mouseButtonLabelBadgesAndBounds() {
        #expect(MouseButtonLabel.shortBadge(for: 2) == "M3")
        #expect(MouseButtonLabel.shortBadge(for: 3) == "M4")
        #expect(MouseButtonLabel.shortBadge(for: 4) == "M5")
        #expect(MouseButtonLabel.shortBadge(for: 7) == "B7")
        #expect(!MouseButtonLabel.isRemappable(0))
        #expect(!MouseButtonLabel.isRemappable(1))
        #expect(MouseButtonLabel.isRemappable(2))
        #expect(MouseButtonLabel.isRemappable(31))
        #expect(!MouseButtonLabel.isRemappable(32))
    }

    @Test("ShortcutCaptureSession parses all 10 NX_KEYTYPE codes and rejects invalid states")
    func shortcutCaptureSessionAllMediaKeys() {
        let cases: [(Int, SystemAction)] = [
            (0, .volumeUp),
            (1, .volumeDown),
            (2, .brightnessUp),
            (3, .brightnessDown),
            (7, .volumeMute),
            (16, .mediaPlayPause),
            (17, .mediaNext),
            (18, .mediaPrevious),
            (19, .mediaNext),
            (20, .mediaPrevious),
            (21, .keyboardBrightnessUp),
            (22, .keyboardBrightnessDown)
        ]

        for (code, expectedAction) in cases {
            let down = ShortcutCaptureSession.parseSystemDefinedKey(data1: (code << 16) | 0x0A00)
            #expect(down?.action == expectedAction && down?.isKeyDown == true)

            let up = ShortcutCaptureSession.parseSystemDefinedKey(data1: (code << 16) | 0x0B00)
            #expect(up?.action == expectedAction && up?.isKeyDown == false)
        }

        // Apple üst sıra F1–F4 özel keyDown kodları + harici klavye ses tuşları
        #expect(ShortcutCaptureSession.mapSpecialVirtualKey(keyCode: 145, modifiers: []) == .brightnessDown)
        #expect(ShortcutCaptureSession.mapSpecialVirtualKey(keyCode: 144, modifiers: []) == .brightnessUp)
        #expect(ShortcutCaptureSession.mapSpecialVirtualKey(keyCode: 160, modifiers: []) == .missionControl)
        #expect(ShortcutCaptureSession.mapSpecialVirtualKey(keyCode: 131, modifiers: []) == .launchpad)
        #expect(ShortcutCaptureSession.mapSpecialVirtualKey(keyCode: 177, modifiers: []) == .spotlight)
        #expect(ShortcutCaptureSession.mapSpecialVirtualKey(keyCode: UInt16(kVK_VolumeUp), modifiers: []) == .volumeUp)
        #expect(ShortcutCaptureSession.mapSpecialVirtualKey(keyCode: UInt16(kVK_VolumeDown), modifiers: []) == .volumeDown)
        #expect(ShortcutCaptureSession.mapSpecialVirtualKey(keyCode: UInt16(kVK_Mute), modifiers: []) == .volumeMute)
        // Modifier basılıysa özel eşleme yapılmaz (normal kısayol olarak kaydedilir)
        #expect(ShortcutCaptureSession.mapSpecialVirtualKey(keyCode: 160, modifiers: [.command]) == nil)
        #expect(ShortcutCaptureSession.mapSpecialVirtualKey(keyCode: UInt16(kVK_F1), modifiers: []) == nil)

        // Geçersiz state (0x0C) nil dönmeli
        #expect(ShortcutCaptureSession.parseSystemDefinedKey(data1: (0 << 16) | 0x0C00) == nil)
    }

    @Test("ScrollEngine stop and EventTapManager state/config updates are safe and idempotent")
    func engineLifecycleSafety() {
        let engine = ScrollEngine()
        engine.stop()
        engine.stop()

        let manager = EventTapManager(config: AppConfig())
        #expect(manager.state == .stopped)
        manager.updateConfig(AppConfig(isPaused: true))
        manager.setButtonCaptureMode(true)
        manager.setButtonCaptureMode(false)
        manager.setMonitorLoggingEnabled(true)
        manager.setMonitorLoggingEnabled(false)
        manager.stop()
        #expect(manager.state == .stopped)
    }

    @Test("DeveloperContact builds valid mailto URLs for Koray Mersinli in all 6 languages")
    func developerContactMailtoURLs() {
        #expect(DeveloperContact.developerName == "Koray Mersinli")
        #expect(DeveloperContact.developerEmail == "koray.mers@outlook.com")
        #expect(DeveloperContact.buyMeACoffeeURL?.absoluteString == "https://buymeacoffee.com/koraymers")

        let direct = DeveloperContact.directEmailURL(subject: "SideClick Feedback")
        #expect(direct?.scheme == "mailto")
        #expect(direct?.absoluteString.hasPrefix("mailto:koray.mers@outlook.com") == true)

        let feedback = DeveloperContact.feedbackEmailURL(
            category: .featureRequest,
            subject: "Yeni tema önerisi",
            message: "Buzlu cam harika!",
            appVersion: "1.0.0",
            osVersion: "macOS 27.3",
            includeSystemInfo: true,
            language: .turkish
        )
        #expect(feedback?.scheme == "mailto")
        #expect(feedback?.absoluteString.hasPrefix("mailto:koray.mers@outlook.com?") == true)
        let components = feedback.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }
        let body = components?.queryItems?.first(where: { $0.name == "body" })?.value ?? ""
        #expect(body.contains("Buzlu cam harika!"))
        #expect(body.contains("SideClick 1.0.0"))

        let noSysInfo = DeveloperContact.feedbackEmailURL(
            category: .bugReport,
            subject: "",
            message: "Test",
            appVersion: "1.0.0",
            osVersion: "macOS 27.3",
            includeSystemInfo: false,
            language: .english
        )
        let noSysBody = noSysInfo.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }?.queryItems?.first(where: { $0.name == "body" })?.value ?? ""
        #expect(!noSysBody.contains("macOS 27.3"))

        for cat in DeveloperContact.FeedbackCategory.allCases {
            for lang in AppLanguage.allCases {
                #expect(!cat.localizedTitle(language: lang).isEmpty)
            }
        }
    }
}
