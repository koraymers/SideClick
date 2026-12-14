import Carbon.HIToolbox
import Foundation

/// Tekerlek içindeki öğenin türü: Uygulama, Klasör veya Dosya.
public enum RadialWheelItemKind: String, Codable, CaseIterable, Equatable, Sendable {
    case application
    case folder
    case file
}

/// Tekerleğin fade-in açılış animasyonu hızı (Hızlı / Orta / Yavaş).
public enum RadialAnimationSpeed: String, Codable, CaseIterable, Identifiable, Sendable {
    case fast
    case medium
    case slow

    public var id: String { rawValue }

    /// NSAnimationContext fade-in süresi (saniye).
    public var durationSeconds: Double {
        switch self {
        case .fast: return 0.08
        case .medium: return 0.18
        case .slow: return 0.34
        }
    }

    public var title: String {
        localizedTitle(language: AppLanguage.current)
    }

    public func localizedTitle(language: AppLanguage) -> String {
        switch self {
        case .fast: return L10n.text(.wheelAnimSpeedFast, language: language)
        case .medium: return L10n.text(.wheelAnimSpeedMedium, language: language)
        case .slow: return L10n.text(.wheelAnimSpeedSlow, language: language)
        }
    }
}

/// Dokunsal (Force Touch) geri bildirim yoğunluğu hazır seviyeleri (Az / Orta / Çok).
public enum RadialHapticPreset: String, Codable, CaseIterable, Identifiable, Sendable {
    case light
    case medium
    case strong

    public var id: String { rawValue }

    public var intensity: Double {
        switch self {
        case .light: return 0.25
        case .medium: return 0.60
        case .strong: return 0.95
        }
    }

    public var title: String {
        localizedTitle(language: AppLanguage.current)
    }

    public func localizedTitle(language: AppLanguage) -> String {
        switch self {
        case .light: return L10n.text(.wheelHapticLight, language: language)
        case .medium: return L10n.text(.wheelHapticMedium, language: language)
        case .strong: return L10n.text(.wheelHapticStrong, language: language)
        }
    }

    public func matches(_ value: Double) -> Bool {
        abs(value - intensity) <= 0.08
    }
}

/// Yoğunluk değerini macOS Force Touch dokunsal adımına eşleyen saf çözümleyici.
public enum RadialHapticStep: Equatable, Sendable {
    case none
    case light
    case medium
    case strong
    case maximum

    public static func resolve(intensity: Double, enabled: Bool) -> RadialHapticStep {
        guard enabled, intensity.isFinite, intensity > 0.0 else {
            return .none
        }
        let clamped = min(max(intensity, 0.0), 1.0)
        switch clamped {
        case ...0.38: return .light
        case ...0.72: return .medium
        case ...0.89: return .strong
        default: return .maximum
        }
    }
}

/// Tekerlek boyut ve kalınlık için hazır önayarlar (Tiny → XLarge).
public enum RadialWheelSizePreset: String, Codable, CaseIterable, Identifiable, Sendable {
    case tiny
    case small
    case medium
    case large
    case xlarge

    public var id: String { rawValue }

    public var diameter: Double {
        switch self {
        case .tiny: return 220.0
        case .small: return 260.0
        case .medium: return 310.0
        case .large: return 360.0
        case .xlarge: return 400.0
        }
    }

    public var ringThickness: Double {
        switch self {
        case .tiny: return 56.0
        case .small: return 70.0
        case .medium: return 86.0
        case .large: return 102.0
        case .xlarge: return 120.0
        }
    }

    public var iconSize: Double {
        switch self {
        case .tiny: return 32.0
        case .small: return 40.0
        case .medium: return 48.0
        case .large: return 56.0
        case .xlarge: return 64.0
        }
    }

    public var title: String {
        localizedTitle(language: AppLanguage.current)
    }

    public func localizedTitle(language: AppLanguage) -> String {
        switch self {
        case .tiny: return L10n.text(.wheelSizeTiny, language: language)
        case .small: return L10n.text(.wheelSizeSmall, language: language)
        case .medium: return L10n.text(.wheelSizeMedium, language: language)
        case .large: return L10n.text(.wheelSizeLarge, language: language)
        case .xlarge: return L10n.text(.wheelSizeXLarge, language: language)
        }
    }

    public func apply(to config: inout RadialLauncherConfig) {
        config.diameter = diameter
        config.ringThickness = ringThickness
        config.iconSize = iconSize
    }

    public func matches(_ config: RadialLauncherConfig) -> Bool {
        abs(config.diameter - diameter) < 1.5
            && abs(config.ringThickness - ringThickness) < 1.5
            && abs(config.iconSize - iconSize) < 1.5
    }

    /// Kaydırıcıdaki piksel değerine karşılık gelen boyut sınıfını döndürür (Tiny / Small / Medium / Large / XLarge).
    public static func iconTier(for iconSize: Double) -> RadialWheelSizePreset {
        switch iconSize {
        case ..<36: return .tiny
        case 36..<44: return .small
        case 44..<52: return .medium
        case 52..<60: return .large
        default: return .xlarge
        }
    }
}

/// Radyal menüyü tetikleme yöntemi.
public enum RadialTriggerKind: Codable, Equatable, Sendable {
    /// Varsayılan: Mac klavyedeki Fn (Globe) tuşu (yalnızca flagsChanged üzerinden güvenli algılama).
    case fnKey
    /// Kullanıcı tanımlı klavye kombinasyonu (Carbon RegisterEventHotKey).
    case keyCombo(KeyCombo)
    /// Klavye tetikleyicisi kapalı (yalnızca fare tuşu veya menü çubuğundan açılır).
    case disabled

    public var isFnKey: Bool {
        if case .fnKey = self { return true }
        return false
    }

    public var customKeyCombo: KeyCombo? {
        if case .keyCombo(let combo) = self { return combo }
        return nil
    }

    public func displayTitle(language: AppLanguage = AppLanguage.current) -> String {
        switch self {
        case .fnKey:
            return "Fn (🌐)"
        case .keyCombo(let combo):
            return combo.displayTitle
        case .disabled:
            return L10n.text(.pauseHotkeyNotSet, language: language)
        }
    }
}

/// Tekerleğin basılı tutma veya aç/kapat çalışma davranışı.
public enum RadialActivationMode: String, Codable, CaseIterable, Identifiable, Sendable {
    /// Varsayılan: Tuşa basılı tutunca açılır, basılı tutulduğu sürece açık kalır, bırakınca seçili öğeyi açıp kapanır.
    case holdAndRelease
    /// Tuşa bir kez basınca açılır, seçim yapılınca veya Esc/tekrar basışla kapanır.
    case tapToToggle

    public var id: String { rawValue }

    public var title: String {
        localizedTitle(language: AppLanguage.current)
    }

    public func localizedTitle(language: AppLanguage) -> String {
        switch self {
        case .holdAndRelease: return L10n.text(.wheelModeHoldAndRelease, language: language)
        case .tapToToggle: return L10n.text(.wheelModeTapToToggle, language: language)
        }
    }
}

/// Tekerleğin göstereceği öğe kaynağı: Özel palet, çalışan uygulamalar, pano geçmişi veya son indirilenler.
public enum RadialWheelSourceMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case customItems
    case runningApps
    case clipboard
    case downloads

    public var id: String { rawValue }

    public var title: String {
        localizedTitle(language: AppLanguage.current)
    }

    public func localizedTitle(language: AppLanguage) -> String {
        switch self {
        case .customItems: return L10n.text(.wheelSourceCustom, language: language)
        case .runningApps: return L10n.text(.wheelSourceRunning, language: language)
        case .clipboard: return L10n.text(.wheelSourceClipboard, language: language)
        case .downloads: return L10n.text(.wheelSourceDownloads, language: language)
        }
    }

    public var sfSymbolName: String {
        switch self {
        case .customItems: return "dial.medium.fill"
        case .runningApps: return "square.grid.2x2.fill"
        case .clipboard: return "doc.on.clipboard.fill"
        case .downloads: return "arrow.down.circle.fill"
        }
    }

    /// Kullanıcının etkinleştirdiği dinamik halka ayarlarına göre döngüdeki aktif modları döndürür.
    public static func enabledModes(dynamicConfig: AppWheelDynamicModesConfig) -> [RadialWheelSourceMode] {
        var modes: [RadialWheelSourceMode] = [.customItems, .runningApps]
        if dynamicConfig.clipboardRingEnabled {
            modes.append(.clipboard)
        }
        if dynamicConfig.downloadsRingEnabled {
            modes.append(.downloads)
        }
        return modes
    }

    /// `Tab` tuşuyla bir sonraki etkin moda geçiş yapar.
    public static func nextEnabledMode(
        after current: RadialWheelSourceMode,
        dynamicConfig: AppWheelDynamicModesConfig
    ) -> RadialWheelSourceMode {
        let modes = enabledModes(dynamicConfig: dynamicConfig)
        guard !modes.isEmpty else { return .customItems }
        if let idx = modes.firstIndex(of: current) {
            return modes[(idx + 1) % modes.count]
        }
        return modes[0]
    }
}

/// Tekerleğin ekranda açılacağı konum.
public enum RadialPositionMode: String, Codable, CaseIterable, Identifiable, Sendable {
    /// Varsayılan: Fare imlecinin tam altında (ekran kenarlarından taşmayacak şekilde).
    case atCursor
    /// Aktif ekranın tam ortasında.
    case screenCenter

    public var id: String { rawValue }

    public var title: String {
        localizedTitle(language: AppLanguage.current)
    }

    public func localizedTitle(language: AppLanguage) -> String {
        switch self {
        case .atCursor: return L10n.text(.wheelPositionCursor, language: language)
        case .screenCenter: return L10n.text(.wheelPositionCenter, language: language)
        }
    }
}

/// Tekerlek içindeki tek bir uygulama, klasör veya dosya öğesi.
public struct RadialWheelItem: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var kind: RadialWheelItemKind
    public var displayName: String
    /// Uygulamalar için Bundle Identifier (ör. com.google.Chrome). Dosya/klasör için nil olabilir.
    public var bundleIdentifier: String?
    /// Dosya/klasör yolu veya uygulama yedek yolu.
    public var path: String?
    /// Başlatılırken diğer uygulamaları gizle (Launchy davranışı).
    public var hideOthersOnLaunch: Bool
    /// Uygulama zaten ön plandaysa gizle (toggle hide).
    public var toggleHideIfFrontmost: Bool
    /// Uygulamanın tüm pencerelerini öne getir.
    public var activateAllWindows: Bool
    /// "Çalışan Uygulamalar" modunda bu uygulamayı listeden hariç tut.
    public var excludeFromRunningApps: Bool

    public init(
        id: UUID = UUID(),
        kind: RadialWheelItemKind = .application,
        displayName: String,
        bundleIdentifier: String? = nil,
        path: String? = nil,
        hideOthersOnLaunch: Bool = false,
        toggleHideIfFrontmost: Bool = true,
        activateAllWindows: Bool = true,
        excludeFromRunningApps: Bool = false
    ) {
        self.id = id
        self.kind = kind
        self.displayName = displayName
        self.bundleIdentifier = bundleIdentifier
        self.path = path
        self.hideOthersOnLaunch = hideOthersOnLaunch
        self.toggleHideIfFrontmost = toggleHideIfFrontmost
        self.activateAllWindows = activateAllWindows
        self.excludeFromRunningApps = excludeFromRunningApps
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case kind
        case displayName
        case bundleIdentifier
        case path
        case hideOthersOnLaunch
        case toggleHideIfFrontmost
        case activateAllWindows
        case excludeFromRunningApps
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.kind = try c.decodeIfPresent(RadialWheelItemKind.self, forKey: .kind) ?? .application
        self.displayName = try c.decode(String.self, forKey: .displayName)
        self.bundleIdentifier = try c.decodeIfPresent(String.self, forKey: .bundleIdentifier)
        self.path = try c.decodeIfPresent(String.self, forKey: .path)
        self.hideOthersOnLaunch = try c.decodeIfPresent(Bool.self, forKey: .hideOthersOnLaunch) ?? false
        self.toggleHideIfFrontmost = try c.decodeIfPresent(Bool.self, forKey: .toggleHideIfFrontmost) ?? true
        self.activateAllWindows = try c.decodeIfPresent(Bool.self, forKey: .activateAllWindows) ?? true
        self.excludeFromRunningApps = try c.decodeIfPresent(Bool.self, forKey: .excludeFromRunningApps) ?? false
    }
}

/// SideClick Radyal Uygulama Tekerleği (App Wheel) kalıcı konfigürasyonu.
public struct RadialLauncherConfig: Codable, Equatable, Sendable {
    public static let maxItemsCount: Int = 16
    public static let defaultDiameter: Double = 310.0
    public static let defaultRingThickness: Double = 86.0
    public static let defaultIconSize: Double = 48.0
    public static let defaultSelectionTolerance: Double = 60.0
    /// Varsayılan dokunsal titreşim yoğunluğu: Az (%25).
    public static let defaultHapticIntensity: Double = RadialHapticPreset.light.intensity

    public var isEnabled: Bool
    public var trigger: RadialTriggerKind
    public var doublePressToTrigger: Bool
    /// Fare orta tuşu (M3) ile doğrudan App Wheel'i aç (Hold & Release veya Tap to Toggle uyumlu).
    public var middleClickOpensWheel: Bool
    public var activationMode: RadialActivationMode
    public var sourceMode: RadialWheelSourceMode
    public var positionMode: RadialPositionMode
    /// Uygulama değiştirirken yalnızca ön plandaki uygulamayı görünür tut (diğerlerini gizle).
    public var hideOtherAppsOnSwitch: Bool

    public var diameter: Double
    public var ringThickness: Double
    public var iconSize: Double
    /// Dış savurma (flick) seçim toleransı açık mı?
    public var selectionToleranceEnabled: Bool
    /// Halka dışına fareyi hızlıca savururken (flick) seçimi korumak için dış mesafe (pt).
    public var selectionTolerance: Double

    /// İkonların altında uygulama adlarını doğrudan halka üzerinde göster.
    public var showAppNames: Bool
    public var showCenterLabel: Bool
    public var showRunningDots: Bool
    /// true = anında açıl (animasyonsuz), false = fade-in animasyonlu açıl.
    public var instantAppearance: Bool
    /// Fade-in açılış animasyonu hızı (yalnızca animasyon açıkken kullanılır).
    public var animationSpeed: RadialAnimationSpeed
    /// Dilim seçim değişimlerini animasyonla yumuşat.
    public var animateSelectionChanges: Bool
    /// Uygulama seçildikten sonra tekerleği açık tut (hızlı çoklu geçiş için).
    public var keepMenuVisibleAfterActivation: Bool
    /// Tekerlek açıkken A–Z ve ok tuşlarıyla klavye seçimine izin ver.
    public var allowKeyboardSelection: Bool
    /// Tekerlek açılışında ve dilim geçişlerinde Force Touch dokunsal (Haptic) geri bildirim ver.
    public var enableHapticFeedback: Bool
    /// Dokunsal geri bildirim yoğunluğu (0.0 – 1.0; varsayılan 0.25 = Az).
    public var hapticIntensity: Double

    public var items: [RadialWheelItem]

    /// "Show launcher with animation" UI anahtarı için terslenmiş yardımcı özellik.
    public var showLauncherWithAnimation: Bool {
        get { !instantAppearance }
        set { instantAppearance = !newValue }
    }

    public init(
        isEnabled: Bool = true,
        trigger: RadialTriggerKind = .fnKey,
        doublePressToTrigger: Bool = false,
        middleClickOpensWheel: Bool = false,
        activationMode: RadialActivationMode = .holdAndRelease,
        sourceMode: RadialWheelSourceMode = .customItems,
        positionMode: RadialPositionMode = .atCursor,
        hideOtherAppsOnSwitch: Bool = false,
        diameter: Double = RadialLauncherConfig.defaultDiameter,
        ringThickness: Double = RadialLauncherConfig.defaultRingThickness,
        iconSize: Double = RadialLauncherConfig.defaultIconSize,
        selectionToleranceEnabled: Bool = true,
        selectionTolerance: Double = RadialLauncherConfig.defaultSelectionTolerance,
        showAppNames: Bool = false,
        showCenterLabel: Bool = true,
        showRunningDots: Bool = true,
        instantAppearance: Bool = false,
        animationSpeed: RadialAnimationSpeed = .medium,
        animateSelectionChanges: Bool = true,
        keepMenuVisibleAfterActivation: Bool = false,
        allowKeyboardSelection: Bool = true,
        enableHapticFeedback: Bool = true,
        hapticIntensity: Double = RadialLauncherConfig.defaultHapticIntensity,
        items: [RadialWheelItem] = RadialLauncherConfig.defaultPoCItems()
    ) {
        self.isEnabled = isEnabled
        self.trigger = trigger
        self.doublePressToTrigger = doublePressToTrigger
        self.middleClickOpensWheel = middleClickOpensWheel
        self.activationMode = activationMode
        self.sourceMode = sourceMode
        self.positionMode = positionMode
        self.hideOtherAppsOnSwitch = hideOtherAppsOnSwitch
        self.diameter = diameter
        self.ringThickness = ringThickness
        self.iconSize = iconSize
        self.selectionToleranceEnabled = selectionToleranceEnabled
        self.selectionTolerance = selectionTolerance
        self.showAppNames = showAppNames
        self.showCenterLabel = showCenterLabel
        self.showRunningDots = showRunningDots
        self.instantAppearance = instantAppearance
        self.animationSpeed = animationSpeed
        self.animateSelectionChanges = animateSelectionChanges
        self.keepMenuVisibleAfterActivation = keepMenuVisibleAfterActivation
        self.allowKeyboardSelection = allowKeyboardSelection
        self.enableHapticFeedback = enableHapticFeedback
        self.hapticIntensity = hapticIntensity
        self.items = items
    }

    private enum CodingKeys: String, CodingKey {
        case isEnabled
        case trigger
        case doublePressToTrigger
        case middleClickOpensWheel
        case activationMode
        case sourceMode
        case positionMode
        case hideOtherAppsOnSwitch
        case diameter
        case ringThickness
        case iconSize
        case selectionToleranceEnabled
        case selectionTolerance
        case showAppNames
        case showCenterLabel
        case showRunningDots
        case instantAppearance
        case animationSpeed
        case animateSelectionChanges
        case keepMenuVisibleAfterActivation
        case allowKeyboardSelection
        case enableHapticFeedback
        case hapticIntensity
        case items
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.isEnabled = try c.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? true
        self.trigger = try c.decodeIfPresent(RadialTriggerKind.self, forKey: .trigger) ?? .fnKey
        self.doublePressToTrigger = try c.decodeIfPresent(Bool.self, forKey: .doublePressToTrigger) ?? false
        self.middleClickOpensWheel = try c.decodeIfPresent(Bool.self, forKey: .middleClickOpensWheel) ?? false
        self.activationMode = try c.decodeIfPresent(RadialActivationMode.self, forKey: .activationMode) ?? .holdAndRelease
        self.sourceMode = try c.decodeIfPresent(RadialWheelSourceMode.self, forKey: .sourceMode) ?? .customItems
        self.positionMode = try c.decodeIfPresent(RadialPositionMode.self, forKey: .positionMode) ?? .atCursor
        self.hideOtherAppsOnSwitch = try c.decodeIfPresent(Bool.self, forKey: .hideOtherAppsOnSwitch) ?? false
        self.diameter = try c.decodeIfPresent(Double.self, forKey: .diameter) ?? Self.defaultDiameter
        self.ringThickness = try c.decodeIfPresent(Double.self, forKey: .ringThickness) ?? Self.defaultRingThickness
        self.iconSize = try c.decodeIfPresent(Double.self, forKey: .iconSize) ?? Self.defaultIconSize
        self.selectionToleranceEnabled = try c.decodeIfPresent(Bool.self, forKey: .selectionToleranceEnabled) ?? true
        self.selectionTolerance = try c.decodeIfPresent(Double.self, forKey: .selectionTolerance) ?? Self.defaultSelectionTolerance
        self.showAppNames = try c.decodeIfPresent(Bool.self, forKey: .showAppNames) ?? false
        self.showCenterLabel = try c.decodeIfPresent(Bool.self, forKey: .showCenterLabel) ?? true
        self.showRunningDots = try c.decodeIfPresent(Bool.self, forKey: .showRunningDots) ?? true
        self.instantAppearance = try c.decodeIfPresent(Bool.self, forKey: .instantAppearance) ?? false
        self.animationSpeed = try c.decodeIfPresent(RadialAnimationSpeed.self, forKey: .animationSpeed) ?? .medium
        self.animateSelectionChanges = try c.decodeIfPresent(Bool.self, forKey: .animateSelectionChanges) ?? true
        self.keepMenuVisibleAfterActivation = try c.decodeIfPresent(Bool.self, forKey: .keepMenuVisibleAfterActivation) ?? false
        self.allowKeyboardSelection = try c.decodeIfPresent(Bool.self, forKey: .allowKeyboardSelection) ?? true
        self.enableHapticFeedback = try c.decodeIfPresent(Bool.self, forKey: .enableHapticFeedback) ?? true
        self.hapticIntensity = try c.decodeIfPresent(Double.self, forKey: .hapticIntensity) ?? Self.defaultHapticIntensity
        self.items = try c.decodeIfPresent([RadialWheelItem].self, forKey: .items) ?? Self.defaultPoCItems()
    }

    /// PoC için önceden tanımlı 5 varsayılan uygulama: Chrome, Mail, Hesap Makinesi, Ayarlar, Finder.
    public static func defaultPoCItems(language: AppLanguage = AppLanguage.current) -> [RadialWheelItem] {
        let calcName: String
        let settingsName: String
        switch language {
        case .turkish:
            calcName = "Hesap Makinesi"
            settingsName = "Sistem Ayarları"
        case .spanish:
            calcName = "Calculadora"
            settingsName = "Ajustes del Sistema"
        case .simplifiedChinese:
            calcName = "计算器"
            settingsName = "系统设置"
        case .german:
            calcName = "Rechner"
            settingsName = "Systemeinstellungen"
        case .french:
            calcName = "Calculette"
            settingsName = "Réglages Système"
        case .italian:
            calcName = "Calcolatrice"
            settingsName = "Impostazioni di Sistema"
        case .russian:
            calcName = "Калькулятор"
            settingsName = "Системные настройки"
        case .english:
            calcName = "Calculator"
            settingsName = "System Settings"
        }

        return [
            RadialWheelItem(
                kind: .application,
                displayName: "Google Chrome",
                bundleIdentifier: "com.google.Chrome",
                path: "/Applications/Google Chrome.app"
            ),
            RadialWheelItem(
                kind: .application,
                displayName: "Mail",
                bundleIdentifier: "com.apple.mail",
                path: "/System/Applications/Mail.app"
            ),
            RadialWheelItem(
                kind: .application,
                displayName: calcName,
                bundleIdentifier: "com.apple.calculator",
                path: "/System/Applications/Calculator.app"
            ),
            RadialWheelItem(
                kind: .application,
                displayName: settingsName,
                bundleIdentifier: "com.apple.systempreferences",
                path: "/System/Applications/System Settings.app"
            ),
            RadialWheelItem(
                kind: .application,
                displayName: "Finder",
                bundleIdentifier: "com.apple.finder",
                path: "/System/Library/CoreServices/Finder.app"
            )
        ]
    }
}
