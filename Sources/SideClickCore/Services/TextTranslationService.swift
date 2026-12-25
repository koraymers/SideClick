import Foundation
import NaturalLanguage

public struct TextTranslationResult: Equatable, Sendable {
    public let translatedText: String
    public let detectedSourceCode: String?
    public let targetCode: String
    public let engineLabel: String

    public init(
        translatedText: String,
        detectedSourceCode: String?,
        targetCode: String,
        engineLabel: String
    ) {
        self.translatedText = translatedText
        self.detectedSourceCode = detectedSourceCode
        self.targetCode = targetCode
        self.engineLabel = engineLabel
    }
}

public enum TextTranslationError: Error, Equatable, Sendable {
    case emptyInput
    case onlineActionsDisabled
    case networkFailed
}

/// Auto-detecting translation service targeting SideClick's active UI language.
/// Uses Apple's on-device `NLLanguageRecognizer` for instant source language detection and
/// strictly respects `allowOnlineActions` before issuing any HTTPS request (zero cookies,
/// zero redirects, ephemeral `URLSession`).
public enum TextTranslationService: Sendable {
    private static let maxInputLength = 8_000
    private static let allowedHost = "translate.googleapis.com"

    public static func targetCode(for language: AppLanguage) -> String {
        switch language {
        case .english: return "en"
        case .turkish: return "tr"
        case .spanish: return "es"
        case .simplifiedChinese: return "zh-CN"
        case .german: return "de"
        case .french: return "fr"
        case .italian: return "it"
        case .russian: return "ru"
        }
    }

    public static func detectLanguageCode(for text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(String(trimmed.prefix(1_000)))
        guard let dominant = recognizer.dominantLanguage,
              dominant != .undetermined else {
            return nil
        }
        return dominant.rawValue
    }

    public static func badgeText(sourceCode: String?, targetLanguage: AppLanguage) -> String {
        let target = targetCode(for: targetLanguage).uppercased()
        if let src = sourceCode?.trimmingCharacters(in: .whitespacesAndNewlines), !src.isEmpty {
            return "\(src.uppercased()) → \(target)"
        }
        return "AUTO → \(target)"
    }

    public static func buildGoogleTranslateURL(
        text: String,
        targetLanguage: AppLanguage
    ) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let bounded = String(trimmed.prefix(maxInputLength))
        let tl = targetCode(for: targetLanguage)
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))
        guard let encodedQuery = bounded.addingPercentEncoding(withAllowedCharacters: allowed),
              let encodedTL = tl.addingPercentEncoding(withAllowedCharacters: allowed) else {
            return nil
        }
        let urlString = "https://\(allowedHost)/translate_a/single?client=gtx&sl=auto&tl=\(encodedTL)&dt=t&q=\(encodedQuery)"
        guard let url = URL(string: urlString),
              url.scheme?.lowercased() == "https",
              url.host?.lowercased() == allowedHost else {
            return nil
        }
        return url
    }

    public static func parseGoogleTranslateResponse(_ data: Data) -> (translatedText: String, detectedSourceCode: String?)? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [Any],
              let segments = root.first as? [Any] else {
            return nil
        }
        let combined = segments.compactMap { segment -> String? in
            guard let pair = segment as? [Any],
                  let text = pair.first as? String else {
                return nil
            }
            return text
        }.joined()

        let trimmed = combined.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let detected = (root.count > 2 ? root[2] as? String : nil)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return (trimmed, detected?.isEmpty == false ? detected : nil)
    }

    public static func translate(
        text: String,
        targetLanguage: AppLanguage = AppLanguage.current,
        allowOnlineActions: Bool
    ) async -> Result<TextTranslationResult, TextTranslationError> {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return .failure(.emptyInput)
        }
        guard allowOnlineActions else {
            return .failure(.onlineActionsDisabled)
        }
        guard let url = buildGoogleTranslateURL(text: trimmed, targetLanguage: targetLanguage) else {
            return .failure(.networkFailed)
        }

        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 8
        cfg.timeoutIntervalForResource = 10
        cfg.httpShouldSetCookies = false
        cfg.urlCache = nil

        let session = URLSession(configuration: cfg, delegate: NoRedirectSessionDelegate(), delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse,
                  http.statusCode == 200,
                  let parsed = parseGoogleTranslateResponse(data) else {
                return .failure(.networkFailed)
            }
            let srcCode = parsed.detectedSourceCode ?? detectLanguageCode(for: trimmed)
            return .success(TextTranslationResult(
                translatedText: parsed.translatedText,
                detectedSourceCode: srcCode,
                targetCode: targetCode(for: targetLanguage),
                engineLabel: badgeText(sourceCode: srcCode, targetLanguage: targetLanguage)
            ))
        } catch {
            return .failure(.networkFailed)
        }
    }
}

private final class NoRedirectSessionDelegate: NSObject, URLSessionTaskDelegate, Sendable {
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }
}
