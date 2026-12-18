import Foundation

/// A ready-made per-application button shortcut template loaded from JSON.
public struct AppStarterTemplate: Codable, Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let bundleIdentifiers: [String]
    public let summaryKey: String
    public let buttonOverrides: [Int: ShortcutAction]

    public init(
        id: String,
        name: String,
        bundleIdentifiers: [String],
        summaryKey: String,
        buttonOverrides: [Int: ShortcutAction]
    ) {
        self.id = id
        self.name = name
        self.bundleIdentifiers = bundleIdentifiers
        self.summaryKey = summaryKey
        self.buttonOverrides = buttonOverrides.filter { MouseButtonLabel.isRemappable($0.key) }
    }

    /// Returns the localized, jargon-free summary for this template.
    public func localizedSummary(language: AppLanguage = .current) -> String {
        if let key = AppRulesStringKey(rawValue: summaryKey) {
            return AppRulesStrings.text(key, language: language)
        }
        return summaryKey
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case bundleIdentifiers
        case summaryKey
        case buttonOverrides
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(String.self, forKey: .id)
        self.name = try container.decode(String.self, forKey: .name)
        self.bundleIdentifiers = try container.decode([String].self, forKey: .bundleIdentifiers)
        self.summaryKey = try container.decode(String.self, forKey: .summaryKey)

        if let stringKeyed = try? container.decode([String: ShortcutAction].self, forKey: .buttonOverrides) {
            var parsed: [Int: ShortcutAction] = [:]
            parsed.reserveCapacity(stringKeyed.count)
            for (rawKey, action) in stringKeyed {
                if let buttonNumber = Int(rawKey), MouseButtonLabel.isRemappable(buttonNumber) {
                    parsed[buttonNumber] = action
                }
            }
            self.buttonOverrides = parsed
        } else {
            let intKeyed = try container.decode([Int: ShortcutAction].self, forKey: .buttonOverrides)
            self.buttonOverrides = intKeyed.filter { MouseButtonLabel.isRemappable($0.key) }
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(bundleIdentifiers, forKey: .bundleIdentifiers)
        try container.encode(summaryKey, forKey: .summaryKey)
        let stringKeyed = Dictionary(
            uniqueKeysWithValues: buttonOverrides
                .filter { MouseButtonLabel.isRemappable($0.key) }
                .map { (String($0.key), $0.value) }
        )
        try container.encode(stringKeyed, forKey: .buttonOverrides)
    }
}

/// Loads starter templates from `Resources/Templates/*.json` with a deterministic JSON-decoded
/// built-in fallback so both app bundles and test targets always decode cleanly without crashing.
public enum AppStarterTemplateCatalog {
    /// Canonical display order for the 8 built-in starter templates.
    public static let canonicalOrder: [String] = [
        "chrome",
        "safari",
        "arc",
        "figma",
        "vscode",
        "xcode",
        "finder",
        "video-editors"
    ]

    /// All available starter templates loaded from disk or decoded from built-in JSON fallback.
    public static var allTemplates: [AppStarterTemplate] {
        loadTemplates()
    }

    /// Decodes a single `AppStarterTemplate` JSON payload through `JSONDecoder`.
    public static func decodeTemplate(from data: Data) throws -> AppStarterTemplate {
        let decoder = JSONDecoder()
        return try decoder.decode(AppStarterTemplate.self, from: data)
    }

    /// Loads starter templates from `directoryURL` (or default `Resources/Templates` search paths when `nil`).
    /// Falls back to decoding the built-in JSON catalog through the exact same `JSONDecoder` path if no
    /// external templates are found.
    public static func loadTemplates(from directoryURL: URL? = nil) -> [AppStarterTemplate] {
        let searchDirectories: [URL]
        if let directoryURL {
            searchDirectories = [directoryURL]
        } else {
            searchDirectories = defaultTemplateDirectories()
        }

        for dir in searchDirectories {
            let loaded = loadTemplatesFromDirectory(dir)
            if !loaded.isEmpty {
                return sortTemplates(loaded)
            }
        }

        return loadBuiltInTemplates()
    }

    /// Decodes the 8 built-in starter templates from embedded JSON strings using the exact same `JSONDecoder` path.
    public static func loadBuiltInTemplates() -> [AppStarterTemplate] {
        let decoded = builtInTemplateJSONStrings.compactMap { json -> AppStarterTemplate? in
            try? decodeTemplate(from: Data(json.utf8))
        }
        return sortTemplates(decoded)
    }

    /// Finds a starter template by its unique ID.
    public static func template(
        withID id: String,
        in templates: [AppStarterTemplate]? = nil
    ) -> AppStarterTemplate? {
        let list = templates ?? allTemplates
        return list.first { $0.id == id }
    }

    /// Finds the best matching starter template for an application's bundle identifier.
    public static func template(
        forBundleIdentifier bundleIdentifier: String,
        in templates: [AppStarterTemplate]? = nil
    ) -> AppStarterTemplate? {
        let trimmed = bundleIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let list = templates ?? allTemplates
        if let exact = list.first(where: { $0.bundleIdentifiers.contains(trimmed) }) {
            return exact
        }
        return list.first { template in
            template.bundleIdentifiers.contains {
                $0.caseInsensitiveCompare(trimmed) == .orderedSame
            }
        }
    }

    /// Purely applies a starter template to an existing `AppButtonProfile`, returning an updated profile.
    public static func applyTemplate(
        _ template: AppStarterTemplate,
        to existingProfile: AppButtonProfile
    ) -> AppButtonProfile {
        var updated = existingProfile
        for (buttonNumber, action) in template.buttonOverrides {
            guard MouseButtonLabel.isRemappable(buttonNumber) else { continue }
            updated.buttonOverrides[buttonNumber] = .custom(action)
        }
        updated.templateId = template.id
        return updated
    }

    /// Purely applies a starter template to create a new `AppButtonProfile` for a target application.
    public static func applyTemplate(
        _ template: AppStarterTemplate,
        to bundleIdentifier: String,
        displayName: String? = nil
    ) -> AppButtonProfile {
        let baseProfile = AppButtonProfile(
            bundleIdentifier: bundleIdentifier,
            displayName: displayName ?? template.name,
            buttonOverrides: [:],
            templateId: template.id
        )
        return applyTemplate(template, to: baseProfile)
    }

    // MARK: - Directory Discovery & Sorting

    private static func defaultTemplateDirectories() -> [URL] {
        var candidates: [URL] = []

        if let resourceURL = Bundle.main.resourceURL {
            candidates.append(resourceURL.appendingPathComponent("Templates", isDirectory: true))
        }

        let cwd = URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)
        candidates.append(cwd.appendingPathComponent("Resources/Templates", isDirectory: true))

        // Package root relative to Sources/SideClickCore/Rules/AppStarterTemplate.swift
        let sourceRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // Rules
            .deletingLastPathComponent() // SideClickCore
            .deletingLastPathComponent() // Sources
            .deletingLastPathComponent() // Package root
        candidates.append(sourceRoot.appendingPathComponent("Resources/Templates", isDirectory: true))

        return candidates
    }

    private static func loadTemplatesFromDirectory(_ directoryURL: URL) -> [AppStarterTemplate] {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: directoryURL.path, isDirectory: &isDir),
              isDir.boolValue else {
            return []
        }

        guard let contents = try? FileManager.default.contentsOfDirectory(
            at: directoryURL,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        let jsonFiles = contents
            .filter { $0.pathExtension.lowercased() == "json" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }

        var decoded: [AppStarterTemplate] = []
        for fileURL in jsonFiles {
            guard let data = try? Data(contentsOf: fileURL),
                  let template = try? decodeTemplate(from: data) else {
                continue
            }
            decoded.append(template)
        }
        return decoded
    }

    private static func sortTemplates(_ templates: [AppStarterTemplate]) -> [AppStarterTemplate] {
        let rankByID = Dictionary(uniqueKeysWithValues: canonicalOrder.enumerated().map { ($1, $0) })
        return templates.sorted { lhs, rhs in
            let leftRank = rankByID[lhs.id] ?? Int.max
            let rightRank = rankByID[rhs.id] ?? Int.max
            if leftRank != rightRank {
                return leftRank < rightRank
            }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    // MARK: - Built-in JSON Fallback Catalog (decoded via JSONDecoder)

    private static let builtInTemplateJSONStrings: [String] = [
        #"""
        {
          "id": "chrome",
          "name": "Google Chrome",
          "bundleIdentifiers": ["com.google.Chrome", "com.google.Chrome.canary"],
          "summaryKey": "templateChromeSummary",
          "buttonOverrides": {
            "2": { "systemAction": { "_0": "browserMiddleClick" } },
            "3": { "systemAction": { "_0": "navigateBack" } },
            "4": { "systemAction": { "_0": "navigateForward" } },
            "5": { "systemAction": { "_0": "reopenClosedTab" } }
          }
        }
        """#,
        #"""
        {
          "id": "safari",
          "name": "Safari",
          "bundleIdentifiers": ["com.apple.Safari", "com.apple.SafariTechnologyPreview"],
          "summaryKey": "templateSafariSummary",
          "buttonOverrides": {
            "2": { "systemAction": { "_0": "browserMiddleClick" } },
            "3": { "systemAction": { "_0": "navigateBack" } },
            "4": { "systemAction": { "_0": "navigateForward" } },
            "5": { "systemAction": { "_0": "newTab" } }
          }
        }
        """#,
        #"""
        {
          "id": "arc",
          "name": "Arc",
          "bundleIdentifiers": ["company.thebrowser.Browser"],
          "summaryKey": "templateArcSummary",
          "buttonOverrides": {
            "2": { "systemAction": { "_0": "closeTab" } },
            "3": { "systemAction": { "_0": "navigateBack" } },
            "4": { "systemAction": { "_0": "navigateForward" } },
            "5": { "keyCombo": { "_0": { "keyCode": 37, "modifiers": 1 } } }
          }
        }
        """#,
        #"""
        {
          "id": "figma",
          "name": "Figma",
          "bundleIdentifiers": ["com.figma.Desktop"],
          "summaryKey": "templateFigmaSummary",
          "buttonOverrides": {
            "3": { "systemAction": { "_0": "undo" } },
            "4": { "systemAction": { "_0": "redo" } },
            "5": { "systemAction": { "_0": "zoomReset" } }
          }
        }
        """#,
        #"""
        {
          "id": "vscode",
          "name": "Visual Studio Code",
          "bundleIdentifiers": ["com.microsoft.VSCode", "com.microsoft.VSCodeInsiders"],
          "summaryKey": "templateVSCodeSummary",
          "buttonOverrides": {
            "2": { "systemAction": { "_0": "findInPage" } },
            "3": { "keyCombo": { "_0": { "keyCode": 27, "modifiers": 8 } } },
            "4": { "keyCombo": { "_0": { "keyCode": 27, "modifiers": 10 } } }
          }
        }
        """#,
        #"""
        {
          "id": "xcode",
          "name": "Xcode",
          "bundleIdentifiers": ["com.apple.dt.Xcode"],
          "summaryKey": "templateXcodeSummary",
          "buttonOverrides": {
            "2": { "systemAction": { "_0": "findInPage" } },
            "3": { "keyCombo": { "_0": { "keyCode": 123, "modifiers": 9 } } },
            "4": { "keyCombo": { "_0": { "keyCode": 124, "modifiers": 9 } } }
          }
        }
        """#,
        #"""
        {
          "id": "finder",
          "name": "Finder",
          "bundleIdentifiers": ["com.apple.finder"],
          "summaryKey": "templateFinderSummary",
          "buttonOverrides": {
            "2": { "keyCombo": { "_0": { "keyCode": 49, "modifiers": 0 } } },
            "3": { "systemAction": { "_0": "navigateBack" } },
            "4": { "systemAction": { "_0": "navigateForward" } }
          }
        }
        """#,
        #"""
        {
          "id": "video-editors",
          "name": "Final Cut Pro / Premiere Pro",
          "bundleIdentifiers": ["com.apple.FinalCut", "com.adobe.PremierePro"],
          "summaryKey": "templateVideoEditorsSummary",
          "buttonOverrides": {
            "2": { "keyCombo": { "_0": { "keyCode": 49, "modifiers": 0 } } },
            "3": { "systemAction": { "_0": "undo" } },
            "4": { "systemAction": { "_0": "redo" } },
            "5": { "systemAction": { "_0": "zoomIn" } },
            "6": { "systemAction": { "_0": "zoomOut" } }
          }
        }
        """#
    ]
}
