import AppKit
import Foundation

/// Pure local smart suggestion detectors (Color, Spelling, Units, Currency, Convert Time).
public enum TextSuggestionEngine: Sendable {
    /// Offline reference exchange rates relative to 1 USD (used when offline or before live refresh).
    public static let offlineRatesPerUSD: [String: Double] = [
        "USD": 1.0,
        "EUR": 0.92,
        "GBP": 0.79,
        "TRY": 35.2,
        "JPY": 154.0,
        "CHF": 0.89,
        "CAD": 1.42
    ]

    public static func detectLeadingSuggestion(
        in rawText: String,
        config: TextBarConfig,
        exchangeRates: [String: Double] = offlineRatesPerUSD
    ) -> TextBarSuggestionMatch? {
        guard config.autoSuggestEnabled else { return nil }
        let text = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text.count <= 120 else { return nil }

        if config.suggestColorPreview, let color = detectColor(text) {
            return color
        }
        if config.suggestCurrency, let currency = detectCurrency(text, showOriginal: config.showOriginalInConversion, rates: exchangeRates) {
            return currency
        }
        if config.suggestUnits, let unit = detectUnit(text, showOriginal: config.showOriginalInConversion) {
            return unit
        }
        if config.suggestConvertTime, let time = detectTime(text) {
            return time
        }
        if config.suggestSpelling, let spelling = detectSpelling(text) {
            return spelling
        }
        return nil
    }

    public static func detectColor(_ text: String) -> TextBarSuggestionMatch? {
        // #RGB or #RRGGBB or #RRGGBBAA
        let hexPattern = #"^#?([0-9A-Fa-f]{3}|[0-9A-Fa-f]{6}|[0-9A-Fa-f]{8})$"#
        if text.hasPrefix("#"), text.range(of: hexPattern, options: .regularExpression) != nil {
            let hex = String(text.dropFirst())
            let normalized: String
            if hex.count == 3 {
                normalized = "#" + hex.map { "\($0)\($0)" }.joined().uppercased()
            } else if hex.count == 8 {
                normalized = "#" + hex.uppercased()
            } else {
                normalized = "#" + hex.prefix(6).uppercased()
            }
            let rgb = hexToRGBString(normalized)
            return TextBarSuggestionMatch(
                kind: .colorPreview,
                actionID: TextBarSuggestionKind.colorPreview.actionID,
                displayText: normalized,
                replacementText: rgb,
                swatchHex: normalized
            )
        }
        // rgb(r, g, b)
        if text.lowercased().hasPrefix("rgb("), text.hasSuffix(")") {
            let inner = text.dropFirst(4).dropLast()
            let parts = inner.split(separator: ",").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
            if parts.count == 3, parts.allSatisfy({ (0...255).contains($0) }) {
                let hex = String(format: "#%02X%02X%02X", parts[0], parts[1], parts[2])
                return TextBarSuggestionMatch(
                    kind: .colorPreview,
                    actionID: TextBarSuggestionKind.colorPreview.actionID,
                    displayText: hex,
                    replacementText: hex,
                    swatchHex: hex
                )
            }
        }
        return nil
    }

    public static func detectCurrency(
        _ text: String,
        showOriginal: Bool = false,
        rates: [String: Double] = offlineRatesPerUSD
    ) -> TextBarSuggestionMatch? {
        let pattern = #"^(\$|€|£|₺)?\s*([0-9]+(?:[.,][0-9]{1,2})?)\s*(USD|EUR|GBP|TRY|JPY|CHF|CAD|\$|€|£|₺)?$"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else {
            return nil
        }
        func group(_ idx: Int) -> String {
            let r = match.range(at: idx)
            guard r.location != NSNotFound, let range = Range(r, in: text) else { return "" }
            return String(text[range]).uppercased()
        }
        let prefix = group(1)
        let numRaw = group(2).replacingOccurrences(of: ",", with: ".")
        let suffix = group(3)
        let symbol = !prefix.isEmpty ? prefix : suffix
        guard !symbol.isEmpty, let amount = Double(numRaw), amount > 0 else { return nil }

        let code: String
        switch symbol {
        case "$", "USD": code = "USD"
        case "€", "EUR": code = "EUR"
        case "£", "GBP": code = "GBP"
        case "₺", "TRY": code = "TRY"
        case "JPY": code = "JPY"
        case "CHF": code = "CHF"
        case "CAD": code = "CAD"
        default: return nil
        }
        let targetCode = (code == "EUR") ? "USD" : "EUR"
        guard let srcRate = rates[code], let dstRate = rates[targetCode], srcRate > 0 else { return nil }
        let converted = (amount / srcRate) * dstRate
        let dstSymbol = (targetCode == "EUR") ? "€" : "$"
        let formatted = String(format: "%@%.2f", dstSymbol, converted)
        let label = showOriginal ? "\(text) → \(formatted)" : formatted
        return TextBarSuggestionMatch(
            kind: .currency,
            actionID: TextBarSuggestionKind.currency.actionID,
            displayText: label,
            replacementText: formatted
        )
    }

    public static func detectUnit(_ text: String, showOriginal: Bool = false) -> TextBarSuggestionMatch? {
        let pattern = #"^(-?[0-9]+(?:[.,][0-9]+)?)\s*(km|mi|m|ft|in|cm|kg|lb|lbs|g|oz|°?c|°?f|px|pt)$"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let rNum = Range(match.range(at: 1), in: text),
              let rUnit = Range(match.range(at: 2), in: text),
              let value = Double(text[rNum].replacingOccurrences(of: ",", with: ".")) else {
            return nil
        }
        let unit = text[rUnit].lowercased().replacingOccurrences(of: "°", with: "")
        let converted: String
        switch unit {
        case "km": converted = String(format: "%.2f mi", value * 0.621371)
        case "mi": converted = String(format: "%.2f km", value * 1.60934)
        case "m": converted = String(format: "%.2f ft", value * 3.28084)
        case "ft": converted = String(format: "%.2f m", value * 0.3048)
        case "cm": converted = String(format: "%.2f in", value * 0.393701)
        case "in": converted = String(format: "%.2f cm", value * 2.54)
        case "kg": converted = String(format: "%.2f lb", value * 2.20462)
        case "lb", "lbs": converted = String(format: "%.2f kg", value * 0.453592)
        case "g": converted = String(format: "%.2f oz", value * 0.035274)
        case "oz": converted = String(format: "%.2f g", value * 28.3495)
        case "c": converted = String(format: "%.1f °F", value * 9 / 5 + 32)
        case "f": converted = String(format: "%.1f °C", (value - 32) * 5 / 9)
        case "px": converted = String(format: "%.1f pt", value * 0.75)
        case "pt": converted = String(format: "%.1f px", value / 0.75)
        default: return nil
        }
        let label = showOriginal ? "\(text) → \(converted)" : converted
        return TextBarSuggestionMatch(
            kind: .units,
            actionID: TextBarSuggestionKind.units.actionID,
            displayText: label,
            replacementText: converted
        )
    }

    public static func detectTime(_ text: String) -> TextBarSuggestionMatch? {
        let pattern = #"^([01]?[0-9]|2[0-3]):([0-5][0-9])\s*(UTC|GMT|EST|EDT|PST|PDT|CET|CEST|TRT|JST)$"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let rH = Range(match.range(at: 1), in: text),
              let rM = Range(match.range(at: 2), in: text),
              let rZ = Range(match.range(at: 3), in: text),
              let hour = Int(text[rH]),
              let minute = Int(text[rM]) else {
            return nil
        }
        let zoneOffsets: [String: Int] = [
            "UTC": 0, "GMT": 0, "EST": -5 * 3600, "EDT": -4 * 3600,
            "PST": -8 * 3600, "PDT": -7 * 3600, "CET": 3600,
            "CEST": 2 * 3600, "TRT": 3 * 3600, "JST": 9 * 3600
        ]
        guard let offset = zoneOffsets[text[rZ].uppercased()],
              let srcTZ = TimeZone(secondsFromGMT: offset) else { return nil }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = srcTZ
        var comps = cal.dateComponents([.year, .month, .day], from: Date())
        comps.hour = hour
        comps.minute = minute
        guard let date = cal.date(from: comps) else { return nil }
        let out = DateFormatter()
        out.dateFormat = "HH:mm"
        out.timeZone = TimeZone.current
        let formatted = "\(out.string(from: date)) local"
        return TextBarSuggestionMatch(
            kind: .convertTime,
            actionID: TextBarSuggestionKind.convertTime.actionID,
            displayText: formatted,
            replacementText: out.string(from: date)
        )
    }

    public static func detectSpelling(_ text: String) -> TextBarSuggestionMatch? {
        let words = text.split(whereSeparator: { $0.isWhitespace })
        guard words.count <= 4 else { return nil }
        let checker = NSSpellChecker.shared
        let nsRange = NSRange(location: 0, length: (text as NSString).length)
        var detectedLanguage = ""
        let misspelled = checker.checkSpelling(
            of: text,
            startingAt: 0,
            language: nil,
            wrap: false,
            inSpellDocumentWithTag: 0,
            wordCount: nil
        )
        guard misspelled.location != NSNotFound, misspelled.location < nsRange.length else { return nil }
        if let preferred = checker.language(forWordRange: misspelled, in: text, orthography: nil) {
            detectedLanguage = preferred
        }
        let langArg = detectedLanguage.isEmpty ? nil : detectedLanguage
        if let guess = checker.guesses(forWordRange: misspelled, in: text, language: langArg, inSpellDocumentWithTag: 0)?.first {
            let replaced = (text as NSString).replacingCharacters(in: misspelled, with: guess)
            return TextBarSuggestionMatch(
                kind: .spelling,
                actionID: TextBarSuggestionKind.spelling.actionID,
                displayText: guess,
                replacementText: replaced
            )
        }
        return nil
    }

    private static func hexToRGBString(_ hex: String) -> String {
        let cleaned = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard let val = UInt32(cleaned, radix: 16) else { return hex }
        if cleaned.count == 8 {
            let r = (val >> 24) & 0xFF
            let g = (val >> 16) & 0xFF
            let b = (val >> 8) & 0xFF
            let a = Double(val & 0xFF) / 255.0
            return String(format: "rgba(%d, %d, %d, %.2f)", r, g, b, a)
        }
        guard cleaned.count == 6 else { return hex }
        let r = (val >> 16) & 0xFF
        let g = (val >> 8) & 0xFF
        let b = val & 0xFF
        return "rgb(\(r), \(g), \(b))"
    }
}
