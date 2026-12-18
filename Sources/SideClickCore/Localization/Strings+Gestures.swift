import Foundation

/// Phase 2 Gestures, Auto-Scroll, Drag-to-Scroll, and Smooth Spaces Switching localization keys.
/// Kept self-contained in `Strings+Gestures.swift` for parallel-lane merge safety.
public enum GesturesStringKey: String, CaseIterable, Sendable {
    // Gestures Tab & General Controls
    case tabTitle
    case tabSubtitle
    case enableGesturesTitle
    case enableGesturesSubtitle
    case triggerButtonLabel
    case sectorModeLabel
    case sectorModeFourWay
    case sectorModeEightWay
    case directionActionsTitle
    case unassignedAction

    // 8-Way Directions
    case directionUp
    case directionUpRight
    case directionRight
    case directionDownRight
    case directionDown
    case directionDownLeft
    case directionLeft
    case directionUpLeft

    // Wheel Combos While Holding
    case wheelCombosTitle
    case wheelUpTitle
    case wheelDownTitle
    case wheelComboSubtitle

    // Visual Feedback & Movement Threshold
    case showCompassHUDTitle
    case showCompassHUDSubtitle
    case showMotionTrailTitle
    case showMotionTrailSubtitle
    case movementThresholdTitle
    case movementThresholdSubtitle
    case movementThresholdAccessibilityHint
    case pointsUnit

    // Presets
    case presetsSectionTitle
    case applyPresetButton
    case spacesPresetTitle
    case spacesPresetSubtitle
    case browserPresetTitle
    case browserPresetSubtitle

    // Auto-Scroll (US-4.3)
    case autoScrollTitle
    case autoScrollSubtitle
    case autoScrollEnableTitle
    case autoScrollTriggerButtonLabel
    case autoScrollSensitivityTitle
    case autoScrollSensitivityAccessibilityHint
    case autoScrollActiveIndicator

    // Drag-to-Scroll (US-4.4)
    case dragScrollTitle
    case dragScrollSubtitle
    case dragScrollEnableTitle
    case dragScrollTriggerButtonLabel
    case dragScrollInvertTitle
    case dragScrollSpeedTitle

    // Smooth Spaces Switching (US-4.5)
    case smoothSpacesTitle
    case smoothSpacesSubtitle
    case smoothSpacesEnableTitle
    case smoothSpacesReduceMotionHint

    // Reset to Defaults
    case resetToDefaultsTitle
    case resetToDefaultsAccessibilityLabel
    case resetToDefaultsAccessibilityHint
}

/// 8-language (`en`, `tr`, `es`, `zh-Hans`, `de`, `fr`, `it`, `ru`) jargon-free copy
/// for Phase 2 Mouse Gestures, Auto-Scroll, Drag-to-Scroll, and Smooth Spaces Switching.
public enum GesturesStrings: Sendable {
    public static func text(
        _ key: GesturesStringKey,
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

    /// Formats a movement threshold value in points for VoiceOver and slider readouts.
    public static func movementThresholdValue(
        _ points: Int,
        language: AppLanguage = AppLanguage.current
    ) -> String {
        "\(points) \(text(.pointsUnit, language: language))"
    }

    private static func english(_ key: GesturesStringKey) -> String {
        switch key {
        case .tabTitle:
            return "Gestures"
        case .tabSubtitle:
            return "Hold a mouse button and move in any direction to run shortcuts, switch Spaces, or scroll smoothly."
        case .enableGesturesTitle:
            return "Enable Mouse Gestures"
        case .enableGesturesSubtitle:
            return "Hold your chosen mouse button and move past the threshold to trigger a directional action."
        case .triggerButtonLabel:
            return "Trigger Button"
        case .sectorModeLabel:
            return "Direction Layout"
        case .sectorModeFourWay:
            return "4-Way"
        case .sectorModeEightWay:
            return "8-Way"
        case .directionActionsTitle:
            return "Directional Actions"
        case .unassignedAction:
            return "None"

        case .directionUp:
            return "Up"
        case .directionUpRight:
            return "Up-Right"
        case .directionRight:
            return "Right"
        case .directionDownRight:
            return "Down-Right"
        case .directionDown:
            return "Down"
        case .directionDownLeft:
            return "Down-Left"
        case .directionLeft:
            return "Left"
        case .directionUpLeft:
            return "Up-Left"

        case .wheelCombosTitle:
            return "Wheel Combos"
        case .wheelUpTitle:
            return "Hold + Wheel Up"
        case .wheelDownTitle:
            return "Hold + Wheel Down"
        case .wheelComboSubtitle:
            return "Roll the scroll wheel while holding the gesture button to run a quick action."

        case .showCompassHUDTitle:
            return "Show Direction Compass"
        case .showCompassHUDSubtitle:
            return "Displays a translucent overlay near the pointer showing the active gesture direction."
        case .showMotionTrailTitle:
            return "Show Motion Trail"
        case .showMotionTrailSubtitle:
            return "Draws a subtle line from your starting point while moving a gesture."
        case .movementThresholdTitle:
            return "Movement Threshold"
        case .movementThresholdSubtitle:
            return "Distance the pointer must move before a hold becomes a gesture instead of a normal click."
        case .movementThresholdAccessibilityHint:
            return "Adjusts how far you need to move the pointer to trigger a gesture"
        case .pointsUnit:
            return "pt"

        case .presetsSectionTitle:
            return "Gesture Presets"
        case .applyPresetButton:
            return "Apply Preset"
        case .spacesPresetTitle:
            return "Spaces & Mission Control"
        case .spacesPresetSubtitle:
            return "Up for Mission Control, Down for App Exposé, Left and Right to switch desktops."
        case .browserPresetTitle:
            return "Browser Navigation"
        case .browserPresetSubtitle:
            return "Left and Right for Back and Forward, Up for New Tab, Down to Close Tab."

        case .autoScrollTitle:
            return "Auto-Scroll"
        case .autoScrollSubtitle:
            return "Tap the button to drop an anchor and move the pointer away to scroll continuously in any direction."
        case .autoScrollEnableTitle:
            return "Enable Auto-Scroll"
        case .autoScrollTriggerButtonLabel:
            return "Auto-Scroll Button"
        case .autoScrollSensitivityTitle:
            return "Auto-Scroll Sensitivity"
        case .autoScrollSensitivityAccessibilityHint:
            return "Adjusts how fast continuous auto-scrolling responds to pointer distance"
        case .autoScrollActiveIndicator:
            return "Auto-Scroll Active"

        case .dragScrollTitle:
            return "Drag-to-Scroll"
        case .dragScrollSubtitle:
            return "Hold a button and drag freely in any direction to pan documents, sheets, and canvases."
        case .dragScrollEnableTitle:
            return "Enable Drag-to-Scroll"
        case .dragScrollTriggerButtonLabel:
            return "Drag-to-Scroll Button"
        case .dragScrollInvertTitle:
            return "Natural Grab Direction"
        case .dragScrollSpeedTitle:
            return "Drag-to-Scroll Speed"

        case .smoothSpacesTitle:
            return "Smooth Spaces Switching"
        case .smoothSpacesSubtitle:
            return "Follows horizontal mouse gestures with a fluid slide between desktops."
        case .smoothSpacesEnableTitle:
            return "Enable Smooth Spaces Switching"
        case .smoothSpacesReduceMotionHint:
            return "When Reduce Motion is turned on in Accessibility settings, SideClick switches desktops instantly."

        case .resetToDefaultsTitle:
            return "Reset to Defaults"
        case .resetToDefaultsAccessibilityLabel:
            return "Reset to Defaults. Restore default gesture settings"
        case .resetToDefaultsAccessibilityHint:
            return "Restores default gesture, auto-scroll, and drag-to-scroll settings"
        }
    }

    private static func turkish(_ key: GesturesStringKey) -> String {
        switch key {
        case .tabTitle:
            return "Hareketler"
        case .tabSubtitle:
            return "Bir fare tuşunu basılı tutup herhangi bir yöne kaydırarak kısayol çalıştırın, masaüstü değiştirin veya akıcı kaydırın."
        case .enableGesturesTitle:
            return "Fare Hareketlerini Etkinleştir"
        case .enableGesturesSubtitle:
            return "Seçtiğiniz fare tuşunu basılı tutup hareket eşiğini geçerek yönlü aksiyonları tetikleyin."
        case .triggerButtonLabel:
            return "Tetikleyici Tuş"
        case .sectorModeLabel:
            return "Yön Düzeni"
        case .sectorModeFourWay:
            return "4 Yön"
        case .sectorModeEightWay:
            return "8 Yön"
        case .directionActionsTitle:
            return "Yön Aksiyonları"
        case .unassignedAction:
            return "Yok"

        case .directionUp:
            return "Yukarı"
        case .directionUpRight:
            return "Yukarı-Sağ"
        case .directionRight:
            return "Sağ"
        case .directionDownRight:
            return "Aşağı-Sağ"
        case .directionDown:
            return "Aşağı"
        case .directionDownLeft:
            return "Aşağı-Sol"
        case .directionLeft:
            return "Sol"
        case .directionUpLeft:
            return "Yukarı-Sol"

        case .wheelCombosTitle:
            return "Tekerlek Kombinasyonları"
        case .wheelUpTitle:
            return "Basılı Tut + Tekerlek Yukarı"
        case .wheelDownTitle:
            return "Basılı Tut + Tekerlek Aşağı"
        case .wheelComboSubtitle:
            return "Hareket tuşunu basılı tutarken tekerleği çevirerek anında aksiyon çalıştırın."

        case .showCompassHUDTitle:
            return "Yön Pusulasını Göster"
        case .showCompassHUDSubtitle:
            return "Aktif hareket yönünü imlecin yanında yarı saydam bir pusula ile gösterir."
        case .showMotionTrailTitle:
            return "Hareket İzini Göster"
        case .showMotionTrailSubtitle:
            return "Hareket sırasında başlangıç noktasından imlece ince bir kılavuz çizgi çizer."
        case .movementThresholdTitle:
            return "Hareket Eşiği"
        case .movementThresholdSubtitle:
            return "Basılı tutmanın normal tıklama yerine hareket sayılması için imlecin katetmesi gereken mesafe."
        case .movementThresholdAccessibilityHint:
            return "Bir hareketi tetiklemek için imleci ne kadar kaydırmanız gerektiğini ayarlar"
        case .pointsUnit:
            return "pt"

        case .presetsSectionTitle:
            return "Hazır Hareket Profilleri"
        case .applyPresetButton:
            return "Profili Uygula"
        case .spacesPresetTitle:
            return "Masaüstleri ve Mission Control"
        case .spacesPresetSubtitle:
            return "Yukarı: Mission Control, Aşağı: Uygulama Pencereleri, Sol ve Sağ: Masaüstü değiştirme."
        case .browserPresetTitle:
            return "Tarayıcı Gezinme"
        case .browserPresetSubtitle:
            return "Sol ve Sağ: Geri/İleri, Yukarı: Yeni Sekme, Aşağı: Sekmeyi Kapat."

        case .autoScrollTitle:
            return "Otomatik Kaydırma"
        case .autoScrollSubtitle:
            return "Tuşa hafifçe dokunup sabitleyin ve imleci uzaklaştırarak her yöne kesintisiz kaydırın."
        case .autoScrollEnableTitle:
            return "Otomatik Kaydırmayı Etkinleştir"
        case .autoScrollTriggerButtonLabel:
            return "Otomatik Kaydırma Tuşu"
        case .autoScrollSensitivityTitle:
            return "Otomatik Kaydırma Hassasiyeti"
        case .autoScrollSensitivityAccessibilityHint:
            return "Kesintisiz otomatik kaydırmanın imleç mesafesine göre ne kadar hızlanacağını ayarlar"
        case .autoScrollActiveIndicator:
            return "Otomatik Kaydırma Etkin"

        case .dragScrollTitle:
            return "Sürükleyerek Kaydırma"
        case .dragScrollSubtitle:
            return "Bir tuşu basılı tutup serbestçe sürükleyerek belgeleri, tabloları ve tuvalleri her yöne kaydırın."
        case .dragScrollEnableTitle:
            return "Sürükleyerek Kaydırmayı Etkinleştir"
        case .dragScrollTriggerButtonLabel:
            return "Sürükleyerek Kaydırma Tuşu"
        case .dragScrollInvertTitle:
            return "Doğal Tutma Yönü"
        case .dragScrollSpeedTitle:
            return "Sürükleyerek Kaydırma Hızı"

        case .smoothSpacesTitle:
            return "Akıcı Masaüstü Geçişi"
        case .smoothSpacesSubtitle:
            return "Yatay fare hareketlerinde masaüstleri arasında yumuşak kayma geçişi sağlar."
        case .smoothSpacesEnableTitle:
            return "Akıcı Masaüstü Geçişini Etkinleştir"
        case .smoothSpacesReduceMotionHint:
            return "Erişilebilirlik ayarlarında Hareketi Azalt açıksa SideClick masaüstlerini anında değiştirir."

        case .resetToDefaultsTitle:
            return "Varsayılanlara Sıfırla"
        case .resetToDefaultsAccessibilityLabel:
            return "Varsayılanlara Sıfırla. Varsayılan hareket ayarlarını geri yükle"
        case .resetToDefaultsAccessibilityHint:
            return "Hareket, otomatik kaydırma ve sürükleyerek kaydırma ayarlarını varsayılana döndürür"
        }
    }

    private static func spanish(_ key: GesturesStringKey) -> String {
        switch key {
        case .tabTitle:
            return "Gestos"
        case .tabSubtitle:
            return "Mantén pulsado un botón del ratón y muévelo en cualquier dirección para ejecutar atajos, cambiar de escritorio o desplazarte con suavidad."
        case .enableGesturesTitle:
            return "Activar gestos del ratón"
        case .enableGesturesSubtitle:
            return "Mantén pulsado el botón elegido y supera el umbral de movimiento para activar una acción direccional."
        case .triggerButtonLabel:
            return "Botón activador"
        case .sectorModeLabel:
            return "Distribución de direcciones"
        case .sectorModeFourWay:
            return "4 direcciones"
        case .sectorModeEightWay:
            return "8 direcciones"
        case .directionActionsTitle:
            return "Acciones direccionales"
        case .unassignedAction:
            return "Ninguna"

        case .directionUp:
            return "Arriba"
        case .directionUpRight:
            return "Arriba-Derecha"
        case .directionRight:
            return "Derecha"
        case .directionDownRight:
            return "Abajo-Derecha"
        case .directionDown:
            return "Abajo"
        case .directionDownLeft:
            return "Abajo-Izquierda"
        case .directionLeft:
            return "Izquierda"
        case .directionUpLeft:
            return "Arriba-Izquierda"

        case .wheelCombosTitle:
            return "Combinaciones con la rueda"
        case .wheelUpTitle:
            return "Mantener + Rueda arriba"
        case .wheelDownTitle:
            return "Mantener + Rueda abajo"
        case .wheelComboSubtitle:
            return "Gira la rueda mientras mantienes pulsado el botón de gestos para ejecutar una acción al instante."

        case .showCompassHUDTitle:
            return "Mostrar brújula de dirección"
        case .showCompassHUDSubtitle:
            return "Muestra una guía translúcida junto al puntero con la dirección activa del gesto."
        case .showMotionTrailTitle:
            return "Mostrar trazo de movimiento"
        case .showMotionTrailSubtitle:
            return "Dibuja una línea sutil desde el punto inicial mientras realizas el gesto."
        case .movementThresholdTitle:
            return "Umbral de movimiento"
        case .movementThresholdSubtitle:
            return "Distancia que debe recorrer el puntero para que una pulsación se reconozca como gesto en lugar de un clic normal."
        case .movementThresholdAccessibilityHint:
            return "Ajusta cuánto debes mover el puntero para activar un gesto"
        case .pointsUnit:
            return "pt"

        case .presetsSectionTitle:
            return "Perfiles de gestos"
        case .applyPresetButton:
            return "Aplicar perfil"
        case .spacesPresetTitle:
            return "Escritorios y Mission Control"
        case .spacesPresetSubtitle:
            return "Arriba para Mission Control, Abajo para App Exposé, Izquierda y Derecha para cambiar de escritorio."
        case .browserPresetTitle:
            return "Navegación web"
        case .browserPresetSubtitle:
            return "Izquierda y Derecha para Atrás y Adelante, Arriba para Nueva pestaña y Abajo para Cerrar pestaña."

        case .autoScrollTitle:
            return "Desplazamiento automático"
        case .autoScrollSubtitle:
            return "Pulsa brevemente el botón para fijar un punto y aleja el puntero para desplazarte de forma continua."
        case .autoScrollEnableTitle:
            return "Activar desplazamiento automático"
        case .autoScrollTriggerButtonLabel:
            return "Botón de desplazamiento automático"
        case .autoScrollSensitivityTitle:
            return "Sensibilidad del desplazamiento automático"
        case .autoScrollSensitivityAccessibilityHint:
            return "Ajusta la velocidad con la que responde el desplazamiento continuo a la distancia del puntero"
        case .autoScrollActiveIndicator:
            return "Desplazamiento automático activo"

        case .dragScrollTitle:
            return "Arrastrar para desplazarse"
        case .dragScrollSubtitle:
            return "Mantén pulsado un botón y arrastra en cualquier dirección para mover documentos, hojas y lienzos."
        case .dragScrollEnableTitle:
            return "Activar arrastrar para desplazarse"
        case .dragScrollTriggerButtonLabel:
            return "Botón para arrastrar y desplazarse"
        case .dragScrollInvertTitle:
            return "Dirección de agarre natural"
        case .dragScrollSpeedTitle:
            return "Velocidad al arrastrar"

        case .smoothSpacesTitle:
            return "Cambio fluido de escritorios"
        case .smoothSpacesSubtitle:
            return "Acompaña los gestos horizontales del ratón con un deslizamiento suave entre escritorios."
        case .smoothSpacesEnableTitle:
            return "Activar cambio fluido de escritorios"
        case .smoothSpacesReduceMotionHint:
            return "Cuando Reducir movimiento está activado en Accesibilidad, SideClick cambia de escritorio al instante."

        case .resetToDefaultsTitle:
            return "Restablecer valores predeterminados"
        case .resetToDefaultsAccessibilityLabel:
            return "Restablecer valores predeterminados. Restaurar los ajustes de gestos por defecto"
        case .resetToDefaultsAccessibilityHint:
            return "Restaura los ajustes predeterminados de gestos, desplazamiento automático y arrastre"
        }
    }

    private static func simplifiedChinese(_ key: GesturesStringKey) -> String {
        switch key {
        case .tabTitle:
            return "手势"
        case .tabSubtitle:
            return "按住鼠标按键并向任意方向移动，即可触发快捷键、切换桌面或顺滑滚动。"
        case .enableGesturesTitle:
            return "启用鼠标手势"
        case .enableGesturesSubtitle:
            return "按住指定鼠标按键并移动超过阈值距离，即可触发对应方向的操作。"
        case .triggerButtonLabel:
            return "触发按键"
        case .sectorModeLabel:
            return "方向模式"
        case .sectorModeFourWay:
            return "4 方向"
        case .sectorModeEightWay:
            return "8 方向"
        case .directionActionsTitle:
            return "方向操作"
        case .unassignedAction:
            return "无"

        case .directionUp:
            return "上"
        case .directionUpRight:
            return "右上"
        case .directionRight:
            return "右"
        case .directionDownRight:
            return "右下"
        case .directionDown:
            return "下"
        case .directionDownLeft:
            return "左下"
        case .directionLeft:
            return "左"
        case .directionUpLeft:
            return "左上"

        case .wheelCombosTitle:
            return "滚轮组合"
        case .wheelUpTitle:
            return "按住 + 向上滚动"
        case .wheelDownTitle:
            return "按住 + 向下滚动"
        case .wheelComboSubtitle:
            return "按住手势按键的同时转动滚轮，即可即时执行快捷操作。"

        case .showCompassHUDTitle:
            return "显示方向罗盘"
        case .showCompassHUDSubtitle:
            return "在指针附近显示半透明罗盘，实时提示当前手势方向。"
        case .showMotionTrailTitle:
            return "显示移动轨迹"
        case .showMotionTrailSubtitle:
            return "手势移动时从起点绘制一条柔和的引导线。"
        case .movementThresholdTitle:
            return "移动阈值"
        case .movementThresholdSubtitle:
            return "指针需要移动多远才将按住识别为手势，而非普通点击。"
        case .movementThresholdAccessibilityHint:
            return "调整触发手势所需的指针移动距离"
        case .pointsUnit:
            return "点"

        case .presetsSectionTitle:
            return "手势预设"
        case .applyPresetButton:
            return "应用预设"
        case .spacesPresetTitle:
            return "桌面空间与调度中心"
        case .spacesPresetSubtitle:
            return "向上打开调度中心，向下显示应用窗口，向左或向右切换桌面。"
        case .browserPresetTitle:
            return "浏览器导航"
        case .browserPresetSubtitle:
            return "向左后退，向右前进，向上新建标签页，向下关闭标签页。"

        case .autoScrollTitle:
            return "自动滚动"
        case .autoScrollSubtitle:
            return "轻按按键固定锚点，随后向任意方向移开指针即可持续滚动页面。"
        case .autoScrollEnableTitle:
            return "启用自动滚动"
        case .autoScrollTriggerButtonLabel:
            return "自动滚动按键"
        case .autoScrollSensitivityTitle:
            return "自动滚动灵敏度"
        case .autoScrollSensitivityAccessibilityHint:
            return "调整持续自动滚动随指针距离加速的灵敏程度"
        case .autoScrollActiveIndicator:
            return "自动滚动已开启"

        case .dragScrollTitle:
            return "拖曳滚动"
        case .dragScrollSubtitle:
            return "按住按键并向任意方向自由拖曳，即可平移文档、表格与画布。"
        case .dragScrollEnableTitle:
            return "启用拖曳滚动"
        case .dragScrollTriggerButtonLabel:
            return "拖曳滚动按键"
        case .dragScrollInvertTitle:
            return "自然抓手方向"
        case .dragScrollSpeedTitle:
            return "拖曳滚动速度"

        case .smoothSpacesTitle:
            return "顺滑桌面切换"
        case .smoothSpacesSubtitle:
            return "跟随横向鼠标手势在桌面空间之间流畅滑动切换。"
        case .smoothSpacesEnableTitle:
            return "启用顺滑桌面切换"
        case .smoothSpacesReduceMotionHint:
            return "当辅助功能中开启“减弱动态效果”时，SideClick 将改为立即切换桌面。"

        case .resetToDefaultsTitle:
            return "恢复默认设置"
        case .resetToDefaultsAccessibilityLabel:
            return "恢复默认设置。还原默认的手势设置"
        case .resetToDefaultsAccessibilityHint:
            return "还原手势、自动滚动与拖曳滚动的默认设置"
        }
    }

    private static func german(_ key: GesturesStringKey) -> String {
        switch key {
        case .tabTitle:
            return "Gesten"
        case .tabSubtitle:
            return "Halte eine Maustaste gedrückt und bewege den Zeiger in eine Richtung, um Kurzbefehle auszuführen, Schreibtische zu wechseln oder sanft zu scrollen."
        case .enableGesturesTitle:
            return "Mausgesten aktivieren"
        case .enableGesturesSubtitle:
            return "Halte die gewählte Maustaste gedrückt und überschreite die Bewegungsschwelle, um eine Richtungsaktion auszulösen."
        case .triggerButtonLabel:
            return "Auslösetaste"
        case .sectorModeLabel:
            return "Richtungsschema"
        case .sectorModeFourWay:
            return "4-Wege"
        case .sectorModeEightWay:
            return "8-Wege"
        case .directionActionsTitle:
            return "Richtungsaktionen"
        case .unassignedAction:
            return "Keine"

        case .directionUp:
            return "Oben"
        case .directionUpRight:
            return "Oben-Rechts"
        case .directionRight:
            return "Rechts"
        case .directionDownRight:
            return "Unten-Rechts"
        case .directionDown:
            return "Unten"
        case .directionDownLeft:
            return "Unten-Links"
        case .directionLeft:
            return "Links"
        case .directionUpLeft:
            return "Oben-Links"

        case .wheelCombosTitle:
            return "Mausrad-Kombinationen"
        case .wheelUpTitle:
            return "Halten + Rad hoch"
        case .wheelDownTitle:
            return "Halten + Rad runter"
        case .wheelComboSubtitle:
            return "Drehe das Mausrad bei gedrückter Gestentaste, um sofort eine Aktion auszuführen."

        case .showCompassHUDTitle:
            return "Richtungskompass anzeigen"
        case .showCompassHUDSubtitle:
            return "Zeigt eine halbtransparente Richtungsanzeige neben dem Zeiger."
        case .showMotionTrailTitle:
            return "Bewegungsspur anzeigen"
        case .showMotionTrailSubtitle:
            return "Zeichnet eine dezente Linie vom Startpunkt während der Geste."
        case .movementThresholdTitle:
            return "Bewegungsschwelle"
        case .movementThresholdSubtitle:
            return "Strecke, die der Zeiger zurücklegen muss, bevor ein Halten als Geste statt als normaler Klick gilt."
        case .movementThresholdAccessibilityHint:
            return "Legt fest, wie weit der Zeiger bewegt werden muss, um eine Geste auszulösen"
        case .pointsUnit:
            return "Pt"

        case .presetsSectionTitle:
            return "Gestenvorlagen"
        case .applyPresetButton:
            return "Vorlage anwenden"
        case .spacesPresetTitle:
            return "Spaces & Mission Control"
        case .spacesPresetSubtitle:
            return "Oben für Mission Control, Unten für App-Exposé, Links und Rechts für Schreibtischwechsel."
        case .browserPresetTitle:
            return "Browser-Navigation"
        case .browserPresetSubtitle:
            return "Links und Rechts für Zurück und Vorwärts, Oben für Neuer Tab, Unten für Tab schließen."

        case .autoScrollTitle:
            return "Automatisches Scrollen"
        case .autoScrollSubtitle:
            return "Tippe kurz auf die Taste, um einen Anker zu setzen, und bewege den Zeiger weg für fortlaufendes Scrollen."
        case .autoScrollEnableTitle:
            return "Automatisches Scrollen aktivieren"
        case .autoScrollTriggerButtonLabel:
            return "Taste für automatisches Scrollen"
        case .autoScrollSensitivityTitle:
            return "Empfindlichkeit für automatisches Scrollen"
        case .autoScrollSensitivityAccessibilityHint:
            return "Passt an, wie stark das fortlaufende Scrollen auf den Abstand zum Anker reagiert"
        case .autoScrollActiveIndicator:
            return "Automatisches Scrollen aktiv"

        case .dragScrollTitle:
            return "Ziehen zum Scrollen"
        case .dragScrollSubtitle:
            return "Halte eine Taste gedrückt und ziehe frei in jede Richtung, um Dokumente, Tabellen und Zeichenflächen zu verschieben."
        case .dragScrollEnableTitle:
            return "Ziehen zum Scrollen aktivieren"
        case .dragScrollTriggerButtonLabel:
            return "Taste für Ziehen zum Scrollen"
        case .dragScrollInvertTitle:
            return "Natürliche Greifrichtung"
        case .dragScrollSpeedTitle:
            return "Ziehgeschwindigkeit"

        case .smoothSpacesTitle:
            return "Sanfter Schreibtischwechsel"
        case .smoothSpacesSubtitle:
            return "Folgt horizontalen Mausgesten mit einem fließenden Übergang zwischen Schreibtischen."
        case .smoothSpacesEnableTitle:
            return "Sanften Schreibtischwechsel aktivieren"
        case .smoothSpacesReduceMotionHint:
            return "Wenn Bewegung reduzieren in den Bedienungshilfen aktiv ist, wechselt SideClick sofort zwischen Schreibtischen."

        case .resetToDefaultsTitle:
            return "Auf Standard zurücksetzen"
        case .resetToDefaultsAccessibilityLabel:
            return "Auf Standard zurücksetzen. Standard-Gesteneinstellungen wiederherstellen"
        case .resetToDefaultsAccessibilityHint:
            return "Stellt die Standardwerte für Gesten, automatisches Scrollen und Ziehen zum Scrollen wieder her"
        }
    }

    private static func french(_ key: GesturesStringKey) -> String {
        switch key {
        case .tabTitle:
            return "Gestes"
        case .tabSubtitle:
            return "Maintenez un bouton de la souris et déplacez-la dans n’importe quelle direction pour lancer des raccourcis, changer de bureau ou faire défiler en douceur."
        case .enableGesturesTitle:
            return "Activer les gestes de la souris"
        case .enableGesturesSubtitle:
            return "Maintenez le bouton choisi et dépassez le seuil de mouvement pour déclencher une action directionnelle."
        case .triggerButtonLabel:
            return "Bouton déclencheur"
        case .sectorModeLabel:
            return "Disposition des directions"
        case .sectorModeFourWay:
            return "4 directions"
        case .sectorModeEightWay:
            return "8 directions"
        case .directionActionsTitle:
            return "Actions directionnelles"
        case .unassignedAction:
            return "Aucune"

        case .directionUp:
            return "Haut"
        case .directionUpRight:
            return "Haut-Droite"
        case .directionRight:
            return "Droite"
        case .directionDownRight:
            return "Bas-Droite"
        case .directionDown:
            return "Bas"
        case .directionDownLeft:
            return "Bas-Gauche"
        case .directionLeft:
            return "Gauche"
        case .directionUpLeft:
            return "Haut-Gauche"

        case .wheelCombosTitle:
            return "Combinaisons de molette"
        case .wheelUpTitle:
            return "Maintenir + Molette vers le haut"
        case .wheelDownTitle:
            return "Maintenir + Molette vers le bas"
        case .wheelComboSubtitle:
            return "Tournez la molette tout en maintenant le bouton de geste pour exécuter une action instantanée."

        case .showCompassHUDTitle:
            return "Afficher la boussole directionnelle"
        case .showCompassHUDSubtitle:
            return "Affiche un repère translucide près du pointeur indiquant la direction active du geste."
        case .showMotionTrailTitle:
            return "Afficher la trace du mouvement"
        case .showMotionTrailSubtitle:
            return "Dessine un léger trait depuis le point de départ pendant le geste."
        case .movementThresholdTitle:
            return "Seuil de mouvement"
        case .movementThresholdSubtitle:
            return "Distance que le pointeur doit parcourir pour qu’un maintien devienne un geste plutôt qu’un clic habituel."
        case .movementThresholdAccessibilityHint:
            return "Règle la distance de déplacement nécessaire pour déclencher un geste"
        case .pointsUnit:
            return "pt"

        case .presetsSectionTitle:
            return "Préréglages de gestes"
        case .applyPresetButton:
            return "Appliquer le préréglage"
        case .spacesPresetTitle:
            return "Espaces et Mission Control"
        case .spacesPresetSubtitle:
            return "Haut pour Mission Control, Bas pour Exposé de l’app, Gauche et Droite pour changer de bureau."
        case .browserPresetTitle:
            return "Navigation web"
        case .browserPresetSubtitle:
            return "Gauche et Droite pour Précédent et Suivant, Haut pour Nouvel onglet, Bas pour Fermer l’onglet."

        case .autoScrollTitle:
            return "Défilement automatique"
        case .autoScrollSubtitle:
            return "Appuyez brièvement sur le bouton pour poser un repère puis éloignez le pointeur pour défiler en continu."
        case .autoScrollEnableTitle:
            return "Activer le défilement automatique"
        case .autoScrollTriggerButtonLabel:
            return "Bouton de défilement automatique"
        case .autoScrollSensitivityTitle:
            return "Sensibilité du défilement automatique"
        case .autoScrollSensitivityAccessibilityHint:
            return "Règle la vitesse de réponse du défilement continu selon la distance du pointeur"
        case .autoScrollActiveIndicator:
            return "Défilement automatique actif"

        case .dragScrollTitle:
            return "Glisser pour faire défiler"
        case .dragScrollSubtitle:
            return "Maintenez un bouton et faites glisser librement dans toutes les directions pour parcourir documents, feuilles et canevas."
        case .dragScrollEnableTitle:
            return "Activer Glisser pour faire défiler"
        case .dragScrollTriggerButtonLabel:
            return "Bouton Glisser pour faire défiler"
        case .dragScrollInvertTitle:
            return "Sens de prise naturel"
        case .dragScrollSpeedTitle:
            return "Vitesse du glissement"

        case .smoothSpacesTitle:
            return "Transition fluide entre bureaux"
        case .smoothSpacesSubtitle:
            return "Suit les gestes horizontaux de la souris par un glissement progressif entre les bureaux."
        case .smoothSpacesEnableTitle:
            return "Activer la transition fluide entre bureaux"
        case .smoothSpacesReduceMotionHint:
            return "Lorsque Réduire les animations est activé dans Accessibilité, SideClick change de bureau instantanément."

        case .resetToDefaultsTitle:
            return "Rétablir les réglages par défaut"
        case .resetToDefaultsAccessibilityLabel:
            return "Rétablir les réglages par défaut. Restaurer les réglages de gestes par défaut"
        case .resetToDefaultsAccessibilityHint:
            return "Restaure les réglages par défaut des gestes, du défilement automatique et du glissement"
        }
    }

    private static func italian(_ key: GesturesStringKey) -> String {
        switch key {
        case .tabTitle:
            return "Gesti"
        case .tabSubtitle:
            return "Tieni premuto un pulsante del mouse e spostalo in qualsiasi direzione per eseguire scorciatoie, cambiare scrivania o scorrere con fluidità."
        case .enableGesturesTitle:
            return "Attiva gesti del mouse"
        case .enableGesturesSubtitle:
            return "Tieni premuto il pulsante scelto e supera la soglia di movimento per attivare un’azione direzionale."
        case .triggerButtonLabel:
            return "Pulsante di attivazione"
        case .sectorModeLabel:
            return "Schema direzioni"
        case .sectorModeFourWay:
            return "4 direzioni"
        case .sectorModeEightWay:
            return "8 direzioni"
        case .directionActionsTitle:
            return "Azioni direzionali"
        case .unassignedAction:
            return "Nessuna"

        case .directionUp:
            return "Su"
        case .directionUpRight:
            return "Su-Destra"
        case .directionRight:
            return "Destra"
        case .directionDownRight:
            return "Giù-Destra"
        case .directionDown:
            return "Giù"
        case .directionDownLeft:
            return "Giù-Sinistra"
        case .directionLeft:
            return "Sinistra"
        case .directionUpLeft:
            return "Su-Sinistra"

        case .wheelCombosTitle:
            return "Combinazioni con la rotella"
        case .wheelUpTitle:
            return "Tieni premuto + Rotella su"
        case .wheelDownTitle:
            return "Tieni premuto + Rotella giù"
        case .wheelComboSubtitle:
            return "Ruota la rotella mentre tieni premuto il pulsante dei gesti per eseguire un’azione immediata."

        case .showCompassHUDTitle:
            return "Mostra bussola direzionale"
        case .showCompassHUDSubtitle:
            return "Mostra una guida traslucida vicino al puntatore con la direzione attiva del gesto."
        case .showMotionTrailTitle:
            return "Mostra scia di movimento"
        case .showMotionTrailSubtitle:
            return "Traccia una linea leggera dal punto iniziale mentre esegui il gesto."
        case .movementThresholdTitle:
            return "Soglia di movimento"
        case .movementThresholdSubtitle:
            return "Distanza che il puntatore deve percorrere affinché una pressione diventi un gesto invece di un clic normale."
        case .movementThresholdAccessibilityHint:
            return "Regola quanto devi spostare il puntatore per attivare un gesto"
        case .pointsUnit:
            return "pt"

        case .presetsSectionTitle:
            return "Profili di gesti"
        case .applyPresetButton:
            return "Applica profilo"
        case .spacesPresetTitle:
            return "Spazi e Mission Control"
        case .spacesPresetSubtitle:
            return "Su per Mission Control, Giù per App Exposé, Sinistra e Destra per cambiare scrivania."
        case .browserPresetTitle:
            return "Navigazione browser"
        case .browserPresetSubtitle:
            return "Sinistra e Destra per Indietro e Avanti, Su per Nuovo pannello, Giù per Chiudi pannello."

        case .autoScrollTitle:
            return "Scorrimento automatico"
        case .autoScrollSubtitle:
            return "Tocca brevemente il pulsante per fissare un punto e allontana il puntatore per scorrere in modo continuo."
        case .autoScrollEnableTitle:
            return "Attiva scorrimento automatico"
        case .autoScrollTriggerButtonLabel:
            return "Pulsante scorrimento automatico"
        case .autoScrollSensitivityTitle:
            return "Sensibilità scorrimento automatico"
        case .autoScrollSensitivityAccessibilityHint:
            return "Regola la velocità con cui lo scorrimento continuo risponde alla distanza del puntatore"
        case .autoScrollActiveIndicator:
            return "Scorrimento automatico attivo"

        case .dragScrollTitle:
            return "Trascina per scorrere"
        case .dragScrollSubtitle:
            return "Tieni premuto un pulsante e trascina liberamente in ogni direzione per spostarti su documenti, fogli e tele."
        case .dragScrollEnableTitle:
            return "Attiva Trascina per scorrere"
        case .dragScrollTriggerButtonLabel:
            return "Pulsante Trascina per scorrere"
        case .dragScrollInvertTitle:
            return "Direzione di presa naturale"
        case .dragScrollSpeedTitle:
            return "Velocità di trascinamento"

        case .smoothSpacesTitle:
            return "Cambio fluido tra scrivanie"
        case .smoothSpacesSubtitle:
            return "Segue i gesti orizzontali del mouse con uno scorrimento armonioso tra le scrivanie."
        case .smoothSpacesEnableTitle:
            return "Attiva cambio fluido tra scrivanie"
        case .smoothSpacesReduceMotionHint:
            return "Quando Riduci movimento è attivo in Accessibilità, SideClick cambia scrivania all’istante."

        case .resetToDefaultsTitle:
            return "Ripristina impostazioni predefinite"
        case .resetToDefaultsAccessibilityLabel:
            return "Ripristina impostazioni predefinite. Ripristina i gesti predefiniti"
        case .resetToDefaultsAccessibilityHint:
            return "Ripristina i valori predefiniti per gesti, scorrimento automatico e trascinamento"
        }
    }

    private static func russian(_ key: GesturesStringKey) -> String {
        switch key {
        case .tabTitle:
            return "Жесты"
        case .tabSubtitle:
            return "Удерживайте кнопку мыши и проведите в любом направлении, чтобы запускать действия, переключать рабочие столы или плавно прокручивать."
        case .enableGesturesTitle:
            return "Включить жесты мыши"
        case .enableGesturesSubtitle:
            return "Удерживайте выбранную кнопку мыши и сдвиньте курсор дальше порога, чтобы выполнить действие по направлению."
        case .triggerButtonLabel:
            return "Кнопка жеста"
        case .sectorModeLabel:
            return "Схема направлений"
        case .sectorModeFourWay:
            return "4 направления"
        case .sectorModeEightWay:
            return "8 направлений"
        case .directionActionsTitle:
            return "Действия по направлениям"
        case .unassignedAction:
            return "Нет"

        case .directionUp:
            return "Вверх"
        case .directionUpRight:
            return "Вверх-вправо"
        case .directionRight:
            return "Вправо"
        case .directionDownRight:
            return "Вниз-вправо"
        case .directionDown:
            return "Вниз"
        case .directionDownLeft:
            return "Вниз-влево"
        case .directionLeft:
            return "Влево"
        case .directionUpLeft:
            return "Вверх-влево"

        case .wheelCombosTitle:
            return "Комбинации с колёсиком"
        case .wheelUpTitle:
            return "Удержание + колесо вверх"
        case .wheelDownTitle:
            return "Удержание + колесо вниз"
        case .wheelComboSubtitle:
            return "Прокрутите колёсико, удерживая кнопку жеста, чтобы мгновенно выполнить действие."

        case .showCompassHUDTitle:
            return "Показывать компас направлений"
        case .showCompassHUDSubtitle:
            return "Отображает полупрозрачный индикатор рядом с курсором с активным направлением жеста."
        case .showMotionTrailTitle:
            return "Показывать след движения"
        case .showMotionTrailSubtitle:
            return "Рисует мягкую линию от начальной точки во время выполнения жеста."
        case .movementThresholdTitle:
            return "Порог движения"
        case .movementThresholdSubtitle:
            return "Расстояние, на которое нужно сдвинуть курсор, чтобы нажатие распозналось как жест, а не обычный клик."
        case .movementThresholdAccessibilityHint:
            return "Настраивает расстояние сдвига курсора для распознавания жеста"
        case .pointsUnit:
            return "пт"

        case .presetsSectionTitle:
            return "Наборы жестов"
        case .applyPresetButton:
            return "Применить набор"
        case .spacesPresetTitle:
            return "Рабочие столы и Mission Control"
        case .spacesPresetSubtitle:
            return "Вверх — Mission Control, вниз — окна программы, влево и вправо — переключение столов."
        case .browserPresetTitle:
            return "Навигация в браузере"
        case .browserPresetSubtitle:
            return "Влево и вправо — Назад и Вперёд, вверх — Новая вкладка, вниз — Закрыть вкладку."

        case .autoScrollTitle:
            return "Автопрокрутка"
        case .autoScrollSubtitle:
            return "Коротко нажмите кнопку, чтобы закрепить центр, и отведите курсор для непрерывной прокрутки в любом направлении."
        case .autoScrollEnableTitle:
            return "Включить автопрокрутку"
        case .autoScrollTriggerButtonLabel:
            return "Кнопка автопрокрутки"
        case .autoScrollSensitivityTitle:
            return "Чувствительность автопрокрутки"
        case .autoScrollSensitivityAccessibilityHint:
            return "Настраивает скорость непрерывной прокрутки в зависимости от расстояния курсора"
        case .autoScrollActiveIndicator:
            return "Автопрокрутка активна"

        case .dragScrollTitle:
            return "Прокрутка перетаскиванием"
        case .dragScrollSubtitle:
            return "Удерживайте кнопку и свободно тяните в любую сторону для перемещения по документам, таблицам и холстам."
        case .dragScrollEnableTitle:
            return "Включить прокрутку перетаскиванием"
        case .dragScrollTriggerButtonLabel:
            return "Кнопка прокрутки перетаскиванием"
        case .dragScrollInvertTitle:
            return "Естественное направление захвата"
        case .dragScrollSpeedTitle:
            return "Скорость перетаскивания"

        case .smoothSpacesTitle:
            return "Плавное переключение столов"
        case .smoothSpacesSubtitle:
            return "Сопровождает горизонтальные жесты мыши плавным переходом между рабочими столами."
        case .smoothSpacesEnableTitle:
            return "Включить плавное переключение столов"
        case .smoothSpacesReduceMotionHint:
            return "Если в разделе «Универсальный доступ» включено «Уменьшение движения», SideClick переключает столы мгновенно."

        case .resetToDefaultsTitle:
            return "Сбросить по умолчанию"
        case .resetToDefaultsAccessibilityLabel:
            return "Сбросить по умолчанию. Восстановить настройки жестов по умолчанию"
        case .resetToDefaultsAccessibilityHint:
            return "Восстанавливает стандартные настройки жестов, автопрокрутки и прокрутки перетаскиванием"
        }
    }
}
