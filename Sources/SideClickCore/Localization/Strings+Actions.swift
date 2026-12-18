import Foundation

/// Plain-language, jargon-free keys for Phase 1 actions (Line Start, Line End, Smart Zoom)
/// and multi-click types (Single Click, Double Click, Hold).
public enum ActionsStringKey: String, CaseIterable, Sendable {
    case lineStart
    case lineStartActionTitle
    case lineStartDescription
    case lineEnd
    case lineEndActionTitle
    case lineEndDescription
    case smartZoom
    case smartZoomDescription
    case singleClick
    case singleClickDescription
    case doubleClick
    case doubleClickDescription
    case hold
    case holdDescription
    case holdDuration
    case holdDurationDescription
    case clickTypes
    case clickTypesDescription
}

/// Self-contained 8-language localization helper (`en`, `tr`, `es`, `zh-Hans`, `de`, `fr`, `it`, `ru`)
/// for actions and click types. Zero technical jargon.
public enum ActionsStrings {
    public static func text(
        _ key: ActionsStringKey,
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

    private static func english(_ key: ActionsStringKey) -> String {
        switch key {
        case .lineStart:
            return "Line Start"
        case .lineStartActionTitle:
            return "Line Start (⌘←)"
        case .lineStartDescription:
            return "Moves the text cursor to the beginning of the current line."
        case .lineEnd:
            return "Line End"
        case .lineEndActionTitle:
            return "Line End (⌘→)"
        case .lineEndDescription:
            return "Moves the text cursor to the end of the current line."
        case .smartZoom:
            return "Smart Zoom"
        case .smartZoomDescription:
            return "Zooms in or back out on webpages, PDFs, and photos just like double-tapping a Mac trackpad."
        case .singleClick:
            return "Single Click"
        case .singleClickDescription:
            return "Runs immediately when you press the button once."
        case .doubleClick:
            return "Double Click"
        case .doubleClickDescription:
            return "Runs when you press the same button twice quickly. Leave empty for instant single-click response."
        case .hold:
            return "Hold"
        case .holdDescription:
            return "Runs when you keep the button pressed until the hold duration is reached."
        case .holdDuration:
            return "Hold Duration"
        case .holdDurationDescription:
            return "How long to keep the button pressed before triggering the Hold action."
        case .clickTypes:
            return "Click Types"
        case .clickTypesDescription:
            return "Assign separate actions to Single Click, Double Click, and Hold on the same mouse button."
        }
    }

    private static func turkish(_ key: ActionsStringKey) -> String {
        switch key {
        case .lineStart:
            return "Satır Başı"
        case .lineStartActionTitle:
            return "Satır Başı (⌘←)"
        case .lineStartDescription:
            return "Metin imlecini geçerli satırın başına taşır."
        case .lineEnd:
            return "Satır Sonu"
        case .lineEndActionTitle:
            return "Satır Sonu (⌘→)"
        case .lineEndDescription:
            return "Metin imlecini geçerli satırın sonuna taşır."
        case .smartZoom:
            return "Akıllı Yakınlaştırma"
        case .smartZoomDescription:
            return "Web sayfalarında, PDF belgelerinde ve fotoğraflarda Mac izleme dörtgenine çift dokunmuş gibi yakınlaştırır veya geri uzaklaştırır."
        case .singleClick:
            return "Tek Tık"
        case .singleClickDescription:
            return "Tuşa bir kez bastığınızda anında çalışır."
        case .doubleClick:
            return "Çift Tık"
        case .doubleClickDescription:
            return "Aynı tuşa art arda iki kez hızlıca bastığınızda çalışır. Anında tek tık tepkisi için boş bırakın."
        case .hold:
            return "Basılı Tut"
        case .holdDescription:
            return "Tuşu belirlenen basılı tutma süresi dolana kadar basılı tuttuğunuzda çalışır."
        case .holdDuration:
            return "Basılı Tutma Süresi"
        case .holdDurationDescription:
            return "Basılı Tut aksiyonunu tetiklemek için tuşun ne kadar süre basılı tutulacağını belirler."
        case .clickTypes:
            return "Tıklama Türleri"
        case .clickTypesDescription:
            return "Aynı fare tuşuna Tek Tık, Çift Tık ve Basılı Tut için ayrı ayrı aksiyonlar atayın."
        }
    }

    private static func spanish(_ key: ActionsStringKey) -> String {
        switch key {
        case .lineStart:
            return "Inicio de línea"
        case .lineStartActionTitle:
            return "Inicio de línea (⌘←)"
        case .lineStartDescription:
            return "Mueve el cursor de texto al inicio de la línea actual."
        case .lineEnd:
            return "Fin de línea"
        case .lineEndActionTitle:
            return "Fin de línea (⌘→)"
        case .lineEndDescription:
            return "Mueve el cursor de texto al final de la línea actual."
        case .smartZoom:
            return "Zoom inteligente"
        case .smartZoomDescription:
            return "Acerca o aleja páginas web, PDF y fotos igual que al tocar dos veces en el trackpad del Mac."
        case .singleClick:
            return "Un clic"
        case .singleClickDescription:
            return "Se ejecuta al instante cuando pulsas el botón una vez."
        case .doubleClick:
            return "Doble clic"
        case .doubleClickDescription:
            return "Se ejecuta al pulsar el mismo botón dos veces seguidas. Déjalo vacío para una respuesta instantánea con un clic."
        case .hold:
            return "Mantener pulsado"
        case .holdDescription:
            return "Se ejecuta cuando mantienes pulsado el botón durante el tiempo configurado."
        case .holdDuration:
            return "Duración de pulsación"
        case .holdDurationDescription:
            return "Cuánto tiempo mantener pulsado el botón antes de activar la acción de mantener."
        case .clickTypes:
            return "Tipos de clic"
        case .clickTypesDescription:
            return "Asigna acciones distintas a Un clic, Doble clic y Mantener pulsado en el mismo botón del ratón."
        }
    }

    private static func simplifiedChinese(_ key: ActionsStringKey) -> String {
        switch key {
        case .lineStart:
            return "行首"
        case .lineStartActionTitle:
            return "行首 (⌘←)"
        case .lineStartDescription:
            return "将文本光标移动到当前行的开头。"
        case .lineEnd:
            return "行尾"
        case .lineEndActionTitle:
            return "行尾 (⌘→)"
        case .lineEndDescription:
            return "将文本光标移动到当前行的末尾。"
        case .smartZoom:
            return "智能缩放"
        case .smartZoomDescription:
            return "像在 Mac 触控板上双指轻点两下一样，在网页、PDF 和照片上智能放大或还原。"
        case .singleClick:
            return "单击"
        case .singleClickDescription:
            return "按一次按键时立即执行。"
        case .doubleClick:
            return "双击"
        case .doubleClickDescription:
            return "快速连按两次同一按键时执行。留空可保持单击零延迟响应。"
        case .hold:
            return "长按"
        case .holdDescription:
            return "按住按键达到设定的长按时长时执行。"
        case .holdDuration:
            return "长按时长"
        case .holdDurationDescription:
            return "触发长按操作前需要按住按键的时间。"
        case .clickTypes:
            return "点击方式"
        case .clickTypesDescription:
            return "为同一个鼠标按键的单击、双击和长按分别指定不同操作。"
        }
    }

    private static func german(_ key: ActionsStringKey) -> String {
        switch key {
        case .lineStart:
            return "Zeilenanfang"
        case .lineStartActionTitle:
            return "Zeilenanfang (⌘←)"
        case .lineStartDescription:
            return "Bewegt den Textcursor an den Anfang der aktuellen Zeile."
        case .lineEnd:
            return "Zeilenende"
        case .lineEndActionTitle:
            return "Zeilenende (⌘→)"
        case .lineEndDescription:
            return "Bewegt den Textcursor an das Ende der aktuellen Zeile."
        case .smartZoom:
            return "Intelligentes Zoomen"
        case .smartZoomDescription:
            return "Vergrößert oder verkleinert Webseiten, PDFs und Fotos wie ein Doppeltippen auf dem Mac-Trackpad."
        case .singleClick:
            return "Einfachklick"
        case .singleClickDescription:
            return "Wird sofort ausgeführt, wenn du die Taste einmal drückst."
        case .doubleClick:
            return "Doppelklick"
        case .doubleClickDescription:
            return "Wird ausgeführt, wenn du dieselbe Taste zweimal schnell drückst. Leer lassen für sofortige Reaktion beim Einfachklick."
        case .hold:
            return "Gedrückt halten"
        case .holdDescription:
            return "Wird ausgeführt, wenn du die Taste so lange gedrückt hältst, bis die Haltedauer erreicht ist."
        case .holdDuration:
            return "Haltedauer"
        case .holdDurationDescription:
            return "Legt fest, wie lange die Taste gedrückt bleiben muss, bevor die Aktion beim Gedrückthalten startet."
        case .clickTypes:
            return "Klickarten"
        case .clickTypesDescription:
            return "Weise derselben Maustaste separate Aktionen für Einfachklick, Doppelklick und Gedrückthalten zu."
        }
    }

    private static func french(_ key: ActionsStringKey) -> String {
        switch key {
        case .lineStart:
            return "Début de ligne"
        case .lineStartActionTitle:
            return "Début de ligne (⌘←)"
        case .lineStartDescription:
            return "Déplace le curseur de texte au début de la ligne actuelle."
        case .lineEnd:
            return "Fin de ligne"
        case .lineEndActionTitle:
            return "Fin de ligne (⌘→)"
        case .lineEndDescription:
            return "Déplace le curseur de texte à la fin de la ligne actuelle."
        case .smartZoom:
            return "Zoom intelligent"
        case .smartZoomDescription:
            return "Effectue un zoom avant ou arrière sur les pages web, les PDF et les photos, comme un double toucher sur le trackpad du Mac."
        case .singleClick:
            return "Clic simple"
        case .singleClickDescription:
            return "S'exécute immédiatement lorsque vous appuyez une fois sur le bouton."
        case .doubleClick:
            return "Double-clic"
        case .doubleClickDescription:
            return "S'exécute lorsque vous appuyez deux fois rapidement sur le même bouton. Laissez vide pour une réponse instantanée au clic simple."
        case .hold:
            return "Maintenir appuyé"
        case .holdDescription:
            return "S'exécute lorsque vous maintenez le bouton enfoncé jusqu'à atteindre la durée définie."
        case .holdDuration:
            return "Durée de maintien"
        case .holdDurationDescription:
            return "Définit combien de temps maintenir le bouton enfoncé avant de déclencher l'action."
        case .clickTypes:
            return "Types de clic"
        case .clickTypesDescription:
            return "Attribuez des actions distinctes au clic simple, au double-clic et au maintien sur un même bouton de souris."
        }
    }

    private static func italian(_ key: ActionsStringKey) -> String {
        switch key {
        case .lineStart:
            return "Inizio riga"
        case .lineStartActionTitle:
            return "Inizio riga (⌘←)"
        case .lineStartDescription:
            return "Sposta il cursore di testo all'inizio della riga corrente."
        case .lineEnd:
            return "Fine riga"
        case .lineEndActionTitle:
            return "Fine riga (⌘→)"
        case .lineEndDescription:
            return "Sposta il cursore di testo alla fine della riga corrente."
        case .smartZoom:
            return "Zoom intelligente"
        case .smartZoomDescription:
            return "Ingrandisce o ripristina pagine web, PDF e foto proprio come il doppio tocco sul trackpad del Mac."
        case .singleClick:
            return "Clic singolo"
        case .singleClickDescription:
            return "Si attiva subito quando premi il pulsante una volta."
        case .doubleClick:
            return "Doppio clic"
        case .doubleClickDescription:
            return "Si attiva quando premi rapidamente lo stesso pulsante due volte. Lascia vuoto per una risposta istantanea al clic singolo."
        case .hold:
            return "Tieni premuto"
        case .holdDescription:
            return "Si attiva quando tieni premuto il pulsante fino al raggiungimento della durata impostata."
        case .holdDuration:
            return "Durata pressione prolungata"
        case .holdDurationDescription:
            return "Imposta per quanto tempo tenere premuto il pulsante prima di attivare l'azione."
        case .clickTypes:
            return "Tipi di clic"
        case .clickTypesDescription:
            return "Assegna azioni diverse a Clic singolo, Doppio clic e Tieni premuto sullo stesso pulsante del mouse."
        }
    }

    private static func russian(_ key: ActionsStringKey) -> String {
        switch key {
        case .lineStart:
            return "Начало строки"
        case .lineStartActionTitle:
            return "Начало строки (⌘←)"
        case .lineStartDescription:
            return "Перемещает текстовый курсор в начало текущей строки."
        case .lineEnd:
            return "Конец строки"
        case .lineEndActionTitle:
            return "Конец строки (⌘→)"
        case .lineEndDescription:
            return "Перемещает текстовый курсор в конец текущей строки."
        case .smartZoom:
            return "Умное масштабирование"
        case .smartZoomDescription:
            return "Приближает или возвращает исходный масштаб веб-страниц, PDF и фото, как двойное касание трекпада Mac."
        case .singleClick:
            return "Одиночный клик"
        case .singleClickDescription:
            return "Срабатывает сразу при одном нажатии кнопки."
        case .doubleClick:
            return "Двойной клик"
        case .doubleClickDescription:
            return "Срабатывает при быстром двойном нажатии одной кнопки. Оставьте пустым для мгновенного одиночного клика."
        case .hold:
            return "Удержание"
        case .holdDescription:
            return "Срабатывает, когда вы удерживаете кнопку в течение заданного времени."
        case .holdDuration:
            return "Длительность удержания"
        case .holdDurationDescription:
            return "Задаёт, как долго нужно удерживать кнопку перед запуском действия."
        case .clickTypes:
            return "Типы нажатий"
        case .clickTypesDescription:
            return "Назначьте отдельные действия для одиночного клика, двойного клика и удержания на одной кнопке мыши."
        }
    }
}
