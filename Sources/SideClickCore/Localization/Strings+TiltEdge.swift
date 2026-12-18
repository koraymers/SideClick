import Foundation

/// Phase 4 Horizontal/Tilt Wheel & Screen-Edge / Menu-Bar Scroll localization keys (`US-10.1`, `US-10.2`).
/// Kept self-contained in `Strings+TiltEdge.swift` for parallel-lane merge safety.
public enum TiltEdgeStringKey: String, CaseIterable, Sendable {
    // Tilt Wheel (US-10.1)
    case tiltWheelSectionTitle
    case tiltWheelSectionDescription
    case tiltWheelEnableTitle
    case tiltWheelEnableDescription
    case tiltLeftActionTitle
    case tiltLeftActionDescription
    case tiltRightActionTitle
    case tiltRightActionDescription
    case tiltCooldownTitle
    case tiltCooldownDescription

    // Screen-Edge & Menu-Bar Scrolling (US-10.2)
    case screenEdgeSectionTitle
    case screenEdgeSectionDescription
    case screenEdgeEnableTitle
    case screenEdgeEnableDescription
    case menuBarScrollBrightnessTitle
    case menuBarScrollBrightnessDescription
    case leftEdgeScrollVolumeTitle
    case leftEdgeScrollVolumeDescription
    case rightEdgeScrollVolumeTitle
    case rightEdgeScrollVolumeDescription
    case disableInFullscreenTitle
    case disableInFullscreenDescription

    // On-screen feedback titles & subtitles
    case brightnessHudTitle
    case brightnessHudIncreaseSubtitle
    case brightnessHudDecreaseSubtitle
    case volumeHudTitle
    case volumeHudIncreaseSubtitle
    case volumeHudDecreaseSubtitle

    // Reset to Defaults
    case resetToDefaultsTitle
    case resetToDefaultsDescription
}

/// 8-language (`en`, `tr`, `es`, `zh-Hans`, `de`, `fr`, `it`, `ru`) jargon-free copy
/// for Horizontal/Tilt Wheel and Screen-Edge / Menu-Bar Scrolling.
public enum TiltEdgeStrings: Sendable {
    public static func text(
        _ key: TiltEdgeStringKey,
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

    private static func english(_ key: TiltEdgeStringKey) -> String {
        switch key {
        case .tiltWheelSectionTitle:
            return "Tilt Wheel Actions"
        case .tiltWheelSectionDescription:
            return "Assign shortcuts to tilting your scroll wheel left or right."
        case .tiltWheelEnableTitle:
            return "Enable Tilt Wheel Actions"
        case .tiltWheelEnableDescription:
            return "Turn sideways scroll-wheel nudges into custom shortcuts."
        case .tiltLeftActionTitle:
            return "Tilt Wheel Left"
        case .tiltLeftActionDescription:
            return "Action triggered when you tilt the scroll wheel to the left."
        case .tiltRightActionTitle:
            return "Tilt Wheel Right"
        case .tiltRightActionDescription:
            return "Action triggered when you tilt the scroll wheel to the right."
        case .tiltCooldownTitle:
            return "Tilt Cooldown"
        case .tiltCooldownDescription:
            return "Minimum pause between repeated tilt triggers so one nudge fires only once."
        case .screenEdgeSectionTitle:
            return "Screen-Edge & Menu-Bar Scrolling"
        case .screenEdgeSectionDescription:
            return "Adjust display brightness or sound volume by scrolling along the edges of your screen."
        case .screenEdgeEnableTitle:
            return "Enable Screen-Edge Scrolling"
        case .screenEdgeEnableDescription:
            return "Use the scroll wheel along the menu bar or screen edges for quick system controls."
        case .menuBarScrollBrightnessTitle:
            return "Scroll on Menu Bar for Brightness"
        case .menuBarScrollBrightnessDescription:
            return "Scroll up or down while the pointer rests on the menu bar to brighten or dim your display."
        case .leftEdgeScrollVolumeTitle:
            return "Scroll on Left Screen Edge for Volume"
        case .leftEdgeScrollVolumeDescription:
            return "Scroll up or down along the left edge of the screen to raise or lower sound volume."
        case .rightEdgeScrollVolumeTitle:
            return "Scroll on Right Screen Edge for Volume"
        case .rightEdgeScrollVolumeDescription:
            return "Scroll up or down along the right edge of the screen to raise or lower sound volume."
        case .disableInFullscreenTitle:
            return "Disable Automatically in Full-Screen Apps"
        case .disableInFullscreenDescription:
            return "Pause edge and menu-bar scrolling while watching videos, playing games, or using full-screen apps."
        case .brightnessHudTitle:
            return "Brightness"
        case .brightnessHudIncreaseSubtitle:
            return "Brighter"
        case .brightnessHudDecreaseSubtitle:
            return "Dimmer"
        case .volumeHudTitle:
            return "Volume"
        case .volumeHudIncreaseSubtitle:
            return "Louder"
        case .volumeHudDecreaseSubtitle:
            return "Quieter"
        case .resetToDefaultsTitle:
            return "Reset to Defaults"
        case .resetToDefaultsDescription:
            return "Restore default tilt wheel and screen-edge scrolling settings."
        }
    }

    private static func turkish(_ key: TiltEdgeStringKey) -> String {
        switch key {
        case .tiltWheelSectionTitle:
            return "Tekerlek Eğme Aksiyonları"
        case .tiltWheelSectionDescription:
            return "Kaydırma tekerleğini sola veya sağa eğmeye kısayol atayın."
        case .tiltWheelEnableTitle:
            return "Tekerlek Eğme Aksiyonlarını Etkinleştir"
        case .tiltWheelEnableDescription:
            return "Kaydırma tekerleğinin yana itme hareketlerini özel kısayollara dönüştürün."
        case .tiltLeftActionTitle:
            return "Tekerleği Sola Eğ"
        case .tiltLeftActionDescription:
            return "Kaydırma tekerleğini sola eğdiğinizde çalışacak aksiyon."
        case .tiltRightActionTitle:
            return "Tekerleği Sağa Eğ"
        case .tiltRightActionDescription:
            return "Kaydırma tekerleğini sağa eğdiğinizde çalışacak aksiyon."
        case .tiltCooldownTitle:
            return "Eğme Bekleme Süresi"
        case .tiltCooldownDescription:
            return "Tek bir hareketin yalnızca bir kez çalışması için art arda eğmeler arasındaki en kısa bekleme süresi."
        case .screenEdgeSectionTitle:
            return "Ekran Kenarı ve Menü Çubuğu Kaydırma"
        case .screenEdgeSectionDescription:
            return "Ekran kenarlarında veya menü çubuğunda kaydırarak parlaklık ve ses düzeyini ayarlayın."
        case .screenEdgeEnableTitle:
            return "Ekran Kenarı Kaydırmayı Etkinleştir"
        case .screenEdgeEnableDescription:
            return "Hızlı sistem denetimleri için menü çubuğu veya ekran kenarlarında kaydırma tekerleğini kullanın."
        case .menuBarScrollBrightnessTitle:
            return "Parlaklık İçin Menü Çubuğunda Kaydır"
        case .menuBarScrollBrightnessDescription:
            return "İmleç menü çubuğundayken yukarı veya aşağı kaydırarak ekran parlaklığını artırın ya da azaltın."
        case .leftEdgeScrollVolumeTitle:
            return "Ses İçin Sol Ekran Kenarında Kaydır"
        case .leftEdgeScrollVolumeDescription:
            return "Ekranın sol kenarında yukarı veya aşağı kaydırarak ses düzeyini artırın ya da azaltın."
        case .rightEdgeScrollVolumeTitle:
            return "Ses İçin Sağ Ekran Kenarında Kaydır"
        case .rightEdgeScrollVolumeDescription:
            return "Ekranın sağ kenarında yukarı veya aşağı kaydırarak ses düzeyini artırın ya da azaltın."
        case .disableInFullscreenTitle:
            return "Tam Ekran Uygulamalarda Otomatik Kapat"
        case .disableInFullscreenDescription:
            return "Video izlerken, oyun oynarken veya tam ekran uygulamaları kullanırken kenar kaydırmayı duraklatır."
        case .brightnessHudTitle:
            return "Parlaklık"
        case .brightnessHudIncreaseSubtitle:
            return "Daha Parlak"
        case .brightnessHudDecreaseSubtitle:
            return "Daha Kısık"
        case .volumeHudTitle:
            return "Ses Düzeyi"
        case .volumeHudIncreaseSubtitle:
            return "Daha Yüksek"
        case .volumeHudDecreaseSubtitle:
            return "Daha Kısık"
        case .resetToDefaultsTitle:
            return "Varsayılanlara Sıfırla"
        case .resetToDefaultsDescription:
            return "Varsayılan tekerlek eğme ve ekran kenarı kaydırma ayarlarını geri yükler."
        }
    }

    private static func spanish(_ key: TiltEdgeStringKey) -> String {
        switch key {
        case .tiltWheelSectionTitle:
            return "Acciones de inclinación de la rueda"
        case .tiltWheelSectionDescription:
            return "Asigna atajos al inclinar la rueda de desplazamiento hacia la izquierda o la derecha."
        case .tiltWheelEnableTitle:
            return "Activar acciones de inclinación"
        case .tiltWheelEnableDescription:
            return "Convierte los toques laterales de la rueda de desplazamiento en atajos personalizados."
        case .tiltLeftActionTitle:
            return "Inclinar rueda a la izquierda"
        case .tiltLeftActionDescription:
            return "Acción que se ejecuta al inclinar la rueda hacia la izquierda."
        case .tiltRightActionTitle:
            return "Inclinar rueda a la derecha"
        case .tiltRightActionDescription:
            return "Acción que se ejecuta al inclinar la rueda hacia la derecha."
        case .tiltCooldownTitle:
            return "Pausa entre inclinaciones"
        case .tiltCooldownDescription:
            return "Tiempo mínimo entre activaciones seguidas para que cada toque se ejecute solo una vez."
        case .screenEdgeSectionTitle:
            return "Desplazamiento en bordes y barra de menús"
        case .screenEdgeSectionDescription:
            return "Ajusta el brillo de la pantalla o el volumen desplazándote por los bordes de la pantalla."
        case .screenEdgeEnableTitle:
            return "Activar desplazamiento en bordes"
        case .screenEdgeEnableDescription:
            return "Usa la rueda en la barra de menús o en los bordes de la pantalla para controles inmediatos."
        case .menuBarScrollBrightnessTitle:
            return "Desplazar en la barra de menús para el brillo"
        case .menuBarScrollBrightnessDescription:
            return "Desplázate hacia arriba o abajo con el puntero en la barra de menús para subir o bajar el brillo."
        case .leftEdgeScrollVolumeTitle:
            return "Desplazar en el borde izquierdo para el volumen"
        case .leftEdgeScrollVolumeDescription:
            return "Desplázate hacia arriba o abajo en el borde izquierdo de la pantalla para subir o bajar el volumen."
        case .rightEdgeScrollVolumeTitle:
            return "Desplazar en el borde derecho para el volumen"
        case .rightEdgeScrollVolumeDescription:
            return "Desplázate hacia arriba o abajo en el borde derecho de la pantalla para subir o bajar el volumen."
        case .disableInFullscreenTitle:
            return "Desactivar automáticamente en apps a pantalla completa"
        case .disableInFullscreenDescription:
            return "Detiene el desplazamiento en bordes al ver vídeos, jugar o usar apps a pantalla completa."
        case .brightnessHudTitle:
            return "Brillo"
        case .brightnessHudIncreaseSubtitle:
            return "Más brillo"
        case .brightnessHudDecreaseSubtitle:
            return "Menos brillo"
        case .volumeHudTitle:
            return "Volumen"
        case .volumeHudIncreaseSubtitle:
            return "Más alto"
        case .volumeHudDecreaseSubtitle:
            return "Más bajo"
        case .resetToDefaultsTitle:
            return "Restablecer valores predeterminados"
        case .resetToDefaultsDescription:
            return "Restaura los ajustes predeterminados de inclinación de la rueda y bordes de pantalla."
        }
    }

    private static func simplifiedChinese(_ key: TiltEdgeStringKey) -> String {
        switch key {
        case .tiltWheelSectionTitle:
            return "滚轮左右倾斜操作"
        case .tiltWheelSectionDescription:
            return "为向左或向右轻推滚轮分配常用快捷键。"
        case .tiltWheelEnableTitle:
            return "启用滚轮左右倾斜操作"
        case .tiltWheelEnableDescription:
            return "将滚轮的左右倾斜动作变为自定义快捷操作。"
        case .tiltLeftActionTitle:
            return "滚轮向左倾斜"
        case .tiltLeftActionDescription:
            return "向左轻推滚轮时触发的操作。"
        case .tiltRightActionTitle:
            return "滚轮向右倾斜"
        case .tiltRightActionDescription:
            return "向右轻推滚轮时触发的操作。"
        case .tiltCooldownTitle:
            return "倾斜触发间隔"
        case .tiltCooldownDescription:
            return "两次倾斜操作之间的最短间隔时间，避免单次轻推重复触发。"
        case .screenEdgeSectionTitle:
            return "屏幕边缘与菜单栏滚动"
        case .screenEdgeSectionDescription:
            return "在屏幕边缘或菜单栏上滚动滚轮，即可轻松调节屏幕亮度或音量。"
        case .screenEdgeEnableTitle:
            return "启用屏幕边缘滚动"
        case .screenEdgeEnableDescription:
            return "将指针移到菜单栏或屏幕两侧边缘并滚动，即可快速调节系统控制项。"
        case .menuBarScrollBrightnessTitle:
            return "在菜单栏滚动调节亮度"
        case .menuBarScrollBrightnessDescription:
            return "指针停留在菜单栏时，向上或向下滚动以调亮或调暗屏幕。"
        case .leftEdgeScrollVolumeTitle:
            return "在屏幕左边缘滚动调节音量"
        case .leftEdgeScrollVolumeDescription:
            return "在屏幕左边缘向上或向下滚动以增大或减小音量。"
        case .rightEdgeScrollVolumeTitle:
            return "在屏幕右边缘滚动调节音量"
        case .rightEdgeScrollVolumeDescription:
            return "在屏幕右边缘向上或向下滚动以增大或减小音量。"
        case .disableInFullscreenTitle:
            return "在全屏应用中自动停用"
        case .disableInFullscreenDescription:
            return "观看视频、玩游戏或使用全屏应用时自动暂停边缘与菜单栏滚动。"
        case .brightnessHudTitle:
            return "亮度"
        case .brightnessHudIncreaseSubtitle:
            return "更亮"
        case .brightnessHudDecreaseSubtitle:
            return "更暗"
        case .volumeHudTitle:
            return "音量"
        case .volumeHudIncreaseSubtitle:
            return "更大声"
        case .volumeHudDecreaseSubtitle:
            return "更轻声"
        case .resetToDefaultsTitle:
            return "恢复默认设置"
        case .resetToDefaultsDescription:
            return "恢复滚轮倾斜与屏幕边缘滚动的默认设置。"
        }
    }

    private static func german(_ key: TiltEdgeStringKey) -> String {
        switch key {
        case .tiltWheelSectionTitle:
            return "Kipp-Mausrad-Aktionen"
        case .tiltWheelSectionDescription:
            return "Weise dem Kippen des Mausrads nach links oder rechts eigene Kurzbefehle zu."
        case .tiltWheelEnableTitle:
            return "Kipp-Mausrad-Aktionen aktivieren"
        case .tiltWheelEnableDescription:
            return "Verwandle seitliches Antippen des Mausrads in praktische Aktionen."
        case .tiltLeftActionTitle:
            return "Mausrad nach links kippen"
        case .tiltLeftActionDescription:
            return "Aktion, die beim Kippen des Mausrads nach links ausgelöst wird."
        case .tiltRightActionTitle:
            return "Mausrad nach rechts kippen"
        case .tiltRightActionDescription:
            return "Aktion, die beim Kippen des Mausrads nach rechts ausgelöst wird."
        case .tiltCooldownTitle:
            return "Kipp-Sperrzeit"
        case .tiltCooldownDescription:
            return "Mindestpause zwischen zwei Kipp-Auslösungen, damit ein Antippen nur einmal zählt."
        case .screenEdgeSectionTitle:
            return "Bildschirmrand- & Menüleisten-Scrollen"
        case .screenEdgeSectionDescription:
            return "Passe Helligkeit oder Lautstärke durch Scrollen an den Bildschirmrändern an."
        case .screenEdgeEnableTitle:
            return "Bildschirmrand-Scrollen aktivieren"
        case .screenEdgeEnableDescription:
            return "Nutze das Mausrad auf der Menüleiste oder an den Bildschirmrändern für schnelle Systemsteuerung."
        case .menuBarScrollBrightnessTitle:
            return "Auf Menüleiste für Helligkeit scrollen"
        case .menuBarScrollBrightnessDescription:
            return "Scrolle nach oben oder unten auf der Menüleiste, um den Bildschirm heller oder dunkler zu stellen."
        case .leftEdgeScrollVolumeTitle:
            return "Am linken Bildschirmrand für Lautstärke scrollen"
        case .leftEdgeScrollVolumeDescription:
            return "Scrolle am linken Bildschirmrand nach oben oder unten, um die Lautstärke anzupassen."
        case .rightEdgeScrollVolumeTitle:
            return "Am rechten Bildschirmrand für Lautstärke scrollen"
        case .rightEdgeScrollVolumeDescription:
            return "Scrolle am rechten Bildschirmrand nach oben oder unten, um die Lautstärke anzupassen."
        case .disableInFullscreenTitle:
            return "In Vollbild-Apps automatisch deaktivieren"
        case .disableInFullscreenDescription:
            return "Pausiert das Rand- und Menüleisten-Scrollen bei Videos, Spielen und Vollbild-Apps."
        case .brightnessHudTitle:
            return "Helligkeit"
        case .brightnessHudIncreaseSubtitle:
            return "Heller"
        case .brightnessHudDecreaseSubtitle:
            return "Dunkler"
        case .volumeHudTitle:
            return "Lautstärke"
        case .volumeHudIncreaseSubtitle:
            return "Lauter"
        case .volumeHudDecreaseSubtitle:
            return "Leiser"
        case .resetToDefaultsTitle:
            return "Auf Standard zurücksetzen"
        case .resetToDefaultsDescription:
            return "Stellt die Standardwerte für Kipp-Mausrad und Bildschirmrand-Scrollen wieder her."
        }
    }

    private static func french(_ key: TiltEdgeStringKey) -> String {
        switch key {
        case .tiltWheelSectionTitle:
            return "Actions d’inclinaison de la molette"
        case .tiltWheelSectionDescription:
            return "Associez des raccourcis à l’inclinaison de la molette vers la gauche ou la droite."
        case .tiltWheelEnableTitle:
            return "Activer les actions d’inclinaison"
        case .tiltWheelEnableDescription:
            return "Transformez les pressions latérales de la molette en raccourcis personnalisés."
        case .tiltLeftActionTitle:
            return "Incliner la molette à gauche"
        case .tiltLeftActionDescription:
            return "Action déclenchée lorsque vous inclinez la molette vers la gauche."
        case .tiltRightActionTitle:
            return "Incliner la molette à droite"
        case .tiltRightActionDescription:
            return "Action déclenchée lorsque vous inclinez la molette vers la droite."
        case .tiltCooldownTitle:
            return "Délai entre inclinaisons"
        case .tiltCooldownDescription:
            return "Pause minimale entre deux déclenchements afin qu’une seule pression ne s’exécute qu’une fois."
        case .screenEdgeSectionTitle:
            return "Défilement sur les bords et la barre des menus"
        case .screenEdgeSectionDescription:
            return "Réglez la luminosité ou le volume en faisant défiler la molette le long des bords de l’écran."
        case .screenEdgeEnableTitle:
            return "Activer le défilement sur les bords"
        case .screenEdgeEnableDescription:
            return "Utilisez la molette sur la barre des menus ou les bords de l’écran pour régler le système facilement."
        case .menuBarScrollBrightnessTitle:
            return "Défiler sur la barre des menus pour la luminosité"
        case .menuBarScrollBrightnessDescription:
            return "Faites défiler vers le haut ou le bas sur la barre des menus pour éclaircir ou assombrir l’écran."
        case .leftEdgeScrollVolumeTitle:
            return "Défiler sur le bord gauche pour le volume"
        case .leftEdgeScrollVolumeDescription:
            return "Faites défiler vers le haut ou le bas le long du bord gauche pour augmenter ou baisser le volume."
        case .rightEdgeScrollVolumeTitle:
            return "Défiler sur le bord droit pour le volume"
        case .rightEdgeScrollVolumeDescription:
            return "Faites défiler vers le haut ou le bas le long du bord droit pour augmenter ou baisser le volume."
        case .disableInFullscreenTitle:
            return "Désactiver automatiquement en plein écran"
        case .disableInFullscreenDescription:
            return "Met en pause le défilement sur les bords pendant les vidéos, les jeux ou les apps en plein écran."
        case .brightnessHudTitle:
            return "Luminosité"
        case .brightnessHudIncreaseSubtitle:
            return "Plus lumineux"
        case .brightnessHudDecreaseSubtitle:
            return "Plus sombre"
        case .volumeHudTitle:
            return "Volume"
        case .volumeHudIncreaseSubtitle:
            return "Plus fort"
        case .volumeHudDecreaseSubtitle:
            return "Moins fort"
        case .resetToDefaultsTitle:
            return "Rétablir les réglages par défaut"
        case .resetToDefaultsDescription:
            return "Rétablit les réglages par défaut de l’inclinaison de la molette et du défilement sur les bords."
        }
    }

    private static func italian(_ key: TiltEdgeStringKey) -> String {
        switch key {
        case .tiltWheelSectionTitle:
            return "Azioni di inclinazione della rotella"
        case .tiltWheelSectionDescription:
            return "Assegna scorciatoie all'inclinazione della rotella verso sinistra o verso destra."
        case .tiltWheelEnableTitle:
            return "Attiva azioni di inclinazione"
        case .tiltWheelEnableDescription:
            return "Trasforma i tocchi laterali della rotella in scorciatoie personalizzate."
        case .tiltLeftActionTitle:
            return "Inclina rotella a sinistra"
        case .tiltLeftActionDescription:
            return "Azione eseguita quando inclini la rotella verso sinistra."
        case .tiltRightActionTitle:
            return "Inclina rotella a destra"
        case .tiltRightActionDescription:
            return "Azione eseguita quando inclini la rotella verso destra."
        case .tiltCooldownTitle:
            return "Pausa tra inclinazioni"
        case .tiltCooldownDescription:
            return "Attesa minima tra due attivazioni consecutive per evitare doppi comandi."
        case .screenEdgeSectionTitle:
            return "Scorrimento sui bordi e sulla barra dei menu"
        case .screenEdgeSectionDescription:
            return "Regola luminosità dello schermo o volume scorrendo lungo i bordi dello schermo."
        case .screenEdgeEnableTitle:
            return "Attiva scorrimento sui bordi dello schermo"
        case .screenEdgeEnableDescription:
            return "Usa la rotella sulla barra dei menu o sui bordi dello schermo per controlli immediati."
        case .menuBarScrollBrightnessTitle:
            return "Scorri sulla barra dei menu per la luminosità"
        case .menuBarScrollBrightnessDescription:
            return "Scorri verso l'alto o il basso sulla barra dei menu per aumentare o ridurre la luminosità."
        case .leftEdgeScrollVolumeTitle:
            return "Scorri sul bordo sinistro per il volume"
        case .leftEdgeScrollVolumeDescription:
            return "Scorri verso l'alto o il basso lungo il bordo sinistro per alzare o abbassare il volume."
        case .rightEdgeScrollVolumeTitle:
            return "Scorri sul bordo destro per il volume"
        case .rightEdgeScrollVolumeDescription:
            return "Scorri verso l'alto o il basso lungo il bordo destro per alzare o abbassare il volume."
        case .disableInFullscreenTitle:
            return "Disattiva automaticamente nelle app a tutto schermo"
        case .disableInFullscreenDescription:
            return "Sospende lo scorrimento sui bordi durante video, giochi o app a tutto schermo."
        case .brightnessHudTitle:
            return "Luminosità"
        case .brightnessHudIncreaseSubtitle:
            return "Più luminoso"
        case .brightnessHudDecreaseSubtitle:
            return "Meno luminoso"
        case .volumeHudTitle:
            return "Volume"
        case .volumeHudIncreaseSubtitle:
            return "Più alto"
        case .volumeHudDecreaseSubtitle:
            return "Più basso"
        case .resetToDefaultsTitle:
            return "Ripristina impostazioni predefinite"
        case .resetToDefaultsDescription:
            return "Ripristina i valori predefiniti per inclinazione della rotella e scorrimento sui bordi."
        }
    }

    private static func russian(_ key: TiltEdgeStringKey) -> String {
        switch key {
        case .tiltWheelSectionTitle:
            return "Действия наклона колёсика"
        case .tiltWheelSectionDescription:
            return "Назначьте сочетания клавиш на наклон колёсика влево или вправо."
        case .tiltWheelEnableTitle:
            return "Включить действия наклона колёсика"
        case .tiltWheelEnableDescription:
            return "Превращайте боковые нажатия колёсика в удобные действия."
        case .tiltLeftActionTitle:
            return "Наклон колёсика влево"
        case .tiltLeftActionDescription:
            return "Действие, которое срабатывает при наклоне колёсика влево."
        case .tiltRightActionTitle:
            return "Наклон колёсика вправо"
        case .tiltRightActionDescription:
            return "Действие, которое срабатывает при наклоне колёсика вправо."
        case .tiltCooldownTitle:
            return "Пауза между наклонами"
        case .tiltCooldownDescription:
            return "Минимальная пауза между повторными срабатываниями, чтобы один наклон выполнялся только один раз."
        case .screenEdgeSectionTitle:
            return "Прокрутка у краёв экрана и строки меню"
        case .screenEdgeSectionDescription:
            return "Регулируйте яркость экрана или громкость звука, прокручивая колёсико у краёв экрана."
        case .screenEdgeEnableTitle:
            return "Включить прокрутку у краёв экрана"
        case .screenEdgeEnableDescription:
            return "Используйте колёсико на строке меню или у краёв экрана для удобного управления."
        case .menuBarScrollBrightnessTitle:
            return "Прокрутка по строке меню для яркости"
        case .menuBarScrollBrightnessDescription:
            return "Прокручивайте вверх или вниз, наведя указатель на строку меню, чтобы увеличить или уменьшить яркость."
        case .leftEdgeScrollVolumeTitle:
            return "Прокрутка у левого края для громкости"
        case .leftEdgeScrollVolumeDescription:
            return "Прокручивайте вверх или вниз вдоль левого края экрана, чтобы увеличить или уменьшить громкость."
        case .rightEdgeScrollVolumeTitle:
            return "Прокрутка у правого края для громкости"
        case .rightEdgeScrollVolumeDescription:
            return "Прокручивайте вверх или вниз вдоль правого края экрана, чтобы увеличить или уменьшить громкость."
        case .disableInFullscreenTitle:
            return "Автоматически отключать в полноэкранных приложениях"
        case .disableInFullscreenDescription:
            return "Приостанавливает прокрутку у краёв при просмотре видео, в играх и полноэкранных приложениях."
        case .brightnessHudTitle:
            return "Яркость"
        case .brightnessHudIncreaseSubtitle:
            return "Ярче"
        case .brightnessHudDecreaseSubtitle:
            return "Темнее"
        case .volumeHudTitle:
            return "Громкость"
        case .volumeHudIncreaseSubtitle:
            return "Громче"
        case .volumeHudDecreaseSubtitle:
            return "Тише"
        case .resetToDefaultsTitle:
            return "Сбросить настройки по умолчанию"
        case .resetToDefaultsDescription:
            return "Восстанавливает исходные настройки наклона колёсика и прокрутки у краёв экрана."
        }
    }
}
