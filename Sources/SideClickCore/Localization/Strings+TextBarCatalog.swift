import Foundation

/// 8-language (`en`, `tr`, `es`, `zh-Hans`, `de`, `fr`, `it`, `ru`) catalog translations for all
/// built-in Text Bar actions, default groups, categories, and inline translation messages.
extension TextBarStrings {
    public static func localizedActionTitle(
        for actionID: String,
        fallback: String,
        language: AppLanguage = AppLanguage.current
    ) -> String {
        if language == .english {
            return fallback
        }
        guard let map = actionTitlesByID[actionID] else {
            return fallback
        }
        switch language {
        case .english: return fallback
        case .turkish: return map.tr
        case .spanish: return map.es
        case .simplifiedChinese: return map.zh
        case .german: return map.de
        case .french: return map.fr
        case .italian: return map.it
        case .russian: return map.ru
        }
    }

    public static func localizedGroupName(
        for group: TextBarGroup,
        language: AppLanguage = AppLanguage.current
    ) -> String {
        guard let entry = defaultGroupNames[group.id],
              group.name == entry.en else {
            return group.name
        }
        switch language {
        case .english: return entry.en
        case .turkish: return entry.tr
        case .spanish: return entry.es
        case .simplifiedChinese: return entry.zh
        case .german: return entry.de
        case .french: return entry.fr
        case .italian: return entry.it
        case .russian: return entry.ru
        }
    }

    public static func localizedCategoryTitle(
        _ category: TextBarActionCategory,
        language: AppLanguage = AppLanguage.current
    ) -> String {
        guard let entry = categoryTitles[category] else {
            return category.rawValue.capitalized
        }
        switch language {
        case .english: return entry.en
        case .turkish: return entry.tr
        case .spanish: return entry.es
        case .simplifiedChinese: return entry.zh
        case .german: return entry.de
        case .french: return entry.fr
        case .italian: return entry.it
        case .russian: return entry.ru
        }
    }

    public static func translateOnlineNeededError(language: AppLanguage = AppLanguage.current) -> String {
        switch language {
        case .english: return "Enable Online Actions to translate automatically, or run a local AI model."
        case .turkish: return "Otomatik çeviri için çevrimiçi eylemleri etkinleştirin veya yerel bir yapay zeka modeli çalıştırın."
        case .spanish: return "Activa las acciones en línea para traducir automáticamente o usa un modelo local."
        case .simplifiedChinese: return "开启在线操作即可自动翻译，或运行本地 AI 模型。"
        case .german: return "Aktiviere Online-Aktionen zum automatischen Übersetzen oder nutze ein lokales KI-Modell."
        case .french: return "Activez les actions en ligne pour traduire automatiquement ou utilisez un modèle local."
        case .italian: return "Attiva le azioni online per tradurre automaticamente oppure usa un modello locale."
        case .russian: return "Включите онлайн-действия для автоматического перевода или запустите локальную ИИ-модель."
        }
    }

    public static func translateEnableOnlineAndRetry(language: AppLanguage = AppLanguage.current) -> String {
        switch language {
        case .english: return "Enable Online Actions & Translate"
        case .turkish: return "Çevrimiçi Eylemleri Aç ve Çevir"
        case .spanish: return "Activar en línea y traducir"
        case .simplifiedChinese: return "开启在线操作并翻译"
        case .german: return "Online aktivieren & übersetzen"
        case .french: return "Activer en ligne et traduire"
        case .italian: return "Attiva online e traduci"
        case .russian: return "Включить онлайн и перевести"
        }
    }

    public static func translateFailedError(language: AppLanguage = AppLanguage.current) -> String {
        switch language {
        case .english: return "Translation couldn’t be completed right now. Check your connection and try again."
        case .turkish: return "Çeviri şu anda tamamlanamadı. Bağlantınızı kontrol edip tekrar deneyin."
        case .spanish: return "No se pudo completar la traducción ahora. Revisa tu conexión e inténtalo de nuevo."
        case .simplifiedChinese: return "暂时无法完成翻译。请检查网络连接后重试。"
        case .german: return "Die Übersetzung konnte gerade nicht abgeschlossen werden. Prüfe deine Verbindung und versuche es erneut."
        case .french: return "La traduction n’a pas pu être effectuée. Vérifiez votre connexion et réessayez."
        case .italian: return "Impossibile completare la traduzione ora. Controlla la connessione e riprova."
        case .russian: return "Не удалось выполнить перевод. Проверьте подключение и повторите попытку."
        }
    }

    public static func defaultOptionLabel(language: AppLanguage = AppLanguage.current) -> String {
        switch language {
        case .english: return "Default"
        case .turkish: return "Varsayılan"
        case .spanish: return "Predeterminado"
        case .simplifiedChinese: return "默认"
        case .german: return "Standard"
        case .french: return "Par défaut"
        case .italian: return "Predefinito"
        case .russian: return "По умолчанию"
        }
    }

    public static func translateEmptyInputError(language: AppLanguage = AppLanguage.current) -> String {
        switch language {
        case .english: return "Select some text first to translate."
        case .turkish: return "Çevirmek için önce bir metin seçin."
        case .spanish: return "Selecciona primero un texto para traducir."
        case .simplifiedChinese: return "请先选择要翻译的文本。"
        case .german: return "Wähle zuerst einen Text zum Übersetzen aus."
        case .french: return "Sélectionnez d’abord du texte à traduire."
        case .italian: return "Seleziona prima del testo da tradurre."
        case .russian: return "Сначала выделите текст для перевода."
        }
    }

    public static func retryActionLabel(language: AppLanguage = AppLanguage.current) -> String {
        switch language {
        case .english: return "Try Again"
        case .turkish: return "Tekrar Dene"
        case .spanish: return "Reintentar"
        case .simplifiedChinese: return "重试"
        case .german: return "Erneut versuchen"
        case .french: return "Réessayer"
        case .italian: return "Riprova"
        case .russian: return "Повторить"
        }
    }

    private struct LocalizedTuple: Sendable {
        let tr: String
        let es: String
        let zh: String
        let de: String
        let fr: String
        let it: String
        let ru: String
    }

    private struct LocalizedGroupTuple: Sendable {
        let en: String
        let tr: String
        let es: String
        let zh: String
        let de: String
        let fr: String
        let it: String
        let ru: String
    }

    private static let defaultGroupNames: [UUID: LocalizedGroupTuple] = [
        TextBarConfig.defaultGroupFormatID: .init(
            en: "Format", tr: "Biçim", es: "Formato", zh: "格式",
            de: "Format", fr: "Format", it: "Formato", ru: "Формат"
        ),
        TextBarConfig.defaultGroupAIID: .init(
            en: "AI", tr: "Yapay Zeka", es: "IA", zh: "AI",
            de: "KI", fr: "IA", it: "IA", ru: "ИИ"
        ),
        TextBarConfig.defaultGroupLanguageID: .init(
            en: "Language", tr: "Dil", es: "Idioma", zh: "语言",
            de: "Sprache", fr: "Langue", it: "Lingua", ru: "Язык"
        ),
        TextBarConfig.defaultGroupSaveID: .init(
            en: "Save", tr: "Kaydet", es: "Guardar", zh: "保存",
            de: "Speichern", fr: "Enregistrer", it: "Salva", ru: "Сохранить"
        ),
        TextBarConfig.defaultGroupToolsID: .init(
            en: "Tools", tr: "Araçlar", es: "Herramientas", zh: "工具",
            de: "Werkzeuge", fr: "Outils", it: "Strumenti", ru: "Инструменты"
        )
    ]

    private static let categoryTitles: [TextBarActionCategory: LocalizedGroupTuple] = [
        .root: .init(
            en: "General", tr: "Genel", es: "General", zh: "常用",
            de: "Allgemein", fr: "Général", it: "Generale", ru: "Общие"
        ),
        .format: .init(
            en: "Format", tr: "Biçim", es: "Formato", zh: "格式",
            de: "Format", fr: "Format", it: "Formato", ru: "Формат"
        ),
        .ai: .init(
            en: "AI", tr: "Yapay Zeka", es: "IA", zh: "AI",
            de: "KI", fr: "IA", it: "IA", ru: "ИИ"
        ),
        .language: .init(
            en: "Language", tr: "Dil", es: "Idioma", zh: "语言",
            de: "Sprache", fr: "Langue", it: "Lingua", ru: "Язык"
        ),
        .save: .init(
            en: "Save", tr: "Kaydet", es: "Guardar", zh: "保存",
            de: "Speichern", fr: "Enregistrer", it: "Salva", ru: "Сохранить"
        ),
        .tools: .init(
            en: "Tools", tr: "Araçlar", es: "Herramientas", zh: "工具",
            de: "Werkzeuge", fr: "Outils", it: "Strumenti", ru: "Инструменты"
        ),
        .custom: .init(
            en: "Custom", tr: "Özel", es: "Personalizado", zh: "自定义",
            de: "Eigen", fr: "Perso", it: "Personalizzato", ru: "Свои"
        )
    ]

    private static let actionTitlesByID: [String: LocalizedTuple] = [
        // Root (Top)
        "root.copy": .init(tr: "Kopyala", es: "Copiar", zh: "拷贝", de: "Kopieren", fr: "Copier", it: "Copia", ru: "Копировать"),
        "root.cut": .init(tr: "Kes", es: "Cortar", zh: "剪切", de: "Ausschneiden", fr: "Couper", it: "Taglia", ru: "Вырезать"),
        "root.webSearch": .init(tr: "Web'de Ara", es: "Buscar en la web", zh: "网页搜索", de: "Websuche", fr: "Recherche web", it: "Cerca sul web", ru: "Поиск в сети"),
        "root.openLink": .init(tr: "Bağlantıyı Aç", es: "Abrir enlace", zh: "打开链接", de: "Link öffnen", fr: "Ouvrir le lien", it: "Apri link", ru: "Открыть ссылку"),

        // Format (10)
        "format.bold": .init(tr: "Kalın", es: "Negrita", zh: "粗体", de: "Fett", fr: "Gras", it: "Grassetto", ru: "Жирный"),
        "format.italic": .init(tr: "İtalik", es: "Cursiva", zh: "斜体", de: "Kursiv", fr: "Italique", it: "Corsivo", ru: "Курсив"),
        "format.underline": .init(tr: "Altı Çizili", es: "Subrayado", zh: "下划线", de: "Unterstrichen", fr: "Souligné", it: "Sottolineato", ru: "Подчёркнутый"),
        "format.strikethrough": .init(tr: "Üstü Çizili", es: "Tachado", zh: "删除线", de: "Durchgestrichen", fr: "Barré", it: "Barrato", ru: "Зачёркнутый"),
        "format.clear": .init(tr: "Biçimi Temizle", es: "Limpiar formato", zh: "清除格式", de: "Format entfernen", fr: "Effacer le style", it: "Rimuovi stile", ru: "Очистить стиль"),
        "format.uppercase": .init(tr: "BÜYÜK HARF", es: "MAYÚSCULAS", zh: "全部大写", de: "GROSSBUCHSTABEN", fr: "MAJUSCULES", it: "MAIUSCOLO", ru: "ПРОПИСНЫЕ"),
        "format.lowercase": .init(tr: "küçük harf", es: "minúsculas", zh: "全部小写", de: "kleinbuchstaben", fr: "minuscules", it: "minuscolo", ru: "строчные"),
        "format.titleCase": .init(tr: "Başlık Düzeni", es: "Título", zh: "首字母大写", de: "Titelschreibung", fr: "Casse de titre", it: "Iniziali maiuscole", ru: "Как в заголовке"),
        "format.sentenceCase": .init(tr: "Cümle Düzeni", es: "Tipo oración", zh: "句首大写", de: "Satzschreibung", fr: "Casse de phrase", it: "Tipo frase", ru: "Как в предложении"),
        "format.trimLines": .init(tr: "Satırları Temizle", es: "Limpiar líneas", zh: "清理空行", de: "Zeilen bereinigen", fr: "Nettoyer lignes", it: "Pulisci righe", ru: "Очистить строки"),

        // AI (4)
        "ai.ask": .init(tr: "Yapay Zekaya Sor", es: "Preguntar a IA", zh: "询问 AI", de: "KI fragen", fr: "Demander à l’IA", it: "Chiedi all’IA", ru: "Спросить ИИ"),
        "ai.fixGrammar": .init(tr: "Dilbilgisini Düzelt", es: "Corregir gramática", zh: "修正语法", de: "Grammatik prüfen", fr: "Corriger", it: "Correggi", ru: "Исправить текст"),
        "ai.summarize": .init(tr: "Özetle", es: "Resumir", zh: "总结", de: "Zusammenfassen", fr: "Résumer", it: "Riassumi", ru: "Кратко"),
        "ai.writeFormally": .init(tr: "Resmi Dille Yaz", es: "Tono formal", zh: "正式改写", de: "Formell schreiben", fr: "Ton formel", it: "Tono formale", ru: "Официальный стиль"),

        // Language (3)
        "language.translate": .init(tr: "Çevir", es: "Traducir", zh: "翻译", de: "Übersetzen", fr: "Traduire", it: "Traduci", ru: "Перевести"),
        "language.dictionary": .init(tr: "Sözlük", es: "Diccionario", zh: "词典", de: "Lexikon", fr: "Dictionnaire", it: "Dizionario", ru: "Словарь"),
        "language.say": .init(tr: "Seslendir", es: "Leer en voz alta", zh: "朗读", de: "Vorlesen", fr: "Lire", it: "Leggi", ru: "Озвучить"),

        // Save (5)
        "save.createNote": .init(tr: "Not Oluştur", es: "Crear nota", zh: "新建备忘录", de: "Notiz erstellen", fr: "Créer une note", it: "Crea nota", ru: "Создать заметку"),
        "save.addToNote": .init(tr: "Nota Ekle", es: "Añadir a nota", zh: "添加到备忘录", de: "Zur Notiz", fr: "Ajouter à une note", it: "Aggiungi a nota", ru: "Добавить в заметку"),
        "save.addToSnippets": .init(tr: "Parçacık Kaydet", es: "Guardar fragmento", zh: "存为片段", de: "Als Snippet", fr: "Enregistrer extrait", it: "Salva frammento", ru: "В фрагменты"),
        "save.sequencePaste": .init(tr: "Sıralı Yapıştır", es: "Cola de pegado", zh: "队列粘贴", de: "Reihenfolge", fr: "File de collage", it: "Coda incolla", ru: "В очередь вставки"),
        "save.airDrop": .init(tr: "AirDrop", es: "AirDrop", zh: "隔空投送", de: "AirDrop", fr: "AirDrop", it: "AirDrop", ru: "AirDrop"),

        // Tools (10)
        "tools.screenshotOCR": .init(tr: "Ekrandan Metin", es: "Texto de pantalla", zh: "屏幕识字", de: "Text vom Bildschirm", fr: "Texte à l’écran", it: "Testo dallo schermo", ru: "Текст с экрана"),
        "tools.currency": .init(tr: "Para Birimi", es: "Moneda", zh: "汇率换算", de: "Währung", fr: "Devise", it: "Valuta", ru: "Валюта"),
        "tools.units": .init(tr: "Birimler", es: "Unidades", zh: "单位换算", de: "Einheiten", fr: "Unités", it: "Unità", ru: "Единицы"),
        "tools.convertTime": .init(tr: "Saat Dönüştür", es: "Convertir hora", zh: "时间换算", de: "Zeit umrechnen", fr: "Convertir l’heure", it: "Converti ora", ru: "Время"),
        "tools.colorPreview": .init(tr: "Renk Önizleme", es: "Vista de color", zh: "颜色预览", de: "Farbvorschau", fr: "Aperçu couleur", it: "Anteprima colore", ru: "Цвет"),
        "tools.maps": .init(tr: "Haritalar", es: "Mapas", zh: "地图", de: "Karten", fr: "Plans", it: "Mappe", ru: "Карты"),
        "tools.calendar": .init(tr: "Takvim", es: "Calendario", zh: "日历", de: "Kalender", fr: "Calendrier", it: "Calendario", ru: "Календарь"),
        "tools.addContact": .init(tr: "Kişi Ekle", es: "Añadir contacto", zh: "添加联系人", de: "Kontakt", fr: "Ajouter contact", it: "Aggiungi contatto", ru: "Контакт"),
        "tools.openLink": .init(tr: "Bağlantıyı Aç", es: "Abrir enlace", zh: "打开链接", de: "Link öffnen", fr: "Ouvrir le lien", it: "Apri link", ru: "Открыть ссылку"),
        "tools.copyWithSource": .init(tr: "Kaynakla Kopyala", es: "Copiar con fuente", zh: "连同来源拷贝", de: "Mit Quelle kopieren", fr: "Copier avec source", it: "Copia con fonte", ru: "С источником"),

        // Root (Bottom)
        "root.paste": .init(tr: "Yapıştır", es: "Pegar", zh: "粘贴", de: "Einsetzen", fr: "Coller", it: "Incolla", ru: "Вставить"),
        "root.pasteEnter": .init(tr: "Yapıştır + Enter", es: "Pegar + Enter", zh: "粘贴并回车", de: "Einsetzen + Enter", fr: "Coller + Entrée", it: "Incolla + Invio", ru: "Вставить + Enter"),
        "root.pastePlain": .init(tr: "Düz Yapıştır", es: "Pegar sin formato", zh: "纯文本粘贴", de: "Unformatiert einsetzen", fr: "Coller brut", it: "Incolla testo semplice", ru: "Как обычный текст")
    ]
}
