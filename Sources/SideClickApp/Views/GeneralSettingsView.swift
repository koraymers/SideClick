import SideClickCore
import SwiftUI

struct GeneralSettingsView: View {
    @EnvironmentObject private var appState: AppState
    @State private var showResetConfirmation = false

    private var theme: ThemeConfig {
        appState.config.theme
    }

    private var appVersion: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }

    var body: some View {
        Form {
            // Tema & Buzlu Cam Ayarları + 8 Renk Paleti
            Section(L10n.text(.themeSectionTitle)) {
                Picker(L10n.text(.themeSurfaceStyleLabel), selection: Binding(
                    get: { theme.surfaceStyle },
                    set: { style in appState.updateTheme { $0.surfaceStyle = style } }
                )) {
                    ForEach(AppSurfaceStyle.allCases) { style in
                        Text(style.title).tag(style)
                    }
                }

                if theme.surfaceStyle.usesFrostedBlur {
                    let safeGlassIntensity = ConfigStore.clampFinite(theme.glassIntensity, to: 0.2...1.0, default: 0.65)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(L10n.text(.themeGlassIntensityLabel))
                            Spacer()
                            Text("\(Int((safeGlassIntensity * 100).rounded()))%")
                                .font(.callout.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        Slider(
                            value: Binding(
                                get: { safeGlassIntensity },
                                set: { value in appState.updateTheme { $0.glassIntensity = ConfigStore.clampFinite(value, to: 0.2...1.0, default: 0.65) } }
                            ),
                            in: 0.2...1.0,
                            step: 0.05
                        )
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text(L10n.text(.themeAccentColorLabel))
                        .font(.callout.weight(.medium))

                    LazyVGrid(
                        columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4),
                        spacing: 10
                    ) {
                        ForEach(AppAccentColor.allCases) { colorOption in
                            colorSwatchButton(colorOption)
                        }
                    }
                }
                .padding(.vertical, 4)

                Picker(L10n.text(.generalLanguageLabel), selection: Binding(
                    get: { theme.languageOverride },
                    set: { lang in appState.setLanguageOverride(lang) }
                )) {
                    Text("\(L10n.text(.themeLanguageAuto)) (\(AppLanguage.resolve().nativeName))")
                        .tag(Optional<AppLanguage>.none)
                    ForEach(AppLanguage.allCases) { lang in
                        Text(lang.nativeName).tag(Optional(lang))
                    }
                }
            }

            Section(L10n.text(.generalSectionStartup)) {
                Toggle(L10n.text(.generalLaunchAtLogin), isOn: Binding(
                    get: { appState.launchAtLogin.isEnabled },
                    set: { appState.launchAtLogin.setEnabled($0) }
                ))

                if let error = appState.launchAtLogin.lastError {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }

            Section(L10n.text(.generalSectionBackup)) {
                HStack(spacing: 12) {
                    Button {
                        appState.exportConfigWithPanel()
                    } label: {
                        Label(L10n.text(.generalExportJSON), systemImage: "square.and.arrow.up")
                    }

                    Button {
                        appState.importConfigWithPanel()
                    } label: {
                        Label(L10n.text(.generalImportJSON), systemImage: "square.and.arrow.down")
                    }

                    Spacer()

                    Button(role: .destructive) {
                        showResetConfirmation = true
                    } label: {
                        Label(L10n.text(.generalResetAll), systemImage: "arrow.counterclockwise")
                    }
                }

                LabeledContent(L10n.text(.generalConfigFilePath)) {
                    Text(appState.configStore.fileURL.path)
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                if let statusMessage = appState.statusMessage {
                    Text(statusMessage)
                        .font(.caption)
                        .foregroundStyle(theme.accentColor.swiftUIColor)
                }
            }

            Section(L10n.text(.generalSectionAbout)) {
                LabeledContent(L10n.text(.generalAppLabel), value: L10n.text(.appName))
                LabeledContent(L10n.text(.contactDeveloperLabel), value: DeveloperContact.developerName)
                LabeledContent(L10n.text(.generalVersionLabel), value: appVersion)
                LabeledContent(L10n.text(.generalArchLabel), value: "Apple Silicon (arm64)")
                LabeledContent(L10n.text(.generalDistLabel), value: "DMG / Homebrew Cask")
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .confirmationDialog(
            L10n.text(.generalResetConfirmTitle),
            isPresented: $showResetConfirmation,
            titleVisibility: .visible
        ) {
            Button(L10n.text(.reset), role: .destructive) {
                appState.resetToDefaults()
            }
            Button(L10n.text(.cancel), role: .cancel) {}
        }
    }

    private func colorSwatchButton(_ option: AppAccentColor) -> some View {
        let isSelected = (theme.accentColor == option)
        let color = option.swiftUIColor

        return Button {
            appState.updateTheme { $0.accentColor = option }
        } label: {
            HStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(color)
                        .frame(width: 20, height: 20)
                    if isSelected {
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.white)
                    }
                }

                Text(option.title)
                    .font(.caption.weight(isSelected ? .semibold : .regular))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(isSelected ? color.opacity(0.18) : Color.secondary.opacity(0.08))
            .overlay {
                RoundedRectangle(cornerRadius: 9)
                    .stroke(isSelected ? color : Color.secondary.opacity(0.22), lineWidth: isSelected ? 1.5 : 1)
            }
            .clipShape(RoundedRectangle(cornerRadius: 9))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(option.title)
    }
}
