import Carbon.HIToolbox
import Carbon.HIToolbox
import Foundation

/// Bir fare butonuna (opsiyonel klavye modifier'ları ile) basılmasını temsil eder.
public struct MouseTrigger: Codable, Hashable, Sendable {
    public var buttonNumber: Int
    public var modifiers: ModifierFlags

    public init(buttonNumber: Int, modifiers: ModifierFlags = []) {
        self.buttonNumber = buttonNumber
        self.modifiers = modifiers
    }

    public var displayTitle: String {
        localizedTitle(language: AppLanguage.current)
    }

    public func localizedTitle(language: AppLanguage) -> String {
        let base = MouseButtonLabel.title(for: buttonNumber, language: language)
        if modifiers.isEmpty {
            return base
        }
        return "\(modifiers.displaySymbols) + \(base)"
    }
}

/// Bir klavye kısayol kombinasyonunu temsil eder.
public struct KeyCombo: Codable, Hashable, Sendable {
    public var keyCode: UInt16
    public var modifiers: ModifierFlags

    public init(keyCode: UInt16, modifiers: ModifierFlags = []) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    public var displayTitle: String {
        "\(modifiers.displaySymbols)\(KeyCodeLookup.displayName(for: keyCode))"
    }
}

/// Fare tuşu tetiklendiğinde çalıştırılacak aksiyon türü.
public enum ShortcutAction: Codable, Hashable, Sendable {
    case keyCombo(KeyCombo)
    case systemAction(SystemAction)
    case disabled

    public var displayTitle: String {
        localizedTitle(language: AppLanguage.current)
    }

    public func localizedTitle(language: AppLanguage) -> String {
        switch self {
        case .keyCombo(let combo):
            return combo.displayTitle
        case .systemAction(let action):
            return action.localizedTitle(language: language)
        case .disabled:
            return L10n.text(.actionDisableClick, language: language)
        }
    }

    public var sfSymbolName: String {
        switch self {
        case .keyCombo:
            return "keyboard"
        case .systemAction(let action):
            return action.sfSymbolName
        case .disabled:
            return "hand.raised.slash"
        }
    }
}

/// Tek bir fare tuşu -> kısayol/aksiyon eşleştirmesi.
public struct ButtonMapping: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var trigger: MouseTrigger
    public var action: ShortcutAction
    public var isEnabled: Bool
    public var note: String

    public init(
        id: UUID = UUID(),
        trigger: MouseTrigger,
        action: ShortcutAction,
        isEnabled: Bool = true,
        note: String = ""
    ) {
        self.id = id
        self.trigger = trigger
        self.action = action
        self.isEnabled = isEnabled
        self.note = note
    }
}

/// Tek tıkla uygulanabilen ön tanımlı fare kısayol şablonları.
public enum MappingPreset: String, CaseIterable, Identifiable, Sendable {
    case standardFiveButton
    case productivityDeveloper
    case mediaAndClipboard

    public var id: String { rawValue }

    public var title: String {
        localizedTitle(language: AppLanguage.current)
    }

    public func localizedTitle(language: AppLanguage) -> String {
        switch self {
        case .standardFiveButton: return L10n.text(.presetStandardTitle, language: language)
        case .productivityDeveloper: return L10n.text(.presetProductivityTitle, language: language)
        case .mediaAndClipboard: return L10n.text(.presetMediaTitle, language: language)
        }
    }

    public var subtitle: String {
        localizedSubtitle(language: AppLanguage.current)
    }

    public func localizedSubtitle(language: AppLanguage) -> String {
        switch self {
        case .standardFiveButton: return L10n.text(.presetStandardSubtitle, language: language)
        case .productivityDeveloper: return L10n.text(.presetProductivitySubtitle, language: language)
        case .mediaAndClipboard: return L10n.text(.presetMediaSubtitle, language: language)
        }
    }

    public var mappings: [ButtonMapping] {
        localizedMappings(language: AppLanguage.current)
    }

    public func localizedMappings(language: AppLanguage) -> [ButtonMapping] {
        func n(_ tr: String, _ en: String, _ es: String, _ zh: String, _ de: String, _ fr: String, _ it: String, _ ru: String) -> String {
            switch language {
            case .turkish: return tr
            case .english: return en
            case .spanish: return es
            case .simplifiedChinese: return zh
            case .german: return de
            case .french: return fr
            case .italian: return it
            case .russian: return ru
            }
        }

        switch self {
        case .standardFiveButton:
            return AppConfig.defaultMappings(language: language)

        case .productivityDeveloper:
            return [
                ButtonMapping(
                    trigger: MouseTrigger(buttonNumber: 2),
                    action: .systemAction(.missionControl),
                    note: n("Orta tık ile Mission Control", "Middle click for Mission Control", "Clic central para Mission Control", "中键打开调度中心", "Mittelklick für Mission Control", "Clic central pour Mission Control", "Clic centrale per Mission Control", "Средний клик для Mission Control")
                ),
                ButtonMapping(
                    trigger: MouseTrigger(buttonNumber: 3),
                    action: .systemAction(.navigateBack),
                    note: n("Tarayıcı / IDE'de geri git", "Navigate back in Browser / IDE", "Atrás en navegador / IDE", "在浏览器或 IDE 中后退", "Im Browser / IDE zurück", "Précédent dans le navigateur / IDE", "Indietro nel browser / IDE", "Назад в браузере / IDE")
                ),
                ButtonMapping(
                    trigger: MouseTrigger(buttonNumber: 4),
                    action: .systemAction(.navigateForward),
                    note: n("Tarayıcı / IDE'de ileri git", "Navigate forward in Browser / IDE", "Adelante en navegador / IDE", "在浏览器或 IDE 中前进", "Im Browser / IDE vorwärts", "Suivant dans le navigateur / IDE", "Avanti nel browser / IDE", "Вперёд в браузере / IDE")
                ),
                ButtonMapping(
                    trigger: MouseTrigger(buttonNumber: 3, modifiers: [.command]),
                    action: .systemAction(.spaceLeft),
                    note: n("⌘ + Yan 1 ile sol masaüstüne geç", "⌘ + Side 1 to move left a Space", "⌘ + Lateral 1 al espacio izquierdo", "⌘ + 侧键 1 切换到左桌面", "⌘ + Seite 1 zum linken Space", "⌘ + Latéral 1 vers l'espace gauche", "⌘ + Laterale 1 allo spazio sinistro", "⌘ + Боковая 1 к левому рабочему столу")
                ),
                ButtonMapping(
                    trigger: MouseTrigger(buttonNumber: 4, modifiers: [.command]),
                    action: .systemAction(.spaceRight),
                    note: n("⌘ + Yan 2 ile sağ masaüstüne geç", "⌘ + Side 2 to move right a Space", "⌘ + Lateral 2 al espacio derecho", "⌘ + 侧键 2 切换到右桌面", "⌘ + Seite 2 zum rechten Space", "⌘ + Latéral 2 vers l'espace droit", "⌘ + Laterale 2 allo spazio destro", "⌘ + Боковая 2 к правому рабочему столу")
                ),
                ButtonMapping(
                    trigger: MouseTrigger(buttonNumber: 2, modifiers: [.shift]),
                    action: .systemAction(.showDesktop),
                    note: n("⇧ + Orta tık ile masaüstünü göster", "⇧ + Middle click to show Desktop", "⇧ + Clic central para escritorio", "⇧ + 中键显示桌面", "⇧ + Mittelklick für Schreibtisch", "⇧ + Clic central pour le bureau", "⇧ + Clic centrale per la Scrivania", "⇧ + Средний клик показать рабочий стол")
                )
            ]

        case .mediaAndClipboard:
            return [
                ButtonMapping(
                    trigger: MouseTrigger(buttonNumber: 3),
                    action: .systemAction(.copy),
                    note: n("Yan 1 ile hızlı kopyala", "Side 1 for quick copy", "Lateral 1 para copiar", "侧键 1 快速复制", "Seite 1 zum Kopieren", "Latéral 1 pour copier", "Laterale 1 per copiare", "Боковая 1 для копирования")
                ),
                ButtonMapping(
                    trigger: MouseTrigger(buttonNumber: 4),
                    action: .systemAction(.paste),
                    note: n("Yan 2 ile hızlı yapıştır", "Side 2 for quick paste", "Lateral 2 para pegar", "侧键 2 快速粘贴", "Seite 2 zum Einfügen", "Latéral 2 pour coller", "Laterale 2 per incollare", "Боковая 2 для вставки")
                ),
                ButtonMapping(
                    trigger: MouseTrigger(buttonNumber: 2, modifiers: [.shift]),
                    action: .systemAction(.mediaPlayPause),
                    note: n("⇧ + Orta tık ile oynat / duraklat", "⇧ + Middle click to Play / Pause", "⇧ + Clic central reproducir/pausar", "⇧ + 中键播放/暂停", "⇧ + Mittelklick für Wiedergabe/Pause", "⇧ + Clic central pour Lecture/Pause", "⇧ + Clic centrale Riproduci/Pausa", "⇧ + Средний клик Воспр./Пауза")
                ),
                ButtonMapping(
                    trigger: MouseTrigger(buttonNumber: 3, modifiers: [.shift]),
                    action: .systemAction(.mediaPrevious),
                    note: n("⇧ + Yan 1 ile önceki parça", "⇧ + Side 1 for previous track", "⇧ + Lateral 1 pista anterior", "⇧ + 侧键 1 上一曲", "⇧ + Seite 1 vorheriger Titel", "⇧ + Latéral 1 piste précédente", "⇧ + Laterale 1 traccia precedente", "⇧ + Боковая 1 предыдущий трек")
                ),
                ButtonMapping(
                    trigger: MouseTrigger(buttonNumber: 4, modifiers: [.shift]),
                    action: .systemAction(.mediaNext),
                    note: n("⇧ + Yan 2 ile sonraki parça", "⇧ + Side 2 for next track", "⇧ + Lateral 2 pista siguiente", "⇧ + 侧键 2 下一曲", "⇧ + Seite 2 nächster Titel", "⇧ + Latéral 2 piste suivante", "⇧ + Laterale 2 traccia successiva", "⇧ + Боковая 2 следующий трек")
                )
            ]
        }
    }
}

/// SideClick uygulamasının kalıcı JSON konfigürasyon kökü.
public struct AppConfig: Codable, Equatable, Sendable {
    public static let currentSchemaVersion = 17
    /// Varsayılan global duraklatma kısayolu: ⌃⌥⌘P
    public static let defaultPauseHotkey = KeyCombo(
        keyCode: UInt16(kVK_ANSI_P),
        modifiers: [.control, .option, .command]
    )

    public var schemaVersion: Int
    public var isPaused: Bool
    public var mappings: [ButtonMapping]
    public var scroll: ScrollConfig
    public var exceptions: ExceptionConfig
    public var theme: ThemeConfig
    public var osdHudEnabled: Bool
    public var pauseHotkey: KeyCombo?
    public var hideMenuBarIcon: Bool
    public var showPreferencesOnLaunch: Bool
    public var checkForUpdatesOnLaunch: Bool
    public var radialLauncher: RadialLauncherConfig
    public var hoverToFocus: HoverToFocusConfig
    public var appWheelDynamicModes: AppWheelDynamicModesConfig
    public var appButtonProfiles: [AppButtonProfile]
    public var buttonClickSlots: [Int: ButtonClickSlots]
    public var menuBarRightClickAction: MenuBarRightClickAction
    public var gestures: GestureConfig
    public var pointer: PointerConfig
    public var macros: MacroConfig
    public var appWheel2: AppWheel2Config
    public var deviceProfiles: DeviceProfilesConfig
    public var advancedScroll: AdvancedScrollConfig
    public var horizontalTilt: HorizontalTiltConfig
    public var screenEdgeScroll: ScreenEdgeScrollConfig
    public var logitechOptional: LogitechOptionalConfig
    public var protectionIndicator: ProtectionIndicatorConfig
    public var menuBarShowItemsOnHover: Bool
    public var textBar: TextBarConfig
    public var cmdTab: CmdTabConfig
    public var dockPreview: DockPreviewConfig
    public var windowManager: WindowManagerConfig

    public init(
        schemaVersion: Int = AppConfig.currentSchemaVersion,
        isPaused: Bool = false,
        mappings: [ButtonMapping] = AppConfig.defaultMappings,
        scroll: ScrollConfig = ScrollConfig(),
        exceptions: ExceptionConfig = ExceptionConfig(),
        theme: ThemeConfig = ThemeConfig(),
        osdHudEnabled: Bool = true,
        pauseHotkey: KeyCombo? = AppConfig.defaultPauseHotkey,
        hideMenuBarIcon: Bool = false,
        showPreferencesOnLaunch: Bool = true,
        checkForUpdatesOnLaunch: Bool = true,
        radialLauncher: RadialLauncherConfig = RadialLauncherConfig(),
        hoverToFocus: HoverToFocusConfig = HoverToFocusConfig(),
        appWheelDynamicModes: AppWheelDynamicModesConfig = AppWheelDynamicModesConfig(),
        appButtonProfiles: [AppButtonProfile] = [],
        buttonClickSlots: [Int: ButtonClickSlots] = [:],
        menuBarRightClickAction: MenuBarRightClickAction = .off,
        gestures: GestureConfig = GestureConfig(),
        pointer: PointerConfig = PointerConfig(),
        macros: MacroConfig = MacroConfig(),
        appWheel2: AppWheel2Config = AppWheel2Config(),
        deviceProfiles: DeviceProfilesConfig = DeviceProfilesConfig(),
        advancedScroll: AdvancedScrollConfig = AdvancedScrollConfig(),
        horizontalTilt: HorizontalTiltConfig = HorizontalTiltConfig(),
        screenEdgeScroll: ScreenEdgeScrollConfig = ScreenEdgeScrollConfig(),
        logitechOptional: LogitechOptionalConfig = LogitechOptionalConfig(),
        protectionIndicator: ProtectionIndicatorConfig = ProtectionIndicatorConfig(),
        menuBarShowItemsOnHover: Bool = false,
        textBar: TextBarConfig = TextBarConfig(),
        cmdTab: CmdTabConfig = CmdTabConfig(),
        dockPreview: DockPreviewConfig = DockPreviewConfig(),
        windowManager: WindowManagerConfig = WindowManagerConfig()
    ) {
        self.schemaVersion = schemaVersion
        self.isPaused = isPaused
        self.mappings = mappings
        self.scroll = scroll
        self.exceptions = exceptions
        self.theme = theme
        self.osdHudEnabled = osdHudEnabled
        self.pauseHotkey = pauseHotkey
        self.hideMenuBarIcon = hideMenuBarIcon
        self.showPreferencesOnLaunch = showPreferencesOnLaunch
        self.checkForUpdatesOnLaunch = checkForUpdatesOnLaunch
        self.radialLauncher = radialLauncher
        self.hoverToFocus = hoverToFocus
        self.appWheelDynamicModes = appWheelDynamicModes
        self.appButtonProfiles = appButtonProfiles
        self.buttonClickSlots = buttonClickSlots
        self.menuBarRightClickAction = menuBarRightClickAction
        self.gestures = gestures
        self.pointer = pointer
        self.macros = macros
        self.appWheel2 = appWheel2
        self.deviceProfiles = deviceProfiles
        self.advancedScroll = advancedScroll
        self.horizontalTilt = horizontalTilt
        self.screenEdgeScroll = screenEdgeScroll
        self.logitechOptional = logitechOptional
        self.protectionIndicator = protectionIndicator
        self.menuBarShowItemsOnHover = menuBarShowItemsOnHover
        self.textBar = textBar
        self.cmdTab = cmdTab
        self.dockPreview = dockPreview
        self.windowManager = windowManager
    }

    private enum CodingKeys: String, CodingKey {
        case schemaVersion
        case isPaused
        case mappings
        case scroll
        case exceptions
        case theme
        case osdHudEnabled
        case pauseHotkey
        case hideMenuBarIcon
        case showPreferencesOnLaunch
        case checkForUpdatesOnLaunch
        case radialLauncher
        case hoverToFocus
        case appWheelDynamicModes
        case appButtonProfiles
        case buttonClickSlots
        case menuBarRightClickAction
        case gestures
        case pointer
        case macros
        case appWheel2
        case deviceProfiles
        case advancedScroll
        case horizontalTilt
        case screenEdgeScroll
        case logitechOptional
        case protectionIndicator
        case menuBarShowItemsOnHover
        case textBar
        case cmdTab
        case dockPreview
        case windowManager
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.schemaVersion = try container.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
        self.isPaused = try container.decodeIfPresent(Bool.self, forKey: .isPaused) ?? false
        self.mappings = try container.decodeIfPresent([ButtonMapping].self, forKey: .mappings) ?? AppConfig.defaultMappings
        self.scroll = try container.decodeIfPresent(ScrollConfig.self, forKey: .scroll) ?? ScrollConfig()
        self.exceptions = try container.decodeIfPresent(ExceptionConfig.self, forKey: .exceptions) ?? ExceptionConfig()
        self.theme = try container.decodeIfPresent(ThemeConfig.self, forKey: .theme) ?? ThemeConfig()
        self.osdHudEnabled = try container.decodeIfPresent(Bool.self, forKey: .osdHudEnabled) ?? true
        if container.contains(.pauseHotkey) {
            self.pauseHotkey = try container.decodeIfPresent(KeyCombo.self, forKey: .pauseHotkey)
        } else {
            self.pauseHotkey = AppConfig.defaultPauseHotkey
        }
        self.hideMenuBarIcon = try container.decodeIfPresent(Bool.self, forKey: .hideMenuBarIcon) ?? false
        self.showPreferencesOnLaunch = try container.decodeIfPresent(Bool.self, forKey: .showPreferencesOnLaunch) ?? true
        self.checkForUpdatesOnLaunch = try container.decodeIfPresent(Bool.self, forKey: .checkForUpdatesOnLaunch) ?? true
        self.radialLauncher = try container.decodeIfPresent(RadialLauncherConfig.self, forKey: .radialLauncher) ?? RadialLauncherConfig()
        self.hoverToFocus = try container.decodeIfPresent(HoverToFocusConfig.self, forKey: .hoverToFocus) ?? HoverToFocusConfig()
        self.appWheelDynamicModes = try container.decodeIfPresent(AppWheelDynamicModesConfig.self, forKey: .appWheelDynamicModes) ?? AppWheelDynamicModesConfig()
        self.appButtonProfiles = try container.decodeIfPresent([AppButtonProfile].self, forKey: .appButtonProfiles) ?? []
        if let stringSlots = try? container.decodeIfPresent([String: ButtonClickSlots].self, forKey: .buttonClickSlots) {
            var decoded: [Int: ButtonClickSlots] = [:]
            for (k, v) in stringSlots {
                if let btn = Int(k), MouseButtonLabel.isRemappable(btn) {
                    decoded[btn] = v
                }
            }
            self.buttonClickSlots = decoded
        } else {
            self.buttonClickSlots = try container.decodeIfPresent([Int: ButtonClickSlots].self, forKey: .buttonClickSlots) ?? [:]
        }
        self.menuBarRightClickAction = try container.decodeIfPresent(MenuBarRightClickAction.self, forKey: .menuBarRightClickAction) ?? .off
        self.gestures = try container.decodeIfPresent(GestureConfig.self, forKey: .gestures) ?? GestureConfig()
        self.pointer = (try container.decodeIfPresent(PointerConfig.self, forKey: .pointer) ?? PointerConfig()).sanitized()
        self.macros = (try container.decodeIfPresent(MacroConfig.self, forKey: .macros) ?? MacroConfig()).sanitized()
        self.appWheel2 = (try container.decodeIfPresent(AppWheel2Config.self, forKey: .appWheel2) ?? AppWheel2Config()).sanitized()
        self.deviceProfiles = try container.decodeIfPresent(DeviceProfilesConfig.self, forKey: .deviceProfiles) ?? DeviceProfilesConfig()
        self.advancedScroll = (try container.decodeIfPresent(AdvancedScrollConfig.self, forKey: .advancedScroll) ?? AdvancedScrollConfig()).sanitized()
        self.horizontalTilt = (try container.decodeIfPresent(HorizontalTiltConfig.self, forKey: .horizontalTilt) ?? HorizontalTiltConfig()).sanitized()
        self.screenEdgeScroll = (try container.decodeIfPresent(ScreenEdgeScrollConfig.self, forKey: .screenEdgeScroll) ?? ScreenEdgeScrollConfig()).sanitized()
        self.logitechOptional = (try container.decodeIfPresent(LogitechOptionalConfig.self, forKey: .logitechOptional) ?? LogitechOptionalConfig()).sanitized()
        self.protectionIndicator = (try container.decodeIfPresent(ProtectionIndicatorConfig.self, forKey: .protectionIndicator) ?? ProtectionIndicatorConfig()).sanitized()
        self.menuBarShowItemsOnHover = try container.decodeIfPresent(Bool.self, forKey: .menuBarShowItemsOnHover) ?? false
        self.textBar = TextBarSanitizer.sanitize(try container.decodeIfPresent(TextBarConfig.self, forKey: .textBar) ?? TextBarConfig())
        self.cmdTab = CmdTabConfigSanitizer.sanitize(try container.decodeIfPresent(CmdTabConfig.self, forKey: .cmdTab) ?? CmdTabConfig())
        self.dockPreview = DockPreviewConfigSanitizer.sanitize(try container.decodeIfPresent(DockPreviewConfig.self, forKey: .dockPreview) ?? DockPreviewConfig())
        self.windowManager = WindowManagerConfigSanitizer.sanitize(try container.decodeIfPresent(WindowManagerConfig.self, forKey: .windowManager) ?? WindowManagerConfig())
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(schemaVersion, forKey: .schemaVersion)
        try container.encode(isPaused, forKey: .isPaused)
        try container.encode(mappings, forKey: .mappings)
        try container.encode(scroll, forKey: .scroll)
        try container.encode(exceptions, forKey: .exceptions)
        try container.encode(theme, forKey: .theme)
        try container.encode(osdHudEnabled, forKey: .osdHudEnabled)
        // nil değerini açıkça JSON'a null olarak yaz (eski sürümlerle farkı korumak için).
        try container.encode(pauseHotkey, forKey: .pauseHotkey)
        try container.encode(hideMenuBarIcon, forKey: .hideMenuBarIcon)
        try container.encode(showPreferencesOnLaunch, forKey: .showPreferencesOnLaunch)
        try container.encode(checkForUpdatesOnLaunch, forKey: .checkForUpdatesOnLaunch)
        try container.encode(radialLauncher, forKey: .radialLauncher)
        try container.encode(hoverToFocus, forKey: .hoverToFocus)
        try container.encode(appWheelDynamicModes, forKey: .appWheelDynamicModes)
        try container.encode(appButtonProfiles, forKey: .appButtonProfiles)
        let encodedSlots = Dictionary(uniqueKeysWithValues: buttonClickSlots.map { (String($0.key), $0.value) })
        try container.encode(encodedSlots, forKey: .buttonClickSlots)
        try container.encode(menuBarRightClickAction, forKey: .menuBarRightClickAction)
        try container.encode(gestures, forKey: .gestures)
        try container.encode(pointer, forKey: .pointer)
        try container.encode(macros, forKey: .macros)
        try container.encode(appWheel2, forKey: .appWheel2)
        try container.encode(deviceProfiles, forKey: .deviceProfiles)
        try container.encode(advancedScroll, forKey: .advancedScroll)
        try container.encode(horizontalTilt, forKey: .horizontalTilt)
        try container.encode(screenEdgeScroll, forKey: .screenEdgeScroll)
        try container.encode(logitechOptional, forKey: .logitechOptional)
        try container.encode(protectionIndicator, forKey: .protectionIndicator)
        try container.encode(menuBarShowItemsOnHover, forKey: .menuBarShowItemsOnHover)
        try container.encode(textBar, forKey: .textBar)
        try container.encode(cmdTab, forKey: .cmdTab)
        try container.encode(dockPreview, forKey: .dockPreview)
        try container.encode(windowManager, forKey: .windowManager)
    }

    public static var defaultMappings: [ButtonMapping] {
        defaultMappings(language: AppLanguage.current)
    }

    public static func defaultMappings(language: AppLanguage) -> [ButtonMapping] {
        func n(_ tr: String, _ en: String, _ es: String, _ zh: String, _ de: String, _ fr: String, _ it: String, _ ru: String) -> String {
            switch language {
            case .turkish: return tr
            case .english: return en
            case .spanish: return es
            case .simplifiedChinese: return zh
            case .german: return de
            case .french: return fr
            case .italian: return it
            case .russian: return ru
            }
        }

        return [
            ButtonMapping(
                trigger: MouseTrigger(buttonNumber: 3),
                action: .systemAction(.navigateBack),
                isEnabled: true,
                note: n("Tarayıcı ve Finder'da geri git", "Go back in Browser and Finder", "Atrás en navegador y Finder", "在浏览器和访达中后退", "Im Browser und Finder zurück", "Précédent dans le navigateur et le Finder", "Indietro nel browser e nel Finder", "Назад в браузере и Finder")
            ),
            ButtonMapping(
                trigger: MouseTrigger(buttonNumber: 4),
                action: .systemAction(.navigateForward),
                isEnabled: true,
                note: n("Tarayıcı ve Finder'da ileri git", "Go forward in Browser and Finder", "Adelante en navegador y Finder", "在浏览器和访达中前进", "Im Browser und Finder vorwärts", "Suivant dans le navigateur et le Finder", "Avanti nel browser e nel Finder", "Вперёд в браузере и Finder")
            ),
            ButtonMapping(
                trigger: MouseTrigger(buttonNumber: 2, modifiers: [.command]),
                action: .systemAction(.missionControl),
                isEnabled: true,
                note: n("⌘ + Orta Tık ile Mission Control", "⌘ + Middle Click for Mission Control", "⌘ + Clic central para Mission Control", "⌘ + 中键打开调度中心", "⌘ + Mittelklick für Mission Control", "⌘ + Clic central pour Mission Control", "⌘ + Clic centrale per Mission Control", "⌘ + Средний клик для Mission Control")
            )
        ]
    }
}
