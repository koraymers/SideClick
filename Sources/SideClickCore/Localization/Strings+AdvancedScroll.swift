import Foundation

/// Phase 4 Advanced Scrolling Filters localization keys (`US-9.1` through `US-9.8`).
/// Kept self-contained in `Strings+AdvancedScroll.swift` for parallel-lane merge safety.
public enum AdvancedScrollStringKey: String, CaseIterable, Sendable {
    // Section Header
    case sectionTitle
    case sectionSubtitle

    // US-9.1: Precision Scroll Key (Slow Scroll) & Speed Factor
    case precisionScrollTitle
    case precisionScrollDesc
    case precisionScrollKeyLabel
    case precisionScrollSpeedFactorLabel
    case precisionScrollSpeedFactorDesc
    case precisionScrollSpeedAccessibilityHint

    // US-9.2: End-of-Page Rubber Bounce
    case endOfPageBounceTitle
    case endOfPageBounceDesc

    // US-9.3: Instant Glide Stop (Stop Coasting on Reverse or Click)
    case instantGlideStopTitle
    case instantGlideStopDesc

    // US-9.4: Remote Desktop & Virtual Machine Scroll Guard
    case remoteDesktopGuardTitle
    case remoteDesktopGuardDesc

    // US-9.5: Ignore Automated Scroll Events
    case ignoreAutomatedScrollTitle
    case ignoreAutomatedScrollDesc

    // US-9.6: Sticky Scroll Modifier Keys
    case stickyScrollModifiersTitle
    case stickyScrollModifiersDesc

    // US-9.7: Command + Scroll Pinch Zoom
    case commandScrollPinchZoomTitle
    case commandScrollPinchZoomDesc

    // US-9.8: Filter Erratic Opposite-Direction Wheel Ticks
    case reversePulseFilterTitle
    case reversePulseFilterDesc
    case reversePulseWindowLabel
    case reversePulseWindowDesc
    case reversePulseWindowAccessibilityHint

    // Reset to Defaults
    case resetToDefaultsTitle
    case resetToDefaultsAccessibilityHint
}

/// 8-language (`en`, `tr`, `es`, `zh-Hans`, `de`, `fr`, `it`, `ru`) jargon-free copy
/// for Phase 4 Advanced Scrolling Filters (`US-9.1` through `US-9.8`).
public enum AdvancedScrollStrings: Sendable {
    public static func text(
        _ key: AdvancedScrollStringKey,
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

    /// Formats the Precision Scroll speed factor as a plain-language percentage across all 8 languages.
    public static func precisionSpeedSummary(
        speedFactor: Double,
        language: AppLanguage = AppLanguage.current
    ) -> String {
        let clamped = speedFactor.isFinite ? min(max(speedFactor, 0.1), 0.8) : 0.35
        let percent = Int((clamped * 100.0).rounded())
        switch language {
        case .english:
            return "\(percent)% scroll speed"
        case .turkish:
            return "%\(percent) kaydırma hızı"
        case .spanish:
            return "\(percent) % de velocidad de desplazamiento"
        case .simplifiedChinese:
            return "\(percent)% 滚动速度"
        case .german:
            return "\(percent) % Scrolltempo"
        case .french:
            return "\(percent) % de vitesse de défilement"
        case .italian:
            return "\(percent)% di velocità di scorrimento"
        case .russian:
            return "\(percent)% скорости прокрутки"
        }
    }

    /// Formats the opposite-direction wheel glitch filter window in milliseconds across all 8 languages.
    public static func reversePulseWindowSummary(
        milliseconds: Int,
        language: AppLanguage = AppLanguage.current
    ) -> String {
        let clamped = min(max(milliseconds, 20), 150)
        switch language {
        case .english:
            return "\(clamped) ms filter window"
        case .turkish:
            return "\(clamped) ms filtre aralığı"
        case .spanish:
            return "Ventana de \(clamped) ms"
        case .simplifiedChinese:
            return "\(clamped) 毫秒过滤窗口"
        case .german:
            return "\(clamped) ms Filterfenster"
        case .french:
            return "Fenêtre de \(clamped) ms"
        case .italian:
            return "Finestra di \(clamped) ms"
        case .russian:
            return "Окно фильтра \(clamped) мс"
        }
    }

    private static func english(_ key: AdvancedScrollStringKey) -> String {
        switch key {
        case .sectionTitle:
            return "Advanced Scrolling"
        case .sectionSubtitle:
            return "Optional fine-tuning tools for slow scrolling, bounce feel, remote apps, zoom, and worn scroll wheels."
        case .precisionScrollTitle:
            return "Precision Scroll Key (Slow Scroll)"
        case .precisionScrollDesc:
            return "Hold a modifier key while turning the wheel to scroll slowly line by line for detailed reading or editing."
        case .precisionScrollKeyLabel:
            return "Precision Key"
        case .precisionScrollSpeedFactorLabel:
            return "Slow Scroll Speed"
        case .precisionScrollSpeedFactorDesc:
            return "Choose how slow scrolling feels while the Precision Key is held (10% to 80%)."
        case .precisionScrollSpeedAccessibilityHint:
            return "Adjusts scrolling speed while holding the Precision Scroll Key"
        case .endOfPageBounceTitle:
            return "End-of-Page Rubber Bounce"
        case .endOfPageBounceDesc:
            return "Add a soft elastic cushion when you reach the top or bottom edge of a page."
        case .instantGlideStopTitle:
            return "Instant Glide Stop"
        case .instantGlideStopDesc:
            return "Stop smooth coasting right away when you reverse wheel direction or click the mouse."
        case .remoteDesktopGuardTitle:
            return "Remote Desktop & Virtual Machine Scroll Guard"
        case .remoteDesktopGuardDesc:
            return "Keep scroll direction natural inside remote desktop and virtual machine apps by avoiding double inversion."
        case .ignoreAutomatedScrollTitle:
            return "Ignore Automated Scroll Events"
        case .ignoreAutomatedScrollDesc:
            return "Leave scroll actions triggered by automation tools and scripts untouched."
        case .stickyScrollModifiersTitle:
            return "Sticky Scroll Modifier Keys"
        case .stickyScrollModifiersDesc:
            return "Keep the modifier keys held at the start of a scroll burst active during quick scrolling so coasting does not change behavior."
        case .commandScrollPinchZoomTitle:
            return "Command + Scroll Pinch Zoom"
        case .commandScrollPinchZoomDesc:
            return "Hold Command while turning the mouse wheel to smoothly zoom in and out like a trackpad pinch."
        case .reversePulseFilterTitle:
            return "Filter Erratic Opposite-Direction Wheel Ticks"
        case .reversePulseFilterDesc:
            return "Ignore brief single-tick backward jumps caused by worn or jittery mouse scroll wheels."
        case .reversePulseWindowLabel:
            return "Glitch Filter Window"
        case .reversePulseWindowDesc:
            return "How long after steady scrolling a single opposite wheel tick is ignored (20 ms to 150 ms)."
        case .reversePulseWindowAccessibilityHint:
            return "Adjusts how long single opposite-direction wheel glitches are ignored"
        case .resetToDefaultsTitle:
            return "Reset to Defaults"
        case .resetToDefaultsAccessibilityHint:
            return "Restores default advanced scrolling settings and turns all optional filters off"
        }
    }

    private static func turkish(_ key: AdvancedScrollStringKey) -> String {
        switch key {
        case .sectionTitle:
            return "Gelişmiş Kaydırma"
        case .sectionSubtitle:
            return "Yavaş kaydırma, sayfa sonu esnekliği, uzak masaüstü koruması, yakınlaştırma ve tekerlek titreme filtresi için isteğe bağlı ayarlar."
        case .precisionScrollTitle:
            return "Hassas Kaydırma Tuşu (Yavaş Kaydırma)"
        case .precisionScrollDesc:
            return "Ayrıntılı okuma veya düzenleme için bir yardımcı tuşu basılı tutarak tekerleği yavaş ve kontrollü kaydırın."
        case .precisionScrollKeyLabel:
            return "Hassas Kaydırma Tuşu"
        case .precisionScrollSpeedFactorLabel:
            return "Yavaş Kaydırma Hızı"
        case .precisionScrollSpeedFactorDesc:
            return "Hassas Kaydırma Tuşu basılıyken kaydırmanın ne kadar yavaş olacağını seçin (%10 ile %80 arası)."
        case .precisionScrollSpeedAccessibilityHint:
            return "Hassas Kaydırma Tuşu basılı tutulurken kaydırma hızını ayarlar"
        case .endOfPageBounceTitle:
            return "Sayfa Sonu Esnek Sekme"
        case .endOfPageBounceDesc:
            return "Bir sayfanın en üstüne veya en altına ulaştığınızda yumuşak, esnek bir duruş hissi ekler."
        case .instantGlideStopTitle:
            return "Anında Kayma Durdurma"
        case .instantGlideStopDesc:
            return "Tekerlek yönünü tersine çevirdiğinizde veya fareye tıkladığınızda akıcı kaymayı hemen durdurur."
        case .remoteDesktopGuardTitle:
            return "Uzak Masaüstü ve Sanal Makine Kaydırma Koruması"
        case .remoteDesktopGuardDesc:
            return "Uzak masaüstü ve sanal makine uygulamalarında çift yön terslemesini önleyerek kaydırmayı doğru tutar."
        case .ignoreAutomatedScrollTitle:
            return "Otomatik Kaydırma Hareketlerini Yoksay"
        case .ignoreAutomatedScrollDesc:
            return "Otomasyon araçları ve betikler tarafından gönderilen kaydırma hareketlerine dokunmadan geçirir."
        case .stickyScrollModifiersTitle:
            return "Sabit Kaydırma Yardımcı Tuşları"
        case .stickyScrollModifiersDesc:
            return "Hızlı kaydırma serisinin başında basılı olan yardımcı tuşları koruyarak kayma süresince davranışın bozulmasını önler."
        case .commandScrollPinchZoomTitle:
            return "Command + Kaydırma ile Yakınlaştırma"
        case .commandScrollPinchZoomDesc:
            return "Trackpad parmak hareketi gibi pürüzsüz yakınlaştırma için Command tuşunu basılı tutarak tekerleği çevirin."
        case .reversePulseFilterTitle:
            return "Hatalı Ters Yön Tekerlek Sıçramalarını Filtrele"
        case .reversePulseFilterDesc:
            return "Aşınmış veya titreyen fare tekerleklerinin oluşturduğu tek adımlık kısa ters yön sıçramalarını engeller."
        case .reversePulseWindowLabel:
            return "Titreşim Filtre Aralığı"
        case .reversePulseWindowDesc:
            return "Düzenli kaydırma sonrasında tek bir ters yön hareketinin ne kadar süreyle yoksayılacağını seçin (20 ms ile 150 ms arası)."
        case .reversePulseWindowAccessibilityHint:
            return "Ters yöndeki tek adımlık tekerlek hatalarının yoksayılacağı süreyi ayarlar"
        case .resetToDefaultsTitle:
            return "Varsayılanlara Sıfırla"
        case .resetToDefaultsAccessibilityHint:
            return "Gelişmiş kaydırma ayarlarını varsayılana döndürür ve isteğe bağlı tüm filtreleri kapatır"
        }
    }

    private static func spanish(_ key: AdvancedScrollStringKey) -> String {
        switch key {
        case .sectionTitle:
            return "Desplazamiento avanzado"
        case .sectionSubtitle:
            return "Ajustes opcionales para desplazamiento lento, rebote suave, apps remotas, zoom y ruedas desgastadas."
        case .precisionScrollTitle:
            return "Tecla de desplazamiento preciso (lento)"
        case .precisionScrollDesc:
            return "Mantén pulsada una tecla modificadora al girar la rueda para avanzar despacio línea a línea."
        case .precisionScrollKeyLabel:
            return "Tecla de precisión"
        case .precisionScrollSpeedFactorLabel:
            return "Velocidad lenta"
        case .precisionScrollSpeedFactorDesc:
            return "Elige la velocidad de desplazamiento mientras mantienes la tecla de precisión (del 10 % al 80 %)."
        case .precisionScrollSpeedAccessibilityHint:
            return "Ajusta la velocidad de desplazamiento mientras mantienes la tecla de precisión"
        case .endOfPageBounceTitle:
            return "Rebote elástico al final de la página"
        case .endOfPageBounceDesc:
            return "Añade una amortiguación suave al llegar al borde superior o inferior de una página."
        case .instantGlideStopTitle:
            return "Frenado instantáneo de inercia"
        case .instantGlideStopDesc:
            return "Detiene el deslizamiento suave al instante cuando cambias de dirección o haces clic con el ratón."
        case .remoteDesktopGuardTitle:
            return "Protección para escritorio remoto y máquinas virtuales"
        case .remoteDesktopGuardDesc:
            return "Evita la doble inversión del desplazamiento en aplicaciones de escritorio remoto y máquinas virtuales."
        case .ignoreAutomatedScrollTitle:
            return "Ignorar desplazamientos automatizados"
        case .ignoreAutomatedScrollDesc:
            return "Deja intactos los desplazamientos generados por herramientas de automatización y secuencias."
        case .stickyScrollModifiersTitle:
            return "Mantener teclas modificadoras al desplazarse"
        case .stickyScrollModifiersDesc:
            return "Conserva las teclas modificadoras del inicio del gesto durante una ráfaga continua para evitar cambios inesperados."
        case .commandScrollPinchZoomTitle:
            return "Zoom con Comando + rueda"
        case .commandScrollPinchZoomDesc:
            return "Mantén pulsada la tecla Comando al girar la rueda para acercar o alejar suavemente como en un trackpad."
        case .reversePulseFilterTitle:
            return "Filtrar saltos erráticos en sentido contrario"
        case .reversePulseFilterDesc:
            return "Ignora breves saltos aislados en sentido opuesto causados por ruedas de ratón desgastadas."
        case .reversePulseWindowLabel:
            return "Ventana de filtrado"
        case .reversePulseWindowDesc:
            return "Define durante cuánto tiempo tras desplazarte se ignora un salto aislado en sentido contrario (20 ms a 150 ms)."
        case .reversePulseWindowAccessibilityHint:
            return "Ajusta el tiempo durante el cual se ignoran los saltos erráticos en sentido opuesto"
        case .resetToDefaultsTitle:
            return "Restablecer valores predeterminados"
        case .resetToDefaultsAccessibilityHint:
            return "Restaura los ajustes predeterminados de desplazamiento avanzado y desactiva todos los filtros opcionales"
        }
    }

    private static func simplifiedChinese(_ key: AdvancedScrollStringKey) -> String {
        switch key {
        case .sectionTitle:
            return "高级滚动"
        case .sectionSubtitle:
            return "提供慢速精细滚动、页面边缘回弹、远程桌面保护、缩放以及老化滚轮抗抖动等可选功能。"
        case .precisionScrollTitle:
            return "精细滚动键（慢速滚动）"
        case .precisionScrollDesc:
            return "滚动滚轮时按住修饰键，以缓慢稳定的速度逐行浏览，适合精细阅读或编辑。"
        case .precisionScrollKeyLabel:
            return "精细滚动键"
        case .precisionScrollSpeedFactorLabel:
            return "慢速滚动速度"
        case .precisionScrollSpeedFactorDesc:
            return "选择按住精细滚动键时的滚动速度（10% 至 80%）。"
        case .precisionScrollSpeedAccessibilityHint:
            return "调整按住精细滚动键时的滚动速度"
        case .endOfPageBounceTitle:
            return "页面边缘弹性回弹"
        case .endOfPageBounceDesc:
            return "滚动到页面顶部或底部边缘时提供柔和的弹性缓冲手感。"
        case .instantGlideStopTitle:
            return "即时停止惯性滑行"
        case .instantGlideStopDesc:
            return "反向滚动滚轮或点击鼠标时，立即停止当前的平滑惯性滑行。"
        case .remoteDesktopGuardTitle:
            return "远程桌面与虚拟机滚动保护"
        case .remoteDesktopGuardDesc:
            return "在远程桌面和虚拟机应用中避免滚动方向被重复反转，保持自然一致。"
        case .ignoreAutomatedScrollTitle:
            return "忽略自动化滚动"
        case .ignoreAutomatedScrollDesc:
            return "对由自动化工具或脚本触发的滚动保持原样，不作额外处理。"
        case .stickyScrollModifiersTitle:
            return "锁定滚动修饰键状态"
        case .stickyScrollModifiersDesc:
            return "在连续快速滚动期间保持起始修饰键状态，防止惯性阶段误切换行为。"
        case .commandScrollPinchZoomTitle:
            return "Command + 滚轮捏合缩放"
        case .commandScrollPinchZoomDesc:
            return "按住 Command 键并滚动鼠标滚轮，像触控板捏合手势一样平滑放大或缩小。"
        case .reversePulseFilterTitle:
            return "过滤滚轮反向误跳"
        case .reversePulseFilterDesc:
            return "过滤因鼠标滚轮老化或抖动引起的单格短暂反向跳动。"
        case .reversePulseWindowLabel:
            return "误跳过滤时间窗口"
        case .reversePulseWindowDesc:
            return "设置稳定滚动后忽略单次反向误跳的时间范围（20 毫秒至 150 毫秒）。"
        case .reversePulseWindowAccessibilityHint:
            return "调整忽略单次反向滚轮误跳的时间窗口"
        case .resetToDefaultsTitle:
            return "恢复默认设置"
        case .resetToDefaultsAccessibilityHint:
            return "恢复默认的高级滚动设置并关闭所有可选过滤器"
        }
    }

    private static func german(_ key: AdvancedScrollStringKey) -> String {
        switch key {
        case .sectionTitle:
            return "Erweitertes Scrollen"
        case .sectionSubtitle:
            return "Optionale Feinabstimmung für langsames Scrollen, weiches Abfedern, Remote-Apps, Zoom und abgenutzte Mausräder."
        case .precisionScrollTitle:
            return "Präzisions-Scrolltaste (Langsames Scrollen)"
        case .precisionScrollDesc:
            return "Halte beim Drehen des Mausrads eine Sondertaste gedrückt, um langsam und genau Zeile für Zeile zu scrollen."
        case .precisionScrollKeyLabel:
            return "Präzisionstaste"
        case .precisionScrollSpeedFactorLabel:
            return "Tempo beim langsamen Scrollen"
        case .precisionScrollSpeedFactorDesc:
            return "Wähle das Scrolltempo, solange die Präzisionstaste gedrückt ist (10 % bis 80 %)."
        case .precisionScrollSpeedAccessibilityHint:
            return "Stellt das Scrolltempo ein, während die Präzisions-Scrolltaste gehalten wird"
        case .endOfPageBounceTitle:
            return "Elastisches Abfedern am Seitenende"
        case .endOfPageBounceDesc:
            return "Fügt am oberen und unteren Seitenrand ein sanftes, elastisches Nachgeben hinzu."
        case .instantGlideStopTitle:
            return "Sofortiger Auslaufstopp"
        case .instantGlideStopDesc:
            return "Beendet das sanfte Nachgleiten sofort, wenn du die Scrollrichtung umkehrst oder mit der Maus klickst."
        case .remoteDesktopGuardTitle:
            return "Scrollschutz für Remote-Desktop und virtuelle Maschinen"
        case .remoteDesktopGuardDesc:
            return "Verhindert doppeltes Umkehren der Scrollrichtung in Remote-Desktop-Apps und virtuellen Maschinen."
        case .ignoreAutomatedScrollTitle:
            return "Automatisiertes Scrollen ignorieren"
        case .ignoreAutomatedScrollDesc:
            return "Lässt Scrollbewegungen von Automatisierungswerkzeugen und Skripten unverändert durch."
        case .stickyScrollModifiersTitle:
            return "Sondertasten beim Scrollen festhalten"
        case .stickyScrollModifiersDesc:
            return "Behält die zu Beginn einer flotten Scrollbewegung gedrückten Sondertasten bei, damit das Auslaufen stabil bleibt."
        case .commandScrollPinchZoomTitle:
            return "Befehlstaste + Scrollen zum Zoomen"
        case .commandScrollPinchZoomDesc:
            return "Halte die Befehlstaste gedrückt und drehe das Mausrad, um stufenlos wie mit einer Trackpad-Geste zu zoomen."
        case .reversePulseFilterTitle:
            return "Fehlsprünge des Mausrads in Gegenrichtung filtern"
        case .reversePulseFilterDesc:
            return "Blendet kurze einzelne Rückwärtssprünge aus, die bei abgenutzten oder unruhigen Mausrädern auftreten."
        case .reversePulseWindowLabel:
            return "Filterfenster für Fehlsprünge"
        case .reversePulseWindowDesc:
            return "Legt fest, wie lange nach ruhigem Scrollen ein einzelner Gegenrichtungs-Sprung ignoriert wird (20 ms bis 150 ms)."
        case .reversePulseWindowAccessibilityHint:
            return "Legt die Zeitspanne fest, in der einzelne Gegenrichtungs-Fehlsprünge des Mausrads ignoriert werden"
        case .resetToDefaultsTitle:
            return "Auf Standard zurücksetzen"
        case .resetToDefaultsAccessibilityHint:
            return "Stellt die Standardwerte für erweitertes Scrollen wieder her und schaltet alle optionalen Filter aus"
        }
    }

    private static func french(_ key: AdvancedScrollStringKey) -> String {
        switch key {
        case .sectionTitle:
            return "Défilement avancé"
        case .sectionSubtitle:
            return "Réglages optionnels pour le défilement lent, le rebond souple, les apps distantes, le zoom et les molettes usées."
        case .precisionScrollTitle:
            return "Touche de défilement précis (lent)"
        case .precisionScrollDesc:
            return "Maintenez une touche de modification en tournant la molette pour faire défiler lentement ligne par ligne."
        case .precisionScrollKeyLabel:
            return "Touche de précision"
        case .precisionScrollSpeedFactorLabel:
            return "Vitesse du défilement lent"
        case .precisionScrollSpeedFactorDesc:
            return "Choisissez la vitesse de défilement pendant le maintien de la touche de précision (10 % à 80 %)."
        case .precisionScrollSpeedAccessibilityHint:
            return "Ajuste la vitesse de défilement lorsque la touche de précision est maintenue"
        case .endOfPageBounceTitle:
            return "Rebond élastique en fin de page"
        case .endOfPageBounceDesc:
            return "Ajoute un amorti souple lorsque vous atteignez le haut ou le bas d’une page."
        case .instantGlideStopTitle:
            return "Arrêt immédiat de l’inertie"
        case .instantGlideStopDesc:
            return "Stoppe instantanément la glisse fluide lorsque vous inversez le sens de la molette ou cliquez."
        case .remoteDesktopGuardTitle:
            return "Protection pour bureau à distance et machines virtuelles"
        case .remoteDesktopGuardDesc:
            return "Évite une double inversion du sens de défilement dans les apps de bureau à distance et machines virtuelles."
        case .ignoreAutomatedScrollTitle:
            return "Ignorer les défilements automatisés"
        case .ignoreAutomatedScrollDesc:
            return "Laisse passer sans modification les défilements envoyés par les outils d’automatisation et scripts."
        case .stickyScrollModifiersTitle:
            return "Conserver les touches de modification pendant le défilement"
        case .stickyScrollModifiersDesc:
            return "Maintient les touches actives au début d’un défilement continu afin que l’inertie ne modifie pas le comportement."
        case .commandScrollPinchZoomTitle:
            return "Zoom par pincement avec Commande + molette"
        case .commandScrollPinchZoomDesc:
            return "Maintenez Commande en tournant la molette pour zoomer et dézoomer avec fluidité comme sur un trackpad."
        case .reversePulseFilterTitle:
            return "Filtrer les sauts erratiques en sens inverse"
        case .reversePulseFilterDesc:
            return "Ignore les brefs crans isolés en sens opposé provoqués par une molette usée ou instable."
        case .reversePulseWindowLabel:
            return "Fenêtre de filtrage"
        case .reversePulseWindowDesc:
            return "Durée pendant laquelle un cran isolé en sens inverse est ignoré après un défilement régulier (20 ms à 150 ms)."
        case .reversePulseWindowAccessibilityHint:
            return "Ajuste la durée pendant laquelle les sauts isolés en sens inverse de la molette sont ignorés"
        case .resetToDefaultsTitle:
            return "Réinitialiser par défaut"
        case .resetToDefaultsAccessibilityHint:
            return "Restaure les réglages par défaut du défilement avancé et désactive tous les filtres optionnels"
        }
    }

    private static func italian(_ key: AdvancedScrollStringKey) -> String {
        switch key {
        case .sectionTitle:
            return "Scorrimento avanzato"
        case .sectionSubtitle:
            return "Strumenti opzionali per scorrimento lento, rimbalzo morbido, app remote, zoom e rotelle usurate."
        case .precisionScrollTitle:
            return "Tasto di scorrimento preciso (lento)"
        case .precisionScrollDesc:
            return "Tieni premuto un tasto modificatore mentre giri la rotella per scorrere lentamente riga per riga."
        case .precisionScrollKeyLabel:
            return "Tasto precisione"
        case .precisionScrollSpeedFactorLabel:
            return "Velocità scorrimento lento"
        case .precisionScrollSpeedFactorDesc:
            return "Scegli la velocità di scorrimento mentre tieni premuto il tasto precisione (dal 10% all’80%)."
        case .precisionScrollSpeedAccessibilityHint:
            return "Regola la velocità di scorrimento mentre tieni premuto il tasto di scorrimento preciso"
        case .endOfPageBounceTitle:
            return "Rimbalzo elastico a fine pagina"
        case .endOfPageBounceDesc:
            return "Aggiunge un morbido effetto elastico quando raggiungi il bordo superiore o inferiore di una pagina."
        case .instantGlideStopTitle:
            return "Arresto immediato dello scivolamento"
        case .instantGlideStopDesc:
            return "Ferma subito lo scorrimento fluido quando inverti la direzione della rotella o fai clic con il mouse."
        case .remoteDesktopGuardTitle:
            return "Protezione per desktop remoto e macchine virtuali"
        case .remoteDesktopGuardDesc:
            return "Evita la doppia inversione dello scorrimento nelle app di desktop remoto e nelle macchine virtuali."
        case .ignoreAutomatedScrollTitle:
            return "Ignora scorrimenti automatizzati"
        case .ignoreAutomatedScrollDesc:
            return "Lascia invariati gli scorrimenti generati da strumenti di automazione e script."
        case .stickyScrollModifiersTitle:
            return "Mantieni tasti modificatori durante lo scorrimento"
        case .stickyScrollModifiersDesc:
            return "Conserva i tasti premuti all’inizio di una sequenza veloce affinché l’inerzia non cambi il comportamento."
        case .commandScrollPinchZoomTitle:
            return "Zoom con Comando + rotella"
        case .commandScrollPinchZoomDesc:
            return "Tieni premuto Comando mentre giri la rotella per ingrandire o ridurre in modo fluido come sul trackpad."
        case .reversePulseFilterTitle:
            return "Filtra scatti anomali in direzione opposta"
        case .reversePulseFilterDesc:
            return "Ignora i brevi scatti isolati all’indietro causati da rotelle del mouse usurate o imprecise."
        case .reversePulseWindowLabel:
            return "Finestra di filtraggio"
        case .reversePulseWindowDesc:
            return "Durata dopo uno scorrimento regolare in cui un singolo scatto in senso opposto viene ignorato (da 20 ms a 150 ms)."
        case .reversePulseWindowAccessibilityHint:
            return "Regola per quanto tempo vengono ignorati i singoli scatti anomali in direzione opposta"
        case .resetToDefaultsTitle:
            return "Ripristina predefiniti"
        case .resetToDefaultsAccessibilityHint:
            return "Ripristina le impostazioni predefinite dello scorrimento avanzato e disattiva tutti i filtri opzionali"
        }
    }

    private static func russian(_ key: AdvancedScrollStringKey) -> String {
        switch key {
        case .sectionTitle:
            return "Расширенная прокрутка"
        case .sectionSubtitle:
            return "Дополнительные настройки для точной медленной прокрутки, мягкого отскока, удалённых рабочих столов, масштаба и изношенных колёсиков."
        case .precisionScrollTitle:
            return "Клавиша точной прокрутки (медленная прокрутка)"
        case .precisionScrollDesc:
            return "Удерживайте клавишу-модификатор при вращении колёсика для плавной пошаговой прокрутки."
        case .precisionScrollKeyLabel:
            return "Клавиша точности"
        case .precisionScrollSpeedFactorLabel:
            return "Скорость медленной прокрутки"
        case .precisionScrollSpeedFactorDesc:
            return "Выберите скорость прокрутки при удержании клавиши точности (от 10% до 80%)."
        case .precisionScrollSpeedAccessibilityHint:
            return "Регулирует скорость прокрутки при удержании клавиши точной прокрутки"
        case .endOfPageBounceTitle:
            return "Мягкий отскок в конце страницы"
        case .endOfPageBounceDesc:
            return "Добавляет плавное упругое замедление при достижении верхнего или нижнего края страницы."
        case .instantGlideStopTitle:
            return "Мгновенная остановка инерции"
        case .instantGlideStopDesc:
            return "Сразу останавливает плавное скольжение при смене направления колёсика или нажатии кнопки мыши."
        case .remoteDesktopGuardTitle:
            return "Защита прокрутки в удалённых столах и виртуальных машинах"
        case .remoteDesktopGuardDesc:
            return "Предотвращает двойную инверсию направления прокрутки в приложениях удалённого доступа и виртуальных машинах."
        case .ignoreAutomatedScrollTitle:
            return "Игнорировать автоматическую прокрутку"
        case .ignoreAutomatedScrollDesc:
            return "Пропускает прокрутку от инструментов автоматизации и скриптов без изменений."
        case .stickyScrollModifiersTitle:
            return "Фиксация клавиш-модификаторов при прокрутке"
        case .stickyScrollModifiersDesc:
            return "Сохраняет клавиши, зажатые в начале серии прокрутки, чтобы инерция не меняла действие."
        case .commandScrollPinchZoomTitle:
            return "Масштаб через Command + колёсико"
        case .commandScrollPinchZoomDesc:
            return "Удерживайте Command при вращении колёсика для плавного увеличения и уменьшения, как жестом на трекпаде."
        case .reversePulseFilterTitle:
            return "Фильтр ложных рывков колёсика в обратную сторону"
        case .reversePulseFilterDesc:
            return "Отсекает короткие одиночные срабатывания в обратную сторону на изношенных колёсиках мыши."
        case .reversePulseWindowLabel:
            return "Окно фильтрации сбоев"
        case .reversePulseWindowDesc:
            return "Время после ровной прокрутки, в течение которого одиночный обратный щелчок игнорируется (от 20 мс до 150 мс)."
        case .reversePulseWindowAccessibilityHint:
            return "Регулирует длительность окна игнорирования одиночных обратных сбоев колёсика"
        case .resetToDefaultsTitle:
            return "Сбросить по умолчанию"
        case .resetToDefaultsAccessibilityHint:
            return "Возвращает стандартные настройки расширенной прокрутки и отключает все дополнительные фильтры"
        }
    }
}
