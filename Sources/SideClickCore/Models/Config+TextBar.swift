import Foundation

public enum TextBarTriggerMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case auto
    case shortcutOnly
    case disabled

    public var id: String { rawValue }

    public func localizedTitle(language: AppLanguage = AppLanguage.current) -> String {
        switch self {
        case .auto: return TextBarStrings.text(.triggerAuto, language: language)
        case .shortcutOnly: return TextBarStrings.text(.triggerShortcutOnly, language: language)
        case .disabled: return TextBarStrings.text(.triggerDisabled, language: language)
        }
    }
}

public enum TextBarPlacement: String, Codable, CaseIterable, Identifiable, Sendable {
    case auto
    case above
    case below

    public var id: String { rawValue }

    public func localizedTitle(language: AppLanguage = AppLanguage.current) -> String {
        switch self {
        case .auto: return TextBarStrings.text(.placementAuto, language: language)
        case .above: return TextBarStrings.text(.placementAbove, language: language)
        case .below: return TextBarStrings.text(.placementBelow, language: language)
        }
    }
}

public enum TextBarTheme: String, Codable, CaseIterable, Identifiable, Sendable {
    case sideClickStudio
    case liquidGlass
    case actionClip
    case iosEditMenu
    case nativeMenu

    public var id: String { rawValue }

    public func localizedTitle(language: AppLanguage = AppLanguage.current) -> String {
        switch self {
        case .sideClickStudio: return TextBarStrings.text(.themeStudio, language: language)
        case .liquidGlass: return TextBarStrings.text(.themeLiquidGlass, language: language)
        case .actionClip: return TextBarStrings.text(.themeActionClip, language: language)
        case .iosEditMenu: return TextBarStrings.text(.themeIOSEditMenu, language: language)
        case .nativeMenu: return TextBarStrings.text(.themeNativeMenu, language: language)
        }
    }
}

public enum TextBarDisplayStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case iconWithLabel
    case iconOnly
    case labelOnly

    public var id: String { rawValue }

    public func localizedTitle(language: AppLanguage = AppLanguage.current) -> String {
        switch self {
        case .iconWithLabel: return TextBarStrings.text(.styleIconAndLabel, language: language)
        case .iconOnly: return TextBarStrings.text(.styleIconOnly, language: language)
        case .labelOnly: return TextBarStrings.text(.styleLabelOnly, language: language)
        }
    }
}

public enum TextBarFontSize: String, Codable, CaseIterable, Identifiable, Sendable {
    case xs
    case s
    case m
    case l

    public var id: String { rawValue }

    public var pointSize: CGFloat {
        switch self {
        case .xs: return 10.0
        case .s: return 11.5
        case .m: return 13.5
        case .l: return 16.0
        }
    }

    public var shortLabel: String {
        rawValue.uppercased()
    }
}

public enum TextBarDividerStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case gap
    case line

    public var id: String { rawValue }

    public func localizedTitle(language: AppLanguage = AppLanguage.current) -> String {
        switch self {
        case .gap: return TextBarStrings.text(.dividerGap, language: language)
        case .line: return TextBarStrings.text(.dividerLine, language: language)
        }
    }
}

public enum TextBarOrderEntry: Codable, Hashable, Identifiable, Sendable {
    case action(id: String)
    case group(id: UUID)
    case divider(id: UUID, style: TextBarDividerStyle)

    public var id: String {
        switch self {
        case .action(let actionID): return "action:\(actionID)"
        case .group(let groupID): return "group:\(groupID.uuidString)"
        case .divider(let divID, _): return "divider:\(divID.uuidString)"
        }
    }
}

public struct TextBarGroup: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var icon: String
    public var memberActionIDs: [String]
    public var displayStyle: TextBarDisplayStyle

    public init(
        id: UUID = UUID(),
        name: String,
        icon: String = "folder",
        memberActionIDs: [String] = [],
        displayStyle: TextBarDisplayStyle = .iconWithLabel
    ) {
        self.id = id
        self.name = name
        self.icon = icon
        self.memberActionIDs = memberActionIDs
        self.displayStyle = displayStyle
    }

    public func localizedName(language: AppLanguage = AppLanguage.current) -> String {
        TextBarStrings.localizedGroupName(for: self, language: language)
    }
}

/// Option 1 safe custom action types — strictly ZERO shell / `/bin/sh` execution.
public enum TextBarCustomActionKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case aiPrompt
    case openURL
    case javaScript
    case pressShortcut
    case appleShortcut

    public var id: String { rawValue }

    public func localizedTitle(language: AppLanguage = AppLanguage.current) -> String {
        switch self {
        case .aiPrompt: return TextBarStrings.text(.customKindAIPrompt, language: language)
        case .openURL: return TextBarStrings.text(.customKindOpenURL, language: language)
        case .javaScript: return TextBarStrings.text(.customKindJavaScript, language: language)
        case .pressShortcut: return TextBarStrings.text(.customKindPressShortcut, language: language)
        case .appleShortcut: return TextBarStrings.text(.customKindAppleShortcut, language: language)
        }
    }

    public var iconName: String {
        switch self {
        case .aiPrompt: return "sparkles"
        case .openURL: return "link"
        case .javaScript: return "curlybraces"
        case .pressShortcut: return "command"
        case .appleShortcut: return "square.stack.3d.up"
        }
    }
}

public struct TextBarCustomAction: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var icon: String
    public var kind: TextBarCustomActionKind
    /// Prompt template (`{{selected_text}}`), URL template (`{{url_encoded__selected_text}}`),
    /// sandboxed JS source (`function run(selected_text)`), or Apple Shortcut name.
    public var payload: String
    public var askEachTime: Bool
    public var showAsCorrections: Bool
    public var providerID: String?
    public var shortcutCombo: KeyCombo?
    public var displayStyle: TextBarDisplayStyle?

    public init(
        id: String = "custom.\(UUID().uuidString.prefix(8).lowercased())",
        name: String,
        icon: String = "wand.and.stars",
        kind: TextBarCustomActionKind,
        payload: String = "",
        askEachTime: Bool = false,
        showAsCorrections: Bool = false,
        providerID: String? = nil,
        shortcutCombo: KeyCombo? = nil,
        displayStyle: TextBarDisplayStyle? = nil
    ) {
        self.id = id
        self.name = name
        self.icon = icon
        self.kind = kind
        self.payload = payload
        self.askEachTime = askEachTime
        self.showAsCorrections = showAsCorrections
        self.providerID = providerID
        self.shortcutCombo = shortcutCombo
        self.displayStyle = displayStyle
    }
}

public enum TextBarAIProviderKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case appleIntelligence
    case ollamaLocal
    case openAI
    case claude
    case gemini
    case perplexity
    case openRouter
    case deepSeek
    case groq
    case miniMax
    case ollamaCloud
    case customOpenAI

    public var id: String { rawValue }

    public var isLocal: Bool {
        switch self {
        case .appleIntelligence, .ollamaLocal: return true
        default: return false
        }
    }

    public var requiresAPIKey: Bool {
        !isLocal
    }

    public var defaultBaseURL: String {
        switch self {
        case .appleIntelligence: return ""
        case .ollamaLocal: return "http://127.0.0.1:11434"
        case .openAI: return "https://api.openai.com/v1"
        case .claude: return "https://api.anthropic.com/v1"
        case .gemini: return "https://generativelanguage.googleapis.com/v1beta/openai"
        case .perplexity: return "https://api.perplexity.ai"
        case .openRouter: return "https://openrouter.ai/api/v1"
        case .deepSeek: return "https://api.deepseek.com/v1"
        case .groq: return "https://api.groq.com/openai/v1"
        case .miniMax: return "https://api.minimax.chat/v1"
        case .ollamaCloud: return "https://ollama.com/v1"
        case .customOpenAI: return ""
        }
    }

    public var defaultModel: String {
        switch self {
        case .appleIntelligence: return "on-device"
        case .ollamaLocal: return "llama3.2"
        case .openAI: return "gpt-4o-mini"
        case .claude: return "claude-3-5-haiku-latest"
        case .gemini: return "gemini-2.0-flash"
        case .perplexity: return "sonar"
        case .openRouter: return "openai/gpt-4o-mini"
        case .deepSeek: return "deepseek-chat"
        case .groq: return "llama-3.3-70b-versatile"
        case .miniMax: return "abab6.5s-chat"
        case .ollamaCloud: return "llama3.2"
        case .customOpenAI: return ""
        }
    }

    public func localizedTitle(language: AppLanguage = AppLanguage.current) -> String {
        switch self {
        case .appleIntelligence: return "Apple Intelligence"
        case .ollamaLocal: return "Ollama (Local)"
        case .openAI: return "OpenAI"
        case .claude: return "Claude"
        case .gemini: return "Gemini"
        case .perplexity: return "Perplexity"
        case .openRouter: return "OpenRouter"
        case .deepSeek: return "DeepSeek"
        case .groq: return "Groq"
        case .miniMax: return "MiniMax"
        case .ollamaCloud: return "Ollama Cloud"
        case .customOpenAI: return TextBarStrings.text(.aiCustomProvider, language: language)
        }
    }
}

/// Non-secret AI provider configuration persisted in `config.json`.
/// API keys are stored strictly in macOS Keychain via `TextBarKeychainStore` (never here!).
public struct TextBarAIProviderConfig: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var kind: TextBarAIProviderKind
    public var model: String
    public var customBaseURL: String
    public var isEnabled: Bool

    public init(
        id: String = UUID().uuidString.lowercased(),
        kind: TextBarAIProviderKind,
        model: String? = nil,
        customBaseURL: String = "",
        isEnabled: Bool = true
    ) {
        self.id = id
        self.kind = kind
        self.model = model ?? kind.defaultModel
        self.customBaseURL = customBaseURL.isEmpty ? kind.defaultBaseURL : customBaseURL
        self.isEnabled = isEnabled
    }
}

public struct TextBarSnippet: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    public var body: String
    public var folder: String

    public init(id: UUID = UUID(), title: String, body: String, folder: String = "") {
        self.id = id
        self.title = title
        self.body = body
        self.folder = folder
    }
}

public enum TextBarSearchEngine: String, Codable, CaseIterable, Identifiable, Sendable {
    case google
    case perplexity
    case duckDuckGo
    case bing
    case brave
    case kagi
    case wikipedia
    case youtube

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .google: return "Google"
        case .perplexity: return "Perplexity"
        case .duckDuckGo: return "DuckDuckGo"
        case .bing: return "Bing"
        case .brave: return "Brave Search"
        case .kagi: return "Kagi"
        case .wikipedia: return "Wikipedia"
        case .youtube: return "YouTube"
        }
    }

    public var baseURLString: String {
        switch self {
        case .google: return "https://www.google.com/search"
        case .perplexity: return "https://www.perplexity.ai/search"
        case .duckDuckGo: return "https://duckduckgo.com/"
        case .bing: return "https://www.bing.com/search"
        case .brave: return "https://search.brave.com/search"
        case .kagi: return "https://kagi.com/search"
        case .wikipedia: return "https://en.wikipedia.org/w/index.php"
        case .youtube: return "https://www.youtube.com/results"
        }
    }

    public var queryParameterName: String {
        switch self {
        case .wikipedia: return "search"
        case .youtube: return "search_query"
        default: return "q"
        }
    }
}

public enum TextBarNoteApp: String, Codable, CaseIterable, Identifiable, Sendable {
    case appleNotes
    case obsidian
    case bear
    case upNote

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .appleNotes: return "Apple Notes"
        case .obsidian: return "Obsidian"
        case .bear: return "Bear"
        case .upNote: return "UpNote"
        }
    }
}

public struct TextBarConfig: Codable, Hashable, Sendable {
    public static let minWidgetLength = 3
    public static let maxWidgetLength = 15
    public static let defaultWidgetLength = 6

    public var isEnabled: Bool
    public var allowOnlineActions: Bool
    public var mouseSelectionMode: TextBarTriggerMode
    public var keyboardSelectionMode: TextBarTriggerMode
    public var instantAppearance: Bool
    public var placement: TextBarPlacement
    public var offsetX: Double
    public var offsetY: Double
    public var widgetLength: Int
    public var theme: TextBarTheme
    public var glassTransparencyLevel: Int
    public var fontSize: TextBarFontSize
    public var globalIconOnly: Bool
    public var openDropdownsOnHover: Bool

    // Auto Suggestions (exact 7 items)
    public var autoSuggestEnabled: Bool
    public var dividerAfterSuggestion: Bool
    public var showOriginalInConversion: Bool
    public var suggestColorPreview: Bool
    public var suggestSpelling: Bool
    public var suggestUnits: Bool
    public var suggestCurrency: Bool
    public var suggestConvertTime: Bool
    public var showWordCount: Bool
    public var showCharacterCount: Bool

    // Ordering, Groups, Customization
    public var order: [TextBarOrderEntry]
    public var disabledActionIDs: Set<String>
    public var groups: [TextBarGroup]
    public var actionDisplayStyles: [String: TextBarDisplayStyle]
    public var actionCustomLabels: [String: String]
    public var actionCustomIcons: [String: String]
    public var customActions: [TextBarCustomAction]

    // AI & Integrations (non-secret metadata only; keys live in macOS Keychain)
    public var aiProviders: [TextBarAIProviderConfig]
    public var defaultAIProviderID: String?
    public var preferredTranslateLanguage: String
    public var preferredSearchEngine: TextBarSearchEngine
    public var preferredNoteApp: TextBarNoteApp
    public var snippets: [TextBarSnippet]

    // Shortcuts (Carbon RegisterEventHotKey — zero keyDown tap)
    public var showWidgetHotkey: KeyCombo?
    public var searchActionsHotkey: KeyCombo?
    public var reopenLastResultHotkey: KeyCombo?
    public var individualActionHotkeys: [String: KeyCombo]

    // Result Popup
    public var resultEditable: Bool
    public var resultCloseOnOutsideClick: Bool
    public var resultCopyReplaceShortcuts: Bool
    public var excludedBundleIDs: [String]

    public static let defaultGroupFormatID = UUID(uuidString: "11111111-2222-3333-4444-000000000001")!
    public static let defaultGroupAIID = UUID(uuidString: "11111111-2222-3333-4444-000000000002")!
    public static let defaultGroupLanguageID = UUID(uuidString: "11111111-2222-3333-4444-000000000003")!
    public static let defaultGroupSaveID = UUID(uuidString: "11111111-2222-3333-4444-000000000004")!
    public static let defaultGroupToolsID = UUID(uuidString: "11111111-2222-3333-4444-000000000005")!
    public static let defaultDividerRootID = UUID(uuidString: "11111111-2222-3333-4444-000000000099")!

    public static var defaultSearchHotkey: KeyCombo {
        KeyCombo(keyCode: 40, modifiers: [.control, .option]) // ⌃⌥K
    }

    public static var defaultGroups: [TextBarGroup] {
        [
            TextBarGroup(
                id: defaultGroupFormatID,
                name: "Format",
                icon: "textformat",
                memberActionIDs: [
                    "format.bold", "format.italic", "format.underline", "format.strikethrough",
                    "format.clear", "format.uppercase", "format.lowercase", "format.titleCase",
                    "format.sentenceCase", "format.trimLines"
                ]
            ),
            TextBarGroup(
                id: defaultGroupAIID,
                name: "AI",
                icon: "sparkles",
                memberActionIDs: [
                    "ai.ask", "ai.fixGrammar", "ai.summarize", "ai.writeFormally"
                ]
            ),
            TextBarGroup(
                id: defaultGroupLanguageID,
                name: "Language",
                icon: "globe",
                memberActionIDs: [
                    "language.translate", "language.dictionary", "language.say"
                ]
            ),
            TextBarGroup(
                id: defaultGroupSaveID,
                name: "Save",
                icon: "square.and.arrow.down",
                memberActionIDs: [
                    "save.createNote", "save.addToNote", "save.addToSnippets",
                    "save.sequencePaste", "save.airDrop"
                ]
            ),
            TextBarGroup(
                id: defaultGroupToolsID,
                name: "Tools",
                icon: "wrench.and.screwdriver",
                memberActionIDs: [
                    "tools.screenshotOCR", "tools.currency", "tools.units", "tools.convertTime",
                    "tools.colorPreview", "tools.maps", "tools.calendar", "tools.addContact",
                    "tools.openLink", "tools.copyWithSource"
                ]
            )
        ]
    }

    public static var defaultOrder: [TextBarOrderEntry] {
        [
            .action(id: "root.copy"),
            .action(id: "root.cut"),
            .divider(id: defaultDividerRootID, style: .line),
            .action(id: "root.webSearch"),
            .action(id: "root.openLink"),
            .group(id: defaultGroupFormatID),
            .group(id: defaultGroupAIID),
            .group(id: defaultGroupLanguageID),
            .group(id: defaultGroupSaveID),
            .group(id: defaultGroupToolsID),
            .action(id: "root.paste"),
            .action(id: "root.pasteEnter"),
            .action(id: "root.pastePlain")
        ]
    }

    public static var defaultAIProviders: [TextBarAIProviderConfig] {
        [
            TextBarAIProviderConfig(id: "local.ollama", kind: .ollamaLocal, isEnabled: true),
            TextBarAIProviderConfig(id: "local.apple", kind: .appleIntelligence, isEnabled: false)
        ]
    }

    public init(
        isEnabled: Bool = false,
        allowOnlineActions: Bool = false,
        mouseSelectionMode: TextBarTriggerMode = .auto,
        keyboardSelectionMode: TextBarTriggerMode = .shortcutOnly,
        instantAppearance: Bool = false,
        placement: TextBarPlacement = .auto,
        offsetX: Double = 0,
        offsetY: Double = 0,
        widgetLength: Int = TextBarConfig.defaultWidgetLength,
        theme: TextBarTheme = .sideClickStudio,
        glassTransparencyLevel: Int = 2,
        fontSize: TextBarFontSize = .s,
        globalIconOnly: Bool = false,
        openDropdownsOnHover: Bool = true,
        autoSuggestEnabled: Bool = true,
        dividerAfterSuggestion: Bool = true,
        showOriginalInConversion: Bool = false,
        suggestColorPreview: Bool = true,
        suggestSpelling: Bool = true,
        suggestUnits: Bool = true,
        suggestCurrency: Bool = true,
        suggestConvertTime: Bool = true,
        showWordCount: Bool = true,
        showCharacterCount: Bool = true,
        order: [TextBarOrderEntry] = TextBarConfig.defaultOrder,
        disabledActionIDs: Set<String> = [],
        groups: [TextBarGroup] = TextBarConfig.defaultGroups,
        actionDisplayStyles: [String: TextBarDisplayStyle] = [:],
        actionCustomLabels: [String: String] = [:],
        actionCustomIcons: [String: String] = [:],
        customActions: [TextBarCustomAction] = [],
        aiProviders: [TextBarAIProviderConfig] = TextBarConfig.defaultAIProviders,
        defaultAIProviderID: String? = "local.ollama",
        preferredTranslateLanguage: String = "en",
        preferredSearchEngine: TextBarSearchEngine = .google,
        preferredNoteApp: TextBarNoteApp = .appleNotes,
        snippets: [TextBarSnippet] = [],
        showWidgetHotkey: KeyCombo? = nil,
        searchActionsHotkey: KeyCombo? = TextBarConfig.defaultSearchHotkey,
        reopenLastResultHotkey: KeyCombo? = nil,
        individualActionHotkeys: [String: KeyCombo] = [:],
        resultEditable: Bool = true,
        resultCloseOnOutsideClick: Bool = true,
        resultCopyReplaceShortcuts: Bool = true,
        excludedBundleIDs: [String] = []
    ) {
        self.isEnabled = isEnabled
        self.allowOnlineActions = allowOnlineActions
        self.mouseSelectionMode = mouseSelectionMode
        self.keyboardSelectionMode = keyboardSelectionMode
        self.instantAppearance = instantAppearance
        self.placement = placement
        self.offsetX = offsetX
        self.offsetY = offsetY
        self.widgetLength = widgetLength
        self.theme = theme
        self.glassTransparencyLevel = glassTransparencyLevel
        self.fontSize = fontSize
        self.globalIconOnly = globalIconOnly
        self.openDropdownsOnHover = openDropdownsOnHover
        self.autoSuggestEnabled = autoSuggestEnabled
        self.dividerAfterSuggestion = dividerAfterSuggestion
        self.showOriginalInConversion = showOriginalInConversion
        self.suggestColorPreview = suggestColorPreview
        self.suggestSpelling = suggestSpelling
        self.suggestUnits = suggestUnits
        self.suggestCurrency = suggestCurrency
        self.suggestConvertTime = suggestConvertTime
        self.showWordCount = showWordCount
        self.showCharacterCount = showCharacterCount
        self.order = order
        self.disabledActionIDs = disabledActionIDs
        self.groups = groups
        self.actionDisplayStyles = actionDisplayStyles
        self.actionCustomLabels = actionCustomLabels
        self.actionCustomIcons = actionCustomIcons
        self.customActions = customActions
        self.aiProviders = aiProviders
        self.defaultAIProviderID = defaultAIProviderID
        self.preferredTranslateLanguage = preferredTranslateLanguage
        self.preferredSearchEngine = preferredSearchEngine
        self.preferredNoteApp = preferredNoteApp
        self.snippets = snippets
        self.showWidgetHotkey = showWidgetHotkey
        self.searchActionsHotkey = searchActionsHotkey
        self.reopenLastResultHotkey = reopenLastResultHotkey
        self.individualActionHotkeys = individualActionHotkeys
        self.resultEditable = resultEditable
        self.resultCloseOnOutsideClick = resultCloseOnOutsideClick
        self.resultCopyReplaceShortcuts = resultCopyReplaceShortcuts
        self.excludedBundleIDs = excludedBundleIDs
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.isEnabled = try c.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? false
        self.allowOnlineActions = try c.decodeIfPresent(Bool.self, forKey: .allowOnlineActions) ?? false
        // Lenient fallback strictly for scalar enums so unknown future enum raw values don't break decoding.
        self.mouseSelectionMode = (try? c.decodeIfPresent(TextBarTriggerMode.self, forKey: .mouseSelectionMode)) ?? .auto
        self.keyboardSelectionMode = (try? c.decodeIfPresent(TextBarTriggerMode.self, forKey: .keyboardSelectionMode)) ?? .shortcutOnly
        self.instantAppearance = try c.decodeIfPresent(Bool.self, forKey: .instantAppearance) ?? false
        self.placement = (try? c.decodeIfPresent(TextBarPlacement.self, forKey: .placement)) ?? .auto
        self.offsetX = try c.decodeIfPresent(Double.self, forKey: .offsetX) ?? 0
        self.offsetY = try c.decodeIfPresent(Double.self, forKey: .offsetY) ?? 0
        self.widgetLength = try c.decodeIfPresent(Int.self, forKey: .widgetLength) ?? Self.defaultWidgetLength
        self.theme = (try? c.decodeIfPresent(TextBarTheme.self, forKey: .theme)) ?? .sideClickStudio
        self.glassTransparencyLevel = try c.decodeIfPresent(Int.self, forKey: .glassTransparencyLevel) ?? 2
        self.fontSize = (try? c.decodeIfPresent(TextBarFontSize.self, forKey: .fontSize)) ?? .s
        self.globalIconOnly = try c.decodeIfPresent(Bool.self, forKey: .globalIconOnly) ?? false
        self.openDropdownsOnHover = try c.decodeIfPresent(Bool.self, forKey: .openDropdownsOnHover) ?? true
        self.autoSuggestEnabled = try c.decodeIfPresent(Bool.self, forKey: .autoSuggestEnabled) ?? true
        self.dividerAfterSuggestion = try c.decodeIfPresent(Bool.self, forKey: .dividerAfterSuggestion) ?? true
        self.showOriginalInConversion = try c.decodeIfPresent(Bool.self, forKey: .showOriginalInConversion) ?? false
        self.suggestColorPreview = try c.decodeIfPresent(Bool.self, forKey: .suggestColorPreview) ?? true
        self.suggestSpelling = try c.decodeIfPresent(Bool.self, forKey: .suggestSpelling) ?? true
        self.suggestUnits = try c.decodeIfPresent(Bool.self, forKey: .suggestUnits) ?? true
        self.suggestCurrency = try c.decodeIfPresent(Bool.self, forKey: .suggestCurrency) ?? true
        self.suggestConvertTime = try c.decodeIfPresent(Bool.self, forKey: .suggestConvertTime) ?? true
        self.showWordCount = try c.decodeIfPresent(Bool.self, forKey: .showWordCount) ?? true
        self.showCharacterCount = try c.decodeIfPresent(Bool.self, forKey: .showCharacterCount) ?? true
        // Throw on malformed collections/records so ConfigStore can preserve a corrupt-config backup.
        self.order = try c.decodeIfPresent([TextBarOrderEntry].self, forKey: .order) ?? Self.defaultOrder
        self.disabledActionIDs = try c.decodeIfPresent(Set<String>.self, forKey: .disabledActionIDs) ?? []
        self.groups = try c.decodeIfPresent([TextBarGroup].self, forKey: .groups) ?? Self.defaultGroups
        self.actionDisplayStyles = try c.decodeIfPresent([String: TextBarDisplayStyle].self, forKey: .actionDisplayStyles) ?? [:]
        self.actionCustomLabels = try c.decodeIfPresent([String: String].self, forKey: .actionCustomLabels) ?? [:]
        self.actionCustomIcons = try c.decodeIfPresent([String: String].self, forKey: .actionCustomIcons) ?? [:]
        self.customActions = try c.decodeIfPresent([TextBarCustomAction].self, forKey: .customActions) ?? []
        self.aiProviders = try c.decodeIfPresent([TextBarAIProviderConfig].self, forKey: .aiProviders) ?? Self.defaultAIProviders
        self.defaultAIProviderID = c.contains(.defaultAIProviderID)
            ? try c.decodeIfPresent(String.self, forKey: .defaultAIProviderID)
            : "local.ollama"
        self.preferredTranslateLanguage = try c.decodeIfPresent(String.self, forKey: .preferredTranslateLanguage) ?? "en"
        self.preferredSearchEngine = (try? c.decodeIfPresent(TextBarSearchEngine.self, forKey: .preferredSearchEngine)) ?? .google
        self.preferredNoteApp = (try? c.decodeIfPresent(TextBarNoteApp.self, forKey: .preferredNoteApp)) ?? .appleNotes
        self.snippets = try c.decodeIfPresent([TextBarSnippet].self, forKey: .snippets) ?? []
        self.showWidgetHotkey = try c.decodeIfPresent(KeyCombo.self, forKey: .showWidgetHotkey)
        self.searchActionsHotkey = c.contains(.searchActionsHotkey)
            ? try c.decodeIfPresent(KeyCombo.self, forKey: .searchActionsHotkey)
            : Self.defaultSearchHotkey
        self.reopenLastResultHotkey = try c.decodeIfPresent(KeyCombo.self, forKey: .reopenLastResultHotkey)
        self.individualActionHotkeys = try c.decodeIfPresent([String: KeyCombo].self, forKey: .individualActionHotkeys) ?? [:]
        self.resultEditable = try c.decodeIfPresent(Bool.self, forKey: .resultEditable) ?? true
        self.resultCloseOnOutsideClick = try c.decodeIfPresent(Bool.self, forKey: .resultCloseOnOutsideClick) ?? true
        self.resultCopyReplaceShortcuts = try c.decodeIfPresent(Bool.self, forKey: .resultCopyReplaceShortcuts) ?? true
        self.excludedBundleIDs = try c.decodeIfPresent([String].self, forKey: .excludedBundleIDs) ?? []
    }
}
