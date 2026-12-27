import Foundation

public enum WindowManagerStringKey: String, CaseIterable, Sendable {
    // Workspace & Header
    case workspaceTitle
    case workspaceSubtitle
    case enableToggle
    case simulateFootprint
    case statusActive
    case statusOff
    case statusPaused
    case statusSetupNeeded

    // Subtabs
    case subtabShortcuts
    case subtabSnapAreas
    case subtabBehavior
    case subtabAppsAndPresets

    // Presets & Search
    case presetStandard
    case presetClassic
    case presetClearAll
    case searchPlaceholder
    case livePreviewStageTitle
    case livePreviewStageHint
    case replayCycleButton
    case shortcutUnassigned
    case tierStandard
    case tierMore
    case tierExtra

    // Snap Areas & Simulator
    case dragSimulatorTitle
    case dragSimulatorHint
    case dragSimulatorReset
    case snapByDragging
    case unsnapRestore
    case unsnapRestoreSizeChange
    case snapBeforeEdges
    case hapticFeedback
    case animateFootprint
    case footprintStyle
    case styleLiquidGlass
    case styleFrosted
    case styleSolid
    case footprintAppearance
    case appearanceSystem
    case appearanceLight
    case appearanceDark
    case footprintOpacity
    case footprintBorder
    case preventMissionControlDrag
    case landscapeSnapAreas
    case portraitSnapAreas
    case snapAreaNone
    case snapZoneLabel

    // Compound snap descriptions
    case compoundLeftTopBottomHalf
    case compoundRightTopBottomHalf
    case compoundThirds
    case compoundPortraitThirdsSide
    case compoundHalves
    case compoundTopSixths
    case compoundBottomSixths
    case compoundFourths
    case compoundPortraitTopBottomHalves
    case compoundTopEighths
    case compoundBottomEighths

    // Behavior sections
    case repeatedCommandsTitle
    case repeatResize
    case repeatAcrossMonitor
    case repeatNone
    case repeatAcrossAndResize
    case cornerCycleExpand
    case expandHorizontal
    case expandVertical
    case expandOrientation
    case cooperativeCornerResize
    case windowGapsTitle
    case skipTopGap
    case maximizeSettingsTitle
    case doubleClickTitleBar
    case repeatedMaximizeRestores
    case greenButtonMaximizes
    case acrossDisplaysTitle
    case useCursorScreen
    case moveCursorAcrossDisplays
    case preserveMaximizeAcrossDisplays
    case centerAcrossDisplays
    case stackedWindowsTitle
    case cyclingOverlapOffset
    case stackSameSizeOnly
    case stackBadgeEnabled
    case stackBadgeToggleShortcut
    case sideSplitRatioTitle
    case horizontalSplit
    case verticalSplit
    case customRatio
    case todoModeTitle
    case todoEnabled
    case todoAppLabel
    case todoUseFrontmost
    case todoWidthLabel
    case todoSideLabel
    case todoSideLeft
    case todoSideRight
    case todoToggleShortcut
    case todoReflowShortcut
    case layoutHelperTitle
    case layoutHelperEnabled
    case layoutHelperKeyboard
    case layoutHelperDenseGrids
    case layoutHelperEnableThumbnails
    case layoutHelperThumbnailsHint
    case layoutHelperDemoCaption
    case layoutHelperStageManagerWarning
    case stageManagerTitle
    case stageManagerReserve
    case extrasTitle
    case animateWindows
    case halvesPreserveOtherAxis
    case fitBesideSnapped
    case showMinSizeWarning
    case showExtraInMenu
    case mouseUnderCursor
    case combinedDisplayMode
    case widthStepLabel
    case gridRowsLabel
    case gridColumnsLabel
    case almostMaximizeSize

    // Apps & Presets
    case ignoredAppsTitle
    case ignoredAppsEmpty
    case addIgnoredApp
    case ignoreDragSnapToo
    case allowAnyShortcut
    case importExportTitle
    case importButton
    case exportButton
    case restoreDefaultsButton
    case previewCoordinationNote
    case minSizeWarningToast

    // Menu bar
    case menuSubmenuTitle
    case menuIgnoreApp
    case menuUnignoreApp
    case menuTodoToggle
    case menuTodoReflow
    case menuTodoSetApp
    case menuLayoutHelperDismiss
}

public enum WindowManagerStrings {
    public static func text(_ key: WindowManagerStringKey, language: AppLanguage = AppLanguage.current) -> String {
        switch language {
        case .turkish: return turkish(key)
        case .english: return english(key)
        case .spanish: return spanish(key)
        case .simplifiedChinese: return chinese(key)
        case .german: return german(key)
        case .french: return french(key)
        case .italian: return italian(key)
        case .russian: return russian(key)
        }
    }

    public static func ignoreAppMenuLabel(_ appName: String, isIgnored: Bool, language: AppLanguage = AppLanguage.current) -> String {
        let tmpl = text(isIgnored ? .menuUnignoreApp : .menuIgnoreApp, language: language)
        return tmpl.replacingOccurrences(of: "%@", with: appName)
    }

    public static func setTodoAppMenuLabel(_ appName: String, language: AppLanguage = AppLanguage.current) -> String {
        text(.menuTodoSetApp, language: language).replacingOccurrences(of: "%@", with: appName)
    }

    public static func compoundTitle(_ kind: CompoundSnapKind, language: AppLanguage = AppLanguage.current) -> String {
        switch kind {
        case .leftTopBottomHalf: return text(.compoundLeftTopBottomHalf, language: language)
        case .rightTopBottomHalf: return text(.compoundRightTopBottomHalf, language: language)
        case .thirds: return text(.compoundThirds, language: language)
        case .portraitThirdsSide: return text(.compoundPortraitThirdsSide, language: language)
        case .halves: return text(.compoundHalves, language: language)
        case .topSixths: return text(.compoundTopSixths, language: language)
        case .bottomSixths: return text(.compoundBottomSixths, language: language)
        case .fourths: return text(.compoundFourths, language: language)
        case .portraitTopBottomHalves: return text(.compoundPortraitTopBottomHalves, language: language)
        case .topEighths: return text(.compoundTopEighths, language: language)
        case .bottomEighths: return text(.compoundBottomEighths, language: language)
        }
    }

    public static func actionTitle(_ action: WindowManagerAction, language: AppLanguage = AppLanguage.current) -> String {
        let tr = (language == .turkish)
        switch action {
        case .leftHalf: return tr ? "Sol Yarım" : loc(language, "Left Half", "Mitad izquierda", "左半屏", "Linke Hälfte", "Moitié gauche", "Metà sinistra", "Левая половина")
        case .rightHalf: return tr ? "Sağ Yarım" : loc(language, "Right Half", "Mitad derecha", "右半屏", "Rechte Hälfte", "Moitié droite", "Metà destra", "Правая половина")
        case .centerHalf: return tr ? "Orta Yarım" : loc(language, "Center Half", "Mitad central", "居中半屏", "Mittlere Hälfte", "Moitié centrale", "Metà centrale", "Центральная половина")
        case .topHalf: return tr ? "Üst Yarım" : loc(language, "Top Half", "Mitad superior", "上半屏", "Obere Hälfte", "Moitié supérieure", "Metà superiore", "Верхняя половина")
        case .bottomHalf: return tr ? "Alt Yarım" : loc(language, "Bottom Half", "Mitad inferior", "下半屏", "Untere Hälfte", "Moitié inférieure", "Metà inferiore", "Нижняя половина")
        case .topLeft: return tr ? "Sol Üst" : loc(language, "Top Left", "Superior izquierda", "左上角", "Oben links", "Haut gauche", "Alto a sinistra", "Верхний левый")
        case .topRight: return tr ? "Sağ Üst" : loc(language, "Top Right", "Superior derecha", "右上角", "Oben rechts", "Haut droite", "Alto a destra", "Верхний правый")
        case .bottomLeft: return tr ? "Sol Alt" : loc(language, "Bottom Left", "Inferior izquierda", "左下角", "Unten links", "Bas gauche", "Basso a sinistra", "Нижний левый")
        case .bottomRight: return tr ? "Sağ Alt" : loc(language, "Bottom Right", "Inferior derecha", "右下角", "Unten rechts", "Bas droite", "Basso a destra", "Нижний правый")
        case .maximize: return tr ? "Tam Ekran Sığdır" : loc(language, "Maximize", "Maximizar", "最大化", "Maximieren", "Agrandir", "Ingrandisci", "Развернуть")
        case .almostMaximize: return tr ? "Neredeyse Tam" : loc(language, "Almost Maximize", "Casi maximizar", "接近最大化", "Fast maximieren", "Presque agrandir", "Quasi ingrandisci", "Почти развернуть")
        case .maximizeHeight: return tr ? "Yüksekliği Tam Yap" : loc(language, "Maximize Height", "Maximizar altura", "最大高度", "Höhe maximieren", "Hauteur max", "Altezza max", "Макс. высота")
        case .larger: return tr ? "Büyüt" : loc(language, "Make Larger", "Agrandar", "放大", "Vergrößern", "Agrandir +", "Più grande", "Увеличить")
        case .smaller: return tr ? "Küçült" : loc(language, "Make Smaller", "Reducir", "缩小", "Verkleinern", "Réduire", "Più piccolo", "Уменьшить")
        case .center: return tr ? "Ortala" : loc(language, "Center", "Centrar", "居中", "Zentrieren", "Centrer", "Centra", "По центру")
        case .centerProminently: return tr ? "Öne Çıkan Orta" : loc(language, "Center Prominently", "Centrar destacado", "突出居中", "Hervorgehoben zentrieren", "Centrer large", "Centra grande", "Крупно по центру")
        case .restore: return tr ? "Önceki Boyuta Dön" : loc(language, "Restore", "Restaurar", "恢复", "Wiederherstellen", "Restaurer", "Ripristina", "Восстановить")
        case .nextDisplay: return tr ? "Sonraki Ekran" : loc(language, "Next Display", "Pantalla siguiente", "下一屏幕", "Nächster Bildschirm", "Écran suivant", "Schermo successivo", "Следующий экран")
        case .previousDisplay: return tr ? "Önceki Ekran" : loc(language, "Previous Display", "Pantalla anterior", "上一屏幕", "Vorheriger Bildschirm", "Écran précédent", "Schermo precedente", "Предыдущий экран")
        case .firstThird: return tr ? "İlk Üçte Bir" : loc(language, "First Third", "Primer tercio", "左三分之一", "Erstes Drittel", "Premier tiers", "Primo terzo", "Первая треть")
        case .centerThird: return tr ? "Orta Üçte Bir" : loc(language, "Center Third", "Tercio central", "中三分之一", "Mittleres Drittel", "Tiers central", "Terzo centrale", "Средняя треть")
        case .lastThird: return tr ? "Son Üçte Bir" : loc(language, "Last Third", "Último tercio", "右三分之一", "Letztes Drittel", "Dernier tiers", "Ultimo terzo", "Последняя треть")
        case .firstTwoThirds: return tr ? "İlk Üçte İki" : loc(language, "First Two Thirds", "Primeros dos tercios", "左三分之二", "Erste zwei Drittel", "Deux premiers tiers", "Primi due terzi", "Первые две трети")
        case .centerTwoThirds: return tr ? "Orta Üçte İki" : loc(language, "Center Two Thirds", "Dos tercios centrales", "中三分之二", "Mittlere zwei Drittel", "Deux tiers centraux", "Due terzi centrali", "Средние две трети")
        case .lastTwoThirds: return tr ? "Son Üçte İki" : loc(language, "Last Two Thirds", "Últimos dos tercios", "右三分之二", "Letzte zwei Drittel", "Deux derniers tiers", "Ultimi due terzi", "Последние две трети")
        case .firstFourth: return tr ? "1. Dörtte Bir" : loc(language, "First Fourth", "Primer cuarto", "第1列(1/4)", "Erstes Viertel", "1er quart", "Primo quarto", "1-я четверть")
        case .secondFourth: return tr ? "2. Dörtte Bir" : loc(language, "Second Fourth", "Segundo cuarto", "第2列(1/4)", "Zweites Viertel", "2e quart", "Secondo quarto", "2-я четверть")
        case .thirdFourth: return tr ? "3. Dörtte Bir" : loc(language, "Third Fourth", "Tercer cuarto", "第3列(1/4)", "Drittes Viertel", "3e quart", "Terzo quarto", "3-я четверть")
        case .lastFourth: return tr ? "4. Dörtte Bir" : loc(language, "Last Fourth", "Último cuarto", "第4列(1/4)", "Letztes Viertel", "Dernier quart", "Ultimo quarto", "4-я четверть")
        case .firstThreeFourths: return tr ? "İlk Dörtte Üç" : loc(language, "First Three Fourths", "Primeros tres cuartos", "左四分之三", "Erste drei Viertel", "Trois premiers quarts", "Primi tre quarti", "Первые три четверти")
        case .centerThreeFourths: return tr ? "Orta Dörtte Üç" : loc(language, "Center Three Fourths", "Tres cuartos centrales", "中四分之三", "Mittlere drei Viertel", "Trois quarts centraux", "Tre quarti centrali", "Средние три четверти")
        case .lastThreeFourths: return tr ? "Son Dörtte Üç" : loc(language, "Last Three Fourths", "Últimos tres cuartos", "右四分之三", "Letzte drei Viertel", "Trois derniers quarts", "Ultimi tre quarti", "Последние три четверти")
        case .topLeftSixth: return tr ? "Sol Üst (1/6)" : loc(language, "Top Left Sixth", "Sup. izq. (1/6)", "左上(1/6)", "Oben links (1/6)", "Haut gauche (1/6)", "Alto sx (1/6)", "Верх. лев. (1/6)")
        case .topCenterSixth: return tr ? "Üst Orta (1/6)" : loc(language, "Top Center Sixth", "Sup. centro (1/6)", "上中(1/6)", "Oben Mitte (1/6)", "Haut centre (1/6)", "Alto centro (1/6)", "Верх. центр (1/6)")
        case .topRightSixth: return tr ? "Sağ Üst (1/6)" : loc(language, "Top Right Sixth", "Sup. der. (1/6)", "右上(1/6)", "Oben rechts (1/6)", "Haut droite (1/6)", "Alto dx (1/6)", "Верх. прав. (1/6)")
        case .bottomLeftSixth: return tr ? "Sol Alt (1/6)" : loc(language, "Bottom Left Sixth", "Inf. izq. (1/6)", "左下(1/6)", "Unten links (1/6)", "Bas gauche (1/6)", "Basso sx (1/6)", "Нижн. лев. (1/6)")
        case .bottomCenterSixth: return tr ? "Alt Orta (1/6)" : loc(language, "Bottom Center Sixth", "Inf. centro (1/6)", "下中(1/6)", "Unten Mitte (1/6)", "Bas centre (1/6)", "Basso centro (1/6)", "Нижн. центр (1/6)")
        case .bottomRightSixth: return tr ? "Sağ Alt (1/6)" : loc(language, "Bottom Right Sixth", "Inf. der. (1/6)", "右下(1/6)", "Unten rechts (1/6)", "Bas droite (1/6)", "Basso dx (1/6)", "Нижн. прав. (1/6)")
        case .moveLeft: return tr ? "Sola Taşı" : loc(language, "Move Left", "Mover izquierda", "左移", "Nach links", "Déplacer à gauche", "Sposta a sinistra", "Влево")
        case .moveRight: return tr ? "Sağa Taşı" : loc(language, "Move Right", "Mover derecha", "右移", "Nach rechts", "Déplacer à droite", "Sposta a destra", "Вправо")
        case .moveUp: return tr ? "Yukarı Taşı" : loc(language, "Move Up", "Mover arriba", "上移", "Nach oben", "Déplacer en haut", "Sposta in alto", "Вверх")
        case .moveDown: return tr ? "Aşağı Taşı" : loc(language, "Move Down", "Mover abajo", "下移", "Nach unten", "Déplacer en bas", "Sposta in basso", "Вниз")
        case .tileAll: return tr ? "Tüm Pencereleri Döşe" : loc(language, "Tile All Windows", "Mosaico de ventanas", "平铺所有窗口", "Alle Fenster kacheln", "Mosaïque globale", "Affianca tutte", "Разложить все окна")
        case .tileActiveApp: return tr ? "Etkin Uygulamayı Döşe" : loc(language, "Tile Active App", "Mosaico app activa", "平铺当前应用", "Aktive App kacheln", "Mosaïque app active", "Affianca app attiva", "Разложить активное")
        case .tileRows: return tr ? "Satırlara Döşe" : loc(language, "Tile Rows", "Mosaico en filas", "按行平铺", "In Zeilen kacheln", "Mosaïque en lignes", "Affianca in righe", "По строкам")
        case .tileColumns: return tr ? "Sütunlara Döşe" : loc(language, "Tile Columns", "Mosaico en columnas", "按列平铺", "In Spalten kacheln", "Mosaïque en colonnes", "Affianca in colonne", "По столбцам")
        case .cascadeAll: return tr ? "Tümünü Basamakla" : loc(language, "Cascade All", "Cascada total", "层叠所有窗口", "Alle kaskadieren", "Cascade globale", "A cascata tutte", "Каскадом все")
        case .cascadeActiveApp: return tr ? "Etkin Uygulamayı Basamakla" : loc(language, "Cascade Active App", "Cascada app activa", "层叠当前应用", "Aktive App kaskadieren", "Cascade app active", "A cascata attiva", "Каскадом активное")
        case .reverseAll: return tr ? "Tüm Düzeni Tersine Çevir" : loc(language, "Reverse All", "Invertir todo", "反转布局", "Alle umkehren", "Tout inverser", "Inverti tutte", "Отразить все")
        case .stackAll: return tr ? "Tüm Pencereleri Yığ" : loc(language, "Stack All Windows", "Apilar ventanas", "堆叠所有窗口", "Alle stapeln", "Tout empiler", "Impila tutte", "Сложить все в стопку")
        case .cycleStackedWindows: return tr ? "Yığındaki Sonraki" : loc(language, "Cycle Stacked Windows", "Alternar apiladas", "切换堆叠窗口", "Stapel wechseln", "Changer fenêtre empilée", "Cicla impilate", "След. в стопке")
        case .cycleStackedWindowsBackward: return tr ? "Yığındaki Önceki" : loc(language, "Cycle Stacked Backward", "Apilada anterior", "反向切换堆叠", "Stapel rückwärts", "Empilée précédente", "Impilata prec.", "Пред. в стопке")
        case .largerWidth: return tr ? "Genişliği Artır" : loc(language, "Larger Width", "Más ancho", "加宽", "Breiter", "Plus large", "Più largo", "Шире")
        case .smallerWidth: return tr ? "Genişliği Azalt" : loc(language, "Smaller Width", "Menos ancho", "变窄", "Schmaler", "Moins large", "Più stretto", "Уже")
        case .largerHeight: return tr ? "Yüksekliği Artır" : loc(language, "Larger Height", "Más alto", "加高", "Höher", "Plus haut", "Più alto", "Выше")
        case .smallerHeight: return tr ? "Yüksekliği Azalt" : loc(language, "Smaller Height", "Menos alto", "变矮", "Niedriger", "Moins haut", "Più basso", "Ниже")
        case .doubleHeightUp: return tr ? "Yüksekliği 2x (Yukarı)" : "Double Height Up"
        case .doubleHeightDown: return tr ? "Yüksekliği 2x (Aşağı)" : "Double Height Down"
        case .doubleWidthLeft: return tr ? "Genişliği 2x (Sola)" : "Double Width Left"
        case .doubleWidthRight: return tr ? "Genişliği 2x (Sağa)" : "Double Width Right"
        case .halveHeightUp: return tr ? "Yüksekliği 1/2 (Üst)" : "Halve Height Up"
        case .halveHeightDown: return tr ? "Yüksekliği 1/2 (Alt)" : "Halve Height Down"
        case .halveWidthLeft: return tr ? "Genişliği 1/2 (Sol)" : "Halve Width Left"
        case .halveWidthRight: return tr ? "Genişliği 1/2 (Sağ)" : "Halve Width Right"
        case .leftTodo: return tr ? "Sol Todo Kenarlığı" : loc(language, "Left Todo Lane", "Todo izquierda", "左侧待办栏", "Todo links", "Todo gauche", "Todo sinistra", "Todo слева")
        case .rightTodo: return tr ? "Sağ Todo Kenarlığı" : loc(language, "Right Todo Lane", "Todo derecha", "右侧待办栏", "Todo rechts", "Todo droite", "Todo destra", "Todo справа")
        case .topVerticalThird: return tr ? "Üst Dikey 1/3" : "Top Vertical Third"
        case .middleVerticalThird: return tr ? "Orta Dikey 1/3" : "Middle Vertical Third"
        case .bottomVerticalThird: return tr ? "Alt Dikey 1/3" : "Bottom Vertical Third"
        case .topVerticalTwoThirds: return tr ? "Üst Dikey 2/3" : "Top Vertical Two Thirds"
        case .bottomVerticalTwoThirds: return tr ? "Alt Dikey 2/3" : "Bottom Vertical Two Thirds"
        case .topLeftThird: return tr ? "Sol Üst (1/3)" : "Top Left Third"
        case .topRightThird: return tr ? "Sağ Üst (1/3)" : "Top Right Third"
        case .bottomLeftThird: return tr ? "Sol Alt (1/3)" : "Bottom Left Third"
        case .bottomRightThird: return tr ? "Sağ Alt (1/3)" : "Bottom Right Third"
        default:
            if let idx = action.displayIndex {
                return tr ? "Ekran \(idx + 1)" : "Display \(idx + 1)"
            }
            return prettyFallback(action.rawValue)
        }
    }

    private static func prettyFallback(_ raw: String) -> String {
        var out = ""
        for ch in raw {
            if ch.isUppercase { out += " " }
            out.append(ch)
        }
        return out.prefix(1).uppercased() + out.dropFirst()
    }

    private static func loc(_ lang: AppLanguage, _ en: String, _ es: String, _ zh: String, _ de: String, _ fr: String, _ it: String, _ ru: String) -> String {
        switch lang {
        case .turkish, .english: return en
        case .spanish: return es
        case .simplifiedChinese: return zh
        case .german: return de
        case .french: return fr
        case .italian: return it
        case .russian: return ru
        }
    }

    private static func turkish(_ key: WindowManagerStringKey) -> String {
        switch key {
        case .workspaceTitle: return "Pencere Yöneticisi"
        case .workspaceSubtitle: return "Klavye kısayolları, kenara yaslama, çoklu pencere döşeme ve canlı önizleme."
        case .enableToggle: return "Pencere Yöneticisini Etkinleştir"
        case .simulateFootprint: return "Önizlemeyi Simüle Et"
        case .statusActive: return "Etkin"
        case .statusOff: return "Kapalı"
        case .statusPaused: return "Duraklatıldı"
        case .statusSetupNeeded: return "İzin Gerekli"
        case .subtabShortcuts: return "Kısayollar"
        case .subtabSnapAreas: return "Yakalama Alanları"
        case .subtabBehavior: return "Davranış"
        case .subtabAppsAndPresets: return "Uygulamalar"
        case .presetStandard: return "Standart (⌃⌥)"
        case .presetClassic: return "Klasik (⌥⌘)"
        case .presetClearAll: return "Tümünü Temizle"
        case .searchPlaceholder: return "Aksiyon ara…"
        case .livePreviewStageTitle: return "Canlı Yerleşim Simülatörü"
        case .livePreviewStageHint: return "Bir aksiyonun üzerine gelin veya tıklayın; boşluk ve bölünme oranları anlık gösterilir."
        case .replayCycleButton: return "Döngüyü Oynat"
        case .shortcutUnassigned: return "Atanmadı"
        case .tierStandard: return "Standart"
        case .tierMore: return "Daha Fazla"
        case .tierExtra: return "Ekstra Izgaralar"
        case .dragSimulatorTitle: return "Etkileşimli Sürükle-Yakala Simülatörü"
        case .dragSimulatorHint: return "Pencereyi ekran kenarlarına veya köşelerine sürükleyip canlı buzlu cam önizlemesini deneyin."
        case .dragSimulatorReset: return "Sıfırla"
        case .snapByDragging: return "Sürükleyerek kenara yasla"
        case .unsnapRestore: return "Ayrıldığında eski boyuta döndür"
        case .unsnapRestoreSizeChange: return "Büyüt/Küçült sonrası da geri yükle"
        case .snapBeforeEdges: return "Kenara varmadan yakala"
        case .hapticFeedback: return "Dokunsal geri bildirim"
        case .animateFootprint: return "Önizleme alanını animasyonla geçir"
        case .footprintStyle: return "Önizleme stili"
        case .styleLiquidGlass: return "Liquid Glass"
        case .styleFrosted: return "Buzlu Cam"
        case .styleSolid: return "Düz Renk"
        case .footprintAppearance: return "Görünüm"
        case .appearanceSystem: return "Sistemi İzle"
        case .appearanceLight: return "Açık"
        case .appearanceDark: return "Koyu"
        case .footprintOpacity: return "Opaklık"
        case .footprintBorder: return "Kenarlık kalınlığı"
        case .preventMissionControlDrag: return "Sürüklerken Mission Control tetiklenmesini engelle"
        case .landscapeSnapAreas: return "Yatay Ekran Yakalama Alanları"
        case .portraitSnapAreas: return "Dikey Ekran Yakalama Alanları"
        case .snapAreaNone: return "Kapalı"
        case .snapZoneLabel: return "Bölge"
        case .compoundLeftTopBottomHalf: return "Sol yarım, köşelerde üst/alt çeyrek"
        case .compoundRightTopBottomHalf: return "Sağ yarım, köşelerde üst/alt çeyrek"
        case .compoundThirds: return "Üçte birler, merkeze doğru üçte iki"
        case .compoundPortraitThirdsSide: return "Üçte birler (dikey kenar)"
        case .compoundHalves: return "Sol veya sağ yarım"
        case .compoundTopSixths: return "Köşelerden üst altılı; ortada tam"
        case .compoundBottomSixths: return "Köşelerden alt altılı; ortada üçlü"
        case .compoundFourths: return "Dörtlü sütunlar"
        case .compoundPortraitTopBottomHalves: return "Üst / alt yarım"
        case .compoundTopEighths: return "Köşelerden üst sekizli; ortada tam"
        case .compoundBottomEighths: return "Köşelerden alt sekizli; ortada üçlü"
        case .repeatedCommandsTitle: return "Tekrarlanan Komutlar"
        case .repeatResize: return "Boyut döngüsü (1/2 → 2/3 → 1/3)"
        case .repeatAcrossMonitor: return "Sonraki ekrana taşı"
        case .repeatNone: return "Hiçbir şey yapma"
        case .repeatAcrossAndResize: return "Önce boyut döngüsü, sonra sonraki ekran"
        case .cornerCycleExpand: return "Köşe döngüsü genişleme yönü"
        case .expandHorizontal: return "Yatay"
        case .expandVertical: return "Dikey"
        case .expandOrientation: return "Ekran yönüne göre"
        case .cooperativeCornerResize: return "Bitişik pencereyi birlikte boyutlandır"
        case .windowGapsTitle: return "Pencere Boşlukları"
        case .skipTopGap: return "Üst kenara yaslanınca üst boşluğu kaldır"
        case .maximizeSettingsTitle: return "Tam Ekran ve Başlık Çubuğu"
        case .doubleClickTitleBar: return "Başlık çubuğuna çift tıkla büyüt/geri al"
        case .repeatedMaximizeRestores: return "İkinci tam ekran komutu eski boyuta döner"
        case .greenButtonMaximizes: return "Yeşil buton tam ekran yerine pencereyi büyütür"
        case .acrossDisplaysTitle: return "Çoklu Ekran"
        case .useCursorScreen: return "İmlecin bulunduğu ekranı kullan"
        case .moveCursorAcrossDisplays: return "Pencereyle birlikte imleci taşı"
        case .preserveMaximizeAcrossDisplays: return "Ekran değiştirince tam ekran durumunu koru"
        case .centerAcrossDisplays: return "Ekran değiştirince ortala"
        case .stackedWindowsTitle: return "Yığılmış Pencereler ve Rozet"
        case .cyclingOverlapOffset: return "Üst üste binmede küçük kaydırma bırak"
        case .stackSameSizeOnly: return "Yalnızca aynı boyuttaki pencereleri yığ"
        case .stackBadgeEnabled: return "Sol üst köşeye gelince yığın listesini göster"
        case .stackBadgeToggleShortcut: return "Yığın listesi kısayolu"
        case .sideSplitRatioTitle: return "Yan Bölünme Oranları"
        case .horizontalSplit: return "Yatay (Sol / Sağ, %)"
        case .verticalSplit: return "Dikey (Üst / Alt, %)"
        case .customRatio: return "Özel"
        case .todoModeTitle: return "Todo Modu"
        case .todoEnabled: return "Todo Modunu etkinleştir"
        case .todoAppLabel: return "Sabitlenecek uygulama"
        case .todoUseFrontmost: return "Öndeki Uygulamayı Seç"
        case .todoWidthLabel: return "Kenarlık genişliği"
        case .todoSideLabel: return "Taraf"
        case .todoSideLeft: return "Sol"
        case .todoSideRight: return "Sağ"
        case .todoToggleShortcut: return "Todo Aç/Kapat"
        case .todoReflowShortcut: return "Todo Yeniden Yerleştir"
        case .layoutHelperTitle: return "Yerleşim Yardımcısı"
        case .layoutHelperEnabled: return "Yaslama sonrası boş alana yan pencere öner"
        case .layoutHelperKeyboard: return "Klavye kısayollarında da göster"
        case .layoutHelperDenseGrids: return "8'li, 9'lu, 12'li ve 16'lı ızgaraları dahil et"
        case .layoutHelperEnableThumbnails: return "Pencere Küçük Resimlerini Aç…"
        case .layoutHelperThumbnailsHint: return "Küçük resimler için isteğe bağlı Ekran Kaydı izni gerekir; izin olmadan simge ve başlıklar çalışır."
        case .layoutHelperDemoCaption: return "Bir pencereyi sola yasla, kalan sağ alana komşu pencereyi tek tıkla yerleştir."
        case .layoutHelperStageManagerWarning: return "Stage Manager açıkken Yerleşim Yardımcısı kullanılamaz."
        case .stageManagerTitle: return "Stage Manager"
        case .stageManagerReserve: return "Son uygulamalar alanı"
        case .extrasTitle: return "Ek Ayarlar"
        case .animateWindows: return "Pencere geçişlerini yumuşak animasyonla yap"
        case .halvesPreserveOtherAxis: return "Yarım aksiyonlarda diğer eksen boyutunu koru"
        case .fitBesideSnapped: return "Yaslanmış pencerenin yanındaki kalan boşluğu doldur"
        case .showMinSizeWarning: return "Pencere yeterince küçülemezse uyarı göster"
        case .showExtraInMenu: return "Menü çubuğunda ekstra boyutları göster"
        case .mouseUnderCursor: return "Fare kısayolları imleç altındaki pencereyi hedeflesin"
        case .combinedDisplayMode: return "Çoklu ekranları tek ekran gibi ele al"
        case .widthStepLabel: return "Genişlik / taşıma adımı (px)"
        case .gridRowsLabel: return "Izgara satır sayısı"
        case .gridColumnsLabel: return "Izgara sütun sayısı"
        case .almostMaximizeSize: return "Neredeyse tam boyut oranı (%)"
        case .ignoredAppsTitle: return "Yoksayılan Uygulamalar"
        case .ignoredAppsEmpty: return "Yoksayılan uygulama yok."
        case .addIgnoredApp: return "Uygulama Ekle"
        case .ignoreDragSnapToo: return "Bu uygulamalarda sürükle-yakalamayı da kapat"
        case .allowAnyShortcut: return "Genişletilmiş kısayol kombinasyonlarına izin ver"
        case .importExportTitle: return "Yedekleme ve Ön Ayarlar"
        case .importButton: return "İçe Aktar…"
        case .exportButton: return "Dışa Aktar…"
        case .restoreDefaultsButton: return "Varsayılanları Geri Yükle"
        case .previewCoordinationNote: return "Önizleme > Hareketler ve Yakalama içindeki Modifier+Sürükle özelliği ayrı tutulur; aktifken sürükle-yakalama otomatik olarak bekler."
        case .minSizeWarningToast: return "Bu pencere daha fazla küçültülemiyor."
        case .menuSubmenuTitle: return "Pencere Yöneticisi"
        case .menuIgnoreApp: return "%@ için Yoksay"
        case .menuUnignoreApp: return "%@ Yoksaymayı Kaldır"
        case .menuTodoToggle: return "Todo Modunu Aç / Kapat"
        case .menuTodoReflow: return "Todo Düzenini Yenile"
        case .menuTodoSetApp: return "%@ Uygulamasını Todo Yap"
        case .menuLayoutHelperDismiss: return "Yerleşim Yardımcısını Kapat"
        }
    }

    private static func english(_ key: WindowManagerStringKey) -> String {
        switch key {
        case .workspaceTitle: return "Window Manager"
        case .workspaceSubtitle: return "Keyboard shortcuts, edge snapping, multi-window tiling, and live previews."
        case .enableToggle: return "Enable Window Manager"
        case .simulateFootprint: return "Simulate Preview"
        case .statusActive: return "Active"
        case .statusOff: return "Off"
        case .statusPaused: return "Paused"
        case .statusSetupNeeded: return "Setup Needed"
        case .subtabShortcuts: return "Shortcuts"
        case .subtabSnapAreas: return "Snap Areas"
        case .subtabBehavior: return "Behavior"
        case .subtabAppsAndPresets: return "Apps"
        case .presetStandard: return "Standard (⌃⌥)"
        case .presetClassic: return "Classic (⌥⌘)"
        case .presetClearAll: return "Clear All"
        case .searchPlaceholder: return "Search actions…"
        case .livePreviewStageTitle: return "Live Layout Simulator"
        case .livePreviewStageHint: return "Hover or click any action to preview its geometry, gaps, and split ratio."
        case .replayCycleButton: return "Replay Cycle"
        case .shortcutUnassigned: return "Unassigned"
        case .tierStandard: return "Standard"
        case .tierMore: return "More"
        case .tierExtra: return "Extra Grids"
        case .dragSimulatorTitle: return "Interactive Drag-to-Snap Simulator"
        case .dragSimulatorHint: return "Drag the window to edges or corners to test the frosted glass footprint preview."
        case .dragSimulatorReset: return "Reset"
        case .snapByDragging: return "Snap windows by dragging"
        case .unsnapRestore: return "Restore window size when unsnapped"
        case .unsnapRestoreSizeChange: return "Also restore after Larger or Smaller"
        case .snapBeforeEdges: return "Snap before reaching screen edges"
        case .hapticFeedback: return "Haptic feedback on snap"
        case .animateFootprint: return "Animate preview transitions"
        case .footprintStyle: return "Preview style"
        case .styleLiquidGlass: return "Liquid Glass"
        case .styleFrosted: return "Frosted Blur"
        case .styleSolid: return "Solid Tint"
        case .footprintAppearance: return "Appearance"
        case .appearanceSystem: return "Follow System"
        case .appearanceLight: return "Light"
        case .appearanceDark: return "Dark"
        case .footprintOpacity: return "Opacity"
        case .footprintBorder: return "Border width"
        case .preventMissionControlDrag: return "Prevent Mission Control while dragging"
        case .landscapeSnapAreas: return "Landscape Snap Areas"
        case .portraitSnapAreas: return "Portrait Snap Areas"
        case .snapAreaNone: return "Off"
        case .snapZoneLabel: return "Zone"
        case .compoundLeftTopBottomHalf: return "Left half, quarters near corners"
        case .compoundRightTopBottomHalf: return "Right half, quarters near corners"
        case .compoundThirds: return "Thirds, two thirds toward center"
        case .compoundPortraitThirdsSide: return "Thirds (portrait side)"
        case .compoundHalves: return "Left or right half"
        case .compoundTopSixths: return "Top sixths from corners; maximize"
        case .compoundBottomSixths: return "Bottom sixths from corners; thirds"
        case .compoundFourths: return "Fourth columns"
        case .compoundPortraitTopBottomHalves: return "Top / bottom halves"
        case .compoundTopEighths: return "Top eighths from corners; maximize"
        case .compoundBottomEighths: return "Bottom eighths from corners; thirds"
        case .repeatedCommandsTitle: return "Repeated Commands"
        case .repeatResize: return "Cycle sizes (1/2 → 2/3 → 1/3)"
        case .repeatAcrossMonitor: return "Move across displays"
        case .repeatNone: return "Do nothing"
        case .repeatAcrossAndResize: return "Cycle sizes, then next display"
        case .cornerCycleExpand: return "Corner cycle expansion"
        case .expandHorizontal: return "Horizontally"
        case .expandVertical: return "Vertically"
        case .expandOrientation: return "By display orientation"
        case .cooperativeCornerResize: return "Resize adjacent windows together"
        case .windowGapsTitle: return "Window Gaps"
        case .skipTopGap: return "Remove top gap at top edge"
        case .maximizeSettingsTitle: return "Maximize & Title Bar"
        case .doubleClickTitleBar: return "Double-click title bar to maximize/restore"
        case .repeatedMaximizeRestores: return "Repeated maximize restores previous frame"
        case .greenButtonMaximizes: return "Green button maximizes instead of Full Screen"
        case .acrossDisplaysTitle: return "Across Displays"
        case .useCursorScreen: return "Use display containing cursor"
        case .moveCursorAcrossDisplays: return "Move cursor along with window"
        case .preserveMaximizeAcrossDisplays: return "Preserve maximize state across displays"
        case .centerAcrossDisplays: return "Center windows when moving displays"
        case .stackedWindowsTitle: return "Stacked Windows & Badge"
        case .cyclingOverlapOffset: return "Offset window position on overlap"
        case .stackSameSizeOnly: return "Only stack windows of the same size"
        case .stackBadgeEnabled: return "Show stacked window list on hover"
        case .stackBadgeToggleShortcut: return "Toggle window list shortcut"
        case .sideSplitRatioTitle: return "Side Split Ratios"
        case .horizontalSplit: return "Horizontal (L/R, %)"
        case .verticalSplit: return "Vertical (T/B, %)"
        case .customRatio: return "Custom"
        case .todoModeTitle: return "Todo Mode"
        case .todoEnabled: return "Enable Todo Mode"
        case .todoAppLabel: return "Pinned app"
        case .todoUseFrontmost: return "Use Frontmost App"
        case .todoWidthLabel: return "Sidebar width"
        case .todoSideLabel: return "Side"
        case .todoSideLeft: return "Left"
        case .todoSideRight: return "Right"
        case .todoToggleShortcut: return "Toggle Todo"
        case .todoReflowShortcut: return "Reflow Todo"
        case .layoutHelperTitle: return "Layout Helper"
        case .layoutHelperEnabled: return "Suggest a neighbor window after snapping"
        case .layoutHelperKeyboard: return "Also show for keyboard shortcuts"
        case .layoutHelperDenseGrids: return "Include eighths, ninths, twelfths & sixteenths"
        case .layoutHelperEnableThumbnails: return "Enable Window Thumbnails…"
        case .layoutHelperThumbnailsHint: return "Thumbnails optionally use Screen Recording; icons and titles work without it."
        case .layoutHelperDemoCaption: return "Snap a window left, then pick its neighbor to fill the remaining side."
        case .layoutHelperStageManagerWarning: return "Layout Helper is unavailable while Stage Manager is on."
        case .stageManagerTitle: return "Stage Manager"
        case .stageManagerReserve: return "Recent apps area"
        case .extrasTitle: return "Extras"
        case .animateWindows: return "Animate window frame transitions"
        case .halvesPreserveOtherAxis: return "Preserve opposite axis on half actions"
        case .fitBesideSnapped: return "Fit remaining space beside snapped windows"
        case .showMinSizeWarning: return "Warn when a window cannot shrink enough"
        case .showExtraInMenu: return "Show extra sizes in menu bar"
        case .mouseUnderCursor: return "Mouse button shortcuts target window under cursor"
        case .combinedDisplayMode: return "Treat multiple displays as one"
        case .widthStepLabel: return "Width / move step (px)"
        case .gridRowsLabel: return "Tile grid rows"
        case .gridColumnsLabel: return "Tile grid columns"
        case .almostMaximizeSize: return "Almost maximize ratio (%)"
        case .ignoredAppsTitle: return "Ignored Apps"
        case .ignoredAppsEmpty: return "No ignored apps yet."
        case .addIgnoredApp: return "Add App"
        case .ignoreDragSnapToo: return "Also disable drag-to-snap for ignored apps"
        case .allowAnyShortcut: return "Allow extended shortcut combinations"
        case .importExportTitle: return "Backup & Presets"
        case .importButton: return "Import…"
        case .exportButton: return "Export…"
        case .restoreDefaultsButton: return "Restore Defaults"
        case .previewCoordinationNote: return "Modifier+Drag inside Preview > Gestures & Snap remains separate; drag-to-snap pauses while it is active."
        case .minSizeWarningToast: return "This window cannot be resized smaller."
        case .menuSubmenuTitle: return "Window Manager"
        case .menuIgnoreApp: return "Ignore %@"
        case .menuUnignoreApp: return "Stop Ignoring %@"
        case .menuTodoToggle: return "Toggle Todo Mode"
        case .menuTodoReflow: return "Reflow Todo Layout"
        case .menuTodoSetApp: return "Use %@ as Todo App"
        case .menuLayoutHelperDismiss: return "Dismiss Layout Helper"
        }
    }

    private static func spanish(_ key: WindowManagerStringKey) -> String {
        switch key {
        case .workspaceTitle: return "Gestor de ventanas"
        case .workspaceSubtitle: return "Atajos, ajuste a bordes, mosaico multiventana y vista previa en vivo."
        case .enableToggle: return "Activar Gestor de ventanas"
        case .simulateFootprint: return "Simular vista previa"
        case .subtabShortcuts: return "Atajos"
        case .subtabSnapAreas: return "Zonas de ajuste"
        case .subtabBehavior: return "Comportamiento"
        case .subtabAppsAndPresets: return "Aplicaciones"
        case .presetStandard: return "Estándar (⌃⌥)"
        case .presetClassic: return "Clásico (⌥⌘)"
        case .presetClearAll: return "Borrar todo"
        case .menuSubmenuTitle: return "Gestor de ventanas"
        case .menuIgnoreApp: return "Ignorar %@"
        case .menuUnignoreApp: return "Dejar de ignorar %@"
        case .statusActive: return "Activo"
        case .statusOff: return "Apagado"
        case .statusPaused: return "En pausa"
        case .statusSetupNeeded: return "Permiso requerido"
        default: return english(key)
        }
    }

    private static func chinese(_ key: WindowManagerStringKey) -> String {
        switch key {
        case .workspaceTitle: return "窗口管理"
        case .workspaceSubtitle: return "键盘快捷键、边缘贴靠、多窗口平铺与实时预览。"
        case .enableToggle: return "启用窗口管理"
        case .simulateFootprint: return "模拟预览"
        case .subtabShortcuts: return "快捷键"
        case .subtabSnapAreas: return "贴靠区域"
        case .subtabBehavior: return "行为"
        case .subtabAppsAndPresets: return "应用"
        case .presetStandard: return "标准 (⌃⌥)"
        case .presetClassic: return "经典 (⌥⌘)"
        case .presetClearAll: return "全部清除"
        case .menuSubmenuTitle: return "窗口管理"
        case .menuIgnoreApp: return "忽略 %@"
        case .menuUnignoreApp: return "取消忽略 %@"
        case .statusActive: return "已启用"
        case .statusOff: return "关闭"
        case .statusPaused: return "已暂停"
        case .statusSetupNeeded: return "需要权限"
        default: return english(key)
        }
    }

    private static func german(_ key: WindowManagerStringKey) -> String {
        switch key {
        case .workspaceTitle: return "Fensterverwaltung"
        case .workspaceSubtitle: return "Tastenkürzel, Einrasten an Rändern, Kachelung und Live-Vorschau."
        case .enableToggle: return "Fensterverwaltung aktivieren"
        case .simulateFootprint: return "Vorschau simulieren"
        case .subtabShortcuts: return "Kürzel"
        case .subtabSnapAreas: return "Einrastzonen"
        case .subtabBehavior: return "Verhalten"
        case .subtabAppsAndPresets: return "Apps"
        case .presetStandard: return "Standard (⌃⌥)"
        case .presetClassic: return "Klassisch (⌥⌘)"
        case .presetClearAll: return "Alle löschen"
        case .menuSubmenuTitle: return "Fensterverwaltung"
        case .menuIgnoreApp: return "%@ ignorieren"
        case .menuUnignoreApp: return "%@ nicht mehr ignorieren"
        case .statusActive: return "Aktiv"
        case .statusOff: return "Aus"
        case .statusPaused: return "Pausiert"
        case .statusSetupNeeded: return "Zugriff nötig"
        default: return english(key)
        }
    }

    private static func french(_ key: WindowManagerStringKey) -> String {
        switch key {
        case .workspaceTitle: return "Gestionnaire de fenêtres"
        case .workspaceSubtitle: return "Raccourcis, aimantation aux bords, mosaïque et aperçu en direct."
        case .enableToggle: return "Activer le gestionnaire"
        case .simulateFootprint: return "Simuler l'aperçu"
        case .subtabShortcuts: return "Raccourcis"
        case .subtabSnapAreas: return "Zones d'ancrage"
        case .subtabBehavior: return "Comportement"
        case .subtabAppsAndPresets: return "Apps"
        case .presetStandard: return "Standard (⌃⌥)"
        case .presetClassic: return "Classique (⌥⌘)"
        case .presetClearAll: return "Tout effacer"
        case .menuSubmenuTitle: return "Gestionnaire de fenêtres"
        case .menuIgnoreApp: return "Ignorer %@"
        case .menuUnignoreApp: return "Ne plus ignorer %@"
        case .statusActive: return "Actif"
        case .statusOff: return "Désactivé"
        case .statusPaused: return "En pause"
        case .statusSetupNeeded: return "Autorisation requise"
        default: return english(key)
        }
    }

    private static func italian(_ key: WindowManagerStringKey) -> String {
        switch key {
        case .workspaceTitle: return "Gestione finestre"
        case .workspaceSubtitle: return "Scorciatoie, aggancio ai bordi, affiancamento e anteprima dal vivo."
        case .enableToggle: return "Attiva Gestione finestre"
        case .simulateFootprint: return "Simula anteprima"
        case .subtabShortcuts: return "Scorciatoie"
        case .subtabSnapAreas: return "Zone di aggancio"
        case .subtabBehavior: return "Comportamento"
        case .subtabAppsAndPresets: return "App"
        case .presetStandard: return "Standard (⌃⌥)"
        case .presetClassic: return "Classico (⌥⌘)"
        case .presetClearAll: return "Cancella tutto"
        case .menuSubmenuTitle: return "Gestione finestre"
        case .menuIgnoreApp: return "Ignora %@"
        case .menuUnignoreApp: return "Smetti di ignorare %@"
        case .statusActive: return "Attivo"
        case .statusOff: return "Spento"
        case .statusPaused: return "In pausa"
        case .statusSetupNeeded: return "Permesso richiesto"
        default: return english(key)
        }
    }

    private static func russian(_ key: WindowManagerStringKey) -> String {
        switch key {
        case .workspaceTitle: return "Оконный менеджер"
        case .workspaceSubtitle: return "Клавиши, привязка к краям, сетка окон и живой предпросмотр."
        case .enableToggle: return "Включить Оконный менеджер"
        case .simulateFootprint: return "Тест предпросмотра"
        case .subtabShortcuts: return "Клавиши"
        case .subtabSnapAreas: return "Зоны привязки"
        case .subtabBehavior: return "Поведение"
        case .subtabAppsAndPresets: return "Приложения"
        case .presetStandard: return "Стандарт (⌃⌥)"
        case .presetClassic: return "Классика (⌥⌘)"
        case .presetClearAll: return "Очистить всё"
        case .menuSubmenuTitle: return "Оконный менеджер"
        case .menuIgnoreApp: return "Игнорировать %@"
        case .menuUnignoreApp: return "Не игнорировать %@"
        case .statusActive: return "Активно"
        case .statusOff: return "Выкл."
        case .statusPaused: return "Пауза"
        case .statusSetupNeeded: return "Нужен доступ"
        default: return english(key)
        }
    }
}
