import AppKit
import Combine
import SideClickCore
import SwiftUI

/// Reactive observer for macOS "Reduce Transparency" display option so floating Text Bars
/// immediately adapt without requiring restart or re-hover.
@MainActor
public final class AccessibilityDisplayObserver: ObservableObject {
    public static let shared = AccessibilityDisplayObserver()

    @Published public private(set) var reduceTransparency: Bool
    private nonisolated(unsafe) var observer: NSObjectProtocol?

    private init() {
        self.reduceTransparency = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
        self.observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.reduceTransparency = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
            }
        }
    }

    deinit {
        if let observer {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
    }
}

/// Text Bar specific motion tokens (macOS 13+-safe; zero bounce, zero ease-in).
public enum TextBarMotionTokens {
    public static let enterDuration: Double = 0.14
    public static let exitDuration: Double = 0.105
    public static let shimmerDuration: Double = 1.35
    public static let debounceMilliseconds: UInt64 = 75
    public static let aimingGraceMilliseconds: UInt64 = 210

    public static let textBarEnter = Animation.timingCurve(0.23, 1.0, 0.32, 1.0, duration: enterDuration)
    public static let textBarExit = Animation.timingCurve(0.23, 1.0, 0.32, 1.0, duration: exitDuration)
    public static let shimmerLoop = Animation.linear(duration: shimmerDuration).repeatForever(autoreverses: false)
}

/// Borderless non-activating panel that can still become key so embedded `TextField`
/// inputs (Quick Search `⌃⌥K`, Paste Widget filter) receive keyboard typing cleanly.
final class TextBarKeyablePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// WCAG 2.5.8 AA–compliant hit metrics per `TextBarFontSize` (`XS` guarantees `>= 24pt` hit height).
public struct TextBarSizeMetrics: Sendable {
    public let fontSize: CGFloat
    public let iconSize: CGFloat
    public let buttonHeight: CGFloat
    public let barHeight: CGFloat
    public let horizontalPadding: CGFloat
    public let itemSpacing: CGFloat
    public let cornerRadius: CGFloat

    public static func metrics(for size: TextBarFontSize) -> TextBarSizeMetrics {
        let pt = size.pointSize
        switch size {
        case .xs:
            return TextBarSizeMetrics(
                fontSize: pt,
                iconSize: 11.5,
                buttonHeight: 24,
                barHeight: 28,
                horizontalPadding: 7,
                itemSpacing: 2,
                cornerRadius: 8
            )
        case .s:
            return TextBarSizeMetrics(
                fontSize: pt,
                iconSize: 12.5,
                buttonHeight: 26,
                barHeight: 32,
                horizontalPadding: 8,
                itemSpacing: 3,
                cornerRadius: 10
            )
        case .m:
            return TextBarSizeMetrics(
                fontSize: pt,
                iconSize: 14.0,
                buttonHeight: 30,
                barHeight: 36,
                horizontalPadding: 10,
                itemSpacing: 4,
                cornerRadius: 11
            )
        case .l:
            return TextBarSizeMetrics(
                fontSize: pt,
                iconSize: 15.5,
                buttonHeight: 34,
                barHeight: 42,
                horizontalPadding: 12,
                itemSpacing: 5,
                cornerRadius: 12
            )
        }
    }
}

/// Resolved visual style for all 5 floating Text Bar themes across Light, Dark, and Reduce Transparency.
/// Reconciles every UI Auditor WCAG 2.1 AA contrast & rim requirement.
public struct TextBarThemeTokens: Sendable {
    public let surfaceFill: Color
    public let innerRimColor: Color
    public let outerBorderColor: Color
    public let dividerColor: Color
    public let hoverFill: Color
    public let selectedFill: Color
    public let scrimColor: Color?
    public let foregroundPrimary: Color
    public let foregroundSecondary: Color
    public let suggestionTint: Color
    public let cornerRadius: CGFloat
    public let usesBlur: Bool
    public let forcedColorScheme: ColorScheme?
    public let shadowOpacity: Double
    public let shadowRadius: CGFloat
    public let shadowY: CGFloat

    public static func resolve(
        barTheme: TextBarTheme,
        studioTokens: SideClickTokens,
        glassLevel: Int,
        reduceTransparency: Bool,
        metrics: TextBarSizeMetrics
    ) -> TextBarThemeTokens {
        let clampedGlass = min(max(glassLevel, 0), 3)
        let dark = studioTokens.isDark
        let canBlur = !reduceTransparency

        switch barTheme {
        case .sideClickStudio:
            return TextBarThemeTokens(
                surfaceFill: dark
                    ? Color(red: 0x1B / 255.0, green: 0x1D / 255.0, blue: 0x24 / 255.0).opacity(canBlur ? 0.94 : 1.0)
                    : Color.white.opacity(canBlur ? 0.96 : 1.0),
                innerRimColor: dark ? Color.white.opacity(0.06) : Color.black.opacity(0.04),
                outerBorderColor: dark ? Color.white.opacity(0.14) : Color.black.opacity(0.12),
                dividerColor: dark ? Color.white.opacity(0.12) : Color.black.opacity(0.11),
                hoverFill: dark ? Color.white.opacity(0.10) : Color.black.opacity(0.06),
                selectedFill: studioTokens.accentSoft,
                scrimColor: nil,
                foregroundPrimary: studioTokens.textPrimary,
                foregroundSecondary: studioTokens.textSecondary,
                suggestionTint: studioTokens.accentText,
                cornerRadius: metrics.cornerRadius,
                usesBlur: canBlur,
                forcedColorScheme: nil,
                shadowOpacity: dark ? 0.42 : 0.16,
                shadowRadius: 10,
                shadowY: 4
            )

        case .liquidGlass:
            // Audited WCAG 2.1 AA tint floors:
            // Dark floor [0.92, 0.84, 0.76, 0.70]; Light dual rim + dark hover/divider (zero textMuted!)
            let darkAlphas = [0.92, 0.84, 0.76, 0.70]
            let lightAlphas = [0.95, 0.88, 0.80, 0.72]
            let alpha = canBlur ? (dark ? darkAlphas[clampedGlass] : lightAlphas[clampedGlass]) : 1.0
            return TextBarThemeTokens(
                surfaceFill: dark
                    ? Color(red: 0x16 / 255.0, green: 0x18 / 255.0, blue: 0x20 / 255.0).opacity(alpha)
                    : Color.white.opacity(alpha),
                innerRimColor: dark ? Color.white.opacity(0.18) : Color.white.opacity(0.85),
                outerBorderColor: dark ? Color.white.opacity(0.16) : Color.black.opacity(0.16),
                dividerColor: dark ? Color.white.opacity(0.18) : Color.black.opacity(0.18),
                hoverFill: dark ? Color.white.opacity(0.14) : Color.black.opacity(0.09),
                selectedFill: studioTokens.accent.opacity(dark ? 0.28 : 0.16),
                scrimColor: nil,
                foregroundPrimary: dark ? Color(red: 0.97, green: 0.98, blue: 1.0) : Color(red: 0.08, green: 0.09, blue: 0.12),
                foregroundSecondary: dark ? Color(red: 0.82, green: 0.85, blue: 0.91) : Color(red: 0.24, green: 0.27, blue: 0.34),
                suggestionTint: dark ? Color(red: 0.70, green: 0.62, blue: 1.0) : Color(red: 0.34, green: 0.20, blue: 0.78),
                cornerRadius: metrics.cornerRadius + 3,
                usesBlur: canBlur,
                forcedColorScheme: nil,
                shadowOpacity: dark ? 0.45 : 0.18,
                shadowRadius: 12,
                shadowY: 5
            )

        case .actionClip:
            // Forced-dark high-contrast capsule matching classic macOS text popovers.
            return TextBarThemeTokens(
                surfaceFill: Color(red: 0x14 / 255.0, green: 0x15 / 255.0, blue: 0x18 / 255.0).opacity(canBlur ? 0.96 : 1.0),
                innerRimColor: Color.white.opacity(0.08),
                outerBorderColor: Color.white.opacity(0.14),
                dividerColor: Color.white.opacity(0.16),
                hoverFill: Color.white.opacity(0.14),
                selectedFill: Color.white.opacity(0.22),
                scrimColor: nil,
                foregroundPrimary: Color(red: 0.96, green: 0.96, blue: 0.98),
                foregroundSecondary: Color(red: 0.78, green: 0.80, blue: 0.85),
                suggestionTint: Color(red: 0.99, green: 0.82, blue: 0.34),
                cornerRadius: 9,
                usesBlur: canBlur,
                forcedColorScheme: .dark,
                shadowOpacity: 0.48,
                shadowRadius: 10,
                shadowY: 4
            )

        case .iosEditMenu:
            return TextBarThemeTokens(
                surfaceFill: dark
                    ? Color(red: 0x20 / 255.0, green: 0x21 / 255.0, blue: 0x26 / 255.0).opacity(canBlur ? 0.96 : 1.0)
                    : Color(red: 0xFC / 255.0, green: 0xFC / 255.0, blue: 0xFE / 255.0).opacity(canBlur ? 0.98 : 1.0),
                innerRimColor: dark ? Color.white.opacity(0.09) : Color.white.opacity(0.75),
                outerBorderColor: dark ? Color.white.opacity(0.15) : Color.black.opacity(0.13),
                dividerColor: dark ? Color.white.opacity(0.16) : Color.black.opacity(0.12),
                hoverFill: dark ? Color.white.opacity(0.12) : Color.black.opacity(0.06),
                selectedFill: studioTokens.accent.opacity(dark ? 0.24 : 0.12),
                scrimColor: nil,
                foregroundPrimary: dark ? Color.white : Color(red: 0.09, green: 0.10, blue: 0.13),
                foregroundSecondary: dark ? Color(red: 0.79, green: 0.81, blue: 0.87) : Color(red: 0.30, green: 0.33, blue: 0.40),
                suggestionTint: studioTokens.accentText,
                cornerRadius: metrics.barHeight / 2,
                usesBlur: canBlur,
                forcedColorScheme: nil,
                shadowOpacity: dark ? 0.44 : 0.17,
                shadowRadius: 11,
                shadowY: 4
            )

        case .nativeMenu:
            // Native menu backing with audited 0.22 scrim for guaranteed legibility over busy wallpaper.
            return TextBarThemeTokens(
                surfaceFill: dark
                    ? Color(red: 0x1D / 255.0, green: 0x1E / 255.0, blue: 0x23 / 255.0).opacity(canBlur ? 0.92 : 1.0)
                    : Color(red: 0xF7 / 255.0, green: 0xF8 / 255.0, blue: 0xFA / 255.0).opacity(canBlur ? 0.94 : 1.0),
                innerRimColor: dark ? Color.white.opacity(0.08) : Color.white.opacity(0.7),
                outerBorderColor: dark ? Color.white.opacity(0.16) : Color.black.opacity(0.16),
                dividerColor: dark ? Color.white.opacity(0.15) : Color.black.opacity(0.14),
                hoverFill: studioTokens.accent,
                selectedFill: studioTokens.accent.opacity(dark ? 0.28 : 0.16),
                scrimColor: dark ? Color.black.opacity(0.22) : Color.white.opacity(0.22),
                foregroundPrimary: dark ? Color(red: 0.96, green: 0.97, blue: 0.99) : Color(red: 0.10, green: 0.11, blue: 0.14),
                foregroundSecondary: dark ? Color(red: 0.80, green: 0.82, blue: 0.87) : Color(red: 0.28, green: 0.31, blue: 0.38),
                suggestionTint: studioTokens.accentText,
                cornerRadius: 8,
                usesBlur: canBlur,
                forcedColorScheme: nil,
                shadowOpacity: dark ? 0.40 : 0.18,
                shadowRadius: 8,
                shadowY: 3
            )
        }
    }
}

/// Visual effect blur wrapper safe for macOS 13+.
struct TextBarVisualEffectView: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .popover
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow
    var state: NSVisualEffectView.State = .active

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = state
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.state = state
    }
}

/// Helper to turn `#RRGGBB` into SwiftUI `Color`.
extension Color {
    static func fromHex(_ hex: String) -> Color? {
        var cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("#") { cleaned.removeFirst() }
        guard let value = UInt64(cleaned, radix: 16) else { return nil }
        if cleaned.count == 8 {
            let r = Double((value >> 24) & 0xFF) / 255.0
            let g = Double((value >> 16) & 0xFF) / 255.0
            let b = Double((value >> 8) & 0xFF) / 255.0
            let a = Double(value & 0xFF) / 255.0
            return Color(red: r, green: g, blue: b, opacity: a)
        }
        guard cleaned.count == 6 else { return nil }
        let r = Double((value >> 16) & 0xFF) / 255.0
        let g = Double((value >> 8) & 0xFF) / 255.0
        let b = Double(value & 0xFF) / 255.0
        return Color(red: r, green: g, blue: b)
    }
}
