import Foundation

/// Phase 2 Gesture Compass HUD & Overlay localization keys (`US-4.2`).
/// Kept self-contained in `Strings+CompassHUD.swift` for parallel-lane merge safety.
public enum CompassHUDStringKey: String, CaseIterable, Sendable {
    case gestureCompass
    case releaseToTrigger
    case moveFurtherToChoose
    case motionTrail
    case previewCompass
    case compassOverlay
    case centerCancelHint
    case noDirectionSelected
    case overlayAccessibilityLabel
    case motionTrailAccessibilityHint
    case previewCompassAccessibilityHint
}

/// 8-language (`en`, `tr`, `es`, `zh-Hans`, `de`, `fr`, `it`, `ru`) jargon-free copy
/// for the Gesture Compass HUD & Overlay.
public enum CompassHUDStrings: Sendable {
    public static func text(
        _ key: CompassHUDStringKey,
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

    /// Formats a VoiceOver value describing the current Gesture Compass selection.
    public static func accessibilitySelectionValue(
        activeActionTitle: String?,
        language: AppLanguage = AppLanguage.current
    ) -> String {
        if let title = activeActionTitle?.trimmingCharacters(in: .whitespacesAndNewlines),
           !title.isEmpty {
            return "\(title). \(text(.releaseToTrigger, language: language))"
        }
        return text(.moveFurtherToChoose, language: language)
    }

    private static func english(_ key: CompassHUDStringKey) -> String {
        switch key {
        case .gestureCompass:
            return "Gesture Compass"
        case .releaseToTrigger:
            return "Release to Trigger"
        case .moveFurtherToChoose:
            return "Move further to choose"
        case .motionTrail:
            return "Motion Trail"
        case .previewCompass:
            return "Preview Compass"
        case .compassOverlay:
            return "Compass Overlay"
        case .centerCancelHint:
            return "Return to center to cancel"
        case .noDirectionSelected:
            return "No direction selected"
        case .overlayAccessibilityLabel:
            return "Gesture Compass overlay"
        case .motionTrailAccessibilityHint:
            return "Shows a soft path following your pointer while choosing a gesture"
        case .previewCompassAccessibilityHint:
            return "Shows a live preview of the Gesture Compass overlay"
        }
    }

    private static func turkish(_ key: CompassHUDStringKey) -> String {
        switch key {
        case .gestureCompass:
            return "Hareket Pusulası"
        case .releaseToTrigger:
            return "Çalıştırmak için bırakın"
        case .moveFurtherToChoose:
            return "Seçmek için biraz daha hareket ettirin"
        case .motionTrail:
            return "Hareket İzi"
        case .previewCompass:
            return "Pusulayı Önizle"
        case .compassOverlay:
            return "Pusula Katmanı"
        case .centerCancelHint:
            return "İptal için merkeze dönün"
        case .noDirectionSelected:
            return "Yön seçilmedi"
        case .overlayAccessibilityLabel:
            return "Hareket Pusulası katmanı"
        case .motionTrailAccessibilityHint:
            return "Hareket seçerken imlecinizi izleyen yumuşak bir iz gösterir"
        case .previewCompassAccessibilityHint:
            return "Hareket Pusulası katmanının canlı önizlemesini gösterir"
        }
    }

    private static func spanish(_ key: CompassHUDStringKey) -> String {
        switch key {
        case .gestureCompass:
            return "Brújula de gestos"
        case .releaseToTrigger:
            return "Suelta para activar"
        case .moveFurtherToChoose:
            return "Mueve un poco más para elegir"
        case .motionTrail:
            return "Estela de movimiento"
        case .previewCompass:
            return "Vista previa de la brújula"
        case .compassOverlay:
            return "Superposición de brújula"
        case .centerCancelHint:
            return "Vuelve al centro para cancelar"
        case .noDirectionSelected:
            return "Ninguna dirección seleccionada"
        case .overlayAccessibilityLabel:
            return "Superposición de la brújula de gestos"
        case .motionTrailAccessibilityHint:
            return "Muestra un trazo suave que sigue al puntero al elegir un gesto"
        case .previewCompassAccessibilityHint:
            return "Muestra una vista previa en vivo de la superposición de la brújula"
        }
    }

    private static func simplifiedChinese(_ key: CompassHUDStringKey) -> String {
        switch key {
        case .gestureCompass:
            return "手势罗盘"
        case .releaseToTrigger:
            return "松开以触发"
        case .moveFurtherToChoose:
            return "继续移动以选择"
        case .motionTrail:
            return "移动轨迹"
        case .previewCompass:
            return "预览罗盘"
        case .compassOverlay:
            return "罗盘浮层"
        case .centerCancelHint:
            return "回到中心即可取消"
        case .noDirectionSelected:
            return "未选择方向"
        case .overlayAccessibilityLabel:
            return "手势罗盘浮层"
        case .motionTrailAccessibilityHint:
            return "选择手势时显示跟随指针的柔和轨迹"
        case .previewCompassAccessibilityHint:
            return "显示手势罗盘浮层的实时预览"
        }
    }

    private static func german(_ key: CompassHUDStringKey) -> String {
        switch key {
        case .gestureCompass:
            return "Gestenkompass"
        case .releaseToTrigger:
            return "Zum Auslösen loslassen"
        case .moveFurtherToChoose:
            return "Weiter bewegen zum Auswählen"
        case .motionTrail:
            return "Bewegungsspur"
        case .previewCompass:
            return "Kompass-Vorschau"
        case .compassOverlay:
            return "Kompass-Einblendung"
        case .centerCancelHint:
            return "Zur Mitte zurückkehren zum Abbrechen"
        case .noDirectionSelected:
            return "Keine Richtung ausgewählt"
        case .overlayAccessibilityLabel:
            return "Gestenkompass-Einblendung"
        case .motionTrailAccessibilityHint:
            return "Zeigt beim Auswählen einer Geste eine weiche Spur hinter dem Zeiger"
        case .previewCompassAccessibilityHint:
            return "Zeigt eine Live-Vorschau der Gestenkompass-Einblendung"
        }
    }

    private static func french(_ key: CompassHUDStringKey) -> String {
        switch key {
        case .gestureCompass:
            return "Boussole de gestes"
        case .releaseToTrigger:
            return "Relâchez pour déclencher"
        case .moveFurtherToChoose:
            return "Déplacez davantage pour choisir"
        case .motionTrail:
            return "Traînée de mouvement"
        case .previewCompass:
            return "Aperçu de la boussole"
        case .compassOverlay:
            return "Superposition de boussole"
        case .centerCancelHint:
            return "Revenez au centre pour annuler"
        case .noDirectionSelected:
            return "Aucune direction sélectionnée"
        case .overlayAccessibilityLabel:
            return "Superposition de la boussole de gestes"
        case .motionTrailAccessibilityHint:
            return "Affiche un tracé doux suivant le pointeur lors du choix d’un geste"
        case .previewCompassAccessibilityHint:
            return "Affiche un aperçu en direct de la superposition de boussole"
        }
    }

    private static func italian(_ key: CompassHUDStringKey) -> String {
        switch key {
        case .gestureCompass:
            return "Bussola dei gesti"
        case .releaseToTrigger:
            return "Rilascia per attivare"
        case .moveFurtherToChoose:
            return "Sposta un po' di più per scegliere"
        case .motionTrail:
            return "Scia di movimento"
        case .previewCompass:
            return "Anteprima bussola"
        case .compassOverlay:
            return "Sovrapposizione bussola"
        case .centerCancelHint:
            return "Torna al centro per annullare"
        case .noDirectionSelected:
            return "Nessuna direzione selezionata"
        case .overlayAccessibilityLabel:
            return "Sovrapposizione della bussola dei gesti"
        case .motionTrailAccessibilityHint:
            return "Mostra una scia morbida che segue il puntatore mentre scegli un gesto"
        case .previewCompassAccessibilityHint:
            return "Mostra un'anteprima dal vivo della sovrapposizione della bussola"
        }
    }

    private static func russian(_ key: CompassHUDStringKey) -> String {
        switch key {
        case .gestureCompass:
            return "Компас жестов"
        case .releaseToTrigger:
            return "Отпустите для запуска"
        case .moveFurtherToChoose:
            return "Переместите дальше для выбора"
        case .motionTrail:
            return "След движения"
        case .previewCompass:
            return "Предпросмотр компаса"
        case .compassOverlay:
            return "Наложение компаса"
        case .centerCancelHint:
            return "Вернитесь в центр для отмены"
        case .noDirectionSelected:
            return "Направление не выбрано"
        case .overlayAccessibilityLabel:
            return "Наложение компаса жестов"
        case .motionTrailAccessibilityHint:
            return "Показывает плавный след за указателем при выборе жеста"
        case .previewCompassAccessibilityHint:
            return "Показывает живой предпросмотр наложения компаса жестов"
        }
    }
}
