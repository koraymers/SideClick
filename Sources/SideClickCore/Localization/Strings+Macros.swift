import Foundation

/// Phase 3 Macros localization keys (`US-6.1`, `US-6.2`).
/// Kept self-contained in `Strings+Macros.swift` for parallel-lane merge safety.
public enum MacrosStringKey: String, CaseIterable, Sendable {
    // Tab & Header
    case tabMacros
    case macrosHeaderTitle
    case macrosHeaderSubtitle
    case macrosEnableToggle

    // Macro Management
    case createMacroTitle
    case untitledMacroName
    case macroNameLabel
    case macroNamePlaceholder
    case addStepTitle
    case noMacrosTitle
    case noMacrosSubtitle
    case runMacroTitle
    case stopMacroTitle
    case duplicateMacroTitle
    case deleteMacroTitle
    case dangerousMacroBadge
    case dangerousMacroNotice

    // Starter Templates
    case starterTemplatesSectionTitle
    case useTemplateButtonTitle
    case templateCopyAndSwitchTitle
    case templateCopyAndSwitchDesc
    case templateQuickNoteTitle
    case templateQuickNoteDesc
    case templateQuickNoteSnippetText
    case templateMuteAndLockTitle
    case templateMuteAndLockDesc

    // Step Types
    case stepSendShortcut
    case stepWait
    case stepOpenOrFocusApp
    case stepTypeText
    case stepBuiltInAction
    case stepMacOSShortcut

    // Step Editor Labels
    case stepWaitDurationLabel
    case stepTextPlaceholder
    case stepAppPickerLabel
    case stepAppleShortcutNameLabel
    case stepAppleShortcutNamePlaceholder

    // Safety Notices
    case safetyNoticeStoppedByEscape
    case safetyNoticeSecureInputPaused
    case safetyNoticeStepLimit
    case safetyNoticeNoRecursion
    case safetyNoticeEscapeHint
    case safetyNoticeSecureInputInfo

    // Reset & Accessibility
    case resetToDefaultsTitle
    case resetToDefaultsAccessibilityHint
}

/// 8-language (`en`, `tr`, `es`, `zh-Hans`, `de`, `fr`, `it`, `ru`) jargon-free copy
/// for Multi-Step Macros (`US-6.1`, `US-6.2`).
public enum MacrosStrings: Sendable {
    public static func text(
        _ key: MacrosStringKey,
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

    /// Formats a step count label for lists and VoiceOver across all 8 languages.
    public static func stepCountSummary(
        _ count: Int,
        language: AppLanguage = AppLanguage.current
    ) -> String {
        let safeCount = max(0, count)
        switch language {
        case .english:
            return safeCount == 1 ? "1 step" : "\(safeCount) steps"
        case .turkish:
            return "\(safeCount) adım"
        case .spanish:
            return safeCount == 1 ? "1 paso" : "\(safeCount) pasos"
        case .simplifiedChinese:
            return "\(safeCount) 个步骤"
        case .german:
            return safeCount == 1 ? "1 Schritt" : "\(safeCount) Schritte"
        case .french:
            return safeCount == 1 ? "1 étape" : "\(safeCount) étapes"
        case .italian:
            return safeCount == 1 ? "1 passaggio" : "\(safeCount) passaggi"
        case .russian:
            let mod10 = safeCount % 10
            let mod100 = safeCount % 100
            if mod10 == 1 && mod100 != 11 {
                return "\(safeCount) шаг"
            } else if (2...4).contains(mod10) && !(12...14).contains(mod100) {
                return "\(safeCount) шага"
            } else {
                return "\(safeCount) шагов"
            }
        }
    }

    /// Formats a wait duration in milliseconds for step rows and VoiceOver.
    public static func waitMillisecondsSummary(
        _ milliseconds: Int,
        language: AppLanguage = AppLanguage.current
    ) -> String {
        let clamped = min(max(milliseconds, 100), 2000)
        switch language {
        case .english:
            return "Wait \(clamped) ms"
        case .turkish:
            return "\(clamped) ms bekle"
        case .spanish:
            return "Esperar \(clamped) ms"
        case .simplifiedChinese:
            return "等待 \(clamped) 毫秒"
        case .german:
            return "\(clamped) ms warten"
        case .french:
            return "Attendre \(clamped) ms"
        case .italian:
            return "Attendi \(clamped) ms"
        case .russian:
            return "Подождать \(clamped) мс"
        }
    }

    private static func english(_ key: MacrosStringKey) -> String {
        switch key {
        case .tabMacros:
            return "Macros"
        case .macrosHeaderTitle:
            return "Multi-Step Macros"
        case .macrosHeaderSubtitle:
            return "Combine shortcuts, waits, apps, and Apple Shortcuts into one reliable mouse button action."
        case .macrosEnableToggle:
            return "Enable Multi-Step Macros"
        case .createMacroTitle:
            return "Create Macro"
        case .untitledMacroName:
            return "New Macro"
        case .macroNameLabel:
            return "Macro Name"
        case .macroNamePlaceholder:
            return "Enter a clear name"
        case .addStepTitle:
            return "Add Step"
        case .noMacrosTitle:
            return "No Macros Yet"
        case .noMacrosSubtitle:
            return "Start from a ready-made template below or create your own step-by-step sequence."
        case .runMacroTitle:
            return "Run Macro"
        case .stopMacroTitle:
            return "Stop Macro"
        case .duplicateMacroTitle:
            return "Duplicate"
        case .deleteMacroTitle:
            return "Delete"
        case .dangerousMacroBadge:
            return "Caution"
        case .dangerousMacroNotice:
            return "This macro types text or triggers a system lock or force-quit action. Review its steps before assigning."
        case .starterTemplatesSectionTitle:
            return "Starter Templates"
        case .useTemplateButtonTitle:
            return "Use Template"
        case .templateCopyAndSwitchTitle:
            return "Copy & Switch App"
        case .templateCopyAndSwitchDesc:
            return "Copies your current selection, pauses briefly, then switches to your previous app."
        case .templateQuickNoteTitle:
            return "Quick Note Snippet"
        case .templateQuickNoteDesc:
            return "Opens Notes, starts a fresh note, and types a clean header ready for your thoughts."
        case .templateQuickNoteSnippetText:
            return "Quick Note: "
        case .templateMuteAndLockTitle:
            return "Mute & Lock Focus"
        case .templateMuteAndLockDesc:
            return "Mutes audio immediately and locks your screen when stepping away from your desk."
        case .stepSendShortcut:
            return "Send Shortcut"
        case .stepWait:
            return "Wait"
        case .stepOpenOrFocusApp:
            return "Open or Focus App"
        case .stepTypeText:
            return "Type Text"
        case .stepBuiltInAction:
            return "Built-in Action"
        case .stepMacOSShortcut:
            return "Run Apple Shortcut"
        case .stepWaitDurationLabel:
            return "Pause Duration (100–2000 ms)"
        case .stepTextPlaceholder:
            return "Text to type (up to 500 characters)"
        case .stepAppPickerLabel:
            return "Choose Application"
        case .stepAppleShortcutNameLabel:
            return "Apple Shortcut Name"
        case .stepAppleShortcutNamePlaceholder:
            return "Exact name from the Shortcuts app"
        case .safetyNoticeStoppedByEscape:
            return "Stopped by Escape key"
        case .safetyNoticeSecureInputPaused:
            return "Paused because a password field is active"
        case .safetyNoticeStepLimit:
            return "Macro limit: 50 steps"
        case .safetyNoticeNoRecursion:
            return "Another macro is already running. Wait until it finishes or press Escape."
        case .safetyNoticeEscapeHint:
            return "Press Escape at any time to stop a running macro immediately."
        case .safetyNoticeSecureInputInfo:
            return "Typing and shortcuts pause automatically whenever a password field is active."
        case .resetToDefaultsTitle:
            return "Reset to Defaults"
        case .resetToDefaultsAccessibilityHint:
            return "Turns off macros and clears custom macro lists back to default settings"
        }
    }

    private static func turkish(_ key: MacrosStringKey) -> String {
        switch key {
        case .tabMacros:
            return "Makrolar"
        case .macrosHeaderTitle:
            return "Çok Adımlı Makrolar"
        case .macrosHeaderSubtitle:
            return "Kısayolları, beklemeleri, uygulamaları ve Apple Kestirmeleri'ni tek bir fare tuşunda birleştirin."
        case .macrosEnableToggle:
            return "Çok Adımlı Makroları Etkinleştir"
        case .createMacroTitle:
            return "Makro Oluştur"
        case .untitledMacroName:
            return "Yeni Makro"
        case .macroNameLabel:
            return "Makro Adı"
        case .macroNamePlaceholder:
            return "Anlaşılır bir ad girin"
        case .addStepTitle:
            return "Adım Ekle"
        case .noMacrosTitle:
            return "Henüz Makro Yok"
        case .noMacrosSubtitle:
            return "Aşağıdaki hazır şablonlardan biriyle başlayın veya kendi adım adım dizinizi oluşturun."
        case .runMacroTitle:
            return "Makroyu Çalıştır"
        case .stopMacroTitle:
            return "Makroyu Durdur"
        case .duplicateMacroTitle:
            return "Çoğalt"
        case .deleteMacroTitle:
            return "Sil"
        case .dangerousMacroBadge:
            return "Dikkat"
        case .dangerousMacroNotice:
            return "Bu makro metin yazar veya ekran kilitleme ya da zorla çıkış işlemi yapar. Atamadan önce adımları gözden geçirin."
        case .starterTemplatesSectionTitle:
            return "Başlangıç Şablonları"
        case .useTemplateButtonTitle:
            return "Şablonu Kullan"
        case .templateCopyAndSwitchTitle:
            return "Kopyala ve Uygulama Değiştir"
        case .templateCopyAndSwitchDesc:
            return "Seçili içeriği kopyalar, kısa bir süre bekler ve bir önceki uygulamaya geçer."
        case .templateQuickNoteTitle:
            return "Hızlı Not Şablonu"
        case .templateQuickNoteDesc:
            return "Notlar uygulamasını açar, yeni bir not başlatır ve hazır bir başlık yazar."
        case .templateQuickNoteSnippetText:
            return "Hızlı Not: "
        case .templateMuteAndLockTitle:
            return "Sesi Kapat ve Ekranı Kilitle"
        case .templateMuteAndLockDesc:
            return "Masanızdan ayrılırken sesi anında kapatır ve ekranınızı kilitler."
        case .stepSendShortcut:
            return "Kısayol Gönder"
        case .stepWait:
            return "Bekle"
        case .stepOpenOrFocusApp:
            return "Uygulamayı Aç veya Öne Getir"
        case .stepTypeText:
            return "Metin Yaz"
        case .stepBuiltInAction:
            return "Yerleşik İşlem"
        case .stepMacOSShortcut:
            return "Apple Kestirmesi Çalıştır"
        case .stepWaitDurationLabel:
            return "Bekleme Süresi (100–2000 ms)"
        case .stepTextPlaceholder:
            return "Yazılacak metin (en fazla 500 karakter)"
        case .stepAppPickerLabel:
            return "Uygulama Seç"
        case .stepAppleShortcutNameLabel:
            return "Apple Kestirme Adı"
        case .stepAppleShortcutNamePlaceholder:
            return "Kestirmeler uygulamasındaki tam ad"
        case .safetyNoticeStoppedByEscape:
            return "Escape tuşu ile durduruldu"
        case .safetyNoticeSecureInputPaused:
            return "Parola alanı etkin olduğu için duraklatıldı"
        case .safetyNoticeStepLimit:
            return "Makro sınırı: 50 adım"
        case .safetyNoticeNoRecursion:
            return "Başka bir makro zaten çalışıyor. Bitmesini bekleyin veya Escape tuşuna basın."
        case .safetyNoticeEscapeHint:
            return "Çalışan bir makroyu anında durdurmak için istediğiniz zaman Escape tuşuna basın."
        case .safetyNoticeSecureInputInfo:
            return "Bir parola alanı etkinken metin yazma ve kısayollar otomatik olarak duraklatılır."
        case .resetToDefaultsTitle:
            return "Varsayılanlara Sıfırla"
        case .resetToDefaultsAccessibilityHint:
            return "Makroları kapatır ve özel makro listesini varsayılan ayarlara sıfırlar"
        }
    }

    private static func spanish(_ key: MacrosStringKey) -> String {
        switch key {
        case .tabMacros:
            return "Macros"
        case .macrosHeaderTitle:
            return "Macros de varios pasos"
        case .macrosHeaderSubtitle:
            return "Combina atajos, pausas, aplicaciones y Atajos de Apple en una sola acción de tu ratón."
        case .macrosEnableToggle:
            return "Activar macros de varios pasos"
        case .createMacroTitle:
            return "Crear macro"
        case .untitledMacroName:
            return "Nueva macro"
        case .macroNameLabel:
            return "Nombre de la macro"
        case .macroNamePlaceholder:
            return "Escribe un nombre claro"
        case .addStepTitle:
            return "Añadir paso"
        case .noMacrosTitle:
            return "Aún no hay macros"
        case .noMacrosSubtitle:
            return "Empieza con una plantilla lista para usar o crea tu propia secuencia paso a paso."
        case .runMacroTitle:
            return "Ejecutar macro"
        case .stopMacroTitle:
            return "Detener macro"
        case .duplicateMacroTitle:
            return "Duplicar"
        case .deleteMacroTitle:
            return "Eliminar"
        case .dangerousMacroBadge:
            return "Precaución"
        case .dangerousMacroNotice:
            return "Esta macro escribe texto o activa el bloqueo de pantalla o la salida forzada. Revisa sus pasos antes de asignarla."
        case .starterTemplatesSectionTitle:
            return "Plantillas iniciales"
        case .useTemplateButtonTitle:
            return "Usar plantilla"
        case .templateCopyAndSwitchTitle:
            return "Copiar y cambiar de app"
        case .templateCopyAndSwitchDesc:
            return "Copia tu selección actual, hace una breve pausa y cambia a la aplicación anterior."
        case .templateQuickNoteTitle:
            return "Nota breve al instante"
        case .templateQuickNoteDesc:
            return "Abre Notas, crea una nota nueva y escribe un encabezado listo para tus ideas."
        case .templateQuickNoteSnippetText:
            return "Nota breve: "
        case .templateMuteAndLockTitle:
            return "Silenciar y bloquear"
        case .templateMuteAndLockDesc:
            return "Silencia el sonido al momento y bloquea la pantalla al alejarte del escritorio."
        case .stepSendShortcut:
            return "Enviar atajo"
        case .stepWait:
            return "Esperar"
        case .stepOpenOrFocusApp:
            return "Abrir o enfocar app"
        case .stepTypeText:
            return "Escribir texto"
        case .stepBuiltInAction:
            return "Acción integrada"
        case .stepMacOSShortcut:
            return "Ejecutar Atajo de Apple"
        case .stepWaitDurationLabel:
            return "Duración de la pausa (100–2000 ms)"
        case .stepTextPlaceholder:
            return "Texto para escribir (hasta 500 caracteres)"
        case .stepAppPickerLabel:
            return "Elegir aplicación"
        case .stepAppleShortcutNameLabel:
            return "Nombre del Atajo de Apple"
        case .stepAppleShortcutNamePlaceholder:
            return "Nombre exacto en la app Atajos"
        case .safetyNoticeStoppedByEscape:
            return "Detenido con la tecla Escape"
        case .safetyNoticeSecureInputPaused:
            return "En pausa porque hay un campo de contraseña activo"
        case .safetyNoticeStepLimit:
            return "Límite de macro: 50 pasos"
        case .safetyNoticeNoRecursion:
            return "Ya hay otra macro en ejecución. Espera a que termine o pulsa Escape."
        case .safetyNoticeEscapeHint:
            return "Pulsa Escape en cualquier momento para detener una macro en curso."
        case .safetyNoticeSecureInputInfo:
            return "La escritura de texto y los atajos se pausan automáticamente en campos de contraseña."
        case .resetToDefaultsTitle:
            return "Restablecer valores predeterminados"
        case .resetToDefaultsAccessibilityHint:
            return "Desactiva las macros y borra las secuencias personalizadas para volver a los ajustes predeterminados"
        }
    }

    private static func simplifiedChinese(_ key: MacrosStringKey) -> String {
        switch key {
        case .tabMacros:
            return "宏命令"
        case .macrosHeaderTitle:
            return "多步骤宏命令"
        case .macrosHeaderSubtitle:
            return "将快捷键、等待、应用切换和 Apple 快捷指令组合成一次可靠的鼠标按键操作。"
        case .macrosEnableToggle:
            return "启用多步骤宏命令"
        case .createMacroTitle:
            return "创建宏"
        case .untitledMacroName:
            return "新建宏"
        case .macroNameLabel:
            return "宏名称"
        case .macroNamePlaceholder:
            return "输入清晰易懂的名称"
        case .addStepTitle:
            return "添加步骤"
        case .noMacrosTitle:
            return "暂无宏命令"
        case .noMacrosSubtitle:
            return "可从下方模板直接开始，或自由组合你的专属分步流程。"
        case .runMacroTitle:
            return "运行宏"
        case .stopMacroTitle:
            return "停止宏"
        case .duplicateMacroTitle:
            return "复制"
        case .deleteMacroTitle:
            return "删除"
        case .dangerousMacroBadge:
            return "注意"
        case .dangerousMacroNotice:
            return "此宏包含文本输入、锁屏或强制退出操作。分配按键前请先确认各个步骤。"
        case .starterTemplatesSectionTitle:
            return "入门模板"
        case .useTemplateButtonTitle:
            return "使用模板"
        case .templateCopyAndSwitchTitle:
            return "复制并切换应用"
        case .templateCopyAndSwitchDesc:
            return "复制当前选中的内容，短暂停顿后切换到上一个应用。"
        case .templateQuickNoteTitle:
            return "速记笔记片段"
        case .templateQuickNoteDesc:
            return "打开备忘录，新建一条笔记并输入整洁的开头标题。"
        case .templateQuickNoteSnippetText:
            return "速记笔记："
        case .templateMuteAndLockTitle:
            return "静音并锁定屏幕"
        case .templateMuteAndLockDesc:
            return "离开工位时一键静音并立即锁定屏幕。"
        case .stepSendShortcut:
            return "发送快捷键"
        case .stepWait:
            return "等待"
        case .stepOpenOrFocusApp:
            return "打开或切换应用"
        case .stepTypeText:
            return "输入文本"
        case .stepBuiltInAction:
            return "内置操作"
        case .stepMacOSShortcut:
            return "运行 Apple 快捷指令"
        case .stepWaitDurationLabel:
            return "等待时长（100–2000 毫秒）"
        case .stepTextPlaceholder:
            return "要输入的文本（最多 500 个字符）"
        case .stepAppPickerLabel:
            return "选择应用程序"
        case .stepAppleShortcutNameLabel:
            return "Apple 快捷指令名称"
        case .stepAppleShortcutNamePlaceholder:
            return "“快捷指令”应用中的准确名称"
        case .safetyNoticeStoppedByEscape:
            return "已按 Escape 键停止"
        case .safetyNoticeSecureInputPaused:
            return "检测到密码输入框，已自动暂停"
        case .safetyNoticeStepLimit:
            return "宏步骤上限：50 步"
        case .safetyNoticeNoRecursion:
            return "另一个宏正在运行中，请等待完成或按 Escape 键停止。"
        case .safetyNoticeEscapeHint:
            return "运行过程中随时按 Escape 键即可立即停止。"
        case .safetyNoticeSecureInputInfo:
            return "当密码输入框处于焦点状态时，文本输入和快捷键会自动暂停。"
        case .resetToDefaultsTitle:
            return "恢复默认设置"
        case .resetToDefaultsAccessibilityHint:
            return "关闭宏功能并将自定义宏列表还原为默认设置"
        }
    }

    private static func german(_ key: MacrosStringKey) -> String {
        switch key {
        case .tabMacros:
            return "Makros"
        case .macrosHeaderTitle:
            return "Mehrstufige Makros"
        case .macrosHeaderSubtitle:
            return "Verbinde Tastenkürzel, Pausen, Apps und Apple-Kurzbefehle zu einer einzigen Mausaktion."
        case .macrosEnableToggle:
            return "Mehrstufige Makros aktivieren"
        case .createMacroTitle:
            return "Makro erstellen"
        case .untitledMacroName:
            return "Neues Makro"
        case .macroNameLabel:
            return "Makroname"
        case .macroNamePlaceholder:
            return "Klaren Namen eingeben"
        case .addStepTitle:
            return "Schritt hinzufügen"
        case .noMacrosTitle:
            return "Noch keine Makros"
        case .noMacrosSubtitle:
            return "Starte mit einer Vorlage unten oder stelle deine eigene Schrittfolge zusammen."
        case .runMacroTitle:
            return "Makro ausführen"
        case .stopMacroTitle:
            return "Makro stoppen"
        case .duplicateMacroTitle:
            return "Duplizieren"
        case .deleteMacroTitle:
            return "Löschen"
        case .dangerousMacroBadge:
            return "Hinweis"
        case .dangerousMacroNotice:
            return "Dieses Makro gibt Text ein oder sperrt den Bildschirm beziehungsweise beendet Programme sofort. Prüfe die Schritte vor dem Zuweisen."
        case .starterTemplatesSectionTitle:
            return "Startvorlagen"
        case .useTemplateButtonTitle:
            return "Vorlage verwenden"
        case .templateCopyAndSwitchTitle:
            return "Kopieren & App wechseln"
        case .templateCopyAndSwitchDesc:
            return "Kopiert deine aktuelle Auswahl, wartet kurz und wechselt zur vorherigen App."
        case .templateQuickNoteTitle:
            return "Kurze Notiz-Vorlage"
        case .templateQuickNoteDesc:
            return "Öffnet Notizen, legt eine neue Notiz an und fügt eine saubere Überschrift ein."
        case .templateQuickNoteSnippetText:
            return "Kurze Notiz: "
        case .templateMuteAndLockTitle:
            return "Stummschalten & Sperren"
        case .templateMuteAndLockDesc:
            return "Schaltet den Ton sofort stumm und sperrt den Bildschirm, wenn du deinen Platz verlässt."
        case .stepSendShortcut:
            return "Tastenkürzel senden"
        case .stepWait:
            return "Warten"
        case .stepOpenOrFocusApp:
            return "App öffnen oder fokussieren"
        case .stepTypeText:
            return "Text eingeben"
        case .stepBuiltInAction:
            return "Integrierte Aktion"
        case .stepMacOSShortcut:
            return "Apple-Kurzbefehl ausführen"
        case .stepWaitDurationLabel:
            return "Wartedauer (100–2000 ms)"
        case .stepTextPlaceholder:
            return "Einzugebender Text (bis zu 500 Zeichen)"
        case .stepAppPickerLabel:
            return "App auswählen"
        case .stepAppleShortcutNameLabel:
            return "Name des Apple-Kurzbefehls"
        case .stepAppleShortcutNamePlaceholder:
            return "Genauer Name aus der Kurzbefehle-App"
        case .safetyNoticeStoppedByEscape:
            return "Durch Escape-Taste gestoppt"
        case .safetyNoticeSecureInputPaused:
            return "Pausiert, da ein Passwortfeld aktiv ist"
        case .safetyNoticeStepLimit:
            return "Makro-Limit: 50 Schritte"
        case .safetyNoticeNoRecursion:
            return "Es läuft bereits ein anderes Makro. Warte kurz oder drücke Escape."
        case .safetyNoticeEscapeHint:
            return "Drücke jederzeit Escape, um ein laufendes Makro sofort abzubrechen."
        case .safetyNoticeSecureInputInfo:
            return "Texteingaben und Tastenkürzel pausieren automatisch in Passwortfeldern."
        case .resetToDefaultsTitle:
            return "Auf Standard zurücksetzen"
        case .resetToDefaultsAccessibilityHint:
            return "Schaltet Makros aus und setzt eigene Makros auf die Standardeinstellungen zurück"
        }
    }

    private static func french(_ key: MacrosStringKey) -> String {
        switch key {
        case .tabMacros:
            return "Macros"
        case .macrosHeaderTitle:
            return "Macros en plusieurs étapes"
        case .macrosHeaderSubtitle:
            return "Combinez raccourcis, pauses, applications et Raccourcis Apple dans un seul clic de souris."
        case .macrosEnableToggle:
            return "Activer les macros en plusieurs étapes"
        case .createMacroTitle:
            return "Créer une macro"
        case .untitledMacroName:
            return "Nouvelle macro"
        case .macroNameLabel:
            return "Nom de la macro"
        case .macroNamePlaceholder:
            return "Saisissez un nom clair"
        case .addStepTitle:
            return "Ajouter une étape"
        case .noMacrosTitle:
            return "Aucune macro pour l’instant"
        case .noMacrosSubtitle:
            return "Commencez avec un modèle prêt à l’emploi ci-dessous ou créez votre propre séquence."
        case .runMacroTitle:
            return "Exécuter la macro"
        case .stopMacroTitle:
            return "Arrêter la macro"
        case .duplicateMacroTitle:
            return "Dupliquer"
        case .deleteMacroTitle:
            return "Supprimer"
        case .dangerousMacroBadge:
            return "Prudence"
        case .dangerousMacroNotice:
            return "Cette macro saisit du texte ou déclenche le verrouillage de l’écran ou la fermeture forcée. Vérifiez ses étapes avant de l’assigner."
        case .starterTemplatesSectionTitle:
            return "Modèles de départ"
        case .useTemplateButtonTitle:
            return "Utiliser le modèle"
        case .templateCopyAndSwitchTitle:
            return "Copier et changer d’app"
        case .templateCopyAndSwitchDesc:
            return "Copie votre sélection actuelle, marque une courte pause, puis bascule vers l’application précédente."
        case .templateQuickNoteTitle:
            return "Note express"
        case .templateQuickNoteDesc:
            return "Ouvre Notes, crée une nouvelle note et saisit un en-tête prêt pour vos idées."
        case .templateQuickNoteSnippetText:
            return "Note express : "
        case .templateMuteAndLockTitle:
            return "Couper le son et verrouiller"
        case .templateMuteAndLockDesc:
            return "Coupe immédiatement le son et verrouille l’écran lorsque vous quittez votre bureau."
        case .stepSendShortcut:
            return "Envoyer un raccourci"
        case .stepWait:
            return "Attendre"
        case .stepOpenOrFocusApp:
            return "Ouvrir ou afficher l’app"
        case .stepTypeText:
            return "Saisir du texte"
        case .stepBuiltInAction:
            return "Action intégrée"
        case .stepMacOSShortcut:
            return "Lancer un Raccourci Apple"
        case .stepWaitDurationLabel:
            return "Durée de la pause (100–2000 ms)"
        case .stepTextPlaceholder:
            return "Texte à saisir (500 caractères maximum)"
        case .stepAppPickerLabel:
            return "Choisir une application"
        case .stepAppleShortcutNameLabel:
            return "Nom du Raccourci Apple"
        case .stepAppleShortcutNamePlaceholder:
            return "Nom exact dans l’app Raccourcis"
        case .safetyNoticeStoppedByEscape:
            return "Arrêté par la touche Échap"
        case .safetyNoticeSecureInputPaused:
            return "Mis en pause car un champ de mot de passe est actif"
        case .safetyNoticeStepLimit:
            return "Limite de macro : 50 étapes"
        case .safetyNoticeNoRecursion:
            return "Une autre macro est déjà en cours. Patientez ou appuyez sur Échap."
        case .safetyNoticeEscapeHint:
            return "Appuyez sur Échap à tout moment pour arrêter immédiatement une macro."
        case .safetyNoticeSecureInputInfo:
            return "La saisie de texte et les raccourcis se mettent en pause dans les champs de mot de passe."
        case .resetToDefaultsTitle:
            return "Réinitialiser par défaut"
        case .resetToDefaultsAccessibilityHint:
            return "Désactive les macros et réinitialise la liste personnalisée aux valeurs par défaut"
        }
    }

    private static func italian(_ key: MacrosStringKey) -> String {
        switch key {
        case .tabMacros:
            return "Macro"
        case .macrosHeaderTitle:
            return "Macro a più passaggi"
        case .macrosHeaderSubtitle:
            return "Combina scorciatoie, pause, app e Comandi Apple in un solo pulsante del mouse."
        case .macrosEnableToggle:
            return "Attiva macro a più passaggi"
        case .createMacroTitle:
            return "Crea macro"
        case .untitledMacroName:
            return "Nuova macro"
        case .macroNameLabel:
            return "Nome macro"
        case .macroNamePlaceholder:
            return "Inserisci un nome chiaro"
        case .addStepTitle:
            return "Aggiungi passaggio"
        case .noMacrosTitle:
            return "Nessuna macro ancora"
        case .noMacrosSubtitle:
            return "Inizia da un modello pronto qui sotto oppure crea la tua sequenza passo dopo passo."
        case .runMacroTitle:
            return "Esegui macro"
        case .stopMacroTitle:
            return "Interrompi macro"
        case .duplicateMacroTitle:
            return "Duplica"
        case .deleteMacroTitle:
            return "Elimina"
        case .dangerousMacroBadge:
            return "Attenzione"
        case .dangerousMacroNotice:
            return "Questa macro digita testo oppure attiva il blocco schermo o l’uscita forzata. Controlla i passaggi prima di assegnarla."
        case .starterTemplatesSectionTitle:
            return "Modelli iniziali"
        case .useTemplateButtonTitle:
            return "Usa modello"
        case .templateCopyAndSwitchTitle:
            return "Copia e cambia app"
        case .templateCopyAndSwitchDesc:
            return "Copia la selezione corrente, attende un istante e passa all’app precedente."
        case .templateQuickNoteTitle:
            return "Appunto veloce"
        case .templateQuickNoteDesc:
            return "Apre Note, crea una nuova nota e inserisce un’intestazione pronta per scrivere."
        case .templateQuickNoteSnippetText:
            return "Appunto veloce: "
        case .templateMuteAndLockTitle:
            return "Silenzia e blocca schermo"
        case .templateMuteAndLockDesc:
            return "Disattiva subito l’audio e blocca lo schermo quando ti allontani dalla scrivania."
        case .stepSendShortcut:
            return "Invia scorciatoia"
        case .stepWait:
            return "Attendi"
        case .stepOpenOrFocusApp:
            return "Apri o porta in primo piano app"
        case .stepTypeText:
            return "Digita testo"
        case .stepBuiltInAction:
            return "Azione integrata"
        case .stepMacOSShortcut:
            return "Esegui comando Apple"
        case .stepWaitDurationLabel:
            return "Durata pausa (100–2000 ms)"
        case .stepTextPlaceholder:
            return "Testo da digitare (massimo 500 caratteri)"
        case .stepAppPickerLabel:
            return "Scegli applicazione"
        case .stepAppleShortcutNameLabel:
            return "Nome del comando Apple"
        case .stepAppleShortcutNamePlaceholder:
            return "Nome esatto nell’app Comandi"
        case .safetyNoticeStoppedByEscape:
            return "Interrotto con il tasto Esc"
        case .safetyNoticeSecureInputPaused:
            return "In pausa perché è attivo un campo password"
        case .safetyNoticeStepLimit:
            return "Limite macro: 50 passaggi"
        case .safetyNoticeNoRecursion:
            return "Un’altra macro è già in esecuzione. Attendi il termine o premi Esc."
        case .safetyNoticeEscapeHint:
            return "Premi Esc in qualsiasi momento per fermare subito una macro in esecuzione."
        case .safetyNoticeSecureInputInfo:
            return "La digitazione e le scorciatoie vanno in pausa automaticamente nei campi password."
        case .resetToDefaultsTitle:
            return "Ripristina predefiniti"
        case .resetToDefaultsAccessibilityHint:
            return "Disattiva le macro e riporta l’elenco personalizzato alle impostazioni predefinite"
        }
    }

    private static func russian(_ key: MacrosStringKey) -> String {
        switch key {
        case .tabMacros:
            return "Макросы"
        case .macrosHeaderTitle:
            return "Многошаговые макросы"
        case .macrosHeaderSubtitle:
            return "Объединяйте сочетания клавиш, паузы, приложения и Команды Apple на одной кнопке мыши."
        case .macrosEnableToggle:
            return "Включить многошаговые макросы"
        case .createMacroTitle:
            return "Создать макрос"
        case .untitledMacroName:
            return "Новый макрос"
        case .macroNameLabel:
            return "Название макроса"
        case .macroNamePlaceholder:
            return "Введите понятное название"
        case .addStepTitle:
            return "Добавить шаг"
        case .noMacrosTitle:
            return "Макросов пока нет"
        case .noMacrosSubtitle:
            return "Начните с готового шаблона ниже или соберите свою последовательность шаг за шагом."
        case .runMacroTitle:
            return "Запустить макрос"
        case .stopMacroTitle:
            return "Остановить макрос"
        case .duplicateMacroTitle:
            return "Дублировать"
        case .deleteMacroTitle:
            return "Удалить"
        case .dangerousMacroBadge:
            return "Внимание"
        case .dangerousMacroNotice:
            return "Этот макрос вводит текст, блокирует экран или вызывает принудительное завершение. Проверьте шаги перед назначением."
        case .starterTemplatesSectionTitle:
            return "Готовые шаблоны"
        case .useTemplateButtonTitle:
            return "Использовать шаблон"
        case .templateCopyAndSwitchTitle:
            return "Скопировать и переключить"
        case .templateCopyAndSwitchDesc:
            return "Копирует выделенный фрагмент, делает короткую паузу и переключает на предыдущее приложение."
        case .templateQuickNoteTitle:
            return "Быстрая заметка"
        case .templateQuickNoteDesc:
            return "Открывает Заметки, создаёт новую запись и вводит аккуратный заголовок."
        case .templateQuickNoteSnippetText:
            return "Быстрая заметка: "
        case .templateMuteAndLockTitle:
            return "Без звука и блокировка"
        case .templateMuteAndLockDesc:
            return "Мгновенно отключает звук и блокирует экран, когда вы отходите от стола."
        case .stepSendShortcut:
            return "Отправить сочетание"
        case .stepWait:
            return "Подождать"
        case .stepOpenOrFocusApp:
            return "Открыть или показать приложение"
        case .stepTypeText:
            return "Ввести текст"
        case .stepBuiltInAction:
            return "Встроенное действие"
        case .stepMacOSShortcut:
            return "Запустить Команду Apple"
        case .stepWaitDurationLabel:
            return "Длительность паузы (100–2000 мс)"
        case .stepTextPlaceholder:
            return "Текст для ввода (до 500 символов)"
        case .stepAppPickerLabel:
            return "Выбрать приложение"
        case .stepAppleShortcutNameLabel:
            return "Название Команды Apple"
        case .stepAppleShortcutNamePlaceholder:
            return "Точное название из приложения Команды"
        case .safetyNoticeStoppedByEscape:
            return "Остановлено клавишей Escape"
        case .safetyNoticeSecureInputPaused:
            return "Приостановлено, так как активно поле ввода пароля"
        case .safetyNoticeStepLimit:
            return "Лимит макроса: 50 шагов"
        case .safetyNoticeNoRecursion:
            return "Другой макрос уже выполняется. Дождитесь завершения или нажмите Escape."
        case .safetyNoticeEscapeHint:
            return "Нажмите Escape в любой момент, чтобы мгновенно остановить макрос."
        case .safetyNoticeSecureInputInfo:
            return "Ввод текста и сочетания клавиш автоматически приостанавливаются в полях пароля."
        case .resetToDefaultsTitle:
            return "Сбросить по умолчанию"
        case .resetToDefaultsAccessibilityHint:
            return "Отключает макросы и очищает пользовательские списки до настроек по умолчанию"
        }
    }
}
