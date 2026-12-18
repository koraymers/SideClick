import Foundation

/// Phase 1 UI Quick Wins localization keys (Scroll Settings Advanced disclosure + Menu Bar Right-Click Action).
/// Kept self-contained in `Strings+QuickWins.swift` for parallel-lane merge safety.
public enum QuickWinsStringKey: String, CaseIterable, Sendable {
    // Scroll Settings — Progressive Disclosure & Reset (US-3.1)
    case advancedDisclosureHeader
    case advancedDisclosureAccessibilityHint
    case advancedSmoothDisabledHint
    case advancedDashDisabledHint
    case resetToDefaultsTitle
    case resetToDefaultsAccessibilityLabel
    case resetToDefaultsAccessibilityHint

    // Slider Live Readout Accessibility Hints & Units (US-3.1)
    case sliderStepAccessibilityHint
    case sliderSpeedAccessibilityHint
    case sliderDurationAccessibilityHint
    case sliderDashMultiplierAccessibilityHint
    case sliderPixelsUnit
    case sliderMultiplierUnit
    case presetSelectedAccessibilityValue
    case presetCardAccessibilityHint

    // Menu Bar Right-Click Action (US-3.2)
    case menuBarRightClickTitle
    case menuBarRightClickSubtitle
    case menuBarRightClickOff
    case menuBarRightClickToggleGlobalPause
    case menuBarRightClickToggleReverseScroll
    case menuBarRightClickOpenMouseTest
}

/// 8-language (`en`, `tr`, `es`, `zh-Hans`, `de`, `fr`, `it`, `ru`) jargon-free copy
/// for Phase 1 UI Quick Wins.
public enum QuickWinsStrings: Sendable {
    public static func text(
        _ key: QuickWinsStringKey,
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

    /// Formats a pixel step value for VoiceOver readouts in the given language.
    public static func stepAccessibilityValue(
        _ pixels: Int,
        language: AppLanguage = AppLanguage.current
    ) -> String {
        "\(pixels) \(text(.sliderPixelsUnit, language: language))"
    }

    /// Formats a speed or dash multiplier value for VoiceOver readouts in the given language.
    public static func multiplierAccessibilityValue(
        _ value: Double,
        language: AppLanguage = AppLanguage.current
    ) -> String {
        let formatted = String(format: "%.1f", value)
        switch language {
        case .german, .simplifiedChinese:
            return "\(formatted)\(text(.sliderMultiplierUnit, language: language))"
        default:
            return "\(formatted) \(text(.sliderMultiplierUnit, language: language))"
        }
    }

    private static func english(_ key: QuickWinsStringKey) -> String {
        switch key {
        case .advancedDisclosureHeader:
            return "Advanced"
        case .advancedDisclosureAccessibilityHint:
            return "Shows or hides fine-grained scroll feel sliders"
        case .advancedSmoothDisabledHint:
            return "Turn on Smooth Scrolling above to adjust step distance, speed gain, and animation duration."
        case .advancedDashDisabledHint:
            return "Choose a fast-scroll modifier key below to enable the fast-scroll multiplier."
        case .resetToDefaultsTitle:
            return "Reset to Defaults"
        case .resetToDefaultsAccessibilityLabel:
            return "Reset to Defaults. Restore default scroll settings"
        case .resetToDefaultsAccessibilityHint:
            return "Restores the default scroll preset, sliders, and modifier keys"
        case .sliderStepAccessibilityHint:
            return "Adjusts how far each wheel notch scrolls"
        case .sliderSpeedAccessibilityHint:
            return "Adjusts how much continuous scrolling accelerates"
        case .sliderDurationAccessibilityHint:
            return "Adjusts how long smooth glide continues after scrolling"
        case .sliderDashMultiplierAccessibilityHint:
            return "Adjusts how much faster scrolling becomes while holding the fast-scroll key"
        case .sliderPixelsUnit:
            return "pixels"
        case .sliderMultiplierUnit:
            return "times"
        case .presetSelectedAccessibilityValue:
            return "Selected"
        case .presetCardAccessibilityHint:
            return "Applies this scroll preset immediately"
        case .menuBarRightClickTitle:
            return "Menu Bar Right-Click Action"
        case .menuBarRightClickSubtitle:
            return "Choose what happens when you right-click the SideClick menu bar icon."
        case .menuBarRightClickOff:
            return "Off"
        case .menuBarRightClickToggleGlobalPause:
            return "Pause or Resume"
        case .menuBarRightClickToggleReverseScroll:
            return "Reverse Scroll Direction"
        case .menuBarRightClickOpenMouseTest:
            return "Open Mouse Test"
        }
    }

    private static func turkish(_ key: QuickWinsStringKey) -> String {
        switch key {
        case .advancedDisclosureHeader:
            return "Gelişmiş"
        case .advancedDisclosureAccessibilityHint:
            return "İnce kaydırma ayarı sürgülerini gösterir veya gizler"
        case .advancedSmoothDisabledHint:
            return "Adım mesafesi, hız kazanımı ve animasyon süresini ayarlamak için yukarıdan Akıcı Kaydırma seçeneğini açın."
        case .advancedDashDisabledHint:
            return "Hızlı kaydırma çarpanını etkinleştirmek için aşağıdan bir hızlı kaydırma tuşu seçin."
        case .resetToDefaultsTitle:
            return "Varsayılanlara Sıfırla"
        case .resetToDefaultsAccessibilityLabel:
            return "Varsayılanlara Sıfırla. Varsayılan kaydırma ayarlarını geri yükle"
        case .resetToDefaultsAccessibilityHint:
            return "Varsayılan kaydırma profilini, sürgüleri ve yardımcı tuşları geri yükler"
        case .sliderStepAccessibilityHint:
            return "Her tekerlek kademesinde ne kadar kaydırılacağını ayarlar"
        case .sliderSpeedAccessibilityHint:
            return "Sürekli kaydırmada hızlanmanın ne kadar artacağını ayarlar"
        case .sliderDurationAccessibilityHint:
            return "Kaydırma sonrasında akıcı süzülmenin ne kadar süreceğini ayarlar"
        case .sliderDashMultiplierAccessibilityHint:
            return "Hızlı kaydırma tuşu basılıyken kaydırmanın ne kadar hızlanacağını ayarlar"
        case .sliderPixelsUnit:
            return "piksel"
        case .sliderMultiplierUnit:
            return "kat"
        case .presetSelectedAccessibilityValue:
            return "Seçili"
        case .presetCardAccessibilityHint:
            return "Bu kaydırma profilini hemen uygular"
        case .menuBarRightClickTitle:
            return "Menü Çubuğu Sağ Tık Eylemi"
        case .menuBarRightClickSubtitle:
            return "SideClick menü çubuğu simgesine sağ tıkladığınızda ne olacağını seçin."
        case .menuBarRightClickOff:
            return "Kapalı"
        case .menuBarRightClickToggleGlobalPause:
            return "Duraklat veya Sürdür"
        case .menuBarRightClickToggleReverseScroll:
            return "Kaydırma Yönünü Ters Çevir"
        case .menuBarRightClickOpenMouseTest:
            return "Fare Testini Aç"
        }
    }

    private static func spanish(_ key: QuickWinsStringKey) -> String {
        switch key {
        case .advancedDisclosureHeader:
            return "Avanzado"
        case .advancedDisclosureAccessibilityHint:
            return "Muestra u oculta los controles detallados de desplazamiento"
        case .advancedSmoothDisabledHint:
            return "Activa el desplazamiento fluido arriba para ajustar la distancia por paso, la aceleración y la duración."
        case .advancedDashDisabledHint:
            return "Elige abajo una tecla de desplazamiento veloz para activar este multiplicador."
        case .resetToDefaultsTitle:
            return "Restablecer valores predeterminados"
        case .resetToDefaultsAccessibilityLabel:
            return "Restablecer valores predeterminados. Restaurar los ajustes de desplazamiento por defecto"
        case .resetToDefaultsAccessibilityHint:
            return "Restaura el perfil de desplazamiento, los controles deslizantes y las teclas modificadoras por defecto"
        case .sliderStepAccessibilityHint:
            return "Ajusta cuánto avanza cada paso de la rueda"
        case .sliderSpeedAccessibilityHint:
            return "Ajusta cuánto aumenta la velocidad al desplazarte de forma continua"
        case .sliderDurationAccessibilityHint:
            return "Ajusta cuánto tiempo continúa el deslizamiento suave tras mover la rueda"
        case .sliderDashMultiplierAccessibilityHint:
            return "Ajusta cuánto se acelera el desplazamiento al mantener pulsada la tecla de avance veloz"
        case .sliderPixelsUnit:
            return "píxeles"
        case .sliderMultiplierUnit:
            return "veces"
        case .presetSelectedAccessibilityValue:
            return "Seleccionado"
        case .presetCardAccessibilityHint:
            return "Aplica este perfil de desplazamiento al instante"
        case .menuBarRightClickTitle:
            return "Acción al hacer clic derecho en la barra de menús"
        case .menuBarRightClickSubtitle:
            return "Elige qué ocurre al hacer clic derecho en el icono de SideClick en la barra de menús."
        case .menuBarRightClickOff:
            return "Desactivado"
        case .menuBarRightClickToggleGlobalPause:
            return "Pausar o reanudar"
        case .menuBarRightClickToggleReverseScroll:
            return "Invertir dirección de desplazamiento"
        case .menuBarRightClickOpenMouseTest:
            return "Abrir prueba del ratón"
        }
    }

    private static func simplifiedChinese(_ key: QuickWinsStringKey) -> String {
        switch key {
        case .advancedDisclosureHeader:
            return "高级"
        case .advancedDisclosureAccessibilityHint:
            return "展开或收起精细滚动手感滑块"
        case .advancedSmoothDisabledHint:
            return "请先在上方开启顺滑滚动，以调整单步距离、速度增益和动画时长。"
        case .advancedDashDisabledHint:
            return "请在下方选择一个加速滚动修饰键，以启用加速滚动倍率。"
        case .resetToDefaultsTitle:
            return "恢复默认设置"
        case .resetToDefaultsAccessibilityLabel:
            return "恢复默认设置。还原默认的滚动设置"
        case .resetToDefaultsAccessibilityHint:
            return "还原默认的滚动预设、滑块数值与修饰键设置"
        case .sliderStepAccessibilityHint:
            return "调整滚轮每滚动一格的移动距离"
        case .sliderSpeedAccessibilityHint:
            return "调整连续滚动时的加速幅度"
        case .sliderDurationAccessibilityHint:
            return "调整滚动后顺滑惯性持续的时长"
        case .sliderDashMultiplierAccessibilityHint:
            return "调整按住加速滚动键时的滚动速度倍率"
        case .sliderPixelsUnit:
            return "像素"
        case .sliderMultiplierUnit:
            return "倍"
        case .presetSelectedAccessibilityValue:
            return "已选择"
        case .presetCardAccessibilityHint:
            return "立即应用此滚动预设"
        case .menuBarRightClickTitle:
            return "菜单栏右键操作"
        case .menuBarRightClickSubtitle:
            return "选择右键点击菜单栏中的 SideClick 图标时执行的操作。"
        case .menuBarRightClickOff:
            return "关闭"
        case .menuBarRightClickToggleGlobalPause:
            return "暂停或继续"
        case .menuBarRightClickToggleReverseScroll:
            return "反转滚动方向"
        case .menuBarRightClickOpenMouseTest:
            return "打开鼠标测试"
        }
    }

    private static func german(_ key: QuickWinsStringKey) -> String {
        switch key {
        case .advancedDisclosureHeader:
            return "Erweitert"
        case .advancedDisclosureAccessibilityHint:
            return "Blendet die Feineinstellungen für das Scrollgefühl ein oder aus"
        case .advancedSmoothDisabledHint:
            return "Aktiviere oben „Flüssiges Scrollen“, um Schrittweite, Geschwindigkeitszuwachs und Animationsdauer anzupassen."
        case .advancedDashDisabledHint:
            return "Wähle unten eine Schnell-Scroll-Taste aus, um den Multiplikator zu aktivieren."
        case .resetToDefaultsTitle:
            return "Auf Standard zurücksetzen"
        case .resetToDefaultsAccessibilityLabel:
            return "Auf Standard zurücksetzen. Standard-Scrolleinstellungen wiederherstellen"
        case .resetToDefaultsAccessibilityHint:
            return "Stellt das Standard-Scrollprofil, alle Regler und Sondertasten wieder her"
        case .sliderStepAccessibilityHint:
            return "Legt fest, wie weit jeder Mausrad-Schritt scrollt"
        case .sliderSpeedAccessibilityHint:
            return "Legt fest, wie stark kontinuierliches Scrollen beschleunigt"
        case .sliderDurationAccessibilityHint:
            return "Legt fest, wie lange das sanfte Auslaufen nach dem Scrollen anhält"
        case .sliderDashMultiplierAccessibilityHint:
            return "Legt fest, wie viel schneller beim Halten der Schnell-Scroll-Taste gescrollt wird"
        case .sliderPixelsUnit:
            return "Pixel"
        case .sliderMultiplierUnit:
            return "fach"
        case .presetSelectedAccessibilityValue:
            return "Ausgewählt"
        case .presetCardAccessibilityHint:
            return "Wendet dieses Scrollprofil sofort an"
        case .menuBarRightClickTitle:
            return "Rechtsklick-Aktion in der Menüleiste"
        case .menuBarRightClickSubtitle:
            return "Wähle aus, was beim Rechtsklick auf das SideClick-Symbol in der Menüleiste passiert."
        case .menuBarRightClickOff:
            return "Aus"
        case .menuBarRightClickToggleGlobalPause:
            return "Pausieren oder fortsetzen"
        case .menuBarRightClickToggleReverseScroll:
            return "Scrollrichtung umkehren"
        case .menuBarRightClickOpenMouseTest:
            return "Maustest öffnen"
        }
    }

    private static func french(_ key: QuickWinsStringKey) -> String {
        switch key {
        case .advancedDisclosureHeader:
            return "Avancé"
        case .advancedDisclosureAccessibilityHint:
            return "Affiche ou masque les réglages détaillés du défilement"
        case .advancedSmoothDisabledHint:
            return "Activez le défilement fluide ci-dessus pour ajuster la distance par cran, le gain de vitesse et la durée d’animation."
        case .advancedDashDisabledHint:
            return "Choisissez ci-dessous une touche de défilement accéléré pour activer ce multiplicateur."
        case .resetToDefaultsTitle:
            return "Réinitialiser par défaut"
        case .resetToDefaultsAccessibilityLabel:
            return "Réinitialiser par défaut. Restaurer les réglages de défilement par défaut"
        case .resetToDefaultsAccessibilityHint:
            return "Restaure le profil de défilement, les curseurs et les touches de modification par défaut"
        case .sliderStepAccessibilityHint:
            return "Ajuste la distance parcourue à chaque cran de la molette"
        case .sliderSpeedAccessibilityHint:
            return "Ajuste l’accélération lors d’un défilement continu"
        case .sliderDurationAccessibilityHint:
            return "Ajuste la durée du glissement fluide après un mouvement de molette"
        case .sliderDashMultiplierAccessibilityHint:
            return "Ajuste la vitesse supplémentaire lorsque la touche de défilement accéléré est maintenue"
        case .sliderPixelsUnit:
            return "pixels"
        case .sliderMultiplierUnit:
            return "fois"
        case .presetSelectedAccessibilityValue:
            return "Sélectionné"
        case .presetCardAccessibilityHint:
            return "Applique immédiatement ce profil de défilement"
        case .menuBarRightClickTitle:
            return "Action du clic droit dans la barre des menus"
        case .menuBarRightClickSubtitle:
            return "Choisissez l’action effectuée lors d’un clic droit sur l’icône SideClick dans la barre des menus."
        case .menuBarRightClickOff:
            return "Désactivé"
        case .menuBarRightClickToggleGlobalPause:
            return "Mettre en pause ou reprendre"
        case .menuBarRightClickToggleReverseScroll:
            return "Inverser le sens de défilement"
        case .menuBarRightClickOpenMouseTest:
            return "Ouvrir le test de la souris"
        }
    }

    private static func italian(_ key: QuickWinsStringKey) -> String {
        switch key {
        case .advancedDisclosureHeader:
            return "Avanzate"
        case .advancedDisclosureAccessibilityHint:
            return "Mostra o nasconde i controlli avanzati dello scorrimento"
        case .advancedSmoothDisabledHint:
            return "Attiva lo scorrimento fluido qui sopra per regolare distanza del passo, guadagno velocità e durata animazione."
        case .advancedDashDisabledHint:
            return "Scegli qui sotto un tasto per lo scorrimento veloce per attivare questo moltiplicatore."
        case .resetToDefaultsTitle:
            return "Ripristina predefiniti"
        case .resetToDefaultsAccessibilityLabel:
            return "Ripristina predefiniti. Ripristina le impostazioni predefinite di scorrimento"
        case .resetToDefaultsAccessibilityHint:
            return "Ripristina il profilo di scorrimento, i cursori e i tasti modificatori predefiniti"
        case .sliderStepAccessibilityHint:
            return "Regola quanto scorre ogni scatto della rotellina"
        case .sliderSpeedAccessibilityHint:
            return "Regola quanto accelera lo scorrimento continuo"
        case .sliderDurationAccessibilityHint:
            return "Regola la durata della scia fluida dopo lo scorrimento"
        case .sliderDashMultiplierAccessibilityHint:
            return "Regola quanto aumenta la velocità mentre tieni premuto il tasto di scorrimento veloce"
        case .sliderPixelsUnit:
            return "pixel"
        case .sliderMultiplierUnit:
            return "volte"
        case .presetSelectedAccessibilityValue:
            return "Selezionato"
        case .presetCardAccessibilityHint:
            return "Applica subito questo profilo di scorrimento"
        case .menuBarRightClickTitle:
            return "Azione clic destro nella barra dei menu"
        case .menuBarRightClickSubtitle:
            return "Scegli cosa succede quando fai clic destro sull'icona di SideClick nella barra dei menu."
        case .menuBarRightClickOff:
            return "Disattivato"
        case .menuBarRightClickToggleGlobalPause:
            return "Metti in pausa o riprendi"
        case .menuBarRightClickToggleReverseScroll:
            return "Inverti direzione di scorrimento"
        case .menuBarRightClickOpenMouseTest:
            return "Apri test del mouse"
        }
    }

    private static func russian(_ key: QuickWinsStringKey) -> String {
        switch key {
        case .advancedDisclosureHeader:
            return "Дополнительно"
        case .advancedDisclosureAccessibilityHint:
            return "Показывает или скрывает тонкие настройки прокрутки"
        case .advancedSmoothDisabledHint:
            return "Включите плавную прокрутку выше, чтобы настроить шаг, ускорение и длительность анимации."
        case .advancedDashDisabledHint:
            return "Выберите клавишу ускоренной прокрутки ниже, чтобы активировать множитель скорости."
        case .resetToDefaultsTitle:
            return "Сбросить по умолчанию"
        case .resetToDefaultsAccessibilityLabel:
            return "Сбросить по умолчанию. Вернуть стандартные настройки прокрутки"
        case .resetToDefaultsAccessibilityHint:
            return "Возвращает стандартный профиль прокрутки, ползунки и клавиши-модификаторы"
        case .sliderStepAccessibilityHint:
            return "Регулирует расстояние прокрутки за один щелчок колёсика"
        case .sliderSpeedAccessibilityHint:
            return "Регулирует усиление скорости при непрерывной прокрутке"
        case .sliderDurationAccessibilityHint:
            return "Регулирует длительность плавного доката после прокрутки"
        case .sliderDashMultiplierAccessibilityHint:
            return "Регулирует множитель скорости при удержании клавиши ускоренной прокрутки"
        case .sliderPixelsUnit:
            return "пикс."
        case .sliderMultiplierUnit:
            return "раз"
        case .presetSelectedAccessibilityValue:
            return "Выбрано"
        case .presetCardAccessibilityHint:
            return "Сразу применяет этот профиль прокрутки"
        case .menuBarRightClickTitle:
            return "Правый клик по значку в строке меню"
        case .menuBarRightClickSubtitle:
            return "Выберите действие при нажатии правой кнопкой мыши по значку SideClick в строке меню."
        case .menuBarRightClickOff:
            return "Выключено"
        case .menuBarRightClickToggleGlobalPause:
            return "Пауза или возобновление"
        case .menuBarRightClickToggleReverseScroll:
            return "Инвертировать направление прокрутки"
        case .menuBarRightClickOpenMouseTest:
            return "Открыть проверку мыши"
        }
    }
}
