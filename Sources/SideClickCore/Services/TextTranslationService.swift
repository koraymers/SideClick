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

/// Auto-detecting multi-engine translation service targeting SideClick's active UI language.
/// - Uses Apple's on-device `NLLanguageRecognizer` for instant source language detection.
/// - Strictly requires `allowOnlineActions == true` before issuing any HTTPS request.
/// - Zero AI tokens required, zero cookies, zero redirects, ephemeral `URLSession`.
/// - 3-engine waterfall for resilience:
///   1. Google Translate `POST` (`translate.googleapis.com`, handles multiline & long chunks)
///   2. Google Clients5 `GET` (`clients5.google.com`)
///   3. MyMemory public API `GET` (`api.mymemory.translated.net`)
public enum TextTranslationService: Sendable {
    private static let maxInputLength = 8_000
    private static let googlePostChunkLimit = 4_500
    private static let clients5Limit = 1_400
    private static let myMemoryLimit = 490
    private static let googleHost = "translate.googleapis.com"
    private static let clients5Host = "clients5.google.com"
    private static let myMemoryHost = "api.mymemory.translated.net"
    private static let userAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)"
    private static let formAllowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))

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

    // MARK: - URL Builders

    public static func buildGoogleTranslateURL(
        text: String,
        targetLanguage: AppLanguage
    ) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let bounded = String(trimmed.prefix(maxInputLength))
        let tl = targetCode(for: targetLanguage)
        guard let encodedQuery = bounded.addingPercentEncoding(withAllowedCharacters: formAllowed),
              let encodedTL = tl.addingPercentEncoding(withAllowedCharacters: formAllowed) else {
            return nil
        }
        let urlString = "https://\(googleHost)/translate_a/single?client=gtx&sl=auto&tl=\(encodedTL)&dt=t&q=\(encodedQuery)"
        guard let url = URL(string: urlString),
              url.scheme?.lowercased() == "https",
              url.host?.lowercased() == googleHost else {
            return nil
        }
        return url
    }

    public static func buildGooglePostEndpointURL(targetLanguage: AppLanguage) -> URL? {
        let tl = targetCode(for: targetLanguage)
        guard let encodedTL = tl.addingPercentEncoding(withAllowedCharacters: formAllowed) else {
            return nil
        }
        guard let url = URL(string: "https://\(googleHost)/translate_a/single?client=gtx&sl=auto&tl=\(encodedTL)&dt=t"),
              url.scheme?.lowercased() == "https",
              url.host?.lowercased() == googleHost else {
            return nil
        }
        return url
    }

    public static func buildClients5URL(
        text: String,
        targetLanguage: AppLanguage
    ) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let bounded = String(trimmed.prefix(clients5Limit))
        var comps = URLComponents()
        comps.scheme = "https"
        comps.host = clients5Host
        comps.path = "/translate_a/t"
        comps.queryItems = [
            URLQueryItem(name: "client", value: "dict-chrome-ex"),
            URLQueryItem(name: "sl", value: "auto"),
            URLQueryItem(name: "tl", value: targetCode(for: targetLanguage)),
            URLQueryItem(name: "q", value: bounded)
        ]
        guard let url = comps.url,
              url.scheme?.lowercased() == "https",
              url.host?.lowercased() == clients5Host else {
            return nil
        }
        return url
    }

    public static func buildMyMemoryURL(
        text: String,
        sourceCode: String?,
        targetLanguage: AppLanguage
    ) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let bounded = String(trimmed.prefix(myMemoryLimit))
        let tl = targetCode(for: targetLanguage)
        let normalizedSource: String = {
            if let src = sourceCode?.trimmingCharacters(in: .whitespacesAndNewlines),
               !src.isEmpty,
               src.lowercased() != tl.lowercased() {
                return src
            }
            return targetLanguage == .english ? "autodetect" : "en"
        }()

        var comps = URLComponents()
        comps.scheme = "https"
        comps.host = myMemoryHost
        comps.path = "/get"
        comps.queryItems = [
            URLQueryItem(name: "q", value: bounded),
            URLQueryItem(name: "langpair", value: "\(normalizedSource)|\(tl)")
        ]
        guard let url = comps.url,
              url.scheme?.lowercased() == "https",
              url.host?.lowercased() == myMemoryHost else {
            return nil
        }
        return url
    }

    // MARK: - Response Parsers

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

    public static func parseClients5Response(_ data: Data) -> (translatedText: String, detectedSourceCode: String?)? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [Any] else {
            return nil
        }
        var parts: [String] = []
        var detected: String?
        for item in root {
            if let pair = item as? [Any], let text = pair.first as? String {
                parts.append(text)
                if detected == nil, pair.count > 1, let src = pair[1] as? String {
                    let clean = src.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !clean.isEmpty { detected = clean }
                }
            } else if let text = item as? String {
                parts.append(text)
            }
        }
        let combined = parts.joined().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !combined.isEmpty else { return nil }
        return (combined, detected)
    }

    public static func parseMyMemoryResponse(_ data: Data) -> (translatedText: String, detectedSourceCode: String?)? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        if let status = root["responseStatus"] as? Int, status != 200 {
            return nil
        }
        if let statusStr = root["responseStatus"] as? String, statusStr != "200" {
            return nil
        }
        guard let responseData = root["responseData"] as? [String: Any],
              let rawText = responseData["translatedText"] as? String else {
            return nil
        }
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        let upper = trimmed.uppercased()
        guard !trimmed.isEmpty,
              !upper.contains("MYMEMORY WARNING"),
              !upper.contains("INVALID LANGUAGE PAIR"),
              !upper.contains("QUERY LENGTH LIMIT") else {
            return nil
        }
        return (trimmed, nil)
    }

    private static let sharedSession: URLSession = {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 8
        cfg.timeoutIntervalForResource = 12
        cfg.httpShouldSetCookies = false
        cfg.urlCache = nil
        return URLSession(configuration: cfg, delegate: NoRedirectSessionDelegate(), delegateQueue: nil)
    }()

    // MARK: - Live Waterfall Execution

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

        let bounded = String(trimmed.prefix(maxInputLength))
        let localDetected = detectLanguageCode(for: bounded)
        let session = sharedSession

        // Engine 1: Google Translate POST (supports multiline & long chunked inputs)
        if let result = await translateViaGooglePost(
            text: bounded,
            targetLanguage: targetLanguage,
            fallbackSource: localDetected,
            session: session
        ) {
            return .success(result)
        }

        // Engine 2: Google Clients5 GET
        if let url = buildClients5URL(text: bounded, targetLanguage: targetLanguage) {
            var req = URLRequest(url: url)
            req.httpMethod = "GET"
            req.setValue("application/json", forHTTPHeaderField: "Accept")
            req.setValue(userAgent, forHTTPHeaderField: "User-Agent")
            if let data = await fetchOK(request: req, session: session),
               let parsed = parseClients5Response(data) {
                let src = parsed.detectedSourceCode ?? localDetected
                return .success(TextTranslationResult(
                    translatedText: parsed.translatedText,
                    detectedSourceCode: src,
                    targetCode: targetCode(for: targetLanguage),
                    engineLabel: badgeText(sourceCode: src, targetLanguage: targetLanguage)
                ))
            }
        }

        // Engine 3: MyMemory public API GET
        if let url = buildMyMemoryURL(text: bounded, sourceCode: localDetected, targetLanguage: targetLanguage) {
            var req = URLRequest(url: url)
            req.httpMethod = "GET"
            req.setValue("application/json", forHTTPHeaderField: "Accept")
            req.setValue(userAgent, forHTTPHeaderField: "User-Agent")
            if let data = await fetchOK(request: req, session: session),
               let parsed = parseMyMemoryResponse(data) {
                let src = parsed.detectedSourceCode ?? localDetected
                return .success(TextTranslationResult(
                    translatedText: parsed.translatedText,
                    detectedSourceCode: src,
                    targetCode: targetCode(for: targetLanguage),
                    engineLabel: badgeText(sourceCode: src, targetLanguage: targetLanguage)
                ))
            }
        }

        return .failure(.networkFailed)
    }

    private static func translateViaGooglePost(
        text: String,
        targetLanguage: AppLanguage,
        fallbackSource: String?,
        session: URLSession
    ) async -> TextTranslationResult? {
        guard let url = buildGooglePostEndpointURL(targetLanguage: targetLanguage) else {
            return nil
        }
        let chunks = splitIntoChunks(text, maxLength: googlePostChunkLimit)
        var translatedChunks: [String] = []
        var detectedSource: String?

        for chunk in chunks {
            guard !Task.isCancelled,
                  let encoded = chunk.addingPercentEncoding(withAllowedCharacters: formAllowed) else {
                return nil
            }
            var req = URLRequest(url: url)
            req.httpMethod = "POST"
            req.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
            req.setValue("application/json", forHTTPHeaderField: "Accept")
            req.setValue(userAgent, forHTTPHeaderField: "User-Agent")
            req.httpBody = Data("q=\(encoded)".utf8)

            guard let data = await fetchOK(request: req, session: session),
                  let parsed = parseGoogleTranslateResponse(data) else {
                return nil
            }
            translatedChunks.append(parsed.translatedText)
            if detectedSource == nil {
                detectedSource = parsed.detectedSourceCode
            }
        }

        let joined = translatedChunks.joined(separator: "\n\n").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !joined.isEmpty else { return nil }
        let src = detectedSource ?? fallbackSource
        return TextTranslationResult(
            translatedText: joined,
            detectedSourceCode: src,
            targetCode: targetCode(for: targetLanguage),
            engineLabel: badgeText(sourceCode: src, targetLanguage: targetLanguage)
        )
    }

    private static let maxResponseBytes = 512 * 1024

    private static func fetchOK(request: URLRequest, session: URLSession) async -> Data? {
        do {
            let (bytes, response) = try await session.bytes(for: request)
            guard let http = response as? HTTPURLResponse,
                  http.statusCode == 200 else {
                return nil
            }
            if http.expectedContentLength > Int64(maxResponseBytes) {
                return nil
            }
            var data = Data()
            data.reserveCapacity(min(Int(max(0, http.expectedContentLength)), maxResponseBytes))
            for try await byte in bytes {
                if data.count >= maxResponseBytes {
                    return nil
                }
                data.append(byte)
            }
            return data.isEmpty ? nil : data
        } catch {
            return nil
        }
    }

    private static func splitIntoChunks(_ text: String, maxLength: Int) -> [String] {
        guard text.count > maxLength else { return [text] }
        let paragraphs = text.components(separatedBy: "\n")
        var chunks: [String] = []
        var current = ""

        for paragraph in paragraphs {
            let candidate = current.isEmpty ? paragraph : "\(current)\n\(paragraph)"
            if candidate.count <= maxLength {
                current = candidate
            } else {
                if !current.isEmpty {
                    chunks.append(current)
                    current = ""
                }
                if paragraph.count <= maxLength {
                    current = paragraph
                } else {
                    var start = paragraph.startIndex
                    while start < paragraph.endIndex {
                        let end = paragraph.index(start, offsetBy: maxLength, limitedBy: paragraph.endIndex) ?? paragraph.endIndex
                        chunks.append(String(paragraph[start..<end]))
                        start = end
                    }
                }
            }
        }
        if !current.isEmpty {
            chunks.append(current)
        }
        return chunks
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
