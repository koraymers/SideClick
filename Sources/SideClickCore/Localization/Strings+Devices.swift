import Foundation

/// Phase 4 Device Profiles & Per-Device Scroll Direction localization keys (`US-8.1`, `US-8.2`).
/// Kept self-contained for parallel lane safety; Root Agent consolidates at Merge Barriers.
public enum DevicesStringKey: String, CaseIterable, Sendable {
    // Tab & Header
    case tabDevices
    case devicesHeaderTitle
    case devicesHeaderSubtitle
    case devicesEnableToggle

    // Input Device Categories
    case categoryExternalMouse
    case categoryTrackpad
    case categoryMagicMouse

    // Connected Devices & Empty States
    case connectedDevicesTitle
    case noAdditionalDevicesConnected
    case singleMouseCleanStateNote

    // Custom Device Settings & Scroll Direction
    case customDeviceSettingsTitle
    case scrollDirectionSectionTitle
    case reverseVerticalScrolling
    case reverseHorizontalScrolling
    case inheritGlobalSetting
    case useCustomSetting

    // Device Button Overrides & Precedence
    case deviceButtonsSectionTitle
    case precedenceExplanation
    case addDeviceProfile
    case removeDeviceProfile

    // Reset & Accessibility
    case resetToDefaults
    case resetToDefaultsAccessibilityHint
}

/// 8-language (`en`, `tr`, `es`, `zh-Hans`, `de`, `fr`, `it`, `ru`), strictly jargon-free copy
/// for Device Profiles & Per-Device Scroll Direction (`US-8.1`, `US-8.2`).
public enum DevicesStrings: Sendable {
    /// Technical jargon terms forbidden from appearing in user-facing device copy.
    public static let bannedTechnicalJargon: [String] = [
        "VID",
        "PID",
        "IOHIDManager",
        "HID++",
        "bundle ID",
        "CGEvent",
        "delta",
        "event tap"
    ]

    /// Whole-word regex patterns to guard against technical jargon leaking into localized copy.
    public static let bannedJargonPatterns: [String] = [
        "\\bvid\\b",
        "\\bpid\\b",
        "iohidmanager",
        "hid\\+\\+",
        "\\bbundle id\\b",
        "\\bcgevent\\b",
        "\\bdelta\\b",
        "\\bevent tap\\b"
    ]

    /// Returns `true` if `text` contains any banned technical jargon term.
    public static func containsBannedJargon(_ text: String) -> Bool {
        bannedJargonPatterns.contains { pattern in
            text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
        }
    }

    public static func text(
        _ key: DevicesStringKey,
        language: AppLanguage = AppLanguage.current
    ) -> String {
        switch language {
        case .english: return english(key)
        case .turkish: return turkish(key)
        case .spanish: return spanish(key)
        case .simplifiedChinese: return simplifiedChinese(key)
        case .german: return german(key)
        case .french: return french(key)
        case .italian: return italian(key)
        case .russian: return russian(key)
        }
    }

    private static func english(_ key: DevicesStringKey) -> String {
        switch key {
        case .tabDevices:
            return "Devices"
        case .devicesHeaderTitle:
            return "Devices"
        case .devicesHeaderSubtitle:
            return "Set scroll direction and button actions independently for each mouse or trackpad."
        case .devicesEnableToggle:
            return "Enable Per-Device Settings"
        case .categoryExternalMouse:
            return "External Mouse"
        case .categoryTrackpad:
            return "Built-in Trackpad"
        case .categoryMagicMouse:
            return "Apple Magic Mouse"
        case .connectedDevicesTitle:
            return "Connected Devices"
        case .noAdditionalDevicesConnected:
            return "No additional devices connected"
        case .singleMouseCleanStateNote:
            return "Extra device controls stay out of your way until you connect more than one mouse or add custom device settings."
        case .customDeviceSettingsTitle:
            return "Custom Device Settings"
        case .scrollDirectionSectionTitle:
            return "Scroll Direction"
        case .reverseVerticalScrolling:
            return "Reverse Vertical Scrolling"
        case .reverseHorizontalScrolling:
            return "Reverse Horizontal Scrolling"
        case .inheritGlobalSetting:
            return "Use Global Setting"
        case .useCustomSetting:
            return "Custom for this device"
        case .deviceButtonsSectionTitle:
            return "Button Overrides"
        case .precedenceExplanation:
            return "App rules take priority over device rules, which take priority over global rules."
        case .addDeviceProfile:
            return "Customize Device"
        case .removeDeviceProfile:
            return "Remove Device Settings"
        case .resetToDefaults:
            return "Reset to Defaults"
        case .resetToDefaultsAccessibilityHint:
            return "Turns off per-device settings and restores default device behavior"
        }
    }

    private static func turkish(_ key: DevicesStringKey) -> String {
        switch key {
        case .tabDevices:
            return "Aygıtlar"
        case .devicesHeaderTitle:
            return "Aygıtlar"
        case .devicesHeaderSubtitle:
            return "Her fare veya izleme dörtgeni için kaydırma yönünü ve tuş atamalarını ayrı ayrı ayarlayın."
        case .devicesEnableToggle:
            return "Aygıta Özel Ayarları Etkinleştir"
        case .categoryExternalMouse:
            return "Harici Fare"
        case .categoryTrackpad:
            return "Yerleşik İzleme Dörtgeni"
        case .categoryMagicMouse:
            return "Apple Magic Mouse"
        case .connectedDevicesTitle:
            return "Bağlı Aygıtlar"
        case .noAdditionalDevicesConnected:
            return "Ek aygıt bağlı değil"
        case .singleMouseCleanStateNote:
            return "Birden fazla fare bağlamadığınız veya özel bir aygıt ayarı eklemediğiniz sürece arayüz sade kalır."
        case .customDeviceSettingsTitle:
            return "Özel Aygıt Ayarları"
        case .scrollDirectionSectionTitle:
            return "Kaydırma Yönü"
        case .reverseVerticalScrolling:
            return "Dikey Kaydırmayı Tersine Çevir"
        case .reverseHorizontalScrolling:
            return "Yatay Kaydırmayı Tersine Çevir"
        case .inheritGlobalSetting:
            return "Genel Ayarı Kullan"
        case .useCustomSetting:
            return "Bu aygıt için özel"
        case .deviceButtonsSectionTitle:
            return "Tuş Geçersiz Kılmaları"
        case .precedenceExplanation:
            return "Uygulama kuralları aygıt kurallarından, aygıt kuralları ise genel kurallardan önceliklidir."
        case .addDeviceProfile:
            return "Aygıtı Özelleştir"
        case .removeDeviceProfile:
            return "Aygıt Ayarlarını Kaldır"
        case .resetToDefaults:
            return "Varsayılanlara Sıfırla"
        case .resetToDefaultsAccessibilityHint:
            return "Aygıta özel ayarları kapatır ve varsayılan aygıt davranışını geri yükler"
        }
    }

    private static func spanish(_ key: DevicesStringKey) -> String {
        switch key {
        case .tabDevices:
            return "Dispositivos"
        case .devicesHeaderTitle:
            return "Dispositivos"
        case .devicesHeaderSubtitle:
            return "Configura la dirección de desplazamiento y los botones de forma independiente para cada ratón o trackpad."
        case .devicesEnableToggle:
            return "Activar ajustes por dispositivo"
        case .categoryExternalMouse:
            return "Ratón externo"
        case .categoryTrackpad:
            return "Trackpad integrado"
        case .categoryMagicMouse:
            return "Apple Magic Mouse"
        case .connectedDevicesTitle:
            return "Dispositivos conectados"
        case .noAdditionalDevicesConnected:
            return "No hay dispositivos adicionales conectados"
        case .singleMouseCleanStateNote:
            return "Los perfiles de dispositivos se mantienen ocultos mientras solo uses un ratón sin ajustes personalizados."
        case .customDeviceSettingsTitle:
            return "Ajustes personalizados de dispositivos"
        case .scrollDirectionSectionTitle:
            return "Dirección de desplazamiento"
        case .reverseVerticalScrolling:
            return "Invertir desplazamiento vertical"
        case .reverseHorizontalScrolling:
            return "Invertir desplazamiento horizontal"
        case .inheritGlobalSetting:
            return "Usar ajuste global"
        case .useCustomSetting:
            return "Personalizado para este dispositivo"
        case .deviceButtonsSectionTitle:
            return "Personalización de botones"
        case .precedenceExplanation:
            return "Las reglas de aplicación tienen prioridad sobre las de dispositivo y estas sobre las globales."
        case .addDeviceProfile:
            return "Personalizar dispositivo"
        case .removeDeviceProfile:
            return "Eliminar ajustes del dispositivo"
        case .resetToDefaults:
            return "Restablecer valores predeterminados"
        case .resetToDefaultsAccessibilityHint:
            return "Desactiva los ajustes por dispositivo y restaura el comportamiento predeterminado"
        }
    }

    private static func simplifiedChinese(_ key: DevicesStringKey) -> String {
        switch key {
        case .tabDevices:
            return "设备"
        case .devicesHeaderTitle:
            return "设备"
        case .devicesHeaderSubtitle:
            return "为每个鼠标或触控板单独设置滚动方向和按键规则。"
        case .devicesEnableToggle:
            return "启用按设备设置"
        case .categoryExternalMouse:
            return "外接鼠标"
        case .categoryTrackpad:
            return "内置触控板"
        case .categoryMagicMouse:
            return "Apple 妙控鼠标"
        case .connectedDevicesTitle:
            return "已连接的设备"
        case .noAdditionalDevicesConnected:
            return "未连接其他设备"
        case .singleMouseCleanStateNote:
            return "在连接多只鼠标或添加自定义设备设置前，界面将保持简洁。"
        case .customDeviceSettingsTitle:
            return "自定义设备设置"
        case .scrollDirectionSectionTitle:
            return "滚动方向"
        case .reverseVerticalScrolling:
            return "反转垂直滚动"
        case .reverseHorizontalScrolling:
            return "反转水平滚动"
        case .inheritGlobalSetting:
            return "跟随全局设置"
        case .useCustomSetting:
            return "此设备专属设置"
        case .deviceButtonsSectionTitle:
            return "按键覆盖规则"
        case .precedenceExplanation:
            return "应用规则优先于设备规则，设备规则优先于全局规则。"
        case .addDeviceProfile:
            return "自定义设备"
        case .removeDeviceProfile:
            return "移除设备设置"
        case .resetToDefaults:
            return "恢复默认设置"
        case .resetToDefaultsAccessibilityHint:
            return "关闭按设备设置并恢复默认设备行为"
        }
    }

    private static func german(_ key: DevicesStringKey) -> String {
        switch key {
        case .tabDevices:
            return "Geräte"
        case .devicesHeaderTitle:
            return "Geräte"
        case .devicesHeaderSubtitle:
            return "Lege Scrollrichtung und Tastenbelegungen getrennt für jede Maus und jedes Trackpad fest."
        case .devicesEnableToggle:
            return "Gerätespezifische Einstellungen aktivieren"
        case .categoryExternalMouse:
            return "Externe Maus"
        case .categoryTrackpad:
            return "Integriertes Trackpad"
        case .categoryMagicMouse:
            return "Apple Magic Mouse"
        case .connectedDevicesTitle:
            return "Verbundene Geräte"
        case .noAdditionalDevicesConnected:
            return "Keine weiteren Geräte verbunden"
        case .singleMouseCleanStateNote:
            return "Zusätzliche Geräteprofile bleiben ausgeblendet, solange nur eine Maus ohne eigene Einstellungen verbunden ist."
        case .customDeviceSettingsTitle:
            return "Eigene Geräteeinstellungen"
        case .scrollDirectionSectionTitle:
            return "Scrollrichtung"
        case .reverseVerticalScrolling:
            return "Vertikales Scrollen umkehren"
        case .reverseHorizontalScrolling:
            return "Horizontales Scrollen umkehren"
        case .inheritGlobalSetting:
            return "Globale Einstellung verwenden"
        case .useCustomSetting:
            return "Für dieses Gerät angepasst"
        case .deviceButtonsSectionTitle:
            return "Tasten-Überschreibungen"
        case .precedenceExplanation:
            return "App-Regeln haben Vorrang vor Geräteregeln und diese vor globalen Regeln."
        case .addDeviceProfile:
            return "Gerät anpassen"
        case .removeDeviceProfile:
            return "Geräteeinstellungen entfernen"
        case .resetToDefaults:
            return "Auf Standard zurücksetzen"
        case .resetToDefaultsAccessibilityHint:
            return "Schaltet gerätespezifische Einstellungen aus und stellt das Standardverhalten wieder her"
        }
    }

    private static func french(_ key: DevicesStringKey) -> String {
        switch key {
        case .tabDevices:
            return "Appareils"
        case .devicesHeaderTitle:
            return "Appareils"
        case .devicesHeaderSubtitle:
            return "Réglez le sens de défilement et les actions des boutons séparément pour chaque souris ou trackpad."
        case .devicesEnableToggle:
            return "Activer les réglages par appareil"
        case .categoryExternalMouse:
            return "Souris externe"
        case .categoryTrackpad:
            return "Trackpad intégré"
        case .categoryMagicMouse:
            return "Apple Magic Mouse"
        case .connectedDevicesTitle:
            return "Appareils connectés"
        case .noAdditionalDevicesConnected:
            return "Aucun autre appareil connecté"
        case .singleMouseCleanStateNote:
            return "Les profils d’appareils restent discrets tant qu’une seule souris est connectée sans réglage personnalisé."
        case .customDeviceSettingsTitle:
            return "Réglages d’appareil personnalisés"
        case .scrollDirectionSectionTitle:
            return "Sens de défilement"
        case .reverseVerticalScrolling:
            return "Inverser le défilement vertical"
        case .reverseHorizontalScrolling:
            return "Inverser le défilement horizontal"
        case .inheritGlobalSetting:
            return "Utiliser le réglage global"
        case .useCustomSetting:
            return "Personnalisé pour cet appareil"
        case .deviceButtonsSectionTitle:
            return "Personnalisation des boutons"
        case .precedenceExplanation:
            return "Les règles par application priment sur les règles par appareil, qui priment sur les règles globales."
        case .addDeviceProfile:
            return "Personnaliser l’appareil"
        case .removeDeviceProfile:
            return "Supprimer les réglages de l’appareil"
        case .resetToDefaults:
            return "Réinitialiser par défaut"
        case .resetToDefaultsAccessibilityHint:
            return "Désactive les réglages par appareil et rétablit le comportement par défaut"
        }
    }

    private static func italian(_ key: DevicesStringKey) -> String {
        switch key {
        case .tabDevices:
            return "Dispositivi"
        case .devicesHeaderTitle:
            return "Dispositivi"
        case .devicesHeaderSubtitle:
            return "Imposta la direzione di scorrimento e i pulsanti separatamente per ciascun mouse o trackpad."
        case .devicesEnableToggle:
            return "Attiva impostazioni per dispositivo"
        case .categoryExternalMouse:
            return "Mouse esterno"
        case .categoryTrackpad:
            return "Trackpad integrato"
        case .categoryMagicMouse:
            return "Apple Magic Mouse"
        case .connectedDevicesTitle:
            return "Dispositivi connessi"
        case .noAdditionalDevicesConnected:
            return "Nessun dispositivo aggiuntivo connesso"
        case .singleMouseCleanStateNote:
            return "I profili dei dispositivi restano nascosti finché è connesso un solo mouse senza impostazioni personalizzate."
        case .customDeviceSettingsTitle:
            return "Impostazioni dispositivo personalizzate"
        case .scrollDirectionSectionTitle:
            return "Direzione di scorrimento"
        case .reverseVerticalScrolling:
            return "Inverti scorrimento verticale"
        case .reverseHorizontalScrolling:
            return "Inverti scorrimento orizzontale"
        case .inheritGlobalSetting:
            return "Usa impostazione globale"
        case .useCustomSetting:
            return "Personalizzato per questo dispositivo"
        case .deviceButtonsSectionTitle:
            return "Personalizzazioni dei pulsanti"
        case .precedenceExplanation:
            return "Le regole per app hanno priorità su quelle del dispositivo, che a loro volta prevalgono su quelle globali."
        case .addDeviceProfile:
            return "Personalizza dispositivo"
        case .removeDeviceProfile:
            return "Rimuovi impostazioni dispositivo"
        case .resetToDefaults:
            return "Ripristina predefiniti"
        case .resetToDefaultsAccessibilityHint:
            return "Disattiva le impostazioni per dispositivo e ripristina il comportamento predefinito"
        }
    }

    private static func russian(_ key: DevicesStringKey) -> String {
        switch key {
        case .tabDevices:
            return "Устройства"
        case .devicesHeaderTitle:
            return "Устройства"
        case .devicesHeaderSubtitle:
            return "Настройте направление прокрутки и действия кнопок отдельно для каждой мыши или трекпада."
        case .devicesEnableToggle:
            return "Включить настройки по устройствам"
        case .categoryExternalMouse:
            return "Внешняя мышь"
        case .categoryTrackpad:
            return "Встроенный трекпад"
        case .categoryMagicMouse:
            return "Apple Magic Mouse"
        case .connectedDevicesTitle:
            return "Подключённые устройства"
        case .noAdditionalDevicesConnected:
            return "Дополнительные устройства не подключены"
        case .singleMouseCleanStateNote:
            return "Профили устройств скрыты, пока подключена одна мышь и нет индивидуальных настроек."
        case .customDeviceSettingsTitle:
            return "Пользовательские настройки устройств"
        case .scrollDirectionSectionTitle:
            return "Направление прокрутки"
        case .reverseVerticalScrolling:
            return "Инвертировать вертикальную прокрутку"
        case .reverseHorizontalScrolling:
            return "Инвертировать горизонтальную прокрутку"
        case .inheritGlobalSetting:
            return "Использовать глобальную настройку"
        case .useCustomSetting:
            return "Настроено для этого устройства"
        case .deviceButtonsSectionTitle:
            return "Переопределения кнопок"
        case .precedenceExplanation:
            return "Правила приложений имеют приоритет над правилами устройств, а те — над глобальными правилами."
        case .addDeviceProfile:
            return "Настроить устройство"
        case .removeDeviceProfile:
            return "Удалить настройки устройства"
        case .resetToDefaults:
            return "Сбросить по умолчанию"
        case .resetToDefaultsAccessibilityHint:
            return "Отключает настройки по устройствам и возвращает поведение по умолчанию"
        }
    }
}
