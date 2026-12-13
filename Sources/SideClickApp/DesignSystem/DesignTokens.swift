import SideClickCore
import SwiftUI

/// `building-components` tasarım belirteçleri (Design Tokens) mimarisi:
/// Renk, yüzey, köşe yarıçapı ve boşluk katmanlarını tema ve renk şemasından semantik olarak çözer.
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

    public static func resolve(theme: ThemeConfig, colorScheme: ColorScheme) -> SideClickTokens {
        let dark = (colorScheme == .dark)
        let frosted = theme.surfaceStyle.usesFrostedBlur
        let intensity = ConfigStore.clampFinite(theme.glassIntensity, to: 0.2...1.0, default: 0.65)
        let accent = theme.accentColor.swiftUIColor

        let cardAlpha: Double
        if frosted {
            cardAlpha = dark ? (0.10 + intensity * 0.14) : (0.48 + intensity * 0.26)
        } else {
            cardAlpha = dark ? 0.12 : 0.05
        }

        let elevatedAlpha: Double = frosted
            ? (dark ? (0.15 + intensity * 0.16) : (0.62 + intensity * 0.24))
            : (dark ? 0.17 : 0.08)

        return SideClickTokens(
            accent: accent,
            accentSoft: accent.opacity(dark ? 0.20 : 0.14),
            accentBorder: accent.opacity(dark ? 0.55 : 0.42),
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
            surfaceControl: dark ? Color.white.opacity(0.08) : Color.black.opacity(0.05),
            borderSubtle: dark ? Color.white.opacity(0.11) : Color.black.opacity(0.09),
            borderStrong: dark ? Color.white.opacity(0.20) : Color.black.opacity(0.16),
            statusPositive: Color(red: 0.18, green: 0.78, blue: 0.45),
            statusWarning: Color.orange,
            statusDanger: Color(red: 0.92, green: 0.26, blue: 0.24),
            isDark: dark,
            usesFrostedGlass: frosted
        )
    }
}
