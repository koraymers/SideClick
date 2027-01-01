import AppKit
import Foundation
import SideClickCore
import Testing

// Serialized: the sleep notification is process-wide, so parallel clipboard tests would wipe each other's history.
@Suite("Phase 0: Tap Resilience, ProMotion Scroll & Clipboard Privacy", .serialized)
struct Phase0TapResilienceTests {
    @Test("Simulated tap disable events recover deterministically and increment count")
    func tapDisableRecoverySimulation() {
        let manager = EventTapManager(config: AppConfig())
        #expect(manager.state == .stopped)
        #expect(manager.healthStatus == .stopped)

        let first = manager.simulateTapDisabled(reason: .timeout)
        #expect(first == .recovered(count: 1, lastReason: .timeout))
        #expect(manager.healthStatus == .recovered(count: 1, lastReason: .timeout))

        let second = manager.simulateTapDisabled(reason: .userInput)
        #expect(second == .recovered(count: 2, lastReason: .userInput))
        #expect(manager.healthStatus == .recovered(count: 2, lastReason: .userInput))

        manager.stop()
        #expect(manager.state == .stopped)
        #expect(manager.healthStatus == .stopped)

        let afterStop = manager.simulateTapDisabled(reason: .timeout)
        #expect(afterStop == .recovered(count: 1, lastReason: .timeout))
    }

    @Test("Tap creation failure transitions cleanly without crash-looping")
    func tapCreationFailureCleanState() {
        let manager = EventTapManager(config: AppConfig())
        manager.recordTapCreationFailure()

        #expect(manager.state == .failedToCreateTap)
        #expect(manager.healthStatus == .failedToCreate)

        // Waking while not running must not crash-loop or unexpectedly flip to running.
        manager.handleSystemWake()
        #expect(manager.state == .failedToCreateTap)
        #expect(manager.healthStatus == .failedToCreate)
    }

    @Test("ScrollEngine clamps display refresh rate to 60...120 Hz and computes exact tick intervals")
    func scrollEngineRefreshRateClampingAndInterval() {
        let engine = ScrollEngine()
        #expect(engine.displayRefreshRateHz == 120)
        #expect(abs(engine.smoothingTickInterval - (1.0 / 120.0)) < 1e-9)
        #expect(ScrollEngine.smoothingTickIntervalMicroseconds(forRefreshRateHz: 120) == 8_333)

        engine.updateDisplayRefreshRate(hz: 60)
        #expect(engine.displayRefreshRateHz == 60)
        #expect(abs(engine.smoothingTickInterval - (1.0 / 60.0)) < 1e-9)
        #expect(ScrollEngine.smoothingTickIntervalMicroseconds(forRefreshRateHz: 60) == 16_667)

        engine.updateDisplayRefreshRate(hz: 24)
        #expect(engine.displayRefreshRateHz == 60)

        engine.updateDisplayRefreshRate(hz: 240)
        #expect(engine.displayRefreshRateHz == 120)

        let manager = EventTapManager(config: AppConfig(), scrollEngine: engine)
        manager.refreshDisplayRefreshRate(overrideHz: 90)
        #expect(engine.displayRefreshRateHz == 90)
        #expect(abs(engine.smoothingTickInterval - (1.0 / 90.0)) < 1e-9)
    }

    @Test("ProMotion 60 Hz vs 120 Hz smoothing conserves total scroll distance and wall-clock feel")
    func scrollDistanceConservationAcross60HzAnd120Hz() {
        func simulateScroll(target: Double, duration: Double, hz: Int) -> (totalEmitted: Double, frames: Int, elapsed: Double) {
            var remaining = target
            var totalEmitted = 0.0
            var frames = 0
            while remaining != 0 && frames < 500 {
                let step = ScrollEngine.computeSmoothingStep(remaining: remaining, duration: duration, refreshRateHz: hz)
                #expect(abs((step.emit + step.nextRemaining) - remaining) < 1e-9)
                if target < 0 {
                    #expect(step.emit <= 0.0)
                } else {
                    #expect(step.emit >= 0.0)
                }
                totalEmitted += step.emit
                remaining = step.nextRemaining
                frames += 1
            }
            #expect(remaining == 0.0)
            let elapsed = Double(frames) * ScrollEngine.smoothingTickInterval(forRefreshRateHz: hz)
            return (totalEmitted, frames, elapsed)
        }

        // Verify both upward (dy < 0) and downward (dy > 0) macOS Y-axis polarity.
        for target in [-120.0, 180.0] {
            let run60 = simulateScroll(target: target, duration: 2.2, hz: 60)
            let run120 = simulateScroll(target: target, duration: 2.2, hz: 120)

            // Exact distance conservation within stopping threshold (< 0.4 px).
            #expect(abs(run60.totalEmitted - target) < 0.4)
            #expect(abs(run120.totalEmitted - target) < 0.4)
            #expect(abs(run60.totalEmitted - run120.totalEmitted) < 0.4)

            // 120 Hz emits roughly 2x frames for smoother ProMotion animation over the same real-time duration.
            #expect(run120.frames > run60.frames)
            #expect(abs(run60.elapsed - run120.elapsed) < 0.05)
        }
    }

    @Test("ClipboardHistoryManager wipes RAM history on screen sleep and screen lock while monitoring")
    func clipboardPrivacyWipeOnSleepAndLock() {
        let manager = ClipboardHistoryManager(maxItems: 8)
        manager.startMonitoring(pollIntervalSeconds: 60.0)
        defer { manager.stopMonitoring() }

        #expect(manager.isMonitoring == true)

        let snap1 = PasteboardSnapshot(changeCount: 1001, types: ["public.utf8-plain-text"], plainText: "Sensitive note 1")
        #expect(manager.ingestSnapshot(snap1) == true)
        #expect(manager.entries.count == 1)

        // Screen sleep notification must immediately wipe RAM clipboard history.
        NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.screensDidSleepNotification, object: nil)
        #expect(manager.entries.isEmpty)

        let snap2 = PasteboardSnapshot(changeCount: 1002, types: ["public.utf8-plain-text"], plainText: "Sensitive note 2")
        #expect(manager.ingestSnapshot(snap2) == true)
        #expect(manager.entries.count == 1)

        // Screen lock handler (wired to com.apple.screenIsLocked) must immediately wipe RAM clipboard history.
        manager.handleSessionSleepOrLock()
        #expect(manager.entries.isEmpty)
        #expect(ClipboardHistoryManager.screenLockedNotificationName.rawValue == "com.apple.screenIsLocked")

        manager.stopMonitoring()
        #expect(manager.isMonitoring == false)
    }

    @Test("Paused ClipboardHistoryManager keeps history until screen sleep wipes it, including after restart")
    func clipboardPrivacyWipeOnSleepWhilePaused() {
        // Counts near Int.max can never collide with the real pasteboard baseline.
        func snapshot(_ offset: Int) -> PasteboardSnapshot {
            PasteboardSnapshot(
                changeCount: Int.max - offset,
                types: ["public.utf8-plain-text"],
                plainText: "Synthetic note \(offset)"
            )
        }
        func postScreenSleep() {
            NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.screensDidSleepNotification, object: nil)
        }

        let manager = ClipboardHistoryManager(maxItems: 8)
        defer { manager.stopMonitoring() }

        manager.startMonitoring(pollIntervalSeconds: 60.0)
        #expect(manager.ingestSnapshot(snapshot(1)) == true)

        // Pausing stops polling only; history is preserved.
        manager.stopMonitoring()
        #expect(manager.isMonitoring == false)
        #expect(manager.entries.count == 1)

        // Screen sleep while paused must still wipe RAM history.
        postScreenSleep()
        #expect(manager.entries.isEmpty)

        // Wiping keeps working after a restart.
        manager.startMonitoring(pollIntervalSeconds: 60.0)
        #expect(manager.isMonitoring == true)
        #expect(manager.ingestSnapshot(snapshot(2)) == true)
        #expect(manager.entries.count == 1)
        postScreenSleep()
        #expect(manager.entries.isEmpty)

        // The lock handler also wipes while paused.
        #expect(manager.ingestSnapshot(snapshot(3)) == true)
        manager.stopMonitoring()
        #expect(manager.entries.count == 1)
        manager.handleSessionSleepOrLock()
        #expect(manager.entries.isEmpty)
    }

    @Test("ClipboardHistoryManager clear() wipes RAM history while paused")
    func clipboardClearWhilePaused() {
        let manager = ClipboardHistoryManager(maxItems: 8)
        manager.startMonitoring(pollIntervalSeconds: 60.0)
        let snap = PasteboardSnapshot(changeCount: Int.max, types: ["public.utf8-plain-text"], plainText: "Synthetic note")
        #expect(manager.ingestSnapshot(snap) == true)

        manager.stopMonitoring()
        #expect(manager.isMonitoring == false)
        #expect(manager.entries.count == 1)

        manager.clear()
        #expect(manager.entries.isEmpty)
    }

    @Test("CoreResilienceStrings covers all 8 languages with zero technical jargon")
    func coreResilienceStringsLocalizedAndJargonFree() {
        let forbiddenPatterns = [
            "hid\\+\\+",
            "\\bdelta\\b",
            "\\bevent tap\\b",
            "\\bbundle id\\b",
            "\\bpid\\b",
            "\\bcgevent\\b",
            "\\bmach port\\b",
            "\\bcallback\\b",
            "\\btimeout\\b"
        ]

        let statuses: [TapHealthStatus] = [
            .healthy,
            .stopped,
            .recovered(count: 1, lastReason: .timeout),
            .recovered(count: 3, lastReason: .userInput),
            .failedToCreate
        ]

        #expect(AppLanguage.allCases.count == 8)

        for lang in AppLanguage.allCases {
            for key in CoreResilienceStringKey.allCases {
                let value = CoreResilienceStrings.text(key, language: lang)
                #expect(!value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                for pattern in forbiddenPatterns {
                    let matched = value.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
                    #expect(!matched, "Forbidden jargon pattern '\(pattern)' found in \(key) (\(lang.rawValue)): \(value)")
                }
            }

            for status in statuses {
                let title = CoreResilienceStrings.statusTitle(for: status, language: lang)
                let detail = CoreResilienceStrings.whatHappenedDetail(for: status, language: lang)
                #expect(!title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                #expect(!detail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            let summary1 = CoreResilienceStrings.recoveredSummary(count: 1, lastReason: .timeout, language: lang)
            let summary3 = CoreResilienceStrings.recoveredSummary(count: 3, lastReason: .userInput, language: lang)
            #expect(summary1.contains("1"))
            #expect(summary3.contains("3"))
        }
    }
}
