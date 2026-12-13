import AppKit
import Carbon.HIToolbox
import CoreGraphics
import Foundation

/// SideClick'in kendi ürettiği sentetik olayları tanımlamak için kullanılan sabitler.
public enum SideClickConstants {
    /// "SIDECLIC" ASCII karşılığı (sonsuz event döngüsünü önlemek için userData etiketi).
    public static let syntheticEventTag: Int64 = 0x5349_4445_434C_4943
}

/// Eşleşen fare tıklamalarını macOS klavye kısayollarına, fare makrolarına veya sistem/medya aksiyonlarına dönüştürür.
public enum ActionDispatcher {
    // IOKit NX_KEYTYPE sabitleri (harici C header bağımlılığı olmadan).
    private enum MediaKeyCode: Int32 {
        case soundUp = 0
        case soundDown = 1
        case brightnessUp = 2
        case brightnessDown = 3
        case mute = 7
        case playPause = 16
        case next = 17
        case previous = 18
        case illuminationUp = 21
        case illuminationDown = 22
    }

    public static func dispatch(
        _ action: ShortcutAction,
        onInternalAction: (@Sendable (SystemAction) -> Void)? = nil
    ) {
        switch action {
        case .keyCombo(let combo):
            postKeyCombo(keyCode: combo.keyCode, modifiers: combo.modifiers)
        case .systemAction(let systemAction):
            if systemAction.isInternalSideClickAction {
                onInternalAction?(systemAction)
            } else {
                dispatchSystemAction(systemAction)
            }
        case .disabled:
            // Olay zaten EventTapManager tarafından tüketildi; ek aksiyon üretme.
            break
        }
    }

    public static func postKeyCombo(keyCode: UInt16, modifiers: ModifierFlags) {
        guard let source = CGEventSource(stateID: .hidSystemState) else { return }
        let flags = modifiers.cgEventFlags

        guard
            let keyDown = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(keyCode), keyDown: true),
            let keyUp = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(keyCode), keyDown: false)
        else {
            return
        }

        keyDown.flags = flags
        keyUp.flags = flags
        keyDown.setIntegerValueField(.eventSourceUserData, value: SideClickConstants.syntheticEventTag)
        keyUp.setIntegerValueField(.eventSourceUserData, value: SideClickConstants.syntheticEventTag)

        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)
    }

    private static func dispatchSystemAction(_ action: SystemAction) {
        switch action {
        // Gezinme
        case .navigateBack:
            postKeyCombo(keyCode: UInt16(kVK_ANSI_LeftBracket), modifiers: [.command])
        case .navigateForward:
            postKeyCombo(keyCode: UInt16(kVK_ANSI_RightBracket), modifiers: [.command])
        case .browserMiddleClick:
            postSyntheticMiddleClick()
        case .newTab:
            postKeyCombo(keyCode: UInt16(kVK_ANSI_T), modifiers: [.command])
        case .closeTab:
            postKeyCombo(keyCode: UInt16(kVK_ANSI_W), modifiers: [.command])
        case .reopenClosedTab:
            postKeyCombo(keyCode: UInt16(kVK_ANSI_T), modifiers: [.command, .shift])
        case .reloadPage:
            postKeyCombo(keyCode: UInt16(kVK_ANSI_R), modifiers: [.command])
        case .nextTab:
            postKeyCombo(keyCode: UInt16(kVK_Tab), modifiers: [.control])
        case .previousTab:
            postKeyCombo(keyCode: UInt16(kVK_Tab), modifiers: [.control, .shift])
        case .findInPage:
            postKeyCombo(keyCode: UInt16(kVK_ANSI_F), modifiers: [.command])

        // Düzenleme ve Pano
        case .copy:
            postKeyCombo(keyCode: UInt16(kVK_ANSI_C), modifiers: [.command])
        case .paste:
            postKeyCombo(keyCode: UInt16(kVK_ANSI_V), modifiers: [.command])
        case .cut:
            postKeyCombo(keyCode: UInt16(kVK_ANSI_X), modifiers: [.command])
        case .undo:
            postKeyCombo(keyCode: UInt16(kVK_ANSI_Z), modifiers: [.command])
        case .redo:
            postKeyCombo(keyCode: UInt16(kVK_ANSI_Z), modifiers: [.command, .shift])
        case .selectAll:
            postKeyCombo(keyCode: UInt16(kVK_ANSI_A), modifiers: [.command])
        case .save:
            postKeyCombo(keyCode: UInt16(kVK_ANSI_S), modifiers: [.command])

        // Masaüstü ve Pencereler
        case .missionControl:
            launchSystemUtility(at: "/System/Applications/Mission Control.app") {
                postKeyCombo(keyCode: UInt16(kVK_UpArrow), modifiers: [.control])
            }
        case .appExpose:
            postKeyCombo(keyCode: UInt16(kVK_DownArrow), modifiers: [.control])
        case .showDesktop:
            postKeyCombo(keyCode: UInt16(kVK_F11), modifiers: [])
        case .launchpad:
            launchSystemUtility(at: "/System/Applications/Launchpad.app") {
                postKeyCombo(keyCode: UInt16(kVK_F4), modifiers: [])
            }
        case .spaceLeft:
            postKeyCombo(keyCode: UInt16(kVK_LeftArrow), modifiers: [.control])
        case .spaceRight:
            postKeyCombo(keyCode: UInt16(kVK_RightArrow), modifiers: [.control])
        case .switchApp:
            postKeyCombo(keyCode: UInt16(kVK_Tab), modifiers: [.command])
        case .minimizeWindow:
            postKeyCombo(keyCode: UInt16(kVK_ANSI_M), modifiers: [.command])
        case .toggleFullscreen:
            postKeyCombo(keyCode: UInt16(kVK_ANSI_F), modifiers: [.control, .command])
        case .hideApp:
            postKeyCombo(keyCode: UInt16(kVK_ANSI_H), modifiers: [.command])

        // Yakınlaştırma
        case .zoomIn:
            postKeyCombo(keyCode: UInt16(kVK_ANSI_Equal), modifiers: [.command])
        case .zoomOut:
            postKeyCombo(keyCode: UInt16(kVK_ANSI_Minus), modifiers: [.command])
        case .zoomReset:
            postKeyCombo(keyCode: UInt16(kVK_ANSI_0), modifiers: [.command])

        // Medya, Ses ve Parlaklık
        case .mediaPlayPause:
            postMediaKey(.playPause)
        case .mediaNext:
            postMediaKey(.next)
        case .mediaPrevious:
            postMediaKey(.previous)
        case .volumeUp:
            postMediaKey(.soundUp)
        case .volumeDown:
            postMediaKey(.soundDown)
        case .volumeMute:
            postMediaKey(.mute)
        case .brightnessUp:
            postMediaKey(.brightnessUp)
        case .brightnessDown:
            postMediaKey(.brightnessDown)
        case .keyboardBrightnessUp:
            postMediaKey(.illuminationUp)
        case .keyboardBrightnessDown:
            postMediaKey(.illuminationDown)

        // Sistem ve Araçlar
        case .spotlight:
            postKeyCombo(keyCode: UInt16(kVK_Space), modifiers: [.command])
        case .screenshotSelection:
            postKeyCombo(keyCode: UInt16(kVK_ANSI_4), modifiers: [.command, .shift])
        case .screenshotToolbar:
            postKeyCombo(keyCode: UInt16(kVK_ANSI_5), modifiers: [.command, .shift])
        case .lockScreen:
            postKeyCombo(keyCode: UInt16(kVK_ANSI_Q), modifiers: [.control, .command])
        case .emojiPicker:
            postKeyCombo(keyCode: UInt16(kVK_Space), modifiers: [.control, .command])
        case .forceQuit:
            postKeyCombo(keyCode: UInt16(kVK_Escape), modifiers: [.option, .command])

        // Fare Makroları
        case .doubleClick:
            postSyntheticDoubleClick()
        case .middleClick:
            postSyntheticMiddleClick()

        // SideClick Kontrol (dispatch() tarafından onInternalAction ile ele alınır)
        case .toggleSmoothScroll, .toggleReverseScroll, .openMonitor, .openAppWheel:
            break
        }
    }

    private static func postSyntheticDoubleClick() {
        guard let source = CGEventSource(stateID: .hidSystemState),
              let location = CGEvent(source: nil)?.location else {
            return
        }

        for clickState in Int64(1)...Int64(2) {
            if let down = CGEvent(mouseEventSource: source, mouseType: .leftMouseDown, mouseCursorPosition: location, mouseButton: .left),
               let up = CGEvent(mouseEventSource: source, mouseType: .leftMouseUp, mouseCursorPosition: location, mouseButton: .left) {
                down.setIntegerValueField(.mouseEventClickState, value: clickState)
                up.setIntegerValueField(.mouseEventClickState, value: clickState)
                down.setIntegerValueField(.eventSourceUserData, value: SideClickConstants.syntheticEventTag)
                up.setIntegerValueField(.eventSourceUserData, value: SideClickConstants.syntheticEventTag)
                down.post(tap: .cghidEventTap)
                up.post(tap: .cghidEventTap)
            }
        }
    }

    private static func postSyntheticMiddleClick() {
        guard let source = CGEventSource(stateID: .hidSystemState),
              let location = CGEvent(source: nil)?.location else {
            return
        }

        if let down = CGEvent(mouseEventSource: source, mouseType: .otherMouseDown, mouseCursorPosition: location, mouseButton: .center),
           let up = CGEvent(mouseEventSource: source, mouseType: .otherMouseUp, mouseCursorPosition: location, mouseButton: .center) {
            down.setIntegerValueField(.mouseEventButtonNumber, value: 2)
            up.setIntegerValueField(.mouseEventButtonNumber, value: 2)
            down.setIntegerValueField(.eventSourceUserData, value: SideClickConstants.syntheticEventTag)
            up.setIntegerValueField(.eventSourceUserData, value: SideClickConstants.syntheticEventTag)
            down.post(tap: .cghidEventTap)
            up.post(tap: .cghidEventTap)
        }
    }

    private static func launchSystemUtility(at path: String, fallback: @escaping @Sendable () -> Void) {
        let url = URL(fileURLWithPath: path)
        guard FileManager.default.fileExists(atPath: path) else {
            fallback()
            return
        }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: configuration) { _, error in
            if error != nil {
                fallback()
            }
        }
    }

    private static func postMediaKey(_ key: MediaKeyCode) {
        sendSystemDefinedKey(keyCode: key.rawValue, isDown: true)
        sendSystemDefinedKey(keyCode: key.rawValue, isDown: false)
    }

    private static func sendSystemDefinedKey(keyCode: Int32, isDown: Bool) {
        let flags: Int32 = isDown ? 0x0A00 : 0x0B00
        let data1 = Int((keyCode << 16) | flags)
        guard let nsEvent = NSEvent.otherEvent(
            with: .systemDefined,
            location: .zero,
            modifierFlags: NSEvent.ModifierFlags(rawValue: UInt(flags)),
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            subtype: 8,
            data1: data1,
            data2: -1
        ),
        let cgEvent = nsEvent.cgEvent else {
            return
        }

        cgEvent.setIntegerValueField(.eventSourceUserData, value: SideClickConstants.syntheticEventTag)
        cgEvent.post(tap: .cghidEventTap)
    }
}
