import SideClickCore
import SwiftUI

/// `building-components` tasarım belirteçleri (Design Tokens) mimarisi:
/// Renk, yüzey, köşe yarıçapı ve boşluk katmanlarını tema, renk şeması ve yüksek kontrasttan semantik olarak çözer.
public struct SideClickTokens: Sendable {
    public let accent: Color
    public let accentSoft: Color
    public let accentBorder: Color
    public let accentGlow: Color

    public let surfaceCanvas: Color
    public let surfaceCard: Color
    public let surfaceCardElevated: Color
    public let surfaceControl: Color

    public let borderSubtle: Color
    public let borderStrong: Color

    public let statusPositive: Color
    public let statusWarning: Color
    public let statusDanger: Color

    public let isDark: Bool
    public let usesFrostedGlass: Bool
    public let isHighContrast: Bool

    public enum Radius {
        public static let sm: CGFloat = 7
        public static let md: CGFloat = 10
        public static let lg: CGFloat = 14
        public static let xl: CGFloat = 18
    }

    public enum Space {
        public static let xs: CGFloat = 6
        public static let sm: CGFloat = 10
        public static let md: CGFloat = 14
        public static let lg: CGFloat = 18
    }

    /// Single source of truth for displaying SideClick version and build number across all views.
    public static var formattedAppVersion: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.2.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "25"
        return "v\(short) (\(build))"
    }

    public static func resolve(
        theme: ThemeConfig,
        colorScheme: ColorScheme,
        contrast: ColorSchemeContrast = .standard
    ) -> SideClickTokens {
        let dark = (colorScheme == .dark)
        let highContrast = (contrast == .increased)
        let frosted = theme.surfaceStyle.usesFrostedBlur
        let intensity = ConfigStore.clampFinite(theme.glassIntensity, to: 0.2...1.0, default: 0.65)
        let accent = theme.accentColor.swiftUIColor

        let cardAlpha: Double
        if frosted {
            let base = dark ? (0.10 + intensity * 0.14) : (0.48 + intensity * 0.26)
            cardAlpha = min(1.0, highContrast ? base + 0.14 : base)
        } else {
            cardAlpha = dark ? (highContrast ? 0.18 : 0.12) : (highContrast ? 0.09 : 0.05)
        }

        let elevatedAlpha: Double = frosted
            ? min(1.0, (dark ? (0.15 + intensity * 0.16) : (0.62 + intensity * 0.24)) + (highContrast ? 0.12 : 0))
            : (dark ? (highContrast ? 0.24 : 0.17) : (highContrast ? 0.12 : 0.08))

        let subtleBorderAlpha = dark
            ? (highContrast ? 0.28 : 0.11)
            : (highContrast ? 0.24 : 0.09)
        let strongBorderAlpha = dark
            ? (highContrast ? 0.42 : 0.20)
            : (highContrast ? 0.36 : 0.16)

        // Adaptive WCAG-conscious semantic hues (darker in Light Mode, vibrant in Dark Mode)
        let positive = dark
            ? Color(red: 0.24, green: 0.84, blue: 0.50)
            : Color(red: 0.08, green: 0.52, blue: 0.27)
        let warning = dark
            ? Color(red: 1.0, green: 0.66, blue: 0.20)
            : Color(red: 0.70, green: 0.38, blue: 0.0)
        let danger = dark
            ? Color(red: 0.96, green: 0.36, blue: 0.34)
            : Color(red: 0.78, green: 0.14, blue: 0.14)

        return SideClickTokens(
            accent: accent,
            accentSoft: accent.opacity(dark ? (highContrast ? 0.28 : 0.20) : (highContrast ? 0.20 : 0.14)),
            accentBorder: accent.opacity(dark ? (highContrast ? 0.78 : 0.55) : (highContrast ? 0.68 : 0.42)),
            accentGlow: accent.opacity(dark ? 0.45 : 0.30),
            surfaceCanvas: frosted
                ? (dark ? Color.black.opacity(0.18) : Color.white.opacity(0.22))
                : Color(nsColor: .windowBackgroundColor),
            surfaceCard: frosted
                ? (dark ? Color.white.opacity(cardAlpha * 0.55) : Color.white.opacity(cardAlpha))
                : Color.secondary.opacity(cardAlpha),
            surfaceCardElevated: frosted
                ? (dark ? Color.white.opacity(elevatedAlpha * 0.65) : Color.white.opacity(elevatedAlpha))
                : Color.secondary.opacity(elevatedAlpha),
            surfaceControl: dark ? Color.white.opacity(highContrast ? 0.14 : 0.08) : Color.black.opacity(highContrast ? 0.09 : 0.05),
            borderSubtle: dark ? Color.white.opacity(subtleBorderAlpha) : Color.black.opacity(subtleBorderAlpha),
            borderStrong: dark ? Color.white.opacity(strongBorderAlpha) : Color.black.opacity(strongBorderAlpha),
            statusPositive: positive,
            statusWarning: warning,
            statusDanger: danger,
            isDark: dark,
            usesFrostedGlass: frosted,
            isHighContrast: highContrast
        )
    }
}
