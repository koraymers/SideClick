import AppKit
import SideClickCore
import SwiftUI

public extension AppAccentColor {
    var swiftUIColor: Color {
        swiftUIColor(isDark: true)
    }

    func swiftUIColor(isDark: Bool) -> Color {
        let c = rgbComponents(isDark: isDark)
        return Color(red: c.red, green: c.green, blue: c.blue)
    }

    func onAccentColor(isDark: Bool) -> Color {
        let c = onAccentRGB(isDark: isDark)
        return Color(red: c.red, green: c.green, blue: c.blue)
    }

    func elevatedTextColor(isDark: Bool) -> Color {
        let c = elevatedTextRGB(isDark: isDark)
        return Color(red: c.red, green: c.green, blue: c.blue)
    }
}

public extension ThemeConfig {
    var preferredColorScheme: ColorScheme? {
        switch surfaceStyle {
        case .frostedGlass, .classicSystem:
            return nil
        case .frostedDark:
            return .dark
        case .frostedLight:
            return .light
        }
    }
}

/// SideClick v2.0 Studio arka planı: Sakin, nötr ve Reduce Transparency uyumlu.
/// Dekoratif parıltı veya radyal vurgu gradyanı içermez.
struct FrostedWindowBackground: View {
    let theme: ThemeConfig
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private var blurMaterial: NSVisualEffectView.Material {
        switch theme.surfaceStyle {
        case .frostedGlass, .frostedLight:
            return .underWindowBackground
        case .frostedDark:
            return .hudWindow
        case .classicSystem:
            return .windowBackground
        }
    }

    private var blurAppearanceName: NSAppearance.Name? {
        switch theme.surfaceStyle {
        case .frostedGlass, .classicSystem:
            return nil
        case .frostedDark:
            return .darkAqua
        case .frostedLight:
            return .aqua
        }
    }

    var body: some View {
        let isDark = (colorScheme == .dark)
        let studioCanvas = isDark
            ? Color(red: 0x11 / 255.0, green: 0x12 / 255.0, blue: 0x16 / 255.0)
            : Color(red: 0xF4 / 255.0, green: 0xF5 / 255.0, blue: 0xF8 / 255.0)

        ZStack {
            if theme.surfaceStyle.usesFrostedBlur && !reduceTransparency && !NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency {
                let intensity = ConfigStore.clampFinite(theme.glassIntensity, to: 0.2...1.0, default: 0.65)
                SCVisualEffectView(
                    material: blurMaterial,
                    blendingMode: .behindWindow,
                    state: .active,
                    appearanceName: blurAppearanceName
                )
                studioCanvas.opacity(0.68 + intensity * 0.26)
            } else {
                studioCanvas
            }
        }
        .ignoresSafeArea()
    }
}
