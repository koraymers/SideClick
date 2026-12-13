import Foundation

/// Kaydırma sırasında basılı tutularak davranışı değiştiren tekil modifier tuşu (Mos Toggle/Dash/Block).
public enum ScrollModifierKey: String, Codable, CaseIterable, Identifiable, Sendable {
    case none
    case shift
    case option
    case control
    case command

    public var id: String { rawValue }

    public var title: String {
        localizedTitle(language: AppLanguage.current)
    }

    public func localizedTitle(language: AppLanguage) -> String {
        switch self {
        case .none: return L10n.text(.scrollModNone, language: language)
        case .shift: return L10n.text(.scrollModShift, language: language)
        case .option: return L10n.text(.scrollModOption, language: language)
        case .control: return L10n.text(.scrollModControl, language: language)
        case .command: return L10n.text(.scrollModCommand, language: language)
        }
    }

    public var modifierFlag: ModifierFlags? {
        switch self {
        case .none: return nil
        case .shift: return .shift
        case .option: return .option
        case .control: return .control
        case .command: return .command
        }
    }

    public func isActive(in flags: ModifierFlags) -> Bool {
        guard let required = modifierFlag else { return false }
        return flags.contains(required)
    }
}

/// Tek tıkla seçilebilen hazır kaydırma profilleri (Default, iPhone gibi ağır, Trackpad akıcı, Hızlı, Klasik).
public enum ScrollPreset: String, Codable, CaseIterable, Identifiable, Sendable {
    case defaultBalanced
    case iphoneWeighted
    case trackpadSmooth
    case fastCrisp
    case classicRaw

    public var id: String { rawValue }

    public var title: String {
        localizedTitle(language: AppLanguage.current)
    }

    public func localizedTitle(language: AppLanguage) -> String {
        switch self {
        case .defaultBalanced: return L10n.text(.scrollPresetDefaultTitle, language: language)
        case .iphoneWeighted: return L10n.text(.scrollPresetIPhoneTitle, language: language)
        case .trackpadSmooth: return L10n.text(.scrollPresetTrackpadTitle, language: language)
        case .fastCrisp: return L10n.text(.scrollPresetFastTitle, language: language)
        case .classicRaw: return L10n.text(.scrollPresetClassicTitle, language: language)
        }
    }

    public var subtitle: String {
        localizedSubtitle(language: AppLanguage.current)
    }

    public func localizedSubtitle(language: AppLanguage) -> String {
        switch self {
        case .defaultBalanced: return L10n.text(.scrollPresetDefaultDesc, language: language)
        case .iphoneWeighted: return L10n.text(.scrollPresetIPhoneDesc, language: language)
        case .trackpadSmooth: return L10n.text(.scrollPresetTrackpadDesc, language: language)
        case .fastCrisp: return L10n.text(.scrollPresetFastDesc, language: language)
        case .classicRaw: return L10n.text(.scrollPresetClassicDesc, language: language)
        }
    }

    public var sfSymbolName: String {
        switch self {
        case .defaultBalanced: return "slider.horizontal.3"
        case .iphoneWeighted: return "iphone"
        case .trackpadSmooth: return "hand.draw"
        case .fastCrisp: return "bolt.fill"
        case .classicRaw: return "computermouse"
        }
    }

    public var smoothEnabled: Bool {
        self != .classicRaw
    }

    public var step: Double {
        switch self {
        case .defaultBalanced: return 35.0
        case .iphoneWeighted: return 26.0
        case .trackpadSmooth: return 32.0
        case .fastCrisp: return 52.0
        case .classicRaw: return 35.0
        }
    }

    public var speed: Double {
        switch self {
        case .defaultBalanced: return 3.0
        case .iphoneWeighted: return 2.2
        case .trackpadSmooth: return 3.4
        case .fastCrisp: return 4.8
        case .classicRaw: return 1.0
        }
    }

    public var duration: Double {
        switch self {
        case .defaultBalanced: return 2.2
        case .iphoneWeighted: return 3.4
        case .trackpadSmooth: return 2.6
        case .fastCrisp: return 1.2
        case .classicRaw: return 1.0
        }
    }

    /// Verilen ScrollConfig'e bu profilin fizik ayarlarını uygular (ters kaydırma ve kısayol tuşlarını korur).
    public func apply(to config: inout ScrollConfig) {
        config.smoothScrollEnabled = smoothEnabled
        config.step = step
        config.speed = speed
        config.duration = duration
    }

    /// Mevcut kaydırma ayarının bu profille eşleşip eşleşmediğini kontrol eder.
    public func matches(_ config: ScrollConfig) -> Bool {
        if self == .classicRaw {
            return !config.smoothScrollEnabled
        }
        return config.smoothScrollEnabled
            && abs(config.step - step) < 0.5
            && abs(config.speed - speed) < 0.15
            && abs(config.duration - duration) < 0.08
    }
}

/// Mos ilhamlı harici fare kaydırma ayarları (Trackpad olaylarına dokunmaz).
public struct ScrollConfig: Codable, Equatable, Sendable {
    public var smoothScrollEnabled: Bool
    public var reverseScrollEnabled: Bool
    public var reverseHorizontalEnabled: Bool
    public var blockHorizontalEnabled: Bool

    public var step: Double
    public var speed: Double
    public var duration: Double

    public var horizontalToggleKey: ScrollModifierKey
    public var dashKey: ScrollModifierKey
    public var dashMultiplier: Double
    public var blockSmoothKey: ScrollModifierKey

    public init(
        smoothScrollEnabled: Bool = true,
        reverseScrollEnabled: Bool = false,
        reverseHorizontalEnabled: Bool = false,
        blockHorizontalEnabled: Bool = false,
        step: Double = ScrollPreset.iphoneWeighted.step,
        speed: Double = ScrollPreset.iphoneWeighted.speed,
        duration: Double = ScrollPreset.iphoneWeighted.duration,
        horizontalToggleKey: ScrollModifierKey = .shift,
        dashKey: ScrollModifierKey = .option,
        dashMultiplier: Double = 3.0,
        blockSmoothKey: ScrollModifierKey = .control
    ) {
        self.smoothScrollEnabled = smoothScrollEnabled
        self.reverseScrollEnabled = reverseScrollEnabled
        self.reverseHorizontalEnabled = reverseHorizontalEnabled
        self.blockHorizontalEnabled = blockHorizontalEnabled
        self.step = step
        self.speed = speed
        self.duration = duration
        self.horizontalToggleKey = horizontalToggleKey
        self.dashKey = dashKey
        self.dashMultiplier = dashMultiplier
        self.blockSmoothKey = blockSmoothKey
    }
}
