import Foundation

/// Phase 1 Per-App Rules, Starter Templates, and Corrupt Settings Recovery localization keys.
/// Kept self-contained for parallel lane safety; Root Agent consolidates at Merge Barriers.
public enum AppRulesStringKey: String, CaseIterable, Sendable {
    // Scope & Profile Labels
    case globalProfileTitle
    case perAppProfilesTitle
    case activeProfileGlobalBadge
    case inheritedFromGlobal
    case disabledInThisApp
    case customInThisApp
    case resetToGlobal
    case resetAllToDefaults

    // Starter Templates
    case starterTemplatesTitle
    case starterTemplatesSubtitle
    case applyTemplate
    case templateAppliedNotice
    case customizeForCurrentApp

    // Starter Template Summaries (8 built-in templates)
    case templateChromeSummary
    case templateSafariSummary
    case templateArcSummary
    case templateFigmaSummary
    case templateVSCodeSummary
    case templateXcodeSummary
    case templateFinderSummary
    case templateVideoEditorsSummary

    // Corrupt Settings Backup Notice
    case corruptBackupTitle
    case corruptBackupMessage
    case corruptBackupShowFile

    // Event Source Labels (plain language)
    case eventSourceLocal
    case eventSourceRemote
    case eventSourceSynthetic
}

/// 8-language, jargon-free localization catalog for Per-App Rules (`en`, `tr`, `es`, `zh-Hans`, `de`, `fr`, `it`, `ru`).
public enum AppRulesStrings {
    /// Technical jargon terms forbidden from appearing in user-facing copy.
    public static let bannedTechnicalJargon: [String] = [
        "HID++",
        "delta",
        "event tap",
        "bundle ID",
        "PID",
        "CGEvent",
        "JSON",
        "schema"
    ]

    /// Regex patterns enforcing whole-word matching for short acronyms (e.g. `PID` without matching Spanish `rápido`).
    public static let bannedJargonPatterns: [String] = [
        "hid\\+\\+",
        "\\bdelta\\b",
        "\\bevent tap\\b",
        "\\bbundle id\\b",
        "\\bpid\\b",
        "\\bcgevent\\b",
        "\\bjson\\b",
        "\\bschema\\b"
    ]

    /// Returns `true` if `text` contains any forbidden technical jargon term.
    public static func containsBannedJargon(_ text: String) -> Bool {
        bannedJargonPatterns.contains { pattern in
            text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
        }
    }

    public static func text(_ key: AppRulesStringKey, language: AppLanguage = .current) -> String {
        switch language {
        case .english: return english[key] ?? ""
        case .turkish: return turkish[key] ?? ""
        case .spanish: return spanish[key] ?? ""
        case .simplifiedChinese: return simplifiedChinese[key] ?? ""
        case .german: return german[key] ?? ""
        case .french: return french[key] ?? ""
        case .italian: return italian[key] ?? ""
        case .russian: return russian[key] ?? ""
        }
    }

    /// Formats "Customize for [App]…" naturally across all 8 languages.
    public static func customizeForApp(_ appName: String, language: AppLanguage = .current) -> String {
        let trimmed = appName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return text(.customizeForCurrentApp, language: language)
        }
        switch language {
        case .english: return "Customize for \(trimmed)…"
        case .turkish: return "\(trimmed) için özelleştir…"
        case .spanish: return "Personalizar para \(trimmed)…"
        case .simplifiedChinese: return "为 \(trimmed) 自定义…"
        case .german: return "Für \(trimmed) anpassen…"
        case .french: return "Personnaliser pour \(trimmed)…"
        case .italian: return "Personalizza per \(trimmed)…"
        case .russian: return "Настроить для \(trimmed)…"
        }
    }

    /// Formats a calm notice explaining that an unreadable settings file was backed up safely.
    public static func corruptBackupSavedMessage(filename: String, language: AppLanguage = .current) -> String {
        switch language {
        case .english:
            return "Your previous settings file could not be read. A backup copy (\(filename)) was saved, and default settings were restored."
        case .turkish:
            return "Önceki ayar dosyanız okunamadı. Bir yedek kopya (\(filename)) kaydedildi ve varsayılan ayarlar geri yüklendi."
        case .spanish:
            return "No se pudo leer tu archivo de ajustes anterior. Se guardó una copia de seguridad (\(filename)) y se restauraron los ajustes predeterminados."
        case .simplifiedChinese:
            return "无法读取之前的设置文件。已保存备份副本（\(filename)），并恢复了默认设置。"
        case .german:
            return "Deine vorherige Einstellungsdatei konnte nicht gelesen werden. Eine Sicherungskopie (\(filename)) wurde gespeichert und die Standardeinstellungen wurden wiederhergestellt."
        case .french:
            return "Votre fichier de réglages précédent n'a pas pu être lu. Une copie de sauvegarde (\(filename)) a été enregistrée et les réglages par défaut ont été restaurés."
        case .italian:
            return "Impossibile leggere il file delle impostazioni precedente. È stata salvata una copia di backup (\(filename)) e sono state ripristinate le impostazioni predefinite."
        case .russian:
            return "Не удалось прочитать предыдущий файл настроек. Сохранена резервная копия (\(filename)), а настройки восстановлены по умолчанию."
        }
    }

    private static let english: [AppRulesStringKey: String] = [
        .globalProfileTitle: "Global (All Apps)",
        .perAppProfilesTitle: "Per-App Rules",
        .activeProfileGlobalBadge: "Global",
        .inheritedFromGlobal: "Inherited from Global",
        .disabledInThisApp: "Disabled in this app",
        .customInThisApp: "Custom for this app",
        .resetToGlobal: "Reset to Global",
        .resetAllToDefaults: "Reset to Defaults",

        .starterTemplatesTitle: "Starter Templates",
        .starterTemplatesSubtitle: "Apply ready-made button shortcuts for popular Mac apps.",
        .applyTemplate: "Apply Template",
        .templateAppliedNotice: "Template applied",
        .customizeForCurrentApp: "Customize for this app…",

        .templateChromeSummary: "Back, forward, open links in new tabs, and reopen closed tabs.",
        .templateSafariSummary: "Back, forward, open links in new tabs, and open a new tab.",
        .templateArcSummary: "Back, forward, close tab, and quick command bar access.",
        .templateFigmaSummary: "Undo, redo, and zoom reset while keeping canvas panning natural.",
        .templateVSCodeSummary: "Navigate editor history back and forward, plus quick search.",
        .templateXcodeSummary: "Jump back and forward through code history and search quickly.",
        .templateFinderSummary: "Navigate folders back and forward, plus middle-click Quick Look.",
        .templateVideoEditorsSummary: "Play or pause timeline, undo, redo, and zoom the timeline.",

        .corruptBackupTitle: "Settings restored to defaults",
        .corruptBackupMessage: "Your previous settings file could not be read, so SideClick saved a backup copy and loaded default settings.",
        .corruptBackupShowFile: "Show Backup File",

        .eventSourceLocal: "Local Mouse",
        .eventSourceRemote: "Remote Session",
        .eventSourceSynthetic: "Simulated Input"
    ]

    private static let turkish: [AppRulesStringKey: String] = [
        .globalProfileTitle: "Genel (Tüm Uygulamalar)",
        .perAppProfilesTitle: "Uygulamaya Özel Kurallar",
        .activeProfileGlobalBadge: "Genel",
        .inheritedFromGlobal: "Genelden Devralındı",
        .disabledInThisApp: "Bu uygulamada kapalı",
        .customInThisApp: "Bu uygulama için özel",
        .resetToGlobal: "Genele Sıfırla",
        .resetAllToDefaults: "Varsayılanlara Sıfırla",

        .starterTemplatesTitle: "Başlangıç Şablonları",
        .starterTemplatesSubtitle: "Popüler Mac uygulamaları için hazır tuş kısayolları uygulayın.",
        .applyTemplate: "Şablonu Uygula",
        .templateAppliedNotice: "Şablon uygulandı",
        .customizeForCurrentApp: "Bu uygulama için özelleştir…",

        .templateChromeSummary: "Geri, ileri, bağlantıları yeni sekmede açma ve kapanan sekmeyi geri getirme.",
        .templateSafariSummary: "Geri, ileri, bağlantıları yeni sekmede açma ve yeni sekme açma.",
        .templateArcSummary: "Geri, ileri, sekmeyi kapatma ve hızlı komut çubuğu erişimi.",
        .templateFigmaSummary: "Tuval kaydırmayı koruyarak geri al, yinele ve yakınlaştırmayı sıfırla.",
        .templateVSCodeSummary: "Düzenleyici geçmişinde geri/ileri gitme ve hızlı arama.",
        .templateXcodeSummary: "Kod geçmişinde geri/ileri atlama ve hızlı arama.",
        .templateFinderSummary: "Klasörlerde geri/ileri gezinme ve orta tıkla Göz At önizlemesi.",
        .templateVideoEditorsSummary: "Zaman çizelgesini oynat/duraklat, geri al, yinele ve yakınlaştır.",

        .corruptBackupTitle: "Ayarlar varsayılanlara döndürüldü",
        .corruptBackupMessage: "Önceki ayar dosyanız okunamadığı için SideClick bir yedek kopya kaydetti ve varsayılan ayarları yükledi.",
        .corruptBackupShowFile: "Yedek Dosyayı Göster",

        .eventSourceLocal: "Yerel Fare",
        .eventSourceRemote: "Uzak Oturum",
        .eventSourceSynthetic: "Simüle Giriş"
    ]

    private static let spanish: [AppRulesStringKey: String] = [
        .globalProfileTitle: "Global (Todas las apps)",
        .perAppProfilesTitle: "Reglas por aplicación",
        .activeProfileGlobalBadge: "Global",
        .inheritedFromGlobal: "Heredado de Global",
        .disabledInThisApp: "Desactivado en esta app",
        .customInThisApp: "Personalizado para esta app",
        .resetToGlobal: "Restablecer a Global",
        .resetAllToDefaults: "Restablecer valores predeterminados",

        .starterTemplatesTitle: "Plantillas iniciales",
        .starterTemplatesSubtitle: "Aplica atajos de botones listos para usar en apps populares de Mac.",
        .applyTemplate: "Aplicar plantilla",
        .templateAppliedNotice: "Plantilla aplicada",
        .customizeForCurrentApp: "Personalizar para esta app…",

        .templateChromeSummary: "Atrás, adelante, abrir enlaces en pestaña nueva y reabrir pestañas cerradas.",
        .templateSafariSummary: "Atrás, adelante, abrir enlaces en pestaña nueva y abrir una pestaña nueva.",
        .templateArcSummary: "Atrás, adelante, cerrar pestaña y acceso rápido a la barra de comandos.",
        .templateFigmaSummary: "Deshacer, rehacer y restablecer zoom manteniendo el desplazamiento natural del lienzo.",
        .templateVSCodeSummary: "Navegar atrás y adelante en el historial del editor y buscar rápidamente.",
        .templateXcodeSummary: "Saltar atrás y adelante en el historial de código y buscar rápidamente.",
        .templateFinderSummary: "Navegar atrás y adelante entre carpetas y vista rápida con el clic central.",
        .templateVideoEditorsSummary: "Reproducir o pausar la línea de tiempo, deshacer, rehacer y acercar o alejar.",

        .corruptBackupTitle: "Ajustes restaurados a valores predeterminados",
        .corruptBackupMessage: "No se pudo leer tu archivo de ajustes anterior, por lo que SideClick guardó una copia de seguridad y cargó los ajustes predeterminados.",
        .corruptBackupShowFile: "Mostrar copia de seguridad",

        .eventSourceLocal: "Ratón local",
        .eventSourceRemote: "Sesión remota",
        .eventSourceSynthetic: "Entrada simulada"
    ]

    private static let simplifiedChinese: [AppRulesStringKey: String] = [
        .globalProfileTitle: "全局（所有应用）",
        .perAppProfilesTitle: "按应用规则",
        .activeProfileGlobalBadge: "全局",
        .inheritedFromGlobal: "继承自全局",
        .disabledInThisApp: "在此应用中禁用",
        .customInThisApp: "此应用专属设置",
        .resetToGlobal: "重置为全局",
        .resetAllToDefaults: "恢复默认设置",

        .starterTemplatesTitle: "预设模板",
        .starterTemplatesSubtitle: "为常用 Mac 应用一键套用实用的按键快捷方案。",
        .applyTemplate: "应用模板",
        .templateAppliedNotice: "已应用模板",
        .customizeForCurrentApp: "为此应用自定义…",

        .templateChromeSummary: "后退、前进、新标签页打开链接以及重新打开已关闭标签页。",
        .templateSafariSummary: "后退、前进、新标签页打开链接以及新建标签页。",
        .templateArcSummary: "后退、前进、关闭标签页以及快速打开命令栏。",
        .templateFigmaSummary: "撤销、重做和重置缩放，同时保留自然的画布平移体验。",
        .templateVSCodeSummary: "在编辑器历史中后退或前进，并支持快速查找。",
        .templateXcodeSummary: "在代码导航历史中后退或前进，并快速搜索。",
        .templateFinderSummary: "在文件夹之间后退或前进，并用中键触发快速查看。",
        .templateVideoEditorsSummary: "播放或暂停时间线、撤销、重做以及缩放时间线。",

        .corruptBackupTitle: "已恢复默认设置",
        .corruptBackupMessage: "无法读取之前的设置文件，SideClick 已保存备份副本并加载了默认设置。",
        .corruptBackupShowFile: "显示备份文件",

        .eventSourceLocal: "本地鼠标",
        .eventSourceRemote: "远程会话",
        .eventSourceSynthetic: "模拟输入"
    ]

    private static let german: [AppRulesStringKey: String] = [
        .globalProfileTitle: "Global (Alle Apps)",
        .perAppProfilesTitle: "App-spezifische Regeln",
        .activeProfileGlobalBadge: "Global",
        .inheritedFromGlobal: "Von Global übernommen",
        .disabledInThisApp: "In dieser App deaktiviert",
        .customInThisApp: "Für diese App angepasst",
        .resetToGlobal: "Auf Global zurücksetzen",
        .resetAllToDefaults: "Standardwerte wiederherstellen",

        .starterTemplatesTitle: "Startvorlagen",
        .starterTemplatesSubtitle: "Wende fertige Tastenbelegungen für beliebte Mac-Apps an.",
        .applyTemplate: "Vorlage anwenden",
        .templateAppliedNotice: "Vorlage angewendet",
        .customizeForCurrentApp: "Für diese App anpassen…",

        .templateChromeSummary: "Zurück, Vorwärts, Links in neuem Tab öffnen und geschlossene Tabs wiederherstellen.",
        .templateSafariSummary: "Zurück, Vorwärts, Links in neuem Tab öffnen und neuen Tab öffnen.",
        .templateArcSummary: "Zurück, Vorwärts, Tab schließen und schneller Zugriff auf die Befehlsleiste.",
        .templateFigmaSummary: "Widerrufen, Wiederholen und Zoom zurücksetzen bei natürlichem Verschieben der Arbeitsfläche.",
        .templateVSCodeSummary: "Im Editor-Verlauf zurück- und vorspringen sowie schnell suchen.",
        .templateXcodeSummary: "Im Code-Verlauf zurück- und vorspringen sowie schnell suchen.",
        .templateFinderSummary: "In Ordnern zurück und vorwärts navigieren sowie Übersicht per Mittelklick öffnen.",
        .templateVideoEditorsSummary: "Timeline abspielen oder pausieren, widerrufen, wiederholen und Timeline zoomen.",

        .corruptBackupTitle: "Einstellungen auf Standard zurückgesetzt",
        .corruptBackupMessage: "Deine vorherige Einstellungsdatei konnte nicht gelesen werden. SideClick hat eine Sicherungskopie gespeichert und die Standardeinstellungen geladen.",
        .corruptBackupShowFile: "Sicherungsdatei anzeigen",

        .eventSourceLocal: "Lokale Maus",
        .eventSourceRemote: "Remote-Sitzung",
        .eventSourceSynthetic: "Simulierte Eingabe"
    ]

    private static let french: [AppRulesStringKey: String] = [
        .globalProfileTitle: "Global (Toutes les apps)",
        .perAppProfilesTitle: "Règles par application",
        .activeProfileGlobalBadge: "Global",
        .inheritedFromGlobal: "Hérité de Global",
        .disabledInThisApp: "Désactivé dans cette app",
        .customInThisApp: "Personnalisé pour cette app",
        .resetToGlobal: "Rétablir sur Global",
        .resetAllToDefaults: "Rétablir les réglages par défaut",

        .starterTemplatesTitle: "Modèles de démarrage",
        .starterTemplatesSubtitle: "Appliquez des raccourcis prêts à l'emploi pour les apps Mac populaires.",
        .applyTemplate: "Appliquer le modèle",
        .templateAppliedNotice: "Modèle appliqué",
        .customizeForCurrentApp: "Personnaliser pour cette app…",

        .templateChromeSummary: "Précédent, suivant, ouvrir les liens dans un nouvel onglet et rouvrir un onglet fermé.",
        .templateSafariSummary: "Précédent, suivant, ouvrir les liens dans un nouvel onglet et ouvrir un nouvel onglet.",
        .templateArcSummary: "Précédent, suivant, fermer l'onglet et accès rapide à la barre de commandes.",
        .templateFigmaSummary: "Annuler, rétablir et réinitialiser le zoom tout en gardant un déplacement fluide du canevas.",
        .templateVSCodeSummary: "Naviguer dans l'historique de l'éditeur et rechercher rapidement.",
        .templateXcodeSummary: "Revenir ou avancer dans l'historique du code et rechercher rapidement.",
        .templateFinderSummary: "Naviguer entre les dossiers et ouvrir Coup d'œil par clic central.",
        .templateVideoEditorsSummary: "Lire ou mettre en pause la timeline, annuler, rétablir et ajuster le zoom.",

        .corruptBackupTitle: "Réglages restaurés par défaut",
        .corruptBackupMessage: "Votre fichier de réglages précédent n'a pas pu être lu. SideClick a enregistré une copie de sauvegarde et chargé les réglages par défaut.",
        .corruptBackupShowFile: "Afficher la sauvegarde",

        .eventSourceLocal: "Souris locale",
        .eventSourceRemote: "Session à distance",
        .eventSourceSynthetic: "Entrée simulée"
    ]

    private static let italian: [AppRulesStringKey: String] = [
        .globalProfileTitle: "Globale (Tutte le app)",
        .perAppProfilesTitle: "Regole per app",
        .activeProfileGlobalBadge: "Globale",
        .inheritedFromGlobal: "Ereditato da Globale",
        .disabledInThisApp: "Disattivato in questa app",
        .customInThisApp: "Personalizzato per questa app",
        .resetToGlobal: "Ripristina su Globale",
        .resetAllToDefaults: "Ripristina predefiniti",

        .starterTemplatesTitle: "Modelli pronti",
        .starterTemplatesSubtitle: "Applica scorciatoie dei pulsanti pronte all'uso per le app Mac più diffuse.",
        .applyTemplate: "Applica modello",
        .templateAppliedNotice: "Modello applicato",
        .customizeForCurrentApp: "Personalizza per questa app…",

        .templateChromeSummary: "Indietro, avanti, apri i link in una nuova scheda e riapri le schede chiuse.",
        .templateSafariSummary: "Indietro, avanti, apri i link in una nuova scheda e apri una nuova scheda.",
        .templateArcSummary: "Indietro, avanti, chiudi scheda e accesso rapido alla barra dei comandi.",
        .templateFigmaSummary: "Annulla, ripristina e reimposta lo zoom mantenendo naturale lo spostamento dell'area di lavoro.",
        .templateVSCodeSummary: "Naviga indietro e avanti nella cronologia dell'editor e cerca rapidamente.",
        .templateXcodeSummary: "Spostati indietro e avanti nella cronologia del codice e cerca rapidamente.",
        .templateFinderSummary: "Naviga tra le cartelle e apri Visualizzazione rapida con il clic centrale.",
        .templateVideoEditorsSummary: "Riproduci o metti in pausa la timeline, annulla, ripristina e regola lo zoom.",

        .corruptBackupTitle: "Impostazioni ripristinate ai valori predefiniti",
        .corruptBackupMessage: "Impossibile leggere il file delle impostazioni precedente, quindi SideClick ha salvato una copia di backup e caricato le impostazioni predefinite.",
        .corruptBackupShowFile: "Mostra file di backup",

        .eventSourceLocal: "Mouse locale",
        .eventSourceRemote: "Sessione remota",
        .eventSourceSynthetic: "Input simulato"
    ]

    private static let russian: [AppRulesStringKey: String] = [
        .globalProfileTitle: "Глобально (Все приложения)",
        .perAppProfilesTitle: "Правила для приложений",
        .activeProfileGlobalBadge: "Глобально",
        .inheritedFromGlobal: "Унаследовано от глобальных",
        .disabledInThisApp: "Отключено в этом приложении",
        .customInThisApp: "Настроено для этого приложения",
        .resetToGlobal: "Сбросить к глобальным",
        .resetAllToDefaults: "Сбросить по умолчанию",

        .starterTemplatesTitle: "Готовые шаблоны",
        .starterTemplatesSubtitle: "Примените готовые действия кнопок для популярных приложений Mac.",
        .applyTemplate: "Применить шаблон",
        .templateAppliedNotice: "Шаблон применён",
        .customizeForCurrentApp: "Настроить для этого приложения…",

        .templateChromeSummary: "Назад, вперёд, открытие ссылок в новой вкладке и возврат закрытых вкладок.",
        .templateSafariSummary: "Назад, вперёд, открытие ссылок в новой вкладке и создание новой вкладки.",
        .templateArcSummary: "Назад, вперёд, закрытие вкладки и быстрый вызов панели команд.",
        .templateFigmaSummary: "Отмена, повтор и сброс масштаба с сохранением привычного перемещения холста.",
        .templateVSCodeSummary: "Переход назад и вперёд по истории редактора и быстрый поиск.",
        .templateXcodeSummary: "Навигация назад и вперёд по истории кода и быстрый поиск.",
        .templateFinderSummary: "Навигация по папкам назад и вперёд, а также быстрый просмотр средним кликом.",
        .templateVideoEditorsSummary: "Воспроизведение или пауза на таймлайне, отмена, повтор и масштаб таймлайна.",

        .corruptBackupTitle: "Настройки восстановлены по умолчанию",
        .corruptBackupMessage: "Не удалось прочитать предыдущий файл настроек, поэтому SideClick сохранил резервную копию и загрузил настройки по умолчанию.",
        .corruptBackupShowFile: "Показать резервную копию",

        .eventSourceLocal: "Локальная мышь",
        .eventSourceRemote: "Удалённая сессия",
        .eventSourceSynthetic: "Симулированный ввод"
    ]
}
