import SideClickCore
import SwiftUI

/// SideClick v2.0 Studio sculpted ergonomic mouse illustration (`Canvas`),
/// matching `mouseHeroSvg` in `code.js` 1:1 across both Light pearl-white studio
/// and Dark matte graphite themes.
struct StudioMouseHeroCanvas: View {
    let isDark: Bool
    var width: CGFloat = 220
    var height: CGFloat = 330

    var body: some View {
        Canvas { context, size in
            let sx = size.width / 240.0
            let sy = size.height / 360.0
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: x * sx, y: y * sy)
            }

            let bodyA = isDark ? Color(hex: 0x323642) : .white
            let bodyC = isDark ? Color(hex: 0x252933) : Color(hex: 0xEBEDF3)
            let bodyB = isDark ? Color(hex: 0x1D2028) : Color(hex: 0xDCDFE8)
            let wingA = isDark ? Color(hex: 0x2A2E3A) : Color(hex: 0xE9ECF2)
            let wingB = isDark ? Color(hex: 0x15171D) : Color(hex: 0xC8CDD9)
            let railA = isDark ? Color(hex: 0x545B6E) : Color(hex: 0xC7CCD6)
            let railB = isDark ? Color(hex: 0x2A2E38) : Color(hex: 0xF4F5F8)
            let wheelDark = isDark ? Color(hex: 0x14161C) : Color(hex: 0x3C404B)
            let wheelLight = isDark ? Color(hex: 0x9BA3B5) : Color(hex: 0xD9DDE7)
            let seam = isDark ? Color.white.opacity(0.14) : Color(hex: 0x14161B).opacity(0.12)
            let led = isDark ? Color(hex: 0x4ADE80) : Color(hex: 0x157A46)

            // Grounding studio shadow
            let shadowRect = CGRect(x: p(46, 320).x, y: p(46, 320).y, width: 152 * sx, height: 32 * sy)
            let shadowPath = Path(ellipseIn: shadowRect)
            context.fill(
                shadowPath,
                with: .radialGradient(
                    Gradient(colors: [
                        Color.black.opacity(isDark ? 0.52 : 0.16),
                        Color.black.opacity(0.0)
                    ]),
                    center: p(122, 336),
                    startRadius: 2 * sx,
                    endRadius: 76 * sx
                )
            )

            // Ergonomic thumb wing
            var wing = Path()
            wing.move(to: p(90, 124))
            wing.addCurve(to: p(32, 232), control1: p(56, 146), control2: p(30, 184))
            wing.addCurve(to: p(106, 320), control1: p(34, 276), control2: p(62, 308))
            wing.addLine(to: p(118, 292))
            wing.addCurve(to: p(88, 182), control1: p(92, 268), control2: p(84, 228))
            wing.closeSubpath()
            context.fill(
                wing,
                with: .linearGradient(Gradient(colors: [wingA, wingB]), startPoint: p(32, 124), endPoint: p(118, 320))
            )
            context.stroke(wing, with: .color(seam), lineWidth: 1)

            // Contour ridges on thumb rest
            for (start, c1, c2, end, op) in [
                (p(46, 218), p(54, 244), p(68, 270), p(92, 292), 0.08),
                (p(56, 196), p(62, 226), p(74, 256), p(96, 280), 0.07),
                (p(68, 176), p(72, 208), p(82, 240), p(100, 266), 0.06)
            ] {
                var ridge = Path()
                ridge.move(to: start)
                ridge.addCurve(to: end, control1: c1, control2: c2)
                let col = isDark ? Color.white.opacity(op) : Color(hex: 0x14161B).opacity(op)
                context.stroke(ridge, with: .color(col), lineWidth: 1)
            }

            // Main sculpted shell
            var body = Path()
            body.move(to: p(126, 24))
            body.addCurve(to: p(208, 112), control1: p(172, 22), control2: p(204, 54))
            body.addCurve(to: p(198, 270), control1: p(212, 162), control2: p(212, 222))
            body.addCurve(to: p(120, 328), control1: p(186, 308), control2: p(156, 330))
            body.addCurve(to: p(84, 254), control1: p(96, 326), control2: p(84, 300))
            body.addCurve(to: p(88, 92), control1: p(84, 202), control2: p(82, 146))
            body.addCurve(to: p(126, 24), control1: p(92, 50), control2: p(104, 26))
            body.closeSubpath()
            context.fill(
                body,
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: bodyA, location: 0.0),
                        .init(color: bodyC, location: 0.55),
                        .init(color: bodyB, location: 1.0)
                    ]),
                    startPoint: p(100, 24),
                    endPoint: p(200, 330)
                )
            )
            context.stroke(body, with: .color(seam), lineWidth: 1.2)

            // Metallic thumb ridge strip
            var rail = Path()
            rail.move(to: p(88, 148))
            rail.addCurve(to: p(106, 164), control1: p(96, 146), control2: p(104, 150))
            rail.addLine(to: p(106, 238))
            rail.addCurve(to: p(88, 250), control1: p(104, 252), control2: p(96, 256))
            rail.closeSubpath()
            context.fill(
                rail,
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: railA, location: 0.0),
                        .init(color: railB, location: 0.5),
                        .init(color: railA, location: 1.0)
                    ]),
                    startPoint: p(96, 146),
                    endPoint: p(96, 256)
                )
            )
            context.stroke(rail, with: .color(seam), lineWidth: 0.9)

            // Left / right button split seam
            var split = Path()
            split.move(to: p(148, 25))
            split.addLine(to: p(146, 122))
            context.stroke(split, with: .color(seam), lineWidth: 1.3)

            var brow = Path()
            brow.move(to: p(100, 116))
            brow.addCurve(to: p(204, 114), control1: p(128, 124), control2: p(166, 124))
            context.stroke(
                brow,
                with: .color(isDark ? Color.white.opacity(0.09) : Color(hex: 0x14161B).opacity(0.09)),
                lineWidth: 1.0
            )

            // Main scroll wheel recessed well
            let wellRect = CGRect(x: 135 * sx, y: 54 * sy, width: 24 * sx, height: 54 * sy)
            context.fill(
                Path(roundedRect: wellRect, cornerRadius: 12 * sx),
                with: .color(isDark ? Color(hex: 0x0D0E12) : Color(hex: 0x4A4E59))
            )

            // Machined main scroll wheel
            let wheelRect = CGRect(x: 139 * sx, y: 58 * sy, width: 16 * sx, height: 46 * sy)
            context.fill(
                Path(roundedRect: wheelRect, cornerRadius: 8 * sx),
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: wheelDark, location: 0.0),
                        .init(color: wheelLight, location: 0.5),
                        .init(color: wheelDark, location: 1.0)
                    ]),
                    startPoint: CGPoint(x: wheelRect.minX, y: wheelRect.midY),
                    endPoint: CGPoint(x: wheelRect.maxX, y: wheelRect.midY)
                )
            )
            for ry in [67.0, 74.0, 81.0, 88.0, 95.0] {
                var line = Path()
                line.move(to: p(140, ry))
                line.addLine(to: p(154, ry))
                context.stroke(line, with: .color(wheelDark.opacity(0.5)), lineWidth: 1.2)
            }

            // Top mode-shift button
            let topBtnRect = CGRect(x: 140 * sx, y: 130 * sy, width: 14 * sx, height: 24 * sy)
            let topBtnPath = Path(roundedRect: topBtnRect, cornerRadius: 6 * sx)
            context.fill(topBtnPath, with: .color(isDark ? Color(hex: 0x2F3340) : Color(hex: 0xD5D9E3)))
            context.stroke(topBtnPath, with: .color(seam), lineWidth: 1.0)

            // Side thumb wheel
            let thumbWheelRect = CGRect(x: 92 * sx, y: 168 * sy, width: 12 * sx, height: 36 * sy)
            let thumbWheelPath = Path(roundedRect: thumbWheelRect, cornerRadius: 5 * sx)
            context.fill(
                thumbWheelPath,
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: wheelDark, location: 0.0),
                        .init(color: wheelLight, location: 0.5),
                        .init(color: wheelDark, location: 1.0)
                    ]),
                    startPoint: CGPoint(x: thumbWheelRect.minX, y: thumbWheelRect.midY),
                    endPoint: CGPoint(x: thumbWheelRect.maxX, y: thumbWheelRect.midY)
                )
            )
            context.stroke(thumbWheelPath, with: .color(seam), lineWidth: 0.8)
            for ry in [176.0, 183.0, 190.0, 197.0] {
                var line = Path()
                line.move(to: p(93, ry))
                line.addLine(to: p(103, ry))
                context.stroke(line, with: .color(wheelDark.opacity(0.6)), lineWidth: 1.0)
            }

            // Forward / Back side buttons
            let sideBtnColor = isDark ? Color(hex: 0x4B5163) : Color(hex: 0xAEB4C2)
            context.fill(Path(roundedRect: CGRect(x: 78 * sx, y: 162 * sy, width: 6 * sx, height: 22 * sy), cornerRadius: 3 * sx), with: .color(sideBtnColor))
            context.fill(Path(roundedRect: CGRect(x: 78 * sx, y: 190 * sy, width: 6 * sx, height: 22 * sy), cornerRadius: 3 * sx), with: .color(sideBtnColor))

            // Thumb gesture button
            let gRect = CGRect(x: 47 * sx, y: 217 * sy, width: 18 * sx, height: 30 * sy)
            let gPath = Path(ellipseIn: gRect)
            context.fill(gPath, with: .color(isDark ? Color(hex: 0x2C303C) : Color(hex: 0xD8DCE6)))
            context.stroke(gPath, with: .color(seam), lineWidth: 1.0)

            // Status LED
            context.fill(Path(roundedRect: CGRect(x: 95 * sx, y: 218 * sy, width: 4 * sx, height: 10 * sy), cornerRadius: 2 * sx), with: .color(led))

            // Subtle brand engraving
            let engraving = Text("SC")
                .font(.system(size: max(9, 11 * sx), weight: .semibold))
                .foregroundColor(isDark ? Color(hex: 0x6D7487) : Color(hex: 0x9AA1B0))
            context.draw(engraving, at: p(148, 264))
        }
        .frame(width: width, height: height)
        .accessibilityHidden(true)
    }
}

/// Circular hotspot ring anchored to mouse buttons with single-shot live press pulse (`260ms`).
struct StudioHotspotRing: View {
    let tokens: SideClickTokens
    var isActive: Bool = false
    var isLivePressed: Bool = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if isLivePressed && !reduceMotion {
                Circle()
                    .stroke(tokens.accent.opacity(0.65), lineWidth: 2)
                    .frame(width: 30, height: 30)
                    .transition(.scale(scale: 0.7).combined(with: .opacity))
            }

            Circle()
                .fill(isActive || isLivePressed ? tokens.accentSoft : tokens.surfaceCard)
                .frame(width: 20, height: 20)
                .overlay {
                    Circle()
                        .stroke(
                            isActive || isLivePressed
                                ? tokens.accent
                                : (tokens.isDark ? Color(hex: 0xD6DAE6) : .white),
                            lineWidth: isActive || isLivePressed ? 2.5 : 2
                        )
                }
                .shadow(color: Color.black.opacity(tokens.isDark ? 0.35 : 0.14), radius: 3, x: 0, y: 1)

            if isActive || isLivePressed {
                Circle()
                    .fill(tokens.accent)
                    .frame(width: 6, height: 6)
            }
        }
        .frame(width: 26, height: 26)
        .animation(
            SideClickTokens.Motion.resolve(SideClickTokens.Motion.hotspotPulse, reduceMotion: reduceMotion, opacityFallback: 0.14),
            value: isLivePressed
        )
    }
}

/// Compact floating callout card matching `calloutCard` in `code.js` 1:1.
struct StudioFloatingCalloutCard: View {
    let title: String
    var subtitle: String? = nil
    let tokens: SideClickTokens
    var isActive: Bool = false
    var isOverridden: Bool = false
    var width: CGFloat = 156

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(isActive ? tokens.onAccent : tokens.textPrimary)
                .lineLimit(1)
                .truncationMode(.tail)
            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(isActive ? tokens.onAccent : tokens.textMuted)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(width: width, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous)
                .fill(isActive ? tokens.accent : tokens.surfaceCard)
        )
        .overlay {
            RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous)
                .stroke(
                    isActive ? Color.clear : (isOverridden ? tokens.accentBorder : tokens.borderSubtle),
                    lineWidth: isOverridden ? 1.25 : 1
                )
        }
        .shadow(
            color: Color.black.opacity(tokens.isDark ? 0.34 : 0.065),
            radius: tokens.isDark ? 10 : 8,
            x: 0,
            y: tokens.isDark ? 4 : 3
        )
    }
}

/// Orthogonal elbow leader line connecting hotspot center to callout card vertical edge.
struct StudioElbowConnector: Shape {
    let start: CGPoint
    let end: CGPoint

    func path(in rect: CGRect) -> Path {
        let midX = (start.x + end.x) * 0.5
        var p = Path()
        p.move(to: start)
        p.addLine(to: CGPoint(x: midX, y: start.y))
        p.addLine(to: CGPoint(x: midX, y: end.y))
        p.addLine(to: end)
        return p
    }
}

private extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0
        )
    }
}
