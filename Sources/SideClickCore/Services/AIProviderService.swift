import Foundation
import Security

/// macOS Keychain storage exclusively for user-supplied Text Bar AI keys.
/// Keys are NEVER persisted inside `config.json` or `.sideclick.json` backups.
public enum TextBarKeychainStore: Sendable {
    public static let serviceName = "com.sideclick.textbar.ai"

    @discardableResult
    public static func saveKey(_ key: String, providerID: String) -> Bool {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let data = trimmed.data(using: .utf8) else {
            return deleteKey(providerID: providerID)
        }
        let matchQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName,
            kSecAttrAccount as String: providerID
        ]
        let updateAttributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]
        let updateStatus = SecItemUpdate(matchQuery as CFDictionary, updateAttributes as CFDictionary)
        if updateStatus == errSecSuccess {
            return true
        }
        guard updateStatus == errSecItemNotFound else {
            return false
        }
        var addQuery = matchQuery
        addQuery[kSecValueData as String] = data
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        return SecItemAdd(addQuery as CFDictionary, nil) == errSecSuccess
    }

    public static func loadKey(providerID: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName,
            kSecAttrAccount as String: providerID,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var ref: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &ref) == errSecSuccess,
              let data = ref as? Data,
              let str = String(data: data, encoding: .utf8),
              !str.isEmpty else {
            return nil
        }
        return str
    }

    public static func hasKey(providerID: String) -> Bool {
        loadKey(providerID: providerID) != nil
    }

    @discardableResult
    public static func deleteKey(providerID: String) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName,
            kSecAttrAccount as String: providerID
        ]
        let status = SecItemDelete(query as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }
}

public enum TextBarAIError: Error, Equatable, Sendable {
    case onlineDisabled
    case missingAPIKey
    case invalidEndpoint
    case providerUnavailable
    case requestFailed(String)

    public var localizedUserMessage: String {
        switch self {
        case .onlineDisabled: return TextBarStrings.text(.aiOfflineError)
        case .missingAPIKey: return TextBarStrings.text(.aiMissingKeyError)
        case .invalidEndpoint, .providerUnavailable, .requestFailed:
            return TextBarStrings.text(.aiRequestFailedError)
        }
    }
}

/// Privacy-first AI execution layer:
/// - Offline/local providers (Ollama Local on `127.0.0.1` / Apple Intelligence hook) NEVER silently fall back to cloud.
/// - Cloud BYOK providers run ONLY when `allowOnlineActions == true` using HTTPS + Keychain keys.
public enum AIProviderService: Sendable {
    private final class NoRedirectDelegate: NSObject, URLSessionTaskDelegate, Sendable {
        func urlSession(
            _ session: URLSession,
            task: URLSessionTask,
            willPerformHTTPRedirection response: HTTPURLResponse,
            newRequest request: URLRequest,
            completionHandler: @escaping (URLRequest?) -> Void
        ) {
            // Never follow redirects (prevents HTTPS->HTTP downgrade, SSRF, and API key leakage)
            completionHandler(nil)
        }
    }

    private static let noRedirectSession: URLSession = {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 25
        cfg.timeoutIntervalForResource = 30
        cfg.httpShouldSetCookies = false
        cfg.urlCache = nil
        return URLSession(configuration: cfg, delegate: NoRedirectDelegate(), delegateQueue: nil)
    }()

    public static func runPrompt(
        prompt: String,
        selectedText: String,
        provider: TextBarAIProviderConfig,
        allowOnlineActions: Bool
    ) async -> Result<String, TextBarAIError> {
        let composedPrompt = prompt.contains("{{selected_text}}")
            ? prompt.replacingOccurrences(of: "{{selected_text}}", with: selectedText)
            : "\(prompt)\n\n\(selectedText)"

        if provider.kind == .appleIntelligence {
            // macOS 15+ Writing Tools / Foundation Models integration placeholder; stays 100% local.
            return .failure(.providerUnavailable)
        }

        if provider.kind == .ollamaLocal {
            let localBase = provider.customBaseURL.isEmpty ? provider.kind.defaultBaseURL : provider.customBaseURL
            guard TextBarSanitizer.isAllowedAIProviderURL(localBase, kind: .ollamaLocal) else {
                return .failure(.invalidEndpoint)
            }
            return await callOpenAICompatible(
                baseURLString: localBase,
                model: provider.model.isEmpty ? provider.kind.defaultModel : provider.model,
                apiKey: nil,
                prompt: composedPrompt,
                isLocalOllama: true
            )
        }

        // Cloud provider strictly requires opt-in online permission
        guard allowOnlineActions else {
            return .failure(.onlineDisabled)
        }
        guard let apiKey = TextBarKeychainStore.loadKey(providerID: provider.id) else {
            return .failure(.missingAPIKey)
        }
        let baseURL = provider.customBaseURL.isEmpty ? provider.kind.defaultBaseURL : provider.customBaseURL
        guard TextBarSanitizer.isAllowedAIProviderURL(baseURL, kind: provider.kind) else {
            return .failure(.invalidEndpoint)
        }

        if provider.kind == .claude {
            return await callAnthropic(
                baseURLString: baseURL,
                model: provider.model.isEmpty ? provider.kind.defaultModel : provider.model,
                apiKey: apiKey,
                prompt: composedPrompt
            )
        }

        return await callOpenAICompatible(
            baseURLString: baseURL,
            model: provider.model.isEmpty ? provider.kind.defaultModel : provider.model,
            apiKey: apiKey,
            prompt: composedPrompt,
            isLocalOllama: false
        )
    }

    /// Builds the target request endpoint URL for a provider (exposed for unit tests).
    public static func endpointURL(for provider: TextBarAIProviderConfig) -> URL? {
        var baseURL = (provider.customBaseURL.isEmpty ? provider.kind.defaultBaseURL : provider.customBaseURL)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if provider.kind == .gemini, baseURL.lowercased().hasSuffix("/v1beta") {
            baseURL += "/openai"
        }
        guard !baseURL.isEmpty else { return nil }
        switch provider.kind {
        case .appleIntelligence:
            return nil
        case .ollamaLocal:
            return URL(string: "\(baseURL)/api/chat")
        case .claude:
            return URL(string: "\(baseURL)/messages")
        default:
            return URL(string: "\(baseURL)/chat/completions")
        }
    }

    private static let maxResponseBytes = 2 * 1024 * 1024

    private static func readBoundedResponse(for request: URLRequest) async throws -> (Data, HTTPURLResponse?) {
        let (bytes, response) = try await noRedirectSession.bytes(for: request)
        let http = response as? HTTPURLResponse
        if let expectedLength = http?.expectedContentLength, expectedLength > Int64(maxResponseBytes) {
            throw TextBarAIError.requestFailed("response_too_large")
        }
        var data = Data()
        if let expectedLength = http?.expectedContentLength, expectedLength > 0 {
            data.reserveCapacity(min(Int(expectedLength), maxResponseBytes))
        }
        for try await byte in bytes {
            if data.count >= maxResponseBytes {
                throw TextBarAIError.requestFailed("response_too_large")
            }
            data.append(byte)
        }
        return (data, http)
    }

    private static func callOpenAICompatible(
        baseURLString: String,
        model: String,
        apiKey: String?,
        prompt: String,
        isLocalOllama: Bool
    ) async -> Result<String, TextBarAIError> {
        var trimmedBase = baseURLString.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if trimmedBase.lowercased().hasSuffix("generativelanguage.googleapis.com/v1beta") {
            trimmedBase += "/openai"
        }
        let endpointPath = isLocalOllama ? "\(trimmedBase)/api/chat" : "\(trimmedBase)/chat/completions"
        guard let url = URL(string: endpointPath) else { return .failure(.invalidEndpoint) }

        var req = URLRequest(url: url, timeoutInterval: 25)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let apiKey, !apiKey.isEmpty {
            req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }

        let body: [String: Any] = [
            "model": model,
            "stream": false,
            "messages": [["role": "user", "content": prompt]]
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: body) else {
            return .failure(.requestFailed("encode"))
        }
        req.httpBody = data

        do {
            let (responseData, http) = try await readBoundedResponse(for: req)
            guard let http, (200...299).contains(http.statusCode) else {
                return .failure(.requestFailed("status"))
            }
            if let json = try JSONSerialization.jsonObject(with: responseData) as? [String: Any] {
                if let msg = (json["message"] as? [String: Any])?["content"] as? String {
                    return .success(msg.trimmingCharacters(in: .whitespacesAndNewlines))
                }
                if let choices = json["choices"] as? [[String: Any]],
                   let content = (choices.first?["message"] as? [String: Any])?["content"] as? String {
                    return .success(content.trimmingCharacters(in: .whitespacesAndNewlines))
                }
            }
            return .failure(.requestFailed("parse"))
        } catch {
            return .failure(.requestFailed(error.localizedDescription))
        }
    }

    private static func callAnthropic(
        baseURLString: String,
        model: String,
        apiKey: String,
        prompt: String
    ) async -> Result<String, TextBarAIError> {
        let trimmedBase = baseURLString.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: "\(trimmedBase)/messages") else { return .failure(.invalidEndpoint) }

        var req = URLRequest(url: url, timeoutInterval: 25)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        req.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")

        let body: [String: Any] = [
            "model": model,
            "max_tokens": 1024,
            "messages": [["role": "user", "content": prompt]]
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: body) else {
            return .failure(.requestFailed("encode"))
        }
        req.httpBody = data

        do {
            let (responseData, http) = try await readBoundedResponse(for: req)
            guard let http, (200...299).contains(http.statusCode) else {
                return .failure(.requestFailed("status"))
            }
            if let json = try JSONSerialization.jsonObject(with: responseData) as? [String: Any],
               let content = json["content"] as? [[String: Any]],
               let text = content.first?["text"] as? String {
                return .success(text.trimmingCharacters(in: .whitespacesAndNewlines))
            }
            return .failure(.requestFailed("parse"))
        } catch {
            return .failure(.requestFailed(error.localizedDescription))
        }
    }
}
