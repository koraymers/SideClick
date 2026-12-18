import Foundation

/// Plain-language, jargon-free keys for mouse control health, recovery status, and "What happened?" guidance.
public enum CoreResilienceStringKey: String, CaseIterable, Sendable {
    case statusHealthyTitle
    case statusHealthyDetail
    case statusStoppedTitle
    case statusStoppedDetail
    case statusRecoveredTitle
    case statusRecoveredBusyDetail
    case statusRecoveredProtectedInputDetail
    case statusFailedTitle
    case statusFailedDetail
    case whatHappenedLabel
    case recoveryActionRetry
    case recoveryActionOpenPermissions
    case wakeRefreshedNotice
}

/// Self-contained 8-language localization helper (`en`, `tr`, `es`, `zh-Hans`, `de`, `fr`, `it`, `ru`)
/// for core mouse-control resilience states. Zero technical jargon.
public enum CoreResilienceStrings {
    public static func text(
        _ key: CoreResilienceStringKey,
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

    /// Plain-language headline describing the current mouse-control health status.
    public static func statusTitle(
        for status: TapHealthStatus,
        language: AppLanguage = AppLanguage.current
    ) -> String {
        switch status {
        case .healthy:
            return text(.statusHealthyTitle, language: language)
        case .stopped:
            return text(.statusStoppedTitle, language: language)
        case .recovered:
            return text(.statusRecoveredTitle, language: language)
        case .failedToCreate:
            return text(.statusFailedTitle, language: language)
        }
    }

    /// Plain-language "What happened?" explanation for the current mouse-control health status.
    public static func whatHappenedDetail(
        for status: TapHealthStatus,
        language: AppLanguage = AppLanguage.current
    ) -> String {
        switch status {
        case .healthy:
            return text(.statusHealthyDetail, language: language)
        case .stopped:
            return text(.statusStoppedDetail, language: language)
        case .recovered(_, let reason):
            switch reason {
            case .timeout:
                return text(.statusRecoveredBusyDetail, language: language)
            case .userInput:
                return text(.statusRecoveredProtectedInputDetail, language: language)
            }
        case .failedToCreate:
            return text(.statusFailedDetail, language: language)
        }
    }

    /// Plain-language summary showing how many times mouse control was automatically restored.
    public static func recoveredSummary(
        count: Int,
        lastReason: TapDisableReason,
        language: AppLanguage = AppLanguage.current
    ) -> String {
        let safeCount = max(1, count)
        let detail = whatHappenedDetail(
            for: .recovered(count: safeCount, lastReason: lastReason),
            language: language
        )
        let counter: String
        switch language {
        case .english:
            counter = safeCount == 1
                ? "Automatically restored 1 time."
                : "Automatically restored \(safeCount) times."
        case .turkish:
            counter = "Otomatik olarak \(safeCount) kez yenilendi."
        case .spanish:
            counter = safeCount == 1
                ? "Restablecido automáticamente 1 vez."
                : "Restablecido automáticamente \(safeCount) veces."
        case .simplifiedChinese:
            counter = "已自动恢复 \(safeCount) 次。"
        case .german:
            counter = safeCount == 1
                ? "1 Mal automatisch wiederhergestellt."
                : "\(safeCount) Mal automatisch wiederhergestellt."
        case .french:
            counter = safeCount == 1
                ? "Rétabli automatiquement 1 fois."
                : "Rétabli automatiquement \(safeCount) fois."
        case .italian:
            counter = safeCount == 1
                ? "Ripristinato automaticamente 1 volta."
                : "Ripristinato automaticamente \(safeCount) volte."
        case .russian:
            counter = "Автоматически восстановлено раз: \(safeCount)."
        }
        return "\(detail) \(counter)"
    }

    private static func english(_ key: CoreResilienceStringKey) -> String {
        switch key {
        case .statusHealthyTitle:
            return "Mouse control is active"
        case .statusHealthyDetail:
            return "SideClick is responding normally to your mouse buttons and scroll wheel."
        case .statusStoppedTitle:
            return "Mouse control is paused"
        case .statusStoppedDetail:
            return "Mouse shortcuts and smooth scrolling are currently turned off."
        case .statusRecoveredTitle:
            return "Mouse control restored automatically"
        case .statusRecoveredBusyDetail:
            return "macOS briefly paused mouse control while your Mac was busy. SideClick restored it automatically."
        case .statusRecoveredProtectedInputDetail:
            return "macOS temporarily paused mouse control during a protected input screen. SideClick restored it automatically."
        case .statusFailedTitle:
            return "Mouse control could not start"
        case .statusFailedDetail:
            return "macOS prevented SideClick from listening to your mouse. Open Privacy & Security Settings, enable Accessibility for SideClick, and try again."
        case .whatHappenedLabel:
            return "What happened?"
        case .recoveryActionRetry:
            return "Reconnect Mouse Control"
        case .recoveryActionOpenPermissions:
            return "Open Privacy Settings"
        case .wakeRefreshedNotice:
            return "Mouse control refreshed after your Mac woke from sleep."
        }
    }

    private static func turkish(_ key: CoreResilienceStringKey) -> String {
        switch key {
        case .statusHealthyTitle:
            return "Fare kontrolü etkin"
        case .statusHealthyDetail:
            return "SideClick, fare tuşlarınıza ve kaydırma tekerleğinize normal şekilde yanıt veriyor."
        case .statusStoppedTitle:
            return "Fare kontrolü durduruldu"
        case .statusStoppedDetail:
            return "Fare kısayolları ve akıcı kaydırma şu anda kapalı."
        case .statusRecoveredTitle:
            return "Fare kontrolü otomatik olarak yenilendi"
        case .statusRecoveredBusyDetail:
            return "Mac'iniz meşgulken macOS fare kontrolünü kısa süreliğine duraklattı. SideClick bunu otomatik olarak geri yükledi."
        case .statusRecoveredProtectedInputDetail:
            return "macOS, korumalı bir giriş ekranı sırasında fare kontrolünü geçici olarak duraklattı. SideClick bunu otomatik olarak geri yükledi."
        case .statusFailedTitle:
            return "Fare kontrolü başlatılamadı"
        case .statusFailedDetail:
            return "macOS, SideClick'in farenizi dinlemesini engelledi. Gizlilik ve Güvenlik Ayarları'nı açın, SideClick için Erişilebilirlik iznini etkinleştirip tekrar deneyin."
        case .whatHappenedLabel:
            return "Ne oldu?"
        case .recoveryActionRetry:
            return "Fare Kontrolünü Yeniden Bağla"
        case .recoveryActionOpenPermissions:
            return "Gizlilik Ayarlarını Aç"
        case .wakeRefreshedNotice:
            return "Mac'iniz uykudan uyandıktan sonra fare kontrolü yenilendi."
        }
    }

    private static func spanish(_ key: CoreResilienceStringKey) -> String {
        switch key {
        case .statusHealthyTitle:
            return "El control del ratón está activo"
        case .statusHealthyDetail:
            return "SideClick responde con normalidad a los botones y la rueda de tu ratón."
        case .statusStoppedTitle:
            return "El control del ratón está detenido"
        case .statusStoppedDetail:
            return "Los atajos del ratón y el desplazamiento suave están desactivados."
        case .statusRecoveredTitle:
            return "Control del ratón restablecido automáticamente"
        case .statusRecoveredBusyDetail:
            return "macOS pausó brevemente el control del ratón mientras tu Mac estaba ocupado. SideClick lo restableció automáticamente."
        case .statusRecoveredProtectedInputDetail:
            return "macOS pausó temporalmente el control del ratón durante una pantalla de entrada protegida. SideClick lo restableció automáticamente."
        case .statusFailedTitle:
            return "No se pudo iniciar el control del ratón"
        case .statusFailedDetail:
            return "macOS impidió que SideClick escuche tu ratón. Abre Privacidad y seguridad, activa Accesibilidad para SideClick e inténtalo de nuevo."
        case .whatHappenedLabel:
            return "¿Qué ocurrió?"
        case .recoveryActionRetry:
            return "Reconectar control del ratón"
        case .recoveryActionOpenPermissions:
            return "Abrir ajustes de privacidad"
        case .wakeRefreshedNotice:
            return "El control del ratón se actualizó tras reactivar tu Mac."
        }
    }

    private static func simplifiedChinese(_ key: CoreResilienceStringKey) -> String {
        switch key {
        case .statusHealthyTitle:
            return "鼠标控制已启用"
        case .statusHealthyDetail:
            return "SideClick 正在正常响应您的鼠标按键和滚轮操作。"
        case .statusStoppedTitle:
            return "鼠标控制已暂停"
        case .statusStoppedDetail:
            return "鼠标快捷键和平滑滚动当前已关闭。"
        case .statusRecoveredTitle:
            return "鼠标控制已自动恢复"
        case .statusRecoveredBusyDetail:
            return "在 Mac 繁忙时，macOS 曾短暂暂停鼠标控制。SideClick 已自动恢复。"
        case .statusRecoveredProtectedInputDetail:
            return "在受保护的输入界面中，macOS 曾临时暂停鼠标控制。SideClick 已自动恢复。"
        case .statusFailedTitle:
            return "无法启动鼠标控制"
        case .statusFailedDetail:
            return "macOS 阻止了 SideClick 响应您的鼠标。请打开“隐私与安全性”设置，为 SideClick 开启“辅助功能”权限后重试。"
        case .whatHappenedLabel:
            return "发生了什么？"
        case .recoveryActionRetry:
            return "重新连接鼠标控制"
        case .recoveryActionOpenPermissions:
            return "打开隐私设置"
        case .wakeRefreshedNotice:
            return "Mac 从睡眠唤醒后，鼠标控制已自动刷新。"
        }
    }

    private static func german(_ key: CoreResilienceStringKey) -> String {
        switch key {
        case .statusHealthyTitle:
            return "Maussteuerung ist aktiv"
        case .statusHealthyDetail:
            return "SideClick reagiert normal auf deine Maustasten und dein Mausrad."
        case .statusStoppedTitle:
            return "Maussteuerung ist angehalten"
        case .statusStoppedDetail:
            return "Mauskurzbefehle und flüssiges Scrollen sind derzeit ausgeschaltet."
        case .statusRecoveredTitle:
            return "Maussteuerung automatisch wiederhergestellt"
        case .statusRecoveredBusyDetail:
            return "macOS hat die Maussteuerung kurz pausiert, während dein Mac ausgelastet war. SideClick hat sie automatisch wiederhergestellt."
        case .statusRecoveredProtectedInputDetail:
            return "macOS hat die Maussteuerung während einer geschützten Eingabe vorübergehend pausiert. SideClick hat sie automatisch wiederhergestellt."
        case .statusFailedTitle:
            return "Maussteuerung konnte nicht gestartet werden"
        case .statusFailedDetail:
            return "macOS hat verhindert, dass SideClick auf deine Maus reagiert. Öffne Datenschutz & Sicherheit, aktiviere Bedienungshilfen für SideClick und versuche es erneut."
        case .whatHappenedLabel:
            return "Was ist passiert?"
        case .recoveryActionRetry:
            return "Maussteuerung neu verbinden"
        case .recoveryActionOpenPermissions:
            return "Datenschutzeinstellungen öffnen"
        case .wakeRefreshedNotice:
            return "Die Maussteuerung wurde nach dem Aufwachen deines Mac aktualisiert."
        }
    }

    private static func french(_ key: CoreResilienceStringKey) -> String {
        switch key {
        case .statusHealthyTitle:
            return "Le contrôle de la souris est actif"
        case .statusHealthyDetail:
            return "SideClick répond normalement aux boutons et à la molette de votre souris."
        case .statusStoppedTitle:
            return "Le contrôle de la souris est en pause"
        case .statusStoppedDetail:
            return "Les raccourcis de la souris et le défilement fluide sont actuellement désactivés."
        case .statusRecoveredTitle:
            return "Contrôle de la souris rétabli automatiquement"
        case .statusRecoveredBusyDetail:
            return "macOS a brièvement mis en pause le contrôle de la souris pendant que votre Mac était occupé. SideClick l'a rétabli automatiquement."
        case .statusRecoveredProtectedInputDetail:
            return "macOS a temporairement suspendu le contrôle de la souris lors d'une saisie protégée. SideClick l'a rétabli automatiquement."
        case .statusFailedTitle:
            return "Impossible de démarrer le contrôle de la souris"
        case .statusFailedDetail:
            return "macOS a empêché SideClick d'écouter votre souris. Ouvrez Confidentialité et sécurité, activez Accessibilité pour SideClick, puis réessayez."
        case .whatHappenedLabel:
            return "Que s'est-il passé ?"
        case .recoveryActionRetry:
            return "Reconnecter le contrôle de la souris"
        case .recoveryActionOpenPermissions:
            return "Ouvrir les réglages de confidentialité"
        case .wakeRefreshedNotice:
            return "Le contrôle de la souris a été actualisé après la sortie de veille de votre Mac."
        }
    }

    private static func italian(_ key: CoreResilienceStringKey) -> String {
        switch key {
        case .statusHealthyTitle:
            return "Il controllo del mouse è attivo"
        case .statusHealthyDetail:
            return "SideClick risponde normalmente ai pulsanti e alla rotellina del mouse."
        case .statusStoppedTitle:
            return "Il controllo del mouse è in pausa"
        case .statusStoppedDetail:
            return "Le scorciatoie del mouse e lo scorrimento fluido sono attualmente disattivati."
        case .statusRecoveredTitle:
            return "Controllo del mouse ripristinato automaticamente"
        case .statusRecoveredBusyDetail:
            return "macOS ha messo brevemente in pausa il controllo del mouse mentre il Mac era occupato. SideClick lo ha ripristinato automaticamente."
        case .statusRecoveredProtectedInputDetail:
            return "macOS ha sospeso temporaneamente il controllo del mouse durante una schermata protetta. SideClick lo ha ripristinato automaticamente."
        case .statusFailedTitle:
            return "Impossibile avviare il controllo del mouse"
        case .statusFailedDetail:
            return "macOS ha impedito a SideClick di rilevare il mouse. Apri Privacy e sicurezza, attiva Accessibilità per SideClick e riprova."
        case .whatHappenedLabel:
            return "Cosa è successo?"
        case .recoveryActionRetry:
            return "Riconnetti controllo del mouse"
        case .recoveryActionOpenPermissions:
            return "Apri impostazioni sulla privacy"
        case .wakeRefreshedNotice:
            return "Il controllo del mouse è stato aggiornato al risveglio del Mac."
        }
    }

    private static func russian(_ key: CoreResilienceStringKey) -> String {
        switch key {
        case .statusHealthyTitle:
            return "Управление мышью активно"
        case .statusHealthyDetail:
            return "SideClick штатно реагирует на кнопки и колёсико вашей мыши."
        case .statusStoppedTitle:
            return "Управление мышью приостановлено"
        case .statusStoppedDetail:
            return "Быстрые действия мыши и плавная прокрутка сейчас отключены."
        case .statusRecoveredTitle:
            return "Управление мышью восстановлено автоматически"
        case .statusRecoveredBusyDetail:
            return "macOS ненадолго приостановила управление мышью при высокой нагрузке. SideClick автоматически восстановил работу."
        case .statusRecoveredProtectedInputDetail:
            return "macOS временно приостановила управление мышью на защищённом экране ввода. SideClick автоматически восстановил работу."
        case .statusFailedTitle:
            return "Не удалось запустить управление мышью"
        case .statusFailedDetail:
            return "macOS ограничила доступ SideClick к мыши. Откройте «Конфиденциальность и безопасность», включите «Универсальный доступ» для SideClick и попробуйте снова."
        case .whatHappenedLabel:
            return "Что произошло?"
        case .recoveryActionRetry:
            return "Переподключить управление мышью"
        case .recoveryActionOpenPermissions:
            return "Открыть настройки конфиденциальности"
        case .wakeRefreshedNotice:
            return "Управление мышью обновлено после выхода Mac из режима сна."
        }
    }
}
