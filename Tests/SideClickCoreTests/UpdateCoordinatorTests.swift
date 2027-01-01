import CryptoKit
import Foundation
@testable import SideClickCore
import Testing

@MainActor
private final class RecordingBackend: UpdateBackend {
    var checks: [UpdateTrigger] = []
    var replies: [@MainActor (UpdateNotice?) -> Void] = []
    var detachCount = 0

    func check(_ trigger: UpdateTrigger, completion: @escaping @MainActor (UpdateNotice?) -> Void) {
        checks.append(trigger)
        replies.append(completion)
    }

    func detach() {
        detachCount += 1
        // Keep old replies so tests can simulate callbacks that race with teardown.
    }
}

@MainActor
private final class Recorder {
    let github = RecordingBackend()
    let sparkle = RecordingBackend()
    var created: [UpdateMode] = []
    var notices: [UpdateNotice] = []

    func coordinator(_ defaults: UserDefaults, channel: UpdateDistributionChannel = .direct,
                     available: Bool = true) -> UpdateCoordinator {
        let inApp: UpdateCoordinator.Factory = {
            self.created.append(.inApp)
            return self.sparkle
        }
        let coordinator = UpdateCoordinator(channel: channel, defaults: defaults, makeNotification: {
            self.created.append(.notifyOnly)
            return self.github
        }, makeInApp: available ? inApp : nil)
        coordinator.onNotice = { self.notices.append($0) }
        return coordinator
    }
}

@MainActor
struct UpdateCoordinatorTests {
    private let domain = "SideClick.tests.updates." + UUID().uuidString

    private func withDefaults(_ body: (UserDefaults, Recorder) throws -> Void) throws {
        let defaults = try #require(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }
        try body(defaults, Recorder())
    }

    @Test func homebrewOverridesPreviousConsentWithoutConstructingBackends() throws {
        try withDefaults { defaults, log in
            let direct = log.coordinator(defaults)
            direct.start(checkOnLaunch: false)
            direct.setInAppEnabled(true)
            let brew = log.coordinator(defaults, channel: .homebrew)
            brew.start(checkOnLaunch: true)
            brew.launchDue()
            #expect(log.notices.isEmpty)
            brew.checkManually()
            #expect(brew.mode == .homebrew)
            #expect(!brew.supportsInApp)
            #expect(log.created.isEmpty)
            #expect(log.notices == [.homebrew])
        }
    }

    @Test func previewCannotCheckOrPersistConsent() throws {
        try withDefaults { defaults, log in
            let preview = log.coordinator(defaults)
            preview.setInAppEnabled(true)
            preview.checkManually()
            #expect(log.created.isEmpty)
            #expect(log.coordinator(defaults).mode == .notifyOnly)
        }
    }

    @Test func missingDependencyHidesOptionAndRetainsLocalChoice() throws {
        try withDefaults { defaults, log in
            let first = log.coordinator(defaults)
            first.start(checkOnLaunch: false)
            first.setInAppEnabled(true)
            let limited = log.coordinator(defaults, available: false)
            limited.start(checkOnLaunch: false)
            #expect(!limited.supportsInApp)
            limited.setInAppEnabled(true)
            limited.checkManually()
            #expect(log.created == [.notifyOnly])
            #expect(log.coordinator(defaults).mode == .inApp)
        }
    }

    @Test func legacyPreferencesRemainIndependentOfLocalConsent() throws {
        try withDefaults { defaults, log in
            let store = ConfigStore(fileURL: FileManager.default.temporaryDirectory.appendingPathComponent(domain))
            defer { try? FileManager.default.removeItem(at: store.fileURL) }
            for launch in [true, false] {
                try store.save(AppConfig(checkForUpdatesOnLaunch: launch))
                let original = try Data(contentsOf: store.fileURL)
                let config = store.load()
                #expect(config.schemaVersion == 17)
                #expect(config.checkForUpdatesOnLaunch == launch)
                let coordinator = log.coordinator(defaults)
                #expect(coordinator.mode == .notifyOnly)
                coordinator.start(checkOnLaunch: launch)
                coordinator.setInAppEnabled(true)
                #expect(log.coordinator(defaults).mode == .inApp)
                #expect(try Data(contentsOf: store.fileURL) == original)
                coordinator.resetConsent()
                coordinator.prepareForTermination {}
                #expect(log.coordinator(defaults).mode == .notifyOnly)
            }
            let incoming = Data(#"{"schemaVersion":17,"SideClick.inAppUpdatesEnabled":true}"#.utf8)
            #expect(try store.importConfig(from: incoming).checkForUpdatesOnLaunch)
            #expect(log.coordinator(defaults).mode == .notifyOnly)
        }
    }

    @Test(arguments: [true, false])
    func disabledLaunchAllowsManualChecks(inApp: Bool) throws {
        try withDefaults { defaults, log in
            let coordinator = log.coordinator(defaults)
            coordinator.start(checkOnLaunch: false)
            coordinator.setInAppEnabled(inApp)
            coordinator.launchDue()
            #expect(log.created.isEmpty)
            coordinator.checkManually()
            #expect(log.created == [inApp ? .inApp : .notifyOnly])
            #expect((inApp ? log.sparkle : log.github).checks == [.manual])
        }
    }

    @Test func manualCheckConsumesPendingLaunchEvenIfCompletedEarly() throws {
        try withDefaults { defaults, log in
            let coordinator = log.coordinator(defaults)
            coordinator.start(checkOnLaunch: true)
            coordinator.checkManually()
            log.github.replies[0](.current)
            coordinator.start(checkOnLaunch: true)
            coordinator.launchDue()
            #expect(log.github.checks == [.manual])
            #expect(log.notices == [.current])
        }
    }

    @Test func launchCanBeRevokedDuringDelay() throws {
        try withDefaults { defaults, log in
            let coordinator = log.coordinator(defaults)
            coordinator.start(checkOnLaunch: true)
            coordinator.cancelPendingLaunch()
            coordinator.launchDue()
            #expect(log.created.isEmpty)
        }
    }

    @Test func realLaunchTimerCanOnlyFireOnce() async throws {
        let defaults = try #require(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }
        let log = Recorder()
        let coordinator = log.coordinator(defaults)
        coordinator.start(checkOnLaunch: true, after: .zero)
        coordinator.start(checkOnLaunch: true, after: .zero)
        let deadline = ContinuousClock.now + .seconds(2)
        while log.github.checks.isEmpty && ContinuousClock.now < deadline { await Task.yield() }
        #expect(log.github.checks == [.launch])
    }

    @Test func launchOnlyPresentsAvailableReleases() throws {
        try withDefaults { defaults, log in
            let release = GitHubReleaseInfo(tagName: "v3", version: "3", releaseURL: UpdateChecker.fallbackReleasesPageURL)
            for notice in [UpdateNotice.current, .failed("offline"), .available(release)] {
                let coordinator = log.coordinator(defaults)
                coordinator.start(checkOnLaunch: true)
                coordinator.launchDue()
                log.github.replies.last?(notice)
                #expect(!coordinator.isChecking)
            }
            #expect(log.notices == [.available(release)])
        }
    }

    @Test func exclusiveSessionsAndStaleCallbacks() throws {
        try withDefaults { defaults, log in
            let coordinator = log.coordinator(defaults)
            coordinator.start(checkOnLaunch: true)
            coordinator.setInAppEnabled(true)
            coordinator.launchDue()
            coordinator.checkManually()
            coordinator.setInAppEnabled(false)
            #expect(log.sparkle.checks == [.launch])
            #expect(coordinator.mode == .inApp)
            log.sparkle.replies[0](nil)
            coordinator.setInAppEnabled(false)
            #expect(log.sparkle.detachCount == 1)
            coordinator.checkManually()
            log.sparkle.replies[0](.failed("late"))
            #expect(coordinator.isChecking)
            #expect(log.notices.isEmpty)
            log.github.replies[0](.failed("network"))
            #expect(log.notices == [.failed("network")])
            #expect(log.created == [.inApp, .notifyOnly])
        }
    }

    @Test func failureAndCancellationNeverFallBackToGitHub() throws {
        try withDefaults { defaults, log in
            let coordinator = log.coordinator(defaults)
            coordinator.start(checkOnLaunch: false)
            coordinator.setInAppEnabled(true)
            coordinator.checkManually()
            log.sparkle.replies[0](.failed("startup"))
            coordinator.checkManually()
            log.sparkle.replies[1](nil)
            #expect(!coordinator.isChecking)
            #expect(log.sparkle.checks == [.manual, .manual])
            #expect(log.created == [.inApp])
            #expect(log.notices == [.failed("startup")])
        }
    }

    @Test func resetDuringSessionWaitsForCompletion() throws {
        try withDefaults { defaults, log in
            let coordinator = log.coordinator(defaults)
            coordinator.start(checkOnLaunch: false)
            coordinator.setInAppEnabled(true)
            coordinator.checkManually()
            coordinator.resetConsent()
            #expect(log.sparkle.detachCount == 0)
            log.sparkle.replies[0](nil)
            #expect(log.sparkle.detachCount == 1)
            #expect(coordinator.mode == .notifyOnly)
        }
    }

    @Test(arguments: [true, false])
    func terminationCancelsLaunchAndIgnoresLateReplies(inApp: Bool) throws {
        try withDefaults { defaults, log in
            let backend = inApp ? log.sparkle : log.github
            for busy in [false, true] {
                var flushCount = 0
                let coordinator = log.coordinator(defaults)
                coordinator.start(checkOnLaunch: true)
                coordinator.setInAppEnabled(inApp)
                if busy { coordinator.checkManually() }
                coordinator.prepareForTermination {
                    flushCount += 1
                    coordinator.prepareForTermination { flushCount += 1 }
                }
                coordinator.prepareForTermination { flushCount += 1 }
                coordinator.launchDue()
                coordinator.checkManually()
                backend.replies.last?(.failed("late"))
                #expect(flushCount == 1)
                #expect(!coordinator.isChecking)
            }
            #expect(log.created == [inApp ? .inApp : .notifyOnly])
            #expect(backend.detachCount == 1)
            #expect(backend.checks == [.manual])
            #expect(log.notices.isEmpty)
        }
    }
}

private final class ReleaseFixtureProtocol: URLProtocol, @unchecked Sendable {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        guard request.url == UpdateChecker.latestReleaseAPIURL,
              let response = HTTPURLResponse(url: UpdateChecker.latestReleaseAPIURL, statusCode: 200,
                                             httpVersion: nil, headerFields: nil) else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        let data = Data(#"{"tag_name":"v3.0.1","html_url":"https://untrusted.invalid/download"}"#.utf8)
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

extension UpdateCoordinatorTests {
    @Test func notificationBackendUsesValidatedReleaseURL() async {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [ReleaseFixtureProtocol.self]
        let session = URLSession(configuration: config)
        defer { session.invalidateAndCancel() }
        let backend = GitHubUpdateBackend(version: "2.3.0", session: session)
        let notice = await withCheckedContinuation { continuation in
            backend.check(.manual) { continuation.resume(returning: $0) }
        }
        guard case .available(let release) = notice else {
            Issue.record("Expected the GitHub release notification")
            return
        }
        #expect(release.version == "3.0.1")
        #expect(release.releaseURL == UpdateChecker.fallbackReleasesPageURL)
    }

    private var validBundle: [String: Any] {
        [
            "SUFeedURL": "https://github.com/koraymers/SideClick/releases/latest/download/appcast.xml",
            "SUPublicEDKey": Curve25519.Signing.PrivateKey().publicKey.rawRepresentation.base64EncodedString(),
            "SURequireSignedFeed": true,
            "SUVerifyUpdateBeforeExtraction": true,
            "SURequireFeedBundleIdentifier": true,
            "SUEnableAutomaticChecks": false,
            "SUAllowsAutomaticUpdates": false,
            "SUAllowsPackageUpdates": false
        ]
    }

    @Test func installationRequiresCompleteTypedPlist() throws {
        let data = try PropertyListSerialization.data(fromPropertyList: validBundle, format: .binary, options: 0)
        let info = try #require(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        #expect(UpdateChecker.supportsInAppUpdates(info: info))
        for (key, value) in info {
            var changed = info
            changed.removeValue(forKey: key)
            #expect(!UpdateChecker.supportsInAppUpdates(info: changed), "Missing \(key)")
            guard let expected = value as? Bool else { continue }
            let invalid: [Any] = [!expected, String(expected), NSNumber(value: expected ? 1 : 0)]
            for replacement in invalid {
                changed[key] = replacement
                #expect(!UpdateChecker.supportsInAppUpdates(info: changed), "Invalid \(key) = \(replacement)")
            }
        }
    }

    @Test func installationRejectsUnapprovedFeeds() {
        var info = validBundle
        let feed = UpdateChecker.approvedFeedURL
        let rejected: [Any] = [
            "", false, "appcast.xml", feed.replacingOccurrences(of: "https:", with: "http:"),
            feed.replacingOccurrences(of: "github.com", with: "github.com.invalid"),
            feed.replacingOccurrences(of: "github.com", with: "user@github.com"),
            feed.replacingOccurrences(of: "koraymers", with: "another-owner"),
            feed.replacingOccurrences(of: "github.com", with: "github.com:8443"),
            feed + "?redirect=1", feed + "#fragment", feed + "/other.xml"
        ]
        for value in rejected {
            info["SUFeedURL"] = value
            #expect(!UpdateChecker.supportsInAppUpdates(info: info), "Unexpected feed accepted: \(value)")
        }
    }

    @Test func installationRejectsMalformedPublicKeys() {
        var info = validBundle
        let rejected: [Any] = [
            "", false, "placeholder", Data(repeating: 0, count: 32).base64EncodedString(),
            Data(repeating: 1, count: 31).base64EncodedString(),
            Data(repeating: 1, count: 33).base64EncodedString(),
            Data(repeating: 1, count: 32).base64EncodedString() + "\n",
            String(repeating: "B", count: 43) + "=" // Noncanonical Base64 padding bits.
        ]
        for value in rejected {
            info["SUPublicEDKey"] = value
            #expect(!UpdateChecker.supportsInAppUpdates(info: info))
        }
    }
}

/// The release scripts and the running app must agree on which builds may install updates.
struct UpdateConfigurationParityTests {
    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func scriptAccepts(_ info: [String: Any], _ options: String...) throws -> Bool {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".plist")
        defer { try? FileManager.default.removeItem(at: file) }
        try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0).write(to: file)
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        process.arguments = [Self.root.appendingPathComponent("Scripts/check_update_config.py").path, file.path] + options
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        try #require([0, 1].contains(process.terminationStatus), "The checker itself failed")
        return process.terminationStatus == 0
    }

    private func repositoryInfo() throws -> [String: Any] {
        let data = try Data(contentsOf: Self.root.appendingPathComponent("Resources/Info.plist"))
        return try #require(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
    }

    @Test func repositoryPlistIsSafeWithoutKeyAndCompleteWithOne() throws {
        var info = try repositoryInfo()
        #expect(!UpdateChecker.supportsInAppUpdates(info: info))
        #expect(try !scriptAccepts(info))
        #expect(try scriptAccepts(info, "--allow-missing-key"))
        info["SUPublicEDKey"] = Curve25519.Signing.PrivateKey().publicKey.rawRepresentation.base64EncodedString()
        #expect(UpdateChecker.supportsInAppUpdates(info: info))
        #expect(try scriptAccepts(info))

        let build = try String(contentsOf: Self.root.appendingPathComponent("Resources/BUILD_NUMBER"), encoding: .utf8)
        #expect(info["CFBundleVersion"] as? String == build.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    @Test func scriptAndAppRejectTheSameConfigurations() throws {
        var valid = try repositoryInfo()
        valid["SUPublicEDKey"] = Curve25519.Signing.PrivateKey().publicKey.rawRepresentation.base64EncodedString()
        let key = try #require(valid["SUPublicEDKey"] as? String)
        var cases: [(String, Any?)] = [
            ("SUFeedURL", nil), ("SUFeedURL", ""), ("SUFeedURL", UpdateChecker.approvedFeedURL + "?x=1"),
            ("SUFeedURL", UpdateChecker.approvedFeedURL.replacingOccurrences(of: "https:", with: "http:")),
            ("SUPublicEDKey", false), ("SUPublicEDKey", "placeholder"), ("SUPublicEDKey", key + "\n"),
            ("SUPublicEDKey", Data(repeating: 0, count: 32).base64EncodedString()),
            ("SUPublicEDKey", Data(repeating: 1, count: 31).base64EncodedString()),
            ("SUPublicEDKey", String(repeating: "B", count: 43) + "=")
        ]
        for (flag, expected) in [
            ("SURequireSignedFeed", true), ("SUVerifyUpdateBeforeExtraction", true), ("SURequireFeedBundleIdentifier", true),
            ("SUEnableAutomaticChecks", false), ("SUAllowsAutomaticUpdates", false), ("SUAllowsPackageUpdates", false)
        ] {
            cases += [(flag, nil), (flag, !expected), (flag, String(expected)), (flag, expected ? 1 : 0)]
        }
        for (name, value) in cases {
            var info = valid
            info[name] = value
            let label = "\(name) = \(value.map { "\($0)" } ?? "missing")"
            #expect(!UpdateChecker.supportsInAppUpdates(info: info), "App accepts \(label)")
            #expect(try !scriptAccepts(info), "Script accepts \(label)")
            // The staging exception covers an empty key only, never a wrong value.
            #expect(try !scriptAccepts(info, "--allow-missing-key"), "Staging accepts \(label)")
        }
    }
}
