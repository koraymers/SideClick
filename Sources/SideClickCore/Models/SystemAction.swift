import Foundation

/// SideClick'in yerleşik olarak sunduğu 50 ön tanımlı (predefined) macOS, tarayıcı, medya, düzenleme, fare ve SideClick aksiyonu.
public enum SystemAction: String, Codable, CaseIterable, Identifiable, Sendable {
    // Gezinme (Tarayıcı & Finder)
    case navigateBack
    case navigateForward
    case browserMiddleClick
    case newTab
    case closeTab
    case reopenClosedTab
    case reloadPage
    case nextTab
    case previousTab
    case findInPage

    // Düzenleme ve Pano
    case copy
    case paste
    case cut
    case undo
    case redo
    case selectAll
    case save
    case lineStart
    case lineEnd

    // Masaüstü ve Pencereler
    case missionControl
    case appExpose
    case showDesktop
    case launchpad
    case spaceLeft
    case spaceRight
    case switchApp
    case minimizeWindow
    case toggleFullscreen
    case hideApp

    // Yakınlaştırma
    case zoomIn
    case zoomOut
    case zoomReset
    case smartZoom

    // Medya, Ses ve Parlaklık
    case mediaPlayPause
    case mediaNext
    case mediaPrevious
    case volumeUp
    case volumeDown
    case volumeMute
    case brightnessUp
    case brightnessDown
    case keyboardBrightnessUp
    case keyboardBrightnessDown

    // Sistem ve Araçlar
    case spotlight
    case screenshotSelection
    case screenshotToolbar
    case lockScreen
    case emojiPicker
    case forceQuit

    // Fare Makroları
    case doubleClick
    case middleClick

    // SideClick Kontrol
    case openAppWheel
    case openCmdTab
    case openTextBar
    case openTextBarSearch
    case toggleSmoothScroll
    case toggleReverseScroll
    case openMonitor

    // Window Manager (Mouse Button Shortcuts)
    case wmLeftHalf
    case wmRightHalf
    case wmTopHalf
    case wmBottomHalf
    case wmMaximize
    case wmAlmostMaximize
    case wmCenter
    case wmRestore
    case wmNextDisplay
    case wmPreviousDisplay
    case wmTileAll
    case wmCycleStacked

    public var id: String { rawValue }

    /// Maps mouse-assignable Window Manager system actions to their core `WindowManagerAction`.
    public var windowManagerAction: WindowManagerAction? {
        switch self {
        case .wmLeftHalf: return .leftHalf
        case .wmRightHalf: return .rightHalf
        case .wmTopHalf: return .topHalf
        case .wmBottomHalf: return .bottomHalf
        case .wmMaximize: return .maximize
        case .wmAlmostMaximize: return .almostMaximize
        case .wmCenter: return .center
        case .wmRestore: return .restore
        case .wmNextDisplay: return .nextDisplay
        case .wmPreviousDisplay: return .previousDisplay
        case .wmTileAll: return .tileAll
        case .wmCycleStacked: return .cycleStackedWindows
        default: return nil
        }
    }

    public var isInternalSideClickAction: Bool {
        switch self {
        case .toggleSmoothScroll, .toggleReverseScroll, .openMonitor, .openAppWheel, .openCmdTab, .openTextBar, .openTextBarSearch,
             .wmLeftHalf, .wmRightHalf, .wmTopHalf, .wmBottomHalf, .wmMaximize, .wmAlmostMaximize,
             .wmCenter, .wmRestore, .wmNextDisplay, .wmPreviousDisplay, .wmTileAll, .wmCycleStacked:
            return true
        default:
            return false
        }
    }

    public var title: String {
        localizedTitle(language: AppLanguage.current)
    }

    public func localizedTitle(language: AppLanguage) -> String {
        if let wm = windowManagerAction {
            return "\(WindowManagerStrings.text(.workspaceTitle, language: language)): \(WindowManagerStrings.actionTitle(wm, language: language))"
        }
        switch language {
        case .turkish:
            switch self {
            case .navigateBack: return "Geri Git (⌘[)"
            case .navigateForward: return "İleri Git (⌘])"
            case .browserMiddleClick: return "Tarayıcı Orta Tık (Linki Yeni Sekmede Aç)"
            case .newTab: return "Yeni Sekme (⌘T)"
            case .closeTab: return "Sekmeyi Kapat (⌘W)"
            case .reopenClosedTab: return "Kapatılan Sekmeyi Aç (⌘⇧T)"
            case .reloadPage: return "Sayfayı Yenile (⌘R)"
            case .nextTab: return "Sonraki Sekme (⌃⇥)"
            case .previousTab: return "Önceki Sekme (⌃⇧⇥)"
            case .findInPage: return "Sayfada Bul (⌘F)"

            case .copy: return "Kopyala (⌘C)"
            case .paste: return "Yapıştır (⌘V)"
            case .cut: return "Kes (⌘X)"
            case .undo: return "Geri Al (⌘Z)"
            case .redo: return "Yinele (⌘⇧Z)"
            case .selectAll: return "Tümünü Seç (⌘A)"
            case .save: return "Kaydet (⌘S)"
            case .lineStart: return ActionsStrings.text(.lineStartActionTitle, language: language)
            case .lineEnd: return ActionsStrings.text(.lineEndActionTitle, language: language)

            case .missionControl: return "Mission Control (Tüm Masaüstleri)"
            case .appExpose: return "Uygulama Pencerelerini Göster (App Exposé)"
            case .showDesktop: return "Masaüstünü Göster"
            case .launchpad: return "Launchpad (Uygulamalar)"
            case .spaceLeft: return "Sol Masaüstüne Geç (⌃←)"
            case .spaceRight: return "Sağ Masaüstüne Geç (⌃→)"
            case .switchApp: return "Uygulama Değiştir (⌘⇥)"
            case .minimizeWindow: return "Pencereyi Küçült (⌘M)"
            case .toggleFullscreen: return "Tam Ekran (⌃⌘F)"
            case .hideApp: return "Uygulamayı Gizle (⌘H)"

            case .zoomIn: return "Yakınlaştır (⌘+)"
            case .zoomOut: return "Uzaklaştır (⌘-)"
            case .zoomReset: return "Gerçek Boyut (⌘0)"
            case .smartZoom: return ActionsStrings.text(.smartZoom, language: language)

            case .mediaPlayPause: return "Oynat / Duraklat"
            case .mediaNext: return "Sonraki Parça"
            case .mediaPrevious: return "Önceki Parça"
            case .volumeUp: return "Sesi Artır"
            case .volumeDown: return "Sesi Azalt"
            case .volumeMute: return "Sesi Kapat / Aç"
            case .brightnessUp: return "Ekran Parlaklığını Artır"
            case .brightnessDown: return "Ekran Parlaklığını Azalt"
            case .keyboardBrightnessUp: return "Klavye Işığını Artır"
            case .keyboardBrightnessDown: return "Klavye Işığını Azalt"

            case .spotlight: return "Spotlight Ara (⌘Space)"
            case .screenshotSelection: return "Ekran Görüntüsü — Seçim (⌘⇧4)"
            case .screenshotToolbar: return "Ekran Görüntüsü / Kayıt (⌘⇧5)"
            case .lockScreen: return "Ekranı Kilitle (⌃⌘Q)"
            case .emojiPicker: return "Emoji ve Semboller (⌃⌘Space)"
            case .forceQuit: return "Zorla Çıkış Penceresi (⌥⌘⎋)"

            case .doubleClick: return "Çift Sol Tık"
            case .middleClick: return "Orta Tık Gönder"

            case .toggleSmoothScroll: return "Yumuşak Kaydırmayı Aç / Kapat"
            case .toggleReverseScroll: return "Ters Kaydırmayı Aç / Kapat"
            case .openMonitor: return "Fare Testini Aç"
            case .openAppWheel: return "Uygulama Tekerleğini Aç"
            case .openCmdTab: return "Cmd+Tab Değiştiriciyi Aç"
            case .openTextBar: return "Metin Çubuğunu Aç"
            case .openTextBarSearch: return "Metin Çubuğunda Ara"
            case .wmLeftHalf, .wmRightHalf, .wmTopHalf, .wmBottomHalf, .wmMaximize, .wmAlmostMaximize,
                 .wmCenter, .wmRestore, .wmNextDisplay, .wmPreviousDisplay, .wmTileAll, .wmCycleStacked:
                return ""
            }

        case .english:
            switch self {
            case .navigateBack: return "Navigate Back (⌘[)"
            case .navigateForward: return "Navigate Forward (⌘])"
            case .browserMiddleClick: return "Browser Middle Click (Open Link in New Tab)"
            case .newTab: return "New Tab (⌘T)"
            case .closeTab: return "Close Tab (⌘W)"
            case .reopenClosedTab: return "Reopen Closed Tab (⌘⇧T)"
            case .reloadPage: return "Reload Page (⌘R)"
            case .nextTab: return "Next Tab (⌃⇥)"
            case .previousTab: return "Previous Tab (⌃⇧⇥)"
            case .findInPage: return "Find in Page (⌘F)"

            case .copy: return "Copy (⌘C)"
            case .paste: return "Paste (⌘V)"
            case .cut: return "Cut (⌘X)"
            case .undo: return "Undo (⌘Z)"
            case .redo: return "Redo (⌘⇧Z)"
            case .selectAll: return "Select All (⌘A)"
            case .save: return "Save (⌘S)"
            case .lineStart: return ActionsStrings.text(.lineStartActionTitle, language: language)
            case .lineEnd: return ActionsStrings.text(.lineEndActionTitle, language: language)

            case .missionControl: return "Mission Control (All Spaces)"
            case .appExpose: return "Show App Windows (App Exposé)"
            case .showDesktop: return "Show Desktop"
            case .launchpad: return "Launchpad"
            case .spaceLeft: return "Move Left a Space (⌃←)"
            case .spaceRight: return "Move Right a Space (⌃→)"
            case .switchApp: return "Switch App (⌘⇥)"
            case .minimizeWindow: return "Minimize Window (⌘M)"
            case .toggleFullscreen: return "Toggle Full Screen (⌃⌘F)"
            case .hideApp: return "Hide App (⌘H)"

            case .zoomIn: return "Zoom In (⌘+)"
            case .zoomOut: return "Zoom Out (⌘-)"
            case .zoomReset: return "Actual Size (⌘0)"
            case .smartZoom: return ActionsStrings.text(.smartZoom, language: language)

            case .mediaPlayPause: return "Play / Pause"
            case .mediaNext: return "Next Track"
            case .mediaPrevious: return "Previous Track"
            case .volumeUp: return "Volume Up"
            case .volumeDown: return "Volume Down"
            case .volumeMute: return "Mute / Unmute"
            case .brightnessUp: return "Brightness Up"
            case .brightnessDown: return "Brightness Down"
            case .keyboardBrightnessUp: return "Keyboard Brightness Up"
            case .keyboardBrightnessDown: return "Keyboard Brightness Down"

            case .spotlight: return "Spotlight Search (⌘Space)"
            case .screenshotSelection: return "Screenshot Selection (⌘⇧4)"
            case .screenshotToolbar: return "Screenshot & Recording (⌘⇧5)"
            case .lockScreen: return "Lock Screen (⌃⌘Q)"
            case .emojiPicker: return "Emoji & Symbols (⌃⌘Space)"
            case .forceQuit: return "Force Quit Applications (⌥⌘⎋)"

            case .doubleClick: return "Double Left Click"
            case .middleClick: return "Send Middle Click"

            case .toggleSmoothScroll: return "Toggle Smooth Scrolling"
            case .toggleReverseScroll: return "Toggle Reverse Scrolling"
            case .openMonitor: return "Open Mouse Test"
            case .openAppWheel: return "Open App Wheel"
            case .openCmdTab: return "Open Cmd+Tab Switcher"
            case .openTextBar: return "Open Text Bar"
            case .openTextBarSearch: return "Search Text Bar Actions"
            case .wmLeftHalf, .wmRightHalf, .wmTopHalf, .wmBottomHalf, .wmMaximize, .wmAlmostMaximize,
                 .wmCenter, .wmRestore, .wmNextDisplay, .wmPreviousDisplay, .wmTileAll, .wmCycleStacked:
                return ""
            }

        case .spanish:
            switch self {
            case .navigateBack: return "Atrás (⌘[)"
            case .navigateForward: return "Adelante (⌘])"
            case .browserMiddleClick: return "Clic central del navegador (Abrir en nueva pestaña)"
            case .newTab: return "Nueva pestaña (⌘T)"
            case .closeTab: return "Cerrar pestaña (⌘W)"
            case .reopenClosedTab: return "Reabrir pestaña cerrada (⌘⇧T)"
            case .reloadPage: return "Recargar página (⌘R)"
            case .nextTab: return "Pestaña siguiente (⌃⇥)"
            case .previousTab: return "Pestaña anterior (⌃⇧⇥)"
            case .findInPage: return "Buscar en la página (⌘F)"

            case .copy: return "Copiar (⌘C)"
            case .paste: return "Pegar (⌘V)"
            case .cut: return "Cortar (⌘X)"
            case .undo: return "Deshacer (⌘Z)"
            case .redo: return "Rehacer (⌘⇧Z)"
            case .selectAll: return "Seleccionar todo (⌘A)"
            case .save: return "Guardar (⌘S)"
            case .lineStart: return ActionsStrings.text(.lineStartActionTitle, language: language)
            case .lineEnd: return ActionsStrings.text(.lineEndActionTitle, language: language)

            case .missionControl: return "Mission Control (Todos los espacios)"
            case .appExpose: return "Mostrar ventanas de la app (App Exposé)"
            case .showDesktop: return "Mostrar escritorio"
            case .launchpad: return "Launchpad"
            case .spaceLeft: return "Espacio izquierdo (⌃←)"
            case .spaceRight: return "Espacio derecho (⌃→)"
            case .switchApp: return "Cambiar de aplicación (⌘⇥)"
            case .minimizeWindow: return "Minimizar ventana (⌘M)"
            case .toggleFullscreen: return "Pantalla completa (⌃⌘F)"
            case .hideApp: return "Ocultar aplicación (⌘H)"

            case .zoomIn: return "Acercar (⌘+)"
            case .zoomOut: return "Alejar (⌘-)"
            case .zoomReset: return "Tamaño real (⌘0)"
            case .smartZoom: return ActionsStrings.text(.smartZoom, language: language)

            case .mediaPlayPause: return "Reproducir / Pausar"
            case .mediaNext: return "Pista siguiente"
            case .mediaPrevious: return "Pista anterior"
            case .volumeUp: return "Subir volumen"
            case .volumeDown: return "Bajar volumen"
            case .volumeMute: return "Silenciar / Activar sonido"
            case .brightnessUp: return "Subir brillo de pantalla"
            case .brightnessDown: return "Bajar brillo de pantalla"
            case .keyboardBrightnessUp: return "Subir brillo del teclado"
            case .keyboardBrightnessDown: return "Bajar brillo del teclado"

            case .spotlight: return "Buscar con Spotlight (⌘Space)"
            case .screenshotSelection: return "Captura de pantalla — Selección (⌘⇧4)"
            case .screenshotToolbar: return "Captura y grabación (⌘⇧5)"
            case .lockScreen: return "Bloquear pantalla (⌃⌘Q)"
            case .emojiPicker: return "Emojis y símbolos (⌃⌘Space)"
            case .forceQuit: return "Forzar salida de apps (⌥⌘⎋)"

            case .doubleClick: return "Doble clic izquierdo"
            case .middleClick: return "Enviar clic central"

            case .toggleSmoothScroll: return "Activar / Desactivar desplazamiento suave"
            case .toggleReverseScroll: return "Activar / Desactivar desplazamiento invertido"
            case .openMonitor: return "Abrir prueba de ratón"
            case .openAppWheel: return "Abrir rueda de apps"
            case .openCmdTab: return "Abrir selector Cmd+Tab"
            case .openTextBar: return "Abrir barra de texto"
            case .openTextBarSearch: return "Buscar en barra de texto"
            case .wmLeftHalf, .wmRightHalf, .wmTopHalf, .wmBottomHalf, .wmMaximize, .wmAlmostMaximize,
                 .wmCenter, .wmRestore, .wmNextDisplay, .wmPreviousDisplay, .wmTileAll, .wmCycleStacked:
                return ""
            }

        case .simplifiedChinese:
            switch self {
            case .navigateBack: return "后退 (⌘[)"
            case .navigateForward: return "前进 (⌘])"
            case .browserMiddleClick: return "浏览器中键（新标签页打开链接）"
            case .newTab: return "新建标签页 (⌘T)"
            case .closeTab: return "关闭标签页 (⌘W)"
            case .reopenClosedTab: return "重新打开已关闭标签页 (⌘⇧T)"
            case .reloadPage: return "刷新页面 (⌘R)"
            case .nextTab: return "下一个标签页 (⌃⇥)"
            case .previousTab: return "上一个标签页 (⌃⇧⇥)"
            case .findInPage: return "页面内查找 (⌘F)"

            case .copy: return "复制 (⌘C)"
            case .paste: return "粘贴 (⌘V)"
            case .cut: return "剪切 (⌘X)"
            case .undo: return "撤销 (⌘Z)"
            case .redo: return "重做 (⌘⇧Z)"
            case .selectAll: return "全选 (⌘A)"
            case .save: return "保存 (⌘S)"
            case .lineStart: return ActionsStrings.text(.lineStartActionTitle, language: language)
            case .lineEnd: return ActionsStrings.text(.lineEndActionTitle, language: language)

            case .missionControl: return "调度中心 (Mission Control)"
            case .appExpose: return "显示当前应用所有窗口 (App Exposé)"
            case .showDesktop: return "显示桌面"
            case .launchpad: return "启动台 (Launchpad)"
            case .spaceLeft: return "切换到左侧桌面 (⌃←)"
            case .spaceRight: return "切换到右侧桌面 (⌃→)"
            case .switchApp: return "切换应用 (⌘⇥)"
            case .minimizeWindow: return "最小化窗口 (⌘M)"
            case .toggleFullscreen: return "切换全屏 (⌃⌘F)"
            case .hideApp: return "隐藏当前应用 (⌘H)"

            case .zoomIn: return "放大 (⌘+)"
            case .zoomOut: return "缩小 (⌘-)"
            case .zoomReset: return "实际大小 (⌘0)"
            case .smartZoom: return ActionsStrings.text(.smartZoom, language: language)

            case .mediaPlayPause: return "播放 / 暂停"
            case .mediaNext: return "下一曲"
            case .mediaPrevious: return "上一曲"
            case .volumeUp: return "增大音量"
            case .volumeDown: return "减小音量"
            case .volumeMute: return "静音 / 取消静音"
            case .brightnessUp: return "调亮屏幕"
            case .brightnessDown: return "调暗屏幕"
            case .keyboardBrightnessUp: return "调亮键盘背光"
            case .keyboardBrightnessDown: return "调暗键盘背光"

            case .spotlight: return "聚焦搜索 Spotlight (⌘Space)"
            case .screenshotSelection: return "区域截屏 (⌘⇧4)"
            case .screenshotToolbar: return "截屏与录屏工具栏 (⌘⇧5)"
            case .lockScreen: return "锁定屏幕 (⌃⌘Q)"
            case .emojiPicker: return "表情与符号 (⌃⌘Space)"
            case .forceQuit: return "强制退出应用 (⌥⌘⎋)"

            case .doubleClick: return "双击鼠标左键"
            case .middleClick: return "发送鼠标中键点击"

            case .toggleSmoothScroll: return "开启 / 关闭平滑滚动"
            case .toggleReverseScroll: return "开启 / 关闭反向滚动"
            case .openMonitor: return "打开鼠标测试"
            case .openAppWheel: return "打开应用转盘"
            case .openCmdTab: return "打开 Cmd+Tab 切换器"
            case .openTextBar: return "打开文本栏"
            case .openTextBarSearch: return "搜索文本栏操作"
            case .wmLeftHalf, .wmRightHalf, .wmTopHalf, .wmBottomHalf, .wmMaximize, .wmAlmostMaximize,
                 .wmCenter, .wmRestore, .wmNextDisplay, .wmPreviousDisplay, .wmTileAll, .wmCycleStacked:
                return ""
            }

        case .german:
            switch self {
            case .navigateBack: return "Zurück (⌘[)"
            case .navigateForward: return "Vorwärts (⌘])"
            case .browserMiddleClick: return "Browser-Mittelklick (Link in neuem Tab öffnen)"
            case .newTab: return "Neuer Tab (⌘T)"
            case .closeTab: return "Tab schließen (⌘W)"
            case .reopenClosedTab: return "Geschlossenen Tab wieder öffnen (⌘⇧T)"
            case .reloadPage: return "Seite neu laden (⌘R)"
            case .nextTab: return "Nächster Tab (⌃⇥)"
            case .previousTab: return "Vorheriger Tab (⌃⇧⇥)"
            case .findInPage: return "Auf Seite suchen (⌘F)"

            case .copy: return "Kopieren (⌘C)"
            case .paste: return "Einfügen (⌘V)"
            case .cut: return "Ausschneiden (⌘X)"
            case .undo: return "Widerrufen (⌘Z)"
            case .redo: return "Wiederholen (⌘⇧Z)"
            case .selectAll: return "Alles auswählen (⌘A)"
            case .save: return "Sichern (⌘S)"
            case .lineStart: return ActionsStrings.text(.lineStartActionTitle, language: language)
            case .lineEnd: return ActionsStrings.text(.lineEndActionTitle, language: language)

            case .missionControl: return "Mission Control (Alle Spaces)"
            case .appExpose: return "App-Fenster anzeigen (App Exposé)"
            case .showDesktop: return "Schreibtisch anzeigen"
            case .launchpad: return "Launchpad"
            case .spaceLeft: return "Nach links wechseln (⌃←)"
            case .spaceRight: return "Nach rechts wechseln (⌃→)"
            case .switchApp: return "App wechseln (⌘⇥)"
            case .minimizeWindow: return "Fenster minimieren (⌘M)"
            case .toggleFullscreen: return "Vollbild umschalten (⌃⌘F)"
            case .hideApp: return "App ausblenden (⌘H)"

            case .zoomIn: return "Vergrößern (⌘+)"
            case .zoomOut: return "Verkleinern (⌘-)"
            case .zoomReset: return "Originalgröße (⌘0)"
            case .smartZoom: return ActionsStrings.text(.smartZoom, language: language)

            case .mediaPlayPause: return "Wiedergabe / Pause"
            case .mediaNext: return "Nächster Titel"
            case .mediaPrevious: return "Vorheriger Titel"
            case .volumeUp: return "Lauter"
            case .volumeDown: return "Leiser"
            case .volumeMute: return "Ton aus / ein"
            case .brightnessUp: return "Bildschirm heller"
            case .brightnessDown: return "Bildschirm dunkler"
            case .keyboardBrightnessUp: return "Tastaturbeleuchtung heller"
            case .keyboardBrightnessDown: return "Tastaturbeleuchtung dunkler"

            case .spotlight: return "Spotlight-Suche (⌘Space)"
            case .screenshotSelection: return "Bildschirmfoto — Auswahl (⌘⇧4)"
            case .screenshotToolbar: return "Bildschirmfoto & Aufnahme (⌘⇧5)"
            case .lockScreen: return "Bildschirm sperren (⌃⌘Q)"
            case .emojiPicker: return "Emojis & Symbole (⌃⌘Space)"
            case .forceQuit: return "Programme sofort beenden (⌥⌘⎋)"

            case .doubleClick: return "Doppelklick links"
            case .middleClick: return "Mittelklick senden"

            case .toggleSmoothScroll: return "Sanftes Scrollen ein / aus"
            case .toggleReverseScroll: return "Umgekehrtes Scrollen ein / aus"
            case .openMonitor: return "Maustest öffnen"
            case .openAppWheel: return "App-Rad öffnen"
            case .openCmdTab: return "Cmd+Tab-Umschalter öffnen"
            case .openTextBar: return "Textleiste öffnen"
            case .openTextBarSearch: return "Textleiste durchsuchen"
            case .wmLeftHalf, .wmRightHalf, .wmTopHalf, .wmBottomHalf, .wmMaximize, .wmAlmostMaximize,
                 .wmCenter, .wmRestore, .wmNextDisplay, .wmPreviousDisplay, .wmTileAll, .wmCycleStacked:
                return ""
            }

        case .french:
            switch self {
            case .navigateBack: return "Précédent (⌘[)"
            case .navigateForward: return "Suivant (⌘])"
            case .browserMiddleClick: return "Clic central navigateur (Ouvrir dans un nouvel onglet)"
            case .newTab: return "Nouvel onglet (⌘T)"
            case .closeTab: return "Fermer l'onglet (⌘W)"
            case .reopenClosedTab: return "Rouvrir l'onglet fermé (⌘⇧T)"
            case .reloadPage: return "Actualiser la page (⌘R)"
            case .nextTab: return "Onglet suivant (⌃⇥)"
            case .previousTab: return "Onglet précédent (⌃⇧⇥)"
            case .findInPage: return "Rechercher dans la page (⌘F)"

            case .copy: return "Copier (⌘C)"
            case .paste: return "Coller (⌘V)"
            case .cut: return "Couper (⌘X)"
            case .undo: return "Annuler (⌘Z)"
            case .redo: return "Rétablir (⌘⇧Z)"
            case .selectAll: return "Tout sélectionner (⌘A)"
            case .save: return "Enregistrer (⌘S)"
            case .lineStart: return ActionsStrings.text(.lineStartActionTitle, language: language)
            case .lineEnd: return ActionsStrings.text(.lineEndActionTitle, language: language)

            case .missionControl: return "Mission Control (Tous les espaces)"
            case .appExpose: return "Afficher les fenêtres de l'app (App Exposé)"
            case .showDesktop: return "Afficher le bureau"
            case .launchpad: return "Launchpad"
            case .spaceLeft: return "Espace à gauche (⌃←)"
            case .spaceRight: return "Espace à droite (⌃→)"
            case .switchApp: return "Changer d'application (⌘⇥)"
            case .minimizeWindow: return "Réduire la fenêtre (⌘M)"
            case .toggleFullscreen: return "Plein écran (⌃⌘F)"
            case .hideApp: return "Masquer l'application (⌘H)"

            case .zoomIn: return "Zoom avant (⌘+)"
            case .zoomOut: return "Zoom arrière (⌘-)"
            case .zoomReset: return "Taille réelle (⌘0)"
            case .smartZoom: return ActionsStrings.text(.smartZoom, language: language)

            case .mediaPlayPause: return "Lecture / Pause"
            case .mediaNext: return "Piste suivante"
            case .mediaPrevious: return "Piste précédente"
            case .volumeUp: return "Augmenter le volume"
            case .volumeDown: return "Baisser le volume"
            case .volumeMute: return "Couper / Rétablir le son"
            case .brightnessUp: return "Augmenter la luminosité"
            case .brightnessDown: return "Baisser la luminosité"
            case .keyboardBrightnessUp: return "Luminosité du clavier +"
            case .keyboardBrightnessDown: return "Luminosité du clavier -"

            case .spotlight: return "Recherche Spotlight (⌘Space)"
            case .screenshotSelection: return "Capture d'écran — Sélection (⌘⇧4)"
            case .screenshotToolbar: return "Capture et enregistrement (⌘⇧5)"
            case .lockScreen: return "Verrouiller l'écran (⌃⌘Q)"
            case .emojiPicker: return "Émojis et symboles (⌃⌘Space)"
            case .forceQuit: return "Forcer à quitter (⌥⌘⎋)"

            case .doubleClick: return "Double-clic gauche"
            case .middleClick: return "Envoyer un clic central"

            case .toggleSmoothScroll: return "Activer / Désactiver le défilement fluide"
            case .toggleReverseScroll: return "Activer / Désactiver l'inversion"
            case .openMonitor: return "Ouvrir le test souris"
            case .openAppWheel: return "Ouvrir la roue d'apps"
            case .openCmdTab: return "Ouvrir le sélecteur Cmd+Tab"
            case .openTextBar: return "Ouvrir la barre de texte"
            case .openTextBarSearch: return "Rechercher dans la barre de texte"
            case .wmLeftHalf, .wmRightHalf, .wmTopHalf, .wmBottomHalf, .wmMaximize, .wmAlmostMaximize,
                 .wmCenter, .wmRestore, .wmNextDisplay, .wmPreviousDisplay, .wmTileAll, .wmCycleStacked:
                return ""
            }

        case .italian:
            switch self {
            case .navigateBack: return "Indietro (⌘[)"
            case .navigateForward: return "Avanti (⌘])"
            case .browserMiddleClick: return "Clic centrale browser (Apri in una nuova scheda)"
            case .newTab: return "Nuova scheda (⌘T)"
            case .closeTab: return "Chiudi scheda (⌘W)"
            case .reopenClosedTab: return "Riapri scheda chiusa (⌘⇧T)"
            case .reloadPage: return "Ricarica pagina (⌘R)"
            case .nextTab: return "Scheda successiva (⌃⇥)"
            case .previousTab: return "Scheda precedente (⌃⇧⇥)"
            case .findInPage: return "Trova nella pagina (⌘F)"

            case .copy: return "Copia (⌘C)"
            case .paste: return "Incolla (⌘V)"
            case .cut: return "Taglia (⌘X)"
            case .undo: return "Annulla (⌘Z)"
            case .redo: return "Ripristina (⌘⇧Z)"
            case .selectAll: return "Seleziona tutto (⌘A)"
            case .save: return "Salva (⌘S)"
            case .lineStart: return ActionsStrings.text(.lineStartActionTitle, language: language)
            case .lineEnd: return ActionsStrings.text(.lineEndActionTitle, language: language)

            case .missionControl: return "Mission Control (Tutti gli spazi)"
            case .appExpose: return "Mostra finestre app (App Exposé)"
            case .showDesktop: return "Mostra Scrivania"
            case .launchpad: return "Launchpad"
            case .spaceLeft: return "Spazio a sinistra (⌃←)"
            case .spaceRight: return "Spazio a destra (⌃→)"
            case .switchApp: return "Cambia app (⌘⇥)"
            case .minimizeWindow: return "Riduci finestra a icona (⌘M)"
            case .toggleFullscreen: return "Schermo intero (⌃⌘F)"
            case .hideApp: return "Nascondi app (⌘H)"

            case .zoomIn: return "Ingrandisci (⌘+)"
            case .zoomOut: return "Riduci (⌘-)"
            case .zoomReset: return "Dimensioni reali (⌘0)"
            case .smartZoom: return ActionsStrings.text(.smartZoom, language: language)

            case .mediaPlayPause: return "Riproduci / Pausa"
            case .mediaNext: return "Traccia successiva"
            case .mediaPrevious: return "Traccia precedente"
            case .volumeUp: return "Alza volume"
            case .volumeDown: return "Abbassa volume"
            case .volumeMute: return "Disattiva / Riattiva audio"
            case .brightnessUp: return "Aumenta luminosità"
            case .brightnessDown: return "Riduci luminosità"
            case .keyboardBrightnessUp: return "Luminosità tastiera +"
            case .keyboardBrightnessDown: return "Luminosità tastiera -"

            case .spotlight: return "Ricerca Spotlight (⌘Space)"
            case .screenshotSelection: return "Istantanea — Selezione (⌘⇧4)"
            case .screenshotToolbar: return "Istantanea e registrazione (⌘⇧5)"
            case .lockScreen: return "Blocca schermo (⌃⌘Q)"
            case .emojiPicker: return "Emoji e simboli (⌃⌘Space)"
            case .forceQuit: return "Uscita forzata (⌥⌘⎋)"

            case .doubleClick: return "Doppio clic sinistro"
            case .middleClick: return "Invia clic centrale"

            case .toggleSmoothScroll: return "Attiva / Disattiva scorrimento fluido"
            case .toggleReverseScroll: return "Attiva / Disattiva scorrimento inverso"
            case .openMonitor: return "Apri test mouse"
            case .openAppWheel: return "Apri Ruota App"
            case .openCmdTab: return "Apri selettore Cmd+Tab"
            case .openTextBar: return "Apri Barra Testo"
            case .openTextBarSearch: return "Cerca nella Barra Testo"
            case .wmLeftHalf, .wmRightHalf, .wmTopHalf, .wmBottomHalf, .wmMaximize, .wmAlmostMaximize,
                 .wmCenter, .wmRestore, .wmNextDisplay, .wmPreviousDisplay, .wmTileAll, .wmCycleStacked:
                return ""
            }

        case .russian:
            switch self {
            case .navigateBack: return "Назад (⌘[)"
            case .navigateForward: return "Вперёд (⌘])"
            case .browserMiddleClick: return "Средний клик в браузере (Открыть в новой вкладке)"
            case .newTab: return "Новая вкладка (⌘T)"
            case .closeTab: return "Закрыть вкладку (⌘W)"
            case .reopenClosedTab: return "Открыть закрытую вкладку (⌘⇧T)"
            case .reloadPage: return "Обновить страницу (⌘R)"
            case .nextTab: return "Следующая вкладка (⌃⇥)"
            case .previousTab: return "Предыдущая вкладка (⌃⇧⇥)"
            case .findInPage: return "Найти на странице (⌘F)"

            case .copy: return "Копировать (⌘C)"
            case .paste: return "Вставить (⌘V)"
            case .cut: return "Вырезать (⌘X)"
            case .undo: return "Отменить (⌘Z)"
            case .redo: return "Повторить (⌘⇧Z)"
            case .selectAll: return "Выбрать всё (⌘A)"
            case .save: return "Сохранить (⌘S)"
            case .lineStart: return ActionsStrings.text(.lineStartActionTitle, language: language)
            case .lineEnd: return ActionsStrings.text(.lineEndActionTitle, language: language)

            case .missionControl: return "Mission Control (Все пространства)"
            case .appExpose: return "Окна приложения (App Exposé)"
            case .showDesktop: return "Показать рабочий стол"
            case .launchpad: return "Launchpad"
            case .spaceLeft: return "Пространство влево (⌃←)"
            case .spaceRight: return "Пространство вправо (⌃→)"
            case .switchApp: return "Переключить приложение (⌘⇥)"
            case .minimizeWindow: return "Свернуть окно (⌘M)"
            case .toggleFullscreen: return "Полноэкранный режим (⌃⌘F)"
            case .hideApp: return "Скрыть приложение (⌘H)"

            case .zoomIn: return "Увеличить (⌘+)"
            case .zoomOut: return "Уменьшить (⌘-)"
            case .zoomReset: return "Исходный размер (⌘0)"
            case .smartZoom: return ActionsStrings.text(.smartZoom, language: language)

            case .mediaPlayPause: return "Воспроизведение / Пауза"
            case .mediaNext: return "Следующий трек"
            case .mediaPrevious: return "Предыдущий трек"
            case .volumeUp: return "Увеличить громкость"
            case .volumeDown: return "Уменьшить громкость"
            case .volumeMute: return "Выключить / Включить звук"
            case .brightnessUp: return "Увеличить яркость"
            case .brightnessDown: return "Уменьшить яркость"
            case .keyboardBrightnessUp: return "Яркость клавиатуры +"
            case .keyboardBrightnessDown: return "Яркость клавиатуры -"

            case .spotlight: return "Поиск Spotlight (⌘Space)"
            case .screenshotSelection: return "Снимок области экрана (⌘⇧4)"
            case .screenshotToolbar: return "Снимок и запись экрана (⌘⇧5)"
            case .lockScreen: return "Заблокировать экран (⌃⌘Q)"
            case .emojiPicker: return "Эмодзи и символы (⌃⌘Space)"
            case .forceQuit: return "Завершить принудительно (⌥⌘⎋)"

            case .doubleClick: return "Двойной левый клик"
            case .middleClick: return "Отправить средний клик"

            case .toggleSmoothScroll: return "Вкл. / Выкл. плавную прокрутку"
            case .toggleReverseScroll: return "Вкл. / Выкл. обратную прокрутку"
            case .openMonitor: return "Открыть тест мыши"
            case .openAppWheel: return "Открыть колесо приложений"
            case .openCmdTab: return "Открыть переключатель Cmd+Tab"
            case .openTextBar: return "Открыть панель текста"
            case .openTextBarSearch: return "Поиск по панели текста"
            case .wmLeftHalf, .wmRightHalf, .wmTopHalf, .wmBottomHalf, .wmMaximize, .wmAlmostMaximize,
                 .wmCenter, .wmRestore, .wmNextDisplay, .wmPreviousDisplay, .wmTileAll, .wmCycleStacked:
                return ""
            }
        }
    }

    public var category: String {
        localizedCategory(language: AppLanguage.current)
    }

    public func localizedCategory(language: AppLanguage) -> String {
        switch self {
        case .navigateBack, .navigateForward, .browserMiddleClick, .newTab, .closeTab, .reopenClosedTab,
             .reloadPage, .nextTab, .previousTab, .findInPage:
            return L10n.text(.catNavigation, language: language)
        case .copy, .paste, .cut, .undo, .redo, .selectAll, .save, .lineStart, .lineEnd:
            return L10n.text(.catEditing, language: language)
        case .missionControl, .appExpose, .showDesktop, .launchpad, .spaceLeft, .spaceRight,
             .switchApp, .minimizeWindow, .toggleFullscreen, .hideApp,
             .wmLeftHalf, .wmRightHalf, .wmTopHalf, .wmBottomHalf, .wmMaximize, .wmAlmostMaximize,
             .wmCenter, .wmRestore, .wmNextDisplay, .wmPreviousDisplay, .wmTileAll, .wmCycleStacked:
            return L10n.text(.catDesktopWindows, language: language)
        case .zoomIn, .zoomOut, .zoomReset, .smartZoom:
            return L10n.text(.catZoom, language: language)
        case .mediaPlayPause, .mediaNext, .mediaPrevious, .volumeUp, .volumeDown, .volumeMute,
             .brightnessUp, .brightnessDown, .keyboardBrightnessUp, .keyboardBrightnessDown:
            return L10n.text(.catMediaAudioBrightness, language: language)
        case .spotlight, .screenshotSelection, .screenshotToolbar, .lockScreen, .emojiPicker, .forceQuit:
            return L10n.text(.catSystemTools, language: language)
        case .doubleClick, .middleClick:
            return L10n.text(.catMouseMacros, language: language)
        case .toggleSmoothScroll, .toggleReverseScroll, .openMonitor, .openAppWheel, .openCmdTab, .openTextBar, .openTextBarSearch:
            return L10n.text(.catSideClickControl, language: language)
        }
    }

    public var sfSymbolName: String {
        switch self {
        case .navigateBack: return "chevron.backward"
        case .navigateForward: return "chevron.forward"
        case .browserMiddleClick: return "safari"
        case .newTab: return "plus.square"
        case .closeTab: return "xmark.square"
        case .reopenClosedTab: return "arrow.uturn.backward.square"
        case .reloadPage: return "arrow.clockwise"
        case .nextTab: return "arrow.right.square"
        case .previousTab: return "arrow.left.square"
        case .findInPage: return "doc.text.magnifyingglass"

        case .copy: return "doc.on.doc"
        case .paste: return "doc.on.clipboard"
        case .cut: return "scissors"
        case .undo: return "arrow.uturn.backward"
        case .redo: return "arrow.uturn.forward"
        case .selectAll: return "selection.pin.in.out"
        case .save: return "square.and.arrow.down"
        case .lineStart: return "arrow.left.to.line"
        case .lineEnd: return "arrow.right.to.line"

        case .missionControl: return "rectangle.3.group"
        case .appExpose: return "macwindow.on.rectangle"
        case .showDesktop: return "menubar.dock.rectangle"
        case .launchpad: return "square.grid.3x3.fill"
        case .spaceLeft: return "arrow.left.to.line"
        case .spaceRight: return "arrow.right.to.line"
        case .switchApp: return "rectangle.stack"
        case .minimizeWindow: return "minus.square"
        case .toggleFullscreen: return "arrow.up.left.and.arrow.down.right"
        case .hideApp: return "eye.slash"

        case .zoomIn: return "plus.magnifyingglass"
        case .zoomOut: return "minus.magnifyingglass"
        case .zoomReset: return "1.magnifyingglass"
        case .smartZoom: return "magnifyingglass.circle"

        case .mediaPlayPause: return "playpause.fill"
        case .mediaNext: return "forward.fill"
        case .mediaPrevious: return "backward.fill"
        case .volumeUp: return "speaker.wave.3.fill"
        case .volumeDown: return "speaker.wave.1.fill"
        case .volumeMute: return "speaker.slash.fill"
        case .brightnessUp: return "sun.max.fill"
        case .brightnessDown: return "sun.min.fill"
        case .keyboardBrightnessUp: return "light.max"
        case .keyboardBrightnessDown: return "light.min"

        case .spotlight: return "magnifyingglass"
        case .screenshotSelection: return "camera.viewfinder"
        case .screenshotToolbar: return "record.circle"
        case .lockScreen: return "lock.fill"
        case .emojiPicker: return "face.smiling"
        case .forceQuit: return "xmark.octagon"

        case .doubleClick: return "cursorarrow.click.2"
        case .middleClick: return "computermouse"

        case .toggleSmoothScroll: return "waveform.path"
        case .toggleReverseScroll: return "arrow.up.arrow.down"
        case .openMonitor: return "waveform.path.ecg"
        case .openAppWheel: return "dial.medium.fill"
        case .openCmdTab: return "rectangle.stack"
        case .openTextBar: return "character.cursor.ibeam"
        case .openTextBarSearch: return "magnifyingglass"
        case .wmLeftHalf: return "square.lefthalf.filled"
        case .wmRightHalf: return "square.righthalf.filled"
        case .wmTopHalf: return "square.tophalf.filled"
        case .wmBottomHalf: return "square.bottomhalf.filled"
        case .wmMaximize: return "arrow.up.left.and.arrow.down.right"
        case .wmAlmostMaximize: return "macwindow"
        case .wmCenter: return "square.inset.filled"
        case .wmRestore: return "arrow.uturn.backward.square"
        case .wmNextDisplay: return "display.2"
        case .wmPreviousDisplay: return "display"
        case .wmTileAll: return "square.grid.2x2"
        case .wmCycleStacked: return "square.on.square"
        }
    }

    public static var groupedByCategory: [(category: String, actions: [SystemAction])] {
        groupedByCategory(language: AppLanguage.current)
    }

    public static func groupedByCategory(language: AppLanguage) -> [(category: String, actions: [SystemAction])] {
        let keys: [L10nKey] = [
            .catNavigation,
            .catEditing,
            .catDesktopWindows,
            .catZoom,
            .catMediaAudioBrightness,
            .catSystemTools,
            .catMouseMacros,
            .catSideClickControl
        ]
        return keys.map { key in
            let categoryTitle = L10n.text(key, language: language)
            return (categoryTitle, allCases.filter { $0.localizedCategory(language: language) == categoryTitle })
        }
    }
}
