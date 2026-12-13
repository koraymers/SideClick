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

/// 8 farklı buton ve vurgu renk teması (Sarı/Amber, Mavi, Yeşil, Turkuaz, Mor, Pembe, Turuncu, Kırmızı).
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

    /// sRGB (r, g, b) bileşenleri (0.0...1.0) — SwiftUI Color ve testler için tutarlı tokenlar.
    public var rgbComponents: (red: Double, green: Double, blue: Double) {
        switch self {
        case .amber:  return (0.96, 0.68, 0.08) // #F5AD14
        case .blue:   return (0.23, 0.51, 0.96) // #3B82F6
        case .green:  return (0.06, 0.73, 0.51) // #10B981
        case .cyan:   return (0.02, 0.71, 0.83) // #06B6D4
        case .purple: return (0.55, 0.36, 0.96) // #8B5CF6
        case .pink:   return (0.93, 0.28, 0.60) // #EC4899
        case .orange: return (0.98, 0.45, 0.09) // #F97316
        case .red:    return (0.94, 0.27, 0.27) // #EF4444
        }
    }

    public var hexString: String {
        switch self {
        case .amber:  return "#F5AD14"
        case .blue:   return "#3B82F6"
        case .green:  return "#10B981"
        case .cyan:   return "#06B6D4"
        case .purple: return "#8B5CF6"
        case .pink:   return "#EC4899"
        case .orange: return "#F97316"
        case .red:    return "#EF4444"
        }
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
        accentColor: AppAccentColor = .amber,
        glassIntensity: Double = 0.65,
        languageOverride: AppLanguage? = nil
    ) {
        self.surfaceStyle = surfaceStyle
        self.accentColor = accentColor
        self.glassIntensity = glassIntensity
        self.languageOverride = languageOverride
    }
}
