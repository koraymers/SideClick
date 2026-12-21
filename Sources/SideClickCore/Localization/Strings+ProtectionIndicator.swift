import Foundation

/// Disbar — Protection Override Live Activity & Menu Bar Icon indicator shield localization keys.
/// Strictly jargon-free across all 8 SideClick languages (`en`, `tr`, `es`, `zh-Hans`, `de`, `fr`, `it`, `ru`).
public enum ProtectionIndicatorStringKey: String, CaseIterable, Sendable {
    // Sidebar tab & header
    case tabTitle
    case headerTitle
    case headerSubtitle
    case enableToggleTitle
    case enableToggleSubtitle

    // Visual indicator choices
    case indicatorSectionTitle
    case indicatorSectionFooter
    case choiceNone
    case choiceMenuBarIcon
    case choiceLiveActivity

    // Audience picker
    case showForLabel
    case audienceAllApps
    case audienceUntrustedApps
    case audienceUntrustedSubtitle

    // General preferences
    case trustNewAppsTitle
    case trustNewAppsSubtitle

    // Per-file access section
    case accessSectionTitle
    case accessMenuBarSettings
    case accessMenuBarSettingsDesc
    case accessLiveActivitySettings
    case accessLiveActivitySettingsDesc
    case accessGranted
    case accessNeeded
    case allowAccessButton
    case accessNoFullDiskNote

    // Status header states
    case statusEnabled
    case statusDisabled
    case statusNeedsAccess
    case statusUnsupportedMacOS
    case statusUnsupportedDetail
    case statusApplying
    case statusHidingIcon
    case statusErrorRetry

    // Trusted Apps section
    case trustedAppsHeader
    case trustedAppsFooter
    case trustedAppsEmpty
    case addAppButton
    case removeFromList
    case usingNowStatus
    case lastUsedRecently

    // Restore / reset actions
    case restoreMacOSDefaults
    case restoreSuccessNotice
    case resetToDefaults

    // Localized error messages
    case errorAccessControlCenter
    case errorWriteSettings
    case errorUnsupportedFormat
}

public enum ProtectionIndicatorStrings: Sendable {
    public static func text(
        _ key: ProtectionIndicatorStringKey,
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

    private static func english(_ key: ProtectionIndicatorStringKey) -> String {
        switch key {
        case .tabTitle: return "Indicator Shield"
        case .headerTitle: return "Protection Override Indicator"
        case .headerSubtitle: return "Choose what macOS shows when an app uses Protection Override: nothing, a small menu bar icon, or the Live Activity pill."
        case .enableToggleTitle: return "Enable Indicator Shield"
        case .enableToggleSubtitle: return "When turned off, SideClick leaves macOS indicator settings untouched and runs no background checks."
        case .indicatorSectionTitle: return "Indicator Style"
        case .indicatorSectionFooter: return "The menu bar icon appears when macOS hides a Live Activity."
        case .choiceNone: return "None"
        case .choiceMenuBarIcon: return "Menu Bar Icon"
        case .choiceLiveActivity: return "Live Activity"
        case .showForLabel: return "Show it for"
        case .audienceAllApps: return "All Apps"
        case .audienceUntrustedApps: return "Untrusted Apps"
        case .audienceUntrustedSubtitle: return "Trusted apps listed below never show it."
        case .trustNewAppsTitle: return "Trust new apps automatically"
        case .trustNewAppsSubtitle: return "Automatically add newly detected apps to your trusted list."
        case .accessSectionTitle: return "Settings File Access"
        case .accessMenuBarSettings: return "Menu Bar Settings"
        case .accessMenuBarSettingsDesc: return "Controls whether the fallback icon appears in the menu bar."
        case .accessLiveActivitySettings: return "Live Activity Settings"
        case .accessLiveActivitySettingsDesc: return "Stores which apps hide their Protection Override Live Activity."
        case .accessGranted: return "Granted"
        case .accessNeeded: return "Needed"
        case .allowAccessButton: return "Allow Access…"
        case .accessNoFullDiskNote: return "Full Disk Access is not required. Choosing each settings file in the macOS Open dialog grants access to that file only."
        case .statusEnabled: return "Indicator Shield is enabled"
        case .statusDisabled: return "Indicator Shield is disabled"
        case .statusNeedsAccess: return "Needs access to settings files"
        case .statusUnsupportedMacOS: return "Requires macOS 27.3 or later"
        case .statusUnsupportedDetail: return "This version of macOS does not expose the Protection Override indicator controls. You can still configure your preferences here."
        case .statusApplying: return "Applying your change…"
        case .statusHidingIcon: return "Hiding the menu bar icon…"
        case .statusErrorRetry: return "Try Again"
        case .trustedAppsHeader: return "Trusted Apps"
        case .trustedAppsFooter: return "Turn an app on to trust it. Trusted apps stay quiet and never show an indicator."
        case .trustedAppsEmpty: return "No apps added yet. Add an app below to mark it as trusted."
        case .addAppButton: return "Add App…"
        case .removeFromList: return "Remove from List"
        case .usingNowStatus: return "Using Protection Override now"
        case .lastUsedRecently: return "Used recently"
        case .restoreMacOSDefaults: return "Restore macOS Defaults"
        case .restoreSuccessNotice: return "Original macOS indicator settings restored."
        case .resetToDefaults: return "Reset to Defaults"
        case .errorAccessControlCenter: return "Could not read the menu bar settings file. Click “Allow Access…” to grant access to the settings folder."
        case .errorWriteSettings: return "Could not save changes to the settings file. Please check permissions and try again."
        case .errorUnsupportedFormat: return "This macOS version uses an unrecognized menu bar settings format."
        }
    }

    private static func turkish(_ key: ProtectionIndicatorStringKey) -> String {
        switch key {
        case .tabTitle: return "Koruma Göstergesi"
        case .headerTitle: return "Koruma Geçersiz Kılma Göstergesi"
        case .headerSubtitle: return "Bir uygulama Koruma Geçersiz Kılma kullandığında macOS’un ne göstereceğini seçin: hiçbir şey, küçük bir menü çubuğu ikonu veya Canlı Etkinlik."
        case .enableToggleTitle: return "Gösterge Kalkanını Etkinleştir"
        case .enableToggleSubtitle: return "Kapalıyken SideClick macOS gösterge ayarlarına dokunmaz ve arka planda hiçbir izleme çalıştırmaz."
        case .indicatorSectionTitle: return "Gösterge Stili"
        case .indicatorSectionFooter: return "macOS bir Canlı Etkinliği gizlediğinde menü çubuğu ikonu gösterilir."
        case .choiceNone: return "Hiçbiri"
        case .choiceMenuBarIcon: return "Menü Çubuğu İkonu"
        case .choiceLiveActivity: return "Canlı Etkinlik"
        case .showForLabel: return "Şunun için göster"
        case .audienceAllApps: return "Tüm Uygulamalar"
        case .audienceUntrustedApps: return "Güvenilmeyen Uygulamalar"
        case .audienceUntrustedSubtitle: return "Aşağıdaki güvenilir uygulamalar hiçbir zaman gösterge çıkarmaz."
        case .trustNewAppsTitle: return "Yeni uygulamaları otomatik güvenilir yap"
        case .trustNewAppsSubtitle: return "Yeni algılanan uygulamaları otomatik olarak güvenilir listesine ekler."
        case .accessSectionTitle: return "Ayar Dosyası Erişimi"
        case .accessMenuBarSettings: return "Menü Çubuğu Ayarları"
        case .accessMenuBarSettingsDesc: return "Yedek ikonun menü çubuğunda görünüp görünmeyeceğini kontrol eder."
        case .accessLiveActivitySettings: return "Canlı Etkinlik Ayarları"
        case .accessLiveActivitySettingsDesc: return "Hangi uygulamaların Canlı Etkinliğini gizleyeceğini saklar."
        case .accessGranted: return "Verildi"
        case .accessNeeded: return "Gerekli"
        case .allowAccessButton: return "Erişim İzni Ver…"
        case .accessNoFullDiskNote: return "Tam Disk Erişimi gerekmez. macOS Aç penceresinden ilgili ayar dosyasını seçmek yalnızca o dosya için izin verir."
        case .statusEnabled: return "Gösterge Kalkanı etkin"
        case .statusDisabled: return "Gösterge Kalkanı kapalı"
        case .statusNeedsAccess: return "Ayar dosyalarına erişim gerekiyor"
        case .statusUnsupportedMacOS: return "macOS 27.3 veya üzeri gerektirir"
        case .statusUnsupportedDetail: return "Bu macOS sürümünde Koruma Geçersiz Kılma gösterge kontrolleri bulunmuyor. Tercihlerinizi yine de buradan hazırlayabilirsiniz."
        case .statusApplying: return "Değişiklik uygulanıyor…"
        case .statusHidingIcon: return "Menü çubuğu ikonu gizleniyor…"
        case .statusErrorRetry: return "Tekrar Dene"
        case .trustedAppsHeader: return "Güvenilir Uygulamalar"
        case .trustedAppsFooter: return "Bir uygulamayı güvenilir yapmak için açın. Güvenilir uygulamalar gösterge çıkarmaz."
        case .trustedAppsEmpty: return "Henüz uygulama eklenmedi. Güvenilir olarak işaretlemek için aşağıdan uygulama ekleyin."
        case .addAppButton: return "Uygulama Ekle…"
        case .removeFromList: return "Listeden Kaldır"
        case .usingNowStatus: return "Şu anda Koruma Geçersiz Kılma kullanıyor"
        case .lastUsedRecently: return "Yakın zamanda kullanıldı"
        case .restoreMacOSDefaults: return "macOS Varsayılanlarını Geri Yükle"
        case .restoreSuccessNotice: return "Özgün macOS gösterge ayarları geri yüklendi."
        case .resetToDefaults: return "Varsayılanlara Sıfırla"
        case .errorAccessControlCenter: return "Menü çubuğu ayar dosyası okunamadı. Lütfen “Erişim İzni Ver…” ile klasör iznini yeniden onaylayın."
        case .errorWriteSettings: return "Ayar dosyasına yazılamadı. Lütfen izinleri kontrol edip tekrar deneyin."
        case .errorUnsupportedFormat: return "Bu macOS sürümünde menü çubuğu ayar biçimi tanınmıyor."
        }
    }

    private static func spanish(_ key: ProtectionIndicatorStringKey) -> String {
        switch key {
        case .tabTitle: return "Indicador"
        case .headerTitle: return "Indicador de anulación de protección"
        case .headerSubtitle: return "Elige qué muestra macOS cuando una app usa la anulación de protección: nada, un icono en la barra de menús o la Actividad en directo."
        case .enableToggleTitle: return "Activar escudo de indicador"
        case .enableToggleSubtitle: return "Cuando está desactivado, SideClick no toca los ajustes de macOS ni ejecuta comprobaciones en segundo plano."
        case .indicatorSectionTitle: return "Estilo de indicador"
        case .indicatorSectionFooter: return "El icono de la barra de menús aparece cuando macOS oculta la Actividad en directo."
        case .choiceNone: return "Ninguno"
        case .choiceMenuBarIcon: return "Icono de barra"
        case .choiceLiveActivity: return "Actividad en directo"
        case .showForLabel: return "Mostrar para"
        case .audienceAllApps: return "Todas las apps"
        case .audienceUntrustedApps: return "Apps no confiables"
        case .audienceUntrustedSubtitle: return "Las apps de confianza de abajo nunca lo muestran."
        case .trustNewAppsTitle: return "Confiar automáticamente en apps nuevas"
        case .trustNewAppsSubtitle: return "Añade automáticamente las apps recién detectadas a la lista de confianza."
        case .accessSectionTitle: return "Acceso a archivos de ajustes"
        case .accessMenuBarSettings: return "Ajustes de barra de menús"
        case .accessMenuBarSettingsDesc: return "Controla si el icono alternativo aparece en la barra de menús."
        case .accessLiveActivitySettings: return "Ajustes de Actividad en directo"
        case .accessLiveActivitySettingsDesc: return "Guarda qué apps ocultan su Actividad en directo."
        case .accessGranted: return "Concedido"
        case .accessNeeded: return "Necesario"
        case .allowAccessButton: return "Permitir acceso…"
        case .accessNoFullDiskNote: return "No se requiere Acceso total al disco. Elegir cada archivo en el cuadro Abrir concede acceso solo a ese archivo."
        case .statusEnabled: return "Escudo de indicador activado"
        case .statusDisabled: return "Escudo de indicador desactivado"
        case .statusNeedsAccess: return "Necesita acceso a archivos de ajustes"
        case .statusUnsupportedMacOS: return "Requiere macOS 27.3 o posterior"
        case .statusUnsupportedDetail: return "Esta versión de macOS no ofrece los controles del indicador. Aun así puedes preparar tus preferencias aquí."
        case .statusApplying: return "Aplicando el cambio…"
        case .statusHidingIcon: return "Ocultando el icono de la barra…"
        case .statusErrorRetry: return "Reintentar"
        case .trustedAppsHeader: return "Apps de confianza"
        case .trustedAppsFooter: return "Activa una app para confiar en ella. Las apps de confianza nunca muestran indicador."
        case .trustedAppsEmpty: return "Aún no se han añadido apps. Añade una app abajo para marcarla como confiable."
        case .addAppButton: return "Añadir app…"
        case .removeFromList: return "Quitar de la lista"
        case .usingNowStatus: return "Usando la anulación ahora"
        case .lastUsedRecently: return "Usada recientemente"
        case .restoreMacOSDefaults: return "Restaurar valores de macOS"
        case .restoreSuccessNotice: return "Ajustes originales de macOS restaurados."
        case .resetToDefaults: return "Restablecer valores"
        case .errorAccessControlCenter: return "No se pudo leer el archivo de ajustes de la barra de menús. Pulsa «Permitir acceso…» para conceder acceso a la carpeta."
        case .errorWriteSettings: return "No se pudieron guardar los cambios en el archivo de ajustes. Comprueba los permisos e inténtalo de nuevo."
        case .errorUnsupportedFormat: return "Esta versión de macOS usa un formato de ajustes de la barra de menús no reconocido."
        }
    }

    private static func simplifiedChinese(_ key: ProtectionIndicatorStringKey) -> String {
        switch key {
        case .tabTitle: return "保护指示器"
        case .headerTitle: return "保护覆盖指示器"
        case .headerSubtitle: return "选择应用使用保护覆盖时 macOS 显示的内容：不显示、菜单栏小图标或实时活动胶囊。"
        case .enableToggleTitle: return "启用指示器屏蔽"
        case .enableToggleSubtitle: return "关闭时，SideClick 不会修改 macOS 指示器设置，也不会在后台运行任何检测。"
        case .indicatorSectionTitle: return "指示器样式"
        case .indicatorSectionFooter: return "当 macOS 隐藏实时活动时，会显示菜单栏图标。"
        case .choiceNone: return "无"
        case .choiceMenuBarIcon: return "菜单栏图标"
        case .choiceLiveActivity: return "实时活动"
        case .showForLabel: return "显示对象"
        case .audienceAllApps: return "所有应用"
        case .audienceUntrustedApps: return "未信任的应用"
        case .audienceUntrustedSubtitle: return "下方列出的受信任应用不会显示指示器。"
        case .trustNewAppsTitle: return "自动信任新应用"
        case .trustNewAppsSubtitle: return "自动将新检测到的应用加入受信任列表。"
        case .accessSectionTitle: return "设置文件访问权限"
        case .accessMenuBarSettings: return "菜单栏设置"
        case .accessMenuBarSettingsDesc: return "控制备用图标是否显示在菜单栏中。"
        case .accessLiveActivitySettings: return "实时活动设置"
        case .accessLiveActivitySettingsDesc: return "保存隐藏保护覆盖实时活动的应用列表。"
        case .accessGranted: return "已授权"
        case .accessNeeded: return "需要授权"
        case .allowAccessButton: return "允许访问…"
        case .accessNoFullDiskNote: return "无需完全磁盘访问权限。在系统打开对话框中选择对应设置文件即可仅授权该文件。"
        case .statusEnabled: return "指示器屏蔽已启用"
        case .statusDisabled: return "指示器屏蔽已关闭"
        case .statusNeedsAccess: return "需要设置文件访问权限"
        case .statusUnsupportedMacOS: return "需要 macOS 27.3 或更高版本"
        case .statusUnsupportedDetail: return "当前 macOS 版本未提供保护覆盖指示器控制项，你仍可在此预先配置偏好设置。"
        case .statusApplying: return "正在应用更改…"
        case .statusHidingIcon: return "正在隐藏菜单栏图标…"
        case .statusErrorRetry: return "重试"
        case .trustedAppsHeader: return "受信任的应用"
        case .trustedAppsFooter: return "开启开关以信任某应用。受信任的应用不会显示任何指示器。"
        case .trustedAppsEmpty: return "尚未添加应用。请在下方添加应用并标记为受信任。"
        case .addAppButton: return "添加应用…"
        case .removeFromList: return "从列表中移除"
        case .usingNowStatus: return "正在使用保护覆盖"
        case .lastUsedRecently: return "最近使用过"
        case .restoreMacOSDefaults: return "恢复 macOS 默认设置"
        case .restoreSuccessNotice: return "已恢复原始 macOS 指示器设置。"
        case .resetToDefaults: return "恢复默认"
        case .errorAccessControlCenter: return "无法读取菜单栏设置文件。请点击“允许访问…”重新授权该设置文件夹。"
        case .errorWriteSettings: return "无法写入设置文件。请检查权限后重试。"
        case .errorUnsupportedFormat: return "此 macOS 版本的菜单栏设置格式暂不支持。"
        }
    }

    private static func german(_ key: ProtectionIndicatorStringKey) -> String {
        switch key {
        case .tabTitle: return "Schutzanzeige"
        case .headerTitle: return "Anzeige für Schutzaufhebung"
        case .headerSubtitle: return "Wähle, was macOS anzeigt, wenn eine App die Schutzaufhebung nutzt: nichts, ein Menüleisten-Symbol oder die Live-Aktivität."
        case .enableToggleTitle: return "Anzeigeschutz aktivieren"
        case .enableToggleSubtitle: return "Wenn deaktiviert, lässt SideClick die macOS-Anzeigeeinstellungen unverändert und führt keine Hintergrundprüfung aus."
        case .indicatorSectionTitle: return "Anzeigestil"
        case .indicatorSectionFooter: return "Das Menüleisten-Symbol erscheint, wenn macOS eine Live-Aktivität ausblendet."
        case .choiceNone: return "Keine"
        case .choiceMenuBarIcon: return "Menüleisten-Symbol"
        case .choiceLiveActivity: return "Live-Aktivität"
        case .showForLabel: return "Anzeigen für"
        case .audienceAllApps: return "Alle Apps"
        case .audienceUntrustedApps: return "Nicht vertrauenswürdige Apps"
        case .audienceUntrustedSubtitle: return "Vertrauenswürdige Apps unten zeigen keine Anzeige."
        case .trustNewAppsTitle: return "Neuen Apps automatisch vertrauen"
        case .trustNewAppsSubtitle: return "Fügt neu erkannte Apps automatisch der Liste hinzu."
        case .accessSectionTitle: return "Zugriff auf Einstellungsdateien"
        case .accessMenuBarSettings: return "Menüleisten-Einstellungen"
        case .accessMenuBarSettingsDesc: return "Steuert, ob das Ausweichsymbol in der Menüleiste erscheint."
        case .accessLiveActivitySettings: return "Live-Aktivitäts-Einstellungen"
        case .accessLiveActivitySettingsDesc: return "Speichert, welche Apps ihre Live-Aktivität ausblenden."
        case .accessGranted: return "Erteilt"
        case .accessNeeded: return "Erforderlich"
        case .allowAccessButton: return "Zugriff erlauben…"
        case .accessNoFullDiskNote: return "Kein Festplattenvollzugriff nötig. Die Auswahl im Öffnen-Dialog gewährt nur Zugriff auf diese eine Datei."
        case .statusEnabled: return "Anzeigeschutz ist aktiviert"
        case .statusDisabled: return "Anzeigeschutz ist deaktiviert"
        case .statusNeedsAccess: return "Zugriff auf Einstellungsdateien erforderlich"
        case .statusUnsupportedMacOS: return "Erfordert macOS 27.3 oder neuer"
        case .statusUnsupportedDetail: return "Diese macOS-Version bietet keine Steuerung für die Schutzanzeige. Du kannst deine Einstellungen hier dennoch vorbereiten."
        case .statusApplying: return "Änderung wird angewendet…"
        case .statusHidingIcon: return "Menüleisten-Symbol wird ausgeblendet…"
        case .statusErrorRetry: return "Erneut versuchen"
        case .trustedAppsHeader: return "Vertrauenswürdige Apps"
        case .trustedAppsFooter: return "Schalte eine App ein, um ihr zu vertrauen. Sie zeigt dann keine Anzeige mehr."
        case .trustedAppsEmpty: return "Noch keine Apps hinzugefügt. Füge unten eine App hinzu."
        case .addAppButton: return "App hinzufügen…"
        case .removeFromList: return "Aus Liste entfernen"
        case .usingNowStatus: return "Nutzt gerade die Schutzaufhebung"
        case .lastUsedRecently: return "Kürzlich verwendet"
        case .restoreMacOSDefaults: return "macOS-Standard wiederherstellen"
        case .restoreSuccessNotice: return "Ursprüngliche macOS-Anzeigeeinstellungen wiederhergestellt."
        case .resetToDefaults: return "Auf Standard zurücksetzen"
        case .errorAccessControlCenter: return "Die Menüleisten-Einstellungsdatei konnte nicht gelesen werden. Klicke auf „Zugriff erlauben…“, um den Ordner freizugeben."
        case .errorWriteSettings: return "Änderungen konnten nicht in die Einstellungsdatei gespeichert werden. Bitte prüfe die Zugriffsrechte und versuche es erneut."
        case .errorUnsupportedFormat: return "Diese macOS-Version verwendet ein nicht erkanntes Format für die Menüleisten-Einstellungen."
        }
    }

    private static func french(_ key: ProtectionIndicatorStringKey) -> String {
        switch key {
        case .tabTitle: return "Indicateur"
        case .headerTitle: return "Indicateur de contournement"
        case .headerSubtitle: return "Choisissez ce que macOS affiche lorsqu’une app utilise le contournement de protection : rien, une icône dans la barre des menus ou l’activité en direct."
        case .enableToggleTitle: return "Activer la protection d’indicateur"
        case .enableToggleSubtitle: return "Une fois désactivé, SideClick ne modifie aucun réglage macOS et n’exécute aucune surveillance en arrière-plan."
        case .indicatorSectionTitle: return "Style d’indicateur"
        case .indicatorSectionFooter: return "L’icône de la barre des menus apparaît lorsque macOS masque une activité en direct."
        case .choiceNone: return "Aucun"
        case .choiceMenuBarIcon: return "Icône de barre"
        case .choiceLiveActivity: return "Activité en direct"
        case .showForLabel: return "Afficher pour"
        case .audienceAllApps: return "Toutes les apps"
        case .audienceUntrustedApps: return "Apps non approuvées"
        case .audienceUntrustedSubtitle: return "Les apps approuvées ci-dessous ne l’affichent jamais."
        case .trustNewAppsTitle: return "Approuver automatiquement les nouvelles apps"
        case .trustNewAppsSubtitle: return "Ajoute automatiquement les apps nouvellement détectées à la liste."
        case .accessSectionTitle: return "Accès aux fichiers de réglages"
        case .accessMenuBarSettings: return "Réglages de la barre des menus"
        case .accessMenuBarSettingsDesc: return "Détermine si l’icône de secours s’affiche dans la barre des menus."
        case .accessLiveActivitySettings: return "Réglages d’activité en direct"
        case .accessLiveActivitySettingsDesc: return "Enregistre les apps dont l’activité en direct est masquée."
        case .accessGranted: return "Accordé"
        case .accessNeeded: return "Requis"
        case .allowAccessButton: return "Autoriser l’accès…"
        case .accessNoFullDiskNote: return "L’accès complet au disque n’est pas requis. Choisir chaque fichier dans la fenêtre Ouvrir autorise uniquement ce fichier."
        case .statusEnabled: return "Protection d’indicateur activée"
        case .statusDisabled: return "Protection d’indicateur désactivée"
        case .statusNeedsAccess: return "Accès aux fichiers de réglages requis"
        case .statusUnsupportedMacOS: return "Nécessite macOS 27.3 ou ultérieur"
        case .statusUnsupportedDetail: return "Cette version de macOS n’offre pas ces contrôles d’indicateur. Vous pouvez tout de même préparer vos préférences ici."
        case .statusApplying: return "Application en cours…"
        case .statusHidingIcon: return "Masquage de l’icône…"
        case .statusErrorRetry: return "Réessayer"
        case .trustedAppsHeader: return "Apps approuvées"
        case .trustedAppsFooter: return "Activez une app pour l’approuver. Les apps approuvées n’affichent aucun indicateur."
        case .trustedAppsEmpty: return "Aucune app ajoutée. Ajoutez une app ci-dessous pour l’approuver."
        case .addAppButton: return "Ajouter une app…"
        case .removeFromList: return "Retirer de la liste"
        case .usingNowStatus: return "Utilise actuellement le contournement"
        case .lastUsedRecently: return "Utilisée récemment"
        case .restoreMacOSDefaults: return "Rétablir les réglages macOS"
        case .restoreSuccessNotice: return "Réglages d’origine de macOS rétablis."
        case .resetToDefaults: return "Réinitialiser"
        case .errorAccessControlCenter: return "Impossible de lire le fichier de réglages de la barre des menus. Cliquez sur « Autoriser l’accès… » pour autoriser le dossier."
        case .errorWriteSettings: return "Impossible d’enregistrer les modifications dans le fichier de réglages. Vérifiez les autorisations et réessayez."
        case .errorUnsupportedFormat: return "Cette version de macOS utilise un format de réglages de barre des menus non reconnu."
        }
    }

    private static func italian(_ key: ProtectionIndicatorStringKey) -> String {
        switch key {
        case .tabTitle: return "Indicatore"
        case .headerTitle: return "Indicatore di esclusione protezione"
        case .headerSubtitle: return "Scegli cosa mostra macOS quando un’app usa l’esclusione della protezione: nulla, un’icona nella barra dei menu o l’Attività in tempo reale."
        case .enableToggleTitle: return "Attiva schermo indicatore"
        case .enableToggleSubtitle: return "Quando è disattivato, SideClick non modifica le impostazioni di macOS e non avvia controlli in background."
        case .indicatorSectionTitle: return "Stile indicatore"
        case .indicatorSectionFooter: return "L’icona della barra dei menu compare quando macOS nasconde un’Attività in tempo reale."
        case .choiceNone: return "Nessuno"
        case .choiceMenuBarIcon: return "Icona barra menu"
        case .choiceLiveActivity: return "Attività live"
        case .showForLabel: return "Mostra per"
        case .audienceAllApps: return "Tutte le app"
        case .audienceUntrustedApps: return "App non attendibili"
        case .audienceUntrustedSubtitle: return "Le app attendibili elencate sotto non mostrano l’indicatore."
        case .trustNewAppsTitle: return "Considera attendibili le nuove app"
        case .trustNewAppsSubtitle: return "Aggiunge automaticamente le nuove app rilevate all’elenco attendibile."
        case .accessSectionTitle: return "Accesso ai file di impostazioni"
        case .accessMenuBarSettings: return "Impostazioni barra dei menu"
        case .accessMenuBarSettingsDesc: return "Controlla se l’icona secondaria compare nella barra dei menu."
        case .accessLiveActivitySettings: return "Impostazioni Attività live"
        case .accessLiveActivitySettingsDesc: return "Salva quali app nascondono la propria Attività live."
        case .accessGranted: return "Concesso"
        case .accessNeeded: return "Richiesto"
        case .allowAccessButton: return "Consenti accesso…"
        case .accessNoFullDiskNote: return "Non serve l’Accesso completo al disco. Scegliere ciascun file nella finestra Apri concede l’accesso solo a quel file."
        case .statusEnabled: return "Schermo indicatore attivo"
        case .statusDisabled: return "Schermo indicatore disattivo"
        case .statusNeedsAccess: return "Richiede accesso ai file di impostazioni"
        case .statusUnsupportedMacOS: return "Richiede macOS 27.3 o successivo"
        case .statusUnsupportedDetail: return "Questa versione di macOS non espone i controlli dell’indicatore. Puoi comunque preparare le preferenze qui."
        case .statusApplying: return "Applicazione modifica…"
        case .statusHidingIcon: return "Occultamento icona barra menu…"
        case .statusErrorRetry: return "Riprova"
        case .trustedAppsHeader: return "App attendibili"
        case .trustedAppsFooter: return "Attiva un’app per renderla attendibile. Le app attendibili non mostrano l’indicatore."
        case .trustedAppsEmpty: return "Nessuna app aggiunta. Aggiungi un’app qui sotto."
        case .addAppButton: return "Aggiungi app…"
        case .removeFromList: return "Rimuovi dall’elenco"
        case .usingNowStatus: return "In uso ora"
        case .lastUsedRecently: return "Usata di recente"
        case .restoreMacOSDefaults: return "Ripristina predefiniti macOS"
        case .restoreSuccessNotice: return "Impostazioni originali di macOS ripristinate."
        case .resetToDefaults: return "Ripristina predefiniti"
        case .errorAccessControlCenter: return "Impossibile leggere il file delle impostazioni della barra dei menu. Fai clic su «Consenti accesso…» per autorizzare la cartella."
        case .errorWriteSettings: return "Impossibile salvare le modifiche nel file delle impostazioni. Controlla i permessi e riprova."
        case .errorUnsupportedFormat: return "Questa versione di macOS utilizza un formato di impostazioni della barra dei menu non riconosciuto."
        }
    }

    private static func russian(_ key: ProtectionIndicatorStringKey) -> String {
        switch key {
        case .tabTitle: return "Индикатор"
        case .headerTitle: return "Индикатор обхода защиты"
        case .headerSubtitle: return "Выберите, что показывать, когда приложение использует обход защиты: ничего, значок в строке меню или окно Live Activity."
        case .enableToggleTitle: return "Включить скрытие индикатора"
        case .enableToggleSubtitle: return "Когда выключено, SideClick не меняет настройки macOS и не запускает фоновые проверки."
        case .indicatorSectionTitle: return "Стиль индикатора"
        case .indicatorSectionFooter: return "Значок в строке меню появляется, когда macOS скрывает Live Activity."
        case .choiceNone: return "Нет"
        case .choiceMenuBarIcon: return "Значок в меню"
        case .choiceLiveActivity: return "Live Activity"
        case .showForLabel: return "Показывать для"
        case .audienceAllApps: return "Всех приложений"
        case .audienceUntrustedApps: return "Недоверенных"
        case .audienceUntrustedSubtitle: return "Доверенные приложения ниже никогда не показывают индикатор."
        case .trustNewAppsTitle: return "Доверять новым приложениям"
        case .trustNewAppsSubtitle: return "Автоматически добавлять обнаруженные приложения в доверенные."
        case .accessSectionTitle: return "Доступ к файлам настроек"
        case .accessMenuBarSettings: return "Настройки строки меню"
        case .accessMenuBarSettingsDesc: return "Управляет отображением запасного значка в строке меню."
        case .accessLiveActivitySettings: return "Настройки Live Activity"
        case .accessLiveActivitySettingsDesc: return "Хранит список приложений со скрытой Live Activity."
        case .accessGranted: return "Разрешён"
        case .accessNeeded: return "Требуется"
        case .allowAccessButton: return "Разрешить доступ…"
        case .accessNoFullDiskNote: return "Полный доступ к диску не нужен. Выбор файла в диалоге Открыть даёт доступ только к нему."
        case .statusEnabled: return "Скрытие индикатора включено"
        case .statusDisabled: return "Скрытие индикатора выключено"
        case .statusNeedsAccess: return "Нужен доступ к файлам настроек"
        case .statusUnsupportedMacOS: return "Требуется macOS 27.3 или новее"
        case .statusUnsupportedDetail: return "Эта версия macOS не содержит нужных настроек индикатора. Вы всё равно можете задать параметры здесь."
        case .statusApplying: return "Применение изменений…"
        case .statusHidingIcon: return "Скрытие значка строки меню…"
        case .statusErrorRetry: return "Повторить"
        case .trustedAppsHeader: return "Доверенные приложения"
        case .trustedAppsFooter: return "Включите переключатель для доверия. Доверенные приложения не показывают индикатор."
        case .trustedAppsEmpty: return "Приложения пока не добавлены. Добавьте приложение ниже."
        case .addAppButton: return "Добавить приложение…"
        case .removeFromList: return "Удалить из списка"
        case .usingNowStatus: return "Используется сейчас"
        case .lastUsedRecently: return "Недавно использовалось"
        case .restoreMacOSDefaults: return "Вернуть настройки macOS"
        case .restoreSuccessNotice: return "Исходные настройки индикатора macOS восстановлены."
        case .resetToDefaults: return "Сбросить настройки"
        case .errorAccessControlCenter: return "Не удалось прочитать файл настроек строки меню. Нажмите «Разрешить доступ…», чтобы повторно открыть доступ к папке."
        case .errorWriteSettings: return "Не удалось сохранить изменения в файл настроек. Проверьте разрешения и повторите попытку."
        case .errorUnsupportedFormat: return "Эта версия macOS использует неизвестный формат настроек строки меню."
        }
    }
}
