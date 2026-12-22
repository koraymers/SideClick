import SideClickCore
import SwiftUI

struct MonitorView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    let isStandaloneWindow: Bool

    init(isStandaloneWindow: Bool = false) {
        self.isStandaloneWindow = isStandaloneWindow
    }

    private var policy: EffectiveAppPolicy {
        appState.currentEffectivePolicy
    }

    private var tokens: SideClickTokens {
        SideClickTokens.resolve(
            theme: appState.config.theme,
            colorScheme: colorScheme,
            contrast: contrast
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            topStatusBar

            Divider()

            VStack(spacing: SideClickTokens.Space.md) {
                waveformCard
                eventLogCard
            }
            .padding(SideClickTokens.Space.md)
        }
        .onAppear {
            appState.registerMonitorObserver()
        }
        .onDisappear {
            appState.unregisterMonitorObserver()
        }
    }

    private var topStatusBar: some View {
        let statusInfo = VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(L10n.text(.monitorActiveApp))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(appState.frontmostApp.appName)
                    .font(.callout.weight(.semibold))
                    .lineLimit(1)
                    .help(appState.frontmostApp.appName)
                if let matched = policy.matchedExceptionName {
                    Text("\(L10n.text(.monitorExceptionPrefix)) \(matched)")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(tokens.statusWarning.opacity(0.18))
                        .foregroundStyle(tokens.statusWarning)
                        .clipShape(Capsule())
                        .lineLimit(1)
                }
            }

            HStack(spacing: 12) {
                policyPill(L10n.text(.exceptionsMiniSmooth), active: policy.smoothScrollEnabled)
                policyPill(L10n.text(.exceptionsMiniReverse), active: policy.reverseScrollEnabled)
                policyPill(L10n.text(.exceptionsMiniButtons), active: policy.buttonRemappingEnabled)
            }
        }

        let controls = HStack(spacing: 8) {
            if appState.frontmostApp.bundleIdentifier != nil &&
                appState.frontmostApp.bundleIdentifier != Bundle.main.bundleIdentifier {
                Button {
                    appState.addFrontmostAppAsException()
                } label: {
                    Label(L10n.text(.monitorAddException), systemImage: "plus.app")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            Button {
                appState.toggleMonitorPaused()
            } label: {
                Label(
                    appState.isMonitorPaused ? L10n.text(.monitorResume) : L10n.text(.monitorPause),
                    systemImage: appState.isMonitorPaused ? "play.fill" : "pause.fill"
                )
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

            Button {
                appState.clearMonitor()
            } label: {
                Label(L10n.text(.monitorClear), systemImage: "trash")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }

        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                statusInfo
                Spacer(minLength: 8)
                controls
            }
            VStack(alignment: .leading, spacing: 8) {
                statusInfo
                controls
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial)
    }

    private func policyPill(_ title: String, active: Bool) -> some View {
        HStack(spacing: 4) {
            Image(systemName: active ? "checkmark.circle.fill" : "minus.circle")
                .font(.caption)
                .foregroundStyle(active ? tokens.statusPositive : .secondary)
                .accessibilityHidden(true)
            Text(title)
                .font(.caption)
                .foregroundStyle(active ? .primary : .secondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(title)
        .accessibilityValue(active ? L10n.text(.active) : L10n.text(.paused))
    }

    private var waveformCard: some View {
        SCSectionCard(tokens: tokens) {
            HStack {
                Label(L10n.text(.monitorWaveformTitle), systemImage: "waveform.path.ecg")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                HStack(spacing: 12) {
                    legendDot(color: tokens.statusWarning, label: L10n.text(.monitorLegendRaw))
                    legendDot(color: tokens.accent, label: L10n.text(.monitorLegendSmooth))
                }
                .font(.caption)
            }
        } content: {
            ScrollWaveformCanvas(
                samples: appState.scrollSamples,
                rawColor: tokens.statusWarning,
                smoothColor: tokens.accent
            )
            .frame(height: isStandaloneWindow ? 150 : 125)
            .background(Color.black.opacity(tokens.isDark ? 0.22 : 0.05))
            .clipShape(RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous))
            .accessibilityLabel(L10n.text(.monitorWaveformTitle))
            .accessibilityValue(L10n.recordsCount(appState.scrollSamples.count))
        }
    }

    private func legendDot(color: Color, label: String) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
                .accessibilityHidden(true)
            Text(label)
                .foregroundStyle(.secondary)
        }
    }

    private var eventLogCard: some View {
        SCSectionCard(tokens: tokens) {
            HStack {
                Label(L10n.text(.monitorEventsTitle), systemImage: "list.bullet.rectangle")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text(L10n.recordsCount(appState.monitorEntries.count))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        } content: {
            if appState.monitorEntries.isEmpty {
                VStack(spacing: 6) {
                    Text(L10n.text(.monitorEmptyPrompt))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Text(L10n.text(.monitorEmptySubprompt))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.vertical, 24)
            } else {
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(appState.monitorEntries) { entry in
                            HStack(spacing: 10) {
                                Text(entry.kind.title)
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 2)
                                    .frame(minWidth: 84, alignment: .center)
                                    .background(badgeColor(for: entry.kind).opacity(0.16))
                                    .foregroundStyle(badgeColor(for: entry.kind))
                                    .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))

                                Text(entry.summary)
                                    .font(.caption.monospacedDigit().weight(.medium))
                                    .lineLimit(1)
                                    .help(entry.summary)

                                Text(entry.detail)
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .help(entry.detail)

                                Spacer()

                                Text(entry.appName)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .help(entry.appName)
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
        }
        .frame(maxHeight: .infinity)
    }

    private func badgeColor(for kind: MouseMonitorEntry.Kind) -> Color {
        switch kind {
        case .buttonMatched: return tokens.accent
        case .buttonPassThrough: return .secondary
        case .scrollRaw: return tokens.statusWarning
        case .scrollSmooth: return .cyan
        case .internalControl: return .purple
        case .autoRaise: return tokens.statusPositive
        }
    }
}

private struct ScrollWaveformCanvas: View {
    let samples: [ScrollMonitorSample]
    let rawColor: Color
    let smoothColor: Color

    var body: some View {
        Canvas { context, size in
            let midY = size.height / 2.0

            var zeroLine = Path()
            zeroLine.move(to: CGPoint(x: 0, y: midY))
            zeroLine.addLine(to: CGPoint(x: size.width, y: midY))
            context.stroke(zeroLine, with: .color(.secondary.opacity(0.25)), lineWidth: 1)

            guard !samples.isEmpty else { return }

            let maxCount = max(samples.count, 1)
            let stepX = size.width / CGFloat(max(60, maxCount))
            let startX = size.width - CGFloat(samples.count) * stepX
            let maxAmplitude: Double = 60.0

            var smoothPath = Path()
            var startedSmooth = false

            for (index, sample) in samples.enumerated() {
                let x = startX + CGFloat(index) * stepX

                let rawCombined = abs(sample.rawDeltaY) >= abs(sample.rawDeltaX) ? sample.rawDeltaY : sample.rawDeltaX
                if rawCombined != 0 {
                    let clampedRaw = max(-maxAmplitude, min(maxAmplitude, rawCombined))
                    let rawY = midY - CGFloat(clampedRaw / maxAmplitude) * (size.height * 0.44)
                    var bar = Path()
                    bar.move(to: CGPoint(x: x, y: midY))
                    bar.addLine(to: CGPoint(x: x, y: rawY))
                    context.stroke(bar, with: .color(rawColor.opacity(0.85)), lineWidth: 2.5)
                }

                let smoothCombined = abs(sample.smoothDeltaY) >= abs(sample.smoothDeltaX) ? sample.smoothDeltaY : sample.smoothDeltaX
                let clampedSmooth = max(-maxAmplitude, min(maxAmplitude, smoothCombined))
                let smoothY = midY - CGFloat(clampedSmooth / maxAmplitude) * (size.height * 0.44)
                let point = CGPoint(x: x, y: smoothY)

                if !startedSmooth {
                    smoothPath.move(to: point)
                    startedSmooth = true
                } else {
                    smoothPath.addLine(to: point)
                }
            }

            context.stroke(
                smoothPath,
                with: .color(smoothColor),
                style: StrokeStyle(lineWidth: 2.0, lineCap: .round, lineJoin: .round)
            )
        }
    }
}
