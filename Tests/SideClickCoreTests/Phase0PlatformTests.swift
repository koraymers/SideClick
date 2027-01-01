import AppKit
import Foundation
import SideClickCore
import Testing

/// Counting URLProtocol stub that records whether any network request was attempted.
private final class CountingURLProtocol: URLProtocol, @unchecked Sendable {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var countStorage: Int = 0

    static var requestCount: Int {
        lock.lock()
        let val = countStorage
        lock.unlock()
        return val
    }

    static func reset() {
        lock.lock()
        countStorage = 0
        lock.unlock()
    }

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        Self.lock.lock()
        Self.countStorage += 1
        Self.lock.unlock()

        let error = NSError(domain: NSURLErrorDomain, code: NSURLErrorNotConnectedToInternet)
        client?.urlProtocol(self, didFailWithError: error)
    }

    override func stopLoading() {}
}

private final class AtomicBox<T: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: T

    init(_ value: T) {
        self.storage = value
    }

    var value: T {
        get {
            lock.lock()
            let v = storage
            lock.unlock()
            return v
        }
        set {
            lock.lock()
            storage = newValue
            lock.unlock()
        }
    }
}

@Suite("Phase 0 Platform Tests (Permissions, Fn Conflict, Homebrew & Localization)")
struct Phase0PlatformTests {
    // MARK: - 1. 8-Language Localization & Banned Jargon Guard

    @Test("PlatformStrings covers all 8 languages with native macOS terminology and zero technical jargon")
    func platformStringsCompletenessAndNoJargon() {
        #expect(AppLanguage.allCases.count == 8)

        for key in PlatformStringKey.allCases {
            for lang in AppLanguage.allCases {
                let value = PlatformStrings.text(key, language: lang)
                let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                #expect(!trimmed.isEmpty, "Missing PlatformStringKey.\(key.rawValue) for \(lang.rawValue)")

                let lower = trimmed.lowercased()
                for banned in PlatformStrings.bannedTechnicalJargon {
                    #expect(
                        !lower.contains(banned.lowercased()),
                        "Banned jargon '\(banned)' found in PlatformStringKey.\(key.rawValue) (\(lang.rawValue)): \(trimmed)"
                    )
                }
            }
        }

        // Native macOS Accessibility Settings terminology per locale
        #expect(PlatformStrings.text(.permissionAccessibilityTitle, language: .english) == "Accessibility")
        #expect(PlatformStrings.text(.permissionAccessibilityTitle, language: .turkish) == "Erişilebilirlik")
        #expect(PlatformStrings.text(.permissionAccessibilityTitle, language: .spanish) == "Accesibilidad")
        #expect(PlatformStrings.text(.permissionAccessibilityTitle, language: .simplifiedChinese) == "辅助功能")
        #expect(PlatformStrings.text(.permissionAccessibilityTitle, language: .german) == "Bedienungshilfen")
        #expect(PlatformStrings.text(.permissionAccessibilityTitle, language: .french) == "Accessibilité")
        #expect(PlatformStrings.text(.permissionAccessibilityTitle, language: .italian) == "Accessibilità")
        #expect(PlatformStrings.text(.permissionAccessibilityTitle, language: .russian) == "Универсальный доступ")

        // Homebrew notice copy
        #expect(PlatformStrings.text(.updateViaHomebrewTitle, language: .english) == "Update via Homebrew")
    }

    // MARK: - 2. FnKeyConflictStatus

    @Test("FnKeyConflictStatus resolves AppleFnUsageType values accurately")
    func fnKeyConflictResolution() {
        #expect(FnKeyConflictStatus.resolveFnConflict(appleFnUsageType: 0) == .configured)
        #expect(!FnKeyConflictStatus.resolveFnConflict(appleFnUsageType: 0).isConflict)

        #expect(FnKeyConflictStatus.resolveFnConflict(appleFnUsageType: 1) == .conflictDetected(usageType: 1))
        #expect(FnKeyConflictStatus.resolveFnConflict(appleFnUsageType: 1).isConflict)

        #expect(FnKeyConflictStatus.resolveFnConflict(appleFnUsageType: 2) == .conflictDetected(usageType: 2))
        #expect(FnKeyConflictStatus.resolveFnConflict(appleFnUsageType: 3) == .conflictDetected(usageType: 3))

        #expect(PermissionCoordinator.resolveFnConflict(appleFnUsageType: 0) == .configured)
        #expect(PermissionCoordinator.resolveFnConflict(appleFnUsageType: 2) == .conflictDetected(usageType: 2))

        for lang in AppLanguage.allCases {
            #expect(!FnKeyConflictStatus.configured.localizedTitle(language: lang).isEmpty)
            #expect(!FnKeyConflictStatus.configured.localizedMessage(language: lang).isEmpty)
            #expect(!FnKeyConflictStatus.conflictDetected(usageType: 2).localizedTitle(language: lang).isEmpty)
            #expect(!FnKeyConflictStatus.conflictDetected(usageType: 2).localizedMessage(language: lang).isEmpty)
        }
    }

    @Test("FnKeyConflictStatus reads live preference from UserDefaults suite")
    func fnKeyConflictReadsUserDefaultsSuite() {
        let suiteName = "com.sideclick.tests.hitoolbox.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        // Default missing key returns 0 -> configured
        #expect(FnKeyConflictStatus.currentFnConflictStatus(defaults: defaults) == .configured)

        // Emoji & Symbols (2) -> conflict detected
        defaults.set(2, forKey: FnKeyConflictStatus.appleFnUsageTypeKey)
        #expect(FnKeyConflictStatus.currentFnConflictStatus(defaults: defaults) == .conflictDetected(usageType: 2))

        // Do Nothing (0) -> configured
        defaults.set(0, forKey: FnKeyConflictStatus.appleFnUsageTypeKey)
        #expect(FnKeyConflictStatus.currentFnConflictStatus(defaults: defaults) == .configured)
    }

    @Test("openKeyboardSettings tries modern extension URL first and falls back to legacy URL")
    func openKeyboardSettingsFallback() {
        var attemptedPrimary: [URL] = []
        let primarySucceeded = FnKeyConflictStatus.openKeyboardSettings { url in
            attemptedPrimary.append(url)
            return true
        }
        #expect(primarySucceeded == true)
        #expect(attemptedPrimary == [FnKeyConflictStatus.keyboardSettingsPrimaryURL])

        var attemptedFallback: [URL] = []
        let fallbackSucceeded = PermissionCoordinator.openKeyboardSettings { url in
            attemptedFallback.append(url)
            return url == FnKeyConflictStatus.keyboardSettingsFallbackURL
        }
        #expect(fallbackSucceeded == true)
        #expect(attemptedFallback == [
            FnKeyConflictStatus.keyboardSettingsPrimaryURL,
            FnKeyConflictStatus.keyboardSettingsFallbackURL
        ])
    }

    // MARK: - 3. PermissionCoordinator Pure Helpers & Just-in-Time Lifecycle

    @Test("PermissionCoordinator pure helpers enforce Accessibility-only launch and <= 1s polling bounds")
    func permissionCoordinatorPureHelpers() {
        #expect(PermissionCoordinator.firstLaunchAllowedPermissions == [.accessibility])
        #expect(JustInTimePermissionKind.accessibility.isRequiredAtFirstLaunch == true)
        #expect(JustInTimePermissionKind.downloads.isRequiredAtFirstLaunch == false)
        #expect(JustInTimePermissionKind.automation.isRequiredAtFirstLaunch == false)

        #expect(PermissionCoordinator.resolvePermissionState(isGranted: false, hasRequested: false) == .notRequested)
        #expect(PermissionCoordinator.resolvePermissionState(isGranted: false, hasRequested: true) == .denied)
        #expect(PermissionCoordinator.resolvePermissionState(isGranted: true, hasRequested: false) == .granted)
        #expect(PermissionCoordinator.resolvePermissionState(isGranted: true, hasRequested: true) == .granted)

        #expect(PermissionCoordinator.shouldPoll(isPermissionsViewOpen: false) == false)
        #expect(PermissionCoordinator.shouldPoll(isPermissionsViewOpen: true) == true)

        #expect(PermissionCoordinator.defaultPollingIntervalNanoseconds <= 1_000_000_000)
        #expect(PermissionCoordinator.clampedPollingIntervalNanoseconds(5_000_000_000) == 1_000_000_000)
        #expect(PermissionCoordinator.clampedPollingIntervalNanoseconds(1_000) == PermissionCoordinator.minimumPollingIntervalNanoseconds)
        #expect(PermissionCoordinator.clampedPollingIntervalNanoseconds(500_000_000) == 500_000_000)

        for kind in JustInTimePermissionKind.allCases {
            for lang in AppLanguage.allCases {
                #expect(!kind.localizedTitle(language: lang).isEmpty)
                #expect(!kind.localizedDescription(language: lang).isEmpty)
            }
        }
        for state in JustInTimePermissionState.allCases {
            for lang in AppLanguage.allCases {
                #expect(!state.localizedBadge(language: lang).isEmpty)
            }
        }
    }

    @Test("PermissionCoordinator never triggers Downloads or Automation at launch and polls only when view is open")
    @MainActor
    func permissionCoordinatorJustInTimeAndPollingLifecycle() async {
        let downloadsProbeCount = AtomicBox(0)
        let accessibilityGranted = AtomicBox(false)
        let fnUsage = AtomicBox(2)
        var openedURLs: [URL] = []
        let center = NotificationCenter()

        let coordinator = PermissionCoordinator(
            accessibilityProvider: {
                PermissionStatus(
                    accessibilityGranted: accessibilityGranted.value,
                    inputMonitoringGranted: false
                )
            },
            accessibilityPrompter: { false },
            downloadsProbe: {
                downloadsProbeCount.value += 1
                return .granted
            },
            fnUsageTypeProvider: { fnUsage.value },
            urlOpener: { url in
                openedURLs.append(url)
                return true
            },
            notificationCenter: center,
            pollingIntervalNanoseconds: 50_000_000
        )

        // First launch: only Accessibility checked; Downloads & Automation untouched; polling OFF
        #expect(coordinator.accessibilityState == .notRequested)
        #expect(coordinator.downloadsState == .notRequested)
        #expect(coordinator.automationState == .notRequested)
        #expect(coordinator.fnConflictStatus == .conflictDetected(usageType: 2))
        #expect(downloadsProbeCount.value == 0)
        #expect(openedURLs.isEmpty)
        #expect(!coordinator.isPollingActive)

        // Refreshing status still never triggers Downloads or Automation
        coordinator.refreshStatus()
        #expect(downloadsProbeCount.value == 0)
        #expect(coordinator.downloadsState == .notRequested)
        #expect(coordinator.automationState == .notRequested)

        // Opening permissions view starts bounded polling; closing stops it immediately
        coordinator.isPermissionsViewOpen = true
        #expect(coordinator.isPollingActive)
        coordinator.isPermissionsViewOpen = false
        #expect(!coordinator.isPollingActive)

        // Application becoming active refreshes Accessibility & Fn status without probing Downloads
        accessibilityGranted.value = true
        fnUsage.value = 0
        center.post(name: NSApplication.didBecomeActiveNotification, object: nil)
        try? await Task.sleep(nanoseconds: 40_000_000)
        #expect(coordinator.accessibilityState == .granted)
        #expect(coordinator.fnConflictStatus == .configured)
        #expect(downloadsProbeCount.value == 0)

        // Just-in-Time Downloads request invokes probe only when explicitly requested
        let downloadsResult = coordinator.requestDownloadsPermission()
        #expect(downloadsResult == .granted)
        #expect(coordinator.downloadsState == .granted)
        #expect(downloadsProbeCount.value == 1)

        // Just-in-Time Automation opens Privacy_Automation settings
        let openedAutomation = coordinator.openAutomationSettings()
        #expect(openedAutomation == true)
        #expect(openedURLs.last == PermissionCoordinator.automationSettingsURL)
        coordinator.recordAutomationResult(granted: false)
        #expect(coordinator.automationState == .denied)
        coordinator.recordAutomationResult(granted: true)
        #expect(coordinator.automationState == .granted)
    }

    @Test("PermissionCoordinator.probeDownloadsAccess classifies readable and missing directories")
    func probeDownloadsAccessBehavior() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("SideClickDownloadsProbe-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        #expect(PermissionCoordinator.probeDownloadsAccess(directoryURL: tempDir) == .granted)

        let missingDir = tempDir.appendingPathComponent("does-not-exist", isDirectory: true)
        #expect(PermissionCoordinator.probeDownloadsAccess(directoryURL: missingDir) == .denied)
    }

    // MARK: - 4. UpdateChecker Homebrew Detection & Zero-Network Guarantee

    @Test("UpdateChecker.isInstalledViaHomebrew detects Apple Silicon, Intel, symlink provenance, and Applications + Caskroom")
    func updateCheckerHomebrewDetection() throws {
        // Direct Caskroom paths
        #expect(UpdateChecker.isInstalledViaHomebrew(bundlePath: "/opt/homebrew/Caskroom/sideclick/1.1.3/SideClick.app"))
        #expect(UpdateChecker.isInstalledViaHomebrew(bundlePath: "/usr/local/Caskroom/sideclick/1.1.3/SideClick.app"))
        #expect(UpdateChecker.distributionChannel(bundlePath: "/opt/homebrew/Caskroom/sideclick/1.1.3/SideClick.app") == .homebrew)

        // Non-Homebrew paths with non-existent caskroom roots
        let tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("SideClickHomebrewTest-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempRoot, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let absentCaskroom = tempRoot.appendingPathComponent("absent-caskroom/sideclick").path
        #expect(!UpdateChecker.isInstalledViaHomebrew(bundlePath: "/Applications/SideClick.app", caskroomRoots: [absentCaskroom]))
        #expect(UpdateChecker.distributionChannel(bundlePath: "/Applications/SideClick.app", caskroomRoots: [absentCaskroom]) == .direct)
        #expect(!UpdateChecker.isInstalledViaHomebrew(bundlePath: "/Users/alice/Downloads/SideClick.app", caskroomRoots: [absentCaskroom]))
        #expect(!UpdateChecker.isInstalledViaHomebrew(bundlePath: "", caskroomRoots: [absentCaskroom]))

        // Symlink provenance pointing into a Caskroom directory
        let mockCaskroom = tempRoot.appendingPathComponent("opt/homebrew/Caskroom/sideclick", isDirectory: true)
        let caskApp = mockCaskroom.appendingPathComponent("1.1.3/SideClick.app", isDirectory: true)
        try FileManager.default.createDirectory(at: caskApp, withIntermediateDirectories: true)

        let symlinkApp = tempRoot.appendingPathComponent("SideClick-Link.app")
        try FileManager.default.createSymbolicLink(at: symlinkApp, withDestinationURL: caskApp)
        #expect(UpdateChecker.isInstalledViaHomebrew(bundlePath: symlinkApp.path, caskroomRoots: [mockCaskroom.path]))
        #expect(UpdateChecker.distributionChannel(bundlePath: symlinkApp.path, caskroomRoots: [mockCaskroom.path]) == .homebrew)

        // Moved-to-/Applications layout with Caskroom directory present
        #expect(UpdateChecker.isInstalledViaHomebrew(bundlePath: "/Applications/SideClick.app", caskroomRoots: [mockCaskroom.path]))
        // Downloads copy is still treated as direct even if Caskroom exists elsewhere
        #expect(!UpdateChecker.isInstalledViaHomebrew(bundlePath: "/Users/alice/Downloads/SideClick.app", caskroomRoots: [mockCaskroom.path]))
    }

    @Test("UpdateChecker makes zero network calls when auto-check is off or when installed via Homebrew")
    func updateCheckerZeroNetworkCallsAndHomebrewNotice() async {
        CountingURLProtocol.reset()
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [CountingURLProtocol.self]
        let session = URLSession(configuration: config)

        let absentRoots = ["/nonexistent/sideclick-test-caskroom-\(UUID().uuidString)"]

        // 1. Auto-check OFF + background launch check -> zero network calls
        let skippedOutcome = await UpdateChecker.checkForUpdates(
            currentVersion: "1.1.3",
            userInitiated: false,
            autoCheckEnabled: false,
            bundlePath: "/Applications/SideClick.app",
            caskroomRoots: absentRoots,
            session: session,
            language: .english
        )
        #expect(skippedOutcome == .skippedAutoCheckDisabled)
        #expect(CountingURLProtocol.requestCount == 0)

        // 2. Installed via Homebrew -> zero network calls + clear "Update via Homebrew" notice
        for manual in [false, true] {
            let homebrewOutcome = await UpdateChecker.checkForUpdates(
                currentVersion: "1.1.3",
                userInitiated: manual,
                autoCheckEnabled: true,
                bundlePath: "/opt/homebrew/Caskroom/sideclick/1.1.3/SideClick.app",
                session: session,
                language: .english
            )
            #expect(
                homebrewOutcome == .homebrewManaged(
                    title: "Update via Homebrew",
                    message: PlatformStrings.text(.updateViaHomebrewMessage, language: .english),
                    command: "brew upgrade --cask sideclick"
                )
            )
            #expect(CountingURLProtocol.requestCount == 0)
        }

        // 3. Direct install + user-initiated check -> allowed to perform network call
        let directPolicy = UpdateChecker.evaluateCheckPolicy(
            userInitiated: true,
            autoCheckEnabled: false,
            channel: .direct,
            language: .english
        )
        #expect(directPolicy == .performNetworkCheck)
        #expect(UpdateDistributionChannel.direct.localizedLabel(language: .english) == "Direct Download")
        #expect(UpdateDistributionChannel.homebrew.localizedLabel(language: .english) == "Homebrew")
    }
}
