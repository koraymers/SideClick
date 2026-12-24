import Foundation
import JavaScriptCore

/// Local text transforms, word-level Corrections Diff generator, Copy with Source,
/// and sandboxed `JavaScriptCore` evaluator (`function run(selected_text)` — zero FS/shell/network).
public enum TextTransformService: Sendable {
    public static func apply(actionID: String, to text: String) -> String? {
        switch actionID {
        case "format.uppercase":
            return text.uppercased()
        case "format.lowercase":
            return text.lowercased()
        case "format.titleCase":
            return titleCase(text)
        case "format.sentenceCase":
            return sentenceCase(text)
        case "format.trimLines":
            return cleanLines(text)
        case "format.clear":
            return text.trimmingCharacters(in: .whitespacesAndNewlines)
        case "format.bold":
            return "**\(text)**"
        case "format.italic":
            return "*\(text)*"
        case "format.underline":
            return "<u>\(text)</u>"
        case "format.strikethrough":
            return "~~\(text)~~"
        default:
            return nil
        }
    }

    public static func titleCase(_ text: String) -> String {
        text.localizedCapitalized
    }

    public static func sentenceCase(_ text: String) -> String {
        var out = ""
        out.reserveCapacity(text.count)
        var capitalizeNext = true
        for ch in text.lowercased() {
            if capitalizeNext, ch.isLetter {
                // Append uppercased String directly so multi-character mappings (ß -> SS, ﬁ -> FI) never trap.
                out.append(ch.uppercased())
                capitalizeNext = false
            } else {
                out.append(ch)
                if ch == "." || ch == "!" || ch == "?" || ch == "\n" {
                    capitalizeNext = true
                }
            }
        }
        return out
    }

    public static func cleanLines(_ text: String) -> String {
        let lines = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
        var out: [String] = []
        var prevEmpty = false
        for line in lines {
            if line.isEmpty {
                if !prevEmpty && !out.isEmpty { out.append("") }
                prevEmpty = true
            } else {
                out.append(line)
                prevEmpty = false
            }
        }
        return out.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public static func formatCopyWithSource(text: String, appName: String?) -> String {
        let df = DateFormatter()
        df.dateStyle = .medium
        df.timeStyle = .short
        let source = appName?.isEmpty == false ? appName! : "macOS"
        return "\"\(text)\"\n— \(source) (\(df.string(from: Date())))"
    }

    public static func buildWebSearchURL(query: String) -> URL? {
        var comps = URLComponents(string: "https://duckduckgo.com/")
        comps?.queryItems = [URLQueryItem(name: "q", value: query.trimmingCharacters(in: .whitespacesAndNewlines))]
        return comps?.url
    }

    /// Strict RFC 3986 unreserved encoding so untrusted text cannot inject `&`, `=`, `?`, `#`, `/`, `@`, or `+` into URL queries.
    public static func strictPercentEncode(_ value: String) -> String {
        let unreserved = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        return value.addingPercentEncoding(withAllowedCharacters: unreserved) ?? ""
    }

    public static func resolveURLTemplate(_ template: String, selectedText: String) -> URL? {
        guard TextBarSanitizer.isSafeURLTemplate(template) else { return nil }
        let encoded = strictPercentEncode(selectedText)
        let resolved = template
            .replacingOccurrences(of: "{{url_encoded__selected_text}}", with: encoded)
            .replacingOccurrences(of: "{{selected_text}}", with: encoded)
        guard let url = URL(string: resolved),
              let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http",
              let host = url.host, !host.isEmpty else { return nil }
        return url
    }

    public static func resolveSnippetPlaceholders(_ body: String, clipboardText: String = "") -> String {
        let df = DateFormatter()
        df.dateStyle = .medium
        df.timeStyle = .none
        let tf = DateFormatter()
        tf.dateStyle = .none
        tf.timeStyle = .short
        return body
            .replacingOccurrences(of: "{Date}", with: df.string(from: Date()))
            .replacingOccurrences(of: "{Time}", with: tf.string(from: Date()))
            .replacingOccurrences(of: "{Clipboard}", with: clipboardText)
    }

    /// Computes word-level diff segments for Corrections Diff view (`removed` = red strikethrough, `added` = green underline).
    public static func diffWords(original: String, revised: String) -> [TextBarDiffSegment] {
        let origTokens = tokenizeWordsAndSpaces(original)
        let revTokens = tokenizeWordsAndSpaces(revised)
        let diff = revTokens.difference(from: origTokens)

        var removedIndices = Set<Int>()
        var insertedByOffset: [Int: [String]] = [:]
        for change in diff {
            switch change {
            case .remove(let offset, _, _):
                removedIndices.insert(offset)
            case .insert(let offset, let element, _):
                insertedByOffset[offset, default: []].append(element)
            }
        }

        // Emit all consecutive insertions at the current revised index before each original token.
        var segments: [TextBarDiffSegment] = []
        var nextID = 0
        var revIdx = 0

        func flushInsertions() {
            while let batch = insertedByOffset[revIdx], !batch.isEmpty {
                for ins in batch {
                    segments.append(TextBarDiffSegment(id: nextID, kind: .added, text: ins))
                    nextID += 1
                    revIdx += 1
                }
            }
        }

        for (origIdx, token) in origTokens.enumerated() {
            if removedIndices.contains(origIdx) {
                segments.append(TextBarDiffSegment(id: nextID, kind: .removed, text: token))
                nextID += 1
            } else {
                flushInsertions()
                segments.append(TextBarDiffSegment(id: nextID, kind: .unchanged, text: token))
                nextID += 1
                revIdx += 1
            }
        }
        flushInsertions()
        return segments
    }

    public static let maxJSOutputChars = 65_536

    /// Injects cooperative timeout/step guards into loop and function bodies so runaway scripts
    /// throw `__SC_TIMEOUT__` and actually terminate instead of leaking a worker thread.
    private static func instrumentJSScript(_ script: String) -> String {
        let patterns = [
            #"(\b(?:while|for)\s*\([^)]*\)\s*\{)"#,
            #"(\bdo\s*\{)"#,
            #"(\bfunction\b[^{]*\{)"#
        ]
        var instrumented = script
        for pattern in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern) {
                let range = NSRange(instrumented.startIndex..., in: instrumented)
                instrumented = regex.stringByReplacingMatches(
                    in: instrumented,
                    range: range,
                    withTemplate: "$1 __sc_tick();"
                )
            }
        }
        return instrumented
    }

    /// Runs user-authored `function run(selected_text) { ... }` inside a fresh, isolated `JSContext`
    /// on a dedicated non-cooperative thread with active deadline + step termination and bounded output size.
    /// No Objective-C bridges, no filesystem, no network, no shell APIs are exposed.
    public static func evaluateSandboxedJS(
        script: String,
        selectedText: String,
        timeoutSeconds: TimeInterval = 2.0
    ) -> Result<String, TextBarTransformError> {
        let trimmed = script.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= TextBarSanitizer.maxPayloadLength else {
            return .failure(.invalidScript)
        }

        let effectiveTimeout = max(0.2, min(timeoutSeconds, 5.0))
        let deadline = ProcessInfo.processInfo.systemUptime + effectiveTimeout
        let guardedScript = instrumentJSScript(trimmed)

        final class Box: @unchecked Sendable {
            var result: Result<String, TextBarTransformError> = .failure(.timedOut)
        }
        let box = Box()
        let semaphore = DispatchSemaphore(value: 0)
        let worker = Thread {
            defer { semaphore.signal() }
            guard let context = JSContext() else {
                box.result = .failure(.invalidScript)
                return
            }

            let stepLimit = 250_000
            var steps = 0
            let expiredBlock: @convention(block) () -> Bool = {
                steps += 1
                return steps > stepLimit || ProcessInfo.processInfo.systemUptime >= deadline
            }
            context.setObject(expiredBlock, forKeyedSubscript: "__sc_expired" as NSString)
            context.evaluateScript("function __sc_tick() { if (__sc_expired()) { throw new Error('__SC_TIMEOUT__'); } }")

            var capturedException: String?
            context.exceptionHandler = { _, exc in
                capturedException = exc?.toString()
            }

            context.evaluateScript(guardedScript)
            if let err = capturedException {
                if err.contains("__SC_TIMEOUT__") {
                    box.result = .failure(.timedOut)
                } else {
                    box.result = .failure(.scriptError(String(err.prefix(512))))
                }
                return
            }

            guard let runFn = context.objectForKeyedSubscript("run"), !runFn.isUndefined else {
                box.result = .failure(.missingRunFunction)
                return
            }

            let output = runFn.call(withArguments: [selectedText])
            if let err = capturedException {
                if err.contains("__SC_TIMEOUT__") {
                    box.result = .failure(.timedOut)
                } else {
                    box.result = .failure(.scriptError(String(err.prefix(512))))
                }
                return
            }
            guard let value = output, !value.isUndefined, !value.isNull else {
                box.result = .success("")
                return
            }
            let text = value.toString() ?? ""
            if text.count > maxJSOutputChars {
                box.result = .success(String(text.prefix(maxJSOutputChars)))
            } else {
                box.result = .success(text)
            }
        }
        worker.qualityOfService = .userInitiated
        worker.start()

        let waitResult = semaphore.wait(timeout: .now() + effectiveTimeout + 0.15)
        if waitResult == .timedOut {
            return .failure(.timedOut)
        }
        return box.result
    }

    private static func tokenizeWordsAndSpaces(_ text: String) -> [String] {
        var tokens: [String] = []
        var current = ""
        var inSpace: Bool?
        for ch in text {
            let isSpace = ch.isWhitespace
            if let prev = inSpace, prev != isSpace {
                tokens.append(current)
                current = String(ch)
            } else {
                current.append(ch)
            }
            inSpace = isSpace
        }
        if !current.isEmpty { tokens.append(current) }
        return tokens
    }
}

public enum TextBarTransformError: Error, Equatable, Sendable, LocalizedError {
    case invalidScript
    case missingRunFunction
    case timedOut
    case scriptError(String)

    public var errorDescription: String? {
        switch self {
        case .invalidScript: return "The script is empty or too large."
        case .missingRunFunction: return "Define function run(selected_text) to transform text."
        case .timedOut: return "The script took too long and was stopped."
        case .scriptError(let msg): return msg
        }
    }
}
