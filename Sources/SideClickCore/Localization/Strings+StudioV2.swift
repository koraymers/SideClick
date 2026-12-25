import Foundation

/// SideClick v2.0 Studio Redesign workspace & control localization keys.
public enum StudioV2StringKey: String, CaseIterable, Sendable {
    // 6 calm workspaces (extensible slot reserved for future Touchpad workspace)
    case wsButtons
    case wsPointAndScroll
    case wsAppWheel
    case wsAutomations
    case wsFocusAndShield
    case wsSettings

    // Workspace subtitles
    case wsButtonsSubtitle
    case wsPointAndScrollSubtitle
    case wsAppWheelSubtitle
    case wsAutomationsSubtitle
    case wsFocusAndShieldSubtitle
    case wsSettingsSubtitle

    // Shared Studio UI controls
    case advanced
    case resetDefaults
    case liveScrollTest
    case liveScrollTestHint
    case pointingSection
    case scrollingSection
    case gesturesTab
    case macrosTab
    case holdModeShort
    case tapModeShort
    case pauseShort
    case resumeShort
    case customizeTitle
    case searchActionsPlaceholder
    case moreActions
    case done
    case addAppProfileTitle
    case addAppProfileSubtitle
    case searchAppsPlaceholder
    case addSelected
    case starterTemplatesHeader
    case noExternalMouse
    case noDeviceConnected
    case setupNeeded
    case captureButton
    case appearanceSection
    case startupAndDiagnosticsSection
    case toolsAndAbout
    case openLiveMonitor
    case checkUpdates
    case replaySetup
    case downloadsPermissionTitle
    case downloadsPermissionSubtitle
    case feedbackSection
    case localOnlyBadge
    case pressSideButtonHint
    case applyAllApps
    case applyOnlyInApp
    case directionNatural
    case directionClassic
    case themeAutoShort
    case themeLightShort
    case themeDarkShort
    case btnMiddleShort
    case btnBackShort
    case btnForwardShort
    case btnThumbShort
    case btnTopShort
    case btnThumbWheelShort

    // App Picker Drawer & Onboarding Skip
    case runningAppsHeader
    case installedAppsHeader
    case appProfileAlreadyAdded
    case scanningInstalledApps
    case noAppsFoundTitle
    case noAppsFoundHint
    case clearSearch
    case missingAppHint
    case skipForNow
}

/// 8-language (`en`, `tr`, `es`, `zh-Hans`, `de`, `fr`, `it`, `ru`) plain-language copy for Studio v2.0.
public enum StudioV2Strings: Sendable {
    public static func selectedAppsCount(
        _ count: Int,
        language: AppLanguage = AppLanguage.current
    ) -> String {
        switch language {
        case .english: return "\(count) selected"
        case .turkish: return "\(count) seçildi"
        case .spanish: return count == 1 ? "1 seleccionada" : "\(count) seleccionadas"
        case .simplifiedChinese: return "已选 \(count) 项"
        case .german: return "\(count) ausgewählt"
        case .french: return count == 1 ? "1 sélectionnée" : "\(count) sélectionnées"
        case .italian: return count == 1 ? "1 selezionata" : "\(count) selezionate"
        case .russian: return "Выбрано: \(count)"
        }
    }

    public static func languagesCount(
        _ count: Int,
        language: AppLanguage = AppLanguage.current
    ) -> String {
        switch language {
        case .english: return "\(count) languages"
        case .turkish: return "\(count) dil"
        case .spanish: return "\(count) idiomas"
        case .simplifiedChinese: return "\(count) 种语言"
        case .german: return "\(count) Sprachen"
        case .french: return "\(count) langues"
        case .italian: return "\(count) lingue"
        case .russian: return "\(count) языков"
        }
    }

    public static func text(
        _ key: StudioV2StringKey,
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

    private static func english(_ key: StudioV2StringKey) -> String {
        switch key {
        case .wsButtons: return "Buttons"
        case .wsPointAndScroll: return "Point & Scroll"
        case .wsAppWheel: return "App Wheel"
        case .wsAutomations: return "Automations"
        case .wsFocusAndShield: return "Focus & Shield"
        case .wsSettings: return "Settings"
        case .wsButtonsSubtitle: return "Click any callout or press a mouse button to customize."
        case .wsPointAndScrollSubtitle: return "Tune pointer feel and smooth wheel scrolling. Built-in trackpad stays native."
        case .wsAppWheelSubtitle: return "Launch favorite apps, clipboard items, and recent downloads at your cursor."
        case .wsAutomationsSubtitle: return "Directional mouse gestures and multi-step shortcuts in one calm space."
        case .wsFocusAndShieldSubtitle: return "Window focus behavior, per-app exceptions, and privacy indicator preferences."
        case .wsSettingsSubtitle: return "Appearance, connected mice, permissions, startup, and diagnostics."
        case .advanced: return "Advanced"
        case .resetDefaults: return "Reset Defaults"
        case .liveScrollTest: return "Live Scroll Test"
        case .liveScrollTestHint: return "Scroll here to feel smoothing immediately."
        case .pointingSection: return "Pointing"
        case .scrollingSection: return "Scrolling"
        case .gesturesTab: return "Gestures"
        case .macrosTab: return "Macros"
        case .holdModeShort: return "Hold"
        case .tapModeShort: return "Tap"
        case .pauseShort: return "Pause"
        case .resumeShort: return "Resume"
        case .customizeTitle: return "Customize"
        case .searchActionsPlaceholder: return "Search actions..."
        case .moreActions: return "More actions"
        case .done: return "Done"
        case .addAppProfileTitle: return "Add App Profile"
        case .addAppProfileSubtitle: return "Custom button rules for your favorite apps."
        case .searchAppsPlaceholder: return "Search apps..."
        case .addSelected: return "Add Selected"
        case .starterTemplatesHeader: return "Starter Templates"
        case .noExternalMouse: return "No External Mouse"
        case .noDeviceConnected: return "No Device Connected"
        case .setupNeeded: return "Setup Needed"
        case .captureButton: return "Capture Button"
        case .appearanceSection: return "Appearance"
        case .startupAndDiagnosticsSection: return "Startup & Diagnostics"
        case .toolsAndAbout: return "Tools & About"
        case .openLiveMonitor: return "Live Monitor"
        case .checkUpdates: return "Check Updates"
        case .replaySetup: return "Replay Setup"
        case .downloadsPermissionTitle: return "Downloads Folder"
        case .downloadsPermissionSubtitle: return "Optional access for App Wheel recent downloads."
        case .feedbackSection: return "About & Feedback"
        case .localOnlyBadge: return "100% local"
        case .pressSideButtonHint: return "Press any side button to highlight it live"
        case .applyAllApps: return "Applies to All Apps"
        case .applyOnlyInApp: return "Only in this app"
        case .directionNatural: return "Natural"
        case .directionClassic: return "Classic"
        case .themeAutoShort: return "Auto"
        case .themeLightShort: return "Light"
        case .themeDarkShort: return "Dark"
        case .btnMiddleShort: return "Middle Click"
        case .btnBackShort: return "Back"
        case .btnForwardShort: return "Forward"
        case .btnThumbShort: return "Thumb Button"
        case .btnTopShort: return "Top Button"
        case .btnThumbWheelShort: return "Thumb Wheel"
        case .runningAppsHeader: return "Running"
        case .installedAppsHeader: return "Installed Apps"
        case .appProfileAlreadyAdded: return "Added"
        case .scanningInstalledApps: return "Finding installed apps..."
        case .noAppsFoundTitle: return "No matching apps"
        case .noAppsFoundHint: return "Try another name, or open an app in a custom folder to see it here."
        case .clearSearch: return "Clear Search"
        case .missingAppHint: return "Standard apps appear automatically. Open an app in a custom folder first to add it."
        case .skipForNow: return "Skip for Now"
        }
    }

    private static func turkish(_ key: StudioV2StringKey) -> String {
        switch key {
        case .wsButtons: return "Tuşlar"
        case .wsPointAndScroll: return "İmleç ve Kaydırma"
        case .wsAppWheel: return "Uygulama Tekerleği"
        case .wsAutomations: return "Otomasyonlar"
        case .wsFocusAndShield: return "Odak ve Kalkan"
        case .wsSettings: return "Ayarlar"
        case .wsButtonsSubtitle: return "Özelleştirmek için herhangi bir etikete tıklayın veya fare tuşuna basın."
        case .wsPointAndScrollSubtitle: return "İmleç hissini ve yumuşak kaydırmayı ayarlayın. Yerleşik trackpad doğal kalır."
        case .wsAppWheelSubtitle: return "Favori uygulamaları, pano öğelerini ve son indirilenleri imleç altında açın."
        case .wsAutomationsSubtitle: return "Yönlü fare jestleri ve çok adımlı kısayollar tek sakin alanda."
        case .wsFocusAndShieldSubtitle: return "Pencere odak davranışı, uygulama istisnaları ve gizlilik göstergesi ayarları."
        case .wsSettingsSubtitle: return "Görünüm, bağlı fareler, izinler, başlangıç ve tanılama."
        case .advanced: return "Gelişmiş"
        case .resetDefaults: return "Varsayılanlara Sıfırla"
        case .liveScrollTest: return "Canlı Kaydırma Testi"
        case .liveScrollTestHint: return "Yumuşatmayı anında hissetmek için burada kaydırın."
        case .pointingSection: return "İmleç"
        case .scrollingSection: return "Kaydırma"
        case .gesturesTab: return "Jestler"
        case .macrosTab: return "Makrolar"
        case .holdModeShort: return "Basılı Tut"
        case .tapModeShort: return "Dokun"
        case .pauseShort: return "Duraklat"
        case .resumeShort: return "Sürdür"
        case .customizeTitle: return "Özelleştir"
        case .searchActionsPlaceholder: return "Eylem ara..."
        case .moreActions: return "Daha fazla eylem"
        case .done: return "Tamam"
        case .addAppProfileTitle: return "Uygulama Profili Ekle"
        case .addAppProfileSubtitle: return "Favori uygulamalarınız için özel tuş kuralları."
        case .searchAppsPlaceholder: return "Uygulama ara..."
        case .addSelected: return "Seçilenleri Ekle"
        case .starterTemplatesHeader: return "Başlangıç Şablonları"
        case .noExternalMouse: return "Harici Fare Yok"
        case .noDeviceConnected: return "Aygıt bağlı değil"
        case .setupNeeded: return "Kurulum Gerekli"
        case .captureButton: return "Tuş Yakala"
        case .appearanceSection: return "Görünüm"
        case .startupAndDiagnosticsSection: return "Başlangıç ve Tanılama"
        case .toolsAndAbout: return "Araçlar ve Hakkında"
        case .openLiveMonitor: return "Canlı Monitör"
        case .checkUpdates: return "Güncelleme Denetle"
        case .replaySetup: return "Kurulumu Tekrarla"
        case .downloadsPermissionTitle: return "İndirilenler Klasörü"
        case .downloadsPermissionSubtitle: return "Uygulama Tekerleği son dosyalar için isteğe bağlı erişim."
        case .feedbackSection: return "Hakkında ve Geri Bildirim"
        case .localOnlyBadge: return "%100 yerel"
        case .pressSideButtonHint: return "Canlı vurgulamak için herhangi bir yan tuşa basın"
        case .applyAllApps: return "Tüm uygulamalarda geçerli"
        case .applyOnlyInApp: return "Yalnızca bu uygulamada"
        case .directionNatural: return "Doğal"
        case .directionClassic: return "Klasik"
        case .themeAutoShort: return "Otomatik"
        case .themeLightShort: return "Açık"
        case .themeDarkShort: return "Koyu"
        case .btnMiddleShort: return "Orta Tık"
        case .btnBackShort: return "Geri"
        case .btnForwardShort: return "İleri"
        case .btnThumbShort: return "Başparmak Tuşu"
        case .btnTopShort: return "Üst Tuş"
        case .btnThumbWheelShort: return "Başparmak Tekerleği"
        case .runningAppsHeader: return "Çalışan"
        case .installedAppsHeader: return "Yüklü Uygulamalar"
        case .appProfileAlreadyAdded: return "Eklendi"
        case .scanningInstalledApps: return "Yüklü uygulamalar taranıyor..."
        case .noAppsFoundTitle: return "Eşleşen uygulama yok"
        case .noAppsFoundHint: return "Farklı bir ad deneyin veya özel klasördeki bir uygulamayı açıp buradan ekleyin."
        case .clearSearch: return "Aramayı Temizle"
        case .missingAppHint: return "Standart uygulamalar otomatik listelenir. Özel klasördeki bir uygulamayı eklemek için önce açın."
        case .skipForNow: return "Şimdilik Geç"
        }
    }

    private static func spanish(_ key: StudioV2StringKey) -> String {
        switch key {
        case .wsButtons: return "Botones"
        case .wsPointAndScroll: return "Puntero y Desplazamiento"
        case .wsAppWheel: return "Rueda de Apps"
        case .wsAutomations: return "Automatizaciones"
        case .wsFocusAndShield: return "Enfoque y Escudo"
        case .wsSettings: return "Ajustes"
        case .wsButtonsSubtitle: return "Haz clic en una etiqueta o pulsa un botón del ratón para personalizar."
        case .wsPointAndScrollSubtitle: return "Ajusta el puntero y el desplazamiento suave. El trackpad se mantiene nativo."
        case .wsAppWheelSubtitle: return "Abre apps favoritas, portapapeles y descargas recientes bajo el cursor."
        case .wsAutomationsSubtitle: return "Gestos direccionales y macros en un solo espacio."
        case .wsFocusAndShieldSubtitle: return "Enfoque de ventanas, excepciones por app e indicador de privacidad."
        case .wsSettingsSubtitle: return "Apariencia, ratones conectados, permisos, inicio y diagnóstico."
        case .advanced: return "Avanzado"
        case .resetDefaults: return "Restablecer"
        case .liveScrollTest: return "Prueba de desplazamiento"
        case .liveScrollTestHint: return "Desplaza aquí para sentir el suavizado al instante."
        case .pointingSection: return "Puntero"
        case .scrollingSection: return "Desplazamiento"
        case .gesturesTab: return "Gestos"
        case .macrosTab: return "Macros"
        case .holdModeShort: return "Mantener"
        case .tapModeShort: return "Pulsar"
        case .pauseShort: return "Pausar"
        case .resumeShort: return "Reanudar"
        case .customizeTitle: return "Personalizar"
        case .searchActionsPlaceholder: return "Buscar acciones..."
        case .moreActions: return "Más acciones"
        case .done: return "Listo"
        case .addAppProfileTitle: return "Añadir perfil de app"
        case .addAppProfileSubtitle: return "Reglas de botones personalizadas por aplicación."
        case .searchAppsPlaceholder: return "Buscar apps..."
        case .addSelected: return "Añadir selección"
        case .starterTemplatesHeader: return "Plantillas iniciales"
        case .noExternalMouse: return "Sin ratón externo"
        case .noDeviceConnected: return "Sin dispositivo"
        case .setupNeeded: return "Requiere ajuste"
        case .captureButton: return "Capturar botón"
        case .appearanceSection: return "Apariencia"
        case .startupAndDiagnosticsSection: return "Inicio y diagnóstico"
        case .toolsAndAbout: return "Herramientas y acerca de"
        case .openLiveMonitor: return "Monitor en vivo"
        case .checkUpdates: return "Buscar actualizaciones"
        case .replaySetup: return "Repetir configuración"
        case .downloadsPermissionTitle: return "Carpeta Descargas"
        case .downloadsPermissionSubtitle: return "Acceso opcional para descargas recientes."
        case .feedbackSection: return "Acerca de y comentarios"
        case .localOnlyBadge: return "100% local"
        case .pressSideButtonHint: return "Pulsa un botón lateral para resaltarlo en vivo"
        case .applyAllApps: return "Aplica a todas las apps"
        case .applyOnlyInApp: return "Solo en esta app"
        case .directionNatural: return "Natural"
        case .directionClassic: return "Clásico"
        case .themeAutoShort: return "Auto"
        case .themeLightShort: return "Claro"
        case .themeDarkShort: return "Oscuro"
        case .btnMiddleShort: return "Clic central"
        case .btnBackShort: return "Atrás"
        case .btnForwardShort: return "Adelante"
        case .btnThumbShort: return "Botón pulgar"
        case .btnTopShort: return "Botón superior"
        case .btnThumbWheelShort: return "Rueda pulgar"
        case .runningAppsHeader: return "En ejecución"
        case .installedAppsHeader: return "Apps instaladas"
        case .appProfileAlreadyAdded: return "Añadida"
        case .scanningInstalledApps: return "Buscando apps instaladas..."
        case .noAppsFoundTitle: return "No se encontraron apps"
        case .noAppsFoundHint: return "Prueba otro nombre o abre una app de otra carpeta para verla aquí."
        case .clearSearch: return "Borrar búsqueda"
        case .missingAppHint: return "Las apps estándar aparecen automáticamente. Abre primero una de otra carpeta para añadirla."
        case .skipForNow: return "Más tarde"
        }
    }

    private static func simplifiedChinese(_ key: StudioV2StringKey) -> String {
        switch key {
        case .wsButtons: return "按键"
        case .wsPointAndScroll: return "指针与滚动"
        case .wsAppWheel: return "应用轮盘"
        case .wsAutomations: return "自动化"
        case .wsFocusAndShield: return "聚焦与护盾"
        case .wsSettings: return "设置"
        case .wsButtonsSubtitle: return "点击任意标注或按下鼠标按键即可自定义。"
        case .wsPointAndScrollSubtitle: return "调整指针手感和顺滑滚轮，内置触控板保持原生体验。"
        case .wsAppWheelSubtitle: return "在光标处快速打开常用应用、剪贴板和最近下载。"
        case .wsAutomationsSubtitle: return "手势与多步宏集中在同一简洁空间。"
        case .wsFocusAndShieldSubtitle: return "窗口悬停聚焦、应用例外与隐私指示器设置。"
        case .wsSettingsSubtitle: return "外观、已连接鼠标、权限、启动项与诊断。"
        case .advanced: return "高级"
        case .resetDefaults: return "恢复默认"
        case .liveScrollTest: return "实时滚动测试"
        case .liveScrollTestHint: return "在此滚动即可立即感受顺滑效果。"
        case .pointingSection: return "指针"
        case .scrollingSection: return "滚动"
        case .gesturesTab: return "手势"
        case .macrosTab: return "宏"
        case .holdModeShort: return "按住"
        case .tapModeShort: return "轻点"
        case .pauseShort: return "暂停"
        case .resumeShort: return "继续"
        case .customizeTitle: return "自定义"
        case .searchActionsPlaceholder: return "搜索操作..."
        case .moreActions: return "更多操作"
        case .done: return "完成"
        case .addAppProfileTitle: return "添加应用配置"
        case .addAppProfileSubtitle: return "为常用应用设置专属按键规则。"
        case .searchAppsPlaceholder: return "搜索应用..."
        case .addSelected: return "添加所选"
        case .starterTemplatesHeader: return "起始模板"
        case .noExternalMouse: return "未连接外置鼠标"
        case .noDeviceConnected: return "未连接设备"
        case .setupNeeded: return "需要设置"
        case .captureButton: return "捕获按键"
        case .appearanceSection: return "外观"
        case .startupAndDiagnosticsSection: return "启动与诊断"
        case .toolsAndAbout: return "工具与关于"
        case .openLiveMonitor: return "实时监视器"
        case .checkUpdates: return "检查更新"
        case .replaySetup: return "重新运行向导"
        case .downloadsPermissionTitle: return "下载文件夹"
        case .downloadsPermissionSubtitle: return "用于应用轮盘显示最近下载（可选）。"
        case .feedbackSection: return "关于与反馈"
        case .localOnlyBadge: return "100% 本地"
        case .pressSideButtonHint: return "按下任意侧键即可实时高亮"
        case .applyAllApps: return "适用于所有应用"
        case .applyOnlyInApp: return "仅适用于此应用"
        case .directionNatural: return "自然"
        case .directionClassic: return "传统"
        case .themeAutoShort: return "自动"
        case .themeLightShort: return "浅色"
        case .themeDarkShort: return "深色"
        case .btnMiddleShort: return "中键"
        case .btnBackShort: return "后退"
        case .btnForwardShort: return "前进"
        case .btnThumbShort: return "拇指键"
        case .btnTopShort: return "顶部键"
        case .btnThumbWheelShort: return "拇指滚轮"
        case .runningAppsHeader: return "正在运行"
        case .installedAppsHeader: return "已安装的应用"
        case .appProfileAlreadyAdded: return "已添加"
        case .scanningInstalledApps: return "正在查找已安装的应用…"
        case .noAppsFoundTitle: return "未找到匹配的应用"
        case .noAppsFoundHint: return "请尝试其他名称，或先打开自定义文件夹中的应用后再在此处查看。"
        case .clearSearch: return "清除搜索"
        case .missingAppHint: return "常规应用会自动列出。如需添加其他文件夹中的应用，请先打开它。"
        case .skipForNow: return "暂时跳过"
        }
    }

    private static func german(_ key: StudioV2StringKey) -> String {
        switch key {
        case .wsButtons: return "Tasten"
        case .wsPointAndScroll: return "Zeiger & Scrollen"
        case .wsAppWheel: return "App-Rad"
        case .wsAutomations: return "Automationen"
        case .wsFocusAndShield: return "Fokus & Schutz"
        case .wsSettings: return "Einstellungen"
        case .wsButtonsSubtitle: return "Klicke auf eine Beschriftung oder drücke eine Maustaste zum Anpassen."
        case .wsPointAndScrollSubtitle: return "Zeigergefühl und sanftes Scrollen anpassen. Trackpad bleibt nativ."
        case .wsAppWheelSubtitle: return "Favoriten, Zwischenablage und Downloads direkt am Cursor öffnen."
        case .wsAutomationsSubtitle: return "Richtungsgesten und Makros an einem ruhigen Ort."
        case .wsFocusAndShieldSubtitle: return "Fensterfokus, App-Ausnahmen und Datenschutz-Indikator."
        case .wsSettingsSubtitle: return "Darstellung, verbundene Mäuse, Rechte, Start und Diagnose."
        case .advanced: return "Erweitert"
        case .resetDefaults: return "Zurücksetzen"
        case .liveScrollTest: return "Scroll-Test"
        case .liveScrollTestHint: return "Hier scrollen, um die Glättung sofort zu spüren."
        case .pointingSection: return "Zeiger"
        case .scrollingSection: return "Scrollen"
        case .gesturesTab: return "Gesten"
        case .macrosTab: return "Makros"
        case .holdModeShort: return "Halten"
        case .tapModeShort: return "Tippen"
        case .pauseShort: return "Pause"
        case .resumeShort: return "Fortsetzen"
        case .customizeTitle: return "Anpassen"
        case .searchActionsPlaceholder: return "Aktionen suchen..."
        case .moreActions: return "Weitere Aktionen"
        case .done: return "Fertig"
        case .addAppProfileTitle: return "App-Profil hinzufügen"
        case .addAppProfileSubtitle: return "Eigene Tastenregeln für deine Apps."
        case .searchAppsPlaceholder: return "Apps suchen..."
        case .addSelected: return "Auswahl hinzufügen"
        case .starterTemplatesHeader: return "Startvorlagen"
        case .noExternalMouse: return "Keine externe Maus"
        case .noDeviceConnected: return "Kein Gerät verbunden"
        case .setupNeeded: return "Einrichtung nötig"
        case .captureButton: return "Taste erfassen"
        case .appearanceSection: return "Darstellung"
        case .startupAndDiagnosticsSection: return "Start & Diagnose"
        case .toolsAndAbout: return "Werkzeuge & Info"
        case .openLiveMonitor: return "Live-Monitor"
        case .checkUpdates: return "Updates prüfen"
        case .replaySetup: return "Assistent starten"
        case .downloadsPermissionTitle: return "Downloads-Ordner"
        case .downloadsPermissionSubtitle: return "Optional für aktuelle Downloads im App-Rad."
        case .feedbackSection: return "Info & Feedback"
        case .localOnlyBadge: return "100% lokal"
        case .pressSideButtonHint: return "Seitentaste drücken zum Live-Hervorheben"
        case .applyAllApps: return "Gilt für alle Apps"
        case .applyOnlyInApp: return "Nur in dieser App"
        case .directionNatural: return "Natürlich"
        case .directionClassic: return "Klassisch"
        case .themeAutoShort: return "Auto"
        case .themeLightShort: return "Hell"
        case .themeDarkShort: return "Dunkel"
        case .btnMiddleShort: return "Mittelklick"
        case .btnBackShort: return "Zurück"
        case .btnForwardShort: return "Vorwärts"
        case .btnThumbShort: return "Daumentaste"
        case .btnTopShort: return "Obere Taste"
        case .btnThumbWheelShort: return "Daumenrad"
        case .runningAppsHeader: return "Aktiv"
        case .installedAppsHeader: return "Installierte Apps"
        case .appProfileAlreadyAdded: return "Hinzugefügt"
        case .scanningInstalledApps: return "Installierte Apps werden gesucht..."
        case .noAppsFoundTitle: return "Keine passenden Apps"
        case .noAppsFoundHint: return "Versuche einen anderen Namen oder öffne eine App aus einem eigenen Ordner, damit sie erscheint."
        case .clearSearch: return "Suche löschen"
        case .missingAppHint: return "Standard-Apps erscheinen automatisch. Öffne Apps aus eigenen Ordnern zuerst, um sie hinzuzufügen."
        case .skipForNow: return "Später"
        }
    }

    private static func french(_ key: StudioV2StringKey) -> String {
        switch key {
        case .wsButtons: return "Boutons"
        case .wsPointAndScroll: return "Pointeur & Défilement"
        case .wsAppWheel: return "Roue d’Apps"
        case .wsAutomations: return "Automatisations"
        case .wsFocusAndShield: return "Focus & Bouclier"
        case .wsSettings: return "Réglages"
        case .wsButtonsSubtitle: return "Cliquez sur une étiquette ou appuyez sur un bouton pour personnaliser."
        case .wsPointAndScrollSubtitle: return "Réglez le pointeur et le défilement fluide. Le trackpad reste natif."
        case .wsAppWheelSubtitle: return "Ouvrez vos apps, presse-papiers et téléchargements sous le curseur."
        case .wsAutomationsSubtitle: return "Gestes directionnels et macros dans un espace épuré."
        case .wsFocusAndShieldSubtitle: return "Focus de fenêtre, exceptions par app et indicateur de confidentialité."
        case .wsSettingsSubtitle: return "Apparence, souris connectées, autorisations, démarrage et diagnostic."
        case .advanced: return "Avancé"
        case .resetDefaults: return "Réinitialiser"
        case .liveScrollTest: return "Test de défilement"
        case .liveScrollTestHint: return "Faites défiler ici pour tester la fluidité."
        case .pointingSection: return "Pointeur"
        case .scrollingSection: return "Défilement"
        case .gesturesTab: return "Gestes"
        case .macrosTab: return "Macros"
        case .holdModeShort: return "Maintenir"
        case .tapModeShort: return "Appuyer"
        case .pauseShort: return "Pause"
        case .resumeShort: return "Reprendre"
        case .customizeTitle: return "Personnaliser"
        case .searchActionsPlaceholder: return "Rechercher..."
        case .moreActions: return "Plus d’actions"
        case .done: return "Terminé"
        case .addAppProfileTitle: return "Ajouter un profil"
        case .addAppProfileSubtitle: return "Règles de boutons dédiées à vos apps."
        case .searchAppsPlaceholder: return "Chercher une app..."
        case .addSelected: return "Ajouter la sélection"
        case .starterTemplatesHeader: return "Modèles de départ"
        case .noExternalMouse: return "Aucune souris externe"
        case .noDeviceConnected: return "Aucun appareil"
        case .setupNeeded: return "Config. requise"
        case .captureButton: return "Capturer un bouton"
        case .appearanceSection: return "Apparence"
        case .startupAndDiagnosticsSection: return "Démarrage & Diagnostic"
        case .toolsAndAbout: return "Outils & À propos"
        case .openLiveMonitor: return "Moniteur en direct"
        case .checkUpdates: return "Vérifier les mises à jour"
        case .replaySetup: return "Relancer l’assistant"
        case .downloadsPermissionTitle: return "Dossier Téléchargements"
        case .downloadsPermissionSubtitle: return "Accès optionnel pour la roue d’apps."
        case .feedbackSection: return "À propos & Retour"
        case .localOnlyBadge: return "100% local"
        case .pressSideButtonHint: return "Appuyez sur un bouton latéral pour l’illuminer"
        case .applyAllApps: return "S’applique à toutes les apps"
        case .applyOnlyInApp: return "Dans cette app uniquement"
        case .directionNatural: return "Naturel"
        case .directionClassic: return "Classique"
        case .themeAutoShort: return "Auto"
        case .themeLightShort: return "Clair"
        case .themeDarkShort: return "Sombre"
        case .btnMiddleShort: return "Clic central"
        case .btnBackShort: return "Précédent"
        case .btnForwardShort: return "Suivant"
        case .btnThumbShort: return "Bouton pouce"
        case .btnTopShort: return "Bouton haut"
        case .btnThumbWheelShort: return "Molette pouce"
        case .runningAppsHeader: return "En cours"
        case .installedAppsHeader: return "Apps installées"
        case .appProfileAlreadyAdded: return "Ajoutée"
        case .scanningInstalledApps: return "Recherche des apps installées..."
        case .noAppsFoundTitle: return "Aucune app trouvée"
        case .noAppsFoundHint: return "Essayez un autre nom ou ouvrez une app d’un autre dossier pour la voir ici."
        case .clearSearch: return "Effacer la recherche"
        case .missingAppHint: return "Les apps standard s’affichent automatiquement. Ouvrez d’abord une app d’un autre dossier pour l’ajouter."
        case .skipForNow: return "Passer"
        }
    }

    private static func italian(_ key: StudioV2StringKey) -> String {
        switch key {
        case .wsButtons: return "Pulsanti"
        case .wsPointAndScroll: return "Puntatore e Scorrimento"
        case .wsAppWheel: return "Ruota App"
        case .wsAutomations: return "Automazioni"
        case .wsFocusAndShield: return "Focus e Scudo"
        case .wsSettings: return "Impostazioni"
        case .wsButtonsSubtitle: return "Fai clic su un’etichetta o premi un tasto del mouse per personalizzare."
        case .wsPointAndScrollSubtitle: return "Regola puntatore e scorrimento fluido. Il trackpad resta nativo."
        case .wsAppWheelSubtitle: return "Apri app preferite, appunti e download recenti al cursore."
        case .wsAutomationsSubtitle: return "Gesti direzionali e macro in un unico spazio ordinato."
        case .wsFocusAndShieldSubtitle: return "Focus delle finestre, eccezioni e indicatore privacy."
        case .wsSettingsSubtitle: return "Aspetto, mouse collegati, permessi, avvio e diagnostica."
        case .advanced: return "Avanzate"
        case .resetDefaults: return "Ripristina"
        case .liveScrollTest: return "Test scorrimento"
        case .liveScrollTestHint: return "Scorri qui per provare subito la fluidità."
        case .pointingSection: return "Puntatore"
        case .scrollingSection: return "Scorrimento"
        case .gesturesTab: return "Gesti"
        case .macrosTab: return "Macro"
        case .holdModeShort: return "Tieni"
        case .tapModeShort: return "Tocca"
        case .pauseShort: return "Pausa"
        case .resumeShort: return "Riprendi"
        case .customizeTitle: return "Personalizza"
        case .searchActionsPlaceholder: return "Cerca azioni..."
        case .moreActions: return "Altre azioni"
        case .done: return "Fine"
        case .addAppProfileTitle: return "Aggiungi profilo app"
        case .addAppProfileSubtitle: return "Regole pulsanti personalizzate per app."
        case .searchAppsPlaceholder: return "Cerca app..."
        case .addSelected: return "Aggiungi selezionate"
        case .starterTemplatesHeader: return "Modelli rapidi"
        case .noExternalMouse: return "Nessun mouse esterno"
        case .noDeviceConnected: return "Nessun dispositivo"
        case .setupNeeded: return "Configura"
        case .captureButton: return "Cattura pulsante"
        case .appearanceSection: return "Aspetto"
        case .startupAndDiagnosticsSection: return "Avvio e diagnostica"
        case .toolsAndAbout: return "Strumenti e info"
        case .openLiveMonitor: return "Monitor live"
        case .checkUpdates: return "Controlla aggiornamenti"
        case .replaySetup: return "Ripeti configurazione"
        case .downloadsPermissionTitle: return "Cartella Download"
        case .downloadsPermissionSubtitle: return "Accesso opzionale per i file recenti."
        case .feedbackSection: return "Info e feedback"
        case .localOnlyBadge: return "100% locale"
        case .pressSideButtonHint: return "Premi un tasto laterale per evidenziarlo"
        case .applyAllApps: return "Si applica a tutte le app"
        case .applyOnlyInApp: return "Solo in questa app"
        case .directionNatural: return "Naturale"
        case .directionClassic: return "Classico"
        case .themeAutoShort: return "Auto"
        case .themeLightShort: return "Chiaro"
        case .themeDarkShort: return "Scuro"
        case .btnMiddleShort: return "Clic centrale"
        case .btnBackShort: return "Indietro"
        case .btnForwardShort: return "Avanti"
        case .btnThumbShort: return "Tasto pollice"
        case .btnTopShort: return "Tasto superiore"
        case .btnThumbWheelShort: return "Rotella pollice"
        case .runningAppsHeader: return "In esecuzione"
        case .installedAppsHeader: return "App installate"
        case .appProfileAlreadyAdded: return "Aggiunta"
        case .scanningInstalledApps: return "Ricerca app installate..."
        case .noAppsFoundTitle: return "Nessuna app trovata"
        case .noAppsFoundHint: return "Prova un altro nome oppure apri un’app in un’altra cartella per vederla qui."
        case .clearSearch: return "Cancella ricerca"
        case .missingAppHint: return "Le app standard appaiono automaticamente. Apri prima un’app in un’altra cartella per aggiungerla."
        case .skipForNow: return "Salta per ora"
        }
    }

    private static func russian(_ key: StudioV2StringKey) -> String {
        switch key {
        case .wsButtons: return "Кнопки"
        case .wsPointAndScroll: return "Курсор и прокрутка"
        case .wsAppWheel: return "Колесо приложений"
        case .wsAutomations: return "Автоматизация"
        case .wsFocusAndShield: return "Фокус и защита"
        case .wsSettings: return "Настройки"
        case .wsButtonsSubtitle: return "Нажмите на подпись или кнопку мыши, чтобы настроить действие."
        case .wsPointAndScrollSubtitle: return "Настройте скорость курсора и плавную прокрутку. Трекпад остаётся стандартным."
        case .wsAppWheelSubtitle: return "Открывайте приложения, буфер обмена и загрузки прямо под курсором."
        case .wsAutomationsSubtitle: return "Жесты и макросы в одном спокойном разделе."
        case .wsFocusAndShieldSubtitle: return "Фокус окон, исключения и индикатор приватности."
        case .wsSettingsSubtitle: return "Оформление, мыши, разрешения, автозапуск и диагностика."
        case .advanced: return "Дополнительно"
        case .resetDefaults: return "Сбросить"
        case .liveScrollTest: return "Тест прокрутки"
        case .liveScrollTestHint: return "Прокрутите здесь, чтобы оценить плавность."
        case .pointingSection: return "Курсор"
        case .scrollingSection: return "Прокрутка"
        case .gesturesTab: return "Жесты"
        case .macrosTab: return "Макросы"
        case .holdModeShort: return "Удержание"
        case .tapModeShort: return "Нажатие"
        case .pauseShort: return "Пауза"
        case .resumeShort: return "Продолжить"
        case .customizeTitle: return "Настроить"
        case .searchActionsPlaceholder: return "Поиск действий..."
        case .moreActions: return "Ещё действия"
        case .done: return "Готово"
        case .addAppProfileTitle: return "Добавить профиль"
        case .addAppProfileSubtitle: return "Индивидуальные правила кнопок для приложений."
        case .searchAppsPlaceholder: return "Поиск приложений..."
        case .addSelected: return "Добавить выбранные"
        case .starterTemplatesHeader: return "Шаблоны"
        case .noExternalMouse: return "Внешняя мышь не найдена"
        case .noDeviceConnected: return "Нет устройства"
        case .setupNeeded: return "Нужна настройка"
        case .captureButton: return "Захват кнопки"
        case .appearanceSection: return "Оформление"
        case .startupAndDiagnosticsSection: return "Запуск и диагностика"
        case .toolsAndAbout: return "Инструменты и о программе"
        case .openLiveMonitor: return "Монитор событий"
        case .checkUpdates: return "Проверить обновления"
        case .replaySetup: return "Повторить настройку"
        case .downloadsPermissionTitle: return "Папка «Загрузки»"
        case .downloadsPermissionSubtitle: return "Необязательный доступ для недавних файлов."
        case .feedbackSection: return "О программе и отзыв"
        case .localOnlyBadge: return "100% локально"
        case .pressSideButtonHint: return "Нажмите боковую кнопку для подсветки"
        case .applyAllApps: return "Для всех приложений"
        case .applyOnlyInApp: return "Только для этого приложения"
        case .directionNatural: return "Естеств."
        case .directionClassic: return "Классич."
        case .themeAutoShort: return "Авто"
        case .themeLightShort: return "Светлая"
        case .themeDarkShort: return "Тёмная"
        case .btnMiddleShort: return "Средняя кнопка"
        case .btnBackShort: return "Назад"
        case .btnForwardShort: return "Вперёд"
        case .btnThumbShort: return "Боковая кнопка"
        case .btnTopShort: return "Верхняя кнопка"
        case .btnThumbWheelShort: return "Колесо для пальца"
        case .runningAppsHeader: return "Запущенные"
        case .installedAppsHeader: return "Установленные приложения"
        case .appProfileAlreadyAdded: return "Добавлено"
        case .scanningInstalledApps: return "Поиск установленных приложений..."
        case .noAppsFoundTitle: return "Приложения не найдены"
        case .noAppsFoundHint: return "Попробуйте другое название или откройте приложение из другой папки, чтобы увидеть его здесь."
        case .clearSearch: return "Очистить поиск"
        case .missingAppHint: return "Обычные приложения видны автоматически. Приложение из другой папки сначала откройте."
        case .skipForNow: return "Пропустить"
        }
    }
}
