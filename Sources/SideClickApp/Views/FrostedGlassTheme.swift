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

/// Gerçek macOS NSVisualEffectView arkasından bulanıklaştırma (behindWindow frosted glass).
struct VisualEffectBlurView: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode
    let isActive: Bool
    let appearanceName: NSAppearance.Name?

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = isActive ? .active : .inactive
        view.isEmphasized = false
        view.appearance = appearanceName.flatMap { NSAppearance(named: $0) }
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.state = isActive ? .active : .inactive
        nsView.appearance = appearanceName.flatMap { NSAppearance(named: $0) }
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
                VisualEffectBlurView(
                    material: blurMaterial,
                    blendingMode: .behindWindow,
                    isActive: true,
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

/// Frosted/Studio kart kenarlığı ve sessiz yüzey katmanı için yardımcı düzenleyici.
struct FrostedCardModifier: ViewModifier {
    let theme: ThemeConfig
    let isHighlighted: Bool
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let tokens = SideClickTokens.resolve(theme: theme, colorScheme: colorScheme, contrast: contrast)
        content
            .background(isHighlighted ? tokens.accentSoft : tokens.surfaceCard)
            .clipShape(RoundedRectangle(cornerRadius: SideClickTokens.Radius.lg, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: SideClickTokens.Radius.lg, style: .continuous)
                    .strokeBorder(isHighlighted ? tokens.accentBorder : tokens.borderSubtle, lineWidth: isHighlighted ? 1.5 : 1)
            }
    }
}

extension View {
    func frostedCard(theme: ThemeConfig, highlighted: Bool = false) -> some View {
        modifier(FrostedCardModifier(theme: theme, isHighlighted: highlighted))
    }
}
