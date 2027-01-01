import Foundation

/// Konfigürasyon okuma / içe aktarma sırasında oluşan güvenlik ve boyut sınır hataları.
public enum ConfigStoreError: Error, Equatable, Sendable, LocalizedError {
    case fileNotRegular
    case fileTooLarge(maxBytes: Int)

    public var errorDescription: String? {
        switch self {
        case .fileNotRegular:
            return L10n.text(.errorConfigNotRegularFile)
        case .fileTooLarge:
            return L10n.text(.errorConfigFileTooLarge)
        }
    }
}

/// Uygulama ayarlarını ~/Library/Application Support/SideClick/config.json dosyasında kalıcı olarak saklar.
public final class ConfigStore: @unchecked Sendable {
    public static let maxConfigFileBytes: Int = 1_048_576 // 1 MiB
    public static let maxMappingsCount: Int = 256
    public static let maxExceptionsCount: Int = 256
    public static let maxStringLength: Int = 512

    public let fileURL: URL

    private let stateLock = NSLock()
    private var lastCorruptBackupURLStorage: URL?

    /// En son `load()` çağrısı bozuk bir ayar dosyasını yedeklediyse yedek dosyanın konumunu döndürür.
    public var lastCorruptBackupURL: URL? {
        get {
            stateLock.lock()
            let current = lastCorruptBackupURLStorage
            stateLock.unlock()
            return current
        }
        set {
            stateLock.lock()
            lastCorruptBackupURLStorage = newValue
            stateLock.unlock()
        }
    }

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

    /// Bozuk konfigürasyon dosyası için aynı dizinde zaman damgalı yedek dosya URL'si üretir
    /// (örn. `config.corrupt.2026-12-18T22-15-00Z.json`).
    public static func corruptBackupURL(for configURL: URL, date: Date = Date()) -> URL {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .iso8601)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd'T'HH-mm-ss'Z'"
        let timestamp = formatter.string(from: date)

        let directory = configURL.deletingLastPathComponent()
        let ext = configURL.pathExtension.isEmpty ? "json" : configURL.pathExtension
        let stem = configURL.deletingPathExtension().lastPathComponent
        return directory.appendingPathComponent("\(stem).corrupt.\(timestamp).\(ext)")
    }

    /// Yalnızca düzenli dosyaları (regular file) ve izin verilen boyut sınırını aşmayan veriyi okur.
    public func readBoundedData(from url: URL, maxBytes: Int = ConfigStore.maxConfigFileBytes) throws -> Data {
        let values = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
        guard values.isSymbolicLink != true, values.isRegularFile == true else {
            throw ConfigStoreError.fileNotRegular
        }
        if let fileSize = values.fileSize, fileSize > maxBytes {
            throw ConfigStoreError.fileTooLarge(maxBytes: maxBytes)
        }

        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        let data = try handle.read(upToCount: maxBytes + 1) ?? Data()
        if data.count > maxBytes {
            throw ConfigStoreError.fileTooLarge(maxBytes: maxBytes)
        }
        return data
    }

    public func load() -> AppConfig {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            lastCorruptBackupURL = nil
            let defaultConfig = AppConfig()
            try? save(defaultConfig)
            return defaultConfig
        }

        do {
            let data = try readBoundedData(from: fileURL)
            let decoder = JSONDecoder()
            var config = try decoder.decode(AppConfig.self, from: data)
            let needsMigration = config.schemaVersion < AppConfig.currentSchemaVersion
            if needsMigration {
                config.schemaVersion = AppConfig.currentSchemaVersion
            }
            let sanitized = Self.sanitize(config)
            if needsMigration || sanitized != config {
                try? save(sanitized)
            }
            lastCorruptBackupURL = nil
            return sanitized
        } catch {
            let defaultConfig = AppConfig()
            if let backupURL = backupCorruptConfigFile() {
                lastCorruptBackupURL = backupURL
                try? save(defaultConfig)
            } else {
                lastCorruptBackupURL = nil
            }
            return defaultConfig
        }
    }

    /// Bozuk dosyayı varsayılan ayarlara dönmeden önce güvenle yedekler; mevcut yedeklerin üzerine yazmaz.
    private func backupCorruptConfigFile(date: Date = Date()) -> URL? {
        let fm = FileManager.default
        guard let values = try? fileURL.resourceValues(forKeys: [.isRegularFileKey]),
              values.isRegularFile == true else {
            return nil
        }

        let baseBackupURL = Self.corruptBackupURL(for: fileURL, date: date)
        var targetURL = baseBackupURL
        var suffix = 1
        while fm.fileExists(atPath: targetURL.path) {
            let ext = baseBackupURL.pathExtension
            let stem = baseBackupURL.deletingPathExtension().lastPathComponent
            let directory = baseBackupURL.deletingLastPathComponent()
            targetURL = directory.appendingPathComponent("\(stem)-\(suffix).\(ext)")
            suffix += 1
        }

        do {
            try fm.moveItem(at: fileURL, to: targetURL)
            return targetURL
        } catch {
            do {
                try fm.copyItem(at: fileURL, to: targetURL)
                return targetURL
            } catch {
                return nil
            }
        }
    }

    public func save(_ config: AppConfig) throws {
        let directory = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let data = try Self.encodedForStorage(config)
        try data.write(to: fileURL, options: [.atomic])
    }

    public func exportData(for config: AppConfig) throws -> Data {
        try Self.encodedForStorage(config)
    }

    /// `save(_:)` çağrısının diske yazdığı baytları üretir; boyut denetimleri de aynı çıktıyı ölçer.
    static func encodedForStorage(_ config: AppConfig) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(sanitize(config))
    }

    public func importConfig(from data: Data) throws -> AppConfig {
        guard data.count <= Self.maxConfigFileBytes else {
            throw ConfigStoreError.fileTooLarge(maxBytes: Self.maxConfigFileBytes)
        }

        let decoder = JSONDecoder()
        var decoded = try decoder.decode(AppConfig.self, from: data)
        decoded.schemaVersion = AppConfig.currentSchemaVersion
        // Gizlilik onayı yereldir: dışarıdan içe aktarılan ayarlar pano geçmişini, otomatik yapıştırmayı
        // veya İndirilenler izlemeyi kullanıcının açık onayı olmadan etkinleştiremez.
        decoded.appWheelDynamicModes.clipboardRingEnabled = false
        decoded.appWheelDynamicModes.clipboardAutoPaste = false
        decoded.appWheelDynamicModes.downloadsRingEnabled = false
        decoded.menuBarShowItemsOnHover = false
        decoded.textBar.isEnabled = false
        decoded.textBar.allowOnlineActions = false
        decoded.cmdTab.isEnabled = false
        decoded.cmdTab.nativeMode = .off
        decoded.cmdTab.screenRecordingSkipped = false
        decoded.protectionIndicator.isEnabled = false
        decoded.cmdTab.appearance.searchBrowserTabs = false
        DockPreviewConfigSanitizer.resetUntrustedConsentFlags(&decoded.dockPreview)
        WindowManagerConfigSanitizer.resetUntrustedConsentFlags(&decoded.windowManager)
        return Self.sanitize(decoded)
    }

    /// Güvenilmez veya bozulmuş JSON verilerinden gelen sayısal alanları, koleksiyon boyutlarını ve metinleri güvenli aralıklara sınırlar.
    public static func sanitize(_ config: AppConfig) -> AppConfig {
        var result = config

        // Tema sayısal sınırları
        result.theme.glassIntensity = clampFinite(result.theme.glassIntensity, to: 0.2...1.0, default: 0.65)

        // Kaydırma fiziği sınırları
        result.scroll.step = clampFinite(result.scroll.step, to: 10.0...100.0, default: ScrollPreset.iphoneWeighted.step)
        result.scroll.speed = clampFinite(result.scroll.speed, to: 1.0...10.0, default: ScrollPreset.iphoneWeighted.speed)
        result.scroll.duration = clampFinite(result.scroll.duration, to: 0.5...5.0, default: ScrollPreset.iphoneWeighted.duration)
        result.scroll.dashMultiplier = clampFinite(result.scroll.dashMultiplier, to: 1.5...8.0, default: 3.0)

        // Kısayol listesi: sol (0) ve sağ (1) tıkı temizle, koleksiyon sayısını, not uzunluğunu sınırla
        // ve aynı tetikleyiciye sahip birden fazla aktif kural varsa yalnızca ilkini aktif bırak.
        var seenActiveTriggers = Set<MouseTrigger>()
        result.mappings = result.mappings
            .filter { MouseButtonLabel.isRemappable($0.trigger.buttonNumber) }
            .prefix(Self.maxMappingsCount)
            .map { mapping in
                var copy = mapping
                copy.note = truncateString(copy.note, maxLength: Self.maxStringLength)
                if copy.isEnabled {
                    if !seenActiveTriggers.insert(copy.trigger).inserted {
                        copy.isEnabled = false
                    }
                }
                return copy
            }

        // İstisna listesi: bundleIdentifier tekilleştir, sayıyı ve özel fizik/metin alanlarını sınırla.
        var seenBundleIDs = Set<String>()
        var sanitizedApps: [AppException] = []
        sanitizedApps.reserveCapacity(min(result.exceptions.apps.count, Self.maxExceptionsCount))
        for app in result.exceptions.apps {
            let cleanBundleID = truncateString(
                app.bundleIdentifier.trimmingCharacters(in: .whitespacesAndNewlines),
                maxLength: Self.maxStringLength
            )
            guard !cleanBundleID.isEmpty, seenBundleIDs.insert(cleanBundleID).inserted else {
                continue
            }
            var copy = app
            copy.bundleIdentifier = cleanBundleID
            copy.appName = truncateString(app.appName, maxLength: Self.maxStringLength)
            if let path = copy.appPath {
                copy.appPath = truncateString(path, maxLength: Self.maxStringLength)
            }
            if let customStep = copy.customStep {
                copy.customStep = clampFinite(customStep, to: 10.0...100.0, default: 35.0)
            }
            if let customSpeed = copy.customSpeed {
                copy.customSpeed = clampFinite(customSpeed, to: 1.0...10.0, default: 3.0)
            }
            if let customDuration = copy.customDuration {
                copy.customDuration = clampFinite(customDuration, to: 0.5...5.0, default: 2.2)
            }
            sanitizedApps.append(copy)
            if sanitizedApps.count >= Self.maxExceptionsCount {
                break
            }
        }
        result.exceptions.apps = sanitizedApps

        // Global duraklatma kısayolu güvenlik filtresi: modifiersız tek tuşların global olarak ele geçirilmesini engelle.
        if let hotkey = result.pauseHotkey {
            let normalized = KeyCombo(
                keyCode: hotkey.keyCode,
                modifiers: hotkey.modifiers.intersection(.allSupported)
            )
            result.pauseHotkey = GlobalHotkeyManager.isValidGlobalHotkey(normalized) ? normalized : nil
        }

        // Radyal Uygulama Tekerleği (App Wheel) sayısal sınırlar, tetikleyici ve öğe sanitizasyonu.
        result.radialLauncher.diameter = clampFinite(
            result.radialLauncher.diameter,
            to: 220.0...420.0,
            default: RadialLauncherConfig.defaultDiameter
        )
        result.radialLauncher.ringThickness = clampFinite(
            result.radialLauncher.ringThickness,
            to: 56.0...120.0,
            default: RadialLauncherConfig.defaultRingThickness
        )
        result.radialLauncher.iconSize = clampFinite(
            result.radialLauncher.iconSize,
            to: 32.0...64.0,
            default: RadialLauncherConfig.defaultIconSize
        )
        result.radialLauncher.selectionTolerance = clampFinite(
            result.radialLauncher.selectionTolerance,
            to: 0.0...360.0,
            default: RadialLauncherConfig.defaultSelectionTolerance
        )
        result.radialLauncher.hapticIntensity = clampFinite(
            result.radialLauncher.hapticIntensity,
            to: 0.0...1.0,
            default: RadialLauncherConfig.defaultHapticIntensity
        )
        if case .keyCombo(let combo) = result.radialLauncher.trigger {
            let normalized = KeyCombo(
                keyCode: combo.keyCode,
                modifiers: combo.modifiers.intersection(.allSupported)
            )
            result.radialLauncher.trigger = GlobalHotkeyManager.isValidGlobalHotkey(normalized)
                ? .keyCombo(normalized)
                : .fnKey
        }
        var sanitizedWheelItems: [RadialWheelItem] = []
        sanitizedWheelItems.reserveCapacity(min(result.radialLauncher.items.count, RadialLauncherConfig.maxItemsCount))
        for item in result.radialLauncher.items {
            var copy = item
            copy.displayName = truncateString(
                item.displayName.trimmingCharacters(in: .whitespacesAndNewlines),
                maxLength: Self.maxStringLength
            )
            if let bid = item.bundleIdentifier {
                let clean = truncateString(bid.trimmingCharacters(in: .whitespacesAndNewlines), maxLength: Self.maxStringLength)
                copy.bundleIdentifier = clean.isEmpty ? nil : clean
            }
            if let path = item.path {
                let clean = truncateString(path.trimmingCharacters(in: .whitespacesAndNewlines), maxLength: Self.maxStringLength)
                copy.path = clean.isEmpty ? nil : clean
            }
            guard !copy.displayName.isEmpty, copy.bundleIdentifier != nil || copy.path != nil else {
                continue
            }
            sanitizedWheelItems.append(copy)
            if sanitizedWheelItems.count >= RadialLauncherConfig.maxItemsCount {
                break
            }
        }
        result.radialLauncher.items = sanitizedWheelItems

        // Hover-to-Focus & Dinamik App Wheel modları sanitizasyonu.
        result.hoverToFocus.delayMs = min(
            max(result.hoverToFocus.delayMs, HoverToFocusConfig.minDelayMs),
            HoverToFocusConfig.maxDelayMs
        )
        var seenExcluded = Set<String>()
        var cleanExcluded: [String] = []
        for rawBid in result.hoverToFocus.excludedBundleIds {
            let clean = truncateString(rawBid.trimmingCharacters(in: .whitespacesAndNewlines), maxLength: Self.maxStringLength)
            guard !clean.isEmpty, seenExcluded.insert(clean.lowercased()).inserted else { continue }
            cleanExcluded.append(clean)
            if cleanExcluded.count >= Self.maxExceptionsCount { break }
        }
        result.hoverToFocus.excludedBundleIds = cleanExcluded

        result.appWheelDynamicModes.clipboardMaxItems = min(
            max(result.appWheelDynamicModes.clipboardMaxItems, AppWheelDynamicModesConfig.minItems),
            AppWheelDynamicModesConfig.maxItems
        )
        result.appWheelDynamicModes.downloadsMaxItems = min(
            max(result.appWheelDynamicModes.downloadsMaxItems, AppWheelDynamicModesConfig.minItems),
            AppWheelDynamicModesConfig.maxItems
        )
        if result.radialLauncher.sourceMode == .clipboard && !result.appWheelDynamicModes.clipboardRingEnabled {
            result.radialLauncher.sourceMode = .customItems
        }
        if result.radialLauncher.sourceMode == .downloads && !result.appWheelDynamicModes.downloadsRingEnabled {
            result.radialLauncher.sourceMode = .customItems
        }

        result.textBar = TextBarSanitizer.sanitize(result.textBar)
        result.cmdTab = CmdTabConfigSanitizer.sanitize(result.cmdTab)
        result.dockPreview = DockPreviewConfigSanitizer.sanitize(result.dockPreview)
        result.windowManager = WindowManagerConfigSanitizer.sanitize(result.windowManager)

        return result
    }

    public static func clampFinite(_ value: Double, to range: ClosedRange<Double>, default fallback: Double) -> Double {
        guard value.isFinite else { return fallback }
        return min(max(value, range.lowerBound), range.upperBound)
    }

    private static func truncateString(_ value: String, maxLength: Int) -> String {
        guard value.count > maxLength else { return value }
        return String(value.prefix(maxLength))
    }
}
