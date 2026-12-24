import Foundation

/// Plain-language, jargon-free copy keys for the Menu Bar hover items card inside Focus & Shield.
public enum MenuBarHoverStringKey: String, CaseIterable, Sendable {
    case cardTitle
    case toggleTitle
    case toggleSubtitle
    case statusActive
    case statusDefault
    case statusPermissionNeeded
    case previewHoverHint
    case previewDefaultHint
    case permissionBannerTitle
    case permissionScopedBody
    case permissionFullDiskBody
    case commandFailedTitle
    case commandFailedBody
    case grantAccessButton
    case openPrivacyButton
    case retryButton
    case restoreDefaultButton
    case panelPrompt
}

/// 8-language (`en`, `tr`, `es`, `zh-Hans`, `de`, `fr`, `it`, `ru`) UX copy for Menu Bar hover items.
/// Follows `better-writing` rules: settings describe the ON state, errors explain how to fix,
/// buttons start with verbs, and zero technical jargon appears in user-facing text.
public enum MenuBarHoverStrings: Sendable {
    public static func text(
        _ key: MenuBarHoverStringKey,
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

    private static func english(_ key: MenuBarHoverStringKey) -> String {
        switch key {
        case .cardTitle: return "Menu Bar Hover Reveal"
        case .toggleTitle: return "Show menu bar items on hover"
        case .toggleSubtitle: return "Keeps the menu bar clean and reveals icons when your pointer moves over it. Turn off to restore the macOS default."
        case .statusActive: return "Active"
        case .statusDefault: return "macOS Default"
        case .statusPermissionNeeded: return "Permission needed"
        case .previewHoverHint: return "Icons appear on hover"
        case .previewDefaultHint: return "Standard macOS menu bar"
        case .permissionBannerTitle: return "Access needed to update menu bar settings"
        case .permissionScopedBody: return "Select your macOS preferences file when asked so SideClick can update this setting. You can change this anytime."
        case .permissionFullDiskBody: return "macOS still blocked this change. Allow SideClick in Full Disk Access, then click Try Again."
        case .commandFailedTitle: return "Couldn't update menu bar setting"
        case .commandFailedBody: return "Please try again. If the issue keeps happening, restart SideClick and retry."
        case .grantAccessButton: return "Grant Access"
        case .openPrivacyButton: return "Open Privacy Settings"
        case .retryButton: return "Try Again"
        case .restoreDefaultButton: return "Restore Default"
        case .panelPrompt: return "Allow"
        }
    }

    private static func turkish(_ key: MenuBarHoverStringKey) -> String {
        switch key {
        case .cardTitle: return "Menü Çubuğunda Üzerine Gelince Göster"
        case .toggleTitle: return "Menü çubuğu simgelerini üzerine gelince göster"
        case .toggleSubtitle: return "Menü çubuğunu sade tutar, imleç üzerine geldiğinde simgeleri gösterir. Kapattığınızda macOS varsayılanı geri yüklenir."
        case .statusActive: return "Etkin"
        case .statusDefault: return "macOS Varsayılanı"
        case .statusPermissionNeeded: return "İzin gerekli"
        case .previewHoverHint: return "Üzerine gelince görünür"
        case .previewDefaultHint: return "Standart macOS menü çubuğu"
        case .permissionBannerTitle: return "Menü çubuğu ayarını güncellemek için izin gerekli"
        case .permissionScopedBody: return "macOS sorduğunda tercihler dosyanızı seçin; SideClick bu ayarı güvenle güncellesin. İstediğiniz zaman değiştirebilirsiniz."
        case .permissionFullDiskBody: return "macOS bu değişikliği hâlâ engelliyor. Gizlilik ayarlarından Tam Disk Erişimi verip Tekrar Dene'ye tıklayın."
        case .commandFailedTitle: return "Menü çubuğu ayarı güncellenemedi"
        case .commandFailedBody: return "Lütfen tekrar deneyin. Sorun sürerse SideClick'i yeniden başlatıp deneyin."
        case .grantAccessButton: return "İzin Ver"
        case .openPrivacyButton: return "Gizlilik Ayarlarını Aç"
        case .retryButton: return "Tekrar Dene"
        case .restoreDefaultButton: return "Varsayılana Dön"
        case .panelPrompt: return "İzin Ver"
        }
    }

    private static func spanish(_ key: MenuBarHoverStringKey) -> String {
        switch key {
        case .cardTitle: return "Mostrar barra de menús al pasar el cursor"
        case .toggleTitle: return "Mostrar iconos al pasar el cursor"
        case .toggleSubtitle: return "Mantiene la barra de menús despejada y muestra los iconos al acercar el puntero. Desactívalo para volver al ajuste de macOS."
        case .statusActive: return "Activo"
        case .statusDefault: return "Predeterminado"
        case .statusPermissionNeeded: return "Permiso necesario"
        case .previewHoverHint: return "Visible al pasar el cursor"
        case .previewDefaultHint: return "Barra de menús estándar"
        case .permissionBannerTitle: return "Se necesita acceso para cambiar la barra de menús"
        case .permissionScopedBody: return "Selecciona el archivo de preferencias de macOS cuando se te solicite para actualizar este ajuste."
        case .permissionFullDiskBody: return "macOS sigue bloqueando el cambio. Permite a SideClick en Acceso total al disco y pulsa Reintentar."
        case .commandFailedTitle: return "No se pudo actualizar la barra de menús"
        case .commandFailedBody: return "Inténtalo de nuevo. Si el problema continúa, reinicia SideClick y vuelve a probar."
        case .grantAccessButton: return "Conceder acceso"
        case .openPrivacyButton: return "Abrir privacidad"
        case .retryButton: return "Reintentar"
        case .restoreDefaultButton: return "Restaurar"
        case .panelPrompt: return "Permitir"
        }
    }

    private static func simplifiedChinese(_ key: MenuBarHoverStringKey) -> String {
        switch key {
        case .cardTitle: return "悬停显示菜单栏图标"
        case .toggleTitle: return "鼠标悬停时显示菜单栏项目"
        case .toggleSubtitle: return "保持菜单栏简洁，指针移至上方时显示图标。关闭后恢复 macOS 默认行为。"
        case .statusActive: return "已启用"
        case .statusDefault: return "系统默认"
        case .statusPermissionNeeded: return "需要权限"
        case .previewHoverHint: return "悬停时显示图标"
        case .previewDefaultHint: return "标准 macOS 菜单栏"
        case .permissionBannerTitle: return "需要访问权限以更新菜单栏设置"
        case .permissionScopedBody: return "请在系统提示时选择你的 macOS 偏好设置文件，以便 SideClick 更新此设置。"
        case .permissionFullDiskBody: return "macOS 仍阻止了此次更改。请在“完全磁盘访问权限”中允许 SideClick，然后点击重试。"
        case .commandFailedTitle: return "无法更新菜单栏设置"
        case .commandFailedBody: return "请重试。如果问题持续存在，请重启 SideClick 后再试。"
        case .grantAccessButton: return "授予权限"
        case .openPrivacyButton: return "打开隐私设置"
        case .retryButton: return "重试"
        case .restoreDefaultButton: return "恢复默认"
        case .panelPrompt: return "允许"
        }
    }

    private static func german(_ key: MenuBarHoverStringKey) -> String {
        switch key {
        case .cardTitle: return "Menüleiste beim Zeigen einblenden"
        case .toggleTitle: return "Menüleistenobjekte beim Zeigen einblenden"
        case .toggleSubtitle: return "Hält die Menüleiste ruhig und zeigt Symbole, sobald der Zeiger darüber fährt. Beim Ausschalten gilt wieder die macOS-Standardeinstellung."
        case .statusActive: return "Aktiv"
        case .statusDefault: return "macOS-Standard"
        case .statusPermissionNeeded: return "Zugriff nötig"
        case .previewHoverHint: return "Erscheint beim Zeigen"
        case .previewDefaultHint: return "Standard-Menüleiste"
        case .permissionBannerTitle: return "Zugriff für Menüleisten-Einstellung nötig"
        case .permissionScopedBody: return "Wähle bei der Abfrage deine macOS-Einstellungsdatei aus, damit SideClick diese Option aktualisieren kann."
        case .permissionFullDiskBody: return "macOS blockiert die Änderung weiterhin. Aktiviere SideClick unter Festplattenvollzugriff und klicke auf Erneut versuchen."
        case .commandFailedTitle: return "Menüleisten-Einstellung konnte nicht aktualisiert werden"
        case .commandFailedBody: return "Bitte versuche es erneut. Wenn das Problem bleibt, starte SideClick neu."
        case .grantAccessButton: return "Zugriff erlauben"
        case .openPrivacyButton: return "Datenschutz öffnen"
        case .retryButton: return "Erneut versuchen"
        case .restoreDefaultButton: return "Zurücksetzen"
        case .panelPrompt: return "Erlauben"
        }
    }

    private static func french(_ key: MenuBarHoverStringKey) -> String {
        switch key {
        case .cardTitle: return "Afficher la barre des menus au survol"
        case .toggleTitle: return "Afficher les éléments au survol"
        case .toggleSubtitle: return "Garde la barre des menus épurée et révèle les icônes lorsque le pointeur la survole. Désactivez pour rétablir le réglage macOS."
        case .statusActive: return "Actif"
        case .statusDefault: return "Réglage macOS"
        case .statusPermissionNeeded: return "Autorisation requise"
        case .previewHoverHint: return "Apparaît au survol"
        case .previewDefaultHint: return "Barre des menus standard"
        case .permissionBannerTitle: return "Accès requis pour modifier la barre des menus"
        case .permissionScopedBody: return "Sélectionnez votre fichier de préférences macOS lorsqu'il vous est demandé afin que SideClick puisse appliquer ce réglage."
        case .permissionFullDiskBody: return "macOS bloque encore ce changement. Autorisez SideClick dans Accès complet au disque puis cliquez sur Réessayer."
        case .commandFailedTitle: return "Impossible de mettre à jour la barre des menus"
        case .commandFailedBody: return "Veuillez réessayer. Si le problème persiste, relancez SideClick."
        case .grantAccessButton: return "Autoriser l'accès"
        case .openPrivacyButton: return "Ouvrir Confidentialité"
        case .retryButton: return "Réessayer"
        case .restoreDefaultButton: return "Rétablir"
        case .panelPrompt: return "Autoriser"
        }
    }

    private static func italian(_ key: MenuBarHoverStringKey) -> String {
        switch key {
        case .cardTitle: return "Mostra barra dei menu al passaggio"
        case .toggleTitle: return "Mostra gli elementi al passaggio del puntatore"
        case .toggleSubtitle: return "Mantiene la barra dei menu ordinata e mostra le icone quando sposti il puntatore sopra. Disattiva per ripristinare macOS."
        case .statusActive: return "Attivo"
        case .statusDefault: return "Predefinito macOS"
        case .statusPermissionNeeded: return "Permesso richiesto"
        case .previewHoverHint: return "Visibile al passaggio"
        case .previewDefaultHint: return "Barra dei menu standard"
        case .permissionBannerTitle: return "Accesso necessario per aggiornare la barra dei menu"
        case .permissionScopedBody: return "Seleziona il file delle preferenze di macOS quando richiesto per consentire a SideClick di aggiornare questa opzione."
        case .permissionFullDiskBody: return "macOS blocca ancora la modifica. Consenti SideClick in Accesso completo al disco e fai clic su Riprova."
        case .commandFailedTitle: return "Impossibile aggiornare la barra dei menu"
        case .commandFailedBody: return "Riprova. Se il problema persiste, riavvia SideClick e riprova."
        case .grantAccessButton: return "Concedi accesso"
        case .openPrivacyButton: return "Apri Privacy"
        case .retryButton: return "Riprova"
        case .restoreDefaultButton: return "Ripristina"
        case .panelPrompt: return "Consenti"
        }
    }

    private static func russian(_ key: MenuBarHoverStringKey) -> String {
        switch key {
        case .cardTitle: return "Показ строки меню при наведении"
        case .toggleTitle: return "Показывать значки строки меню при наведении"
        case .toggleSubtitle: return "Оставляет строку меню чистой и показывает значки, когда курсор над ней. Выключите, чтобы вернуть поведение macOS."
        case .statusActive: return "Активно"
        case .statusDefault: return "По умолчанию"
        case .statusPermissionNeeded: return "Нужен доступ"
        case .previewHoverHint: return "Видно при наведении"
        case .previewDefaultHint: return "Стандартная строка меню"
        case .permissionBannerTitle: return "Нужен доступ для изменения настроек строки меню"
        case .permissionScopedBody: return "Выберите файл настроек macOS при запросе, чтобы SideClick мог обновить этот параметр."
        case .permissionFullDiskBody: return "macOS по-прежнему блокирует изменение. Разрешите SideClick полный доступ к диску и нажмите Повторить."
        case .commandFailedTitle: return "Не удалось обновить настройку строки меню"
        case .commandFailedBody: return "Попробуйте снова. Если проблема сохраняется, перезапустите SideClick."
        case .grantAccessButton: return "Предоставить доступ"
        case .openPrivacyButton: return "Открыть Конфиденциальность"
        case .retryButton: return "Повторить"
        case .restoreDefaultButton: return "Сбросить"
        case .panelPrompt: return "Разрешить"
        }
    }
}
