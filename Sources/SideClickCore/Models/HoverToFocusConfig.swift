import Foundation

/// İmleç odaklı otomatik pencere odaklama çalışma modu.
public enum HoverToFocusMode: String, Codable, CaseIterable, Identifiable, Sendable {
    /// Yalnızca arka plandaki pencere üzerinde kaydırma (scroll) yapıldığında odakla.
    case onScroll
    /// İmleç arka plandaki pencere üzerinde belirlenen süre (`delayMs`) beklediğinde odakla.
    case onHover

    public var id: String { rawValue }

    public var title: String {
        localizedTitle(language: AppLanguage.current)
    }

    public func localizedTitle(language: AppLanguage) -> String {
        switch self {
        case .onScroll: return L10n.text(.hoverFocusModeOnScroll, language: language)
        case .onHover: return L10n.text(.hoverFocusModeOnHover, language: language)
        }
    }

    public var modeDescription: String {
        localizedDescription(language: AppLanguage.current)
    }

    public func localizedDescription(language: AppLanguage) -> String {
        switch self {
        case .onScroll: return L10n.text(.hoverFocusModeOnScrollDesc, language: language)
        case .onHover: return L10n.text(.hoverFocusModeOnHoverDesc, language: language)
        }
    }
}

/// Hover-to-Focus (Auto-Raise) kalıcı yapılandırması.
public struct HoverToFocusConfig: Codable, Equatable, Sendable {
    public static let minDelayMs: Int = 150
    public static let maxDelayMs: Int = 1000
    public static let defaultDelayMs: Int = 300

    public var enabled: Bool
    public var mode: HoverToFocusMode
    public var delayMs: Int
    public var raiseWindow: Bool
    public var excludedBundleIds: [String]

    public init(
        enabled: Bool = false,
        mode: HoverToFocusMode = .onScroll,
        delayMs: Int = HoverToFocusConfig.defaultDelayMs,
        raiseWindow: Bool = true,
        excludedBundleIds: [String] = []
    ) {
        self.enabled = enabled
        self.mode = mode
        self.delayMs = delayMs
        self.raiseWindow = raiseWindow
        self.excludedBundleIds = excludedBundleIds
    }

    private enum CodingKeys: String, CodingKey {
        case enabled
        case mode
        case delayMs
        case raiseWindow
        case excludedBundleIds
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? false
        self.mode = try c.decodeIfPresent(HoverToFocusMode.self, forKey: .mode) ?? .onScroll
        self.delayMs = try c.decodeIfPresent(Int.self, forKey: .delayMs) ?? Self.defaultDelayMs
        self.raiseWindow = try c.decodeIfPresent(Bool.self, forKey: .raiseWindow) ?? true
        self.excludedBundleIds = try c.decodeIfPresent([String].self, forKey: .excludedBundleIds) ?? []
    }
}

/// App Wheel Dinamik Pano (Clipboard) ve Son İndirilenler (Downloads) halkası ayarları.
public struct AppWheelDynamicModesConfig: Codable, Equatable, Sendable {
    public static let defaultMaxItems: Int = 8
    public static let minItems: Int = 1
    public static let maxItems: Int = 16

    public var clipboardRingEnabled: Bool
    public var clipboardAutoPaste: Bool
    public var clipboardMaxItems: Int
    /// Kullanıcı tercihine göre varsayılan kapalı gelir; açıldığında ~/Downloads izni istenir.
    public var downloadsRingEnabled: Bool
    public var downloadsMaxItems: Int

    public init(
        clipboardRingEnabled: Bool = false,
        clipboardAutoPaste: Bool = false,
        clipboardMaxItems: Int = AppWheelDynamicModesConfig.defaultMaxItems,
        downloadsRingEnabled: Bool = false,
        downloadsMaxItems: Int = AppWheelDynamicModesConfig.defaultMaxItems
    ) {
        self.clipboardRingEnabled = clipboardRingEnabled
        self.clipboardAutoPaste = clipboardAutoPaste
        self.clipboardMaxItems = clipboardMaxItems
        self.downloadsRingEnabled = downloadsRingEnabled
        self.downloadsMaxItems = downloadsMaxItems
    }

    private enum CodingKeys: String, CodingKey {
        case clipboardRingEnabled
        case clipboardAutoPaste
        case clipboardMaxItems
        case downloadsRingEnabled
        case downloadsMaxItems
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.clipboardRingEnabled = try c.decodeIfPresent(Bool.self, forKey: .clipboardRingEnabled) ?? false
        self.clipboardAutoPaste = try c.decodeIfPresent(Bool.self, forKey: .clipboardAutoPaste) ?? false
        self.clipboardMaxItems = try c.decodeIfPresent(Int.self, forKey: .clipboardMaxItems) ?? Self.defaultMaxItems
        self.downloadsRingEnabled = try c.decodeIfPresent(Bool.self, forKey: .downloadsRingEnabled) ?? false
        self.downloadsMaxItems = try c.decodeIfPresent(Int.self, forKey: .downloadsMaxItems) ?? Self.defaultMaxItems
    }
}
