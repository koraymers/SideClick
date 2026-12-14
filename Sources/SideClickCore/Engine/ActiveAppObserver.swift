import AppKit
import Foundation

/// Ön plandaki aktif macOS uygulamasını düşük maliyetle ve thread-safe olarak izler.
public final class ActiveAppObserver: @unchecked Sendable {
    private let lock = NSLock()
    private var currentApp: FrontmostAppInfo
    private var observer: NSObjectProtocol?

    public var onFrontmostAppChanged: (@Sendable (FrontmostAppInfo) -> Void)?

    public init() {
        let initial = ActiveAppObserver.readFrontmostApp()
        self.currentApp = initial
        startObserving()
    }

    deinit {
        if let observer {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
    }

    public var frontmostApp: FrontmostAppInfo {
        lock.lock()
        let snapshot = currentApp
        lock.unlock()
        return snapshot
    }

    private func startObserving() {
        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let self else { return }
            let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            let info = ActiveAppObserver.makeInfo(from: app) ?? ActiveAppObserver.readFrontmostApp()
            self.updateCurrent(info)
        }
    }

    private func updateCurrent(_ info: FrontmostAppInfo) {
        lock.lock()
        let changed = (currentApp != info)
        currentApp = info
        lock.unlock()

        if changed, let callback = onFrontmostAppChanged {
            DispatchQueue.main.async {
                callback(info)
            }
        }
    }

    private static func readFrontmostApp() -> FrontmostAppInfo {
        if let app = NSWorkspace.shared.frontmostApplication,
           let info = makeInfo(from: app) {
            return info
        }
        return FrontmostAppInfo(bundleIdentifier: nil, appName: L10n.text(.statusUnknownApp), bundlePath: nil)
    }

    private static func makeInfo(from app: NSRunningApplication?) -> FrontmostAppInfo? {
        guard let app else { return nil }
        return FrontmostAppInfo(
            bundleIdentifier: app.bundleIdentifier,
            appName: app.localizedName ?? app.bundleIdentifier ?? L10n.text(.statusUnknownApp),
            bundlePath: app.bundleURL?.path
        )
    }
}
