import Foundation

/// Optional action triggered when right-clicking the SideClick menu bar status icon (US-3.2).
/// Defaults to `.off` so existing menu bar behavior is preserved unless explicitly opted in.
public enum MenuBarRightClickAction: String, CaseIterable, Codable, Identifiable, Equatable, Sendable {
    case off
    case toggleGlobalPause
    case toggleReverseScroll
    case openMouseTest

    /// Safe default action for all new and migrated configurations (always `.off`).
    public static let defaultAction: MenuBarRightClickAction = .off

    /// Initializes to the opt-in default (`.off`).
    public init() {
        self = .off
    }

    public var id: String { rawValue }

    /// Localized display title for the currently active app language.
    public var displayTitle: String {
        displayTitle(language: AppLanguage.current)
    }

    /// Jargon-free localized display title across all 8 supported languages.
    public func displayTitle(language: AppLanguage = AppLanguage.current) -> String {
        switch self {
        case .off:
            return QuickWinsStrings.text(.menuBarRightClickOff, language: language)
        case .toggleGlobalPause:
            return QuickWinsStrings.text(.menuBarRightClickToggleGlobalPause, language: language)
        case .toggleReverseScroll:
            return QuickWinsStrings.text(.menuBarRightClickToggleReverseScroll, language: language)
        case .openMouseTest:
            return QuickWinsStrings.text(.menuBarRightClickOpenMouseTest, language: language)
        }
    }

    /// Semantic SF Symbol for pairing icon and text in pickers and menus.
    public var sfSymbolName: String {
        switch self {
        case .off:
            return "nosign"
        case .toggleGlobalPause:
            return "pause.circle"
        case .toggleReverseScroll:
            return "arrow.up.arrow.down"
        case .openMouseTest:
            return "waveform.path.ecg"
        }
    }
}
