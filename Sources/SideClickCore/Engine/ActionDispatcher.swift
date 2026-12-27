import AppKit
import Carbon.HIToolbox
import CoreGraphics
import Foundation

/// SideClick'in kendi ürettiği sentetik olayları tanımlamak için kullanılan sabitler.
public enum SideClickConstants {
    /// "SIDECLIC" ASCII karşılığı (sonsuz event döngüsünü önlemek için userData etiketi).
    public static let syntheticEventTag: Int64 = 0x5349_4445_434C_4943
}

/// Deterministik ve test edilebilir sistem aksiyonu yürütme planı.
public enum SystemActionDispatchPlan: Equatable, Sendable {
    case keyCombo(KeyCombo)
    case mediaKey(Int32)
    case systemUtility(path: String, fallback: KeyCombo)
    case syntheticDoubleClick
    case syntheticMiddleClick
    case smartZoom
    case internalAction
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

    // CoreGraphics jest alan ve alt tür sabitleri (IOHIDEventType.zoomToggle = 22).
    private static let gestureSubtypeFieldRawValue: UInt32 = 110
    private static let smartZoomGestureSubtype: Int64 = 22

    public static func dispatchPlan(for action: SystemAction) -> SystemActionDispatchPlan {
        switch action {
        // Gezinme
        case .navigateBack:
            return .keyCombo(KeyCombo(keyCode: UInt16(kVK_ANSI_LeftBracket), modifiers: [.command]))
        case .navigateForward:
            return .keyCombo(KeyCombo(keyCode: UInt16(kVK_ANSI_RightBracket), modifiers: [.command]))
        case .browserMiddleClick:
            return .syntheticMiddleClick
        case .newTab:
            return .keyCombo(KeyCombo(keyCode: UInt16(kVK_ANSI_T), modifiers: [.command]))
        case .closeTab:
            return .keyCombo(KeyCombo(keyCode: UInt16(kVK_ANSI_W), modifiers: [.command]))
        case .reopenClosedTab:
            return .keyCombo(KeyCombo(keyCode: UInt16(kVK_ANSI_T), modifiers: [.command, .shift]))
        case .reloadPage:
            return .keyCombo(KeyCombo(keyCode: UInt16(kVK_ANSI_R), modifiers: [.command]))
        case .nextTab:
            return .keyCombo(KeyCombo(keyCode: UInt16(kVK_Tab), modifiers: [.control]))
        case .previousTab:
            return .keyCombo(KeyCombo(keyCode: UInt16(kVK_Tab), modifiers: [.control, .shift]))
        case .findInPage:
            return .keyCombo(KeyCombo(keyCode: UInt16(kVK_ANSI_F), modifiers: [.command]))

        // Düzenleme ve Pano
        case .copy:
            return .keyCombo(KeyCombo(keyCode: UInt16(kVK_ANSI_C), modifiers: [.command]))
        case .paste:
            return .keyCombo(KeyCombo(keyCode: UInt16(kVK_ANSI_V), modifiers: [.command]))
        case .cut:
            return .keyCombo(KeyCombo(keyCode: UInt16(kVK_ANSI_X), modifiers: [.command]))
        case .undo:
            return .keyCombo(KeyCombo(keyCode: UInt16(kVK_ANSI_Z), modifiers: [.command]))
        case .redo:
            return .keyCombo(KeyCombo(keyCode: UInt16(kVK_ANSI_Z), modifiers: [.command, .shift]))
        case .selectAll:
            return .keyCombo(KeyCombo(keyCode: UInt16(kVK_ANSI_A), modifiers: [.command]))
        case .save:
            return .keyCombo(KeyCombo(keyCode: UInt16(kVK_ANSI_S), modifiers: [.command]))
        case .lineStart:
            return .keyCombo(KeyCombo(keyCode: UInt16(kVK_LeftArrow), modifiers: [.command]))
        case .lineEnd:
            return .keyCombo(KeyCombo(keyCode: UInt16(kVK_RightArrow), modifiers: [.command]))

        // Masaüstü ve Pencereler
        case .missionControl:
            return .systemUtility(
                path: "/System/Applications/Mission Control.app",
                fallback: KeyCombo(keyCode: UInt16(kVK_UpArrow), modifiers: [.control])
            )
        case .appExpose:
            return .keyCombo(KeyCombo(keyCode: UInt16(kVK_DownArrow), modifiers: [.control]))
        case .showDesktop:
            return .keyCombo(KeyCombo(keyCode: UInt16(kVK_F11), modifiers: []))
        case .launchpad:
            return .systemUtility(
                path: "/System/Applications/Launchpad.app",
                fallback: KeyCombo(keyCode: UInt16(kVK_F4), modifiers: [])
            )
        case .spaceLeft:
            return .keyCombo(KeyCombo(keyCode: UInt16(kVK_LeftArrow), modifiers: [.control]))
        case .spaceRight:
            return .keyCombo(KeyCombo(keyCode: UInt16(kVK_RightArrow), modifiers: [.control]))
        case .switchApp:
            return .keyCombo(KeyCombo(keyCode: UInt16(kVK_Tab), modifiers: [.command]))
        case .minimizeWindow:
            return .keyCombo(KeyCombo(keyCode: UInt16(kVK_ANSI_M), modifiers: [.command]))
        case .toggleFullscreen:
            return .keyCombo(KeyCombo(keyCode: UInt16(kVK_ANSI_F), modifiers: [.control, .command]))
        case .hideApp:
            return .keyCombo(KeyCombo(keyCode: UInt16(kVK_ANSI_H), modifiers: [.command]))

        // Yakınlaştırma
        case .zoomIn:
            return .keyCombo(KeyCombo(keyCode: UInt16(kVK_ANSI_Equal), modifiers: [.command]))
        case .zoomOut:
            return .keyCombo(KeyCombo(keyCode: UInt16(kVK_ANSI_Minus), modifiers: [.command]))
        case .zoomReset:
            return .keyCombo(KeyCombo(keyCode: UInt16(kVK_ANSI_0), modifiers: [.command]))
        case .smartZoom:
            return .smartZoom

        // Medya, Ses ve Parlaklık
        case .mediaPlayPause:
            return .mediaKey(MediaKeyCode.playPause.rawValue)
        case .mediaNext:
            return .mediaKey(MediaKeyCode.next.rawValue)
        case .mediaPrevious:
            return .mediaKey(MediaKeyCode.previous.rawValue)
        case .volumeUp:
            return .mediaKey(MediaKeyCode.soundUp.rawValue)
        case .volumeDown:
            return .mediaKey(MediaKeyCode.soundDown.rawValue)
        case .volumeMute:
            return .mediaKey(MediaKeyCode.mute.rawValue)
        case .brightnessUp:
            return .mediaKey(MediaKeyCode.brightnessUp.rawValue)
        case .brightnessDown:
            return .mediaKey(MediaKeyCode.brightnessDown.rawValue)
        case .keyboardBrightnessUp:
            return .mediaKey(MediaKeyCode.illuminationUp.rawValue)
        case .keyboardBrightnessDown:
            return .mediaKey(MediaKeyCode.illuminationDown.rawValue)

        // Sistem ve Araçlar
        case .spotlight:
            return .keyCombo(KeyCombo(keyCode: UInt16(kVK_Space), modifiers: [.command]))
        case .screenshotSelection:
            return .keyCombo(KeyCombo(keyCode: UInt16(kVK_ANSI_4), modifiers: [.command, .shift]))
        case .screenshotToolbar:
            return .keyCombo(KeyCombo(keyCode: UInt16(kVK_ANSI_5), modifiers: [.command, .shift]))
        case .lockScreen:
            return .keyCombo(KeyCombo(keyCode: UInt16(kVK_ANSI_Q), modifiers: [.control, .command]))
        case .emojiPicker:
            return .keyCombo(KeyCombo(keyCode: UInt16(kVK_Space), modifiers: [.control, .command]))
        case .forceQuit:
            return .keyCombo(KeyCombo(keyCode: UInt16(kVK_Escape), modifiers: [.option, .command]))

        // Fare Makroları
        case .doubleClick:
            return .syntheticDoubleClick
        case .middleClick:
            return .syntheticMiddleClick

        // SideClick Kontrol (dispatch() tarafından onInternalAction ile ele alınır)
        case .toggleSmoothScroll, .toggleReverseScroll, .openMonitor, .openAppWheel, .openCmdTab, .openTextBar, .openTextBarSearch,
             .wmLeftHalf, .wmRightHalf, .wmTopHalf, .wmBottomHalf, .wmMaximize, .wmAlmostMaximize,
             .wmCenter, .wmRestore, .wmNextDisplay, .wmPreviousDisplay, .wmTileAll, .wmCycleStacked:
            return .internalAction
        }
    }

    public static func makeSmartZoomEvent(at location: CGPoint) -> CGEvent? {
        guard let source = CGEventSource(stateID: .hidSystemState),
              let event = CGEvent(source: source),
              let gestureType = CGEventType(rawValue: UInt32(NSEvent.EventType.gesture.rawValue)),
              let subtypeField = CGEventField(rawValue: gestureSubtypeFieldRawValue) else {
            return nil
        }

        event.type = gestureType
        event.location = location
        event.setIntegerValueField(subtypeField, value: smartZoomGestureSubtype)
        event.setIntegerValueField(.eventSourceUserData, value: SideClickConstants.syntheticEventTag)
        return event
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
        switch dispatchPlan(for: action) {
        case .keyCombo(let combo):
            postKeyCombo(keyCode: combo.keyCode, modifiers: combo.modifiers)
        case .mediaKey(let keyCode):
            postMediaKeyCode(keyCode)
        case .systemUtility(let path, let fallback):
            launchSystemUtility(at: path) {
                postKeyCombo(keyCode: fallback.keyCode, modifiers: fallback.modifiers)
            }
        case .syntheticDoubleClick:
            postSyntheticDoubleClick()
        case .syntheticMiddleClick:
            postSyntheticMiddleClick()
        case .smartZoom:
            postSmartZoom()
        case .internalAction:
            break
        }
    }

    private static func postSmartZoom() {
        guard let location = CGEvent(source: nil)?.location,
              let event = makeSmartZoomEvent(at: location) else {
            postKeyCombo(keyCode: UInt16(kVK_ANSI_Equal), modifiers: [.command])
            return
        }
        event.post(tap: .cghidEventTap)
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

    private static func postMediaKeyCode(_ keyCode: Int32) {
        sendSystemDefinedKey(keyCode: keyCode, isDown: true)
        sendSystemDefinedKey(keyCode: keyCode, isDown: false)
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
