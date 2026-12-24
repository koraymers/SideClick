import Foundation

/// Uygulama istisna listesinin çalışma modu (Mos Blacklist / Whitelist modeli).
public enum ExceptionListMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case blacklist
    case whitelist

    public var id: String { rawValue }

    public var title: String {
        localizedTitle(language: AppLanguage.current)
    }

    public func localizedTitle(language: AppLanguage) -> String {
        switch self {
        case .blacklist: return L10n.text(.exceptionsBlacklistTitle, language: language)
        case .whitelist: return L10n.text(.exceptionsWhitelistTitle, language: language)
        }
    }

    public var description: String {
        localizedDescription(language: AppLanguage.current)
    }

    public func localizedDescription(language: AppLanguage) -> String {
        switch self {
        case .blacklist: return L10n.text(.exceptionsBlacklistDesc, language: language)
        case .whitelist: return L10n.text(.exceptionsWhitelistDesc, language: language)
        }
    }
}

/// Tek bir uygulama için kaydırma, fare butonu ve otomatik odaklama istisna kuralı.
public struct AppException: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var bundleIdentifier: String
    public var appName: String
    public var appPath: String?

    public var smoothScrollEnabled: Bool
    public var reverseScrollEnabled: Bool
    public var buttonRemappingEnabled: Bool
    public var hoverToFocusEnabled: Bool
    public var textBarEnabled: Bool

    public var customStep: Double?
    public var customSpeed: Double?
    public var customDuration: Double?

    public init(
        id: UUID = UUID(),
        bundleIdentifier: String,
        appName: String,
        appPath: String? = nil,
        smoothScrollEnabled: Bool = false,
        reverseScrollEnabled: Bool = true,
        buttonRemappingEnabled: Bool = true,
        hoverToFocusEnabled: Bool = true,
        textBarEnabled: Bool = true,
        customStep: Double? = nil,
        customSpeed: Double? = nil,
        customDuration: Double? = nil
    ) {
        self.id = id
        self.bundleIdentifier = bundleIdentifier
        self.appName = appName
        self.appPath = appPath
        self.smoothScrollEnabled = smoothScrollEnabled
        self.reverseScrollEnabled = reverseScrollEnabled
        self.buttonRemappingEnabled = buttonRemappingEnabled
        self.hoverToFocusEnabled = hoverToFocusEnabled
        self.textBarEnabled = textBarEnabled
        self.customStep = customStep
        self.customSpeed = customSpeed
        self.customDuration = customDuration
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case bundleIdentifier
        case appName
        case appPath
        case smoothScrollEnabled
        case reverseScrollEnabled
        case buttonRemappingEnabled
        case hoverToFocusEnabled
        case textBarEnabled
        case customStep
        case customSpeed
        case customDuration
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.bundleIdentifier = try c.decode(String.self, forKey: .bundleIdentifier)
        self.appName = try c.decode(String.self, forKey: .appName)
        self.appPath = try c.decodeIfPresent(String.self, forKey: .appPath)
        self.smoothScrollEnabled = try c.decodeIfPresent(Bool.self, forKey: .smoothScrollEnabled) ?? false
        self.reverseScrollEnabled = try c.decodeIfPresent(Bool.self, forKey: .reverseScrollEnabled) ?? true
        self.buttonRemappingEnabled = try c.decodeIfPresent(Bool.self, forKey: .buttonRemappingEnabled) ?? true
        self.hoverToFocusEnabled = try c.decodeIfPresent(Bool.self, forKey: .hoverToFocusEnabled) ?? true
        self.textBarEnabled = try c.decodeIfPresent(Bool.self, forKey: .textBarEnabled) ?? true
        self.customStep = try c.decodeIfPresent(Double.self, forKey: .customStep)
        self.customSpeed = try c.decodeIfPresent(Double.self, forKey: .customSpeed)
        self.customDuration = try c.decodeIfPresent(Double.self, forKey: .customDuration)
    }
}

/// Tüm uygulama bazlı istisnaları ve çalışma modunu tutar.
public struct ExceptionConfig: Codable, Equatable, Sendable {
    public var mode: ExceptionListMode
    public var apps: [AppException]

    public init(mode: ExceptionListMode = .blacklist, apps: [AppException] = []) {
        self.mode = mode
        self.apps = apps
    }
}

/// Belirli bir ön plan uygulaması için çözümlenmiş etkin ayarlar.
public struct EffectiveAppPolicy: Equatable, Sendable {
    public let buttonRemappingEnabled: Bool
    public let smoothScrollEnabled: Bool
    public let reverseScrollEnabled: Bool
    public let reverseHorizontalEnabled: Bool
    public let blockHorizontalEnabled: Bool
    public let hoverToFocusEnabled: Bool
    public let step: Double
    public let speed: Double
    public let duration: Double
    public let matchedExceptionName: String?

    public init(
        buttonRemappingEnabled: Bool,
        smoothScrollEnabled: Bool,
        reverseScrollEnabled: Bool,
        reverseHorizontalEnabled: Bool,
        blockHorizontalEnabled: Bool,
        hoverToFocusEnabled: Bool = true,
        step: Double,
        speed: Double,
        duration: Double,
        matchedExceptionName: String?
    ) {
        self.buttonRemappingEnabled = buttonRemappingEnabled
        self.smoothScrollEnabled = smoothScrollEnabled
        self.reverseScrollEnabled = reverseScrollEnabled
        self.reverseHorizontalEnabled = reverseHorizontalEnabled
        self.blockHorizontalEnabled = blockHorizontalEnabled
        self.hoverToFocusEnabled = hoverToFocusEnabled
        self.step = step
        self.speed = speed
        self.duration = duration
        self.matchedExceptionName = matchedExceptionName
    }

    public static func resolve(
        bundleIdentifier: String?,
        config: AppConfig
    ) -> EffectiveAppPolicy {
        let baseScroll = config.scroll
        let baseHover = config.hoverToFocus.enabled
        let matched = bundleIdentifier.flatMap { bid in
            config.exceptions.apps.first { $0.bundleIdentifier == bid }
        }

        switch config.exceptions.mode {
        case .blacklist:
            if let ex = matched {
                return EffectiveAppPolicy(
                    buttonRemappingEnabled: !config.isPaused && ex.buttonRemappingEnabled,
                    smoothScrollEnabled: !config.isPaused && baseScroll.smoothScrollEnabled && ex.smoothScrollEnabled,
                    reverseScrollEnabled: !config.isPaused && baseScroll.reverseScrollEnabled && ex.reverseScrollEnabled,
                    reverseHorizontalEnabled: !config.isPaused && baseScroll.reverseHorizontalEnabled && ex.reverseScrollEnabled,
                    blockHorizontalEnabled: !config.isPaused && baseScroll.blockHorizontalEnabled,
                    hoverToFocusEnabled: !config.isPaused && baseHover && ex.hoverToFocusEnabled,
                    step: ex.customStep ?? baseScroll.step,
                    speed: ex.customSpeed ?? baseScroll.speed,
                    duration: ex.customDuration ?? baseScroll.duration,
                    matchedExceptionName: ex.appName
                )
            } else {
                return EffectiveAppPolicy(
                    buttonRemappingEnabled: !config.isPaused,
                    smoothScrollEnabled: !config.isPaused && baseScroll.smoothScrollEnabled,
                    reverseScrollEnabled: !config.isPaused && baseScroll.reverseScrollEnabled,
                    reverseHorizontalEnabled: !config.isPaused && baseScroll.reverseHorizontalEnabled,
                    blockHorizontalEnabled: !config.isPaused && baseScroll.blockHorizontalEnabled,
                    hoverToFocusEnabled: !config.isPaused && baseHover,
                    step: baseScroll.step,
                    speed: baseScroll.speed,
                    duration: baseScroll.duration,
                    matchedExceptionName: nil
                )
            }

        case .whitelist:
            if let ex = matched {
                return EffectiveAppPolicy(
                    buttonRemappingEnabled: !config.isPaused && ex.buttonRemappingEnabled,
                    smoothScrollEnabled: !config.isPaused && baseScroll.smoothScrollEnabled && ex.smoothScrollEnabled,
                    reverseScrollEnabled: !config.isPaused && baseScroll.reverseScrollEnabled && ex.reverseScrollEnabled,
                    reverseHorizontalEnabled: !config.isPaused && baseScroll.reverseHorizontalEnabled && ex.reverseScrollEnabled,
                    blockHorizontalEnabled: !config.isPaused && baseScroll.blockHorizontalEnabled,
                    hoverToFocusEnabled: !config.isPaused && baseHover && ex.hoverToFocusEnabled,
                    step: ex.customStep ?? baseScroll.step,
                    speed: ex.customSpeed ?? baseScroll.speed,
                    duration: ex.customDuration ?? baseScroll.duration,
                    matchedExceptionName: ex.appName
                )
            } else {
                return EffectiveAppPolicy(
                    buttonRemappingEnabled: false,
                    smoothScrollEnabled: false,
                    reverseScrollEnabled: false,
                    reverseHorizontalEnabled: false,
                    blockHorizontalEnabled: false,
                    hoverToFocusEnabled: false,
                    step: baseScroll.step,
                    speed: baseScroll.speed,
                    duration: baseScroll.duration,
                    matchedExceptionName: nil
                )
            }
        }
    }
}
