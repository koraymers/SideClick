import Foundation

/// Phase 0 Platform localization keys (Just-in-Time permissions, Fn conflict detection,
/// Homebrew update notice, permission status badges, and Launch at Login recovery).
/// Consolidated into `L10n` at Merge Barriers; kept self-contained for parallel lane safety.
public enum PlatformStringKey: String, CaseIterable, Sendable {
    // Just-in-Time Permission Kinds
    case permissionAccessibilityTitle
    case permissionAccessibilityDescription
    case permissionDownloadsTitle
    case permissionDownloadsDescription
    case permissionAutomationTitle
    case permissionAutomationDescription

    // Permission Status Badges
    case permissionStatusNotRequested
    case permissionStatusGranted
    case permissionStatusDenied

    // Permission Actions & Guidance
    case permissionRequestAccess
    case permissionOpenSystemSettings
    case permissionAccessibilityOnlyLaunchNote
    case permissionDownloadsJustInTimeNote
    case permissionAutomationJustInTimeNote

    // Fn (🌐) Key Conflict Detection
    case fnKeyStatusConfiguredTitle
    case fnKeyStatusConfiguredMessage
    case fnKeyConflictTitle
    case fnKeyConflictMessage
    case fnKeyConflictOpenKeyboardSettings

    // Homebrew & Update Channel Notices
    case updateViaHomebrewTitle
    case updateViaHomebrewMessage
    case updateChannelDirectLabel
    case updateChannelHomebrewLabel
    case updateAutoCheckDisabledNotice

    // Launch at Login
    case launchAtLoginUpdateFailedPrefix
    case launchAtLoginMovedReRegisterFailedPrefix
}

/// 8-language jargon-free localization catalog for Platform features (`en`, `tr`, `es`, `zh-Hans`, `de`, `fr`, `it`, `ru`).
public enum PlatformStrings {
    /// Technical jargon terms forbidden from appearing in user-facing copy.
    public static let bannedTechnicalJargon: [String] = [
        "HID++",
        "event tap",
        "bundle ID",
        "CGEvent",
        "SMAppService",
        "AppleFnUsageType",
        "TCC",
        "PID",
        "delta"
    ]

    public static func text(_ key: PlatformStringKey, language: AppLanguage = .current) -> String {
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

    private static let english: [PlatformStringKey: String] = [
        .permissionAccessibilityTitle: "Accessibility",
        .permissionAccessibilityDescription: "Required so SideClick can respond to extra mouse buttons and smooth scrolling.",
        .permissionDownloadsTitle: "Downloads Folder",
        .permissionDownloadsDescription: "Optional. Only requested when you enable Recent Downloads in the App Wheel.",
        .permissionAutomationTitle: "Automation",
        .permissionAutomationDescription: "Optional. Only requested when a shortcut controls another app directly.",

        .permissionStatusNotRequested: "Not Requested",
        .permissionStatusGranted: "Granted",
        .permissionStatusDenied: "Action Needed",

        .permissionRequestAccess: "Allow Access",
        .permissionOpenSystemSettings: "Open System Settings",
        .permissionAccessibilityOnlyLaunchNote: "SideClick only asks for Accessibility on first launch. Optional folder or app permissions are requested only when you turn on those features.",
        .permissionDownloadsJustInTimeNote: "macOS will ask for Downloads folder access the first time you use Recent Downloads.",
        .permissionAutomationJustInTimeNote: "macOS asks for Automation permission only when an action interacts with another app.",

        .fnKeyStatusConfiguredTitle: "Fn (🌐) Key Ready",
        .fnKeyStatusConfiguredMessage: "Your Fn (🌐) key is set to Do Nothing and will not interfere with SideClick.",
        .fnKeyConflictTitle: "Fn (🌐) Key Conflict Detected",
        .fnKeyConflictMessage: "macOS currently assigns the Fn (🌐) key to another system action. Open Keyboard Settings and set “Press 🌐 key to” to “Do Nothing” for reliable shortcuts.",
        .fnKeyConflictOpenKeyboardSettings: "Open Keyboard Settings",

        .updateViaHomebrewTitle: "Update via Homebrew",
        .updateViaHomebrewMessage: "SideClick was installed with Homebrew. Run “brew upgrade --cask sideclick” in Terminal to update.",
        .updateChannelDirectLabel: "Direct Download",
        .updateChannelHomebrewLabel: "Homebrew",
        .updateAutoCheckDisabledNotice: "Automatic update checks are off. SideClick will not connect to the internet unless you check manually.",

        .launchAtLoginUpdateFailedPrefix: "Could not update Start at Login (the app should be in Applications):",
        .launchAtLoginMovedReRegisterFailedPrefix: "SideClick moved to a new location and could not refresh Start at Login automatically:"
    ]

    private static let turkish: [PlatformStringKey: String] = [
        .permissionAccessibilityTitle: "Erişilebilirlik",
        .permissionAccessibilityDescription: "SideClick'in ekstra fare tuşlarını ve akıcı kaydırmayı çalıştırabilmesi için gereklidir.",
        .permissionDownloadsTitle: "İndirilenler Klasörü",
        .permissionDownloadsDescription: "İsteğe bağlıdır. Yalnızca Uygulama Çarkı'nda Son İndirilenler özelliğini açtığınızda istenir.",
        .permissionAutomationTitle: "Otomasyon",
        .permissionAutomationDescription: "İsteğe bağlıdır. Yalnızca bir kısayol başka bir uygulamayı doğrudan kontrol ettiğinde istenir.",

        .permissionStatusNotRequested: "Henüz İstenmedi",
        .permissionStatusGranted: "İzin Verildi",
        .permissionStatusDenied: "İzin Gerekli",

        .permissionRequestAccess: "İzin İste",
        .permissionOpenSystemSettings: "Sistem Ayarlarını Aç",
        .permissionAccessibilityOnlyLaunchNote: "SideClick ilk açılışta yalnızca Erişilebilirlik iznini ister. İsteğe bağlı klasör veya uygulama izinleri yalnızca ilgili özellikleri açtığınızda istenir.",
        .permissionDownloadsJustInTimeNote: "Son İndirilenler özelliğini ilk kez açtığınızda macOS İndirilenler klasörü izni ister.",
        .permissionAutomationJustInTimeNote: "Bir eylem başka bir uygulamayla etkileşime geçtiğinde macOS Otomasyon izni ister.",

        .fnKeyStatusConfiguredTitle: "Fn (🌐) Tuşu Hazır",
        .fnKeyStatusConfiguredMessage: "Fn (🌐) tuşu Hiçbir Şey Yapma olarak ayarlı ve SideClick ile çakışmıyor.",
        .fnKeyConflictTitle: "Fn (🌐) Tuşu Çakışması Algılandı",
        .fnKeyConflictMessage: "macOS şu anda Fn (🌐) tuşunu başka bir sistem eylemi için kullanıyor. Sorunsuz kullanım için Klavye Ayarları'nı açıp “🌐 tuşuna basıldığında” seçeneğini “Hiçbir Şey Yapma” yapın.",
        .fnKeyConflictOpenKeyboardSettings: "Klavye Ayarlarını Aç",

        .updateViaHomebrewTitle: "Homebrew ile Güncelle",
        .updateViaHomebrewMessage: "SideClick Homebrew ile kurulmuş. Güncellemek için Terminal'de “brew upgrade --cask sideclick” komutunu çalıştırın.",
        .updateChannelDirectLabel: "Doğrudan İndirme",
        .updateChannelHomebrewLabel: "Homebrew",
        .updateAutoCheckDisabledNotice: "Otomatik güncelleme denetimi kapalı. Siz manuel olarak kontrol etmediğiniz sürece SideClick internete bağlanmaz.",

        .launchAtLoginUpdateFailedPrefix: "Oturum açma ayarı güncellenemedi (uygulamanın Uygulamalar klasöründe olması gerekir):",
        .launchAtLoginMovedReRegisterFailedPrefix: "SideClick yeni bir konuma taşındı ancak oturum açıldığında başlatma ayarı otomatik yenilenemedi:"
    ]

    private static let spanish: [PlatformStringKey: String] = [
        .permissionAccessibilityTitle: "Accesibilidad",
        .permissionAccessibilityDescription: "Necesario para que SideClick responda a los botones adicionales del ratón y al desplazamiento suave.",
        .permissionDownloadsTitle: "Carpeta Descargas",
        .permissionDownloadsDescription: "Opcional. Solo se solicita cuando activas Descargas recientes en la Rueda de aplicaciones.",
        .permissionAutomationTitle: "Automatización",
        .permissionAutomationDescription: "Opcional. Solo se solicita cuando un atajo controla directamente otra aplicación.",

        .permissionStatusNotRequested: "No solicitado",
        .permissionStatusGranted: "Concedido",
        .permissionStatusDenied: "Acción necesaria",

        .permissionRequestAccess: "Permitir acceso",
        .permissionOpenSystemSettings: "Abrir Ajustes del Sistema",
        .permissionAccessibilityOnlyLaunchNote: "SideClick solo solicita Accesibilidad al iniciarse por primera vez. Los permisos opcionales se solicitan únicamente cuando activas esas funciones.",
        .permissionDownloadsJustInTimeNote: "macOS solicitará acceso a la carpeta Descargas la primera vez que uses Descargas recientes.",
        .permissionAutomationJustInTimeNote: "macOS solicita permiso de Automatización solo cuando una acción interactúa con otra aplicación.",

        .fnKeyStatusConfiguredTitle: "Tecla Fn (🌐) lista",
        .fnKeyStatusConfiguredMessage: "La tecla Fn (🌐) está configurada en No hacer nada y no interfiere con SideClick.",
        .fnKeyConflictTitle: "Conflicto detectado con la tecla Fn (🌐)",
        .fnKeyConflictMessage: "macOS tiene asignada la tecla Fn (🌐) a otra acción del sistema. Abre Ajustes de Teclado y cambia “Al pulsar la tecla 🌐” a “No hacer nada”.",
        .fnKeyConflictOpenKeyboardSettings: "Abrir Ajustes de Teclado",

        .updateViaHomebrewTitle: "Actualizar con Homebrew",
        .updateViaHomebrewMessage: "SideClick se instaló mediante Homebrew. Ejecuta “brew upgrade --cask sideclick” en Terminal para actualizar.",
        .updateChannelDirectLabel: "Descarga directa",
        .updateChannelHomebrewLabel: "Homebrew",
        .updateAutoCheckDisabledNotice: "La comprobación automática de actualizaciones está desactivada. SideClick no se conectará a internet a menos que la inicies manualmente.",

        .launchAtLoginUpdateFailedPrefix: "No se pudo actualizar Abrir al iniciar sesión (la app debe estar en Aplicaciones):",
        .launchAtLoginMovedReRegisterFailedPrefix: "SideClick cambió de ubicación y no se pudo actualizar automáticamente el inicio de sesión:"
    ]

    private static let simplifiedChinese: [PlatformStringKey: String] = [
        .permissionAccessibilityTitle: "辅助功能",
        .permissionAccessibilityDescription: "必需权限，用于让 SideClick 响应鼠标侧键和平滑滚动。",
        .permissionDownloadsTitle: "下载文件夹",
        .permissionDownloadsDescription: "可选权限。仅在启用应用轮盘中的“最近下载”时请求。",
        .permissionAutomationTitle: "自动化",
        .permissionAutomationDescription: "可选权限。仅当快捷操作需要直接控制其他应用时请求。",

        .permissionStatusNotRequested: "尚未请求",
        .permissionStatusGranted: "已授权",
        .permissionStatusDenied: "需要处理",

        .permissionRequestAccess: "允许访问",
        .permissionOpenSystemSettings: "打开系统设置",
        .permissionAccessibilityOnlyLaunchNote: "SideClick 首次启动时仅请求“辅助功能”权限。可选文件夹或应用权限仅在启用对应功能时按需请求。",
        .permissionDownloadsJustInTimeNote: "首次使用“最近下载”时，macOS 会请求访问“下载”文件夹。",
        .permissionAutomationJustInTimeNote: "仅当操作需要与其他应用交互时，macOS 才会请求“自动化”权限。",

        .fnKeyStatusConfiguredTitle: "Fn (🌐) 键已就绪",
        .fnKeyStatusConfiguredMessage: "Fn (🌐) 键已设为“不执行任何操作”，不会与 SideClick 冲突。",
        .fnKeyConflictTitle: "检测到 Fn (🌐) 键冲突",
        .fnKeyConflictMessage: "macOS 当前将 Fn (🌐) 键分配给了其他系统功能。请打开键盘设置，将“按下 🌐 键时”设为“不执行任何操作”。",
        .fnKeyConflictOpenKeyboardSettings: "打开键盘设置",

        .updateViaHomebrewTitle: "通过 Homebrew 更新",
        .updateViaHomebrewMessage: "SideClick 是通过 Homebrew 安装的。请在终端中运行 “brew upgrade --cask sideclick” 进行更新。",
        .updateChannelDirectLabel: "直接下载",
        .updateChannelHomebrewLabel: "Homebrew",
        .updateAutoCheckDisabledNotice: "自动检查更新已关闭。除非您手动检查，否则 SideClick 不会连接网络。",

        .launchAtLoginUpdateFailedPrefix: "无法更新登录时打开设置（应用应位于“应用程序”文件夹中）：",
        .launchAtLoginMovedReRegisterFailedPrefix: "SideClick 已移动到新位置，无法自动刷新登录启动项："
    ]

    private static let german: [PlatformStringKey: String] = [
        .permissionAccessibilityTitle: "Bedienungshilfen",
        .permissionAccessibilityDescription: "Erforderlich, damit SideClick auf zusätzliche Maustasten und sanftes Scrollen reagieren kann.",
        .permissionDownloadsTitle: "Ordner „Downloads“",
        .permissionDownloadsDescription: "Optional. Wird nur angefordert, wenn du „Letzte Downloads“ im App-Rad aktivierst.",
        .permissionAutomationTitle: "Automation",
        .permissionAutomationDescription: "Optional. Wird nur angefordert, wenn ein Kurzbefehl direkt eine andere App steuert.",

        .permissionStatusNotRequested: "Nicht angefordert",
        .permissionStatusGranted: "Erteilt",
        .permissionStatusDenied: "Aktion erforderlich",

        .permissionRequestAccess: "Zugriff erlauben",
        .permissionOpenSystemSettings: "Systemeinstellungen öffnen",
        .permissionAccessibilityOnlyLaunchNote: "SideClick fordert beim ersten Start nur Bedienungshilfen an. Optionale Ordner- oder App-Berechtigungen werden erst bei Nutzung der jeweiligen Funktion angefragt.",
        .permissionDownloadsJustInTimeNote: "macOS fragt beim ersten Aktivieren von „Letzte Downloads“ nach dem Zugriff auf den Ordner „Downloads“.",
        .permissionAutomationJustInTimeNote: "macOS fragt erst nach der Automation-Berechtigung, wenn eine Aktion eine andere App steuert.",

        .fnKeyStatusConfiguredTitle: "Fn-Taste (🌐) bereit",
        .fnKeyStatusConfiguredMessage: "Deine Fn-Taste (🌐) ist auf „Nichts ausführen“ eingestellt und stört SideClick nicht.",
        .fnKeyConflictTitle: "Konflikt mit der Fn-Taste (🌐) erkannt",
        .fnKeyConflictMessage: "macOS weist der Fn-Taste (🌐) derzeit eine andere Systemaktion zu. Öffne die Tastatureinstellungen und stelle „Drücken der 🌐-Taste“ auf „Nichts ausführen“.",
        .fnKeyConflictOpenKeyboardSettings: "Tastatureinstellungen öffnen",

        .updateViaHomebrewTitle: "Über Homebrew aktualisieren",
        .updateViaHomebrewMessage: "SideClick wurde über Homebrew installiert. Führe im Terminal „brew upgrade --cask sideclick“ aus, um zu aktualisieren.",
        .updateChannelDirectLabel: "Direktdownload",
        .updateChannelHomebrewLabel: "Homebrew",
        .updateAutoCheckDisabledNotice: "Automatische Update-Prüfungen sind deaktiviert. SideClick stellt ohne manuelle Prüfung keine Internetverbindung her.",

        .launchAtLoginUpdateFailedPrefix: "Anmeldeobjekt konnte nicht aktualisiert werden (die App sollte im Ordner „Programme“ liegen):",
        .launchAtLoginMovedReRegisterFailedPrefix: "SideClick wurde verschoben und konnte den Autostart nicht automatisch erneuern:"
    ]

    private static let french: [PlatformStringKey: String] = [
        .permissionAccessibilityTitle: "Accessibilité",
        .permissionAccessibilityDescription: "Indispensable pour que SideClick réponde aux boutons supplémentaires de la souris et au défilement fluide.",
        .permissionDownloadsTitle: "Dossier Téléchargements",
        .permissionDownloadsDescription: "Facultatif. Demandé uniquement lorsque vous activez Téléchargements récents dans la Roue d'applications.",
        .permissionAutomationTitle: "Automatisation",
        .permissionAutomationDescription: "Facultatif. Demandé uniquement lorsqu'un raccourci contrôle directement une autre application.",

        .permissionStatusNotRequested: "Non demandé",
        .permissionStatusGranted: "Accordé",
        .permissionStatusDenied: "Action requise",

        .permissionRequestAccess: "Autoriser l'accès",
        .permissionOpenSystemSettings: "Ouvrir Réglages Système",
        .permissionAccessibilityOnlyLaunchNote: "SideClick demande uniquement Accessibilité au premier lancement. Les autorisations facultatives ne sont demandées qu'à l'activation des fonctions concernées.",
        .permissionDownloadsJustInTimeNote: "macOS demandera l'accès au dossier Téléchargements la première fois que vous activerez Téléchargements récents.",
        .permissionAutomationJustInTimeNote: "macOS demande l'autorisation Automatisation uniquement lorsqu'une action interagit avec une autre application.",

        .fnKeyStatusConfiguredTitle: "Touche Fn (🌐) prête",
        .fnKeyStatusConfiguredMessage: "Votre touche Fn (🌐) est réglée sur Ne rien faire et n'interfère pas avec SideClick.",
        .fnKeyConflictTitle: "Conflit détecté sur la touche Fn (🌐)",
        .fnKeyConflictMessage: "macOS associe actuellement la touche Fn (🌐) à une autre action système. Ouvrez Réglages Clavier et réglez « Appuyer sur 🌐 pour » sur « Ne rien faire ».",
        .fnKeyConflictOpenKeyboardSettings: "Ouvrir Réglages Clavier",

        .updateViaHomebrewTitle: "Mettre à jour via Homebrew",
        .updateViaHomebrewMessage: "SideClick a été installé avec Homebrew. Exécutez « brew upgrade --cask sideclick » dans Terminal pour mettre à jour.",
        .updateChannelDirectLabel: "Téléchargement direct",
        .updateChannelHomebrewLabel: "Homebrew",
        .updateAutoCheckDisabledNotice: "La vérification automatique des mises à jour est désactivée. SideClick ne se connecte pas à Internet sans action manuelle.",

        .launchAtLoginUpdateFailedPrefix: "Impossible de mettre à jour l'ouverture à la connexion (l'application doit se trouver dans Applications) :",
        .launchAtLoginMovedReRegisterFailedPrefix: "SideClick a été déplacé et n'a pas pu actualiser automatiquement l'ouverture à la connexion :"
    ]

    private static let italian: [PlatformStringKey: String] = [
        .permissionAccessibilityTitle: "Accessibilità",
        .permissionAccessibilityDescription: "Necessaria affinché SideClick risponda ai pulsanti extra del mouse e allo scorrimento fluido.",
        .permissionDownloadsTitle: "Cartella Download",
        .permissionDownloadsDescription: "Facoltativa. Richiesta solo quando attivi Download recenti nella Ruota delle app.",
        .permissionAutomationTitle: "Automazione",
        .permissionAutomationDescription: "Facoltativa. Richiesta solo quando una scorciatoia controlla direttamente un'altra app.",

        .permissionStatusNotRequested: "Non richiesto",
        .permissionStatusGranted: "Concesso",
        .permissionStatusDenied: "Azione richiesta",

        .permissionRequestAccess: "Consenti accesso",
        .permissionOpenSystemSettings: "Apri Impostazioni di Sistema",
        .permissionAccessibilityOnlyLaunchNote: "Al primo avvio SideClick richiede solo Accessibilità. I permessi facoltativi vengono richiesti solo quando attivi quelle funzioni.",
        .permissionDownloadsJustInTimeNote: "macOS richiederà l'accesso alla cartella Download la prima volta che usi Download recenti.",
        .permissionAutomationJustInTimeNote: "macOS richiede il permesso Automazione solo quando un'azione interagisce con un'altra app.",

        .fnKeyStatusConfiguredTitle: "Tasto Fn (🌐) pronto",
        .fnKeyStatusConfiguredMessage: "Il tasto Fn (🌐) è impostato su Non eseguire alcuna azione e non interferisce con SideClick.",
        .fnKeyConflictTitle: "Rilevato conflitto con il tasto Fn (🌐)",
        .fnKeyConflictMessage: "macOS assegna attualmente il tasto Fn (🌐) a un'altra azione di sistema. Apri Impostazioni Tastiera e imposta «Premi il tasto 🌐 per» su «Non eseguire alcuna azione».",
        .fnKeyConflictOpenKeyboardSettings: "Apri Impostazioni Tastiera",

        .updateViaHomebrewTitle: "Aggiorna tramite Homebrew",
        .updateViaHomebrewMessage: "SideClick è stato installato con Homebrew. Esegui «brew upgrade --cask sideclick» nel Terminale per aggiornare.",
        .updateChannelDirectLabel: "Download diretto",
        .updateChannelHomebrewLabel: "Homebrew",
        .updateAutoCheckDisabledNotice: "Il controllo automatico degli aggiornamenti è disattivato. SideClick non si connette a Internet senza una richiesta manuale.",

        .launchAtLoginUpdateFailedPrefix: "Impossibile aggiornare l'avvio al login (l'app deve trovarsi in Applicazioni):",
        .launchAtLoginMovedReRegisterFailedPrefix: "SideClick è stato spostato e non ha potuto aggiornare automaticamente l'avvio al login:"
    ]

    private static let russian: [PlatformStringKey: String] = [
        .permissionAccessibilityTitle: "Универсальный доступ",
        .permissionAccessibilityDescription: "Требуется для работы дополнительных кнопок мыши и плавной прокрутки в SideClick.",
        .permissionDownloadsTitle: "Папка «Загрузки»",
        .permissionDownloadsDescription: "Необязательно. Запрашивается только при включении «Недавних загрузок» в Колесе приложений.",
        .permissionAutomationTitle: "Автоматизация",
        .permissionAutomationDescription: "Необязательно. Запрашивается только когда действие напрямую управляет другим приложением.",

        .permissionStatusNotRequested: "Не запрашивалось",
        .permissionStatusGranted: "Разрешено",
        .permissionStatusDenied: "Требуется действие",

        .permissionRequestAccess: "Разрешить доступ",
        .permissionOpenSystemSettings: "Открыть Системные настройки",
        .permissionAccessibilityOnlyLaunchNote: "При первом запуске SideClick запрашивает только «Универсальный доступ». Дополнительные разрешения запрашиваются только при включении соответствующих функций.",
        .permissionDownloadsJustInTimeNote: "macOS запросит доступ к папке «Загрузки» при первом использовании «Недавних загрузок».",
        .permissionAutomationJustInTimeNote: "macOS запрашивает «Автоматизацию» только тогда, когда действие взаимодействует с другим приложением.",

        .fnKeyStatusConfiguredTitle: "Клавиша Fn (🌐) готова",
        .fnKeyStatusConfiguredMessage: "Для клавиши Fn (🌐) выбрано «Ничего не делать» — конфликтов с SideClick нет.",
        .fnKeyConflictTitle: "Обнаружен конфликт клавиши Fn (🌐)",
        .fnKeyConflictMessage: "macOS сейчас использует клавишу Fn (🌐) для другого системного действия. Откройте Настройки клавиатуры и выберите «Ничего не делать» для нажатия клавиши 🌐.",
        .fnKeyConflictOpenKeyboardSettings: "Открыть Настройки клавиатуры",

        .updateViaHomebrewTitle: "Обновить через Homebrew",
        .updateViaHomebrewMessage: "SideClick установлен через Homebrew. Выполните «brew upgrade --cask sideclick» в Терминале для обновления.",
        .updateChannelDirectLabel: "Прямая загрузка",
        .updateChannelHomebrewLabel: "Homebrew",
        .updateAutoCheckDisabledNotice: "Автоматическая проверка обновлений выключена. SideClick не выходит в сеть без вашего ручного запроса.",

        .launchAtLoginUpdateFailedPrefix: "Не удалось обновить автозапуск (приложение должно находиться в папке «Программы»):",
        .launchAtLoginMovedReRegisterFailedPrefix: "SideClick был перемещён, и не удалось автоматически обновить автозапуск:"
    ]
}
