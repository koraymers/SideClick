import Foundation

/// Uygulamanın cam / buzlu yüzey görünüm stili (macOS Frosted Glassmorphism + klasik).
public enum AppSurfaceStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    /// macOS buzlu cam efekti (sistem açık/koyu moduna uyumlu).
    case frostedGlass
    /// Koyu buzlu cam (her zaman koyu cam görünüm).
    case frostedDark
    /// Açık buzlu cam (her zaman açık cam görünüm).
    case frostedLight
    /// Standart sade macOS pencere görünümü.
    case classicSystem

    public var id: String { rawValue }

    public var title: String {
        localizedTitle(language: AppLanguage.current)
    }

    public func localizedTitle(language: AppLanguage) -> String {
        switch self {
        case .frostedGlass: return L10n.text(.themeStyleFrostedAuto, language: language)
        case .frostedDark: return L10n.text(.themeStyleFrostedDark, language: language)
        case .frostedLight: return L10n.text(.themeStyleFrostedLight, language: language)
        case .classicSystem: return L10n.text(.themeStyleClassic, language: language)
        }
    }

    public var usesFrostedBlur: Bool {
        self != .classicSystem
    }
}

/// 8 farklı buton ve vurgu renk teması (varsayılan: Studio Violet / `.purple`).
/// Ham değerler (`rawValue`) eski kullanıcı yapılandırmalarıyla tam uyumlu tutulmuştur.
public enum AppAccentColor: String, Codable, CaseIterable, Identifiable, Sendable {
    case amber
    case blue
    case green
    case cyan
    case purple
    case pink
    case orange
    case red

    public var id: String { rawValue }

    /// Varsayılan sRGB (r, g, b) bileşenleri (0.0...1.0) — Studio v2.0 Koyu mod WCAG 2.1 AA paleti.
    public var rgbComponents: (red: Double, green: Double, blue: Double) {
        rgbComponents(isDark: true)
    }

    /// Renk şemasına (Açık/Koyu) göre WCAG 2.1 AA uyumlu sRGB bileşenleri.
    public func rgbComponents(isDark: Bool) -> (red: Double, green: Double, blue: Double) {
        if isDark {
            switch self {
            case .purple: return (0x8B / 255.0, 0x6E / 255.0, 0xFF / 255.0) // #8B6EFF
            case .amber:  return (0xF5 / 255.0, 0xB8 / 255.0, 0x41 / 255.0) // #F5B841
            case .blue:   return (0x6C / 255.0, 0xA6 / 255.0, 0xFF / 255.0) // #6CA6FF
            case .green:  return (0x4A / 255.0, 0xDE / 255.0, 0x80 / 255.0) // #4ADE80
            case .cyan:   return (0x38 / 255.0, 0xD1 / 255.0, 0xF0 / 255.0) // #38D1F0
            case .pink:   return (0xF4 / 255.0, 0x72 / 255.0, 0xB6 / 255.0) // #F472B6
            case .orange: return (0xFB / 255.0, 0x92 / 255.0, 0x3C / 255.0) // #FB923C
            case .red:    return (0xF8 / 255.0, 0x71 / 255.0, 0x71 / 255.0) // #F87171
            }
        } else {
            switch self {
            case .purple: return (0x6D / 255.0, 0x4A / 255.0, 0xFF / 255.0) // #6D4AFF
            case .amber:  return (0x9A / 255.0, 0x5B / 255.0, 0x00 / 255.0) // #9A5B00
            case .blue:   return (0x1D / 255.0, 0x5F / 255.0, 0xD6 / 255.0) // #1D5FD6
            case .green:  return (0x15 / 255.0, 0x7A / 255.0, 0x46 / 255.0) // #157A46
            case .cyan:   return (0x05 / 255.0, 0x6F / 255.0, 0x8C / 255.0) // #056F8C
            case .pink:   return (0xBE / 255.0, 0x1E / 255.0, 0x63 / 255.0) // #BE1E63
            case .orange: return (0xB2 / 255.0, 0x46 / 255.0, 0x00 / 255.0) // #B24600
            case .red:    return (0xC8 / 255.0, 0x28 / 255.0, 0x2B / 255.0) // #C8282B
            }
        }
    }

    /// Dolu vurgu rengi üzerindeki metin/ikon rengi (Dark: #0E0F14, Light: #FFFFFF).
    public func onAccentRGB(isDark: Bool) -> (red: Double, green: Double, blue: Double) {
        if isDark {
            return (0x0E / 255.0, 0x0F / 255.0, 0x14 / 255.0) // #0E0F14
        } else {
            return (1.0, 1.0, 1.0) // #FFFFFF
        }
    }

    /// Elevated / control ve hafif tinted rozetler üzerinde >= 4.5:1 kontrast veren metin rengi.
    public func elevatedTextRGB(isDark: Bool) -> (red: Double, green: Double, blue: Double) {
        if isDark {
            switch self {
            case .purple: return (0xA7 / 255.0, 0x94 / 255.0, 0xFF / 255.0) // #A794FF
            case .red:    return (0xFC / 255.0, 0xA5 / 255.0, 0xA5 / 255.0) // #FCA5A5
            default:      return rgbComponents(isDark: true)
            }
        } else {
            switch self {
            case .purple: return (0x5A / 255.0, 0x35 / 255.0, 0xF0 / 255.0) // #5A35F0
            case .amber:  return (0x80 / 255.0, 0x4B / 255.0, 0x00 / 255.0) // #804B00
            case .blue:   return (0x16 / 255.0, 0x4B / 255.0, 0xB0 / 255.0) // #164BB0
            case .green:  return (0x11 / 255.0, 0x66 / 255.0, 0x3A / 255.0) // #11663A
            case .cyan:   return (0x04 / 255.0, 0x5B / 255.0, 0x73 / 255.0) // #045B73
            case .pink:   return (0x9F / 255.0, 0x17 / 255.0, 0x52 / 255.0) // #9F1752
            case .orange: return (0x94 / 255.0, 0x39 / 255.0, 0x00 / 255.0) // #943900
            case .red:    return (0xB0 / 255.0, 0x20 / 255.0, 0x24 / 255.0) // #B02024
            }
        }
    }

    public var hexString: String {
        hexString(isDark: true)
    }

    public func hexString(isDark: Bool) -> String {
        let c = rgbComponents(isDark: isDark)
        let r = Int((c.red * 255.0).rounded())
        let g = Int((c.green * 255.0).rounded())
        let b = Int((c.blue * 255.0).rounded())
        return String(format: "#%02X%02X%02X", r, g, b)
    }

    public var title: String {
        localizedTitle(language: AppLanguage.current)
    }

    public func localizedTitle(language: AppLanguage) -> String {
        switch self {
        case .amber:  return L10n.text(.colorAmber, language: language)
        case .blue:   return L10n.text(.colorBlue, language: language)
        case .green:  return L10n.text(.colorGreen, language: language)
        case .cyan:   return L10n.text(.colorCyan, language: language)
        case .purple: return L10n.text(.colorPurple, language: language)
        case .pink:   return L10n.text(.colorPink, language: language)
        case .orange: return L10n.text(.colorOrange, language: language)
        case .red:    return L10n.text(.colorRed, language: language)
        }
    }
}

/// Uygulamanın kalıcı tema, buzlu cam yoğunluğu ve opsiyonel dil tercihi.
public struct ThemeConfig: Codable, Equatable, Sendable {
    public var surfaceStyle: AppSurfaceStyle
    public var accentColor: AppAccentColor
    /// Buzlu cam katmanının şeffaflık/yoğunluk ayarı (0.2...1.0).
    public var glassIntensity: Double
    /// nil ise macOS sistem dilini otomatik kullanır; seçilirse kullanıcı tercihini uygular.
    public var languageOverride: AppLanguage?

    public init(
        surfaceStyle: AppSurfaceStyle = .frostedGlass,
        accentColor: AppAccentColor = .purple,
        glassIntensity: Double = 0.65,
        languageOverride: AppLanguage? = nil
    ) {
        self.surfaceStyle = surfaceStyle
        self.accentColor = accentColor
        self.glassIntensity = glassIntensity
        self.languageOverride = languageOverride
    }
}
