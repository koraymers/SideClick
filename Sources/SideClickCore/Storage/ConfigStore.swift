import Foundation

/// Uygulama ayarlarını ~/Library/Application Support/SideClick/config.json dosyasında kalıcı olarak saklar.
public final class ConfigStore: Sendable {
    public let fileURL: URL

    public init(fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
            self.fileURL = appSupport
                .appendingPathComponent("SideClick", isDirectory: true)
                .appendingPathComponent("config.json")
        }
    }

    public func load() -> AppConfig {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            let defaultConfig = AppConfig()
            try? save(defaultConfig)
            return defaultConfig
        }

        do {
            let data = try Data(contentsOf: fileURL)
            let decoder = JSONDecoder()
            var config = try decoder.decode(AppConfig.self, from: data)
            if config.schemaVersion < AppConfig.currentSchemaVersion {
                config.schemaVersion = AppConfig.currentSchemaVersion
                try? save(config)
            }
            return config
        } catch {
            return AppConfig()
        }
    }

    public func save(_ config: AppConfig) throws {
        let directory = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(config)
        try data.write(to: fileURL, options: [.atomic])
    }

    public func exportData(for config: AppConfig) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(config)
    }

    public func importConfig(from data: Data) throws -> AppConfig {
        let decoder = JSONDecoder()
        var decoded = try decoder.decode(AppConfig.self, from: data)
        decoded.schemaVersion = AppConfig.currentSchemaVersion
        // Güvenlik filtresi: sol (0) veya sağ (1) tık içeren bozuk dışa aktarımları temizle.
        decoded.mappings = decoded.mappings.filter { MouseButtonLabel.isRemappable($0.trigger.buttonNumber) }
        return decoded
    }
}
