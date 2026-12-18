import Foundation
import ServiceManagement
import SideClickCore

/// macOS 13+ SMAppService API'si ile "Oturum Açıldığında Başlat" yönetimi.
/// Açılışta kayıtlı `.app` yolunu doğrular ve uygulama başka bir konuma taşındıysa
/// (ör. `~/Downloads` -> `/Applications`) otomatik olarak yeniden kaydeder.
@MainActor
public final class LaunchAtLoginManager: ObservableObject {
    public static let lastRegisteredBundlePathKey = "SideClick.launchAtLogin.lastRegisteredBundlePath"

    @Published public private(set) var isEnabled: Bool = false
    @Published public private(set) var lastError: String?
    @Published public private(set) var lastRegisteredBundlePath: String?
    @Published public private(set) var didAutoReRegisterAfterMove: Bool = false

    private let userDefaults: UserDefaults
    private let bundlePathProvider: () -> String
    private let statusProvider: () -> SMAppService.Status
    private let registerAction: () throws -> Void
    private let unregisterAction: () throws -> Void

    public init(
        userDefaults: UserDefaults = .standard,
        bundlePathProvider: @escaping () -> String = { Bundle.main.bundlePath },
        statusProvider: @escaping () -> SMAppService.Status = { SMAppService.mainApp.status },
        registerAction: @escaping () throws -> Void = { try SMAppService.mainApp.register() },
        unregisterAction: @escaping () throws -> Void = { try SMAppService.mainApp.unregister() }
    ) {
        self.userDefaults = userDefaults
        self.bundlePathProvider = bundlePathProvider
        self.statusProvider = statusProvider
        self.registerAction = registerAction
        self.unregisterAction = unregisterAction
        verifyAtLaunch()
    }

    public static func normalizedBundlePath(_ path: String) -> String {
        URL(fileURLWithPath: path).standardizedFileURL.path
    }

    public static func shouldReRegisterForMovedBundle(
        isEnabled: Bool,
        currentBundlePath: String,
        lastRegisteredBundlePath: String?
    ) -> Bool {
        guard isEnabled,
              let lastRegisteredBundlePath,
              !lastRegisteredBundlePath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return false
        }
        return normalizedBundlePath(lastRegisteredBundlePath) != normalizedBundlePath(currentBundlePath)
    }

    public func refresh() {
        let status = statusProvider()
        isEnabled = (status == .enabled)
    }

    /// Verifies `SMAppService` status at launch and automatically re-registers
    /// if Launch at Login is enabled and the app bundle moved to a new path.
    public func verifyAtLaunch() {
        didAutoReRegisterAfterMove = false
        refresh()

        let currentPath = Self.normalizedBundlePath(bundlePathProvider())
        let storedPath = userDefaults.string(forKey: Self.lastRegisteredBundlePathKey)
        lastRegisteredBundlePath = storedPath

        guard isEnabled else {
            return
        }

        if storedPath == nil || storedPath?.isEmpty == true {
            userDefaults.set(currentPath, forKey: Self.lastRegisteredBundlePathKey)
            lastRegisteredBundlePath = currentPath
            return
        }

        guard Self.shouldReRegisterForMovedBundle(
            isEnabled: isEnabled,
            currentBundlePath: currentPath,
            lastRegisteredBundlePath: storedPath
        ) else {
            return
        }

        do {
            // Clear stale registration before registering the moved bundle location.
            try? unregisterAction()
            try registerAction()
            userDefaults.set(currentPath, forKey: Self.lastRegisteredBundlePathKey)
            lastRegisteredBundlePath = currentPath
            didAutoReRegisterAfterMove = true
            lastError = nil
        } catch {
            let prefix = PlatformStrings.text(.launchAtLoginMovedReRegisterFailedPrefix)
            lastError = "\(prefix) \(error.localizedDescription)"
        }
        refresh()
    }

    public func setEnabled(_ enabled: Bool) {
        lastError = nil
        didAutoReRegisterAfterMove = false
        let currentPath = Self.normalizedBundlePath(bundlePathProvider())

        do {
            if enabled {
                try registerAction()
                userDefaults.set(currentPath, forKey: Self.lastRegisteredBundlePathKey)
                lastRegisteredBundlePath = currentPath
            } else {
                try unregisterAction()
                userDefaults.removeObject(forKey: Self.lastRegisteredBundlePathKey)
                lastRegisteredBundlePath = nil
            }
            refresh()
        } catch {
            let prefix = PlatformStrings.text(.launchAtLoginUpdateFailedPrefix)
            lastError = "\(prefix) \(error.localizedDescription)"
            refresh()
        }
    }
}
