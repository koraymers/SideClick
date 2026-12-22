import SwiftUI

/// Onboarding tamamlandığında çalışan, harici kütüphanesiz mini havai fişek animasyonu.
struct FireworksView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    @State private var startDate: Date = Date()
    @State private var isFinished: Bool = false

    private let burstCycleDuration: TimeInterval = 3.6
    private let bursts: [FireworkBurst] = FireworkBurst.defaultBursts

    var body: some View {
        Group {
            if !reduceMotion && !isFinished {
                TimelineView(.animation) { timeline in
                    let elapsed = timeline.date.timeIntervalSince(startDate)

                    Canvas { context, size in
                        guard elapsed >= 0, elapsed <= burstCycleDuration else { return }
                        let cycleTime = elapsed

                        for burst in bursts {
                            let localTime = cycleTime - burst.delay
                            guard localTime >= 0, localTime <= burst.lifetime else { continue }

                            let progress = localTime / burst.lifetime
                            let origin = CGPoint(
                                x: size.width * burst.normalizedX,
                                y: size.height * burst.normalizedY
                            )

                            // Patlama merkezinde kısa süreli parlak halka
                            if progress < 0.25 {
                                let flashProgress = progress / 0.25
                                let ringRadius = CGFloat(6.0 + flashProgress * 26.0)
                                let ringAlpha = (1.0 - flashProgress) * 0.45
                                let ringRect = CGRect(
                                    x: origin.x - ringRadius,
                                    y: origin.y - ringRadius,
                                    width: ringRadius * 2,
                                    height: ringRadius * 2
                                )
                                context.stroke(
                                    Path(ellipseIn: ringRect),
                                    with: .color(burst.accentColor.opacity(ringAlpha)),
                                    lineWidth: 2.0
                                )
                            }

                            // Parçacık fiziği: sürtünmeli radyal yayılım + hafif yerçekimi
                            let drag = 1.0 - pow(1.0 - progress, 2.4)
                            let gravityOffset = 52.0 * localTime * localTime
                            let alpha = max(0.0, 1.0 - pow(progress, 1.6))

                            for particle in burst.particles {
                                let sparkColor = resolvedSparkColor(particle.color)
                                let dist = particle.distance * drag
                                let px = origin.x + cos(particle.angle) * dist
                                let py = origin.y + sin(particle.angle) * dist + gravityOffset

                                // Kısa kuyruk çizgisi
                                let tailDist = max(0.0, dist - 8.0 * (1.0 - progress))
                                let prevT = max(0.0, localTime - 0.045)
                                let prevGravity = 52.0 * prevT * prevT
                                let tx = origin.x + cos(particle.angle) * tailDist
                                let ty = origin.y + sin(particle.angle) * tailDist + prevGravity

                                var trail = Path()
                                trail.move(to: CGPoint(x: tx, y: ty))
                                trail.addLine(to: CGPoint(x: px, y: py))
                                context.stroke(
                                    trail,
                                    with: .color(sparkColor.opacity(alpha * 0.55)),
                                    style: StrokeStyle(lineWidth: particle.size * 0.65, lineCap: .round)
                                )

                                // Parlayan kıvılcım noktası
                                let radius = particle.size * (1.0 - progress * 0.45)
                                let dotRect = CGRect(
                                    x: px - radius,
                                    y: py - radius,
                                    width: radius * 2,
                                    height: radius * 2
                                )
                                context.fill(
                                    Path(ellipseIn: dotRect),
                                    with: .color(sparkColor.opacity(alpha))
                                )
                            }
                        }
                    }
                    .allowsHitTesting(false)
                }
            }
        }
        .accessibilityHidden(true)
        .onAppear {
            startDate = Date()
            isFinished = false
        }
        .task(id: reduceMotion) {
            guard !reduceMotion else {
                isFinished = true
                return
            }
            try? await Task.sleep(for: .milliseconds(Int((burstCycleDuration * 1000).rounded()) + 100))
            if !Task.isCancelled {
                isFinished = true
            }
        }
    }

    private func resolvedSparkColor(_ color: Color) -> Color {
        if color == .white && colorScheme != .dark {
            return .indigo
        }
        return color
    }
}

private struct FireworkParticle {
    let angle: Double
    let distance: Double
    let size: CGFloat
    let color: Color
}

private struct FireworkBurst {
    let normalizedX: Double
    let normalizedY: Double
    let delay: Double
    let lifetime: Double
    let accentColor: Color
    let particles: [FireworkParticle]

    static let defaultBursts: [FireworkBurst] = [
        makeBurst(x: 0.24, y: 0.30, delay: 0.05, lifetime: 1.55, seed: 11, palette: [.cyan, .blue, .mint, .white]),
        makeBurst(x: 0.76, y: 0.26, delay: 0.35, lifetime: 1.60, seed: 29, palette: [.orange, .yellow, .pink, .white]),
        makeBurst(x: 0.50, y: 0.20, delay: 0.70, lifetime: 1.65, seed: 47, palette: [.purple, .cyan, .pink, .yellow]),
        makeBurst(x: 0.34, y: 0.40, delay: 1.25, lifetime: 1.50, seed: 73, palette: [.green, .mint, .yellow, .white]),
        makeBurst(x: 0.68, y: 0.38, delay: 1.55, lifetime: 1.55, seed: 97, palette: [.pink, .orange, .cyan, .white])
    ]

    private static func makeBurst(
        x: Double,
        y: Double,
        delay: Double,
        lifetime: Double,
        seed: Int,
        palette: [Color]
    ) -> FireworkBurst {
        let count = 26
        var items: [FireworkParticle] = []
        items.reserveCapacity(count)

        for i in 0..<count {
            let baseAngle = (Double(i) / Double(count)) * (.pi * 2.0)
            // Deterministik hafif doğal saçılım
            let hash = Double(((i * 37 + seed * 17) % 100)) / 100.0
            let angleJitter = (hash - 0.5) * 0.22
            let speedFactor = 0.55 + Double(((i * 53 + seed * 13) % 100)) / 100.0 * 0.65
            let distance = 78.0 * speedFactor
            let size = CGFloat(2.2 + (hash * 2.0))
            let color = palette[(i + seed) % palette.count]

            items.append(
                FireworkParticle(
                    angle: baseAngle + angleJitter,
                    distance: distance,
                    size: size,
                    color: color
                )
            )
        }

        return FireworkBurst(
            normalizedX: x,
            normalizedY: y,
            delay: delay,
            lifetime: lifetime,
            accentColor: palette.first ?? .cyan,
            particles: items
        )
    }
}
