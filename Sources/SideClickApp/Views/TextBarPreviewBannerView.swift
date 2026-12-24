import SideClickCore
import SwiftUI

/// Studio v2.0 Widget Preview banner rendering the EXACT same `TextBarStripView`
/// and `TextBarLayoutEngine.computeLayout` used by the live floating panel.
/// Uses a `hasMountedPreview` guard so initial tab appearance never animates in.
struct TextBarPreviewBannerView: View {
    @Binding var config: TextBarConfig
    let tokens: SideClickTokens
    let onTestBar: () -> Void

    @ObservedObject private var displayObserver = AccessibilityDisplayObserver.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedSample: TextBarPreviewSample = .color
    @State private var hasMountedPreview: Bool = false

    private var previewLayout: TextBarLayoutResult {
        let sampleText = selectedSample.sampleText
        let suggestion = TextSuggestionEngine.detectLeadingSuggestion(in: sampleText, config: config)
        return TextBarLayoutEngine.computeLayout(
            config: config,
            selectedText: sampleText,
            leadingSuggestion: suggestion
        )
    }

    var body: some View {
        SCSectionCard(tokens: tokens, padding: SideClickTokens.Space.md) {
            HStack(alignment: .center, spacing: SideClickTokens.Space.sm) {
                Text(TextBarStrings.text(.previewSection))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(tokens.textPrimary)

                Spacer()

                Picker(TextBarStrings.text(.previewSampleLabel), selection: $selectedSample) {
                    ForEach(TextBarPreviewSample.allCases) { sample in
                        Text(sample.localizedTitle()).tag(sample)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .frame(maxWidth: 132)

                Button(action: onTestBar) {
                    HStack(spacing: 5) {
                        Image(systemName: "play.fill")
                            .font(.system(size: 9.5, weight: .bold))
                        Text(TextBarStrings.text(.testBarButton))
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundStyle(tokens.accentText)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(tokens.accentSoft)
                    )
                }
                .buttonStyle(.plain)
            }

            // Wallpaper-backed live stage so glass/scrim/rim themes can be evaluated honestly
            ZStack {
                wallpaperBackdrop
                ScrollView(.horizontal, showsIndicators: false) {
                    TextBarStripView(
                        layout: previewLayout,
                        config: config,
                        studioTokens: tokens,
                        reduceTransparency: displayObserver.reduceTransparency,
                        isPreview: true
                    )
                    .scaleEffect(0.76)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 20)
                }
            }
            .frame(height: 92)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(tokens.borderSubtle, lineWidth: 1)
            }
            .animation(
                hasMountedPreview
                    ? SideClickTokens.Motion.resolve(SideClickTokens.Motion.snappy, reduceMotion: reduceMotion)
                    : nil,
                value: selectedSample
            )
            .onAppear {
                DispatchQueue.main.async {
                    hasMountedPreview = true
                }
            }

            SCThinSliderRow(
                title: TextBarStrings.text(.previewLengthLabel),
                valueText: "\(config.widgetLength)",
                value: Binding(
                    get: { Double(config.widgetLength) },
                    set: { config.widgetLength = Int($0.rounded()) }
                ),
                range: Double(TextBarConfig.minWidgetLength)...Double(TextBarConfig.maxWidgetLength),
                step: 1,
                tokens: tokens
            )
        }
    }

    private var wallpaperBackdrop: some View {
        ZStack {
            LinearGradient(
                colors: tokens.isDark
                    ? [
                        Color(red: 0.14, green: 0.16, blue: 0.25),
                        Color(red: 0.22, green: 0.16, blue: 0.30),
                        Color(red: 0.11, green: 0.17, blue: 0.22)
                    ]
                    : [
                        Color(red: 0.78, green: 0.85, blue: 0.96),
                        Color(red: 0.88, green: 0.82, blue: 0.95),
                        Color(red: 0.76, green: 0.90, blue: 0.87)
                    ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Circle()
                .fill(tokens.accent.opacity(tokens.isDark ? 0.30 : 0.22))
                .frame(width: 140, height: 140)
                .blur(radius: 28)
                .offset(x: -110, y: -18)
            Circle()
                .fill(Color.orange.opacity(tokens.isDark ? 0.22 : 0.18))
                .frame(width: 120, height: 120)
                .blur(radius: 28)
                .offset(x: 130, y: 20)
        }
    }
}
