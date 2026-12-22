import SideClickCore
import SwiftUI

/// Birleştirilebilir (Composable) kart bileşeni — Root / Header / Body yapısı.
struct SCSectionCard<Header: View, Content: View>: View {
    let tokens: SideClickTokens
    var highlighted: Bool = false
    private let hasHeader: Bool
    @ViewBuilder let header: () -> Header
    @ViewBuilder let content: () -> Content

    init(
        tokens: SideClickTokens,
        highlighted: Bool = false,
        @ViewBuilder header: @escaping () -> Header,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.tokens = tokens
        self.highlighted = highlighted
        self.hasHeader = true
        self.header = header
        self.content = content
    }

    init(
        tokens: SideClickTokens,
        highlighted: Bool = false,
        @ViewBuilder content: @escaping () -> Content
    ) where Header == EmptyView {
        self.tokens = tokens
        self.highlighted = highlighted
        self.hasHeader = false
        self.header = { EmptyView() }
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: SideClickTokens.Space.md) {
            if hasHeader {
                header()
            }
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
            .monospacedDigit()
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

/// App Wheel ve İnteraktif Fare Şeması demo/önizleme alanlarını kontrollerden ayrıştıran
/// noktalı ızgara arka planlı vitrin (stage) bileşeni.
struct SCDottedGridStage<Content: View>: View {
    let tokens: SideClickTokens
    var isHighlighted: Bool = false
    var minHeight: CGFloat = 220
    @ViewBuilder let content: () -> Content

    var body: some View {
        ZStack {
            SCDottedGridPattern(isDark: tokens.isDark)
                .equatable()
                .clipShape(RoundedRectangle(cornerRadius: SideClickTokens.Radius.lg, style: .continuous))

            content()
        }
        .frame(maxWidth: .infinity, minHeight: minHeight)
        .background(
            RoundedRectangle(cornerRadius: SideClickTokens.Radius.lg, style: .continuous)
                .fill(tokens.isDark ? Color.black.opacity(0.28) : Color.black.opacity(0.04))
        )
        .overlay {
            RoundedRectangle(cornerRadius: SideClickTokens.Radius.lg, style: .continuous)
                .stroke(
                    isHighlighted ? tokens.accentBorder : tokens.borderSubtle,
                    lineWidth: isHighlighted ? 1.4 : 1
                )
        }
    }
}

/// Hafif 14 pt aralıklı noktalı ızgara tuvali (Equatable + Metal drawingGroup önbellekli).
struct SCDottedGridPattern: View, Equatable {
    let isDark: Bool

    var body: some View {
        Canvas { context, size in
            let spacing: CGFloat = 14
            let dotSize: CGFloat = 1.6
            let color = isDark ? Color.white.opacity(0.11) : Color.black.opacity(0.10)
            var y: CGFloat = spacing / 2
            while y < size.height {
                var x: CGFloat = spacing / 2
                while x < size.width {
                    let rect = CGRect(x: x - dotSize / 2, y: y - dotSize / 2, width: dotSize, height: dotSize)
                    context.fill(Path(ellipseIn: rect), with: .color(color))
                    x += spacing
                }
                y += spacing
            }
        }
        .drawingGroup()
    }
}
