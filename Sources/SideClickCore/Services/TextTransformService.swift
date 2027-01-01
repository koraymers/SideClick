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

    public static func buildWebSearchURL(
        query: String,
        engine: TextBarSearchEngine = .google
    ) -> URL? {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, var comps = URLComponents(string: engine.baseURLString) else {
            return nil
        }
        comps.queryItems = [URLQueryItem(name: engine.queryParameterName, value: trimmed)]
        return comps.url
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

    private enum JSLexTokenKind {
        case none
        case operatorOrPunct
        case regexPrefixKeyword
        case value
    }

    private static let jsRegexPrefixKeywords: Set<String> = [
        "return", "typeof", "case", "throw", "in", "of",
        "delete", "void", "new", "yield", "await", "else", "do", "instanceof"
    ]

    private static let jsRegexPrefixOperators = "=(,[!&|:?;{}+-*%^~<>"

    private static func isJSIdentChar(_ c: Character) -> Bool {
        c.isLetter || c.isNumber || c == "_" || c == "$"
    }

    private static func canStartJSRegexLiteral(after token: JSLexTokenKind) -> Bool {
        switch token {
        case .none, .operatorOrPunct, .regexPrefixKeyword:
            return true
        case .value:
            return false
        }
    }

    /// Scans an expression-bodied arrow body starting at `start`, respecting strings, template literals,
    /// line/block comments, regex literals (including `|`, regex-prefix keywords, and postfix `++`/`--`),
    /// and balanced `()`, `[]`, `{}` delimiters.
    private static func scanExpressionArrowEnd(chars: [Character], from start: Int) -> Int {
        var i = start
        let n = chars.count
        var paren = 0
        var bracket = 0
        var brace = 0
        var lastToken: JSLexTokenKind = .none

        while i < n {
            let ec = chars[i]
            // Strings & template literals
            if ec == "\"" || ec == "'" || ec == "`" {
                let q = ec
                i += 1
                while i < n {
                    if chars[i] == "\\" && i + 1 < n {
                        i += 2
                    } else if chars[i] == q {
                        i += 1
                        break
                    } else {
                        i += 1
                    }
                }
                lastToken = .value
                continue
            }
            // Line comment
            if ec == "/" && i + 1 < n && chars[i + 1] == "/" {
                while i < n && chars[i] != "\n" {
                    i += 1
                }
                continue
            }
            // Block comment
            if ec == "/" && i + 1 < n && chars[i + 1] == "*" {
                i += 2
                while i + 1 < n && !(chars[i] == "*" && chars[i + 1] == "/") {
                    i += 1
                }
                if i + 1 < n { i += 2 }
                continue
            }
            // Regex literal
            if ec == "/" && canStartJSRegexLiteral(after: lastToken) {
                i += 1
                var inCharClass = false
                while i < n {
                    let rc = chars[i]
                    if rc == "\\" && i + 1 < n {
                        i += 2
                    } else if rc == "[" {
                        inCharClass = true
                        i += 1
                    } else if rc == "]" {
                        inCharClass = false
                        i += 1
                    } else if rc == "/" && !inCharClass {
                        i += 1
                        break
                    } else if rc == "\n" {
                        i += 1
                        break
                    } else {
                        i += 1
                    }
                }
                while i < n && chars[i].isLetter {
                    i += 1
                }
                lastToken = .value
                continue
            }
            if paren == 0 && bracket == 0 && brace == 0 && (ec == ";" || ec == "," || ec == ")" || ec == "]" || ec == "}" || ec == "\n") {
                break
            }
            // Identifiers & keywords
            let prevIsDot = (i > 0 && chars[i - 1] == ".")
            if !prevIsDot && isJSIdentChar(ec) && (i == 0 || !isJSIdentChar(chars[i - 1])) {
                var end = i
                while end < n && isJSIdentChar(chars[end]) { end += 1 }
                let word = String(chars[i..<end])
                lastToken = jsRegexPrefixKeywords.contains(word) ? .regexPrefixKeyword : .value
                i = end
                continue
            }
            // Increment / decrement operators (preserve postfix .value so `i++ / 2` stays division)
            if (ec == "+" && i + 1 < n && chars[i + 1] == "+") ||
                (ec == "-" && i + 1 < n && chars[i + 1] == "-") {
                i += 2
                lastToken = (lastToken == .value) ? .value : .operatorOrPunct
                continue
            }
            if ec == "(" { paren += 1; lastToken = .operatorOrPunct }
            else if ec == ")" { paren -= 1; lastToken = .value }
            else if ec == "[" { bracket += 1; lastToken = .operatorOrPunct }
            else if ec == "]" { bracket -= 1; lastToken = .value }
            else if ec == "{" { brace += 1; lastToken = .operatorOrPunct }
            else if ec == "}" { brace -= 1; lastToken = .value }
            else if !ec.isWhitespace {
                lastToken = jsRegexPrefixOperators.contains(ec) ? .operatorOrPunct : .value
            }
            i += 1
        }
        return i
    }

    /// Character-aware JS instrumentation that skips strings/comments/regex literals, handles nested parentheses
    /// in `while(...)`/`for(...)`, injects `__sc_tick();` into loop/do/function/arrow bodies (including nested
    /// functions & loops inside expression-bodied arrows), and returns `nil` for braceless `while`/`for` loops
    /// so no loop can bypass active termination.
    private static func instrumentJSScript(_ script: String, depth: Int = 0) -> String? {
        guard depth < 32 else { return nil }
        let chars = Array(script)
        var out = ""
        out.reserveCapacity(chars.count + 64)
        var i = 0
        let n = chars.count

        func skipWhitespace(from start: Int) -> Int {
            var k = start
            while k < n {
                if chars[k].isWhitespace {
                    out.append(chars[k])
                    k += 1
                } else if k + 1 < n && chars[k] == "/" && chars[k + 1] == "/" {
                    while k < n && chars[k] != "\n" {
                        out.append(chars[k])
                        k += 1
                    }
                } else if k + 1 < n && chars[k] == "/" && chars[k + 1] == "*" {
                    out.append(chars[k]); out.append(chars[k + 1]); k += 2
                    while k + 1 < n && !(chars[k] == "*" && chars[k + 1] == "/") {
                        out.append(chars[k]); k += 1
                    }
                    if k + 1 < n { out.append(chars[k]); out.append(chars[k + 1]); k += 2 }
                } else {
                    break
                }
            }
            return k
        }

        var braceDepth = 0
        var pendingDoBraceDepths: [Int] = []
        var expectDoWhile = false
        var lastToken: JSLexTokenKind = .none

        while i < n {
            let c = chars[i]
            // Strings & template literals
            if c == "\"" || c == "'" || c == "`" {
                let quote = c
                out.append(c); i += 1
                while i < n {
                    out.append(chars[i])
                    if chars[i] == "\\" && i + 1 < n {
                        i += 1
                        out.append(chars[i])
                    } else if chars[i] == quote {
                        i += 1
                        break
                    }
                    i += 1
                }
                lastToken = .value
                continue
            }
            // Line comments
            if c == "/" && i + 1 < n && chars[i + 1] == "/" {
                while i < n && chars[i] != "\n" {
                    out.append(chars[i]); i += 1
                }
                continue
            }
            // Block comments
            if c == "/" && i + 1 < n && chars[i + 1] == "*" {
                out.append(chars[i]); out.append(chars[i + 1]); i += 2
                while i + 1 < n && !(chars[i] == "*" && chars[i + 1] == "/") {
                    out.append(chars[i]); i += 1
                }
                if i + 1 < n { out.append(chars[i]); out.append(chars[i + 1]); i += 2 }
                continue
            }
            // JS regex literal `/.../`
            if c == "/" && canStartJSRegexLiteral(after: lastToken) {
                out.append(c); i += 1
                var inCharClass = false
                while i < n {
                    let rc = chars[i]
                    out.append(rc)
                    if rc == "\\" && i + 1 < n {
                        i += 1
                        out.append(chars[i])
                    } else if rc == "[" {
                        inCharClass = true
                    } else if rc == "]" {
                        inCharClass = false
                    } else if rc == "/" && !inCharClass {
                        i += 1
                        break
                    } else if rc == "\n" {
                        i += 1
                        break
                    }
                    i += 1
                }
                while i < n && chars[i].isLetter {
                    out.append(chars[i]); i += 1
                }
                lastToken = .value
                continue
            }
            // Arrow function `=> {` or expression-bodied `=> expr`
            if c == "=" && i + 1 < n && chars[i + 1] == ">" {
                out.append(c); out.append(chars[i + 1]); i += 2
                i = skipWhitespace(from: i)
                if i < n && chars[i] == "{" {
                    out.append("{ __sc_tick();")
                    braceDepth += 1
                    lastToken = .operatorOrPunct
                    i += 1
                } else if i < n {
                    let exprStart = i
                    let exprEnd = scanExpressionArrowEnd(chars: chars, from: exprStart)
                    let exprSlice = String(chars[exprStart..<exprEnd])
                    guard let instrumentedExpr = instrumentJSScript(exprSlice, depth: depth + 1) else {
                        return nil
                    }
                    out.append("(__sc_tick(), ")
                    out.append(instrumentedExpr)
                    out.append(")")
                    lastToken = .value
                    i = exprEnd
                }
                continue
            }
            // Increment / decrement operators (preserve postfix .value so `i++ / 2` stays division)
            if (c == "+" && i + 1 < n && chars[i + 1] == "+") ||
                (c == "-" && i + 1 < n && chars[i + 1] == "-") {
                out.append(c); out.append(chars[i + 1]); i += 2
                lastToken = (lastToken == .value) ? .value : .operatorOrPunct
                continue
            }
            // Keywords (ignore property names after `.`)
            let prevIsDot = (i > 0 && chars[i - 1] == ".")
            if !prevIsDot && isJSIdentChar(c) && (i == 0 || !isJSIdentChar(chars[i - 1])) {
                var end = i
                while end < n && isJSIdentChar(chars[end]) { end += 1 }
                let word = String(chars[i..<end])
                out.append(word)
                i = end

                if word == "while" || word == "for" {
                    let isDoWhileTail = (word == "while" && expectDoWhile)
                    if isDoWhileTail { expectDoWhile = false }
                    let afterKw = skipWhitespace(from: i)
                    guard afterKw < n && chars[afterKw] == "(" else {
                        return nil
                    }
                    // Consume balanced parentheses `(...)` (respecting strings/comments)
                    var depth = 0
                    var k = afterKw
                    while k < n {
                        let ch = chars[k]
                        if ch == "\"" || ch == "'" || ch == "`" {
                            let q = ch
                            out.append(ch); k += 1
                            while k < n {
                                out.append(chars[k])
                                if chars[k] == "\\" && k + 1 < n {
                                    k += 1; out.append(chars[k])
                                } else if chars[k] == q {
                                    k += 1; break
                                }
                                k += 1
                            }
                            continue
                        }
                        out.append(ch)
                        if ch == "(" { depth += 1 }
                        else if ch == ")" {
                            depth -= 1
                            k += 1
                            if depth == 0 { break }
                            continue
                        }
                        k += 1
                    }
                    guard depth == 0 else { return nil }
                    if isDoWhileTail {
                        lastToken = .value
                        i = k
                        continue
                    }
                    k = skipWhitespace(from: k)
                    // Require braced loop body `{ ... }` so braceless infinite loops cannot bypass __sc_tick().
                    guard k < n && chars[k] == "{" else {
                        return nil
                    }
                    out.append("{ __sc_tick();")
                    braceDepth += 1
                    lastToken = .operatorOrPunct
                    i = k + 1
                    continue
                } else if word == "do" {
                    let afterDo = skipWhitespace(from: i)
                    if afterDo < n && chars[afterDo] == "{" {
                        out.append("{ __sc_tick();")
                        pendingDoBraceDepths.append(braceDepth)
                        braceDepth += 1
                        lastToken = .operatorOrPunct
                        i = afterDo + 1
                    } else {
                        return nil
                    }
                    continue
                } else if word == "function" {
                    var k = i
                    while k < n && chars[k] != "{" && chars[k] != ";" {
                        out.append(chars[k]); k += 1
                    }
                    if k < n && chars[k] == "{" {
                        out.append("{ __sc_tick();")
                        braceDepth += 1
                        lastToken = .operatorOrPunct
                        i = k + 1
                    } else {
                        lastToken = .value
                        i = k
                    }
                    continue
                }
                lastToken = jsRegexPrefixKeywords.contains(word) ? .regexPrefixKeyword : .value
                continue
            }

            out.append(c)
            if c == "{" {
                braceDepth += 1
            } else if c == "}" {
                braceDepth = max(0, braceDepth - 1)
                if let lastDoDepth = pendingDoBraceDepths.last, lastDoDepth == braceDepth {
                    pendingDoBraceDepths.removeLast()
                    expectDoWhile = true
                }
            }
            if !c.isWhitespace {
                if c == ")" || c == "]" || c == "}" {
                    lastToken = .value
                } else if jsRegexPrefixOperators.contains(c) {
                    lastToken = .operatorOrPunct
                } else {
                    lastToken = .value
                }
            }
            i += 1
        }
        return out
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
        guard let guardedScript = instrumentJSScript(trimmed) else {
            return .failure(.invalidScript)
        }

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
