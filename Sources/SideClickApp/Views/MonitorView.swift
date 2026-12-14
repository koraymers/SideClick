import SideClickCore
import SwiftUI

struct MonitorView: View {
    @EnvironmentObject private var appState: AppState
    let isStandaloneWindow: Bool

    init(isStandaloneWindow: Bool = false) {
        self.isStandaloneWindow = isStandaloneWindow
    }

    private var policy: EffectiveAppPolicy {
        appState.currentEffectivePolicy
    }

    var body: some View {
        VStack(spacing: 0) {
            topStatusBar

            Divider()

            VStack(spacing: 14) {
                waveformCard
                eventLogCard
            }
            .padding(16)
        }
        .onAppear {
            appState.registerMonitorObserver()
        }
        .onDisappear {
            appState.unregisterMonitorObserver()
        }
    }

    private var topStatusBar: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(L10n.text(.monitorActiveApp))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(appState.frontmostApp.appName)
                        .font(.callout.weight(.semibold))
                    if let matched = policy.matchedExceptionName {
                        Text("\(L10n.text(.monitorExceptionPrefix)) \(matched)")
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.orange.opacity(0.18))
                            .foregroundStyle(.orange)
                            .clipShape(Capsule())
                    }
                }

                HStack(spacing: 10) {
                    policyPill(L10n.text(.exceptionsMiniSmooth), active: policy.smoothScrollEnabled)
                    policyPill(L10n.text(.exceptionsMiniReverse), active: policy.reverseScrollEnabled)
                    policyPill(L10n.text(.exceptionsMiniButtons), active: policy.buttonRemappingEnabled)
                }
            }

            Spacer()

            if appState.frontmostApp.bundleIdentifier != nil &&
                appState.frontmostApp.bundleIdentifier != Bundle.main.bundleIdentifier {
                Button {
                    appState.addFrontmostAppAsException()
                } label: {
                    Label(L10n.text(.monitorAddException), systemImage: "plus.app")
                }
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
            .controlSize(.small)

            Button {
                appState.clearMonitor()
            } label: {
                Label(L10n.text(.monitorClear), systemImage: "trash")
            }
            .controlSize(.small)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial)
    }

    private func policyPill(_ title: String, active: Bool) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(active ? Color.green : Color.secondary.opacity(0.4))
                .frame(width: 6, height: 6)
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    private var waveformCard: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label(L10n.text(.monitorWaveformTitle), systemImage: "waveform.path.ecg")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    HStack(spacing: 12) {
                        legendDot(color: .orange, label: L10n.text(.monitorLegendRaw))
                        legendDot(color: .cyan, label: L10n.text(.monitorLegendSmooth))
                    }
                    .font(.caption)
                }

                ScrollWaveformCanvas(samples: appState.scrollSamples)
                    .frame(height: isStandaloneWindow ? 150 : 125)
                    .background(Color.black.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .padding(4)
        }
    }

    private func legendDot(color: Color, label: String) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
            Text(label)
                .foregroundStyle(.secondary)
        }
    }

    private var eventLogCard: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label(L10n.text(.monitorEventsTitle), systemImage: "list.bullet.rectangle")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Text(L10n.recordsCount(appState.monitorEntries.count))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if appState.monitorEntries.isEmpty {
                    VStack(spacing: 6) {
                        Text(L10n.text(.monitorEmptyPrompt))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                        Text(L10n.text(.monitorEmptySubprompt))
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.vertical, 24)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 4) {
                            ForEach(appState.monitorEntries) { entry in
                                HStack(spacing: 10) {
                                    Text(entry.kind.title)
                                        .font(.caption2.weight(.semibold))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(badgeColor(for: entry.kind).opacity(0.16))
                                        .foregroundStyle(badgeColor(for: entry.kind))
                                        .clipShape(RoundedRectangle(cornerRadius: 4))
                                        .frame(width: 68, alignment: .center)

                                    Text(entry.summary)
                                        .font(.caption.weight(.medium))
                                        .lineLimit(1)

                                    Text(entry.detail)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)

                                    Spacer()

                                    Text(entry.appName)
                                        .font(.caption2)
                                        .foregroundStyle(.tertiary)
                                        .lineLimit(1)
                                }
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                            }
                        }
                    }
                }
            }
            .padding(4)
        }
        .frame(maxHeight: .infinity)
    }

    private func badgeColor(for kind: MouseMonitorEntry.Kind) -> Color {
        switch kind {
        case .buttonMatched: return .blue
        case .buttonPassThrough: return .gray
        case .scrollRaw: return .orange
        case .scrollSmooth: return .cyan
        case .internalControl: return .purple
        case .autoRaise: return .green
        }
    }
}

private struct ScrollWaveformCanvas: View {
    let samples: [ScrollMonitorSample]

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
                    context.stroke(bar, with: .color(.orange.opacity(0.85)), lineWidth: 2.5)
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
                with: .color(.cyan),
                style: StrokeStyle(lineWidth: 2.0, lineCap: .round, lineJoin: .round)
            )
        }
    }
}
