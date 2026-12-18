import Foundation

/// Phase 2 Pointer Precision & Precision Mode (Hold) localization keys (`US-5.1`, `US-5.2`).
/// Kept self-contained in `Strings+Pointer.swift` for parallel-lane merge safety.
public enum PointerStringKey: String, CaseIterable, Sendable {
    // Tab & Header
    case tabPointer
    case pointerHeaderTitle
    case pointerHeaderSubtitle
    case pointerEnableToggle

    // Presets (Mac Default, Like Windows, Precision)
    case presetsSectionTitle
    case presetMacDefaultTitle
    case presetMacDefaultDesc
    case presetLikeWindowsTitle
    case presetLikeWindowsDesc
    case presetPrecisionTitle
    case presetPrecisionDesc

    // Speed & Acceleration Controls
    case pointerSpeedLabel
    case pointerSpeedAccessibilityHint
    case pointerAccelerationLabel
    case pointerAccelerationAccessibilityHint
    case disableAccelerationToggle
    case disableAccelerationDesc

    // Precision Mode (Hold)
    case precisionModeSectionTitle
    case precisionModeToggle
    case precisionModeDesc
    case precisionModeButtonLabel
    case slowdownAmountLabel
    case slowdownAmountDesc
    case slowdownAmountAccessibilityHint

    // Safety Notices & Reset
    case externalMouseOnlyTitle
    case externalMouseOnlyNotice
    case restoredSystemSettingsNotice
    case resetToDefaultsTitle
    case resetToDefaultsAccessibilityHint
}

/// 8-language (`en`, `tr`, `es`, `zh-Hans`, `de`, `fr`, `it`, `ru`) jargon-free copy
/// for Pointer Speed, Acceleration, and Precision Mode (Hold).
public enum PointerStrings: Sendable {
    public static func text(
        _ key: PointerStringKey,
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

    /// Formats the Precision Mode slowdown percentage and resulting pointer speed for UI and VoiceOver.
    public static func slowdownSummary(
        reductionPercent: Int,
        language: AppLanguage = AppLanguage.current
    ) -> String {
        let clamped = min(max(reductionPercent, 30), 70)
        let resultingSpeed = 100 - clamped
        switch language {
        case .english:
            return "\(clamped)% slower (\(resultingSpeed)% speed)"
        case .turkish:
            return "%\(clamped) daha yavaş (%\(resultingSpeed) hız)"
        case .spanish:
            return "\(clamped) % más lento (\(resultingSpeed) % de velocidad)"
        case .simplifiedChinese:
            return "减慢 \(clamped)%（当前速度 \(resultingSpeed)%）"
        case .german:
            return "\(clamped) % langsamer (\(resultingSpeed) % Tempo)"
        case .french:
            return "\(clamped) % plus lent (\(resultingSpeed) % de vitesse)"
        case .italian:
            return "\(clamped)% più lento (\(resultingSpeed)% di velocità)"
        case .russian:
            return "На \(clamped)% медленнее (скорость \(resultingSpeed)%)"
        }
    }

    private static func english(_ key: PointerStringKey) -> String {
        switch key {
        case .tabPointer:
            return "Pointer"
        case .pointerHeaderTitle:
            return "Pointer Speed & Precision"
        case .pointerHeaderSubtitle:
            return "Fine-tune how your external mouse cursor moves and slow it down on demand for detailed work."
        case .pointerEnableToggle:
            return "Customize External Mouse Pointer"
        case .presetsSectionTitle:
            return "Pointer Presets"
        case .presetMacDefaultTitle:
            return "Mac Default"
        case .presetMacDefaultDesc:
            return "Standard macOS pointer speed and acceleration curve."
        case .presetLikeWindowsTitle:
            return "Like Windows"
        case .presetLikeWindowsDesc:
            return "Lighter acceleration with a familiar, predictable feel for Windows switchers."
        case .presetPrecisionTitle:
            return "Precision"
        case .presetPrecisionDesc:
            return "Flat 1-to-1 movement with acceleration turned off for steady aiming and design work."
        case .pointerSpeedLabel:
            return "Pointer Speed"
        case .pointerSpeedAccessibilityHint:
            return "Adjusts how fast the external mouse cursor moves across the screen"
        case .pointerAccelerationLabel:
            return "Pointer Acceleration"
        case .pointerAccelerationAccessibilityHint:
            return "Adjusts how much faster the cursor moves during quick hand motions"
        case .disableAccelerationToggle:
            return "Disable Acceleration"
        case .disableAccelerationDesc:
            return "Move the cursor at a constant distance regardless of hand speed."
        case .precisionModeSectionTitle:
            return "Precision Mode (Hold)"
        case .precisionModeToggle:
            return "Enable Precision Mode (Hold)"
        case .precisionModeDesc:
            return "Temporarily slow down the cursor while holding a side mouse button for fine edits."
        case .precisionModeButtonLabel:
            return "Hold Button"
        case .slowdownAmountLabel:
            return "Slowdown Amount"
        case .slowdownAmountDesc:
            return "Choose how much to slow pointer movement while holding the button (30% to 70%)."
        case .slowdownAmountAccessibilityHint:
            return "Adjusts how much the cursor slows down while Precision Mode is held"
        case .externalMouseOnlyTitle:
            return "External Mouse Only"
        case .externalMouseOnlyNotice:
            return "These pointer settings apply only to external mice. Your built-in trackpad is never changed."
        case .restoredSystemSettingsNotice:
            return "Your original macOS pointer settings have been restored."
        case .resetToDefaultsTitle:
            return "Reset to Defaults"
        case .resetToDefaultsAccessibilityHint:
            return "Restores default pointer settings and turns off custom pointer adjustments"
        }
    }

    private static func turkish(_ key: PointerStringKey) -> String {
        switch key {
        case .tabPointer:
            return "İmleç"
        case .pointerHeaderTitle:
            return "İmleç Hızı ve Hassasiyet"
        case .pointerHeaderSubtitle:
            return "Harici farenizin imleç hareketini ince ayarlayın ve detaylı işler için gerektiğinde yavaşlatın."
        case .pointerEnableToggle:
            return "Harici Fare İmleç Ayarlarını Özelleştir"
        case .presetsSectionTitle:
            return "Hazır İmleç Profilleri"
        case .presetMacDefaultTitle:
            return "Mac Varsayılanı"
        case .presetMacDefaultDesc:
            return "Standart macOS imleç hızı ve ivmelenme eğrisi."
        case .presetLikeWindowsTitle:
            return "Windows Gibi"
        case .presetLikeWindowsDesc:
            return "Windows'tan geçenler için daha hafif ivmelenme ve alışıldık tepki hissi."
        case .presetPrecisionTitle:
            return "Hassas"
        case .presetPrecisionDesc:
            return "Tasarım ve ince işler için ivmelenmesiz, birebir doğrusal imleç hareketi."
        case .pointerSpeedLabel:
            return "İmleç Hızı"
        case .pointerSpeedAccessibilityHint:
            return "Harici fare imlecinin ekranda ne kadar hızlı hareket edeceğini ayarlar"
        case .pointerAccelerationLabel:
            return "İmleç İvmelenmesi"
        case .pointerAccelerationAccessibilityHint:
            return "Hızlı el hareketlerinde imlecin ne kadar hızlanacağını ayarlar"
        case .disableAccelerationToggle:
            return "İvmelenmeyi Kapat"
        case .disableAccelerationDesc:
            return "El hızınızdan bağımsız olarak imleci sabit oranda hareket ettirir."
        case .precisionModeSectionTitle:
            return "Hassas Mod (Basılı Tut)"
        case .precisionModeToggle:
            return "Hassas Modu Etkinleştir (Basılı Tut)"
        case .precisionModeDesc:
            return "İnce düzenlemeler için fare yan tuşunu basılı tutarken imleci geçici olarak yavaşlatır."
        case .precisionModeButtonLabel:
            return "Basılı Tutulacak Tuş"
        case .slowdownAmountLabel:
            return "Yavaşlatma Oranı"
        case .slowdownAmountDesc:
            return "Tuş basılıyken imlecin ne kadar yavaşlayacağını seçin (%30 ile %70 arası)."
        case .slowdownAmountAccessibilityHint:
            return "Hassas Mod basılı tutulurken imlecin ne kadar yavaşlayacağını ayarlar"
        case .externalMouseOnlyTitle:
            return "Yalnızca Harici Fare"
        case .externalMouseOnlyNotice:
            return "Bu imleç ayarları yalnızca harici fareler için geçerlidir. Dahili trackpad hiçbir zaman değiştirilmez."
        case .restoredSystemSettingsNotice:
            return "Özgün macOS imleç ayarlarınız geri yüklendi."
        case .resetToDefaultsTitle:
            return "Varsayılanlara Sıfırla"
        case .resetToDefaultsAccessibilityHint:
            return "Varsayılan imleç ayarlarını geri yükler ve özel imleç değişikliklerini kapatır"
        }
    }

    private static func spanish(_ key: PointerStringKey) -> String {
        switch key {
        case .tabPointer:
            return "Puntero"
        case .pointerHeaderTitle:
            return "Velocidad y precisión del puntero"
        case .pointerHeaderSubtitle:
            return "Ajusta cómo se mueve el cursor de tu ratón externo y redúcelo al instante para trabajos de detalle."
        case .pointerEnableToggle:
            return "Personalizar puntero del ratón externo"
        case .presetsSectionTitle:
            return "Perfiles de puntero"
        case .presetMacDefaultTitle:
            return "Mac predeterminado"
        case .presetMacDefaultDesc:
            return "Velocidad y curva de aceleración estándar de macOS."
        case .presetLikeWindowsTitle:
            return "Como en Windows"
        case .presetLikeWindowsDesc:
            return "Aceleración más suave con una sensación predecible y familiar al pasar desde Windows."
        case .presetPrecisionTitle:
            return "Precisión"
        case .presetPrecisionDesc:
            return "Movimiento lineal 1 a 1 sin aceleración para diseño y selección exacta."
        case .pointerSpeedLabel:
            return "Velocidad del puntero"
        case .pointerSpeedAccessibilityHint:
            return "Ajusta la velocidad con la que el cursor del ratón externo recorre la pantalla"
        case .pointerAccelerationLabel:
            return "Aceleración del puntero"
        case .pointerAccelerationAccessibilityHint:
            return "Ajusta cuánto aumenta la velocidad del cursor con movimientos ágiles de la mano"
        case .disableAccelerationToggle:
            return "Desactivar aceleración"
        case .disableAccelerationDesc:
            return "Mueve el cursor una distancia constante sin importar la velocidad de tu mano."
        case .precisionModeSectionTitle:
            return "Modo de precisión (mantener)"
        case .precisionModeToggle:
            return "Activar modo de precisión (mantener)"
        case .precisionModeDesc:
            return "Reduce temporalmente la velocidad del cursor mientras mantienes pulsado un botón lateral."
        case .precisionModeButtonLabel:
            return "Botón a mantener"
        case .slowdownAmountLabel:
            return "Nivel de reducción"
        case .slowdownAmountDesc:
            return "Elige cuánto se frena el puntero mientras mantienes el botón (del 30 % al 70 %)."
        case .slowdownAmountAccessibilityHint:
            return "Ajusta cuánto se reduce la velocidad del cursor al mantener el modo de precisión"
        case .externalMouseOnlyTitle:
            return "Solo ratón externo"
        case .externalMouseOnlyNotice:
            return "Estos ajustes de puntero solo se aplican a ratones externos. El trackpad integrado nunca se modifica."
        case .restoredSystemSettingsNotice:
            return "Se han restaurado tus ajustes originales del puntero de macOS."
        case .resetToDefaultsTitle:
            return "Restablecer valores predeterminados"
        case .resetToDefaultsAccessibilityHint:
            return "Restaura los ajustes predeterminados del puntero y desactiva los cambios personalizados"
        }
    }

    private static func simplifiedChinese(_ key: PointerStringKey) -> String {
        switch key {
        case .tabPointer:
            return "指针"
        case .pointerHeaderTitle:
            return "指针速度与精准控制"
        case .pointerHeaderSubtitle:
            return "微调外接鼠标光标的移动手感，并在精细操作时随时减慢光标速度。"
        case .pointerEnableToggle:
            return "自定义外接鼠标指针"
        case .presetsSectionTitle:
            return "指针预设"
        case .presetMacDefaultTitle:
            return "Mac 默认"
        case .presetMacDefaultDesc:
            return "标准 macOS 指针速度与加速度曲线。"
        case .presetLikeWindowsTitle:
            return "类 Windows 手感"
        case .presetLikeWindowsDesc:
            return "更轻柔的加速度曲线，为从 Windows 切换的用户提供熟悉且稳定的手感。"
        case .presetPrecisionTitle:
            return "精准模式"
        case .presetPrecisionDesc:
            return "关闭加速度实现 1:1 线性移动，适合绘图、修图与精细定位。"
        case .pointerSpeedLabel:
            return "指针速度"
        case .pointerSpeedAccessibilityHint:
            return "调整外接鼠标光标在屏幕上的移动速度"
        case .pointerAccelerationLabel:
            return "指针加速度"
        case .pointerAccelerationAccessibilityHint:
            return "调整手部快速移动时光标的加速幅度"
        case .disableAccelerationToggle:
            return "关闭加速度"
        case .disableAccelerationDesc:
            return "无论移动快慢，光标都按恒定比例移动。"
        case .precisionModeSectionTitle:
            return "精准模式（按住）"
        case .precisionModeToggle:
            return "启用精准模式（按住）"
        case .precisionModeDesc:
            return "按住鼠标侧键时临时降低光标移动速度，便于精细调整。"
        case .precisionModeButtonLabel:
            return "按住触发按键"
        case .slowdownAmountLabel:
            return "减速幅度"
        case .slowdownAmountDesc:
            return "选择按住按键时指针减速的比例（30% 至 70%）。"
        case .slowdownAmountAccessibilityHint:
            return "调整按住精准模式时光标减慢的比例"
        case .externalMouseOnlyTitle:
            return "仅限外接鼠标"
        case .externalMouseOnlyNotice:
            return "这些指针设置仅对外部鼠标生效，绝不会影响内置触控板。"
        case .restoredSystemSettingsNotice:
            return "已恢复您原有的 macOS 系统指针设置。"
        case .resetToDefaultsTitle:
            return "恢复默认设置"
        case .resetToDefaultsAccessibilityHint:
            return "还原默认指针设置并关闭自定义指针调整"
        }
    }

    private static func german(_ key: PointerStringKey) -> String {
        switch key {
        case .tabPointer:
            return "Zeiger"
        case .pointerHeaderTitle:
            return "Zeigertempo und Präzision"
        case .pointerHeaderSubtitle:
            return "Stimme das Bewegungsverhalten deiner externen Maus fein ab und verlangsame den Zeiger bei Bedarf."
        case .pointerEnableToggle:
            return "Zeiger für externe Maus anpassen"
        case .presetsSectionTitle:
            return "Zeiger-Vorlagen"
        case .presetMacDefaultTitle:
            return "Mac-Standard"
        case .presetMacDefaultDesc:
            return "Standardmäßiges macOS-Zeigertempo und gewohnte Beschleunigungskurve."
        case .presetLikeWindowsTitle:
            return "Wie unter Windows"
        case .presetLikeWindowsDesc:
            return "Sanftere Beschleunigung für ein vertrautes, berechenbares Gefühl beim Wechsel von Windows."
        case .presetPrecisionTitle:
            return "Präzision"
        case .presetPrecisionDesc:
            return "Lineare 1-zu-1-Bewegung ohne Beschleunigung für ruhiges, punktgenaues Arbeiten."
        case .pointerSpeedLabel:
            return "Zeigerbewegung"
        case .pointerSpeedAccessibilityHint:
            return "Legt fest, wie schnell sich der Zeiger der externen Maus über den Bildschirm bewegt"
        case .pointerAccelerationLabel:
            return "Zeigerbeschleunigung"
        case .pointerAccelerationAccessibilityHint:
            return "Legt fest, wie stark der Zeiger bei flotten Handbewegungen beschleunigt"
        case .disableAccelerationToggle:
            return "Beschleunigung deaktivieren"
        case .disableAccelerationDesc:
            return "Bewegt den Zeiger unabhängig vom Handtempo immer um die gleiche Strecke."
        case .precisionModeSectionTitle:
            return "Präzisionsmodus (Halten)"
        case .precisionModeToggle:
            return "Präzisionsmodus aktivieren (Halten)"
        case .precisionModeDesc:
            return "Verlangsamt den Zeiger vorübergehend, solange du eine Seitentaste gedrückt hältst."
        case .precisionModeButtonLabel:
            return "Haltetaste"
        case .slowdownAmountLabel:
            return "Verlangsamung"
        case .slowdownAmountDesc:
            return "Wähle, wie stark der Zeiger beim Halten der Taste abgebremst wird (30 % bis 70 %)."
        case .slowdownAmountAccessibilityHint:
            return "Legt fest, wie stark der Zeiger im Präzisionsmodus verlangsamt wird"
        case .externalMouseOnlyTitle:
            return "Nur externe Maus"
        case .externalMouseOnlyNotice:
            return "Diese Zeigereinstellungen gelten ausschließlich für externe Mäuse. Dein integriertes Trackpad bleibt unverändert."
        case .restoredSystemSettingsNotice:
            return "Deine ursprünglichen macOS-Zeigereinstellungen wurden wiederhergestellt."
        case .resetToDefaultsTitle:
            return "Auf Standard zurücksetzen"
        case .resetToDefaultsAccessibilityHint:
            return "Stellt die Standard-Zeigereinstellungen wieder her und schaltet eigene Anpassungen aus"
        }
    }

    private static func french(_ key: PointerStringKey) -> String {
        switch key {
        case .tabPointer:
            return "Pointeur"
        case .pointerHeaderTitle:
            return "Vitesse et précision du pointeur"
        case .pointerHeaderSubtitle:
            return "Ajustez le déplacement de votre souris externe et ralentissez le curseur à la demande pour vos travaux minutieux."
        case .pointerEnableToggle:
            return "Personnaliser le pointeur de la souris externe"
        case .presetsSectionTitle:
            return "Profils du pointeur"
        case .presetMacDefaultTitle:
            return "Mac par défaut"
        case .presetMacDefaultDesc:
            return "Vitesse et courbe d’accélération standard de macOS."
        case .presetLikeWindowsTitle:
            return "Comme Windows"
        case .presetLikeWindowsDesc:
            return "Accélération allégée pour une sensation familière et prévisible en venant de Windows."
        case .presetPrecisionTitle:
            return "Précision"
        case .presetPrecisionDesc:
            return "Déplacement linéaire 1 pour 1 sans accélération pour le dessin et les réglages fins."
        case .pointerSpeedLabel:
            return "Vitesse du pointeur"
        case .pointerSpeedAccessibilityHint:
            return "Ajuste la vitesse de déplacement du curseur de la souris externe à l’écran"
        case .pointerAccelerationLabel:
            return "Accélération du pointeur"
        case .pointerAccelerationAccessibilityHint:
            return "Ajuste l’augmentation de vitesse lors de mouvements vifs de la main"
        case .disableAccelerationToggle:
            return "Désactiver l’accélération"
        case .disableAccelerationDesc:
            return "Déplace le curseur sur une distance constante quelle que soit la vitesse de la main."
        case .precisionModeSectionTitle:
            return "Mode précision (maintien)"
        case .precisionModeToggle:
            return "Activer le mode précision (maintien)"
        case .precisionModeDesc:
            return "Ralentit temporairement le curseur tant que vous maintenez un bouton latéral."
        case .precisionModeButtonLabel:
            return "Bouton à maintenir"
        case .slowdownAmountLabel:
            return "Niveau de ralentissement"
        case .slowdownAmountDesc:
            return "Choisissez l’intensité du ralentissement pendant le maintien du bouton (30 % à 70 %)."
        case .slowdownAmountAccessibilityHint:
            return "Ajuste le ralentissement du curseur lorsque le mode précision est maintenu"
        case .externalMouseOnlyTitle:
            return "Souris externe uniquement"
        case .externalMouseOnlyNotice:
            return "Ces réglages du pointeur s’appliquent uniquement aux souris externes. Le trackpad intégré n’est jamais modifié."
        case .restoredSystemSettingsNotice:
            return "Vos réglages d’origine du pointeur macOS ont été restaurés."
        case .resetToDefaultsTitle:
            return "Réinitialiser par défaut"
        case .resetToDefaultsAccessibilityHint:
            return "Restaure les réglages par défaut du pointeur et désactive les ajustements personnalisés"
        }
    }

    private static func italian(_ key: PointerStringKey) -> String {
        switch key {
        case .tabPointer:
            return "Puntatore"
        case .pointerHeaderTitle:
            return "Velocità e precisione del puntatore"
        case .pointerHeaderSubtitle:
            return "Regola il movimento del mouse esterno e rallenta il cursore quando serve per lavori di precisione."
        case .pointerEnableToggle:
            return "Personalizza puntatore del mouse esterno"
        case .presetsSectionTitle:
            return "Profili del puntatore"
        case .presetMacDefaultTitle:
            return "Predefinito Mac"
        case .presetMacDefaultDesc:
            return "Velocità e curva di accelerazione standard di macOS."
        case .presetLikeWindowsTitle:
            return "Come Windows"
        case .presetLikeWindowsDesc:
            return "Accelerazione più leggera con una sensazione familiare e prevedibile per chi arriva da Windows."
        case .presetPrecisionTitle:
            return "Precisione"
        case .presetPrecisionDesc:
            return "Movimento lineare 1 a 1 senza accelerazione per grafica e controlli accurati."
        case .pointerSpeedLabel:
            return "Velocità del puntatore"
        case .pointerSpeedAccessibilityHint:
            return "Regola la velocità con cui il cursore del mouse esterno si muove sullo schermo"
        case .pointerAccelerationLabel:
            return "Accelerazione del puntatore"
        case .pointerAccelerationAccessibilityHint:
            return "Regola quanto accelera il cursore con movimenti veloci della mano"
        case .disableAccelerationToggle:
            return "Disattiva accelerazione"
        case .disableAccelerationDesc:
            return "Sposta il cursore in modo costante indipendentemente dalla velocità della mano."
        case .precisionModeSectionTitle:
            return "Modalità precisione (tieni premuto)"
        case .precisionModeToggle:
            return "Attiva modalità precisione (tieni premuto)"
        case .precisionModeDesc:
            return "Rallenta temporaneamente il cursore mentre tieni premuto un pulsante laterale del mouse."
        case .precisionModeButtonLabel:
            return "Pulsante da tenere premuto"
        case .slowdownAmountLabel:
            return "Riduzione velocità"
        case .slowdownAmountDesc:
            return "Scegli quanto rallentare il puntatore mentre tieni premuto il pulsante (dal 30% al 70%)."
        case .slowdownAmountAccessibilityHint:
            return "Regola quanto si riduce la velocità del cursore in modalità precisione"
        case .externalMouseOnlyTitle:
            return "Solo mouse esterno"
        case .externalMouseOnlyNotice:
            return "Queste impostazioni del puntatore valgono solo per i mouse esterni. Il trackpad integrato non viene mai modificato."
        case .restoredSystemSettingsNotice:
            return "Le impostazioni originali del puntatore di macOS sono state ripristinate."
        case .resetToDefaultsTitle:
            return "Ripristina predefiniti"
        case .resetToDefaultsAccessibilityHint:
            return "Ripristina le impostazioni predefinite del puntatore e disattiva le modifiche personalizzate"
        }
    }

    private static func russian(_ key: PointerStringKey) -> String {
        switch key {
        case .tabPointer:
            return "Указатель"
        case .pointerHeaderTitle:
            return "Скорость и точность указателя"
        case .pointerHeaderSubtitle:
            return "Настройте движение курсора внешней мыши и замедляйте его по удержанию кнопки для точной работы."
        case .pointerEnableToggle:
            return "Настраивать указатель внешней мыши"
        case .presetsSectionTitle:
            return "Профили указателя"
        case .presetMacDefaultTitle:
            return "Стандарт Mac"
        case .presetMacDefaultDesc:
            return "Стандартная скорость и кривая ускорения указателя macOS."
        case .presetLikeWindowsTitle:
            return "Как в Windows"
        case .presetLikeWindowsDesc:
            return "Более мягкое ускорение с привычным и предсказуемым откликом для пользователей Windows."
        case .presetPrecisionTitle:
            return "Точность"
        case .presetPrecisionDesc:
            return "Линейное движение 1 к 1 без ускорения для графики и точного наведения."
        case .pointerSpeedLabel:
            return "Скорость указателя"
        case .pointerSpeedAccessibilityHint:
            return "Регулирует скорость перемещения курсора внешней мыши по экрану"
        case .pointerAccelerationLabel:
            return "Ускорение указателя"
        case .pointerAccelerationAccessibilityHint:
            return "Регулирует усиление скорости курсора при быстрых движениях руки"
        case .disableAccelerationToggle:
            return "Отключить ускорение"
        case .disableAccelerationDesc:
            return "Перемещает курсор на постоянное расстояние независимо от скорости движения руки."
        case .precisionModeSectionTitle:
            return "Режим точности (удержание)"
        case .precisionModeToggle:
            return "Включить режим точности (удержание)"
        case .precisionModeDesc:
            return "Временно замедляет курсор, пока вы удерживаете боковую кнопку мыши."
        case .precisionModeButtonLabel:
            return "Кнопка удержания"
        case .slowdownAmountLabel:
            return "Степень замедления"
        case .slowdownAmountDesc:
            return "Выберите, насколько замедлять указатель при удержании кнопки (от 30% до 70%)."
        case .slowdownAmountAccessibilityHint:
            return "Регулирует степень замедления курсора при удержании режима точности"
        case .externalMouseOnlyTitle:
            return "Только внешняя мышь"
        case .externalMouseOnlyNotice:
            return "Эти настройки указателя применяются только к внешним мышам. Встроенный трекпад никогда не изменяется."
        case .restoredSystemSettingsNotice:
            return "Исходные системные настройки указателя macOS восстановлены."
        case .resetToDefaultsTitle:
            return "Сбросить по умолчанию"
        case .resetToDefaultsAccessibilityHint:
            return "Возвращает стандартные настройки указателя и отключает пользовательские изменения"
        }
    }
}
