import Foundation

/// Phase 3 App Wheel 2.0 localization keys (`US-7.1`, `US-7.2`, `US-7.3`, `US-7.4`).
/// Kept self-contained in `Strings+Wheel2.swift` for parallel-lane merge safety.
public enum Wheel2StringKey: String, CaseIterable, Sendable {
    // Section Header & Enable Toggle
    case wheel2Title
    case wheel2Subtitle
    case wheel2EnableToggle

    // Slice Types (US-7.1 & US-7.2)
    case sliceTypeBuiltInAction
    case sliceTypeMacro
    case sliceTypeAppleShortcut
    case sliceTypeWebLink
    case sliceTypeGroupSubWheel
    case sliceTypeAppOrFile

    // Nesting & Navigation (US-7.2)
    case maxTwoLevelsDeep
    case maxTwoLevelsDeepNotice
    case backToParentWheel
    case emptyGroupHint

    // Per-App Wheel Palettes (US-7.3)
    case perAppWheelPalettes
    case perAppWheelPalettesDesc
    case globalWheelTitle
    case appPaletteBadge
    case addAppPaletteButton
    case maxSlicesHint

    // Web Link Validation (US-7.1)
    case invalidWebLinkNotice

    // Downloads Inline Permission CTA (US-7.4)
    case grantPermissionButton
    case downloadsPermissionRequiredTitle
    case downloadsPermissionDeniedMessage
    case downloadsPermissionInactiveMessage
    case downloadsDirectoryMissingTitle
    case downloadsDirectoryMissingMessage
    case downloadsActiveTitle
    case downloadsActiveMessage

    // Reset & Accessibility
    case resetToDefaultsTitle
    case resetToDefaultsAccessibilityHint
}

/// 8-language (`en`, `tr`, `es`, `zh-Hans`, `de`, `fr`, `it`, `ru`) jargon-free copy
/// for App Wheel 2.0 slices, nested sub-wheels, per-app palettes, and Downloads access CTA.
public enum Wheel2Strings: Sendable {
    public static func text(
        _ key: Wheel2StringKey,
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

    private static func english(_ key: Wheel2StringKey) -> String {
        switch key {
        case .wheel2Title:
            return "App Wheel 2.0"
        case .wheel2Subtitle:
            return "Add actions, macros, Apple Shortcuts, web links, and grouped sub-wheels tailored to each app."
        case .wheel2EnableToggle:
            return "Enable Enhanced App Wheel"
        case .sliceTypeBuiltInAction:
            return "Built-in Action"
        case .sliceTypeMacro:
            return "Macro"
        case .sliceTypeAppleShortcut:
            return "Apple Shortcut"
        case .sliceTypeWebLink:
            return "Web Link"
        case .sliceTypeGroupSubWheel:
            return "Group Sub-Wheel"
        case .sliceTypeAppOrFile:
            return "App or File"
        case .maxTwoLevelsDeep:
            return "Max 2 levels deep"
        case .maxTwoLevelsDeepNotice:
            return "Groups can hold actions and shortcuts, but cannot contain another sub-wheel."
        case .backToParentWheel:
            return "Back to Parent Wheel"
        case .emptyGroupHint:
            return "Add actions, shortcuts, or links to this group."
        case .perAppWheelPalettes:
            return "Per-App Wheel Palettes"
        case .perAppWheelPalettesDesc:
            return "Automatically switch wheel slices to match the active app, or fall back to your Global Wheel."
        case .globalWheelTitle:
            return "Global Wheel"
        case .appPaletteBadge:
            return "App Palette"
        case .addAppPaletteButton:
            return "Add App Palette"
        case .maxSlicesHint:
            return "Up to 16 slices per wheel."
        case .invalidWebLinkNotice:
            return "Enter a valid web address starting with https:// or http://."
        case .grantPermissionButton:
            return "Grant Permission"
        case .downloadsPermissionRequiredTitle:
            return "Downloads folder permission required"
        case .downloadsPermissionDeniedMessage:
            return "Allow SideClick to view your Downloads folder in System Settings > Privacy & Security > Files and Folders."
        case .downloadsPermissionInactiveMessage:
            return "Grant access to your Downloads folder to show recently saved files directly inside the wheel."
        case .downloadsDirectoryMissingTitle:
            return "Downloads folder not found"
        case .downloadsDirectoryMissingMessage:
            return "Your Downloads folder could not be reached. Check folder access in System Settings and try again."
        case .downloadsActiveTitle:
            return "Downloads folder ready"
        case .downloadsActiveMessage:
            return "Recent items from your Downloads folder will appear here automatically."
        case .resetToDefaultsTitle:
            return "Reset to Defaults"
        case .resetToDefaultsAccessibilityHint:
            return "Restores default App Wheel settings and turns off custom palettes"
        }
    }

    private static func turkish(_ key: Wheel2StringKey) -> String {
        switch key {
        case .wheel2Title:
            return "Uygulama Tekerleği 2.0"
        case .wheel2Subtitle:
            return "Her uygulamaya özel aksiyonlar, makrolar, Apple Kestirmeleri, web bağlantıları ve alt tekerlek grupları ekleyin."
        case .wheel2EnableToggle:
            return "Gelişmiş Uygulama Tekerleğini Etkinleştir"
        case .sliceTypeBuiltInAction:
            return "Yerleşik Aksiyon"
        case .sliceTypeMacro:
            return "Makro"
        case .sliceTypeAppleShortcut:
            return "Apple Kestirmesi"
        case .sliceTypeWebLink:
            return "Web Bağlantısı"
        case .sliceTypeGroupSubWheel:
            return "Grup Alt Tekerleği"
        case .sliceTypeAppOrFile:
            return "Uygulama veya Dosya"
        case .maxTwoLevelsDeep:
            return "En fazla 2 seviye derinlik"
        case .maxTwoLevelsDeepNotice:
            return "Gruplar aksiyon ve kestirme içerebilir ancak içine başka bir alt tekerlek eklenemez."
        case .backToParentWheel:
            return "Üst Tekerleğe Dön"
        case .emptyGroupHint:
            return "Bu gruba aksiyon, kestirme veya web bağlantısı ekleyin."
        case .perAppWheelPalettes:
            return "Uygulama Bazlı Tekerlek Paletleri"
        case .perAppWheelPalettesDesc:
            return "Öndeki uygulamaya göre tekerlek dilimlerini otomatik değiştirin; özel palet yoksa Genel Tekerlek kullanılır."
        case .globalWheelTitle:
            return "Genel Tekerlek"
        case .appPaletteBadge:
            return "Uygulama Paleti"
        case .addAppPaletteButton:
            return "Uygulama Paleti Ekle"
        case .maxSlicesHint:
            return "Tekerlek başına en fazla 16 dilim eklenebilir."
        case .invalidWebLinkNotice:
            return "https:// veya http:// ile başlayan geçerli bir web adresi girin."
        case .grantPermissionButton:
            return "İzin Ver"
        case .downloadsPermissionRequiredTitle:
            return "İndirilenler klasörü izni gerekli"
        case .downloadsPermissionDeniedMessage:
            return "Son indirilenleri görmek için Sistem Ayarları > Gizlilik ve Güvenlik > Dosyalar ve Klasörler bölümünden İndirilenler erişimine izin verin."
        case .downloadsPermissionInactiveMessage:
            return "Son indirilen dosyalarınızı doğrudan tekerlekte göstermek için İndirilenler klasörü erişimi verin."
        case .downloadsDirectoryMissingTitle:
            return "İndirilenler klasörü bulunamadı"
        case .downloadsDirectoryMissingMessage:
            return "İndirilenler klasörüne ulaşılamadı. Sistem Ayarları üzerinden klasör erişimini kontrol edip yeniden deneyin."
        case .downloadsActiveTitle:
            return "İndirilenler klasörü hazır"
        case .downloadsActiveMessage:
            return "İndirilenler klasöründeki son öğeler burada otomatik olarak görünür."
        case .resetToDefaultsTitle:
            return "Varsayılanlara Sıfırla"
        case .resetToDefaultsAccessibilityHint:
            return "Varsayılan Uygulama Tekerleği ayarlarını geri yükler ve özel paletleri kapatır"
        }
    }

    private static func spanish(_ key: Wheel2StringKey) -> String {
        switch key {
        case .wheel2Title:
            return "Rueda de Apps 2.0"
        case .wheel2Subtitle:
            return "Añade acciones, macros, Atajos de Apple, enlaces web y subruedas agrupadas para cada aplicación."
        case .wheel2EnableToggle:
            return "Activar Rueda de Apps mejorada"
        case .sliceTypeBuiltInAction:
            return "Acción integrada"
        case .sliceTypeMacro:
            return "Macro"
        case .sliceTypeAppleShortcut:
            return "Atajo de Apple"
        case .sliceTypeWebLink:
            return "Enlace web"
        case .sliceTypeGroupSubWheel:
            return "Subrueda de grupo"
        case .sliceTypeAppOrFile:
            return "Aplicación o archivo"
        case .maxTwoLevelsDeep:
            return "Máximo 2 niveles de profundidad"
        case .maxTwoLevelsDeepNotice:
            return "Los grupos pueden incluir acciones y atajos, pero no pueden contener otra subrueda."
        case .backToParentWheel:
            return "Volver a la rueda principal"
        case .emptyGroupHint:
            return "Añade acciones, atajos o enlaces web a este grupo."
        case .perAppWheelPalettes:
            return "Paletas de rueda por aplicación"
        case .perAppWheelPalettesDesc:
            return "Cambia automáticamente los sectores según la aplicación activa o usa tu Rueda global."
        case .globalWheelTitle:
            return "Rueda global"
        case .appPaletteBadge:
            return "Paleta de app"
        case .addAppPaletteButton:
            return "Añadir paleta de app"
        case .maxSlicesHint:
            return "Hasta 16 sectores por rueda."
        case .invalidWebLinkNotice:
            return "Introduce una dirección web válida que empiece por https:// o http://."
        case .grantPermissionButton:
            return "Conceder permiso"
        case .downloadsPermissionRequiredTitle:
            return "Se requiere permiso para la carpeta Descargas"
        case .downloadsPermissionDeniedMessage:
            return "Permite que SideClick vea tu carpeta Descargas en Ajustes del Sistema > Privacidad y seguridad > Archivos y carpetas."
        case .downloadsPermissionInactiveMessage:
            return "Concede acceso a tu carpeta Descargas para mostrar los archivos recientes directamente en la rueda."
        case .downloadsDirectoryMissingTitle:
            return "Carpeta Descargas no encontrada"
        case .downloadsDirectoryMissingMessage:
            return "No se pudo acceder a tu carpeta Descargas. Revisa los permisos en Ajustes del Sistema e inténtalo de nuevo."
        case .downloadsActiveTitle:
            return "Carpeta Descargas lista"
        case .downloadsActiveMessage:
            return "Los archivos recientes de tu carpeta Descargas aparecerán aquí automáticamente."
        case .resetToDefaultsTitle:
            return "Restablecer valores predeterminados"
        case .resetToDefaultsAccessibilityHint:
            return "Restaura la configuración predeterminada de la Rueda de Apps y desactiva las paletas personalizadas"
        }
    }

    private static func simplifiedChinese(_ key: Wheel2StringKey) -> String {
        switch key {
        case .wheel2Title:
            return "应用转盘 2.0"
        case .wheel2Subtitle:
            return "为不同应用添加内置操作、宏、Apple 快捷指令、网页链接以及分组子转盘。"
        case .wheel2EnableToggle:
            return "启用增强版应用转盘"
        case .sliceTypeBuiltInAction:
            return "内置操作"
        case .sliceTypeMacro:
            return "宏"
        case .sliceTypeAppleShortcut:
            return "Apple 快捷指令"
        case .sliceTypeWebLink:
            return "网页链接"
        case .sliceTypeGroupSubWheel:
            return "分组子转盘"
        case .sliceTypeAppOrFile:
            return "应用或文件"
        case .maxTwoLevelsDeep:
            return "最多 2 层深度"
        case .maxTwoLevelsDeepNotice:
            return "分组内可添加操作与快捷指令，但不支持再嵌套下一级子转盘。"
        case .backToParentWheel:
            return "返回上一级转盘"
        case .emptyGroupHint:
            return "为此分组添加操作、快捷指令或网页链接。"
        case .perAppWheelPalettes:
            return "按应用切换转盘方案"
        case .perAppWheelPalettesDesc:
            return "根据当前前台应用自动切换转盘项目；未单独配置时使用全局转盘。"
        case .globalWheelTitle:
            return "全局转盘"
        case .appPaletteBadge:
            return "应用专属"
        case .addAppPaletteButton:
            return "添加应用方案"
        case .maxSlicesHint:
            return "每个转盘最多包含 16 个项目。"
        case .invalidWebLinkNotice:
            return "请输入以 https:// 或 http:// 开头的有效网址。"
        case .grantPermissionButton:
            return "授予权限"
        case .downloadsPermissionRequiredTitle:
            return "需要“下载”文件夹访问权限"
        case .downloadsPermissionDeniedMessage:
            return "请在“系统设置”>“隐私与安全性”>“文件和文件夹”中允许 SideClick 访问“下载”文件夹。"
        case .downloadsPermissionInactiveMessage:
            return "授予“下载”文件夹访问权限后，即可在转盘中直接查看最近保存的文件。"
        case .downloadsDirectoryMissingTitle:
            return "未找到“下载”文件夹"
        case .downloadsDirectoryMissingMessage:
            return "无法访问您的“下载”文件夹。请在“系统设置”中检查文件夹权限后重试。"
        case .downloadsActiveTitle:
            return "“下载”文件夹已就绪"
        case .downloadsActiveMessage:
            return "“下载”文件夹中的最新项目会自动显示在这里。"
        case .resetToDefaultsTitle:
            return "恢复默认设置"
        case .resetToDefaultsAccessibilityHint:
            return "还原应用转盘默认设置并关闭自定义方案"
        }
    }

    private static func german(_ key: Wheel2StringKey) -> String {
        switch key {
        case .wheel2Title:
            return "App-Rad 2.0"
        case .wheel2Subtitle:
            return "Füge Aktionen, Makros, Apple-Kurzbefehle, Weblinks und Gruppen-Unterräder passend zu jeder App hinzu."
        case .wheel2EnableToggle:
            return "Erweitertes App-Rad aktivieren"
        case .sliceTypeBuiltInAction:
            return "Integrierte Aktion"
        case .sliceTypeMacro:
            return "Makro"
        case .sliceTypeAppleShortcut:
            return "Apple-Kurzbefehl"
        case .sliceTypeWebLink:
            return "Weblink"
        case .sliceTypeGroupSubWheel:
            return "Gruppen-Unterrad"
        case .sliceTypeAppOrFile:
            return "App oder Datei"
        case .maxTwoLevelsDeep:
            return "Maximal 2 Ebenen tief"
        case .maxTwoLevelsDeepNotice:
            return "Gruppen können Aktionen und Kurzbefehle enthalten, jedoch kein weiteres Unterrad."
        case .backToParentWheel:
            return "Zurück zum Hauptrad"
        case .emptyGroupHint:
            return "Füge dieser Gruppe Aktionen, Kurzbefehle oder Weblinks hinzu."
        case .perAppWheelPalettes:
            return "App-spezifische Rad-Paletten"
        case .perAppWheelPalettesDesc:
            return "Wechsle die Rad-Felder automatisch passend zur aktiven App oder nutze dein Globales Rad."
        case .globalWheelTitle:
            return "Globales Rad"
        case .appPaletteBadge:
            return "App-Palette"
        case .addAppPaletteButton:
            return "App-Palette hinzufügen"
        case .maxSlicesHint:
            return "Bis zu 16 Felder pro Rad."
        case .invalidWebLinkNotice:
            return "Gib eine gültige Webadresse ein, die mit https:// oder http:// beginnt."
        case .grantPermissionButton:
            return "Zugriff erlauben"
        case .downloadsPermissionRequiredTitle:
            return "Zugriff auf den Ordner „Downloads“ erforderlich"
        case .downloadsPermissionDeniedMessage:
            return "Erlaube SideClick den Zugriff auf „Downloads“ unter Systemeinstellungen > Datenschutz & Sicherheit > Dateien & Ordner."
        case .downloadsPermissionInactiveMessage:
            return "Erlaube den Zugriff auf deinen Ordner „Downloads“, um zuletzt gespeicherte Dateien direkt im Rad anzuzeigen."
        case .downloadsDirectoryMissingTitle:
            return "Ordner „Downloads“ nicht gefunden"
        case .downloadsDirectoryMissingMessage:
            return "Dein Ordner „Downloads“ konnte nicht erreicht werden. Prüfe den Ordnerzugriff in den Systemeinstellungen."
        case .downloadsActiveTitle:
            return "Ordner „Downloads“ bereit"
        case .downloadsActiveMessage:
            return "Aktuelle Dateien aus deinem Ordner „Downloads“ erscheinen hier automatisch."
        case .resetToDefaultsTitle:
            return "Auf Standard zurücksetzen"
        case .resetToDefaultsAccessibilityHint:
            return "Stellt die Standard-Einstellungen des App-Rads wieder her und schaltet eigene Paletten aus"
        }
    }

    private static func french(_ key: Wheel2StringKey) -> String {
        switch key {
        case .wheel2Title:
            return "Roue d’apps 2.0"
        case .wheel2Subtitle:
            return "Ajoutez des actions, des macros, des raccourcis Apple, des liens web et des sous-roues dédiées à chaque app."
        case .wheel2EnableToggle:
            return "Activer la roue d’apps avancée"
        case .sliceTypeBuiltInAction:
            return "Action intégrée"
        case .sliceTypeMacro:
            return "Macro"
        case .sliceTypeAppleShortcut:
            return "Raccourci Apple"
        case .sliceTypeWebLink:
            return "Lien web"
        case .sliceTypeGroupSubWheel:
            return "Sous-roue de groupe"
        case .sliceTypeAppOrFile:
            return "Application ou fichier"
        case .maxTwoLevelsDeep:
            return "2 niveaux maximum"
        case .maxTwoLevelsDeepNotice:
            return "Un groupe peut contenir des actions et des raccourcis, mais pas une autre sous-roue."
        case .backToParentWheel:
            return "Retour à la roue principale"
        case .emptyGroupHint:
            return "Ajoutez des actions, des raccourcis ou des liens web à ce groupe."
        case .perAppWheelPalettes:
            return "Palettes de roue par application"
        case .perAppWheelPalettesDesc:
            return "Adapte automatiquement la roue à l’application active, ou revient à votre roue globale."
        case .globalWheelTitle:
            return "Roue globale"
        case .appPaletteBadge:
            return "Palette d’app"
        case .addAppPaletteButton:
            return "Ajouter une palette d’app"
        case .maxSlicesHint:
            return "Jusqu’à 16 éléments par roue."
        case .invalidWebLinkNotice:
            return "Saisissez une adresse web valide commençant par https:// ou http://."
        case .grantPermissionButton:
            return "Autoriser l’accès"
        case .downloadsPermissionRequiredTitle:
            return "Autorisation requise pour le dossier Téléchargements"
        case .downloadsPermissionDeniedMessage:
            return "Autorisez SideClick à consulter votre dossier Téléchargements dans Réglages Système > Confidentialité et sécurité > Fichiers et dossiers."
        case .downloadsPermissionInactiveMessage:
            return "Autorisez l’accès au dossier Téléchargements pour afficher vos fichiers récents directement dans la roue."
        case .downloadsDirectoryMissingTitle:
            return "Dossier Téléchargements introuvable"
        case .downloadsDirectoryMissingMessage:
            return "Impossible d’accéder à votre dossier Téléchargements. Vérifiez les autorisations dans Réglages Système puis réessayez."
        case .downloadsActiveTitle:
            return "Dossier Téléchargements prêt"
        case .downloadsActiveMessage:
            return "Les éléments récents de votre dossier Téléchargements s’afficheront ici automatiquement."
        case .resetToDefaultsTitle:
            return "Réinitialiser par défaut"
        case .resetToDefaultsAccessibilityHint:
            return "Restaure les réglages par défaut de la roue d’apps et désactive les palettes personnalisées"
        }
    }

    private static func italian(_ key: Wheel2StringKey) -> String {
        switch key {
        case .wheel2Title:
            return "App Wheel 2.0"
        case .wheel2Subtitle:
            return "Aggiungi azioni, macro, comandi rapidi Apple, collegamenti web e sottoruote di gruppo per ogni app."
        case .wheel2EnableToggle:
            return "Attiva App Wheel avanzata"
        case .sliceTypeBuiltInAction:
            return "Azione integrata"
        case .sliceTypeMacro:
            return "Macro"
        case .sliceTypeAppleShortcut:
            return "Comando rapido Apple"
        case .sliceTypeWebLink:
            return "Collegamento web"
        case .sliceTypeGroupSubWheel:
            return "Sottoruota di gruppo"
        case .sliceTypeAppOrFile:
            return "App o file"
        case .maxTwoLevelsDeep:
            return "Massimo 2 livelli di profondità"
        case .maxTwoLevelsDeepNotice:
            return "I gruppi possono contenere azioni e comandi rapidi, ma non un’altra sottoruota."
        case .backToParentWheel:
            return "Torna alla ruota principale"
        case .emptyGroupHint:
            return "Aggiungi azioni, comandi rapidi o collegamenti web a questo gruppo."
        case .perAppWheelPalettes:
            return "Palette ruota per app"
        case .perAppWheelPalettesDesc:
            return "Cambia automaticamente gli spicchi in base all’app attiva oppure usa la tua Ruota globale."
        case .globalWheelTitle:
            return "Ruota globale"
        case .appPaletteBadge:
            return "Palette app"
        case .addAppPaletteButton:
            return "Aggiungi palette app"
        case .maxSlicesHint:
            return "Fino a 16 spicchi per ruota."
        case .invalidWebLinkNotice:
            return "Inserisci un indirizzo web valido che inizi con https:// o http://."
        case .grantPermissionButton:
            return "Concedi autorizzazione"
        case .downloadsPermissionRequiredTitle:
            return "Autorizzazione richiesta per la cartella Download"
        case .downloadsPermissionDeniedMessage:
            return "Consenti a SideClick di leggere la cartella Download in Impostazioni di Sistema > Privacy e sicurezza > File e cartelle."
        case .downloadsPermissionInactiveMessage:
            return "Concedi l’accesso alla cartella Download per mostrare i file salvati di recente direttamente nella ruota."
        case .downloadsDirectoryMissingTitle:
            return "Cartella Download non trovata"
        case .downloadsDirectoryMissingMessage:
            return "Impossibile raggiungere la cartella Download. Verifica l’accesso in Impostazioni di Sistema e riprova."
        case .downloadsActiveTitle:
            return "Cartella Download pronta"
        case .downloadsActiveMessage:
            return "Gli elementi recenti della cartella Download appariranno qui automaticamente."
        case .resetToDefaultsTitle:
            return "Ripristina predefiniti"
        case .resetToDefaultsAccessibilityHint:
            return "Ripristina le impostazioni predefinite di App Wheel e disattiva le palette personalizzate"
        }
    }

    private static func russian(_ key: Wheel2StringKey) -> String {
        switch key {
        case .wheel2Title:
            return "Колесо приложений 2.0"
        case .wheel2Subtitle:
            return "Добавляйте действия, макросы, Быстрые команды Apple, веб-ссылки и вложенные группы для каждого приложения."
        case .wheel2EnableToggle:
            return "Включить расширенное колесо приложений"
        case .sliceTypeBuiltInAction:
            return "Встроенное действие"
        case .sliceTypeMacro:
            return "Макрос"
        case .sliceTypeAppleShortcut:
            return "Быстрая команда Apple"
        case .sliceTypeWebLink:
            return "Веб-ссылка"
        case .sliceTypeGroupSubWheel:
            return "Подколесо группы"
        case .sliceTypeAppOrFile:
            return "Приложение или файл"
        case .maxTwoLevelsDeep:
            return "Не более 2 уровней вложенности"
        case .maxTwoLevelsDeepNotice:
            return "Группы могут содержать действия и команды, но не могут включать ещё одно подколесо."
        case .backToParentWheel:
            return "Назад к главному колесу"
        case .emptyGroupHint:
            return "Добавьте действия, команды или веб-ссылки в эту группу."
        case .perAppWheelPalettes:
            return "Палитры колеса для приложений"
        case .perAppWheelPalettesDesc:
            return "Автоматически переключает сектора под активное приложение или использует глобальное колесо."
        case .globalWheelTitle:
            return "Глобальное колесо"
        case .appPaletteBadge:
            return "Палитра приложения"
        case .addAppPaletteButton:
            return "Добавить палитру приложения"
        case .maxSlicesHint:
            return "До 16 секторов в одном колесе."
        case .invalidWebLinkNotice:
            return "Введите корректный веб-адрес, начинающийся с https:// или http://."
        case .grantPermissionButton:
            return "Предоставить доступ"
        case .downloadsPermissionRequiredTitle:
            return "Требуется доступ к папке «Загрузки»"
        case .downloadsPermissionDeniedMessage:
            return "Разрешите SideClick доступ к папке «Загрузки» в меню «Системные настройки» > «Конфиденциальность и безопасность» > «Файлы и папки»."
        case .downloadsPermissionInactiveMessage:
            return "Предоставьте доступ к папке «Загрузки», чтобы видеть недавние файлы прямо в колесе."
        case .downloadsDirectoryMissingTitle:
            return "Папка «Загрузки» не найдена"
        case .downloadsDirectoryMissingMessage:
            return "Не удалось открыть папку «Загрузки». Проверьте права доступа в «Системных настройках» и попробуйте снова."
        case .downloadsActiveTitle:
            return "Папка «Загрузки» готова"
        case .downloadsActiveMessage:
            return "Недавние файлы из папки «Загрузки» будут автоматически отображаться здесь."
        case .resetToDefaultsTitle:
            return "Сбросить по умолчанию"
        case .resetToDefaultsAccessibilityHint:
            return "Возвращает стандартные настройки колеса приложений и отключает пользовательские палитры"
        }
    }
}
