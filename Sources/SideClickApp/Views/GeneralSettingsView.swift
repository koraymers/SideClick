import AppKit
import SideClickCore
import SwiftUI

struct GeneralSettingsView: View {
    @EnvironmentObject private var appState: AppState
    @State private var showResetConfirmation = false

    // Birleştirilmiş Hakkında & İletişim (Mail üzerinden geri bildirim) durumu
    @State private var feedbackCategory: DeveloperContact.FeedbackCategory = .feedback
    @State private var feedbackSubject: String = ""
    @State private var feedbackMessage: String = ""
    @State private var includeSystemInfo: Bool = true
    @State private var contactNoticeText: String?
    @State private var pauseHotkeyValidationError: String?

    private static let aboutContactSectionID = "about-contact-section"

    private var theme: ThemeConfig {
        appState.config.theme
    }

    private var appVersion: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.1.3"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "16"
        return "\(short) (\(build))"
    }

    var body: some View {
        ScrollViewReader { proxy in
            Form {
                // 1. Tema & Buzlu Cam Ayarları + 8 Renk Paleti + Dil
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

                // 2. Hızlı Kontroller: Global Duraklatma Kısayolu ve Buzlu Cam Mini HUD
                Section(L10n.text(.hudSectionTitle)) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .center, spacing: 10) {
                            Text(L10n.text(.pauseHotkeyLabel))
                                .font(.callout.weight(.medium))

                            Spacer()

                            ShortcutRecorderView(
                                keyCombo: Binding(
                                    get: { appState.config.pauseHotkey },
                                    set: { newCombo in
                                        guard let newCombo else {
                                            pauseHotkeyValidationError = nil
                                            appState.setPauseHotkey(nil)
                                            return
                                        }
                                        if appState.setPauseHotkey(newCombo) {
                                            pauseHotkeyValidationError = nil
                                        } else {
                                            pauseHotkeyValidationError = L10n.text(.pauseHotkeyRequiresModifier)
                                        }
                                    }
                                ),
                                onSystemActionCaptured: nil
                            )

                            Button(L10n.text(.pauseHotkeyResetDefault)) {
                                pauseHotkeyValidationError = nil
                                appState.setPauseHotkey(AppConfig.defaultPauseHotkey)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }

                        if let errorText = pauseHotkeyValidationError {
                            Label(errorText, systemImage: "exclamationmark.triangle.fill")
                                .font(.caption)
                                .foregroundStyle(.orange)
                        }

                        Text(L10n.text(.pauseHotkeyDesc))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)

                    // US-3.2: Optional Menu Bar Icon Right-Click Action (default OFF)
                    VStack(alignment: .leading, spacing: 4) {
                        Picker(
                            QuickWinsStrings.text(.menuBarRightClickTitle),
                            selection: Binding(
                                get: { appState.config.menuBarRightClickAction },
                                set: { appState.setMenuBarRightClickAction($0) }
                            )
                        ) {
                            ForEach(MenuBarRightClickAction.allCases) { option in
                                Text(option.displayTitle()).tag(option)
                            }
                        }
                        Text(QuickWinsStrings.text(.menuBarRightClickSubtitle))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Toggle(L10n.text(.hudEnabledToggle), isOn: Binding(
                                get: { appState.config.osdHudEnabled },
                                set: { appState.setOSDHudEnabled($0) }
                            ))

                            Spacer()

                            Button {
                                appState.previewHud()
                            } label: {
                                Label(L10n.text(.hudTestButton), systemImage: "sparkles.rectangle.stack")
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }

                        Text(L10n.text(.hudEnabledDesc))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                }

                // 3. Başlangıç & Pencere / Menü Çubuğu Görünürlüğü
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

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(L10n.text(.generalMenuBarIconLabel))
                            Spacer()
                            Picker("", selection: Binding(
                                get: { !appState.config.hideMenuBarIcon },
                                set: { shouldShow in appState.setHideMenuBarIcon(!shouldShow) }
                            )) {
                                Text(L10n.text(.generalMenuBarIconShow)).tag(true)
                                Text(L10n.text(.generalMenuBarIconHide)).tag(false)
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .frame(width: 200)
                        }
                        Text(L10n.text(.generalHideMenuBarIconDesc))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Toggle(L10n.text(.generalShowPreferencesOnLaunch), isOn: Binding(
                            get: { appState.config.showPreferencesOnLaunch },
                            set: { appState.setShowPreferencesOnLaunch($0) }
                        ))
                        Text(L10n.text(.generalShowPreferencesOnLaunchDesc))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                // 4. Güncellemeler (GitHub Releases — Gizlilik Dostu)
                Section(L10n.text(.updateSectionTitle)) {
                    HStack(spacing: 12) {
                        Button {
                            appState.checkForUpdates(userInitiated: true)
                        } label: {
                            HStack(spacing: 6) {
                                if appState.isCheckingForUpdates {
                                    ProgressView()
                                        .controlSize(.small)
                                } else {
                                    Image(systemName: "arrow.triangle.2.circlepath")
                                }
                                Text(appState.isCheckingForUpdates
                                     ? L10n.text(.updateChecking)
                                     : L10n.text(.updateCheckButton))
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(appState.isCheckingForUpdates)

                        Spacer()

                        Text("v\(appVersion)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Toggle(L10n.text(.updateCheckOnLaunchToggle), isOn: Binding(
                            get: { appState.config.checkForUpdatesOnLaunch },
                            set: { appState.setCheckForUpdatesOnLaunch($0) }
                        ))
                        Text(L10n.text(.updateCheckOnLaunchDesc))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                // 5. Yedekleme ve Sıfırlama (US-12.1: Tam & Seçici .sideclick.json Yedekleme)
                Section(L10n.text(.generalSectionBackup)) {
                    HStack(spacing: 12) {
                        Menu {
                            ForEach(BackupExportScope.allCases) { scope in
                                Button(scope.title) {
                                    appState.exportBackupWithPanel(scope: scope)
                                }
                            }
                        } label: {
                            Label(BackupStrings.text(.exportFullBackup), systemImage: "square.and.arrow.up")
                        }

                        Button {
                            appState.importBackupWithPanel()
                        } label: {
                            Label(BackupStrings.text(.importBackup), systemImage: "square.and.arrow.down")
                        }

                        Spacer()

                        Button(role: .destructive) {
                            showResetConfirmation = true
                        } label: {
                            Label(L10n.text(.generalResetAll), systemImage: "arrow.counterclockwise")
                        }
                    }

                    Text(BackupStrings.text(.privacyHistoryExcludedNote))
                        .font(.caption)
                        .foregroundStyle(.secondary)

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

                // 4. En Altta Birleştirilmiş Hakkında & İletişim Bölümü
                Section("\(L10n.text(.generalSectionAbout)) & \(L10n.text(.tabContact))") {
                    LabeledContent(L10n.text(.generalAppLabel), value: L10n.text(.appName))
                    LabeledContent(L10n.text(.contactDeveloperLabel), value: DeveloperContact.developerName)
                    LabeledContent(L10n.text(.generalVersionLabel), value: appVersion)
                    LabeledContent(L10n.text(.generalArchLabel), value: "Apple Silicon (arm64)")
                    LabeledContent(L10n.text(.generalDistLabel), value: "DMG / Homebrew Cask")

                    // Doğrudan geliştirici e-posta satırı + Kopyala / Email Me butonları
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(theme.accentColor.swiftUIColor.opacity(0.18))
                                .frame(width: 36, height: 36)
                            Image(systemName: "envelope.fill")
                                .font(.callout)
                                .foregroundStyle(theme.accentColor.swiftUIColor)
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text(DeveloperContact.developerName)
                                .font(.callout.weight(.semibold))
                            Text(DeveloperContact.developerEmail)
                                .font(.caption.monospaced())
                                .foregroundStyle(.secondary)
                                .textSelection(.enabled)
                        }

                        Spacer()

                        Button {
                            copyEmailAddress()
                        } label: {
                            Label(L10n.text(.contactCopyEmailButton), systemImage: "doc.on.doc")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Button {
                            appState.openDirectEmailToDeveloper()
                            contactNoticeText = L10n.text(.contactMailOpenedNotice)
                        } label: {
                            Label(L10n.text(.contactEmailMeButton), systemImage: "paperplane.fill")
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                    .padding(.vertical, 4)

                    // Yorum & Geri Bildirim (Mail üzerinden gönderim formu)
                    VStack(alignment: .leading, spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Label(L10n.text(.contactFormSectionTitle), systemImage: "text.bubble.fill")
                                .font(.callout.weight(.semibold))
                            Text(L10n.text(.contactHeaderSubtitle))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Picker(L10n.text(.contactCategoryLabel), selection: $feedbackCategory) {
                            ForEach(DeveloperContact.FeedbackCategory.allCases) { item in
                                Text(item.title).tag(item)
                            }
                        }
                        .pickerStyle(.segmented)

                        TextField(L10n.text(.contactSubjectPlaceholder), text: $feedbackSubject)
                            .textFieldStyle(.roundedBorder)

                        ZStack(alignment: .topLeading) {
                            TextEditor(text: $feedbackMessage)
                                .font(.body)
                                .scrollContentBackground(.hidden)
                                .padding(8)
                                .frame(minHeight: 96)
                                .background(Color.secondary.opacity(0.08))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 8)
                                        .stroke(Color.secondary.opacity(0.25), lineWidth: 1)
                                }
                                .clipShape(RoundedRectangle(cornerRadius: 8))

                            if feedbackMessage.isEmpty {
                                Text(L10n.text(.contactMessagePlaceholder))
                                    .font(.body)
                                    .foregroundStyle(.tertiary)
                                    .padding(.horizontal, 13)
                                    .padding(.vertical, 10)
                                    .allowsHitTesting(false)
                            }
                        }

                        Toggle(L10n.text(.contactIncludeSystemInfo), isOn: $includeSystemInfo)
                            .font(.callout)

                        HStack {
                            if let contactNoticeText {
                                Label(contactNoticeText, systemImage: "checkmark.circle.fill")
                                    .font(.caption)
                                    .foregroundStyle(.green)
                            }

                            Spacer()

                            Button {
                                sendFeedbackViaMail()
                            } label: {
                                Label(L10n.text(.contactSendViaMailButton), systemImage: "envelope.badge.fill")
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.regular)
                        }
                    }
                    .padding(.vertical, 4)
                    .id(Self.aboutContactSectionID)
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            .onAppear {
                if appState.scrollToAboutContactToken > 0 {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                        withAnimation {
                            proxy.scrollTo(Self.aboutContactSectionID, anchor: .bottom)
                        }
                    }
                }
            }
            .onChange(of: appState.scrollToAboutContactToken) { _ in
                withAnimation {
                    proxy.scrollTo(Self.aboutContactSectionID, anchor: .bottom)
                }
            }
        }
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

    private func sendFeedbackViaMail() {
        let osVersion = ProcessInfo.processInfo.operatingSystemVersionString
        guard let url = DeveloperContact.feedbackEmailURL(
            category: feedbackCategory,
            subject: feedbackSubject,
            message: feedbackMessage,
            appVersion: appVersion,
            osVersion: osVersion,
            includeSystemInfo: includeSystemInfo
        ) else {
            return
        }
        NSWorkspace.shared.open(url)
        contactNoticeText = L10n.text(.contactMailOpenedNotice)
    }

    private func copyEmailAddress() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(DeveloperContact.developerEmail, forType: .string)
        contactNoticeText = L10n.text(.contactEmailCopied)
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
