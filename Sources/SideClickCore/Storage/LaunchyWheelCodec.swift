import Foundation

/// App Wheel paleti için hem Launchy JSON formatını (`[{ "url": "file:///...", "appData": {...} }]`)
/// hem de SideClick'in kendi `[RadialWheelItem]` formatını güvenli şekilde içe ve dışa aktaran kodlayıcı.
public enum LaunchyWheelCodec {
    public struct LaunchyAppData: Codable, Equatable, Sendable {
        public var activateAllWindows: Bool?
        public var bundleId: String?
        public var excludeFromRunningApps: Bool?
        public var hideOtherApps: Bool?
        public var hides: Bool?
        public var launchArguments: String?

        public init(
            activateAllWindows: Bool? = nil,
            bundleId: String? = nil,
            excludeFromRunningApps: Bool? = nil,
            hideOtherApps: Bool? = nil,
            hides: Bool? = nil,
            launchArguments: String? = nil
        ) {
            self.activateAllWindows = activateAllWindows
            self.bundleId = bundleId
            self.excludeFromRunningApps = excludeFromRunningApps
            self.hideOtherApps = hideOtherApps
            self.hides = hides
            self.launchArguments = launchArguments
        }
    }

    public struct LaunchyEntry: Codable, Equatable, Sendable {
        public var appData: LaunchyAppData?
        public var url: String

        public init(appData: LaunchyAppData? = nil, url: String) {
            self.appData = appData
            self.url = url
        }
    }

    public enum CodecError: Error, LocalizedError, Equatable {
        case payloadTooLarge
        case invalidFormat
        case noValidItems

        public var errorDescription: String? {
            switch self {
            case .payloadTooLarge:
                return L10n.text(.errorPaletteTooLarge)
            case .invalidFormat:
                return L10n.text(.errorPaletteInvalidFormat)
            case .noValidItems:
                return L10n.text(.errorPaletteNoValidItems)
            }
        }
    }

    /// Launchy JSON veya SideClick `[RadialWheelItem]` JSON verisini güvenli şekilde çözümleyip normalize eder.
    /// Güvenlik gereği yalnızca `file://` URL'lerini kabul eder ve `launchArguments` alanını çalıştırmaz.
    public static func importItems(from data: Data) throws -> [RadialWheelItem] {
        guard data.count <= ConfigStore.maxConfigFileBytes else {
            throw CodecError.payloadTooLarge
        }

        let decoder = JSONDecoder()

        // 1. Önce Launchy dışa aktarma formatını dene (`[{ "url": "file:///...", "appData": {...} }]`)
        if let launchyEntries = try? decoder.decode([LaunchyEntry].self, from: data) {
            let converted = launchyEntries.compactMap(convertLaunchyEntry)
            let sanitized = sanitizeImportedItems(converted)
            guard !sanitized.isEmpty else {
                throw CodecError.noValidItems
            }
            return sanitized
        }

        // 2. Alternatif olarak doğrudan SideClick `[RadialWheelItem]` dizisini destekle
        if let nativeItems = try? decoder.decode([RadialWheelItem].self, from: data) {
            let sanitized = sanitizeImportedItems(nativeItems)
            guard !sanitized.isEmpty else {
                throw CodecError.noValidItems
            }
            return sanitized
        }

        throw CodecError.invalidFormat
    }

    /// Mevcut App Wheel öğelerini Launchy ile %100 uyumlu okunaklı JSON formatında dışa aktarır.
    public static func exportLaunchyJSON(_ items: [RadialWheelItem]) throws -> Data {
        let entries: [LaunchyEntry] = items.prefix(RadialLauncherConfig.maxItemsCount).compactMap { item in
            let fileURL: URL?
            if let path = item.path, !path.isEmpty {
                let isDir = (item.kind == .application || item.kind == .folder)
                fileURL = URL(fileURLWithPath: path, isDirectory: isDir)
            } else if let resolved = AppLauncherService.resolveURL(for: item) {
                fileURL = resolved
            } else {
                fileURL = nil
            }
            guard let urlString = fileURL?.absoluteString else { return nil }

            if item.kind == .application {
                let appData = LaunchyAppData(
                    activateAllWindows: item.activateAllWindows,
                    bundleId: item.bundleIdentifier ?? "",
                    excludeFromRunningApps: item.excludeFromRunningApps,
                    hideOtherApps: item.hideOthersOnLaunch,
                    hides: item.toggleHideIfFrontmost,
                    launchArguments: ""
                )
                return LaunchyEntry(appData: appData, url: urlString)
            } else {
                return LaunchyEntry(appData: nil, url: urlString)
            }
        }

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(entries)
    }

    private static func convertLaunchyEntry(_ entry: LaunchyEntry) -> RadialWheelItem? {
        let trimmedURL = entry.url.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedURL.contains("\0"),
              let parsed = URL(string: trimmedURL),
              parsed.isFileURL else {
            return nil
        }

        let hadTrailingSlash = trimmedURL.hasSuffix("/")
        let rawPath = parsed.path
        guard rawPath.hasPrefix("/"),
              !rawPath.contains("\0"),
              !rawPath.split(separator: "/").contains("..") else {
            return nil
        }
        var cleanPath = (rawPath as NSString).standardizingPath
        if cleanPath.count > 1 && cleanPath.hasSuffix("/") {
            cleanPath.removeLast()
        }
        guard !cleanPath.isEmpty, cleanPath.hasPrefix("/") else { return nil }

        let bundleId = entry.appData?.bundleId?.trimmingCharacters(in: .whitespacesAndNewlines)
        let nonEmptyBundleId = (bundleId?.isEmpty == false) ? bundleId : nil
        let isApp = (entry.appData != nil) || cleanPath.lowercased().hasSuffix(".app")

        let kind: RadialWheelItemKind
        if isApp {
            kind = .application
        } else {
            var isDir: ObjCBool = false
            if FileManager.default.fileExists(atPath: cleanPath, isDirectory: &isDir) {
                kind = isDir.boolValue ? .folder : .file
            } else {
                kind = hadTrailingSlash ? .folder : .file
            }
        }

        let fileURL = URL(fileURLWithPath: cleanPath)
        let displayName: String
        if kind == .application {
            if let bundle = Bundle(url: fileURL),
               let name = (bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
                ?? (bundle.object(forInfoDictionaryKey: "CFBundleName") as? String),
               !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                displayName = name
            } else {
                displayName = fileURL.deletingPathExtension().lastPathComponent
            }
        } else {
            let last = fileURL.lastPathComponent
            displayName = last.isEmpty ? cleanPath : last
        }

        return RadialWheelItem(
            kind: kind,
            displayName: displayName,
            bundleIdentifier: nonEmptyBundleId,
            path: cleanPath,
            hideOthersOnLaunch: entry.appData?.hideOtherApps ?? false,
            toggleHideIfFrontmost: entry.appData?.hides ?? false,
            activateAllWindows: entry.appData?.activateAllWindows ?? false,
            excludeFromRunningApps: entry.appData?.excludeFromRunningApps ?? false
        )
    }

    private static func sanitizeImportedItems(_ items: [RadialWheelItem]) -> [RadialWheelItem] {
        var result: [RadialWheelItem] = []
        var seenKeys = Set<String>()

        for item in items {
            var copy = item
            copy.displayName = String(item.displayName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(ConfigStore.maxStringLength))
            if let bid = item.bundleIdentifier {
                let clean = String(bid.trimmingCharacters(in: .whitespacesAndNewlines).prefix(ConfigStore.maxStringLength))
                copy.bundleIdentifier = clean.isEmpty ? nil : clean
            }
            if let path = item.path {
                let clean = String(path.trimmingCharacters(in: .whitespacesAndNewlines).prefix(ConfigStore.maxStringLength))
                copy.path = clean.isEmpty ? nil : clean
            }
            guard !copy.displayName.isEmpty, copy.bundleIdentifier != nil || copy.path != nil else {
                continue
            }
            let dedupKey = (copy.bundleIdentifier?.lowercased() ?? "") + "|" + (copy.path ?? "")
            guard seenKeys.insert(dedupKey).inserted else { continue }
            result.append(copy)
            if result.count >= RadialLauncherConfig.maxItemsCount {
                break
            }
        }
        return result
    }
}
