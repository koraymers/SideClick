import AppKit
import SideClickCore
import SwiftUI

/// Geliştirici iletişim (Koray Mersinli) ve e-posta üzerinden yorum/geri bildirim gönderme sayfası.
struct ContactView: View {
    @EnvironmentObject private var appState: AppState

    @State private var category: DeveloperContact.FeedbackCategory = .feedback
    @State private var subject: String = ""
    @State private var message: String = ""
    @State private var includeSystemInfo: Bool = true
    @State private var noticeText: String?

    private var theme: ThemeConfig {
        appState.config.theme
    }

    private var accentColor: Color {
        theme.accentColor.swiftUIColor
    }

    private var appVersion: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Başlık
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.text(.contactHeaderTitle))
                        .font(.title2.weight(.bold))
                    Text(L10n.text(.contactHeaderSubtitle))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                // Geliştirici kartı + Doğrudan "Email Me" butonu
                HStack(spacing: 16) {
                    ZStack {
                        Circle()
                            .fill(accentColor.opacity(0.18))
                            .frame(width: 54, height: 54)
                        Image(systemName: "envelope.fill")
                            .font(.title2)
                            .foregroundStyle(accentColor)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text(L10n.text(.contactDeveloperLabel))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(DeveloperContact.developerName)
                            .font(.headline)
                        Text(DeveloperContact.developerEmail)
                            .font(.callout.monospaced())
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }

                    Spacer()

                    HStack(spacing: 10) {
                        Button {
                            copyEmailAddress()
                        } label: {
                            Label(L10n.text(.contactCopyEmailButton), systemImage: "doc.on.doc")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.regular)

                        Button {
                            appState.openDirectEmailToDeveloper()
                            noticeText = L10n.text(.contactMailOpenedNotice)
                        } label: {
                            Label(L10n.text(.contactEmailMeButton), systemImage: "paperplane.fill")
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.regular)
                    }
                }
                .padding(16)
                .frostedCard(theme: theme, highlighted: true)

                // Yorum & Geri Bildirim (Mail üzerinden gönderim formu)
                VStack(alignment: .leading, spacing: 14) {
                    Label(L10n.text(.contactFormSectionTitle), systemImage: "text.bubble.fill")
                        .font(.headline)

                    Picker(L10n.text(.contactCategoryLabel), selection: $category) {
                        ForEach(DeveloperContact.FeedbackCategory.allCases) { item in
                            Text(item.title).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)

                    TextField(L10n.text(.contactSubjectPlaceholder), text: $subject)
                        .textFieldStyle(.roundedBorder)

                    ZStack(alignment: .topLeading) {
                        TextEditor(text: $message)
                            .font(.body)
                            .scrollContentBackground(.hidden)
                            .padding(8)
                            .frame(minHeight: 120)
                            .background(Color.secondary.opacity(0.08))
                            .overlay {
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(Color.secondary.opacity(0.25), lineWidth: 1)
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 8))

                        if message.isEmpty {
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
                        if let noticeText {
                            Label(noticeText, systemImage: "checkmark.circle.fill")
                                .font(.caption)
                                .foregroundStyle(.green)
                        }

                        Spacer()

                        Button {
                            sendFeedbackViaMail()
                        } label: {
                            Label(L10n.text(.contactSendViaMailButton), systemImage: "envelope.badge.fill")
                                .padding(.horizontal, 8)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                    }
                }
                .padding(18)
                .frostedCard(theme: theme)
            }
            .padding(20)
        }
    }

    private func sendFeedbackViaMail() {
        let osVersion = ProcessInfo.processInfo.operatingSystemVersionString
        guard let url = DeveloperContact.feedbackEmailURL(
            category: category,
            subject: subject,
            message: message,
            appVersion: appVersion,
            osVersion: osVersion,
            includeSystemInfo: includeSystemInfo
        ) else {
            return
        }
        NSWorkspace.shared.open(url)
        noticeText = L10n.text(.contactMailOpenedNotice)
    }

    private func copyEmailAddress() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(DeveloperContact.developerEmail, forType: .string)
        noticeText = L10n.text(.contactEmailCopied)
    }
}
