import Foundation

/// Phase 5 Full Backup & Selective Export/Import localization keys (`US-12.1`).
/// Kept self-contained in `Strings+Backup.swift` for parallel-lane merge safety.
public enum BackupStringKey: String, CaseIterable, Sendable {
    case exportFullBackup
    case selectiveExport
    case importBackup
    case scopeFullSettingsBackup
    case scopeAppProfilesOnly
    case scopeGesturesOnly
    case scopeMacrosOnly
    case reviewSensitiveActionsTitle
    case reviewSensitiveActionsMessage
    case importAnyway
    case cancelImport
    case privacyHistoryExcludedNote
    case backupImportedSuccessfully
    case invalidBackupFile
    case errorFileTooLarge
    case errorUnsupportedVersion
    case errorMissingPayload
    case errorConfirmationRequired
    case dangerousActionForceQuit
    case dangerousActionLockScreen
    case dangerousActionTypeText
    case dangerousActionCustomTextBar
}

/// 8-language (`en`, `tr`, `es`, `zh-Hans`, `de`, `fr`, `it`, `ru`) jargon-free copy
/// for Full Backup & Selective Export/Import (`US-12.1`).
public enum BackupStrings: Sendable {
    public static func text(
        _ key: BackupStringKey,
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

    private static func english(_ key: BackupStringKey) -> String {
        switch key {
        case .exportFullBackup:
            return "Export Full Backup"
        case .selectiveExport:
            return "Selective Export"
        case .importBackup:
            return "Import Backup"
        case .scopeFullSettingsBackup:
            return "Full Settings Backup"
        case .scopeAppProfilesOnly:
            return "Per-App Profiles Only"
        case .scopeGesturesOnly:
            return "Gestures Only"
        case .scopeMacrosOnly:
            return "Macros Only"
        case .reviewSensitiveActionsTitle:
            return "Review Sensitive Actions Before Importing"
        case .reviewSensitiveActionsMessage:
            return "This backup includes actions that can type text, lock your screen, or force quit apps. Review before importing."
        case .importAnyway:
            return "Import Anyway"
        case .cancelImport:
            return "Cancel Import"
        case .privacyHistoryExcludedNote:
            return "Clipboard and Downloads history are never included in backups."
        case .backupImportedSuccessfully:
            return "Backup Imported Successfully"
        case .invalidBackupFile:
            return "Invalid Backup File"
        case .errorFileTooLarge:
            return "This backup file is too large to import."
        case .errorUnsupportedVersion:
            return "This backup was created with a newer version of SideClick. Update SideClick before importing."
        case .errorMissingPayload:
            return "This backup file does not contain the selected settings."
        case .errorConfirmationRequired:
            return "Review and confirm sensitive actions before importing this backup."
        case .dangerousActionForceQuit:
            return "Force Quit Applications"
        case .dangerousActionLockScreen:
            return "Lock Screen"
        case .dangerousActionTypeText:
            return "Type Text"
        case .dangerousActionCustomTextBar:
            return "Custom Text Bar Action"
        }
    }

    private static func turkish(_ key: BackupStringKey) -> String {
        switch key {
        case .exportFullBackup:
            return "Tam Yedek Dışa Aktar"
        case .selectiveExport:
            return "Seçmeli Dışa Aktar"
        case .importBackup:
            return "Yedeği İçe Aktar"
        case .scopeFullSettingsBackup:
            return "Tam Ayar Yedeği"
        case .scopeAppProfilesOnly:
            return "Yalnızca Uygulama Profilleri"
        case .scopeGesturesOnly:
            return "Yalnızca Hareketler"
        case .scopeMacrosOnly:
            return "Yalnızca Makrolar"
        case .reviewSensitiveActionsTitle:
            return "İçe Aktarmadan Önce Hassas Eylemleri İnceleyin"
        case .reviewSensitiveActionsMessage:
            return "Bu yedek metin yazabilen, ekranınızı kilitleyebilen veya uygulamaları zorla kapatabilen eylemler içeriyor. İçe aktarmadan önce inceleyin."
        case .importAnyway:
            return "Yine de İçe Aktar"
        case .cancelImport:
            return "İçe Aktarmayı İptal Et"
        case .privacyHistoryExcludedNote:
            return "Pano ve İndirilenler geçmişi yedeklere hiçbir zaman dahil edilmez."
        case .backupImportedSuccessfully:
            return "Yedek Başarıyla İçe Aktarıldı"
        case .invalidBackupFile:
            return "Geçersiz Yedek Dosyası"
        case .errorFileTooLarge:
            return "Bu yedek dosyası içe aktarılamayacak kadar büyük."
        case .errorUnsupportedVersion:
            return "Bu yedek SideClick'in daha yeni bir sürümüyle oluşturulmuş. İçe aktarmadan önce SideClick'i güncelleyin."
        case .errorMissingPayload:
            return "Bu yedek dosyası seçilen ayarları içermiyor."
        case .errorConfirmationRequired:
            return "Bu yedeği içe aktarmadan önce hassas eylemleri inceleyip onaylayın."
        case .dangerousActionForceQuit:
            return "Uygulamaları Zorla Kapat"
        case .dangerousActionLockScreen:
            return "Ekranı Kilitle"
        case .dangerousActionTypeText:
            return "Metin Yaz"
        case .dangerousActionCustomTextBar:
            return "Özel Metin Çubuğu Aksiyonu"
        }
    }

    private static func spanish(_ key: BackupStringKey) -> String {
        switch key {
        case .exportFullBackup:
            return "Exportar copia de seguridad completa"
        case .selectiveExport:
            return "Exportación selectiva"
        case .importBackup:
            return "Importar copia de seguridad"
        case .scopeFullSettingsBackup:
            return "Copia de seguridad completa de ajustes"
        case .scopeAppProfilesOnly:
            return "Solo perfiles por app"
        case .scopeGesturesOnly:
            return "Solo gestos"
        case .scopeMacrosOnly:
            return "Solo macros"
        case .reviewSensitiveActionsTitle:
            return "Revisa las acciones sensibles antes de importar"
        case .reviewSensitiveActionsMessage:
            return "Esta copia de seguridad incluye acciones que pueden escribir texto, bloquear la pantalla o forzar la salida de apps. Revísala antes de importar."
        case .importAnyway:
            return "Importar de todos modos"
        case .cancelImport:
            return "Cancelar importación"
        case .privacyHistoryExcludedNote:
            return "El historial del portapapeles y de Descargas nunca se incluye en las copias de seguridad."
        case .backupImportedSuccessfully:
            return "Copia de seguridad importada correctamente"
        case .invalidBackupFile:
            return "Archivo de copia de seguridad no válido"
        case .errorFileTooLarge:
            return "Este archivo de copia de seguridad es demasiado grande para importarlo."
        case .errorUnsupportedVersion:
            return "Esta copia de seguridad se creó con una versión más reciente de SideClick. Actualiza SideClick antes de importar."
        case .errorMissingPayload:
            return "Este archivo de copia de seguridad no contiene los ajustes seleccionados."
        case .errorConfirmationRequired:
            return "Revisa y confirma las acciones sensibles antes de importar esta copia de seguridad."
        case .dangerousActionForceQuit:
            return "Forzar salida de apps"
        case .dangerousActionLockScreen:
            return "Bloquear pantalla"
        case .dangerousActionTypeText:
            return "Escribir texto"
        case .dangerousActionCustomTextBar:
            return "Acción personalizada de barra de texto"
        }
    }

    private static func simplifiedChinese(_ key: BackupStringKey) -> String {
        switch key {
        case .exportFullBackup:
            return "导出完整备份"
        case .selectiveExport:
            return "选择性导出"
        case .importBackup:
            return "导入备份"
        case .scopeFullSettingsBackup:
            return "完整设置备份"
        case .scopeAppProfilesOnly:
            return "仅各应用配置"
        case .scopeGesturesOnly:
            return "仅手势"
        case .scopeMacrosOnly:
            return "仅宏"
        case .reviewSensitiveActionsTitle:
            return "导入前请检查敏感操作"
        case .reviewSensitiveActionsMessage:
            return "此备份包含可输入文本、锁定屏幕或强制退出应用的操作。请在导入前仔细检查。"
        case .importAnyway:
            return "仍然导入"
        case .cancelImport:
            return "取消导入"
        case .privacyHistoryExcludedNote:
            return "备份绝不会包含剪贴板和下载历史记录。"
        case .backupImportedSuccessfully:
            return "备份导入成功"
        case .invalidBackupFile:
            return "无效的备份文件"
        case .errorFileTooLarge:
            return "此备份文件过大，无法导入。"
        case .errorUnsupportedVersion:
            return "此备份由更新版本的 SideClick 创建。请先更新 SideClick 再导入。"
        case .errorMissingPayload:
            return "此备份文件不包含所选的设置内容。"
        case .errorConfirmationRequired:
            return "导入此备份前，请先检查并确认敏感操作。"
        case .dangerousActionForceQuit:
            return "强制退出应用程序"
        case .dangerousActionLockScreen:
            return "锁定屏幕"
        case .dangerousActionTypeText:
            return "输入文本"
        case .dangerousActionCustomTextBar:
            return "自定义文本栏操作"
        }
    }

    private static func german(_ key: BackupStringKey) -> String {
        switch key {
        case .exportFullBackup:
            return "Vollständiges Backup exportieren"
        case .selectiveExport:
            return "Auswahl exportieren"
        case .importBackup:
            return "Backup importieren"
        case .scopeFullSettingsBackup:
            return "Vollständiges Einstellungs-Backup"
        case .scopeAppProfilesOnly:
            return "Nur App-Profile"
        case .scopeGesturesOnly:
            return "Nur Gesten"
        case .scopeMacrosOnly:
            return "Nur Makros"
        case .reviewSensitiveActionsTitle:
            return "Sensible Aktionen vor dem Import prüfen"
        case .reviewSensitiveActionsMessage:
            return "Dieses Backup enthält Aktionen, die Text eingeben, deinen Bildschirm sperren oder Apps sofort beenden können. Vor dem Import prüfen."
        case .importAnyway:
            return "Trotzdem importieren"
        case .cancelImport:
            return "Import abbrechen"
        case .privacyHistoryExcludedNote:
            return "Zwischenablage- und Downloads-Verlauf sind niemals in Backups enthalten."
        case .backupImportedSuccessfully:
            return "Backup erfolgreich importiert"
        case .invalidBackupFile:
            return "Ungültige Backup-Datei"
        case .errorFileTooLarge:
            return "Diese Backup-Datei ist zum Importieren zu groß."
        case .errorUnsupportedVersion:
            return "Dieses Backup wurde mit einer neueren Version von SideClick erstellt. Aktualisiere SideClick vor dem Import."
        case .errorMissingPayload:
            return "Diese Backup-Datei enthält nicht die ausgewählten Einstellungen."
        case .errorConfirmationRequired:
            return "Prüfe und bestätige die sensiblen Aktionen, bevor du dieses Backup importierst."
        case .dangerousActionForceQuit:
            return "Programme sofort beenden"
        case .dangerousActionLockScreen:
            return "Bildschirm sperren"
        case .dangerousActionTypeText:
            return "Text eingeben"
        case .dangerousActionCustomTextBar:
            return "Eigene Textleisten-Aktion"
        }
    }

    private static func french(_ key: BackupStringKey) -> String {
        switch key {
        case .exportFullBackup:
            return "Exporter une sauvegarde complète"
        case .selectiveExport:
            return "Exportation sélective"
        case .importBackup:
            return "Importer une sauvegarde"
        case .scopeFullSettingsBackup:
            return "Sauvegarde complète des réglages"
        case .scopeAppProfilesOnly:
            return "Profils par app uniquement"
        case .scopeGesturesOnly:
            return "Gestes uniquement"
        case .scopeMacrosOnly:
            return "Macros uniquement"
        case .reviewSensitiveActionsTitle:
            return "Vérifiez les actions sensibles avant d’importer"
        case .reviewSensitiveActionsMessage:
            return "Cette sauvegarde inclut des actions pouvant saisir du texte, verrouiller votre écran ou forcer à quitter des apps. Vérifiez avant d’importer."
        case .importAnyway:
            return "Importer quand même"
        case .cancelImport:
            return "Annuler l’importation"
        case .privacyHistoryExcludedNote:
            return "L’historique du presse-papiers et des Téléchargements n’est jamais inclus dans les sauvegardes."
        case .backupImportedSuccessfully:
            return "Sauvegarde importée avec succès"
        case .invalidBackupFile:
            return "Fichier de sauvegarde non valide"
        case .errorFileTooLarge:
            return "Ce fichier de sauvegarde est trop volumineux pour être importé."
        case .errorUnsupportedVersion:
            return "Cette sauvegarde a été créée avec une version plus récente de SideClick. Mettez à jour SideClick avant d’importer."
        case .errorMissingPayload:
            return "Ce fichier de sauvegarde ne contient pas les réglages sélectionnés."
        case .errorConfirmationRequired:
            return "Vérifiez et confirmez les actions sensibles avant d’importer cette sauvegarde."
        case .dangerousActionForceQuit:
            return "Forcer à quitter des applications"
        case .dangerousActionLockScreen:
            return "Verrouiller l’écran"
        case .dangerousActionTypeText:
            return "Saisir du texte"
        case .dangerousActionCustomTextBar:
            return "Action de barre de texte personnalisée"
        }
    }

    private static func italian(_ key: BackupStringKey) -> String {
        switch key {
        case .exportFullBackup:
            return "Esporta backup completo"
        case .selectiveExport:
            return "Esportazione selettiva"
        case .importBackup:
            return "Importa backup"
        case .scopeFullSettingsBackup:
            return "Backup completo delle impostazioni"
        case .scopeAppProfilesOnly:
            return "Solo profili per app"
        case .scopeGesturesOnly:
            return "Solo gesti"
        case .scopeMacrosOnly:
            return "Solo macro"
        case .reviewSensitiveActionsTitle:
            return "Controlla le azioni sensibili prima di importare"
        case .reviewSensitiveActionsMessage:
            return "Questo backup include azioni che possono digitare testo, bloccare lo schermo o forzare l'uscita dalle app. Controlla prima di importare."
        case .importAnyway:
            return "Importa comunque"
        case .cancelImport:
            return "Annulla importazione"
        case .privacyHistoryExcludedNote:
            return "La cronologia degli appunti e di Download non è mai inclusa nei backup."
        case .backupImportedSuccessfully:
            return "Backup importato correttamente"
        case .invalidBackupFile:
            return "File di backup non valido"
        case .errorFileTooLarge:
            return "Questo file di backup è troppo grande per essere importato."
        case .errorUnsupportedVersion:
            return "Questo backup è stato creato con una versione più recente di SideClick. Aggiorna SideClick prima di importare."
        case .errorMissingPayload:
            return "Questo file di backup non contiene le impostazioni selezionate."
        case .errorConfirmationRequired:
            return "Controlla e conferma le azioni sensibili prima di importare questo backup."
        case .dangerousActionForceQuit:
            return "Uscita forzata dalle app"
        case .dangerousActionLockScreen:
            return "Blocca schermo"
        case .dangerousActionTypeText:
            return "Digita testo"
        case .dangerousActionCustomTextBar:
            return "Azione Barra Testo personalizzata"
        }
    }

    private static func russian(_ key: BackupStringKey) -> String {
        switch key {
        case .exportFullBackup:
            return "Экспортировать полную резервную копию"
        case .selectiveExport:
            return "Выборочный экспорт"
        case .importBackup:
            return "Импортировать резервную копию"
        case .scopeFullSettingsBackup:
            return "Полная резервная копия настроек"
        case .scopeAppProfilesOnly:
            return "Только профили приложений"
        case .scopeGesturesOnly:
            return "Только жесты"
        case .scopeMacrosOnly:
            return "Только макросы"
        case .reviewSensitiveActionsTitle:
            return "Проверьте важные действия перед импортом"
        case .reviewSensitiveActionsMessage:
            return "Эта резервная копия содержит действия, которые могут вводить текст, блокировать экран или принудительно завершать приложения. Проверьте перед импортом."
        case .importAnyway:
            return "Всё равно импортировать"
        case .cancelImport:
            return "Отменить импорт"
        case .privacyHistoryExcludedNote:
            return "История буфера обмена и Загрузок никогда не включается в резервные копии."
        case .backupImportedSuccessfully:
            return "Резервная копия успешно импортирована"
        case .invalidBackupFile:
            return "Недопустимый файл резервной копии"
        case .errorFileTooLarge:
            return "Этот файл резервной копии слишком велик для импорта."
        case .errorUnsupportedVersion:
            return "Эта резервная копия создана в более новой версии SideClick. Обновите SideClick перед импортом."
        case .errorMissingPayload:
            return "Этот файл резервной копии не содержит выбранные настройки."
        case .errorConfirmationRequired:
            return "Проверьте и подтвердите важные действия перед импортом этой резервной копии."
        case .dangerousActionForceQuit:
            return "Завершить приложения принудительно"
        case .dangerousActionLockScreen:
            return "Заблокировать экран"
        case .dangerousActionTypeText:
            return "Ввести текст"
        case .dangerousActionCustomTextBar:
            return "Пользовательское действие панели текста"
        }
    }
}
