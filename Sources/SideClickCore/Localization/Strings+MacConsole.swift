import Foundation

/// Plain-language, jargon-free copy keys for the Mac Console workspace & Menu Bar quick popover.
/// Derived from MIT-licensed VisualSystem Console concepts, tailored for SideClick Studio v2.0.
public enum MacConsoleStringKey: String, CaseIterable, Sendable {
    case workspaceTitle
    case workspaceSubtitle
    case telemetrySection
    case quickControlsSection
    case memoryByAppSection
    case storageSection

    case metricMemory
    case metricCPU
    case metricDiskFree
    case metricClearable
    case stateMeasuring
    case stateClean
    case suffixUsed
    case suffixFree
    case suffixToClean

    case keepAwakeTitle
    case keepAwakeSubtitle
    case keepAwakeLowPowerNotice
    case durationIndefinite
    case duration15m
    case duration30m
    case duration1h
    case duration2h

    case hideDockTitle
    case hideDockSubtitle
    case hideMenuBarTitle
    case hideMenuBarSubtitle
    case hideDesktopTitle
    case hideDesktopSubtitle
    case toggleFailedNotice

    case mirrorTitle
    case mirrorSubtitle
    case mirrorClose
    case mirrorNoCamera
    case mirrorCameraDeniedTitle
    case mirrorCameraDeniedBody
    case mirrorOpenSettings

    case flashlightTitle
    case flashlightSubtitle
    case flashlightHint

    case quitAppAction
    case quittingAppAction
    case noAppsFound

    case bucketAppCaches
    case bucketPackageCaches
    case bucketXcodeBuilds
    case clearAction
    case clearingAction
    case nothingToClear
    case refreshAction

    case popoverOpenSystemTools
    case popoverOpenSideClick
    case popoverClassicMenu
    case popoverMoreActions
    case popoverSmoothScroll
    case popoverReverseScroll
}

/// 8-language (`en`, `tr`, `es`, `zh-Hans`, `de`, `fr`, `it`, `ru`) plain-language copy for System Tools.
public enum MacConsoleStrings: Sendable {
    public static func text(
        _ key: MacConsoleStringKey,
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

    private static func english(_ key: MacConsoleStringKey) -> String {
        switch key {
        case .workspaceTitle: return "System Tools"
        case .workspaceSubtitle: return "Live Mac metrics, quick display toggles, safe cleanup, Mirror, and Flashlight."
        case .telemetrySection: return "Live Telemetry"
        case .quickControlsSection: return "Quick Controls"
        case .memoryByAppSection: return "Memory by App"
        case .storageSection: return "Storage & Safe Cleanup"
        case .metricMemory: return "Memory"
        case .metricCPU: return "CPU"
        case .metricDiskFree: return "Disk Free"
        case .metricClearable: return "Clearable"
        case .stateMeasuring: return "Measuring…"
        case .stateClean: return "Clean"
        case .suffixUsed: return "used"
        case .suffixFree: return "free"
        case .suffixToClean: return "to clean"
        case .keepAwakeTitle: return "Keep Awake"
        case .keepAwakeSubtitle: return "Prevent display sleep"
        case .keepAwakeLowPowerNotice: return "Keep Awake turned off for Low Power Mode."
        case .durationIndefinite: return "∞"
        case .duration15m: return "15m"
        case .duration30m: return "30m"
        case .duration1h: return "1h"
        case .duration2h: return "2h"
        case .hideDockTitle: return "Hide Dock"
        case .hideDockSubtitle: return "Hover edge to show"
        case .hideMenuBarTitle: return "Hide Menu Bar"
        case .hideMenuBarSubtitle: return "Move pointer up to show"
        case .hideDesktopTitle: return "Hide Desktop Items"
        case .hideDesktopSubtitle: return "Icons & widgets"
        case .toggleFailedNotice: return "Setting didn't change. Please try again."
        case .mirrorTitle: return "Mirror"
        case .mirrorSubtitle: return "Local live preview"
        case .mirrorClose: return "Close Mirror"
        case .mirrorNoCamera: return "No camera found."
        case .mirrorCameraDeniedTitle: return "Camera access needed"
        case .mirrorCameraDeniedBody: return "Allow camera access for Mirror in Privacy Settings. Nothing is ever recorded or sent anywhere."
        case .mirrorOpenSettings: return "Open Camera Settings"
        case .flashlightTitle: return "Flashlight"
        case .flashlightSubtitle: return "Bright white screen"
        case .flashlightHint: return "Move pointer or press Esc to close"
        case .quitAppAction: return "Quit"
        case .quittingAppAction: return "Quitting…"
        case .noAppsFound: return "No active apps sampled yet."
        case .bucketAppCaches: return "App Caches"
        case .bucketPackageCaches: return "Package Downloads"
        case .bucketXcodeBuilds: return "Xcode Build Files"
        case .clearAction: return "Clear"
        case .clearingAction: return "Clearing…"
        case .nothingToClear: return "Nothing idle to clear right now."
        case .refreshAction: return "Refresh"
        case .popoverOpenSystemTools: return "Open System Tools"
        case .popoverOpenSideClick: return "Open SideClick"
        case .popoverClassicMenu: return "Classic Menu"
        case .popoverMoreActions: return "More"
        case .popoverSmoothScroll: return "Smooth Scrolling"
        case .popoverReverseScroll: return "Reverse Scrolling"
        }
    }

    private static func turkish(_ key: MacConsoleStringKey) -> String {
        switch key {
        case .workspaceTitle: return "Sistem Araçları"
        case .workspaceSubtitle: return "Canlı Mac metrikleri, hızlı ekran anahtarları, güvenli temizlik, Ayna ve Fener."
        case .telemetrySection: return "Canlı Durum"
        case .quickControlsSection: return "Hızlı Kontroller"
        case .memoryByAppSection: return "Uygulamaya Göre Bellek"
        case .storageSection: return "Depolama ve Güvenli Temizlik"
        case .metricMemory: return "Bellek"
        case .metricCPU: return "CPU"
        case .metricDiskFree: return "Boş Alan"
        case .metricClearable: return "Temizlenebilir"
        case .stateMeasuring: return "Ölçülüyor…"
        case .stateClean: return "Temiz"
        case .suffixUsed: return "kullanılıyor"
        case .suffixFree: return "boş"
        case .suffixToClean: return "temizlenebilir"
        case .keepAwakeTitle: return "Uyanık Tut"
        case .keepAwakeSubtitle: return "Ekran uykusunu engelle"
        case .keepAwakeLowPowerNotice: return "Düşük Güç Modu nedeniyle Uyanık Tut kapatıldı."
        case .durationIndefinite: return "∞"
        case .duration15m: return "15 dk"
        case .duration30m: return "30 dk"
        case .duration1h: return "1 sa"
        case .duration2h: return "2 sa"
        case .hideDockTitle: return "Dock'u Gizle"
        case .hideDockSubtitle: return "Kenara gelince görünür"
        case .hideMenuBarTitle: return "Menü Çubuğunu Gizle"
        case .hideMenuBarSubtitle: return "Üste gelince görünür"
        case .hideDesktopTitle: return "Masaüstünü Gizle"
        case .hideDesktopSubtitle: return "Simgeler ve araç takımları"
        case .toggleFailedNotice: return "Ayar değiştirilemedi. Lütfen tekrar deneyin."
        case .mirrorTitle: return "Ayna"
        case .mirrorSubtitle: return "Yerel canlı önizleme"
        case .mirrorClose: return "Aynayı Kapat"
        case .mirrorNoCamera: return "Kamera bulunamadı."
        case .mirrorCameraDeniedTitle: return "Kamera izni gerekli"
        case .mirrorCameraDeniedBody: return "Ayna için Gizlilik Ayarlarından kamera izni verin. Hiçbir şey kaydedilmez veya gönderilmez."
        case .mirrorOpenSettings: return "Kamera Ayarlarını Aç"
        case .flashlightTitle: return "Ekran Feneri"
        case .flashlightSubtitle: return "Parlak beyaz ekran"
        case .flashlightHint: return "Kapatmak için fareyi oynatın veya Esc'ye basın"
        case .quitAppAction: return "Çık"
        case .quittingAppAction: return "Kapanıyor…"
        case .noAppsFound: return "Henüz uygulama verisi okunmadı."
        case .bucketAppCaches: return "Uygulama Önbellekleri"
        case .bucketPackageCaches: return "Paket İndirmeleri"
        case .bucketXcodeBuilds: return "Xcode Derleme Dosyaları"
        case .clearAction: return "Temizle"
        case .clearingAction: return "Temizleniyor…"
        case .nothingToClear: return "Şu an temizlenecek boşta dosya yok."
        case .refreshAction: return "Yenile"
        case .popoverOpenSystemTools: return "Sistem Araçlarını Aç"
        case .popoverOpenSideClick: return "SideClick'i Aç"
        case .popoverClassicMenu: return "Klasik Menü"
        case .popoverMoreActions: return "Diğer"
        case .popoverSmoothScroll: return "Akıcı Kaydırma"
        case .popoverReverseScroll: return "Ters Kaydırma"
        }
    }

    private static func spanish(_ key: MacConsoleStringKey) -> String {
        switch key {
        case .workspaceTitle: return "Herramientas del sistema"
        case .workspaceSubtitle: return "Métricas en vivo, controles rápidos, limpieza segura, Espejo y Linterna."
        case .telemetrySection: return "Estado en vivo"
        case .quickControlsSection: return "Controles rápidos"
        case .memoryByAppSection: return "Memoria por app"
        case .storageSection: return "Almacenamiento y limpieza"
        case .metricMemory: return "Memoria"
        case .metricCPU: return "CPU"
        case .metricDiskFree: return "Espacio libre"
        case .metricClearable: return "Limpiable"
        case .stateMeasuring: return "Midiendo…"
        case .stateClean: return "Limpio"
        case .suffixUsed: return "en uso"
        case .suffixFree: return "libre"
        case .suffixToClean: return "por limpiar"
        case .keepAwakeTitle: return "Mantener despierto"
        case .keepAwakeSubtitle: return "Evita que la pantalla duerma"
        case .keepAwakeLowPowerNotice: return "Mantener despierto se desactivó por Bajo consumo."
        case .durationIndefinite: return "∞"
        case .duration15m: return "15 m"
        case .duration30m: return "30 m"
        case .duration1h: return "1 h"
        case .duration2h: return "2 h"
        case .hideDockTitle: return "Ocultar Dock"
        case .hideDockSubtitle: return "Pasa el cursor para verlo"
        case .hideMenuBarTitle: return "Ocultar barra de menús"
        case .hideMenuBarSubtitle: return "Sube el cursor para verla"
        case .hideDesktopTitle: return "Ocultar escritorio"
        case .hideDesktopSubtitle: return "Iconos y widgets"
        case .toggleFailedNotice: return "El ajuste no cambió. Inténtalo de nuevo."
        case .mirrorTitle: return "Espejo"
        case .mirrorSubtitle: return "Vista previa local"
        case .mirrorClose: return "Cerrar Espejo"
        case .mirrorNoCamera: return "No se encontró ninguna cámara."
        case .mirrorCameraDeniedTitle: return "Permiso de cámara requerido"
        case .mirrorCameraDeniedBody: return "Permite la cámara en Privacidad. Nunca se graba ni se envía nada."
        case .mirrorOpenSettings: return "Abrir cámara"
        case .flashlightTitle: return "Linterna"
        case .flashlightSubtitle: return "Pantalla blanca brillante"
        case .flashlightHint: return "Mueve el cursor o pulsa Esc"
        case .quitAppAction: return "Salir"
        case .quittingAppAction: return "Saliendo…"
        case .noAppsFound: return "Aún no hay apps medidas."
        case .bucketAppCaches: return "Cachés de apps"
        case .bucketPackageCaches: return "Descargas de paquetes"
        case .bucketXcodeBuilds: return "Archivos de Xcode"
        case .clearAction: return "Limpiar"
        case .clearingAction: return "Limpiando…"
        case .nothingToClear: return "Nada inactivo para limpiar."
        case .refreshAction: return "Actualizar"
        case .popoverOpenSystemTools: return "Abrir herramientas"
        case .popoverOpenSideClick: return "Abrir SideClick"
        case .popoverClassicMenu: return "Menú clásico"
        case .popoverMoreActions: return "Más"
        case .popoverSmoothScroll: return "Desplazamiento suave"
        case .popoverReverseScroll: return "Invertir desplazamiento"
        }
    }

    private static func simplifiedChinese(_ key: MacConsoleStringKey) -> String {
        switch key {
        case .workspaceTitle: return "系统工具"
        case .workspaceSubtitle: return "实时 Mac 状态、快捷显示开关、安全清理、镜子与手电筒。"
        case .telemetrySection: return "实时状态"
        case .quickControlsSection: return "快捷控制"
        case .memoryByAppSection: return "应用内存占用"
        case .storageSection: return "存储与安全清理"
        case .metricMemory: return "内存"
        case .metricCPU: return "CPU"
        case .metricDiskFree: return "可用空间"
        case .metricClearable: return "可清理"
        case .stateMeasuring: return "测量中…"
        case .stateClean: return "干净"
        case .suffixUsed: return "已用"
        case .suffixFree: return "可用"
        case .suffixToClean: return "可清理"
        case .keepAwakeTitle: return "保持唤醒"
        case .keepAwakeSubtitle: return "防止显示器休眠"
        case .keepAwakeLowPowerNotice: return "因低电量模式，保持唤醒已关闭。"
        case .durationIndefinite: return "∞"
        case .duration15m: return "15分"
        case .duration30m: return "30分"
        case .duration1h: return "1时"
        case .duration2h: return "2时"
        case .hideDockTitle: return "隐藏程序坞"
        case .hideDockSubtitle: return "移至边缘显示"
        case .hideMenuBarTitle: return "隐藏菜单栏"
        case .hideMenuBarSubtitle: return "上移指针显示"
        case .hideDesktopTitle: return "隐藏桌面项目"
        case .hideDesktopSubtitle: return "图标与小组件"
        case .toggleFailedNotice: return "设置未更改，请重试。"
        case .mirrorTitle: return "镜子"
        case .mirrorSubtitle: return "本地实时预览"
        case .mirrorClose: return "关闭镜子"
        case .mirrorNoCamera: return "未找到摄像头。"
        case .mirrorCameraDeniedTitle: return "需要摄像头权限"
        case .mirrorCameraDeniedBody: return "请在隐私设置中允许访问摄像头。不会录制或上传任何内容。"
        case .mirrorOpenSettings: return "打开摄像头设置"
        case .flashlightTitle: return "手电筒"
        case .flashlightSubtitle: return "高亮纯白屏幕"
        case .flashlightHint: return "移动指针或按 Esc 关闭"
        case .quitAppAction: return "退出"
        case .quittingAppAction: return "正在退出…"
        case .noAppsFound: return "暂无应用数据。"
        case .bucketAppCaches: return "应用缓存"
        case .bucketPackageCaches: return "包下载缓存"
        case .bucketXcodeBuilds: return "Xcode 构建文件"
        case .clearAction: return "清理"
        case .clearingAction: return "清理中…"
        case .nothingToClear: return "目前没有可清理的闲置文件。"
        case .refreshAction: return "刷新"
        case .popoverOpenSystemTools: return "打开系统工具"
        case .popoverOpenSideClick: return "打开 SideClick"
        case .popoverClassicMenu: return "经典菜单"
        case .popoverMoreActions: return "更多"
        case .popoverSmoothScroll: return "平滑滚动"
        case .popoverReverseScroll: return "反向滚动"
        }
    }

    private static func german(_ key: MacConsoleStringKey) -> String {
        switch key {
        case .workspaceTitle: return "Systemwerkzeuge"
        case .workspaceSubtitle: return "Live-Metriken, schnelle Anzeige-Schalter, sichere Bereinigung, Spiegel und Lampe."
        case .telemetrySection: return "Live-Status"
        case .quickControlsSection: return "Schnellsteuerung"
        case .memoryByAppSection: return "Speicher nach App"
        case .storageSection: return "Speicher & Bereinigung"
        case .metricMemory: return "Speicher"
        case .metricCPU: return "CPU"
        case .metricDiskFree: return "Freier Speicher"
        case .metricClearable: return "Bereinigbar"
        case .stateMeasuring: return "Messung…"
        case .stateClean: return "Sauber"
        case .suffixUsed: return "belegt"
        case .suffixFree: return "frei"
        case .suffixToClean: return "zu bereinigen"
        case .keepAwakeTitle: return "Wach halten"
        case .keepAwakeSubtitle: return "Bildschirm aktiv lassen"
        case .keepAwakeLowPowerNotice: return "Wach halten wurde im Stromsparmodus beendet."
        case .durationIndefinite: return "∞"
        case .duration15m: return "15 m"
        case .duration30m: return "30 m"
        case .duration1h: return "1 h"
        case .duration2h: return "2 h"
        case .hideDockTitle: return "Dock ausblenden"
        case .hideDockSubtitle: return "Am Rand zeigen"
        case .hideMenuBarTitle: return "Menüleiste ausblenden"
        case .hideMenuBarSubtitle: return "Oben zeigen"
        case .hideDesktopTitle: return "Schreibtisch ausblenden"
        case .hideDesktopSubtitle: return "Symbole & Widgets"
        case .toggleFailedNotice: return "Einstellung nicht geändert. Bitte erneut versuchen."
        case .mirrorTitle: return "Spiegel"
        case .mirrorSubtitle: return "Lokale Live-Vorschau"
        case .mirrorClose: return "Spiegel schließen"
        case .mirrorNoCamera: return "Keine Kamera gefunden."
        case .mirrorCameraDeniedTitle: return "Kamerazugriff nötig"
        case .mirrorCameraDeniedBody: return "Erlaube die Kamera im Datenschutz. Es wird nichts aufgenommen oder gesendet."
        case .mirrorOpenSettings: return "Kamera öffnen"
        case .flashlightTitle: return "Taschenlampe"
        case .flashlightSubtitle: return "Heller weißer Bildschirm"
        case .flashlightHint: return "Maus bewegen oder Esc drücken"
        case .quitAppAction: return "Beenden"
        case .quittingAppAction: return "Beende…"
        case .noAppsFound: return "Noch keine Apps erfasst."
        case .bucketAppCaches: return "App-Caches"
        case .bucketPackageCaches: return "Paket-Downloads"
        case .bucketXcodeBuilds: return "Xcode-Build-Dateien"
        case .clearAction: return "Löschen"
        case .clearingAction: return "Lösche…"
        case .nothingToClear: return "Derzeit nichts Inaktives zu löschen."
        case .refreshAction: return "Aktualisieren"
        case .popoverOpenSystemTools: return "Werkzeuge öffnen"
        case .popoverOpenSideClick: return "SideClick öffnen"
        case .popoverClassicMenu: return "Klassisches Menü"
        case .popoverMoreActions: return "Mehr"
        case .popoverSmoothScroll: return "Sanftes Scrollen"
        case .popoverReverseScroll: return "Scrollen umkehren"
        }
    }

    private static func french(_ key: MacConsoleStringKey) -> String {
        switch key {
        case .workspaceTitle: return "Outils système"
        case .workspaceSubtitle: return "Mesures en direct, réglages rapides, nettoyage sûr, Miroir et Torche."
        case .telemetrySection: return "État en direct"
        case .quickControlsSection: return "Contrôles rapides"
        case .memoryByAppSection: return "Mémoire par app"
        case .storageSection: return "Stockage & nettoyage"
        case .metricMemory: return "Mémoire"
        case .metricCPU: return "CPU"
        case .metricDiskFree: return "Espace libre"
        case .metricClearable: return "Nettoyable"
        case .stateMeasuring: return "Mesure…"
        case .stateClean: return "Propre"
        case .suffixUsed: return "utilisés"
        case .suffixFree: return "libres"
        case .suffixToClean: return "à nettoyer"
        case .keepAwakeTitle: return "Garder éveillé"
        case .keepAwakeSubtitle: return "Empêcher la veille écran"
        case .keepAwakeLowPowerNotice: return "Désactivé pour le mode Économie d'énergie."
        case .durationIndefinite: return "∞"
        case .duration15m: return "15 m"
        case .duration30m: return "30 m"
        case .duration1h: return "1 h"
        case .duration2h: return "2 h"
        case .hideDockTitle: return "Masquer le Dock"
        case .hideDockSubtitle: return "Survolez le bord"
        case .hideMenuBarTitle: return "Masquer la barre"
        case .hideMenuBarSubtitle: return "Montez le pointeur"
        case .hideDesktopTitle: return "Masquer le bureau"
        case .hideDesktopSubtitle: return "Icônes et widgets"
        case .toggleFailedNotice: return "Réglage inchangé. Réessayez."
        case .mirrorTitle: return "Miroir"
        case .mirrorSubtitle: return "Aperçu local en direct"
        case .mirrorClose: return "Fermer le miroir"
        case .mirrorNoCamera: return "Aucune caméra trouvée."
        case .mirrorCameraDeniedTitle: return "Accès caméra requis"
        case .mirrorCameraDeniedBody: return "Autorisez la caméra dans Confidentialité. Rien n'est enregistré ni envoyé."
        case .mirrorOpenSettings: return "Ouvrir Caméra"
        case .flashlightTitle: return "Torche"
        case .flashlightSubtitle: return "Écran blanc lumineux"
        case .flashlightHint: return "Bougez le pointeur ou Esc"
        case .quitAppAction: return "Quitter"
        case .quittingAppAction: return "Fermeture…"
        case .noAppsFound: return "Aucune app mesurée."
        case .bucketAppCaches: return "Caches d'apps"
        case .bucketPackageCaches: return "Paquets téléchargés"
        case .bucketXcodeBuilds: return "Fichiers Xcode"
        case .clearAction: return "Nettoyer"
        case .clearingAction: return "Nettoyage…"
        case .nothingToClear: return "Rien d'inactif à nettoyer."
        case .refreshAction: return "Actualiser"
        case .popoverOpenSystemTools: return "Ouvrir les outils"
        case .popoverOpenSideClick: return "Ouvrir SideClick"
        case .popoverClassicMenu: return "Menu classique"
        case .popoverMoreActions: return "Plus"
        case .popoverSmoothScroll: return "Défilement fluide"
        case .popoverReverseScroll: return "Inverser le défilement"
        }
    }

    private static func italian(_ key: MacConsoleStringKey) -> String {
        switch key {
        case .workspaceTitle: return "Strumenti di sistema"
        case .workspaceSubtitle: return "Metriche dal vivo, comandi rapidi, pulizia sicura, Specchio e Torcia."
        case .telemetrySection: return "Stato dal vivo"
        case .quickControlsSection: return "Controlli rapidi"
        case .memoryByAppSection: return "Memoria per app"
        case .storageSection: return "Archiviazione e pulizia"
        case .metricMemory: return "Memoria"
        case .metricCPU: return "CPU"
        case .metricDiskFree: return "Spazio libero"
        case .metricClearable: return "Pulibile"
        case .stateMeasuring: return "Misurazione…"
        case .stateClean: return "Pulito"
        case .suffixUsed: return "in uso"
        case .suffixFree: return "liberi"
        case .suffixToClean: return "da pulire"
        case .keepAwakeTitle: return "Mantieni attivo"
        case .keepAwakeSubtitle: return "Evita lo stop schermo"
        case .keepAwakeLowPowerNotice: return "Disattivato per Risparmio energetico."
        case .durationIndefinite: return "∞"
        case .duration15m: return "15 m"
        case .duration30m: return "30 m"
        case .duration1h: return "1 h"
        case .duration2h: return "2 h"
        case .hideDockTitle: return "Nascondi Dock"
        case .hideDockSubtitle: return "Passa sul bordo"
        case .hideMenuBarTitle: return "Nascondi barra menu"
        case .hideMenuBarSubtitle: return "Sposta in alto"
        case .hideDesktopTitle: return "Nascondi scrivania"
        case .hideDesktopSubtitle: return "Icone e widget"
        case .toggleFailedNotice: return "Impostazione invariata. Riprova."
        case .mirrorTitle: return "Specchio"
        case .mirrorSubtitle: return "Anteprima locale live"
        case .mirrorClose: return "Chiudi Specchio"
        case .mirrorNoCamera: return "Nessuna fotocamera trovata."
        case .mirrorCameraDeniedTitle: return "Accesso fotocamera richiesto"
        case .mirrorCameraDeniedBody: return "Consenti la fotocamera in Privacy. Nulla viene registrato o inviato."
        case .mirrorOpenSettings: return "Apri Fotocamera"
        case .flashlightTitle: return "Torcia"
        case .flashlightSubtitle: return "Schermo bianco intenso"
        case .flashlightHint: return "Muovi il puntatore o Esc"
        case .quitAppAction: return "Esci"
        case .quittingAppAction: return "Chiusura…"
        case .noAppsFound: return "Nessuna app rilevata."
        case .bucketAppCaches: return "Cache delle app"
        case .bucketPackageCaches: return "Pacchetti scaricati"
        case .bucketXcodeBuilds: return "File build Xcode"
        case .clearAction: return "Pulisci"
        case .clearingAction: return "Pulizia…"
        case .nothingToClear: return "Nulla di inattivo da pulire."
        case .refreshAction: return "Aggiorna"
        case .popoverOpenSystemTools: return "Apri strumenti"
        case .popoverOpenSideClick: return "Apri SideClick"
        case .popoverClassicMenu: return "Menu classico"
        case .popoverMoreActions: return "Altro"
        case .popoverSmoothScroll: return "Scorrimento fluido"
        case .popoverReverseScroll: return "Inverti scorrimento"
        }
    }

    private static func russian(_ key: MacConsoleStringKey) -> String {
        switch key {
        case .workspaceTitle: return "Системные утилиты"
        case .workspaceSubtitle: return "Живые метрики, быстрые переключатели экрана, очистка, Зеркало и Фонарик."
        case .telemetrySection: return "Живое состояние"
        case .quickControlsSection: return "Быстрое управление"
        case .memoryByAppSection: return "Память по приложениям"
        case .storageSection: return "Хранилище и очистка"
        case .metricMemory: return "Память"
        case .metricCPU: return "CPU"
        case .metricDiskFree: return "Свободно"
        case .metricClearable: return "Можно очистить"
        case .stateMeasuring: return "Измерение…"
        case .stateClean: return "Чисто"
        case .suffixUsed: return "занято"
        case .suffixFree: return "свободно"
        case .suffixToClean: return "к очистке"
        case .keepAwakeTitle: return "Не спать"
        case .keepAwakeSubtitle: return "Не гасить экран"
        case .keepAwakeLowPowerNotice: return "Отключено из-за режима энергосбережения."
        case .durationIndefinite: return "∞"
        case .duration15m: return "15 мин"
        case .duration30m: return "30 мин"
        case .duration1h: return "1 ч"
        case .duration2h: return "2 ч"
        case .hideDockTitle: return "Скрыть Dock"
        case .hideDockSubtitle: return "Наведите на край"
        case .hideMenuBarTitle: return "Скрыть строку меню"
        case .hideMenuBarSubtitle: return "Наведите вверх"
        case .hideDesktopTitle: return "Скрыть рабочий стол"
        case .hideDesktopSubtitle: return "Значки и виджеты"
        case .toggleFailedNotice: return "Настройка не изменилась. Повторите попытку."
        case .mirrorTitle: return "Зеркало"
        case .mirrorSubtitle: return "Локальное превью"
        case .mirrorClose: return "Закрыть зеркало"
        case .mirrorNoCamera: return "Камера не найдена."
        case .mirrorCameraDeniedTitle: return "Нужен доступ к камере"
        case .mirrorCameraDeniedBody: return "Разрешите камеру в Конфиденциальности. Запись и отправка не выполняются."
        case .mirrorOpenSettings: return "Открыть настройки камеры"
        case .flashlightTitle: return "Фонарик"
        case .flashlightSubtitle: return "Яркий белый экран"
        case .flashlightHint: return "Сдвиньте курсор или Esc"
        case .quitAppAction: return "Завершить"
        case .quittingAppAction: return "Выход…"
        case .noAppsFound: return "Данные ещё не собраны."
        case .bucketAppCaches: return "Кэш приложений"
        case .bucketPackageCaches: return "Кэш пакетов"
        case .bucketXcodeBuilds: return "Сборки Xcode"
        case .clearAction: return "Очистить"
        case .clearingAction: return "Очистка…"
        case .nothingToClear: return "Нет неактивных файлов для очистки."
        case .refreshAction: return "Обновить"
        case .popoverOpenSystemTools: return "Открыть утилиты"
        case .popoverOpenSideClick: return "Открыть SideClick"
        case .popoverClassicMenu: return "Классическое меню"
        case .popoverMoreActions: return "Ещё"
        case .popoverSmoothScroll: return "Плавная прокрутка"
        case .popoverReverseScroll: return "Обратная прокрутка"
        }
    }
}
