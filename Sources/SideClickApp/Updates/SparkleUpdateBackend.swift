import Foundation
import SideClickCore

#if canImport(Sparkle)
import Sparkle
#endif

@MainActor
enum InAppUpdates {
    /// An unconfigured or notification-only build must not offer installation.
    static var factory: UpdateCoordinator.Factory? {
        #if canImport(Sparkle)
        guard let info = Bundle.main.infoDictionary,
              UpdateChecker.supportsInAppUpdates(info: info) else { return nil }
        return { SparkleUpdateBackend() }
        #else
        return nil
        #endif
    }
}

#if canImport(Sparkle)
@MainActor
private final class SparkleUpdateBackend: NSObject, UpdateBackend, SPUUpdaterDelegate {
    private var updater: SPUUpdater?
    private var completion: (@MainActor (UpdateNotice?) -> Void)?

    func check(_ trigger: UpdateTrigger, completion: @escaping @MainActor (UpdateNotice?) -> Void) {
        do {
            let updater = try startedUpdater()
            guard !updater.sessionInProgress, updater.canCheckForUpdates else {
                completion(.failed(UpdateStrings.text(.unavailable)))
                return
            }
            self.completion = completion
            switch trigger {
            case .manual: updater.checkForUpdates()
            case .launch: updater.checkForUpdatesInBackground()
            }
        } catch {
            completion(.failed(UpdateStrings.text(.unavailable)))
        }
    }

    private func startedUpdater() throws -> SPUUpdater {
        if let updater { return updater }
        let driver = SPUStandardUserDriver(hostBundle: .main, delegate: nil)
        let updater = SPUUpdater(hostBundle: .main, applicationBundle: .main, userDriver: driver, delegate: self)
        // SideClick owns launch-only checks. A stale Sparkle preference must not start a timer.
        _ = updater.clearFeedURLFromUserDefaults()
        if updater.automaticallyChecksForUpdates { updater.automaticallyChecksForUpdates = false }
        guard !updater.automaticallyChecksForUpdates, !updater.allowsAutomaticUpdates else {
            throw CocoaError(.featureUnsupported)
        }
        try updater.start()
        self.updater = updater
        return updater
    }

    func updater(_ updater: SPUUpdater, mayPerform updateCheck: SPUUpdateCheck) throws {
        guard completion != nil else { throw CancellationError() }
    }

    func updater(_ updater: SPUUpdater, didFinishUpdateCycleFor updateCheck: SPUUpdateCheck, error: Error?) {
        // The standard driver owns success, cancellation and failure UI.
        let finish = completion
        completion = nil
        finish?(nil)
    }

    func detach() {
        // Don't interrupt an installer or force the host to exit during relaunch.
        completion = nil
    }
}
#endif
