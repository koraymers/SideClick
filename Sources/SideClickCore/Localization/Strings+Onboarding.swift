import Foundation

/// Onboarding "How should it feel?" & live Mouse Test localization keys.
/// Kept self-contained in `Strings+Onboarding.swift` for parallel-lane merge safety.
public enum OnboardingStringKey: String, CaseIterable, Sendable {
    case feelStepTitle
    case feelStepSubtitle

    case presetLikeMacTitle
    case presetLikeMacSubtitle
    case presetLikeMacBadge

    case presetLikeWindowsTitle
    case presetLikeWindowsSubtitle
    case presetLikeWindowsBadge

    case presetSetUpLaterTitle
    case presetSetUpLaterSubtitle
    case presetSetUpLaterBadge

    case mouseTestTitle
    case mouseTestPrompt
    case mouseTestSmoothActive
    case mouseTestClassicActive
    case mouseTestWaitingInput
    case mouseTestScrollDetectedUp
    case mouseTestScrollDetectedDown
    case mouseTestLastButtonLabel
    case mouseTestSampleRow

    case doneButtonTitle
    case doneButtonAccessibilityLabel
    case resetToDefaultsTitle
    case resetToDefaultsAccessibilityLabel
    case presetSelectedAccessibilityValue
    case presetCardAccessibilityHint
    case mouseTestAreaAccessibilityLabel
    case protectionOverrideNoticeTitle
    case protectionOverrideNoticeBody
}

/// 8-language (`en`, `tr`, `es`, `zh-Hans`, `de`, `fr`, `it`, `ru`) jargon-free copy
/// for the onboarding feel selector and embedded Mouse Test playground.
public enum OnboardingStrings: Sendable {
    public static func text(
        _ key: OnboardingStringKey,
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

    public static func sampleRowTitle(
        index: Int,
        language: AppLanguage = AppLanguage.current
    ) -> String {
        "\(text(.mouseTestSampleRow, language: language)) \(index)"
    }

    private static func english(_ key: OnboardingStringKey) -> String {
        switch key {
        case .feelStepTitle:
            return "How should it feel?"
        case .feelStepSubtitle:
            return "Choose a starting style for your mouse and try it right below. You can adjust anything later."
        case .presetLikeMacTitle:
            return "Like Mac"
        case .presetLikeMacSubtitle:
            return "Smooth iPhone-style scrolling with natural scroll direction."
        case .presetLikeMacBadge:
            return "Smooth & Natural"
        case .presetLikeWindowsTitle:
            return "Like Windows"
        case .presetLikeWindowsSubtitle:
            return "Classic step-by-step wheel, reversed direction, and standard 5-button shortcuts."
        case .presetLikeWindowsBadge:
            return "Classic & Familiar"
        case .presetSetUpLaterTitle:
            return "Set up later"
        case .presetSetUpLaterSubtitle:
            return "Keep your default settings as they are and customize anytime."
        case .presetSetUpLaterBadge:
            return "Keep Defaults"
        case .mouseTestTitle:
            return "Mouse Test"
        case .mouseTestPrompt:
            return "Try scrolling or clicking your side buttons right here"
        case .mouseTestSmoothActive:
            return "Smooth scrolling on"
        case .mouseTestClassicActive:
            return "Classic wheel on"
        case .mouseTestWaitingInput:
            return "Waiting for scroll or button click…"
        case .mouseTestScrollDetectedUp:
            return "Scrolling up"
        case .mouseTestScrollDetectedDown:
            return "Scrolling down"
        case .mouseTestLastButtonLabel:
            return "Last button"
        case .mouseTestSampleRow:
            return "Scroll preview line"
        case .doneButtonTitle:
            return "Done"
        case .doneButtonAccessibilityLabel:
            return "Done. Finish setup and start using SideClick"
        case .resetToDefaultsTitle:
            return "Reset to Defaults"
        case .resetToDefaultsAccessibilityLabel:
            return "Reset to Defaults. Restore default scroll and button settings"
        case .presetSelectedAccessibilityValue:
            return "Selected"
        case .presetCardAccessibilityHint:
            return "Applies this style immediately so you can try it in the Mouse Test area below"
        case .mouseTestAreaAccessibilityLabel:
            return "Interactive Mouse Test area. Scroll or click your mouse side buttons to preview your selected style"
        case .protectionOverrideNoticeTitle:
            return "About macOS's Protection Override warning"
        case .protectionOverrideNoticeBody:
            return "Newer macOS versions show a red generic warning listing apps like Mail, Messages, or Photos when granting window control. SideClick stays 100% local and never reads personal data. Titles and App Icons switcher layouts also work without Screen Recording."
        }
    }

    private static func turkish(_ key: OnboardingStringKey) -> String {
        switch key {
        case .feelStepTitle:
            return "Nasıl hissettirsin?"
        case .feelStepSubtitle:
            return "Faren için başlangıç tarzını seç ve hemen aşağıda dene. Her şeyi istediğin zaman değiştirebilirsin."
        case .presetLikeMacTitle:
            return "Mac Gibi"
        case .presetLikeMacSubtitle:
            return "iPhone hissi veren akıcı kaydırma ve doğal kaydırma yönü."
        case .presetLikeMacBadge:
            return "Akıcı ve Doğal"
        case .presetLikeWindowsTitle:
            return "Windows Gibi"
        case .presetLikeWindowsSubtitle:
            return "Klasik kademeli tekerlek, ters kaydırma yönü ve standart 5 tuşlu kısayollar."
        case .presetLikeWindowsBadge:
            return "Klasik ve Alışıldık"
        case .presetSetUpLaterTitle:
            return "Sonra ayarla"
        case .presetSetUpLaterSubtitle:
            return "Varsayılan ayarları değiştirmeden koru ve dilediğin zaman özelleştir."
        case .presetSetUpLaterBadge:
            return "Varsayılanı Koru"
        case .mouseTestTitle:
            return "Fare Testi"
        case .mouseTestPrompt:
            return "Hemen burada kaydırmayı veya yan tuşlarına tıklamayı dene"
        case .mouseTestSmoothActive:
            return "Akıcı kaydırma açık"
        case .mouseTestClassicActive:
            return "Klasik tekerlek açık"
        case .mouseTestWaitingInput:
            return "Kaydırma veya tuş tıklaması bekleniyor…"
        case .mouseTestScrollDetectedUp:
            return "Yukarı kaydırılıyor"
        case .mouseTestScrollDetectedDown:
            return "Aşağı kaydırılıyor"
        case .mouseTestLastButtonLabel:
            return "Son tuş"
        case .mouseTestSampleRow:
            return "Kaydırma önizleme satırı"
        case .doneButtonTitle:
            return "Bitti"
        case .doneButtonAccessibilityLabel:
            return "Bitti. Kurulumu tamamla ve SideClick'i kullanmaya başla"
        case .resetToDefaultsTitle:
            return "Varsayılanlara Sıfırla"
        case .resetToDefaultsAccessibilityLabel:
            return "Varsayılanlara Sıfırla. Varsayılan kaydırma ve tuş ayarlarını geri yükle"
        case .presetSelectedAccessibilityValue:
            return "Seçili"
        case .presetCardAccessibilityHint:
            return "Bu tarzı hemen uygular, böylece aşağıdaki Fare Testi alanında deneyebilirsin"
        case .mouseTestAreaAccessibilityLabel:
            return "Etkileşimli Fare Testi alanı. Seçtiğin tarzı önizlemek için kaydır veya yan tuşlara tıkla"
        case .protectionOverrideNoticeTitle:
            return "macOS Koruma Geçersiz Kılma uyarısı hakkında"
        case .protectionOverrideNoticeBody:
            return "Yeni macOS sürümleri pencere kontrolü izni verildiğinde Mail, Mesajlar veya Fotoğraflar gibi uygulamaları listeleyen genel bir kırmızı uyarı gösterir. SideClick %100 yerel çalışır ve kişisel verilerinizi asla okumaz. Başlıklar ve Uygulama Simgeleri düzenleri Ekran Kaydı izni olmadan da çalışır."
        }
    }

    private static func spanish(_ key: OnboardingStringKey) -> String {
        switch key {
        case .feelStepTitle:
            return "¿Cómo debería sentirse?"
        case .feelStepSubtitle:
            return "Elige un estilo inicial para tu ratón y pruébalo aquí abajo. Podrás ajustarlo todo más tarde."
        case .presetLikeMacTitle:
            return "Como Mac"
        case .presetLikeMacSubtitle:
            return "Desplazamiento fluido al estilo iPhone con dirección natural."
        case .presetLikeMacBadge:
            return "Fluido y natural"
        case .presetLikeWindowsTitle:
            return "Como Windows"
        case .presetLikeWindowsSubtitle:
            return "Rueda clásica paso a paso, dirección invertida y atajos estándar de 5 botones."
        case .presetLikeWindowsBadge:
            return "Clásico y familiar"
        case .presetSetUpLaterTitle:
            return "Configurar después"
        case .presetSetUpLaterSubtitle:
            return "Mantén los ajustes predeterminados sin cambios y personalízalos cuando quieras."
        case .presetSetUpLaterBadge:
            return "Sin cambios"
        case .mouseTestTitle:
            return "Prueba del ratón"
        case .mouseTestPrompt:
            return "Prueba a desplazarte o pulsar tus botones laterales aquí mismo"
        case .mouseTestSmoothActive:
            return "Desplazamiento fluido activo"
        case .mouseTestClassicActive:
            return "Rueda clásica activa"
        case .mouseTestWaitingInput:
            return "Esperando desplazamiento o clic…"
        case .mouseTestScrollDetectedUp:
            return "Desplazando hacia arriba"
        case .mouseTestScrollDetectedDown:
            return "Desplazando hacia abajo"
        case .mouseTestLastButtonLabel:
            return "Último botón"
        case .mouseTestSampleRow:
            return "Línea de prueba de desplazamiento"
        case .doneButtonTitle:
            return "Listo"
        case .doneButtonAccessibilityLabel:
            return "Listo. Finalizar la configuración y empezar a usar SideClick"
        case .resetToDefaultsTitle:
            return "Restablecer valores"
        case .resetToDefaultsAccessibilityLabel:
            return "Restablecer valores. Restaurar los ajustes predeterminados de desplazamiento y botones"
        case .presetSelectedAccessibilityValue:
            return "Seleccionado"
        case .presetCardAccessibilityHint:
            return "Aplica este estilo al instante para probarlo en la Prueba del ratón de abajo"
        case .mouseTestAreaAccessibilityLabel:
            return "Área interactiva de prueba del ratón. Desplázate o pulsa los botones laterales para probar tu estilo"
        case .protectionOverrideNoticeTitle:
            return "Sobre el aviso de anulación de protección de macOS"
        case .protectionOverrideNoticeBody:
            return "Las versiones recientes de macOS muestran una advertencia roja genérica que enumera Mail, Mensajes o Fotos al conceder control de ventanas. SideClick funciona 100% en local y nunca lee tus datos personales. Los diseños Títulos e Iconos funcionan sin Grabación de pantalla."
        }
    }

    private static func simplifiedChinese(_ key: OnboardingStringKey) -> String {
        switch key {
        case .feelStepTitle:
            return "希望它用起来什么手感？"
        case .feelStepSubtitle:
            return "为鼠标选择一个起始手感，并在下方直接体验。之后随时都可以微调。"
        case .presetLikeMacTitle:
            return "像 Mac 一样"
        case .presetLikeMacSubtitle:
            return "类似 iPhone 的顺滑滚动，搭配自然滚动方向。"
        case .presetLikeMacBadge:
            return "顺滑自然"
        case .presetLikeWindowsTitle:
            return "像 Windows 一样"
        case .presetLikeWindowsSubtitle:
            return "经典逐格滚轮、反转滚动方向与标准 5 键快捷操作。"
        case .presetLikeWindowsBadge:
            return "经典熟悉"
        case .presetSetUpLaterTitle:
            return "稍后设置"
        case .presetSetUpLaterSubtitle:
            return "保持默认设置不变，随时可以按需自定义。"
        case .presetSetUpLaterBadge:
            return "保持默认"
        case .mouseTestTitle:
            return "鼠标测试"
        case .mouseTestPrompt:
            return "就在这里试试滚动滚轮或按下侧键"
        case .mouseTestSmoothActive:
            return "顺滑滚动已开启"
        case .mouseTestClassicActive:
            return "经典滚轮已开启"
        case .mouseTestWaitingInput:
            return "等待滚动或按键点击…"
        case .mouseTestScrollDetectedUp:
            return "正在向上滚动"
        case .mouseTestScrollDetectedDown:
            return "正在向下滚动"
        case .mouseTestLastButtonLabel:
            return "上次按键"
        case .mouseTestSampleRow:
            return "滚动体验示例行"
        case .doneButtonTitle:
            return "完成"
        case .doneButtonAccessibilityLabel:
            return "完成。结束设置并开始使用 SideClick"
        case .resetToDefaultsTitle:
            return "恢复默认设置"
        case .resetToDefaultsAccessibilityLabel:
            return "恢复默认设置。还原默认的滚动和按键设置"
        case .presetSelectedAccessibilityValue:
            return "已选择"
        case .presetCardAccessibilityHint:
            return "立即应用此手感，方便在下方鼠标测试区直接体验"
        case .mouseTestAreaAccessibilityLabel:
            return "交互式鼠标测试区。滚动或点击侧键以体验当前选择的手感"
        case .protectionOverrideNoticeTitle:
            return "关于 macOS 的保护覆盖警告"
        case .protectionOverrideNoticeBody:
            return "较新版本的 macOS 在授予窗口控制权限时，会显示列出邮件、信息或照片等应用的通用红色警告。SideClick 100% 在本地运行，绝不读取个人数据。标题和应用图标切换布局无需屏幕录制权限也可使用。"
        }
    }

    private static func german(_ key: OnboardingStringKey) -> String {
        switch key {
        case .feelStepTitle:
            return "Wie soll es sich anfühlen?"
        case .feelStepSubtitle:
            return "Wähle einen Startstil für deine Maus und probiere ihn direkt unten aus. Du kannst später alles anpassen."
        case .presetLikeMacTitle:
            return "Wie auf dem Mac"
        case .presetLikeMacSubtitle:
            return "Sanftes Scrollen im iPhone-Stil mit natürlicher Scrollrichtung."
        case .presetLikeMacBadge:
            return "Sanft & natürlich"
        case .presetLikeWindowsTitle:
            return "Wie unter Windows"
        case .presetLikeWindowsSubtitle:
            return "Klassisches schrittweises Mausrad, umgekehrte Richtung und Standard-5-Tasten-Kurzbefehle."
        case .presetLikeWindowsBadge:
            return "Klassisch & vertraut"
        case .presetSetUpLaterTitle:
            return "Später einrichten"
        case .presetSetUpLaterSubtitle:
            return "Behalte die Standardeinstellungen unverändert bei und passe sie jederzeit an."
        case .presetSetUpLaterBadge:
            return "Standard behalten"
        case .mouseTestTitle:
            return "Maustest"
        case .mouseTestPrompt:
            return "Probiere hier direkt das Scrollen oder deine Seitentasten aus"
        case .mouseTestSmoothActive:
            return "Sanftes Scrollen aktiv"
        case .mouseTestClassicActive:
            return "Klassisches Rad aktiv"
        case .mouseTestWaitingInput:
            return "Warte auf Scrollen oder Tastenklick…"
        case .mouseTestScrollDetectedUp:
            return "Scrollt nach oben"
        case .mouseTestScrollDetectedDown:
            return "Scrollt nach unten"
        case .mouseTestLastButtonLabel:
            return "Letzte Taste"
        case .mouseTestSampleRow:
            return "Scroll-Vorschauzeile"
        case .doneButtonTitle:
            return "Fertig"
        case .doneButtonAccessibilityLabel:
            return "Fertig. Einrichtung abschließen und SideClick verwenden"
        case .resetToDefaultsTitle:
            return "Auf Standard zurücksetzen"
        case .resetToDefaultsAccessibilityLabel:
            return "Auf Standard zurücksetzen. Standard-Scroll- und Tasteneinstellungen wiederherstellen"
        case .presetSelectedAccessibilityValue:
            return "Ausgewählt"
        case .presetCardAccessibilityHint:
            return "Wendet diesen Stil sofort an, damit du ihn unten im Maustest ausprobieren kannst"
        case .mouseTestAreaAccessibilityLabel:
            return "Interaktiver Maustestbereich. Scrolle oder klicke deine Seitentasten, um den gewählten Stil zu testen"
        case .protectionOverrideNoticeTitle:
            return "Hinweis zur macOS-Warnung zur Schutzaufhebung"
        case .protectionOverrideNoticeBody:
            return "Neuere macOS-Versionen zeigen beim Erteilen der Fenstersteuerung eine allgemeine rote Warnung mit Apps wie Mail, Nachrichten oder Fotos. SideClick arbeitet zu 100 % lokal und liest niemals persönliche Daten. Die Layouts Titel und App-Symbole funktionieren auch ohne Bildschirmaufnahme."
        }
    }

    private static func french(_ key: OnboardingStringKey) -> String {
        switch key {
        case .feelStepTitle:
            return "Quelle sensation préférez-vous ?"
        case .feelStepSubtitle:
            return "Choisissez un style de départ pour votre souris et testez-le juste en dessous. Tout reste personnalisable ensuite."
        case .presetLikeMacTitle:
            return "Comme sur Mac"
        case .presetLikeMacSubtitle:
            return "Défilement fluide façon iPhone avec sens de défilement naturel."
        case .presetLikeMacBadge:
            return "Fluide et naturel"
        case .presetLikeWindowsTitle:
            return "Comme sur Windows"
        case .presetLikeWindowsSubtitle:
            return "Molette classique cran par cran, sens inversé et raccourcis standard à 5 boutons."
        case .presetLikeWindowsBadge:
            return "Classique et familier"
        case .presetSetUpLaterTitle:
            return "Configurer plus tard"
        case .presetSetUpLaterSubtitle:
            return "Conservez les réglages par défaut sans modification et personnalisez plus tard."
        case .presetSetUpLaterBadge:
            return "Par défaut"
        case .mouseTestTitle:
            return "Test de la souris"
        case .mouseTestPrompt:
            return "Essayez de faire défiler ou de cliquer sur vos boutons latéraux ici"
        case .mouseTestSmoothActive:
            return "Défilement fluide activé"
        case .mouseTestClassicActive:
            return "Molette classique activée"
        case .mouseTestWaitingInput:
            return "En attente de défilement ou de clic…"
        case .mouseTestScrollDetectedUp:
            return "Défilement vers le haut"
        case .mouseTestScrollDetectedDown:
            return "Défilement vers le bas"
        case .mouseTestLastButtonLabel:
            return "Dernier bouton"
        case .mouseTestSampleRow:
            return "Ligne d’aperçu du défilement"
        case .doneButtonTitle:
            return "Terminé"
        case .doneButtonAccessibilityLabel:
            return "Terminé. Finaliser la configuration et commencer à utiliser SideClick"
        case .resetToDefaultsTitle:
            return "Réinitialiser par défaut"
        case .resetToDefaultsAccessibilityLabel:
            return "Réinitialiser par défaut. Restaurer les réglages de défilement et de boutons par défaut"
        case .presetSelectedAccessibilityValue:
            return "Sélectionné"
        case .presetCardAccessibilityHint:
            return "Applique ce style immédiatement pour l’essayer dans le test de souris ci-dessous"
        case .mouseTestAreaAccessibilityLabel:
            return "Zone interactive de test de souris. Faites défiler ou cliquez sur vos boutons latéraux pour tester le style choisi"
        case .protectionOverrideNoticeTitle:
            return "À propos de l'alerte de contournement de protection macOS"
        case .protectionOverrideNoticeBody:
            return "Les versions récentes de macOS affichent un avertissement rouge générique listant Mail, Messages ou Photos lors de l'autorisation du contrôle des fenêtres. SideClick fonctionne à 100 % en local et ne lit jamais vos données personnelles. Les dispositions Titres et Icônes fonctionnent sans enregistrement d'écran."
        }
    }

    private static func italian(_ key: OnboardingStringKey) -> String {
        switch key {
        case .feelStepTitle:
            return "Come vuoi che risponda?"
        case .feelStepSubtitle:
            return "Scegli uno stile iniziale per il tuo mouse e provalo subito qui sotto. Potrai modificare tutto in seguito."
        case .presetLikeMacTitle:
            return "Come su Mac"
        case .presetLikeMacSubtitle:
            return "Scorrimento fluido in stile iPhone con direzione naturale."
        case .presetLikeMacBadge:
            return "Fluido e naturale"
        case .presetLikeWindowsTitle:
            return "Come su Windows"
        case .presetLikeWindowsSubtitle:
            return "Rotellina classica a scatti, direzione invertita e scorciatoie standard a 5 tasti."
        case .presetLikeWindowsBadge:
            return "Classico e familiare"
        case .presetSetUpLaterTitle:
            return "Configura più tardi"
        case .presetSetUpLaterSubtitle:
            return "Mantieni le impostazioni predefinite invariate e personalizzale quando vuoi."
        case .presetSetUpLaterBadge:
            return "Predefiniti"
        case .mouseTestTitle:
            return "Test del mouse"
        case .mouseTestPrompt:
            return "Prova a scorrere o a cliccare i tasti laterali proprio qui"
        case .mouseTestSmoothActive:
            return "Scorrimento fluido attivo"
        case .mouseTestClassicActive:
            return "Rotellina classica attiva"
        case .mouseTestWaitingInput:
            return "In attesa di scorrimento o clic…"
        case .mouseTestScrollDetectedUp:
            return "Scorrimento verso l'alto"
        case .mouseTestScrollDetectedDown:
            return "Scorrimento verso il basso"
        case .mouseTestLastButtonLabel:
            return "Ultimo tasto"
        case .mouseTestSampleRow:
            return "Riga di anteprima scorrimento"
        case .doneButtonTitle:
            return "Fine"
        case .doneButtonAccessibilityLabel:
            return "Fine. Completa la configurazione e inizia a usare SideClick"
        case .resetToDefaultsTitle:
            return "Ripristina predefiniti"
        case .resetToDefaultsAccessibilityLabel:
            return "Ripristina predefiniti. Ripristina le impostazioni predefinite di scorrimento e tasti"
        case .presetSelectedAccessibilityValue:
            return "Selezionato"
        case .presetCardAccessibilityHint:
            return "Applica subito questo stile così puoi provarlo nel Test del mouse qui sotto"
        case .mouseTestAreaAccessibilityLabel:
            return "Area interattiva di test del mouse. Scorri o clicca i tasti laterali per provare lo stile scelto"
        case .protectionOverrideNoticeTitle:
            return "Informazioni sull'avviso di override della protezione di macOS"
        case .protectionOverrideNoticeBody:
            return "Le versioni più recenti di macOS mostrano un avviso rosso generico con Mail, Messaggi o Foto quando si concede il controllo delle finestre. SideClick funziona al 100% in locale e non legge mai i dati personali. I layout Titoli e Icone funzionano anche senza Registrazione schermo."
        }
    }

    private static func russian(_ key: OnboardingStringKey) -> String {
        switch key {
        case .feelStepTitle:
            return "Каким должно быть ощущение?"
        case .feelStepSubtitle:
            return "Выберите начальный стиль для мыши и сразу проверьте его ниже. Позже всё можно настроить точнее."
        case .presetLikeMacTitle:
            return "Как на Mac"
        case .presetLikeMacSubtitle:
            return "Плавная прокрутка в стиле iPhone и естественное направление."
        case .presetLikeMacBadge:
            return "Плавно и естественно"
        case .presetLikeWindowsTitle:
            return "Как в Windows"
        case .presetLikeWindowsSubtitle:
            return "Классическая пошаговая прокрутка, обратное направление и стандартные 5 кнопок."
        case .presetLikeWindowsBadge:
            return "Классика"
        case .presetSetUpLaterTitle:
            return "Настроить позже"
        case .presetSetUpLaterSubtitle:
            return "Оставьте настройки по умолчанию без изменений и настройте позже."
        case .presetSetUpLaterBadge:
            return "По умолчанию"
        case .mouseTestTitle:
            return "Проверка мыши"
        case .mouseTestPrompt:
            return "Попробуйте покрутить колёсико или нажать боковые кнопки прямо здесь"
        case .mouseTestSmoothActive:
            return "Плавная прокрутка вкл."
        case .mouseTestClassicActive:
            return "Классическое колесо"
        case .mouseTestWaitingInput:
            return "Ожидание прокрутки или нажатия…"
        case .mouseTestScrollDetectedUp:
            return "Прокрутка вверх"
        case .mouseTestScrollDetectedDown:
            return "Прокрутка вниз"
        case .mouseTestLastButtonLabel:
            return "Последняя кнопка"
        case .mouseTestSampleRow:
            return "Строка проверки прокрутки"
        case .doneButtonTitle:
            return "Готово"
        case .doneButtonAccessibilityLabel:
            return "Готово. Завершить настройку и начать работу с SideClick"
        case .resetToDefaultsTitle:
            return "Сбросить по умолчанию"
        case .resetToDefaultsAccessibilityLabel:
            return "Сбросить по умолчанию. Вернуть стандартные настройки прокрутки и кнопок"
        case .presetSelectedAccessibilityValue:
            return "Выбрано"
        case .presetCardAccessibilityHint:
            return "Сразу применяет этот стиль, чтобы проверить его в области проверки мыши ниже"
        case .mouseTestAreaAccessibilityLabel:
            return "Интерактивная область проверки мыши. Покрутите колёсико или нажмите боковые кнопки, чтобы проверить выбранный стиль"
        case .protectionOverrideNoticeTitle:
            return "О предупреждении macOS о переопределении защиты"
        case .protectionOverrideNoticeBody:
            return "Новые версии macOS показывают общее красное предупреждение с Mail, Сообщениями и Фото при выдаче доступа к управлению окнами. SideClick работает на 100% локально и не читает личные данные. Режимы Заголовки и Значки работают и без записи экрана."
        }
    }
}
