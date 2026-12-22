import AppKit
import SideClickCore
import SwiftUI

public extension AppAccentColor {
    var swiftUIColor: Color {
        let c = rgbComponents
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
        view.isEmphasized = true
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

/// Tema ayarlarına göre blurlu buzlu cam veya klasik macOS pencere arka planı uygular.
struct FrostedWindowBackground: View {
    let theme: ThemeConfig
    @Environment(\.colorScheme) private var colorScheme

    private var accentColor: Color {
        theme.accentColor.swiftUIColor
    }

    private var blurMaterial: NSVisualEffectView.Material {
        switch theme.surfaceStyle {
        case .frostedGlass:
            return .underWindowBackground
        case .frostedDark:
            return .hudWindow
        case .frostedLight:
            return .underWindowBackground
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
        ZStack {
            if theme.surfaceStyle.usesFrostedBlur && !NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency {
                let intensity = ConfigStore.clampFinite(theme.glassIntensity, to: 0.2...1.0, default: 0.65)
                VisualEffectBlurView(
                    material: blurMaterial,
                    blendingMode: .behindWindow,
                    isActive: true,
                    appearanceName: blurAppearanceName
                )

                // Kontrastı bozmadan buzlu cam katmanı (light/dark uyumlu)
                let baseTint: Color = (colorScheme == .dark)
                    ? Color.black.opacity(0.18 + (1.0 - intensity) * 0.25)
                    : Color.white.opacity(0.28 + (1.0 - intensity) * 0.30)
                baseTint

                // Seçili vurgu renginden çok hafif ortam yansıması (Glassmorphism light source)
                RadialGradient(
                    colors: [
                        accentColor.opacity(colorScheme == .dark ? 0.14 : 0.10),
                        Color.clear
                    ],
                    center: .topLeading,
                    startRadius: 20,
                    endRadius: 520
                )
            } else {
                Color(nsColor: .windowBackgroundColor)
            }
        }
        .ignoresSafeArea()
    }
}

/// Frosted glass kart kenarlığı ve hafif derinlik için yardımcı görünüm düzenleyici.
struct FrostedCardModifier: ViewModifier {
    let theme: ThemeConfig
    let isHighlighted: Bool
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let accent = theme.accentColor.swiftUIColor
        let fillColor: Color = {
            if !theme.surfaceStyle.usesFrostedBlur {
                return isHighlighted ? accent.opacity(0.12) : Color(nsColor: .controlBackgroundColor)
            }
            if isHighlighted {
                return accent.opacity(colorScheme == .dark ? 0.20 : 0.14)
            }
            return colorScheme == .dark
                ? Color.white.opacity(0.065)
                : Color.white.opacity(0.55)
        }()

        let borderColor: Color = {
            if isHighlighted {
                return accent.opacity(0.65)
            }
            return colorScheme == .dark
                ? Color.white.opacity(0.14)
                : Color.black.opacity(0.09)
        }()

        content
            .background(fillColor)
            .clipShape(RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: isHighlighted ? 1.5 : 1)
            }
    }
}

extension View {
    func frostedCard(theme: ThemeConfig, highlighted: Bool = false) -> some View {
        modifier(FrostedCardModifier(theme: theme, isHighlighted: highlighted))
    }
}
