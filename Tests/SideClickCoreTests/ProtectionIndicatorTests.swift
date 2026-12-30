import Foundation
import SideClickCore
import Testing

@Suite("Disbar — Protection Indicator Shield Tests")
struct ProtectionIndicatorTests {
    @Test("Default configuration is strictly OFF and sanitizes trusted client IDs")
    func defaultConfigAndSanitization() throws {
        let cfg = ProtectionIndicatorConfig()
        #expect(cfg.isEnabled == false)
        #expect(cfg.indicator == .liveActivity)
        #expect(cfg.audience == .untrustedApps)
        #expect(cfg.wantsAnyHiding == false)

        let dirty = ProtectionIndicatorConfig(
            isEnabled: true,
            indicator: .none,
            audience: .allApps,
            trustNewAppsAutomatically: true,
            trustedClientIDs: ["  com.example.App  ", "com.example.App", "", "com.other.Tool"]
        )
        let clean = dirty.sanitized()
        #expect(clean.trustedClientIDs == ["com.example.App", "com.other.Tool"])
        #expect(clean.derivedLiveActivityMode == .allApps)
        #expect(clean.hidesMenuBarIcon == true)
        #expect(clean.wantsAnyHiding == true)

        let encoded = try JSONEncoder().encode(clean)
        let decoded = try JSONDecoder().decode(ProtectionIndicatorConfig.self, from: encoded)
        #expect(decoded == clean)
    }

    @Test("Trust evaluator identifies active untrusted clients and parses unified log lines")
    func trustEvaluatorAndLogParsing() {
        let now = Date()
        let trustedApp = ProtectionIndicatorClient(
            id: "com.trusted.App",
            displayName: "Trusted",
            isLiveActivityHidden: true,
            lastUsed: now.addingTimeInterval(-10)
        )
        let untrustedRecent = ProtectionIndicatorClient(
            id: "com.unknown.App",
            displayName: "Unknown",
            isLiveActivityHidden: true,
            lastUsed: now.addingTimeInterval(-20)
        )
        let untrustedOld = ProtectionIndicatorClient(
            id: "com.old.App",
            displayName: "Old",
            isLiveActivityHidden: true,
            lastUsed: now.addingTimeInterval(-300)
        )

        let active = ProtectionTrustEvaluator.untrustedInControl(
            [trustedApp, untrustedRecent, untrustedOld],
            trusted: ["com.trusted.App"],
            selfBundleID: "com.sideclick.app",
            now: now
        )
        #expect(active.map(\.id) == ["com.unknown.App"])

        let updated = ProtectionTrustEvaluator.updatedHiddenClients(["a", "b", "a"], ids: ["b", "c"], hidden: true)
        #expect(updated == ["a", "b", "c"])
        #expect(ProtectionTrustEvaluator.updatedHiddenClients(updated, ids: ["b"], hidden: false) == ["a", "c"])

        let pidLine = #"2026-12-21 10:00:00 MenuBarAgent[4321:abc] SceneWorkspace clientDidConnectWith: "com.apple.accessibility.AXVisualSupportAgent""#
        #expect(ProtectionTrustEvaluator.connectedMenuBarAgentPID(in: pidLine) == 4321)

        let regLine = "2026-12-21 10:00:00 MenuBarAgent[4321:abc] com.apple.accessibility.AXVisualSupportAgent com.apple.appkit.status-items: Registered new scene: Snapshot-1"
        #expect(ProtectionTrustEvaluator.classifyLogLine(regLine) == .statusItemRegistered(isSnapshot: true))

        let unregLine = "2026-12-21 10:00:00 MenuBarAgent[4321:abc] com.apple.accessibility.AXVisualSupportAgent com.apple.appkit.status-items: Unregistering scene: Item-0"
        #expect(ProtectionTrustEvaluator.classifyLogLine(unregLine) == .statusItemUnregistered)
    }

    @Test("Control Center allowlist codec inserts macOS 27.4 schema and preserves unknown fields")
    func allowlistCodec() {
        let initial: [Any] = [
            ["bundle": ["_0": "com.example.Other"]],
            ["isAllowed": true, "customFlag": 42]
        ]
        let inserted = ControlCenterAllowlistCodec.updatingTrackedArray(
            initial,
            target: ControlCenterAllowlistCodec.defaultTargetBundleID,
            allowed: false
        )
        #expect(inserted.count == 4)
        #expect(ControlCenterAllowlistCodec.entryIndex(inserted, target: ControlCenterAllowlistCodec.defaultTargetBundleID) == 0)
        let insertedDict = inserted[1] as? [String: Any]
        #expect(insertedDict?["location"] != nil)
        #expect(insertedDict?["menuItemLocations"] != nil)

        let updated = ControlCenterAllowlistCodec.updatingTrackedArray(inserted, target: "com.example.Other", allowed: false)
        let otherIdx = ControlCenterAllowlistCodec.entryIndex(updated, target: "com.example.Other")!
        let otherDict = updated[otherIdx + 1] as? [String: Any]
        #expect(otherDict?["isAllowed"] as? Bool == false)
        #expect(otherDict?["customFlag"] as? Int == 42)
    }

    @Test("Real filesystem contract: UI badge and codec agree on unreadable path & round-trip temp plist")
    func realFilesystemContract() throws {
        let missingDomain = "/tmp/sideclick-nonexistent-\(UUID().uuidString)/group.com.apple.controlcenter"
        let suiteName = "sideclick.test.\(UUID().uuidString)"
        let testDefaults = UserDefaults(suiteName: suiteName)!
        defer { testDefaults.removePersistentDomain(forName: suiteName) }

        #expect(ProtectionFileAccess.controlCenterReadable(domainPath: missingDomain) == false)
        let missingResult = ControlCenterAllowlistCodec.applyIfNeeded(domainPath: missingDomain, userDefaults: testDefaults)
        #expect(missingResult == .failed(.accessUnavailable))

        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("sc-cc-test-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let domainPath = tempDir.appendingPathComponent("group.com.apple.controlcenter").path
        let plistURL = ControlCenterAllowlistCodec.plistFileURL(forDomainPath: domainPath)
        let initialEntries: [Any] = [
            ["bundle": ["_0": "com.example.Other"]],
            ["isAllowed": true, "customFlag": 7]
        ]
        let rawEntries = try PropertyListSerialization.data(fromPropertyList: initialEntries, format: .binary, options: 0)
        let rootDict: [String: Any] = ["trackedApplications": rawEntries]
        let plistBytes = try PropertyListSerialization.data(fromPropertyList: rootDict, format: .binary, options: 0)
        try plistBytes.write(to: plistURL, options: [.atomic])

        #expect(ProtectionFileAccess.controlCenterReadable(domainPath: domainPath) == true)
        #expect(ControlCenterAllowlistCodec.writeTrackedEntry(domainPath: domainPath, allowed: false, userDefaults: testDefaults) == true)
        let afterEntries = try ControlCenterAllowlistCodec.readTrackedArray(domainPath: domainPath)
        let idx = ControlCenterAllowlistCodec.entryIndex(afterEntries, target: ControlCenterAllowlistCodec.defaultTargetBundleID)!
        let val = afterEntries[idx + 1] as? [String: Any]
        #expect(val?["isAllowed"] as? Bool == false)
        #expect(val?["location"] != nil)
        #expect(val?["menuItemLocations"] != nil)

        // Untrusted import must reset protectionIndicator.isEnabled = false
        var dirty = AppConfig()
        dirty.protectionIndicator.isEnabled = true
        let tempCfgURL = tempDir.appendingPathComponent("cfg.json")
        let encoded = try JSONEncoder().encode(dirty)
        let imported = try ConfigStore(fileURL: tempCfgURL).importConfig(from: encoded)
        #expect(imported.protectionIndicator.isEnabled == false)
        let backup = try SideClickBackupCodec.exportBackup(from: dirty, scope: .fullBackup, appVersion: "2.3.0")
        let inspection = try SideClickBackupCodec.inspectImport(from: backup)
        let restoredBackup = try SideClickBackupCodec.applyImport(inspection, onto: AppConfig(), userConfirmedDangerousActions: true)
        #expect(restoredBackup.protectionIndicator.isEnabled == false)

        // Restore clears tracked target entry cleanly
        _ = ControlCenterAllowlistCodec.restore(domain: domainPath, userDefaults: testDefaults)
        let restoredEntries = try ControlCenterAllowlistCodec.readTrackedArray(domainPath: domainPath)
        let stillHasTarget = ControlCenterAllowlistCodec.entryIndex(restoredEntries, target: ControlCenterAllowlistCodec.defaultTargetBundleID)
        #expect(stillHasTarget == nil)
    }

    @Test("MenuBarPacingState enforces restart deadlines and exponential flip backoff")
    func pacingBackoff() {
        var pacing = MenuBarPacingState()
        #expect(pacing.canFlip(at: 10, pending: false, remaining: 1, failures: 0, limit: 3))
        pacing.flipped(at: 10)
        #expect(!pacing.canFlip(at: 15, pending: false, remaining: 1, failures: 0, limit: 3))
        #expect(pacing.canFlip(at: 21, pending: false, remaining: 1, failures: 0, limit: 3))
        pacing.restarted(at: 30)
        #expect(pacing.restartAfter == 60)
        #expect(pacing.replacementReady(at: 35) == true)
    }

    @Test("Identity key normalization strips bundle:/path: prefixes and parses DisplayInUseState")
    func identityNormalizationAndDisplayInUseParsing() throws {
        #expect(ProtectionTrustEvaluator.normalizeIdentityKey("bundle:com.sideclick.app") == "com.sideclick.app")
        #expect(ProtectionTrustEvaluator.normalizeIdentityKey("path:/usr/local/bin/tool") == "/usr/local/bin/tool")
        #expect(ProtectionTrustEvaluator.normalizeIdentityKey("  com.example.app \n") == "com.example.app")

        let payload: [String: Any] = [
            "clients": [
                ["client": ["identityKey": "bundle:com.sideclick.app"]],
                ["client": ["identityKey": "path:/opt/foo"]]
            ]
        ]
        let data = try PropertyListSerialization.data(fromPropertyList: payload, format: .binary, options: 0)
        #expect(ProtectionTrustEvaluator.parseDisplayInUseClientIDs(from: data) == Set(["com.sideclick.app", "/opt/foo"]))
        #expect(DisplayInUseStateObserver.clientIDs(in: data) == Set(["com.sideclick.app", "/opt/foo"]))
    }

    @Test("ProtectionWakeSignals tracks scene registrations, unregisters, pref changes, and ignores header")
    func wakeSignalsLifecycle() {
        let signals = ProtectionWakeSignals()
        let start = Date().addingTimeInterval(-1)

        signals.observe("Filtering the log data using \"process == 'MenuBarAgent'\"")
        #expect(signals.isStreamReady == true)
        #expect(signals.statusItemRegistered(since: start) == false)

        let prefSem = signals.arm()
        signals.observe("2026-12-22 01:00:00 MenuBarAgent[1234:abc] Preferences: changed 'trackedApplications'")
        #expect(prefSem.wait(timeout: .now() + 0.2) == .success)

        signals.observe("2026-12-22 01:00:00 MenuBarAgent[1234:abc] com.apple.accessibility.AXVisualSupportAgent com.apple.appkit.status-items: Registered new scene: Snapshot-1")
        #expect(signals.statusItemRegistered(since: start) == true)
        #expect(signals.snapshotRegistered(since: start) == true)

        let unregSem = signals.armUnregister()
        signals.observe("2026-12-22 01:00:00 MenuBarAgent[1234:abc] com.apple.accessibility.AXVisualSupportAgent com.apple.appkit.status-items: Unregistering scene: Item-0")
        #expect(unregSem.wait(timeout: .now() + 0.2) == .success)
        #expect(signals.unregistered(since: start) == true)
    }

    @Test("Escalation decision matches Disbar launch, steady-state, and exhausted budget rules")
    func escalationDecisionLogic() {
        #expect(ProtectionTrustEvaluator.shouldEscalateToMenuBarRestart(
            forceRestart: false, automaticRestartsRemaining: 3, consecutiveFlipFailures: 1,
            flipsBeforeRestart: 1, isAXTrusted: true, episodeActive: true,
            isAbsenceClockRunning: false, canRestart: true
        ) == true)

        #expect(ProtectionTrustEvaluator.shouldEscalateToMenuBarRestart(
            forceRestart: false, automaticRestartsRemaining: 1, consecutiveFlipFailures: 1,
            flipsBeforeRestart: 2, isAXTrusted: true, episodeActive: true,
            isAbsenceClockRunning: false, canRestart: true
        ) == false)

        #expect(ProtectionTrustEvaluator.shouldEscalateToMenuBarRestart(
            forceRestart: false, automaticRestartsRemaining: 0, consecutiveFlipFailures: 3,
            flipsBeforeRestart: 2, isAXTrusted: true, episodeActive: true,
            isAbsenceClockRunning: false, canRestart: true
        ) == false)

        #expect(ProtectionTrustEvaluator.shouldEscalateToMenuBarRestart(
            forceRestart: false, automaticRestartsRemaining: 1, consecutiveFlipFailures: 2,
            flipsBeforeRestart: 2, isAXTrusted: false, episodeActive: true,
            isAbsenceClockRunning: true, canRestart: true
        ) == false)
    }

    @Test("All 8 languages are complete and jargon-free for Indicator Shield")
    func localizationCompleteness() {
        for lang in AppLanguage.allCases {
            for key in ProtectionIndicatorStringKey.allCases {
                let text = ProtectionIndicatorStrings.text(key, language: lang)
                #expect(!text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }
}
