public enum UpdateStringKey: CaseIterable, Sendable {
    case inApp
    case confirmation
    case unavailable
}

public enum UpdateStrings {
    public static func text(_ key: UpdateStringKey, language: AppLanguage = .current) -> String {
        switch (key, language) {
        case (.inApp, .english): "Install updates in SideClick"
        case (.inApp, .turkish): "Güncellemeleri SideClick içinden yükle"
        case (.inApp, .spanish): "Instalar actualizaciones desde SideClick"
        case (.inApp, .simplifiedChinese): "在 SideClick 中安装更新"
        case (.inApp, .german): "Updates in SideClick installieren"
        case (.inApp, .french): "Installer les mises à jour depuis SideClick"
        case (.inApp, .italian): "Installa gli aggiornamenti da SideClick"
        case (.inApp, .russian): "Устанавливать обновления в SideClick"

        case (.confirmation, .english): "SideClick asks before installing each update on this Mac."
        case (.confirmation, .turkish): "SideClick bu Mac’te her güncellemeyi yüklemeden önce onayınızı ister."
        case (.confirmation, .spanish): "SideClick solicita permiso antes de instalar cada actualización en este Mac."
        case (.confirmation, .simplifiedChinese): "每次在这台 Mac 上安装更新前，SideClick 都会征求你的同意。"
        case (.confirmation, .german): "SideClick fragt vor jeder Installation eines Updates auf diesem Mac nach."
        case (.confirmation, .french): "SideClick demande votre accord avant chaque mise à jour sur ce Mac."
        case (.confirmation, .italian): "SideClick chiede conferma prima di installare ogni aggiornamento su questo Mac."
        case (.confirmation, .russian): "SideClick запрашивает подтверждение перед установкой каждого обновления на этом Mac."

        case (.unavailable, .english): "SideClick couldn’t start the update check. Try again later."
        case (.unavailable, .turkish): "SideClick güncelleme denetimini başlatamadı. Daha sonra tekrar deneyin."
        case (.unavailable, .spanish): "SideClick no pudo iniciar la búsqueda de actualizaciones. Inténtalo más tarde."
        case (.unavailable, .simplifiedChinese): "SideClick 无法开始检查更新。请稍后再试。"
        case (.unavailable, .german): "SideClick konnte die Suche nach Updates nicht starten. Versuche es später erneut."
        case (.unavailable, .french): "SideClick n’a pas pu lancer la recherche de mises à jour. Réessayez plus tard."
        case (.unavailable, .italian): "SideClick non ha potuto avviare la ricerca di aggiornamenti. Riprova più tardi."
        case (.unavailable, .russian): "SideClick не удалось начать проверку обновлений. Повторите попытку позже."
        }
    }
}
