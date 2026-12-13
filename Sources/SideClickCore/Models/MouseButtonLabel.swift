import Foundation

/// macOS fare buton numaralarını aktif macOS dilinde (TR/EN) okunabilir etiketlere çevirir.
public enum MouseButtonLabel {
    /// Güvenlik gereği sol (0) ve sağ (1) tık hiçbir zaman yeniden atanmaz.
    public static let minimumRemappableButton = 2

    public static func isRemappable(_ buttonNumber: Int) -> Bool {
        buttonNumber >= minimumRemappableButton && buttonNumber <= 31
    }

    public static func title(for buttonNumber: Int, language: AppLanguage = AppLanguage.current) -> String {
        switch buttonNumber {
        case 0: return L10n.text(.mouseButtonLeftProtected, language: language)
        case 1: return L10n.text(.mouseButtonRightProtected, language: language)
        case 2: return L10n.text(.mouseButtonMiddle, language: language)
        case 3: return L10n.text(.mouseButtonSide1, language: language)
        case 4: return L10n.text(.mouseButtonSide2, language: language)
        default:
            return L10n.extraMouseButton(buttonNumber, language: language)
        }
    }

    public static func shortBadge(for buttonNumber: Int) -> String {
        switch buttonNumber {
        case 2: return "M3"
        case 3: return "M4"
        case 4: return "M5"
        default: return "B\(buttonNumber)"
        }
    }
}
