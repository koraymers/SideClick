import Carbon.HIToolbox
import Foundation

/// macOS sanal klavye tuş kodları ve kullanıcı dostu sembol/etiket eşleştirmeleri.
/// ANSI, ISO (Türkçe Q dahil), Numpad, F1–F20 ve Apple üst sıra özel tuş kodlarını eksiksiz destekler.
public enum KeyCodeLookup {
    /// F1'den F12'ye kadar standart fonksiyon tuşları (hızlı seçici ve testler için).
    public static let functionKeysF1ToF12: [(label: String, keyCode: UInt16)] = [
        ("F1", UInt16(kVK_F1)),
        ("F2", UInt16(kVK_F2)),
        ("F3", UInt16(kVK_F3)),
        ("F4", UInt16(kVK_F4)),
        ("F5", UInt16(kVK_F5)),
        ("F6", UInt16(kVK_F6)),
        ("F7", UInt16(kVK_F7)),
        ("F8", UInt16(kVK_F8)),
        ("F9", UInt16(kVK_F9)),
        ("F10", UInt16(kVK_F10)),
        ("F11", UInt16(kVK_F11)),
        ("F12", UInt16(kVK_F12))
    ]

    /// Doğrudan klavyeden kaydedilmesi zor olabilen (örn. tek başına Esc) özel tuşlar.
    public static let specialQuickKeys: [(label: String, keyCode: UInt16)] = [
        ("⎋ Escape", UInt16(kVK_Escape)),
        ("⇥ Tab", UInt16(kVK_Tab)),
        ("Space", UInt16(kVK_Space)),
        ("↩ Return", UInt16(kVK_Return)),
        ("⌫ Delete", UInt16(kVK_Delete)),
        ("⌦ Forward Delete", UInt16(kVK_ForwardDelete)),
        ("← Left", UInt16(kVK_LeftArrow)),
        ("→ Right", UInt16(kVK_RightArrow)),
        ("↑ Up", UInt16(kVK_UpArrow)),
        ("↓ Down", UInt16(kVK_DownArrow))
    ]

    public static func displayName(for keyCode: UInt16) -> String {
        switch Int(keyCode) {
        case kVK_ANSI_A: return "A"
        case kVK_ANSI_B: return "B"
        case kVK_ANSI_C: return "C"
        case kVK_ANSI_D: return "D"
        case kVK_ANSI_E: return "E"
        case kVK_ANSI_F: return "F"
        case kVK_ANSI_G: return "G"
        case kVK_ANSI_H: return "H"
        case kVK_ANSI_I: return "I"
        case kVK_ANSI_J: return "J"
        case kVK_ANSI_K: return "K"
        case kVK_ANSI_L: return "L"
        case kVK_ANSI_M: return "M"
        case kVK_ANSI_N: return "N"
        case kVK_ANSI_O: return "O"
        case kVK_ANSI_P: return "P"
        case kVK_ANSI_Q: return "Q"
        case kVK_ANSI_R: return "R"
        case kVK_ANSI_S: return "S"
        case kVK_ANSI_T: return "T"
        case kVK_ANSI_U: return "U"
        case kVK_ANSI_V: return "V"
        case kVK_ANSI_W: return "W"
        case kVK_ANSI_X: return "X"
        case kVK_ANSI_Y: return "Y"
        case kVK_ANSI_Z: return "Z"

        case kVK_ANSI_0: return "0"
        case kVK_ANSI_1: return "1"
        case kVK_ANSI_2: return "2"
        case kVK_ANSI_3: return "3"
        case kVK_ANSI_4: return "4"
        case kVK_ANSI_5: return "5"
        case kVK_ANSI_6: return "6"
        case kVK_ANSI_7: return "7"
        case kVK_ANSI_8: return "8"
        case kVK_ANSI_9: return "9"

        case kVK_ANSI_Minus: return "-"
        case kVK_ANSI_Equal: return "="
        case kVK_ANSI_LeftBracket: return "["
        case kVK_ANSI_RightBracket: return "]"
        case kVK_ANSI_Backslash: return "\\"
        case kVK_ANSI_Semicolon: return ";"
        case kVK_ANSI_Quote: return "'"
        case kVK_ANSI_Comma: return ","
        case kVK_ANSI_Period: return "."
        case kVK_ANSI_Slash: return "/"
        case kVK_ANSI_Grave: return "`"
        case kVK_ISO_Section: return "§"

        case kVK_Return: return "↩"
        case kVK_Tab: return "⇥"
        case kVK_Space: return "Space"
        case kVK_Delete: return "⌫"
        case kVK_ForwardDelete: return "⌦"
        case kVK_Escape: return "⎋"
        case kVK_Help: return "Help"

        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        case kVK_UpArrow: return "↑"
        case kVK_DownArrow: return "↓"
        case kVK_Home: return "↖"
        case kVK_End: return "↘"
        case kVK_PageUp: return "⇞"
        case kVK_PageDown: return "⇟"

        case kVK_F1: return "F1"
        case kVK_F2: return "F2"
        case kVK_F3: return "F3"
        case kVK_F4: return "F4"
        case kVK_F5: return "F5"
        case kVK_F6: return "F6"
        case kVK_F7: return "F7"
        case kVK_F8: return "F8"
        case kVK_F9: return "F9"
        case kVK_F10: return "F10"
        case kVK_F11: return "F11"
        case kVK_F12: return "F12"
        case kVK_F13: return "F13"
        case kVK_F14: return "F14"
        case kVK_F15: return "F15"
        case kVK_F16: return "F16"
        case kVK_F17: return "F17"
        case kVK_F18: return "F18"
        case kVK_F19: return "F19"
        case kVK_F20: return "F20"

        case kVK_VolumeUp: return "Vol+"
        case kVK_VolumeDown: return "Vol-"
        case kVK_Mute: return "Mute"

        case kVK_ANSI_Keypad0: return "Num0"
        case kVK_ANSI_Keypad1: return "Num1"
        case kVK_ANSI_Keypad2: return "Num2"
        case kVK_ANSI_Keypad3: return "Num3"
        case kVK_ANSI_Keypad4: return "Num4"
        case kVK_ANSI_Keypad5: return "Num5"
        case kVK_ANSI_Keypad6: return "Num6"
        case kVK_ANSI_Keypad7: return "Num7"
        case kVK_ANSI_Keypad8: return "Num8"
        case kVK_ANSI_Keypad9: return "Num9"
        case kVK_ANSI_KeypadDecimal: return "Num."
        case kVK_ANSI_KeypadEquals: return "Num="
        case kVK_ANSI_KeypadClear: return "Clear"
        case kVK_ANSI_KeypadEnter: return "⌤"
        case kVK_ANSI_KeypadPlus: return "Num+"
        case kVK_ANSI_KeypadMinus: return "Num-"
        case kVK_ANSI_KeypadMultiply: return "Num*"
        case kVK_ANSI_KeypadDivide: return "Num/"

        // Apple Silicon / Magic Keyboard genişletilmiş üst sıra tuş kodları
        case 131: return "Launchpad"
        case 144: return "Brightness+"
        case 145: return "Brightness-"
        case 160: return "Mission Control"
        case 176: return "Dictation"
        case 177: return "Spotlight"
        case 178: return "Focus"

        default:
            return "Key(\(keyCode))"
        }
    }

    /// Yalnızca modifier tuşlarına basıldığında kısayol kaydı yapılmaması için kontrol.
    public static func isModifierKeyCode(_ keyCode: UInt16) -> Bool {
        switch Int(keyCode) {
        case kVK_Command, kVK_RightCommand,
             kVK_Shift, kVK_RightShift,
             kVK_Option, kVK_RightOption,
             kVK_Control, kVK_RightControl,
             kVK_CapsLock, kVK_Function:
            return true
        default:
            return false
        }
    }
}
