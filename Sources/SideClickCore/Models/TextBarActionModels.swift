import CoreGraphics
import Foundation

public enum TextBarActionCategory: String, CaseIterable, Sendable {
    case root
    case format
    case ai
    case language
    case save
    case tools
    case custom
}

public struct TextBarActionDefinition: Identifiable, Hashable, Sendable {
    public let id: String
    public let defaultTitle: String
    public let iconName: String
    public let category: TextBarActionCategory
    public let requiresOnline: Bool
    public let isAI: Bool

    public init(
        id: String,
        defaultTitle: String,
        iconName: String,
        category: TextBarActionCategory,
        requiresOnline: Bool = false,
        isAI: Bool = false
    ) {
        self.id = id
        self.defaultTitle = defaultTitle
        self.iconName = iconName
        self.category = category
        self.requiresOnline = requiresOnline
        self.isAI = isAI
    }

    public func localizedTitle(language: AppLanguage = AppLanguage.current) -> String {
        if category == .custom {
            return defaultTitle
        }
        return TextBarStrings.localizedActionTitle(for: id, fallback: defaultTitle, language: language)
    }
}

/// Registry of SideClick Text Bar's built-in contextual actions.
public enum TextBarBuiltInRegistry: Sendable {
    public static let allActions: [TextBarActionDefinition] = [
        // Root (Top)
        .init(id: "root.copy", defaultTitle: "Copy", iconName: "doc.on.doc", category: .root),
        .init(id: "root.cut", defaultTitle: "Cut", iconName: "scissors", category: .root),
        .init(id: "root.webSearch", defaultTitle: "Web Search", iconName: "magnifyingglass", category: .root, requiresOnline: true),
        .init(id: "root.openLink", defaultTitle: "Open Link", iconName: "safari", category: .root),

        // Format (10)
        .init(id: "format.bold", defaultTitle: "Bold", iconName: "bold", category: .format),
        .init(id: "format.italic", defaultTitle: "Italic", iconName: "italic", category: .format),
        .init(id: "format.underline", defaultTitle: "Underline", iconName: "underline", category: .format),
        .init(id: "format.strikethrough", defaultTitle: "Strikethrough", iconName: "strikethrough", category: .format),
        .init(id: "format.clear", defaultTitle: "Clear Formatting", iconName: "textformat.alt", category: .format),
        .init(id: "format.uppercase", defaultTitle: "Uppercase", iconName: "textformat.size.larger", category: .format),
        .init(id: "format.lowercase", defaultTitle: "Lowercase", iconName: "textformat.size.smaller", category: .format),
        .init(id: "format.titleCase", defaultTitle: "Title Case", iconName: "textformat", category: .format),
        .init(id: "format.sentenceCase", defaultTitle: "Sentence Case", iconName: "text.alignleft", category: .format),
        .init(id: "format.trimLines", defaultTitle: "Clean Lines", iconName: "line.3.horizontal.decrease", category: .format),

        // AI (4)
        .init(id: "ai.ask", defaultTitle: "Ask AI", iconName: "sparkles", category: .ai, isAI: true),
        .init(id: "ai.fixGrammar", defaultTitle: "Fix Grammar", iconName: "checkmark.bubble", category: .ai, isAI: true),
        .init(id: "ai.summarize", defaultTitle: "Summarize", iconName: "text.redaction", category: .ai, isAI: true),
        .init(id: "ai.writeFormally", defaultTitle: "Write Formally", iconName: "pencil.and.outline", category: .ai, isAI: true),

        // Language (3)
        .init(id: "language.translate", defaultTitle: "Translate", iconName: "globe", category: .language, isAI: false),
        .init(id: "language.dictionary", defaultTitle: "Dictionary", iconName: "book", category: .language),
        .init(id: "language.say", defaultTitle: "Speak", iconName: "speaker.wave.2", category: .language),

        // Save (5)
        .init(id: "save.createNote", defaultTitle: "Create Note", iconName: "note.text.badge.plus", category: .save),
        .init(id: "save.addToNote", defaultTitle: "Add to Note", iconName: "note.text", category: .save),
        .init(id: "save.addToSnippets", defaultTitle: "Save Snippet", iconName: "bookmark", category: .save),
        .init(id: "save.sequencePaste", defaultTitle: "Queue Paste", iconName: "list.number", category: .save),
        .init(id: "save.airDrop", defaultTitle: "AirDrop", iconName: "airplayaudio", category: .save),

        // Tools (10)
        .init(id: "tools.screenshotOCR", defaultTitle: "Text from Screen", iconName: "text.viewfinder", category: .tools),
        .init(id: "tools.currency", defaultTitle: "Currency", iconName: "dollarsign.arrow.circlepath", category: .tools),
        .init(id: "tools.units", defaultTitle: "Units", iconName: "ruler", category: .tools),
        .init(id: "tools.convertTime", defaultTitle: "Convert Time", iconName: "clock", category: .tools),
        .init(id: "tools.colorPreview", defaultTitle: "Color Preview", iconName: "eyedropper", category: .tools),
        .init(id: "tools.maps", defaultTitle: "Maps", iconName: "map", category: .tools),
        .init(id: "tools.calendar", defaultTitle: "Calendar", iconName: "calendar.badge.plus", category: .tools),
        .init(id: "tools.addContact", defaultTitle: "Add Contact", iconName: "person.crop.circle.badge.plus", category: .tools),
        .init(id: "tools.openLink", defaultTitle: "Open Link", iconName: "link", category: .tools),
        .init(id: "tools.copyWithSource", defaultTitle: "Copy with Source", iconName: "quote.opening", category: .tools),

        // Root (Bottom)
        .init(id: "root.paste", defaultTitle: "Paste", iconName: "doc.on.clipboard", category: .root),
        .init(id: "root.pasteEnter", defaultTitle: "Paste + Return", iconName: "return", category: .root),
        .init(id: "root.pastePlain", defaultTitle: "Paste Plain", iconName: "doc.plaintext", category: .root)
    ]

    public static func definition(for id: String, customActions: [TextBarCustomAction] = []) -> TextBarActionDefinition? {
        if let builtIn = allActions.first(where: { $0.id == id }) {
            return builtIn
        }
        if let custom = customActions.first(where: { $0.id == id }) {
            return TextBarActionDefinition(
                id: custom.id,
                defaultTitle: custom.name,
                iconName: custom.icon,
                category: .custom,
                requiresOnline: custom.kind == .openURL,
                isAI: custom.kind == .aiPrompt
            )
        }
        return nil
    }
}

/// Exact 7 Auto Suggestions matching the reconciled UI Auditor spec.
public enum TextBarSuggestionKind: String, CaseIterable, Identifiable, Sendable {
    case colorPreview
    case spelling
    case units
    case currency
    case convertTime
    case wordCount
    case characterCount

    public var id: String { rawValue }

    public var actionID: String {
        switch self {
        case .colorPreview: return "tools.colorPreview"
        case .spelling: return "ai.fixGrammar"
        case .units: return "tools.units"
        case .currency: return "tools.currency"
        case .convertTime: return "tools.convertTime"
        case .wordCount: return "meta.wordCount"
        case .characterCount: return "meta.characterCount"
        }
    }

    public var iconName: String {
        switch self {
        case .colorPreview: return "eyedropper"
        case .spelling: return "checkmark.seal"
        case .units: return "ruler"
        case .currency: return "dollarsign.arrow.circlepath"
        case .convertTime: return "clock"
        case .wordCount: return "text.word.spacing"
        case .characterCount: return "character.cursor.ibeam"
        }
    }
}

public struct TextBarSuggestionMatch: Equatable, Sendable {
    public let kind: TextBarSuggestionKind
    public let actionID: String
    public let displayText: String
    public let replacementText: String?
    public let swatchHex: String?

    public init(
        kind: TextBarSuggestionKind,
        actionID: String,
        displayText: String,
        replacementText: String? = nil,
        swatchHex: String? = nil
    ) {
        self.kind = kind
        self.actionID = actionID
        self.displayText = displayText
        self.replacementText = replacementText
        self.swatchHex = swatchHex
    }
}

public struct TextBarSelectionContext: Equatable, Sendable {
    public let selectedText: String
    public let selectionRect: CGRect?
    public let mouseLocation: CGPoint
    public let sourceAppName: String?
    public let sourceBundleID: String?
    public let sourcePID: pid_t?
    public let sourceWindowID: CGWindowID?

    public init(
        selectedText: String,
        selectionRect: CGRect? = nil,
        mouseLocation: CGPoint = .zero,
        sourceAppName: String? = nil,
        sourceBundleID: String? = nil,
        sourcePID: pid_t? = nil,
        sourceWindowID: CGWindowID? = nil
    ) {
        self.selectedText = selectedText
        self.selectionRect = selectionRect
        self.mouseLocation = mouseLocation
        self.sourceAppName = sourceAppName
        self.sourceBundleID = sourceBundleID
        self.sourcePID = sourcePID
        self.sourceWindowID = sourceWindowID
    }
}

public enum TextBarDiffKind: String, Equatable, Sendable {
    case unchanged
    case removed
    case added
}

public struct TextBarDiffSegment: Identifiable, Equatable, Sendable {
    public let id: Int
    public let kind: TextBarDiffKind
    public let text: String

    public init(id: Int, kind: TextBarDiffKind, text: String) {
        self.id = id
        self.kind = kind
        self.text = text
    }
}

public enum TextBarPreviewSample: String, CaseIterable, Identifiable, Sendable {
    case noMatch
    case color
    case spelling
    case currency
    case units
    case time

    public var id: String { rawValue }

    public var sampleText: String {
        switch self {
        case .noMatch: return "Focus on calm, clear writing."
        case .color: return "#6D4AFF"
        case .spelling: return "recieve the udpate"
        case .currency: return "$49.99"
        case .units: return "12 km"
        case .time: return "14:30 UTC"
        }
    }

    public func localizedTitle(language: AppLanguage = AppLanguage.current) -> String {
        switch self {
        case .noMatch: return TextBarStrings.text(.sampleNoMatch, language: language)
        case .color: return TextBarStrings.text(.sampleColor, language: language)
        case .spelling: return TextBarStrings.text(.sampleSpelling, language: language)
        case .currency: return TextBarStrings.text(.sampleCurrency, language: language)
        case .units: return TextBarStrings.text(.sampleUnits, language: language)
        case .time: return TextBarStrings.text(.sampleTime, language: language)
        }
    }
}

public struct TextBarSequenceItem: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let text: String
    public var isPasted: Bool

    public init(id: UUID = UUID(), text: String, isPasted: Bool = false) {
        self.id = id
        self.text = text
        self.isPasted = isPasted
    }
}

public struct TextBarResultSession: Equatable, Sendable {
    public let title: String
    public let sourceBadge: String
    public let originalText: String
    public let baseOriginalText: String
    public var resultText: String
    public var isLoading: Bool
    public var errorMessage: String?
    public var showCorrections: Bool
    public var canReplaceInSource: Bool
    public var followUpDraft: String
    public let isAIAction: Bool
    public let sourceActionID: String
    public var needsOnlinePermission: Bool
    public let followUpInstruction: String?
    public let preferredProviderID: String?

    public var canRetry: Bool {
        guard !sourceActionID.isEmpty else { return false }
        if sourceActionID == "tools.screenshotOCR" { return true }
        if followUpInstruction != nil { return !originalText.isEmpty }
        return !baseOriginalText.isEmpty
    }

    public init(
        title: String,
        sourceBadge: String,
        originalText: String,
        resultText: String = "",
        isLoading: Bool = false,
        errorMessage: String? = nil,
        showCorrections: Bool = false,
        canReplaceInSource: Bool = true,
        followUpDraft: String = "",
        isAIAction: Bool = false,
        sourceActionID: String = "",
        needsOnlinePermission: Bool = false,
        baseOriginalText: String? = nil,
        followUpInstruction: String? = nil,
        preferredProviderID: String? = nil
    ) {
        self.title = title
        self.sourceBadge = sourceBadge
        self.originalText = originalText
        self.baseOriginalText = baseOriginalText ?? originalText
        self.resultText = resultText
        self.isLoading = isLoading
        self.errorMessage = errorMessage
        self.showCorrections = showCorrections
        self.canReplaceInSource = canReplaceInSource
        self.followUpDraft = followUpDraft
        self.isAIAction = isAIAction
        self.sourceActionID = sourceActionID
        self.needsOnlinePermission = needsOnlinePermission
        self.followUpInstruction = followUpInstruction
        self.preferredProviderID = preferredProviderID
    }
}
