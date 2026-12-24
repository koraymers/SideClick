import Foundation

/// Deterministic sanitizer enforcing bounds, uniqueness, safe URLs, and zero-secret rules on `TextBarConfig`.
public enum TextBarSanitizer: Sendable {
    public static let maxCustomActions = 64
    public static let maxGroups = 32
    public static let maxGroupMembers = 64
    public static let maxSnippets = 256
    public static let maxExcludedApps = 256
    public static let maxOrderEntries = 256
    public static let maxAIProviders = 32
    public static let maxIndividualHotkeys = 32
    public static let maxTitleLength = 128
    public static let maxPayloadLength = 8_192

    private static let builtInActionIDs: Set<String> = Set(TextBarBuiltInRegistry.allActions.map(\.id))

    public static func sanitize(_ config: TextBarConfig) -> TextBarConfig {
        var result = config

        result.offsetX = clampFinite(result.offsetX, to: -200...200, default: 0)
        result.offsetY = clampFinite(result.offsetY, to: -200...200, default: 0)
        result.widgetLength = min(max(result.widgetLength, TextBarConfig.minWidgetLength), TextBarConfig.maxWidgetLength)
        result.glassTransparencyLevel = min(max(result.glassTransparencyLevel, 0), 3)

        // Custom actions (safe kinds only, capped, no built-in ID collisions, valid URL templates)
        var seenCustomIDs = Set<String>()
        result.customActions = Array(result.customActions.prefix(maxCustomActions)).compactMap { action in
            var copy = action
            copy.id = String(copy.id.trimmingCharacters(in: .whitespacesAndNewlines).prefix(64))
            copy.name = String(copy.name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxTitleLength))
            copy.icon = sanitizeSymbolName(copy.icon, fallback: copy.kind.iconName)
            copy.payload = String(copy.payload.prefix(maxPayloadLength))
            copy.providerID = copy.providerID.map { String($0.trimmingCharacters(in: .whitespacesAndNewlines).prefix(64)) }
            if let combo = copy.shortcutCombo {
                copy.shortcutCombo = KeyCombo(keyCode: combo.keyCode, modifiers: combo.modifiers.intersection(.allSupported))
            }
            if copy.id.isEmpty || copy.name.isEmpty { return nil }
            // Disallow custom actions from shadowing/hijacking built-in actions
            guard !builtInActionIDs.contains(copy.id) else { return nil }
            if copy.kind == .openURL && !isSafeURLTemplate(copy.payload) {
                return nil
            }
            guard seenCustomIDs.insert(copy.id).inserted else { return nil }
            return copy
        }

        // Groups (at most 1 group owns any given actionID; member count capped)
        var ownedActionIDs = Set<String>()
        var seenGroupIDs = Set<UUID>()
        result.groups = Array(result.groups.prefix(maxGroups)).compactMap { group in
            guard seenGroupIDs.insert(group.id).inserted else { return nil }
            var copy = group
            copy.name = String(copy.name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxTitleLength))
            if copy.name.isEmpty { copy.name = "Group" }
            copy.icon = sanitizeSymbolName(copy.icon, fallback: "folder")
            var dedupedMembers: [String] = []
            for rawMember in copy.memberActionIDs.prefix(maxGroupMembers) {
                let member = String(rawMember.trimmingCharacters(in: .whitespacesAndNewlines).prefix(64))
                if !member.isEmpty && ownedActionIDs.insert(member).inserted {
                    dedupedMembers.append(member)
                }
            }
            copy.memberActionIDs = dedupedMembers
            return copy
        }

        // Order entries (no duplicate action/group refs, no orphaned groups)
        var seenEntries = Set<String>()
        result.order = Array(result.order.prefix(maxOrderEntries)).compactMap { entry in
            switch entry {
            case .action(let rawID):
                let id = String(rawID.trimmingCharacters(in: .whitespacesAndNewlines).prefix(64))
                guard !id.isEmpty, !ownedActionIDs.contains(id) else { return nil }
                return seenEntries.insert("action:\(id)").inserted ? .action(id: id) : nil
            case .group(let id):
                guard seenGroupIDs.contains(id) else { return nil }
                return seenEntries.insert("group:\(id.uuidString)").inserted ? entry : nil
            case .divider(let id, _):
                return seenEntries.insert("divider:\(id.uuidString)").inserted ? entry : nil
            }
        }
        if result.order.isEmpty {
            result.order = TextBarConfig.defaultOrder
        }

        result.disabledActionIDs = Set(
            result.disabledActionIDs.prefix(256).map { String($0.trimmingCharacters(in: .whitespacesAndNewlines).prefix(64)) }
                .filter { !$0.isEmpty }
        )

        // Snippets & excluded apps
        result.snippets = Array(result.snippets.prefix(maxSnippets)).compactMap { snippet in
            var copy = snippet
            copy.title = String(copy.title.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxTitleLength))
            copy.body = String(copy.body.prefix(maxPayloadLength))
            copy.folder = String(copy.folder.trimmingCharacters(in: .whitespacesAndNewlines).prefix(64))
            return copy.title.isEmpty && copy.body.isEmpty ? nil : copy
        }

        var seenBundles = Set<String>()
        result.excludedBundleIDs = Array(result.excludedBundleIDs.prefix(maxExcludedApps)).compactMap { raw in
            let trimmed = String(raw.trimmingCharacters(in: .whitespacesAndNewlines).prefix(256))
            guard !trimmed.isEmpty, seenBundles.insert(trimmed.lowercased()).inserted else { return nil }
            return trimmed
        }

        // Validate AI provider URLs (only HTTPS for cloud, localhost HTTP allowed for Ollama Local)
        var seenProviderIDs = Set<String>()
        result.aiProviders = Array(result.aiProviders.prefix(maxAIProviders)).compactMap { provider in
            var copy = provider
            copy.id = String(copy.id.trimmingCharacters(in: .whitespacesAndNewlines).prefix(64))
            guard !copy.id.isEmpty, seenProviderIDs.insert(copy.id).inserted else { return nil }
            copy.model = String(copy.model.trimmingCharacters(in: .whitespacesAndNewlines).prefix(128))
            copy.customBaseURL = String(copy.customBaseURL.trimmingCharacters(in: .whitespacesAndNewlines).prefix(512))
            if !copy.customBaseURL.isEmpty && !isAllowedAIProviderURL(copy.customBaseURL, kind: copy.kind) {
                copy.customBaseURL = copy.kind.defaultBaseURL
            }
            return copy
        }
        if let defaultID = result.defaultAIProviderID {
            let trimmed = String(defaultID.trimmingCharacters(in: .whitespacesAndNewlines).prefix(64))
            result.defaultAIProviderID = seenProviderIDs.contains(trimmed) ? trimmed : result.aiProviders.first?.id
        }

        // Strict BCP-47 language tag validation to avoid prompt injection via imported preferredTranslateLanguage
        let lang = result.preferredTranslateLanguage.trimmingCharacters(in: .whitespacesAndNewlines)
        if lang.range(of: #"^[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8}){0,2}$"#, options: .regularExpression) != nil {
            result.preferredTranslateLanguage = lang
        } else {
            result.preferredTranslateLanguage = "en"
        }

        // Labels & icons (sort before prefix/merge so truncation is deterministic and never traps)
        result.actionCustomLabels = Dictionary(
            result.actionCustomLabels.sorted(by: { $0.key < $1.key }).prefix(256).map {
                (String($0.key.prefix(64)), String($0.value.prefix(64)))
            },
            uniquingKeysWith: { first, _ in first }
        )
        result.actionCustomIcons = Dictionary(
            result.actionCustomIcons.sorted(by: { $0.key < $1.key }).prefix(256).compactMap { key, val in
                let cleanKey = String(key.prefix(64))
                let cleanIcon = sanitizeSymbolName(val, fallback: "")
                return cleanIcon.isEmpty ? nil : (cleanKey, cleanIcon)
            },
            uniquingKeysWith: { first, _ in first }
        )

        // Validate & normalize hotkeys (cap individual hotkeys to prevent Carbon IPC exhaustion)
        result.showWidgetHotkey = normalizedValidHotkey(result.showWidgetHotkey)
        result.searchActionsHotkey = normalizedValidHotkey(result.searchActionsHotkey)
        result.reopenLastResultHotkey = normalizedValidHotkey(result.reopenLastResultHotkey)
        var cleanHotkeys: [String: KeyCombo] = [:]
        for (rawID, combo) in result.individualActionHotkeys.sorted(by: { $0.key < $1.key }) {
            guard cleanHotkeys.count < maxIndividualHotkeys else { break }
            let id = String(rawID.trimmingCharacters(in: .whitespacesAndNewlines).prefix(64))
            if !id.isEmpty, let norm = normalizedValidHotkey(combo) {
                cleanHotkeys[id] = norm
            }
        }
        result.individualActionHotkeys = cleanHotkeys

        return result
    }

    public static func isSafeURLTemplate(_ template: String) -> Bool {
        let trimmed = template.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains("\0") else { return false }
        // Reject placeholders in the scheme or host/authority component
        if let schemeEnd = trimmed.range(of: "://") {
            let schemePart = trimmed[..<schemeEnd.lowerBound]
            if schemePart.contains("{{") || schemePart.contains("}}") { return false }
            let afterScheme = trimmed[schemeEnd.upperBound...]
            let authority = afterScheme.prefix { $0 != "/" && $0 != "?" && $0 != "#" }
            if authority.contains("{{") || authority.contains("}}") || authority.contains("@") {
                return false
            }
        } else {
            return false
        }
        let sample = trimmed
            .replacingOccurrences(of: "{{url_encoded__selected_text}}", with: "sample")
            .replacingOccurrences(of: "{{selected_text}}", with: "sample")
        guard let url = URL(string: sample), let scheme = url.scheme?.lowercased() else { return false }
        return (scheme == "https" || scheme == "http") && (url.host?.isEmpty == false)
    }

    private static func sanitizeSymbolName(_ raw: String, fallback: String) -> String {
        let trimmed = String(raw.trimmingCharacters(in: .whitespacesAndNewlines).prefix(64))
        guard !trimmed.isEmpty,
              trimmed.range(of: #"^[A-Za-z0-9._-]+$"#, options: .regularExpression) != nil else {
            return fallback
        }
        return trimmed
    }

    private static func normalizedValidHotkey(_ combo: KeyCombo?) -> KeyCombo? {
        guard let combo else { return nil }
        let normalized = KeyCombo(keyCode: combo.keyCode, modifiers: combo.modifiers.intersection(.allSupported))
        return GlobalHotkeyManager.isValidGlobalHotkey(normalized) ? normalized : nil
    }

    public static func isAllowedAIProviderURL(_ raw: String, kind: TextBarAIProviderKind) -> Bool {
        guard !raw.contains("\0"), let url = URL(string: raw), let scheme = url.scheme?.lowercased(), let host = url.host?.lowercased() else {
            return false
        }
        if kind == .ollamaLocal {
            return (scheme == "http" || scheme == "https") && (host == "127.0.0.1" || host == "localhost" || host == "::1")
        }
        guard scheme == "https", !host.isEmpty else { return false }
        if kind == .customOpenAI {
            return true
        }
        guard let vendorHost = URL(string: kind.defaultBaseURL)?.host?.lowercased() else {
            return false
        }
        return host == vendorHost
    }

    private static func clampFinite(_ value: Double, to range: ClosedRange<Double>, default fallback: Double) -> Double {
        guard value.isFinite else { return fallback }
        return min(max(value, range.lowerBound), range.upperBound)
    }
}
