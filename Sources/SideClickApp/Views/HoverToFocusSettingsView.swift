import AppKit
import SideClickCore
import SwiftUI

/// Sol menüdeki "Otomatik Odak (Hover-to-Focus / Auto-Raise)" sekmesinin ayar ekranı.
struct HoverToFocusSettingsView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    @State private var excludedPendingDelete: String?

    private var hoverConfig: HoverToFocusConfig {
        appState.config.hoverToFocus
    }

    private var tokens: SideClickTokens {
        SideClickTokens.resolve(
            theme: appState.config.theme,
            colorScheme: colorScheme,
            contrast: contrast
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SideClickTokens.Space.lg) {
                headerAndModeCard
                protectionsAndExclusionsCard
            }
            .padding(SideClickTokens.Space.lg)
        }
        .confirmationDialog(
            excludedPendingDelete.map { "\(L10n.text(.delete)) \($0)" } ?? L10n.text(.delete),
            isPresented: Binding(
                get: { excludedPendingDelete != nil },
                set: { if !$0 { excludedPendingDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button(L10n.text(.delete), role: .destructive) {
                if let bundleID = excludedPendingDelete {
                    appState.removeHoverExcludedApp(bundleIdentifier: bundleID)
                }
                excludedPendingDelete = nil
            }
            Button(L10n.text(.cancel), role: .cancel) {
                excludedPendingDelete = nil
            }
        }
    }

    // MARK: - 1. Ana Anahtar, Odaklama Modu & Bekleme Süresi

    private var headerAndModeCard: some View {
        SCSectionCard(tokens: tokens, highlighted: hoverConfig.enabled) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(L10n.text(.hoverFocusHeaderTitle))
                        .font(.headline)
                    Text(L10n.text(.hoverFocusHeaderSubtitle))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 8)

                Toggle(L10n.text(.hoverFocusEnableToggle), isOn: Binding(
                    get: { hoverConfig.enabled },
                    set: { enabled in
                        appState.updateHoverToFocus { $0.enabled = enabled }
                    }
                ))
                .toggleStyle(.switch)
                .labelsHidden()
            }
        } content: {
            VStack(alignment: .leading, spacing: 14) {
                Text(L10n.text(.hoverFocusModeSectionTitle))
                    .font(.subheadline.weight(.semibold))

                HStack(spacing: 10) {
                    ForEach(HoverToFocusMode.allCases) { mode in
                        modeCard(for: mode)
                    }
                }

                if hoverConfig.mode == .onHover {
                    Divider()

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(L10n.text(.hoverFocusDelayLabel))
                                .font(.callout.weight(.medium))
                            Spacer()
                            Text("\(hoverConfig.delayMs) ms")
                                .font(.caption.monospacedDigit().weight(.semibold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(tokens.surfaceControl))
                        }

                        Slider(
                            value: Binding(
                                get: { Double(hoverConfig.delayMs) },
                                set: { newVal in
                                    let stepped = Int((newVal / 25.0).rounded() * 25.0)
                                    let clamped = min(max(stepped, HoverToFocusConfig.minDelayMs), HoverToFocusConfig.maxDelayMs)
                                    appState.updateHoverToFocus(debounceSave: true) { $0.delayMs = clamped }
                                }
                            ),
                            in: Double(HoverToFocusConfig.minDelayMs)...Double(HoverToFocusConfig.maxDelayMs)
                        )
                        .tint(tokens.accent)
                        .accessibilityLabel(L10n.text(.hoverFocusDelayLabel))
                        .accessibilityValue("\(hoverConfig.delayMs) ms")
                    }
                }

                Divider()

                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L10n.text(.hoverFocusRaiseWindowToggle))
                            .font(.callout.weight(.medium))
                        Text(L10n.text(.hoverFocusRaiseWindowDesc))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Toggle(L10n.text(.hoverFocusRaiseWindowToggle), isOn: Binding(
                        get: { hoverConfig.raiseWindow },
                        set: { val in
                            appState.updateHoverToFocus { $0.raiseWindow = val }
                        }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .accessibilityLabel(L10n.text(.hoverFocusRaiseWindowToggle))
                }
            }
            .opacity(hoverConfig.enabled ? 1.0 : 0.65)
        }
    }

    private func modeCard(for mode: HoverToFocusMode) -> some View {
        let isSelected = (hoverConfig.mode == mode)
        let iconName = (mode == .onScroll) ? "computermouse.fill" : "cursorarrow.motionlines"

        return Button {
            appState.updateHoverToFocus { $0.mode = mode }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: iconName)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(isSelected ? tokens.accent : .secondary)
                        .accessibilityHidden(true)
                    Text(mode.title)
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(.primary)
                    Spacer()
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(tokens.accent)
                            .accessibilityHidden(true)
                    }
                }

                Text(mode.modeDescription)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 84, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous)
                    .fill(isSelected ? tokens.accentSoft : tokens.surfaceControl)
            )
            .overlay(
                RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous)
                    .stroke(isSelected ? tokens.accent.opacity(0.65) : tokens.borderSubtle, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(mode.title), \(mode.modeDescription)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: - 2. Akıllı Korumalar & Hariç Tutulan Uygulamalar

    private var protectionsAndExclusionsCard: some View {
        SCSectionCard(tokens: tokens, highlighted: false) {
            HStack {
                Text(L10n.text(.hoverFocusSafetySectionTitle))
                    .font(.headline)
                Spacer()
                Button {
                    appState.pickHoverExcludedAppWithPanel()
                } label: {
                    Label(L10n.text(.exceptionsPickApp), systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
                .tint(tokens.accent)
                .controlSize(.small)

                Menu {
                    let running = appState.runningUserApplications()
                    if running.isEmpty {
                        Text(L10n.text(.exceptionsNoRunningApps))
                    } else {
                        ForEach(running, id: \.bundleIdentifier) { info in
                            Button(info.appName) {
                                if let bid = info.bundleIdentifier {
                                    appState.addHoverExcludedApp(bundleIdentifier: bid)
                                }
                            }
                        }
                    }
                } label: {
                    Label(L10n.text(.exceptionsAddFromRunning), systemImage: "macwindow")
                }
                .controlSize(.small)
            }
        } content: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "checkmark.shield.fill")
                        .foregroundStyle(tokens.statusPositive)
                        .font(.callout)
                        .accessibilityHidden(true)
                    Text(L10n.text(.hoverFocusSafetyNote))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Divider()

                if hoverConfig.excludedBundleIds.isEmpty {
                    HStack {
                        Text(L10n.text(.hoverFocusExcludedEmpty))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button(L10n.text(.tabExceptions)) {
                            appState.selectedTab = .exceptions
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                } else {
                    VStack(spacing: 6) {
                        ForEach(hoverConfig.excludedBundleIds, id: \.self) { bundleID in
                            excludedAppRow(bundleID: bundleID)
                        }
                    }
                }
            }
        }
    }

    private func excludedAppRow(bundleID: String) -> some View {
        let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
        let appName: String = {
            if let url = appURL,
               let bundle = Bundle(url: url),
               let name = (bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
                ?? (bundle.object(forInfoDictionaryKey: "CFBundleName") as? String) {
                return name
            }
            return appURL?.deletingPathExtension().lastPathComponent ?? bundleID
        }()

        return HStack(spacing: 10) {
            if let url = appURL {
                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                    .resizable()
                    .scaledToFit()
                    .frame(width: 24, height: 24)
            } else {
                Image(systemName: "app.fill")
                    .frame(width: 24, height: 24)
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text(appName)
                    .font(.callout.weight(.medium))
                    .lineLimit(1)
                    .help(appName)
                Text(bundleID)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(bundleID)
            }

            Spacer()

            Button(role: .destructive) {
                excludedPendingDelete = bundleID
            } label: {
                Text(L10n.text(.delete))
            }
            .buttonStyle(.bordered)
            .tint(tokens.statusDanger)
            .controlSize(.small)
            .accessibilityLabel("\(L10n.text(.delete)) \(appName)")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(tokens.surfaceControl)
        )
    }
}
