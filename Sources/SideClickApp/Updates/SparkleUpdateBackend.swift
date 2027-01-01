import AppKit
import SideClickCore

#if SIDECLICK_SPARKLE
import Sparkle
#endif

@MainActor
enum InAppUpdates {
    /// An unconfigured or notification-only build must not offer installation.
    static var factory: UpdateCoordinator.Factory? {
        #if SIDECLICK_SPARKLE
        guard let info = Bundle.main.infoDictionary,
              UpdateChecker.supportsInAppUpdates(info: info) else { return nil }
        return { SparkleUpdateBackend() }
        #else
        return nil
        #endif
    }
}

#if SIDECLICK_SPARKLE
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
        if updater.sendsSystemProfile { updater.sendsSystemProfile = false }
        try validateSettings(updater)
        try updater.start()
        self.updater = updater
        return updater
    }

    private func validateSettings(_ updater: SPUUpdater) throws {
        guard updater.feedURL?.absoluteString == UpdateChecker.approvedFeedURL,
              !updater.automaticallyChecksForUpdates, !updater.allowsAutomaticUpdates,
              !updater.automaticallyDownloadsUpdates, !updater.sendsSystemProfile else {
            throw CocoaError(.featureUnsupported)
        }
    }

    func updater(_ updater: SPUUpdater, mayPerform updateCheck: SPUUpdateCheck) throws {
        guard completion != nil else { throw CancellationError() }
        // Sparkle can read overrides from user defaults after startup.
        try validateSettings(updater)
    }

    func updater(_ updater: SPUUpdater, willInstallUpdate item: SUAppcastItem) {
        // An open sheet would block the quit that the accepted installation needs.
        NSApp.endAttachedSheets()
    }

    func updater(_ updater: SPUUpdater, didFinishUpdateCycleFor updateCheck: SPUUpdateCheck, error: Error?) {
        // The driver owns cancellation and failure UI. A completed check may still
        // leave an install scheduled for quit, so never initiate a relaunch here.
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
