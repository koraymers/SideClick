import Foundation

/// Geliştirici iletişim bilgileri ve macOS varsayılan Mail uygulaması için mailto: URL üretici.
public enum DeveloperContact {
    public static let developerName = "Koray Mersinli"
    public static let developerEmail = "koray.mers@outlook.com"
    public static let buyMeACoffeeURLString = "https://buymeacoffee.com/koraymers"
    public static var buyMeACoffeeURL: URL? {
        URL(string: buyMeACoffeeURLString)
    }

    public enum FeedbackCategory: String, CaseIterable, Identifiable, Sendable {
        case feedback
        case bugReport
        case featureRequest

        public var id: String { rawValue }

        public var title: String {
            localizedTitle(language: AppLanguage.current)
        }

        public func localizedTitle(language: AppLanguage) -> String {
            switch self {
            case .feedback: return L10n.text(.contactCategoryFeedback, language: language)
            case .bugReport: return L10n.text(.contactCategoryBug, language: language)
            case .featureRequest: return L10n.text(.contactCategoryFeature, language: language)
            }
        }
    }

    /// Doğrudan macOS Mail uygulamasını `To: koray.mers@outlook.com` ile açan mailto URL'i üretir.
    public static func directEmailURL(subject: String = "SideClick") -> URL? {
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = developerEmail
        if !subject.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            components.queryItems = [URLQueryItem(name: "subject", value: subject)]
        }
        return components.url
    }

    /// Yorum & geri bildirim formu için başlık ve gövde içeren RFC-uyumlu mailto URL'i üretir.
    public static func feedbackEmailURL(
        category: FeedbackCategory,
        subject: String,
        message: String,
        appVersion: String,
        osVersion: String,
        includeSystemInfo: Bool = true,
        language: AppLanguage = AppLanguage.current
    ) -> URL? {
        let trimmedSubject = subject.trimmingCharacters(in: .whitespacesAndNewlines)
        let categoryLabel = category.localizedTitle(language: language)
        let fullSubject = trimmedSubject.isEmpty
            ? "[SideClick] \(categoryLabel)"
            : "[SideClick - \(categoryLabel)] \(trimmedSubject)"

        var bodyLines: [String] = []
        let trimmedMessage = message.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedMessage.isEmpty {
            bodyLines.append(trimmedMessage)
        } else {
            bodyLines.append(L10n.text(.contactDefaultBodyHint, language: language))
        }

        if includeSystemInfo {
            bodyLines.append("")
            bodyLines.append("---")
            bodyLines.append("App: SideClick \(appVersion)")
            bodyLines.append("macOS: \(osVersion)")
            bodyLines.append("Language: \(language.rawValue)")
        }

        var components = URLComponents()
        components.scheme = "mailto"
        components.path = developerEmail
        components.queryItems = [
            URLQueryItem(name: "subject", value: fullSubject),
            URLQueryItem(name: "body", value: bodyLines.joined(separator: "\n"))
        ]
        return components.url
    }
}
