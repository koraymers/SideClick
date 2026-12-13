import SideClickCore
import SwiftUI

/// Birleştirilebilir (Composable) kart bileşeni — Root / Header / Body yapısı.
struct SCSectionCard<Header: View, Content: View>: View {
    let tokens: SideClickTokens
    var highlighted: Bool = false
    @ViewBuilder let header: () -> Header
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: SideClickTokens.Space.md) {
            header()
            content()
        }
        .padding(SideClickTokens.Space.lg)
        .background {
            ZStack {
                if tokens.usesFrostedGlass {
                    RoundedRectangle(cornerRadius: SideClickTokens.Radius.lg, style: .continuous)
                        .fill(.ultraThinMaterial)
                }
                RoundedRectangle(cornerRadius: SideClickTokens.Radius.lg, style: .continuous)
                    .fill(highlighted ? tokens.accentSoft.opacity(0.45) : tokens.surfaceCard)
            }
        }
        .overlay {
            RoundedRectangle(cornerRadius: SideClickTokens.Radius.lg, style: .continuous)
                .stroke(
                    highlighted ? tokens.accentBorder : tokens.borderSubtle,
                    lineWidth: highlighted ? 1.25 : 1
                )
        }
        .shadow(
            color: Color.black.opacity(tokens.isDark ? 0.22 : 0.06),
            radius: 10,
            x: 0,
            y: 4
        )
    }
}

/// Dokunsal macOS tuş kapağı rozeti (`M4`, `M5`, `⌃⌥⌘P` vb.).
struct SCKbdCap: View {
    let text: String
    let tokens: SideClickTokens
    var isActive: Bool = false
    var isGlowing: Bool = false

    var body: some View {
        Text(text)
            .font(.system(.caption, design: .monospaced).weight(.bold))
            .foregroundStyle(isGlowing ? Color.white : (isActive ? tokens.accent : .secondary))
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background {
                RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous)
                    .fill(
                        isGlowing
                            ? tokens.accent
                            : (isActive ? tokens.accentSoft : tokens.surfaceControl)
                    )
            }
            .overlay {
                RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous)
                    .stroke(
                        isGlowing ? tokens.accent : (isActive ? tokens.accentBorder : tokens.borderSubtle),
                        lineWidth: isGlowing ? 1.5 : 1
                    )
            }
            .shadow(
                color: isGlowing ? tokens.accentGlow : .clear,
                radius: isGlowing ? 8 : 0
            )
    }
}

/// Semantik canlı durum hapı (Aktif / Duraklatıldı / İzin Gerekli / Basıldı).
struct SCStatusPill: View {
    let title: String
    let color: Color
    let tokens: SideClickTokens
    var pulse: Bool = false

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
                .shadow(color: pulse ? color.opacity(0.8) : .clear, radius: pulse ? 4 : 0)

            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(
            Capsule()
                .fill(color.opacity(tokens.isDark ? 0.18 : 0.12))
        )
        .overlay {
            Capsule()
                .stroke(color.opacity(0.38), lineWidth: 1)
        }
    }
}
