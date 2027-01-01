// Minimal host app for Scripts/test_sparkle_update.sh. Not part of Package.swift and never shipped.
import AppKit
import Sparkle

// Without its bundle the program is only a library-injection target, so there is nothing to run.
let info = Bundle.main.infoDictionary ?? [:]
if !(info["SmokeLog"] is String) { exit(0) }

@MainActor
func log(_ message: String) {
    guard let handle = FileHandle(forWritingAtPath: info["SmokeLog"] as! String) else { return }
    handle.seekToEndOfFile()
    handle.write(Data("v\(info["CFBundleVersion"]!): \(message)\n".utf8))
    try? handle.close()
}

/// Accepts every prompt so the real download, validation, install and relaunch path runs unattended.
@MainActor
final class AutoAcceptDriver: NSObject, SPUUserDriver, SPUUpdaterDelegate {
    func show(_ request: SPUUpdatePermissionRequest, reply: @escaping (SUUpdatePermissionResponse) -> Void) {
        log("UNEXPECTED permission prompt")
        reply(SUUpdatePermissionResponse(automaticUpdateChecks: false, sendSystemProfile: false))
    }
    func showUserInitiatedUpdateCheck(cancellation: @escaping () -> Void) {}
    func showUpdateFound(with item: SUAppcastItem, state: SPUUserUpdateState, reply: @escaping (SPUUserUpdateChoice) -> Void) {
        log("found \(item.versionString)")
        reply(.install)
    }
    func showUpdateReleaseNotes(with downloadData: SPUDownloadData) {}
    func showUpdateReleaseNotesFailedToDownloadWithError(_ error: any Error) {}
    func showUpdateNotFoundWithError(_ error: any Error, acknowledgement: @escaping () -> Void) { acknowledgement() }
    func showUpdaterError(_ error: any Error, acknowledgement: @escaping () -> Void) {
        var current: NSError? = error as NSError
        while let error = current {
            log("error \(error.code)")
            current = error.userInfo[NSUnderlyingErrorKey] as? NSError
        }
        acknowledgement()
    }
    func showDownloadInitiated(cancellation: @escaping () -> Void) {}
    func showDownloadDidReceiveExpectedContentLength(_ expectedContentLength: UInt64) {}
    func showDownloadDidReceiveData(ofLength length: UInt64) {}
    func showDownloadDidStartExtractingUpdate() { log("extracting") }
    func showExtractionReceivedProgress(_ progress: Double) {}
    func showReady(toInstallAndRelaunch reply: @escaping (SPUUserUpdateChoice) -> Void) { reply(.install) }
    func showInstallingUpdate(withApplicationTerminated applicationTerminated: Bool, retryTerminatingApplication: @escaping () -> Void) {}
    func showUpdateInstalledAndRelaunched(_ relaunched: Bool, acknowledgement: @escaping () -> Void) { acknowledgement() }
    func dismissUpdateInstallation() {}
    func showUpdateInFocus() {}
    func updater(_ updater: SPUUpdater, didFinishUpdateCycleFor updateCheck: SPUUpdateCheck, error: (any Error)?) {
        log("finished")
    }
}

@MainActor
final class Delegate: NSObject, NSApplicationDelegate {
    private let driver = AutoAcceptDriver()
    private var updater: SPUUpdater?

    func applicationDidFinishLaunching(_ notification: Notification) {
        log("launched")
        // Loads the packaged nib and strings; the window itself is never shown.
        let strings = Bundle.main.url(forResource: "Sparkle", withExtension: "strings") != nil
        let nib = Bundle.main.url(forResource: "SUUpdateAlert", withExtension: "nib") != nil
        log("resources \(strings && nib)")
        if CommandLine.arguments.contains("--update") {
            let updater = SPUUpdater(hostBundle: .main, applicationBundle: .main, userDriver: driver, delegate: driver)
            self.updater = updater
            do {
                try updater.start()
                updater.checkForUpdates()
            } catch {
                log("start failed: \(error.localizedDescription)")
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 60) { exit(0) }
    }
}

let delegate = Delegate()
NSApplication.shared.delegate = delegate
NSApp.setActivationPolicy(.accessory)
NSApp.run()
