import Foundation

/// Strict URL validator for App Wheel 2.0 Web Link slices (`US-7.1`).
/// Only `https://` and `http://` URLs with a valid non-empty host are permitted.
public enum Wheel2URLValidator: Sendable {
    public static let maxURLLength: Int = 2048
    private static let allowedSchemes: Set<String> = ["https", "http"]

    /// Validates and normalizes a raw user-provided web URL string.
    /// Rejects `javascript:`, `file:`, `data:`, `applescript:`, empty, malformed,
    /// control-character-bearing, credential-embedded, or hostless URLs.
    public static func sanitizedWebURL(_ raw: String) -> URL? {
        guard !raw.unicodeScalars.contains(where: { CharacterSet.controlCharacters.contains($0) }) else {
            return nil
        }

        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= maxURLLength else {
            return nil
        }

        guard var components = URLComponents(string: trimmed),
              let rawScheme = components.scheme?.lowercased(),
              allowedSchemes.contains(rawScheme) else {
            return nil
        }

        // Reject embedded credentials (e.g. https://trusted.com@evil.example)
        guard components.user == nil, components.password == nil else {
            return nil
        }

        guard let host = components.host?.trimmingCharacters(in: .whitespacesAndNewlines),
              !host.isEmpty,
              host.rangeOfCharacter(from: .whitespacesAndNewlines) == nil,
              !host.hasPrefix("."),
              !host.hasSuffix(".") else {
            return nil
        }

        components.scheme = rawScheme
        guard let url = components.url,
              let finalScheme = url.scheme?.lowercased(),
              allowedSchemes.contains(finalScheme),
              let finalHost = url.host,
              !finalHost.isEmpty else {
            return nil
        }

        return url
    }

    /// Returns a normalized `http://` or `https://` string if valid, otherwise `nil`.
    public static func sanitizedWebURLString(_ raw: String) -> String? {
        sanitizedWebURL(raw)?.absoluteString
    }
}

/// Action performed when an App Wheel 2.0 slice is activated (`US-7.1`, `US-7.2`).
public enum Wheel2SliceAction: Codable, Equatable, Sendable {
    case builtInAction(SystemAction)
    case macro(id: UUID, name: String)
    case macOSShortcut(name: String)
    case webURL(String)
    case nestedGroup(children: [Wheel2Slice])
    case launchItem(RadialWheelItem)

    public var isNestedGroup: Bool {
        if case .nestedGroup = self {
            return true
        }
        return false
    }

    public var defaultSymbolName: String {
        switch self {
        case .builtInAction(let systemAction):
            return systemAction.sfSymbolName
        case .macro:
            return "bolt.horizontal.circle.fill"
        case .macOSShortcut:
            return "square.stack.3d.up.fill"
        case .webURL:
            return "globe"
        case .nestedGroup:
            return "folder.badge.gearshape"
        case .launchItem(let item):
            switch item.kind {
            case .application: return "app.fill"
            case .folder: return "folder.fill"
            case .file: return "doc.fill"
            }
        }
    }

    public func localizedTypeTitle(language: AppLanguage = AppLanguage.current) -> String {
        switch self {
        case .builtInAction:
            return Wheel2Strings.text(.sliceTypeBuiltInAction, language: language)
        case .macro:
            return Wheel2Strings.text(.sliceTypeMacro, language: language)
        case .macOSShortcut:
            return Wheel2Strings.text(.sliceTypeAppleShortcut, language: language)
        case .webURL:
            return Wheel2Strings.text(.sliceTypeWebLink, language: language)
        case .nestedGroup:
            return Wheel2Strings.text(.sliceTypeGroupSubWheel, language: language)
        case .launchItem:
            return Wheel2Strings.text(.sliceTypeAppOrFile, language: language)
        }
    }
}

/// Single slice in an App Wheel 2.0 palette or sub-wheel (`US-7.1`, `US-7.2`).
public struct Wheel2Slice: Codable, Identifiable, Equatable, Sendable {
    /// Root wheel = level 1, Group sub-wheel = level 2. Deeper nesting is strictly disallowed.
    public static let maxNestingDepth: Int = 2
    public static let maxSlicesPerWheel: Int = RadialLauncherConfig.maxItemsCount
    private static let maxSymbolNameLength: Int = 128

    public var id: UUID
    public var title: String
    public var symbolName: String
    public var action: Wheel2SliceAction

    public init(
        id: UUID = UUID(),
        title: String,
        symbolName: String = "",
        action: Wheel2SliceAction
    ) {
        self.id = id
        self.title = title
        let trimmedSymbol = symbolName.trimmingCharacters(in: .whitespacesAndNewlines)
        self.symbolName = trimmedSymbol.isEmpty ? action.defaultSymbolName : trimmedSymbol
        self.action = action
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case title
        case symbolName
        case action
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.title = try c.decode(String.self, forKey: .title)
        let decodedAction = try c.decode(Wheel2SliceAction.self, forKey: .action)
        self.action = decodedAction
        let rawSymbol = try c.decodeIfPresent(String.self, forKey: .symbolName) ?? ""
        let trimmedSymbol = rawSymbol.trimmingCharacters(in: .whitespacesAndNewlines)
        self.symbolName = trimmedSymbol.isEmpty ? decodedAction.defaultSymbolName : trimmedSymbol
    }

    /// Validates and sanitizes this slice at `currentDepth` (1 = root wheel, 2 = inside a group sub-wheel).
    /// Returns `nil` for invalid slices, unsafe URLs, or nested groups beyond `maxNestingDepth`.
    public func sanitized(currentDepth: Int = 1) -> Wheel2Slice? {
        guard currentDepth >= 1, currentDepth <= Self.maxNestingDepth else {
            return nil
        }

        let cleanTitle = Self.cleanText(title, maxLength: ConfigStore.maxStringLength)
        guard !cleanTitle.isEmpty else {
            return nil
        }

        let sanitizedAction: Wheel2SliceAction
        switch action {
        case .builtInAction(let systemAction):
            sanitizedAction = .builtInAction(systemAction)

        case .macro(let macroID, let name):
            let cleanName = Self.cleanText(name, maxLength: ConfigStore.maxStringLength)
            guard !cleanName.isEmpty else {
                return nil
            }
            sanitizedAction = .macro(id: macroID, name: cleanName)

        case .macOSShortcut(let name):
            guard !name.unicodeScalars.contains(where: { CharacterSet.controlCharacters.contains($0) }) else {
                return nil
            }
            let cleanName = Self.cleanText(name, maxLength: ConfigStore.maxStringLength)
            guard !cleanName.isEmpty else {
                return nil
            }
            sanitizedAction = .macOSShortcut(name: cleanName)

        case .webURL(let rawURL):
            guard let safeURL = Wheel2URLValidator.sanitizedWebURLString(rawURL) else {
                return nil
            }
            sanitizedAction = .webURL(safeURL)

        case .launchItem(let item):
            guard let cleanItem = Self.sanitizeLaunchItem(item) else {
                return nil
            }
            sanitizedAction = .launchItem(cleanItem)

        case .nestedGroup(let children):
            // Strictly enforce max 2 levels: a group is allowed at level 1 (root),
            // and its children live at level 2. Any nestedGroup at level >= 2 is rejected.
            guard currentDepth < Self.maxNestingDepth else {
                return nil
            }
            let cleanChildren = Self.sanitizeSlices(children, currentDepth: currentDepth + 1)
            sanitizedAction = .nestedGroup(children: cleanChildren)
        }

        let cleanSymbol = Self.cleanText(symbolName, maxLength: Self.maxSymbolNameLength)
        let finalSymbol = cleanSymbol.isEmpty ? sanitizedAction.defaultSymbolName : cleanSymbol

        return Wheel2Slice(
            id: id,
            title: cleanTitle,
            symbolName: finalSymbol,
            action: sanitizedAction
        )
    }

    /// Computes the maximum nesting depth of a slice list (0 = empty, 1 = leaf only, 2 = group + leaf, etc.).
    public static func nestingDepth(of slices: [Wheel2Slice]) -> Int {
        guard !slices.isEmpty else { return 0 }
        var deepest = 1
        for slice in slices {
            if case .nestedGroup(let children) = slice.action {
                let childDepth = children.isEmpty ? 1 : 1 + nestingDepth(of: children)
                deepest = max(deepest, childDepth)
            }
        }
        return deepest
    }

    internal static func sanitizeSlices(_ slices: [Wheel2Slice], currentDepth: Int) -> [Wheel2Slice] {
        var result: [Wheel2Slice] = []
        result.reserveCapacity(min(slices.count, maxSlicesPerWheel))
        var seenIDs = Set<UUID>()

        for slice in slices {
            guard result.count < maxSlicesPerWheel else { break }
            guard let clean = slice.sanitized(currentDepth: currentDepth) else { continue }
            guard seenIDs.insert(clean.id).inserted else { continue }
            result.append(clean)
        }
        return result
    }

    internal static func sanitizeLaunchItem(_ item: RadialWheelItem) -> RadialWheelItem? {
        let cleanDisplayName = cleanText(item.displayName, maxLength: ConfigStore.maxStringLength)
        guard !cleanDisplayName.isEmpty else { return nil }

        let cleanBundleID: String? = item.bundleIdentifier.flatMap { raw in
            let cleaned = cleanText(raw, maxLength: ConfigStore.maxStringLength)
            return cleaned.isEmpty ? nil : cleaned
        }
        let cleanPath: String? = item.path.flatMap { raw in
            let cleaned = cleanText(raw, maxLength: ConfigStore.maxStringLength)
            return cleaned.isEmpty ? nil : cleaned
        }
        guard cleanBundleID != nil || cleanPath != nil else { return nil }

        return RadialWheelItem(
            id: item.id,
            kind: item.kind,
            displayName: cleanDisplayName,
            bundleIdentifier: cleanBundleID,
            path: cleanPath,
            hideOthersOnLaunch: item.hideOthersOnLaunch,
            toggleHideIfFrontmost: item.toggleHideIfFrontmost,
            activateAllWindows: item.activateAllWindows,
            excludeFromRunningApps: item.excludeFromRunningApps
        )
    }

    private static func cleanText(_ raw: String, maxLength: Int) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.count <= maxLength {
            return trimmed
        }
        return String(trimmed.prefix(maxLength))
    }
}

/// Application-specific App Wheel 2.0 slice palette (`US-7.3`).
public struct PerAppWheelPalette: Codable, Identifiable, Equatable, Sendable {
    public static let maxSlicesCount: Int = RadialLauncherConfig.maxItemsCount

    public var id: UUID
    public var bundleIdentifier: String
    public var displayName: String
    public var slices: [Wheel2Slice]

    public init(
        id: UUID = UUID(),
        bundleIdentifier: String,
        displayName: String,
        slices: [Wheel2Slice] = []
    ) {
        self.id = id
        self.bundleIdentifier = bundleIdentifier
        self.displayName = displayName
        self.slices = slices
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case bundleIdentifier
        case displayName
        case slices
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.bundleIdentifier = try c.decode(String.self, forKey: .bundleIdentifier)
        self.displayName = try c.decodeIfPresent(String.self, forKey: .displayName) ?? self.bundleIdentifier
        self.slices = try c.decodeIfPresent([Wheel2Slice].self, forKey: .slices) ?? []
    }

    public func matches(bundleIdentifier candidate: String?) -> Bool {
        guard let candidate else { return false }
        let normalizedCandidate = candidate.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let normalizedTarget = bundleIdentifier.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !normalizedCandidate.isEmpty, !normalizedTarget.isEmpty else {
            return false
        }
        return normalizedCandidate == normalizedTarget
    }

    public func sanitized() -> PerAppWheelPalette? {
        let cleanBundleID = String(
            bundleIdentifier
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .prefix(ConfigStore.maxStringLength)
        )
        guard !cleanBundleID.isEmpty,
              cleanBundleID.rangeOfCharacter(from: .whitespacesAndNewlines) == nil else {
            return nil
        }

        let rawDisplay = String(
            displayName
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .prefix(ConfigStore.maxStringLength)
        )
        let cleanDisplay = rawDisplay.isEmpty ? cleanBundleID : rawDisplay
        let cleanSlices = Wheel2Slice.sanitizeSlices(slices, currentDepth: 1)

        return PerAppWheelPalette(
            id: id,
            bundleIdentifier: cleanBundleID,
            displayName: cleanDisplay,
            slices: Array(cleanSlices.prefix(Self.maxSlicesCount))
        )
    }
}

/// Persistent configuration for App Wheel 2.0 (`US-7.1`, `US-7.2`, `US-7.3`).
/// Defaults strictly OFF (`isEnabled == false`) to preserve existing behavior.
public struct AppWheel2Config: Codable, Equatable, Sendable {
    public static let maxPerAppPalettesCount: Int = ConfigStore.maxExceptionsCount

    public var isEnabled: Bool
    public var globalSlices: [Wheel2Slice]
    public var perAppPalettes: [PerAppWheelPalette]

    public init(
        isEnabled: Bool = false,
        globalSlices: [Wheel2Slice] = [],
        perAppPalettes: [PerAppWheelPalette] = []
    ) {
        self.isEnabled = isEnabled
        self.globalSlices = globalSlices
        self.perAppPalettes = perAppPalettes
    }

    private enum CodingKeys: String, CodingKey {
        case isEnabled
        case globalSlices
        case perAppPalettes
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.isEnabled = try c.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? false
        self.globalSlices = try c.decodeIfPresent([Wheel2Slice].self, forKey: .globalSlices) ?? []
        self.perAppPalettes = try c.decodeIfPresent([PerAppWheelPalette].self, forKey: .perAppPalettes) ?? []
    }

    /// Returns the matching per-app palette for `bundleId`, if configured.
    public func matchingPalette(forBundleId bundleId: String?) -> PerAppWheelPalette? {
        guard let bundleId, !bundleId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        return perAppPalettes.first { $0.matches(bundleIdentifier: bundleId) }
    }

    /// Resolves active wheel slices using `App > Global` precedence (`US-7.3`).
    /// Falls back to `globalSlices` if no palette matches `bundleId` or the matching palette is empty.
    public func resolvedSlices(forBundleId bundleId: String?) -> [Wheel2Slice] {
        if let palette = matchingPalette(forBundleId: bundleId), !palette.slices.isEmpty {
            return Array(palette.slices.prefix(PerAppWheelPalette.maxSlicesCount))
        }
        return Array(globalSlices.prefix(Wheel2Slice.maxSlicesPerWheel))
    }

    /// Returns a bounded, depth-enforced, URL-validated copy of this configuration.
    public func sanitized() -> AppWheel2Config {
        let cleanGlobal = Wheel2Slice.sanitizeSlices(globalSlices, currentDepth: 1)

        var cleanPalettes: [PerAppWheelPalette] = []
        cleanPalettes.reserveCapacity(min(perAppPalettes.count, Self.maxPerAppPalettesCount))
        var seenBundleIDs = Set<String>()

        for palette in perAppPalettes {
            guard cleanPalettes.count < Self.maxPerAppPalettesCount else { break }
            guard let clean = palette.sanitized() else { continue }
            let dedupKey = clean.bundleIdentifier.lowercased()
            guard seenBundleIDs.insert(dedupKey).inserted else { continue }
            cleanPalettes.append(clean)
        }

        return AppWheel2Config(
            isEnabled: isEnabled,
            globalSlices: cleanGlobal,
            perAppPalettes: cleanPalettes
        )
    }
}

/// Inline Downloads Ring permission CTA state (`US-7.4`).
public struct DownloadsPermissionCTA: Equatable, Sendable {
    public let title: String
    public let message: String
    public let buttonTitle: String?
    public let shouldShowGrantButton: Bool
    public let symbolName: String

    public init(
        title: String,
        message: String,
        buttonTitle: String?,
        shouldShowGrantButton: Bool,
        symbolName: String
    ) {
        self.title = title
        self.message = message
        self.buttonTitle = buttonTitle
        self.shouldShowGrantButton = shouldShowGrantButton
        self.symbolName = symbolName
    }

    /// Pure resolver mapping `DownloadsAccessStatus` into localized inline CTA copy and button visibility.
    /// Shows the inline Grant Permission CTA whenever `accessStatus != .active`.
    public static func resolve(
        accessStatus: DownloadsAccessStatus,
        language: AppLanguage = AppLanguage.current
    ) -> DownloadsPermissionCTA {
        switch accessStatus {
        case .active:
            return DownloadsPermissionCTA(
                title: Wheel2Strings.text(.downloadsActiveTitle, language: language),
                message: Wheel2Strings.text(.downloadsActiveMessage, language: language),
                buttonTitle: nil,
                shouldShowGrantButton: false,
                symbolName: "checkmark.circle.fill"
            )

        case .permissionDenied:
            return DownloadsPermissionCTA(
                title: Wheel2Strings.text(.downloadsPermissionRequiredTitle, language: language),
                message: Wheel2Strings.text(.downloadsPermissionDeniedMessage, language: language),
                buttonTitle: Wheel2Strings.text(.grantPermissionButton, language: language),
                shouldShowGrantButton: true,
                symbolName: "lock.shield.fill"
            )

        case .inactive:
            return DownloadsPermissionCTA(
                title: Wheel2Strings.text(.downloadsPermissionRequiredTitle, language: language),
                message: Wheel2Strings.text(.downloadsPermissionInactiveMessage, language: language),
                buttonTitle: Wheel2Strings.text(.grantPermissionButton, language: language),
                shouldShowGrantButton: true,
                symbolName: "folder.badge.questionmark"
            )

        case .directoryMissing:
            return DownloadsPermissionCTA(
                title: Wheel2Strings.text(.downloadsDirectoryMissingTitle, language: language),
                message: Wheel2Strings.text(.downloadsDirectoryMissingMessage, language: language),
                buttonTitle: Wheel2Strings.text(.grantPermissionButton, language: language),
                shouldShowGrantButton: true,
                symbolName: "exclamationmark.triangle.fill"
            )
        }
    }
}

/// Compatibility bridge allowing existing Launchy JSON palettes (`[RadialWheelItem]`)
/// to interoperate seamlessly with App Wheel 2.0 slices.
public enum Wheel2LaunchyBridge: Sendable {
    /// Converts legacy `[RadialWheelItem]` entries (including Launchy JSON imports)
    /// into sanitized App Wheel 2.0 slices while preserving app/folder/file metadata.
    public static func convertFromRadialItems(_ items: [RadialWheelItem]) -> [Wheel2Slice] {
        var result: [Wheel2Slice] = []
        result.reserveCapacity(min(items.count, Wheel2Slice.maxSlicesPerWheel))
        var seenIDs = Set<UUID>()

        for item in items {
            guard result.count < Wheel2Slice.maxSlicesPerWheel else { break }
            guard let cleanItem = Wheel2Slice.sanitizeLaunchItem(item) else { continue }
            guard seenIDs.insert(cleanItem.id).inserted else { continue }

            let action = Wheel2SliceAction.launchItem(cleanItem)
            let slice = Wheel2Slice(
                id: cleanItem.id,
                title: cleanItem.displayName,
                symbolName: action.defaultSymbolName,
                action: action
            )
            result.append(slice)
        }
        return result
    }

    /// Extracts compatible `[RadialWheelItem]` entries from App Wheel 2.0 slices for Launchy export.
    public static func convertToRadialItems(_ slices: [Wheel2Slice]) -> [RadialWheelItem] {
        var items: [RadialWheelItem] = []
        for slice in slices {
            guard items.count < RadialLauncherConfig.maxItemsCount else { break }
            if case .launchItem(let item) = slice.action,
               let clean = Wheel2Slice.sanitizeLaunchItem(item) {
                items.append(clean)
            }
        }
        return items
    }

    /// Decodes Launchy JSON or native `[RadialWheelItem]` JSON directly into App Wheel 2.0 slices.
    public static func importLaunchyJSON(_ data: Data) throws -> [Wheel2Slice] {
        let radialItems = try LaunchyWheelCodec.importItems(from: data)
        return convertFromRadialItems(radialItems)
    }

    /// Exports App Wheel 2.0 launch slices back to Launchy-compatible JSON.
    public static func exportLaunchyJSON(_ slices: [Wheel2Slice]) throws -> Data {
        let radialItems = convertToRadialItems(slices)
        return try LaunchyWheelCodec.exportLaunchyJSON(radialItems)
    }
}
