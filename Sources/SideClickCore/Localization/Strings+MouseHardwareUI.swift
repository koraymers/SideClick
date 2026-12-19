import Foundation

/// 8-language jargon-free strings for the Mouse Hardware Preview states
/// (no-mouse-detected preview, rescan button, detected extra buttons count badge).
public enum MouseHardwareUIStringKey: String, CaseIterable, Sendable {
    case noMouseDetectedTitle
    case noMouseDetectedSubtitle
    case rescanMouseButton
    case detectedBadge
    case extraButtonsSingle
    case extraButtonsPlural
    case logitechDetectedAccessibilityLabel
}

public enum MouseHardwareUIStrings: Sendable {
    public static func text(
        _ key: MouseHardwareUIStringKey,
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

    public static func extraButtonsSummary(
        extraCount: Int,
        language: AppLanguage = AppLanguage.current
    ) -> String {
        let clamped = max(0, extraCount)
        let suffix = (clamped == 1)
            ? text(.extraButtonsSingle, language: language)
            : text(.extraButtonsPlural, language: language)
        return "\(clamped) \(suffix)"
    }

    private static func english(_ key: MouseHardwareUIStringKey) -> String {
        switch key {
        case .noMouseDetectedTitle: return "No External Mouse Detected"
        case .noMouseDetectedSubtitle: return "Connect a USB or Bluetooth mouse to preview its buttons and assign shortcuts automatically."
        case .rescanMouseButton: return "Rescan Mouse"
        case .detectedBadge: return "Connected"
        case .extraButtonsSingle: return "extra button"
        case .extraButtonsPlural: return "extra buttons"
        case .logitechDetectedAccessibilityLabel: return "Logitech mouse detected"
        }
    }

    private static func turkish(_ key: MouseHardwareUIStringKey) -> String {
        switch key {
        case .noMouseDetectedTitle: return "Harici Fare Algılanmadı"
        case .noMouseDetectedSubtitle: return "Bir USB veya Bluetooth fare bağlayın. Bağlandığında üzerindeki ekstra tuşlar otomatik algılanıp burada önizlenir."
        case .rescanMouseButton: return "Fareyi Yeniden Tara"
        case .detectedBadge: return "Bağlı"
        case .extraButtonsSingle: return "ekstra tuş"
        case .extraButtonsPlural: return "ekstra tuş"
        case .logitechDetectedAccessibilityLabel: return "Logitech fare algılandı"
        }
    }

    private static func spanish(_ key: MouseHardwareUIStringKey) -> String {
        switch key {
        case .noMouseDetectedTitle: return "No se detectó ningún ratón externo"
        case .noMouseDetectedSubtitle: return "Conecta un ratón USB o Bluetooth para ver automáticamente sus botones adicionales y asignar atajos."
        case .rescanMouseButton: return "Volver a buscar ratón"
        case .detectedBadge: return "Conectado"
        case .extraButtonsSingle: return "botón adicional"
        case .extraButtonsPlural: return "botones adicionales"
        case .logitechDetectedAccessibilityLabel: return "Ratón Logitech detectado"
        }
    }

    private static func simplifiedChinese(_ key: MouseHardwareUIStringKey) -> String {
        switch key {
        case .noMouseDetectedTitle: return "未检测到外接鼠标"
        case .noMouseDetectedSubtitle: return "连接 USB 或蓝牙鼠标后，系统将自动识别其额外按键并在此预览。"
        case .rescanMouseButton: return "重新扫描鼠标"
        case .detectedBadge: return "已连接"
        case .extraButtonsSingle: return "个额外按键"
        case .extraButtonsPlural: return "个额外按键"
        case .logitechDetectedAccessibilityLabel: return "已检测到 Logitech 鼠标"
        }
    }

    private static func german(_ key: MouseHardwareUIStringKey) -> String {
        switch key {
        case .noMouseDetectedTitle: return "Keine externe Maus erkannt"
        case .noMouseDetectedSubtitle: return "Schließe eine USB- oder Bluetooth-Maus an, um ihre Zusatztasten automatisch hier anzuzeigen."
        case .rescanMouseButton: return "Maus erneut suchen"
        case .detectedBadge: return "Verbunden"
        case .extraButtonsSingle: return "Zusatztaste"
        case .extraButtonsPlural: return "Zusatztasten"
        case .logitechDetectedAccessibilityLabel: return "Logitech-Maus erkannt"
        }
    }

    private static func french(_ key: MouseHardwareUIStringKey) -> String {
        switch key {
        case .noMouseDetectedTitle: return "Aucune souris externe détectée"
        case .noMouseDetectedSubtitle: return "Connectez une souris USB ou Bluetooth pour détecter automatiquement ses boutons supplémentaires ici."
        case .rescanMouseButton: return "Rechercher la souris"
        case .detectedBadge: return "Connectée"
        case .extraButtonsSingle: return "bouton supplémentaire"
        case .extraButtonsPlural: return "boutons supplémentaires"
        case .logitechDetectedAccessibilityLabel: return "Souris Logitech détectée"
        }
    }

    private static func italian(_ key: MouseHardwareUIStringKey) -> String {
        switch key {
        case .noMouseDetectedTitle: return "Nessun mouse esterno rilevato"
        case .noMouseDetectedSubtitle: return "Collega un mouse USB o Bluetooth per rilevare automaticamente i pulsanti extra e vederli qui in anteprima."
        case .rescanMouseButton: return "Cerca di nuovo il mouse"
        case .detectedBadge: return "Connesso"
        case .extraButtonsSingle: return "pulsante extra"
        case .extraButtonsPlural: return "pulsanti extra"
        case .logitechDetectedAccessibilityLabel: return "Mouse Logitech rilevato"
        }
    }

    private static func russian(_ key: MouseHardwareUIStringKey) -> String {
        switch key {
        case .noMouseDetectedTitle: return "Внешняя мышь не обнаружена"
        case .noMouseDetectedSubtitle: return "Подключите USB- или Bluetooth-мышь, чтобы автоматически определить её дополнительные кнопки."
        case .rescanMouseButton: return "Повторить поиск"
        case .detectedBadge: return "Подключена"
        case .extraButtonsSingle: return "доп. кнопка"
        case .extraButtonsPlural: return "доп. кнопок"
        case .logitechDetectedAccessibilityLabel: return "Обнаружена мышь Logitech"
        }
    }
}
