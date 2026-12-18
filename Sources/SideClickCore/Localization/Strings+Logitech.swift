import Foundation

/// Phase 5 Optional Logitech Hardware Support localization keys (`US-11.1`, `US-11.2`, `US-11.3`, `US-11.4`).
/// Kept self-contained for parallel lane safety; Root Agent consolidates at Merge Barriers.
public enum LogitechStringKey: String, CaseIterable, Sendable {
    // Section & Opt-In Banner (US-11.1)
    case sectionTitle
    case sectionSubtitle
    case bannerTitle
    case bannerMessage
    case enableEnhancedControls
    case dismissBanner

    // Thumb Wheel & Gesture Button (US-11.2)
    case thumbWheelTitle
    case thumbWheelEnableToggle
    case thumbWheelLeftAction
    case thumbWheelRightAction
    case gestureButtonTitle
    case gestureButtonEnableToggle
    case gestureButtonAction

    // Sleep / Wake Restore (US-11.3)
    case restoreAfterWakeToggle
    case restoreAfterWakeDesc

    // Bluetooth Multi-Device Compatibility (US-11.4)
    case bluetoothMultiDeviceCompatToggle
    case bluetoothMultiDeviceCompatDesc

    // Generic Model Name & Reset Control
    case genericLogitechMouseName
    case resetToDefaults
    case resetToDefaultsAccessibilityHint
}

/// 8-language (`en`, `tr`, `es`, `zh-Hans`, `de`, `fr`, `it`, `ru`), strictly jargon-free copy
/// for Optional Logitech Hardware Support (`US-11.1` – `US-11.4`).
public enum LogitechStrings: Sendable {
    /// Technical jargon terms forbidden from appearing in user-facing copy.
    public static let bannedTechnicalJargon: [String] = [
        "HID++",
        "VID",
        "PID",
        "IOHIDManager",
        "BLE",
        "CGEvent",
        "event tap",
        "bundle ID",
        "delta"
    ]

    /// Whole-word regex patterns to guard against technical jargon leaking into localized copy.
    public static let bannedJargonPatterns: [String] = [
        "hid\\+\\+",
        "\\bvid\\b",
        "\\bpid\\b",
        "iohidmanager",
        "\\bble\\b",
        "\\bcgevent\\b",
        "\\bevent tap\\b",
        "\\bbundle id\\b",
        "\\bdelta\\b"
    ]

    /// Returns `true` if `text` contains any banned technical jargon term.
    public static func containsBannedJargon(_ text: String) -> Bool {
        bannedJargonPatterns.contains { pattern in
            text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
        }
    }

    public static func text(
        _ key: LogitechStringKey,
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

    private static func english(_ key: LogitechStringKey) -> String {
        switch key {
        case .sectionTitle:
            return "Enhanced Logitech Mouse Support"
        case .sectionSubtitle:
            return "Optional controls for extra Logitech mouse features like the thumb wheel and gesture button. Stays completely off until you turn it on."
        case .bannerTitle:
            return "Logitech Mouse Detected"
        case .bannerMessage:
            return "Turn on Enhanced Logitech Mouse Support to customize the thumb wheel and gesture button on your mouse."
        case .enableEnhancedControls:
            return "Enable Enhanced Controls"
        case .dismissBanner:
            return "Not Now"
        case .thumbWheelTitle:
            return "Thumb Wheel"
        case .thumbWheelEnableToggle:
            return "Customize Thumb Wheel"
        case .thumbWheelLeftAction:
            return "Thumb Wheel Left"
        case .thumbWheelRightAction:
            return "Thumb Wheel Right"
        case .gestureButtonTitle:
            return "Gesture Button"
        case .gestureButtonEnableToggle:
            return "Customize Gesture Button"
        case .gestureButtonAction:
            return "Gesture Button Action"
        case .restoreAfterWakeToggle:
            return "Restore Mouse Controls After Sleep"
        case .restoreAfterWakeDesc:
            return "Automatically re-applies your thumb wheel and gesture button settings when your Mac wakes up or your mouse reconnects."
        case .bluetoothMultiDeviceCompatToggle:
            return "Bluetooth Multi-Device Compatibility (M720 & Similar)"
        case .bluetoothMultiDeviceCompatDesc:
            return "Improves extra button support for multi-device Bluetooth mice such as the M720 Triathlon without interfering with your keyboard."
        case .genericLogitechMouseName:
            return "Logitech Mouse"
        case .resetToDefaults:
            return "Reset to Defaults"
        case .resetToDefaultsAccessibilityHint:
            return "Turns off enhanced Logitech mouse support and restores default settings"
        }
    }

    private static func turkish(_ key: LogitechStringKey) -> String {
        switch key {
        case .sectionTitle:
            return "Gelişmiş Logitech Fare Desteği"
        case .sectionSubtitle:
            return "Başparmak tekerleği ve hareket tuşu gibi ek Logitech fare özellikleri için isteğe bağlı kontroller. Siz açana kadar tamamen kapalı kalır."
        case .bannerTitle:
            return "Logitech Fare Algılandı"
        case .bannerMessage:
            return "Farenizdeki başparmak tekerleğini ve hareket tuşunu özelleştirmek için Gelişmiş Logitech Fare Desteğini açın."
        case .enableEnhancedControls:
            return "Gelişmiş Kontrolleri Etkinleştir"
        case .dismissBanner:
            return "Şimdi Değil"
        case .thumbWheelTitle:
            return "Başparmak Tekerleği"
        case .thumbWheelEnableToggle:
            return "Başparmak Tekerleğini Özelleştir"
        case .thumbWheelLeftAction:
            return "Başparmak Tekerleği Sol"
        case .thumbWheelRightAction:
            return "Başparmak Tekerleği Sağ"
        case .gestureButtonTitle:
            return "Hareket Tuşu"
        case .gestureButtonEnableToggle:
            return "Hareket Tuşunu Özelleştir"
        case .gestureButtonAction:
            return "Hareket Tuşu Eylemi"
        case .restoreAfterWakeToggle:
            return "Uyku Sonrası Fare Kontrollerini Geri Yükle"
        case .restoreAfterWakeDesc:
            return "Mac’iniz uyandığında veya fareniz yeniden bağlandığında başparmak tekerleği ve hareket tuşu ayarlarınızı otomatik olarak yeniden uygular."
        case .bluetoothMultiDeviceCompatToggle:
            return "Bluetooth Çoklu Aygıt Uyumluluğu (M720 ve Benzerleri)"
        case .bluetoothMultiDeviceCompatDesc:
            return "M720 Triathlon gibi çoklu aygıt Bluetooth farelerde ek tuş desteğini klavyenizi etkilemeden iyileştirir."
        case .genericLogitechMouseName:
            return "Logitech Fare"
        case .resetToDefaults:
            return "Varsayılanlara Sıfırla"
        case .resetToDefaultsAccessibilityHint:
            return "Gelişmiş Logitech fare desteğini kapatır ve varsayılan ayarları geri yükler"
        }
    }

    private static func spanish(_ key: LogitechStringKey) -> String {
        switch key {
        case .sectionTitle:
            return "Compatibilidad mejorada para ratones Logitech"
        case .sectionSubtitle:
            return "Controles opcionales para funciones adicionales de ratones Logitech, como la rueda del pulgar y el botón de gestos. Permanece desactivado hasta que lo actives."
        case .bannerTitle:
            return "Ratón Logitech detectado"
        case .bannerMessage:
            return "Activa la compatibilidad mejorada para personalizar la rueda del pulgar y el botón de gestos de tu ratón."
        case .enableEnhancedControls:
            return "Activar controles mejorados"
        case .dismissBanner:
            return "Ahora no"
        case .thumbWheelTitle:
            return "Rueda del pulgar"
        case .thumbWheelEnableToggle:
            return "Personalizar rueda del pulgar"
        case .thumbWheelLeftAction:
            return "Rueda del pulgar hacia la izquierda"
        case .thumbWheelRightAction:
            return "Rueda del pulgar hacia la derecha"
        case .gestureButtonTitle:
            return "Botón de gestos"
        case .gestureButtonEnableToggle:
            return "Personalizar botón de gestos"
        case .gestureButtonAction:
            return "Acción del botón de gestos"
        case .restoreAfterWakeToggle:
            return "Restaurar controles del ratón tras el reposo"
        case .restoreAfterWakeDesc:
            return "Vuelve a aplicar automáticamente tus ajustes de la rueda del pulgar y el botón de gestos cuando el Mac se despierta o el ratón se reconecta."
        case .bluetoothMultiDeviceCompatToggle:
            return "Compatibilidad Bluetooth multidispositivo (M720 y similares)"
        case .bluetoothMultiDeviceCompatDesc:
            return "Mejora la compatibilidad de botones adicionales en ratones Bluetooth multidispositivo como el M720 Triathlon sin interferir con tu teclado."
        case .genericLogitechMouseName:
            return "Ratón Logitech"
        case .resetToDefaults:
            return "Restablecer valores predeterminados"
        case .resetToDefaultsAccessibilityHint:
            return "Desactiva la compatibilidad mejorada para ratones Logitech y restaura los ajustes predeterminados"
        }
    }

    private static func simplifiedChinese(_ key: LogitechStringKey) -> String {
        switch key {
        case .sectionTitle:
            return "增强型 Logitech 鼠标支持"
        case .sectionSubtitle:
            return "为 Logitech 鼠标的拇指滚轮和手势按键等扩展功能提供可选控制。在您手动开启前将保持完全关闭。"
        case .bannerTitle:
            return "检测到 Logitech 鼠标"
        case .bannerMessage:
            return "开启增强型 Logitech 鼠标支持，即可自定义鼠标上的拇指滚轮和手势按键。"
        case .enableEnhancedControls:
            return "启用增强控制"
        case .dismissBanner:
            return "暂不开启"
        case .thumbWheelTitle:
            return "拇指滚轮"
        case .thumbWheelEnableToggle:
            return "自定义拇指滚轮"
        case .thumbWheelLeftAction:
            return "拇指滚轮向左滚动"
        case .thumbWheelRightAction:
            return "拇指滚轮向右滚动"
        case .gestureButtonTitle:
            return "手势按键"
        case .gestureButtonEnableToggle:
            return "自定义手势按键"
        case .gestureButtonAction:
            return "手势按键操作"
        case .restoreAfterWakeToggle:
            return "睡眠唤醒后恢复鼠标控制"
        case .restoreAfterWakeDesc:
            return "当 Mac 从睡眠中唤醒或鼠标重新连接时，自动重新应用拇指滚轮和手势按键设置。"
        case .bluetoothMultiDeviceCompatToggle:
            return "蓝牙多设备兼容性（M720 及类似型号）"
        case .bluetoothMultiDeviceCompatDesc:
            return "提升 M720 Triathlon 等蓝牙多设备鼠标扩展按键的兼容性，且不会干扰您的键盘输入。"
        case .genericLogitechMouseName:
            return "Logitech 鼠标"
        case .resetToDefaults:
            return "恢复默认设置"
        case .resetToDefaultsAccessibilityHint:
            return "关闭增强型 Logitech 鼠标支持并恢复默认设置"
        }
    }

    private static func german(_ key: LogitechStringKey) -> String {
        switch key {
        case .sectionTitle:
            return "Erweiterte Logitech-Maus-Unterstützung"
        case .sectionSubtitle:
            return "Optionale Steuerung für zusätzliche Logitech-Mausfunktionen wie Daumenrad und Gestentaste. Bleibt vollständig ausgeschaltet, bis du sie aktivierst."
        case .bannerTitle:
            return "Logitech-Maus erkannt"
        case .bannerMessage:
            return "Aktiviere die erweiterte Logitech-Maus-Unterstützung, um Daumenrad und Gestentaste deiner Maus anzupassen."
        case .enableEnhancedControls:
            return "Erweiterte Steuerung aktivieren"
        case .dismissBanner:
            return "Später"
        case .thumbWheelTitle:
            return "Daumenrad"
        case .thumbWheelEnableToggle:
            return "Daumenrad anpassen"
        case .thumbWheelLeftAction:
            return "Daumenrad nach links"
        case .thumbWheelRightAction:
            return "Daumenrad nach rechts"
        case .gestureButtonTitle:
            return "Gestentaste"
        case .gestureButtonEnableToggle:
            return "Gestentaste anpassen"
        case .gestureButtonAction:
            return "Aktion für Gestentaste"
        case .restoreAfterWakeToggle:
            return "Maussteuerung nach Ruhezustand wiederherstellen"
        case .restoreAfterWakeDesc:
            return "Wendet deine Einstellungen für Daumenrad und Gestentaste automatisch wieder an, wenn dein Mac aufwacht oder die Maus neu verbunden wird."
        case .bluetoothMultiDeviceCompatToggle:
            return "Bluetooth-Mehrgeräte-Kompatibilität (M720 & ähnliche)"
        case .bluetoothMultiDeviceCompatDesc:
            return "Verbessert die Unterstützung zusätzlicher Tasten bei Bluetooth-Mehrgerätemäusen wie der M720 Triathlon, ohne deine Tastatur zu beeinflussen."
        case .genericLogitechMouseName:
            return "Logitech-Maus"
        case .resetToDefaults:
            return "Auf Standard zurücksetzen"
        case .resetToDefaultsAccessibilityHint:
            return "Schaltet die erweiterte Logitech-Maus-Unterstützung aus und stellt die Standardeinstellungen wieder her"
        }
    }

    private static func french(_ key: LogitechStringKey) -> String {
        switch key {
        case .sectionTitle:
            return "Prise en charge améliorée des souris Logitech"
        case .sectionSubtitle:
            return "Commandes facultatives pour les fonctions supplémentaires des souris Logitech, comme la molette pour le pouce et le bouton de geste. Reste totalement désactivé tant que vous ne l’activez pas."
        case .bannerTitle:
            return "Souris Logitech détectée"
        case .bannerMessage:
            return "Activez la prise en charge améliorée pour personnaliser la molette pour le pouce et le bouton de geste de votre souris."
        case .enableEnhancedControls:
            return "Activer les commandes améliorées"
        case .dismissBanner:
            return "Plus tard"
        case .thumbWheelTitle:
            return "Molette pour le pouce"
        case .thumbWheelEnableToggle:
            return "Personnaliser la molette pour le pouce"
        case .thumbWheelLeftAction:
            return "Molette pour le pouce vers la gauche"
        case .thumbWheelRightAction:
            return "Molette pour le pouce vers la droite"
        case .gestureButtonTitle:
            return "Bouton de geste"
        case .gestureButtonEnableToggle:
            return "Personnaliser le bouton de geste"
        case .gestureButtonAction:
            return "Action du bouton de geste"
        case .restoreAfterWakeToggle:
            return "Rétablir les commandes de la souris après la mise en veille"
        case .restoreAfterWakeDesc:
            return "Réapplique automatiquement vos réglages de la molette et du bouton de geste lorsque votre Mac sort de veille ou que la souris se reconnecte."
        case .bluetoothMultiDeviceCompatToggle:
            return "Compatibilité Bluetooth multi-appareils (M720 et similaires)"
        case .bluetoothMultiDeviceCompatDesc:
            return "Améliore la prise en charge des boutons supplémentaires sur les souris Bluetooth multi-appareils comme la M720 Triathlon sans perturber votre clavier."
        case .genericLogitechMouseName:
            return "Souris Logitech"
        case .resetToDefaults:
            return "Réinitialiser par défaut"
        case .resetToDefaultsAccessibilityHint:
            return "Désactive la prise en charge améliorée des souris Logitech et rétablit les réglages par défaut"
        }
    }

    private static func italian(_ key: LogitechStringKey) -> String {
        switch key {
        case .sectionTitle:
            return "Supporto avanzato per mouse Logitech"
        case .sectionSubtitle:
            return "Controlli opzionali per funzioni aggiuntive dei mouse Logitech come la rotella per il pollice e il pulsante gesti. Resta completamente disattivato finché non lo attivi."
        case .bannerTitle:
            return "Mouse Logitech rilevato"
        case .bannerMessage:
            return "Attiva il supporto avanzato per personalizzare la rotella per il pollice e il pulsante gesti del tuo mouse."
        case .enableEnhancedControls:
            return "Attiva controlli avanzati"
        case .dismissBanner:
            return "Non ora"
        case .thumbWheelTitle:
            return "Rotella per il pollice"
        case .thumbWheelEnableToggle:
            return "Personalizza rotella per il pollice"
        case .thumbWheelLeftAction:
            return "Rotella per il pollice a sinistra"
        case .thumbWheelRightAction:
            return "Rotella per il pollice a destra"
        case .gestureButtonTitle:
            return "Pulsante gesti"
        case .gestureButtonEnableToggle:
            return "Personalizza pulsante gesti"
        case .gestureButtonAction:
            return "Azione del pulsante gesti"
        case .restoreAfterWakeToggle:
            return "Ripristina i controlli del mouse dopo lo stop"
        case .restoreAfterWakeDesc:
            return "Riapplica automaticamente le impostazioni della rotella per il pollice e del pulsante gesti quando il Mac si riattiva o il mouse si riconnette."
        case .bluetoothMultiDeviceCompatToggle:
            return "Compatibilità Bluetooth multi-dispositivo (M720 e simili)"
        case .bluetoothMultiDeviceCompatDesc:
            return "Migliora il supporto dei pulsanti aggiuntivi per i mouse Bluetooth multi-dispositivo come M720 Triathlon senza interferire con la tastiera."
        case .genericLogitechMouseName:
            return "Mouse Logitech"
        case .resetToDefaults:
            return "Ripristina predefiniti"
        case .resetToDefaultsAccessibilityHint:
            return "Disattiva il supporto avanzato per mouse Logitech e ripristina le impostazioni predefinite"
        }
    }

    private static func russian(_ key: LogitechStringKey) -> String {
        switch key {
        case .sectionTitle:
            return "Расширенная поддержка мышей Logitech"
        case .sectionSubtitle:
            return "Дополнительные настройки для функций мышей Logitech, таких как колёсико под большой палец и кнопка жестов. Полностью отключено, пока вы не включите его."
        case .bannerTitle:
            return "Обнаружена мышь Logitech"
        case .bannerMessage:
            return "Включите расширенную поддержку мышей Logitech, чтобы настроить колёсико под большой палец и кнопку жестов."
        case .enableEnhancedControls:
            return "Включить расширенное управление"
        case .dismissBanner:
            return "Не сейчас"
        case .thumbWheelTitle:
            return "Колёсико под большой палец"
        case .thumbWheelEnableToggle:
            return "Настроить колёсико под большой палец"
        case .thumbWheelLeftAction:
            return "Колёсико влево"
        case .thumbWheelRightAction:
            return "Колёсико вправо"
        case .gestureButtonTitle:
            return "Кнопка жестов"
        case .gestureButtonEnableToggle:
            return "Настроить кнопку жестов"
        case .gestureButtonAction:
            return "Действие кнопки жестов"
        case .restoreAfterWakeToggle:
            return "Восстанавливать управление мышью после сна"
        case .restoreAfterWakeDesc:
            return "Автоматически восстанавливает настройки колёсика и кнопки жестов после пробуждения Mac или повторного подключения мыши."
        case .bluetoothMultiDeviceCompatToggle:
            return "Совместимость с многоустройственными мышами Bluetooth (M720 и аналоги)"
        case .bluetoothMultiDeviceCompatDesc:
            return "Улучшает работу дополнительных кнопок на мышах Bluetooth для нескольких устройств (например, M720 Triathlon), не мешая клавиатуре."
        case .genericLogitechMouseName:
            return "Мышь Logitech"
        case .resetToDefaults:
            return "Сбросить по умолчанию"
        case .resetToDefaultsAccessibilityHint:
            return "Отключает расширенную поддержку мышей Logitech и возвращает настройки по умолчанию"
        }
    }
}
