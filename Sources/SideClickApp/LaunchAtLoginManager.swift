import Foundation
import ServiceManagement
import SideClickCore

/// macOS 13+ SMAppService API'si ile "Oturum Açıldığında Başlat" yönetimi.
@MainActor
public final class LaunchAtLoginManager: ObservableObject {
    @Published public private(set) var isEnabled: Bool = false
    @Published public private(set) var lastError: String?

    public init() {
        refresh()
    }

    public func refresh() {
        let status = SMAppService.mainApp.status
        isEnabled = (status == .enabled)
    }

    public func setEnabled(_ enabled: Bool) {
        lastError = nil
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            refresh()
        } catch {
            let prefix: String
            switch AppLanguage.current {
            case .turkish:
                prefix = "Oturum açma ayarı güncellenemedi (uygulamanın /Applications klasöründe olması gerekir):"
            case .english:
                prefix = "Could not update login item (app must be inside /Applications):"
            case .spanish:
                prefix = "No se pudo actualizar el inicio de sesión (la app debe estar en /Applications):"
            case .simplifiedChinese:
                prefix = "无法更新登录启动项（应用必须位于 /Applications 目录中）："
            case .german:
                prefix = "Autostart konnte nicht aktualisiert werden (App muss sich in /Applications befinden):"
            case .french:
                prefix = "Impossible de mettre à jour l'ouverture de session (l'app doit être dans /Applications) :"
            case .italian:
                prefix = "Impossibile aggiornare l'avvio automatico (l'app deve trovarsi in /Applications):"
            case .russian:
                prefix = "Не удалось обновить автозапуск (приложение должно находиться в /Applications):"
            }
            lastError = "\(prefix) \(error.localizedDescription)"
            refresh()
        }
    }
}
