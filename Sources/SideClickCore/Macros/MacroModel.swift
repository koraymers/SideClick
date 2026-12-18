import Carbon.HIToolbox
import Foundation

/// A single atomic action inside a multi-step macro (`US-6.1`, `US-6.2`).
public enum MacroStepKind: Codable, Equatable, Hashable, Sendable {
    public static let minWaitMilliseconds: Int = 100
    public static let maxWaitMilliseconds: Int = 2000
    public static let maxTypeTextLength: Int = 500
    public static let maxMacOSShortcutNameLength: Int = 120
    public static let maxBundleIdentifierLength: Int = 256
    public static let maxAppDisplayNameLength: Int = 120

    case sendShortcut(KeyCombo)
    case wait(milliseconds: Int)
    case openOrFocusApp(bundleIdentifier: String, displayName: String)
    case typeText(String)
    case builtInAction(SystemAction)
    /// Launches an Apple Shortcut strictly via the percent-encoded `shortcuts://` URL scheme — never via shell execution.
    case macOSShortcut(name: String)

    /// Returns `true` when this step performs text typing or a high-impact system action (Lock Screen / Force Quit).
    public var isDangerous: Bool {
        switch self {
        case .typeText:
            return true
        case .builtInAction(let action):
            return action == .lockScreen || action == .forceQuit
        case .sendShortcut, .wait, .openOrFocusApp, .macOSShortcut:
            return false
        }
    }

    /// Returns `true` when macOS Secure Input (password field) must be checked before executing this step.
    public var requiresSecureInputCheck: Bool {
        switch self {
        case .typeText, .sendShortcut:
            return true
        case .wait, .openOrFocusApp, .builtInAction, .macOSShortcut:
            return false
        }
    }

    /// Returns `false` when the step is missing required non-empty parameters after sanitization.
    public var isExecutable: Bool {
        switch self.sanitized() {
        case .sendShortcut, .wait, .builtInAction:
            return true
        case .openOrFocusApp(let bundleIdentifier, _):
            return !bundleIdentifier.isEmpty
        case .typeText(let text):
            return !text.isEmpty
        case .macOSShortcut(let name):
            return !name.isEmpty
        }
    }

    /// Clamps wait duration strictly to `100...2000` milliseconds.
    public static func clampWaitMilliseconds(_ milliseconds: Int) -> Int {
        min(max(milliseconds, minWaitMilliseconds), maxWaitMilliseconds)
    }

    /// Strips NUL bytes and truncates typed text to at most `500` characters.
    public static func sanitizeTypeText(_ text: String) -> String {
        let withoutNul = text.replacingOccurrences(of: "\0", with: "")
        if withoutNul.count <= maxTypeTextLength {
            return withoutNul
        }
        return String(withoutNul.prefix(maxTypeTextLength))
    }

    /// Removes control characters, trims surrounding whitespace, and truncates Apple Shortcut names to `120` characters.
    public static func sanitizeShortcutName(_ name: String) -> String {
        sanitizeSingleLine(name, maxLength: maxMacOSShortcutNameLength)
    }

    /// Sanitizes an application identifier to a single-line string capped at `256` characters.
    public static func sanitizeAppIdentifier(_ identifier: String) -> String {
        sanitizeSingleLine(identifier, maxLength: maxBundleIdentifierLength)
    }

    /// Sanitizes an application display name to a single-line string capped at `120` characters.
    public static func sanitizeDisplayName(_ name: String) -> String {
        sanitizeSingleLine(name, maxLength: maxAppDisplayNameLength)
    }

    private static func sanitizeSingleLine(_ raw: String, maxLength: Int) -> String {
        let filteredScalars = raw.unicodeScalars.filter { scalar in
            !CharacterSet.controlCharacters.contains(scalar)
        }
        let trimmed = String(String.UnicodeScalarView(filteredScalars))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.count <= maxLength {
            return trimmed
        }
        return String(trimmed.prefix(maxLength))
    }

    /// Returns a sanitized copy of this step enforcing all safety bounds.
    public func sanitized() -> MacroStepKind {
        switch self {
        case .sendShortcut(let combo):
            return .sendShortcut(combo)
        case .wait(let milliseconds):
            return .wait(milliseconds: Self.clampWaitMilliseconds(milliseconds))
        case .openOrFocusApp(let bundleIdentifier, let displayName):
            let cleanID = Self.sanitizeAppIdentifier(bundleIdentifier)
            let cleanName = Self.sanitizeDisplayName(displayName)
            return .openOrFocusApp(
                bundleIdentifier: cleanID,
                displayName: cleanName.isEmpty ? cleanID : cleanName
            )
        case .typeText(let text):
            return .typeText(Self.sanitizeTypeText(text))
        case .builtInAction(let action):
            return .builtInAction(action)
        case .macOSShortcut(let name):
            return .macOSShortcut(name: Self.sanitizeShortcutName(name))
        }
    }

    public var sfSymbolName: String {
        switch self {
        case .sendShortcut:
            return "keyboard"
        case .wait:
            return "clock"
        case .openOrFocusApp:
            return "app.badge"
        case .typeText:
            return "text.cursor"
        case .builtInAction(let action):
            return action.sfSymbolName
        case .macOSShortcut:
            return "wand.and.stars"
        }
    }

    public func localizedTypeTitle(language: AppLanguage = AppLanguage.current) -> String {
        switch self {
        case .sendShortcut:
            return MacrosStrings.text(.stepSendShortcut, language: language)
        case .wait:
            return MacrosStrings.text(.stepWait, language: language)
        case .openOrFocusApp:
            return MacrosStrings.text(.stepOpenOrFocusApp, language: language)
        case .typeText:
            return MacrosStrings.text(.stepTypeText, language: language)
        case .builtInAction:
            return MacrosStrings.text(.stepBuiltInAction, language: language)
        case .macOSShortcut:
            return MacrosStrings.text(.stepMacOSShortcut, language: language)
        }
    }

    public func localizedSummary(language: AppLanguage = AppLanguage.current) -> String {
        switch self {
        case .sendShortcut(let combo):
            return "\(localizedTypeTitle(language: language)): \(combo.displayTitle)"
        case .wait(let milliseconds):
            return MacrosStrings.waitMillisecondsSummary(milliseconds, language: language)
        case .openOrFocusApp(_, let displayName):
            return "\(localizedTypeTitle(language: language)): \(displayName)"
        case .typeText(let text):
            let preview = text.count > 32 ? String(text.prefix(32)) + "…" : text
            return "\(localizedTypeTitle(language: language)): \(preview)"
        case .builtInAction(let action):
            return action.localizedTitle(language: language)
        case .macOSShortcut(let name):
            return "\(localizedTypeTitle(language: language)): \(name)"
        }
    }
}

/// Stable `Identifiable` wrapper around `MacroStepKind` for SwiftUI list reordering and editing.
public struct MacroStepItem: Codable, Identifiable, Equatable, Hashable, Sendable {
    public var id: UUID
    public var kind: MacroStepKind

    public init(id: UUID = UUID(), kind: MacroStepKind) {
        self.id = id
        self.kind = kind
    }

    public func sanitized() -> MacroStepItem {
        MacroStepItem(id: id, kind: kind.sanitized())
    }

    public static func sendShortcut(_ combo: KeyCombo, id: UUID = UUID()) -> MacroStepItem {
        MacroStepItem(id: id, kind: .sendShortcut(combo))
    }

    public static func wait(milliseconds: Int, id: UUID = UUID()) -> MacroStepItem {
        MacroStepItem(id: id, kind: .wait(milliseconds: milliseconds))
    }

    public static func openOrFocusApp(
        bundleIdentifier: String,
        displayName: String,
        id: UUID = UUID()
    ) -> MacroStepItem {
        MacroStepItem(id: id, kind: .openOrFocusApp(bundleIdentifier: bundleIdentifier, displayName: displayName))
    }

    public static func typeText(_ text: String, id: UUID = UUID()) -> MacroStepItem {
        MacroStepItem(id: id, kind: .typeText(text))
    }

    public static func builtInAction(_ action: SystemAction, id: UUID = UUID()) -> MacroStepItem {
        MacroStepItem(id: id, kind: .builtInAction(action))
    }

    public static func macOSShortcut(name: String, id: UUID = UUID()) -> MacroStepItem {
        MacroStepItem(id: id, kind: .macOSShortcut(name: name))
    }
}

/// Convenience alias for `MacroStepItem`.
public typealias MacroStep = MacroStepItem

/// A user-defined or template-based sequence of macro steps (`US-6.1`, `US-6.2`).
public struct MacroDefinition: Codable, Identifiable, Equatable, Sendable {
    public static let maxSteps: Int = 50
    public static let maxNameLength: Int = 80

    public var id: UUID
    public var name: String
    public var steps: [MacroStepItem]
    public var isEnabled: Bool

    /// Dynamically computed so imported or hand-edited JSON can never hide dangerous steps.
    public var isDangerous: Bool {
        steps.contains { $0.kind.isDangerous }
    }

    public init(
        id: UUID = UUID(),
        name: String,
        steps: [MacroStepItem] = [],
        isEnabled: Bool = true
    ) {
        self.id = id
        self.name = name
        self.steps = steps
        self.isEnabled = isEnabled
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case steps
        case isEnabled
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.name = try container.decodeIfPresent(String.self, forKey: .name) ?? ""
        self.steps = try container.decodeIfPresent([MacroStepItem].self, forKey: .steps) ?? []
        self.isEnabled = try container.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? true
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(steps, forKey: .steps)
        try container.encode(isEnabled, forKey: .isEnabled)
    }

    /// Returns a sanitized copy with clamped step parameters, non-empty Apple Shortcut names, and at most `50` steps.
    public func sanitized(fallbackLanguage: AppLanguage = .english) -> MacroDefinition {
        let filteredNameScalars = name.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) }
        let trimmedName = String(String.UnicodeScalarView(filteredNameScalars))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanName: String
        if trimmedName.isEmpty {
            cleanName = MacrosStrings.text(.untitledMacroName, language: fallbackLanguage)
        } else if trimmedName.count > Self.maxNameLength {
            cleanName = String(trimmedName.prefix(Self.maxNameLength))
        } else {
            cleanName = trimmedName
        }

        var cleanSteps: [MacroStepItem] = []
        cleanSteps.reserveCapacity(min(steps.count, Self.maxSteps))
        for rawStep in steps {
            let cleanStep = rawStep.sanitized()
            // Drop empty Apple Shortcut names during sanitization so persisted macros are always valid.
            if case .macOSShortcut(let shortcutName) = cleanStep.kind, shortcutName.isEmpty {
                continue
            }
            cleanSteps.append(cleanStep)
            if cleanSteps.count >= Self.maxSteps {
                break
            }
        }

        return MacroDefinition(
            id: id,
            name: cleanName,
            steps: cleanSteps,
            isEnabled: isEnabled
        )
    }

    /// Creates an editable duplicate with fresh identifiers for the macro and all of its steps.
    public func duplicated(newName: String? = nil) -> MacroDefinition {
        MacroDefinition(
            id: UUID(),
            name: newName ?? name,
            steps: steps.map { MacroStepItem(id: UUID(), kind: $0.kind) },
            isEnabled: isEnabled
        )
    }

    /// Three ready-to-use localized starter templates covering copy/switch, note snippet, and mute/lock workflows.
    public static func starterTemplates(language: AppLanguage = AppLanguage.current) -> [MacroDefinition] {
        let copyAndSwitch = MacroDefinition(
            id: UUID(uuidString: "A1000001-0000-4000-8000-000000000001") ?? UUID(),
            name: MacrosStrings.text(.templateCopyAndSwitchTitle, language: language),
            steps: [
                .builtInAction(.copy, id: UUID(uuidString: "B1000001-0000-4000-8000-000000000001") ?? UUID()),
                .wait(milliseconds: 150, id: UUID(uuidString: "B1000001-0000-4000-8000-000000000002") ?? UUID()),
                .builtInAction(.switchApp, id: UUID(uuidString: "B1000001-0000-4000-8000-000000000003") ?? UUID())
            ],
            isEnabled: true
        )

        let quickNote = MacroDefinition(
            id: UUID(uuidString: "A1000002-0000-4000-8000-000000000002") ?? UUID(),
            name: MacrosStrings.text(.templateQuickNoteTitle, language: language),
            steps: [
                .openOrFocusApp(
                    bundleIdentifier: "com.apple.Notes",
                    displayName: "Notes",
                    id: UUID(uuidString: "B1000002-0000-4000-8000-000000000001") ?? UUID()
                ),
                .wait(milliseconds: 300, id: UUID(uuidString: "B1000002-0000-4000-8000-000000000002") ?? UUID()),
                .sendShortcut(
                    KeyCombo(keyCode: UInt16(kVK_ANSI_N), modifiers: [.command]),
                    id: UUID(uuidString: "B1000002-0000-4000-8000-000000000003") ?? UUID()
                ),
                .wait(milliseconds: 200, id: UUID(uuidString: "B1000002-0000-4000-8000-000000000004") ?? UUID()),
                .typeText(
                    MacrosStrings.text(.templateQuickNoteSnippetText, language: language),
                    id: UUID(uuidString: "B1000002-0000-4000-8000-000000000005") ?? UUID()
                )
            ],
            isEnabled: true
        )

        let muteAndLock = MacroDefinition(
            id: UUID(uuidString: "A1000003-0000-4000-8000-000000000003") ?? UUID(),
            name: MacrosStrings.text(.templateMuteAndLockTitle, language: language),
            steps: [
                .builtInAction(.volumeMute, id: UUID(uuidString: "B1000003-0000-4000-8000-000000000001") ?? UUID()),
                .wait(milliseconds: 150, id: UUID(uuidString: "B1000003-0000-4000-8000-000000000002") ?? UUID()),
                .builtInAction(.lockScreen, id: UUID(uuidString: "B1000003-0000-4000-8000-000000000003") ?? UUID())
            ],
            isEnabled: true
        )

        return [copyAndSwitch, quickNote, muteAndLock]
    }
}

/// Top-level persisted configuration for Multi-Step Macros (`US-6.1`, `US-6.2`).
/// Strictly defaults OFF (`isEnabled == false`) to preserve existing SideClick behavior.
public struct MacroConfig: Codable, Equatable, Sendable {
    public static let maxMacrosCount: Int = 64

    public var isEnabled: Bool
    public var macros: [MacroDefinition]

    public init(
        isEnabled: Bool = false,
        macros: [MacroDefinition] = []
    ) {
        self.isEnabled = isEnabled
        self.macros = macros
    }

    private enum CodingKeys: String, CodingKey {
        case isEnabled
        case macros
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let decodedEnabled = try container.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? false
        let decodedMacros = try container.decodeIfPresent([MacroDefinition].self, forKey: .macros) ?? []
        let sanitizedConfig = MacroConfig(isEnabled: decodedEnabled, macros: decodedMacros).sanitized()
        self.isEnabled = sanitizedConfig.isEnabled
        self.macros = sanitizedConfig.macros
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(isEnabled, forKey: .isEnabled)
        try container.encode(macros, forKey: .macros)
    }

    /// Returns a sanitized copy deduplicating macro IDs, sanitizing all definitions, and capping total macro count.
    public func sanitized() -> MacroConfig {
        var seenIDs = Set<UUID>()
        var cleanMacros: [MacroDefinition] = []
        cleanMacros.reserveCapacity(min(macros.count, Self.maxMacrosCount))

        for macro in macros {
            guard seenIDs.insert(macro.id).inserted else { continue }
            cleanMacros.append(macro.sanitized())
            if cleanMacros.count >= Self.maxMacrosCount {
                break
            }
        }

        return MacroConfig(
            isEnabled: isEnabled,
            macros: cleanMacros
        )
    }

    /// Resets macros back to safe OFF defaults.
    public mutating func resetToDefaults() {
        self = MacroConfig()
    }

    public func macro(id: UUID) -> MacroDefinition? {
        macros.first(where: { $0.id == id })
    }
}
