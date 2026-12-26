import AppKit
import SideClickCore
import SwiftUI

/// SideClick v2.0 Studio tasarım belirteçleri (Design Tokens).
/// Light + Dark WCAG 2.1 AA (>= 4.5:1) doğrulanmış palet ve macOS 13+ uyumlu Motion token'ları.
public struct SideClickTokens: Sendable {
    public let accent: Color
    public let accentText: Color
    public let onAccent: Color
    public let accentSoft: Color
    public let accentBorder: Color
    public let accentGlow: Color

    public let textPrimary: Color
    public let textSecondary: Color
    public let textMuted: Color

    public let surfaceCanvas: Color
    public let surfaceRail: Color
    public let surfaceCard: Color
    public let surfaceCardElevated: Color
    public let surfaceControl: Color

    public let borderSubtle: Color
    public let borderStrong: Color

    public let statusPositive: Color
    public let statusPositiveText: Color
    public let statusWarning: Color
    public let statusWarningText: Color
    public let statusDanger: Color
    public let statusDangerText: Color

    public let isDark: Bool
    public let usesFrostedGlass: Bool
    public let isHighContrast: Bool

    public enum Radius {
        public static let xs: CGFloat = 6
        public static let sm: CGFloat = 8
        public static let md: CGFloat = 12
        public static let lg: CGFloat = 16
        public static let xl: CGFloat = 20
        public static let pill: CGFloat = 999
    }

    public enum Space {
        public static let xxs: CGFloat = 4
        public static let xs: CGFloat = 8
        public static let sm: CGFloat = 12
        public static let md: CGFloat = 16
        public static let lg: CGFloat = 20
        public static let xl: CGFloat = 24
        public static let xxl: CGFloat = 32
    }

    /// Phase 2 Motion & Micro-Interaction tokens — strictly macOS 13+ API-safe
    /// (`.timingCurve` and `.spring(response:dampingFraction: 1.0)` only; zero bounce, zero ease-in).
    public enum Motion {
        public static let snappyDuration: Double = 0.14
        public static let snappyExitDuration: Double = 0.12
        public static let gentleDuration: Double = 0.22
        public static let gentleExitDuration: Double = 0.15
        public static let drawerDuration: Double = 0.26
        public static let drawerExitDuration: Double = 0.18
        public static let popoverDuration: Double = 0.20
        public static let popoverExitDuration: Double = 0.14
        public static let wheelOpenDuration: Double = 0.16
        public static let wheelSliceHoverDuration: Double = 0.12
        public static let hotspotPulseDuration: Double = 0.26
        public static let osdEnterDuration: Double = 0.16
        public static let osdExitDuration: Double = 0.12

        public static let snappy = Animation.timingCurve(0.23, 1.0, 0.32, 1.0, duration: snappyDuration)
        public static let snappyExit = Animation.timingCurve(0.23, 1.0, 0.32, 1.0, duration: snappyExitDuration)
        public static let gentle = Animation.timingCurve(0.22, 1.0, 0.36, 1.0, duration: gentleDuration)
        public static let gentleExit = Animation.timingCurve(0.22, 1.0, 0.36, 1.0, duration: gentleExitDuration)
        public static let drawer = Animation.timingCurve(0.32, 0.72, 0.0, 1.0, duration: drawerDuration)
        public static let drawerExit = Animation.timingCurve(0.32, 0.72, 0.0, 1.0, duration: drawerExitDuration)
        public static let popover = Animation.timingCurve(0.22, 1.0, 0.36, 1.0, duration: popoverDuration)
        public static let popoverExit = Animation.timingCurve(0.22, 1.0, 0.36, 1.0, duration: popoverExitDuration)
        public static let wheelOpen = Animation.spring(response: 0.18, dampingFraction: 1.0)
        public static let wheelSliceHover = Animation.timingCurve(0.23, 1.0, 0.32, 1.0, duration: wheelSliceHoverDuration)
        public static let hotspotPulse = Animation.timingCurve(0.22, 1.0, 0.36, 1.0, duration: hotspotPulseDuration)
        public static let osdEnter = Animation.timingCurve(0.23, 1.0, 0.32, 1.0, duration: osdEnterDuration)
        public static let osdExit = Animation.timingCurve(0.23, 1.0, 0.32, 1.0, duration: osdExitDuration)
        public static let tabIndicator = Animation.spring(response: 0.22, dampingFraction: 1.0)

        // Dock Preview, Native Cmd+Tab Strip, Active Indicator, Window Snap & Lyrics Drawer
        public static let dockPopoverEnterDuration: Double = 0.14
        public static let dockPopoverMorphDuration: Double = 0.16
        public static let dockPopoverExitDuration: Double = 0.12
        public static let cmdTabStripEnterDuration: Double = 0.09
        public static let cmdTabStripExitDuration: Double = 0.09
        public static let dockIndicatorGlideDuration: Double = 0.18
        public static let dockIndicatorRevealDuration: Double = 0.12
        public static let snapGhostEnterDuration: Double = 0.11
        public static let snapGhostMorphDuration: Double = 0.13
        public static let snapGhostExitDuration: Double = 0.10
        public static let lyricsDrawerExpandDuration: Double = 0.15
        public static let lyricsDrawerCollapseDuration: Double = 0.12

        public static let dockPopoverEnter = Animation.timingCurve(0.23, 1.0, 0.32, 1.0, duration: dockPopoverEnterDuration)
        public static let dockPopoverMorph = Animation.timingCurve(0.22, 1.0, 0.36, 1.0, duration: dockPopoverMorphDuration)
        public static let dockPopoverExit = Animation.timingCurve(0.23, 1.0, 0.32, 1.0, duration: dockPopoverExitDuration)
        public static let cmdTabStripEnter = Animation.timingCurve(0.23, 1.0, 0.32, 1.0, duration: cmdTabStripEnterDuration)
        public static let cmdTabStripExit = Animation.timingCurve(0.23, 1.0, 0.32, 1.0, duration: cmdTabStripExitDuration)
        public static let dockIndicatorGlide = Animation.timingCurve(0.22, 1.0, 0.36, 1.0, duration: dockIndicatorGlideDuration)
        public static let dockIndicatorReveal = Animation.timingCurve(0.23, 1.0, 0.32, 1.0, duration: dockIndicatorRevealDuration)
        public static let snapGhostEnter = Animation.timingCurve(0.23, 1.0, 0.32, 1.0, duration: snapGhostEnterDuration)
        public static let snapGhostMorph = Animation.timingCurve(0.22, 1.0, 0.36, 1.0, duration: snapGhostMorphDuration)
        public static let snapGhostExit = Animation.timingCurve(0.23, 1.0, 0.32, 1.0, duration: snapGhostExitDuration)
        public static let lyricsDrawerExpand = Animation.timingCurve(0.22, 1.0, 0.36, 1.0, duration: lyricsDrawerExpandDuration)
        public static let lyricsDrawerCollapse = Animation.timingCurve(0.23, 1.0, 0.32, 1.0, duration: lyricsDrawerCollapseDuration)

        /// Single guardrail helper honoring macOS Reduce Motion.
        public static func resolve(
            _ animation: Animation,
            reduceMotion: Bool,
            opacityFallback: Double? = nil
        ) -> Animation? {
            if !reduceMotion {
                return animation
            }
            if let opacityFallback {
                return .easeOut(duration: opacityFallback)
            }
            return nil
        }
    }

    /// Single source of truth for displaying SideClick version and build number across all views.
    public static var formattedAppVersion: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "2.2.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "30"
        return "v\(short) (\(build))"
    }

    public static func resolve(
        theme: ThemeConfig,
        colorScheme: ColorScheme,
        contrast: ColorSchemeContrast = .standard,
        reduceTransparency: Bool? = nil
    ) -> SideClickTokens {
        let dark = (colorScheme == .dark)
        let highContrast = (contrast == .increased)
        let resolvedReduceTransparency = reduceTransparency ?? NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
        let frosted = theme.surfaceStyle.usesFrostedBlur && !resolvedReduceTransparency
        let accent = theme.accentColor.swiftUIColor(isDark: dark)
        let accentText = theme.accentColor.elevatedTextColor(isDark: dark)
        let onAccent = theme.accentColor.onAccentColor(isDark: dark)

        let surfaceCanvas = dark
            ? Color(red: 0x11 / 255.0, green: 0x12 / 255.0, blue: 0x16 / 255.0)
            : Color(red: 0xF4 / 255.0, green: 0xF5 / 255.0, blue: 0xF8 / 255.0)
        let surfaceRail = dark
            ? Color(red: 0x14 / 255.0, green: 0x16 / 255.0, blue: 0x1B / 255.0)
            : Color(red: 0xF4 / 255.0, green: 0xF5 / 255.0, blue: 0xF8 / 255.0)
        let surfaceCard = dark
            ? Color(red: 0x1B / 255.0, green: 0x1D / 255.0, blue: 0x24 / 255.0)
            : Color.white
        let surfaceElevated = dark
            ? Color(red: 0x23 / 255.0, green: 0x26 / 255.0, blue: 0x2F / 255.0)
            : Color.white
        let surfaceControl = dark
            ? Color(red: 0x26 / 255.0, green: 0x29 / 255.0, blue: 0x34 / 255.0)
            : Color(red: 0xEE / 255.0, green: 0xF0 / 255.0, blue: 0xF5 / 255.0)

        let textPrimary = dark
            ? Color(red: 0xF2 / 255.0, green: 0xF3 / 255.0, blue: 0xF7 / 255.0)
            : Color(red: 0x14 / 255.0, green: 0x16 / 255.0, blue: 0x1B / 255.0)
        let textSecondary = dark
            ? Color(red: 0xB2 / 255.0, green: 0xB7 / 255.0, blue: 0xC4 / 255.0)
            : Color(red: 0x4B / 255.0, green: 0x52 / 255.0, blue: 0x60 / 255.0)
        let textMuted = dark
            ? Color(red: 0x8F / 255.0, green: 0x96 / 255.0, blue: 0xA6 / 255.0)
            : Color(red: 0x5E / 255.0, green: 0x65 / 255.0, blue: 0x75 / 255.0)

        let subtleAlpha: Double = highContrast ? 0.22 : 0.08
        let strongAlpha: Double = highContrast ? 0.34 : 0.16

        let positive = dark
            ? Color(red: 0x4A / 255.0, green: 0xDE / 255.0, blue: 0x80 / 255.0)
            : Color(red: 0x15 / 255.0, green: 0x7A / 255.0, blue: 0x46 / 255.0)
        let positiveText = dark
            ? positive
            : Color(red: 0x11 / 255.0, green: 0x66 / 255.0, blue: 0x3A / 255.0)

        let warning = dark
            ? Color(red: 0xF5 / 255.0, green: 0xB8 / 255.0, blue: 0x41 / 255.0)
            : Color(red: 0x9A / 255.0, green: 0x5B / 255.0, blue: 0x00 / 255.0)
        let warningText = dark
            ? warning
            : Color(red: 0x80 / 255.0, green: 0x4B / 255.0, blue: 0x00 / 255.0)

        let danger = dark
            ? Color(red: 0xF8 / 255.0, green: 0x71 / 255.0, blue: 0x71 / 255.0)
            : Color(red: 0xC8 / 255.0, green: 0x28 / 255.0, blue: 0x2B / 255.0)
        let dangerText = dark
            ? Color(red: 0xFC / 255.0, green: 0xA5 / 255.0, blue: 0xA5 / 255.0)
            : Color(red: 0xB0 / 255.0, green: 0x20 / 255.0, blue: 0x24 / 255.0)

        return SideClickTokens(
            accent: accent,
            accentText: accentText,
            onAccent: onAccent,
            accentSoft: accent.opacity(dark ? (highContrast ? 0.24 : 0.16) : (highContrast ? 0.14 : 0.08)),
            accentBorder: accent.opacity(dark ? (highContrast ? 0.72 : 0.45) : (highContrast ? 0.56 : 0.34)),
            accentGlow: accent.opacity(dark ? 0.30 : 0.20),
            textPrimary: textPrimary,
            textSecondary: textSecondary,
            textMuted: textMuted,
            surfaceCanvas: frosted ? surfaceCanvas.opacity(0.92) : surfaceCanvas,
            surfaceRail: frosted ? surfaceRail.opacity(0.92) : surfaceRail,
            surfaceCard: frosted ? surfaceCard.opacity(dark ? 0.92 : 0.96) : surfaceCard,
            surfaceCardElevated: frosted ? surfaceElevated.opacity(dark ? 0.96 : 0.98) : surfaceElevated,
            surfaceControl: surfaceControl,
            borderSubtle: dark ? Color.white.opacity(subtleAlpha) : Color.black.opacity(subtleAlpha),
            borderStrong: dark ? Color.white.opacity(strongAlpha) : Color.black.opacity(strongAlpha),
            statusPositive: positive,
            statusPositiveText: positiveText,
            statusWarning: warning,
            statusWarningText: warningText,
            statusDanger: danger,
            statusDangerText: dangerText,
            isDark: dark,
            usesFrostedGlass: frosted,
            isHighContrast: highContrast
        )
    }
}
