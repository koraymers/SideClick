import Foundation
import IOKit.pwr_mgt
import SideClickCore
import Testing

@Suite("System Tools / Mac Console Tests")
struct MacConsoleTests {
    @Test("Bytes formatter handles binary memory and decimal file units accurately")
    func bytesFormatter() {
        #expect(MacConsoleBytesFormatter.format(512, unit: .file) == "512 B")
        #expect(MacConsoleBytesFormatter.format(2_000, unit: .file) == "2 KB")
        #expect(MacConsoleBytesFormatter.format(5_000_000, unit: .file) == "5 MB")
        #expect(MacConsoleBytesFormatter.format(2_500_000_000, unit: .file) == "2.5 GB")
        #expect(MacConsoleBytesFormatter.format(1_024 * 1_024 * 1_024, unit: .memory) == "1.0 GB")
        #expect(MacConsoleBytesFormatter.fraction(8 * 1_024 * 1_024 * 1_024, of: 16 * 1_024 * 1_024 * 1_024, unit: .memory) == "8.0 / 16 GB")
    }

    @Test("CPU ticks delta handles normal increments and 32-bit wraparound")
    func cpuTicksWraparound() {
        let a = MacConsoleCPUTicks(user: 100, system: 50, idle: 850, nice: 0)
        let b = MacConsoleCPUTicks(user: 150, system: 75, idle: 1025, nice: 0)
        let usage = b.usage(since: a)
        #expect(usage != nil && abs((usage ?? 0) - 0.3) < 0.001)

        // Wraparound across UInt32.max
        let before = MacConsoleCPUTicks(user: UInt32.max - 10, system: 0, idle: UInt32.max - 10, nice: 0)
        let after = MacConsoleCPUTicks(user: 9, system: 0, idle: 9, nice: 0)
        let wrapUsage = after.usage(since: before)
        #expect(wrapUsage != nil && abs((wrapUsage ?? 0) - 0.5) < 0.001)

        // Zero delta returns nil
        #expect(a.usage(since: a) == nil)
    }

    @Test("KeepAwake service creates and releases assertion idempotently with timer support")
    @MainActor
    func keepAwakeLifecycle() {
        final class CounterBox: @unchecked Sendable {
            private let lock = NSLock()
            var createdCount = 0
            var releasedIDs: [IOPMAssertionID] = []
            func recordCreate() -> IOPMAssertionID {
                lock.lock(); defer { lock.unlock() }
                createdCount += 1
                return 42
            }
            func recordRelease(_ id: IOPMAssertionID) {
                lock.lock(); defer { lock.unlock() }
                releasedIDs.append(id)
            }
        }
        let box = CounterBox()
        let service = MacConsoleKeepAwakeService(
            createAssertion: { _ in box.recordCreate() },
            releaseAssertion: { id in box.recordRelease(id) },
            isLowPowerMode: { false }
        )
        #expect(service.isActive == false)
        service.start(duration: .fifteenMinutes)
        #expect(service.isActive == true)
        #expect(service.endsAt != nil)
        #expect(box.createdCount == 1)

        // Calling start again reuses active assertion without leaking
        service.start(duration: .indefinite)
        #expect(box.createdCount == 1)
        #expect(service.endsAt == nil)

        service.stop()
        #expect(service.isActive == false)
        #expect(box.releasedIDs == [42])
    }

    @Test("Storage service blocks symlinks/outside-root paths and skips recently modified files")
    func storageSafety() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("sideclick-mc-\(UUID().uuidString)", isDirectory: true)
        let inside = root.appendingPathComponent("Caches/app", isDirectory: true)
        let outside = fm.temporaryDirectory.appendingPathComponent("sideclick-outside-\(UUID().uuidString)", isDirectory: true)
        let link = root.appendingPathComponent("Caches/link", isDirectory: true)
        try fm.createDirectory(at: inside, withIntermediateDirectories: true)
        try fm.createDirectory(at: outside, withIntermediateDirectories: true)
        defer {
            try? fm.removeItem(at: root)
            try? fm.removeItem(at: outside)
        }
        try fm.createSymbolicLink(at: link, withDestinationURL: outside)

        #expect(MacConsoleStorageService.isPlainDirectory(inside, inside: root) == true)
        #expect(MacConsoleStorageService.isPlainDirectory(outside, inside: root) == false)
        #expect(MacConsoleStorageService.isPlainDirectory(link, inside: root) == false)

        // Recent file causes idleDirectorySize to return nil
        let recentFile = inside.appendingPathComponent("active.tmp")
        try Data(repeating: 1, count: 4096).write(to: recentFile)
        #expect(MacConsoleStorageService.idleDirectorySize(at: inside, now: Date(), recentThreshold: 600) == nil)

        // Old file (> 10 minutes ago) returns non-zero allocated size
        let oldDate = Date().addingTimeInterval(-3600)
        try fm.setAttributes([.modificationDate: oldDate], ofItemAtPath: recentFile.path)
        let size = MacConsoleStorageService.idleDirectorySize(at: inside, now: Date(), recentThreshold: 600)
        #expect((size ?? 0) > 0)
    }

    @Test("MacConsoleStrings covers all 8 languages with zero technical jargon")
    func localizationAndJargonGuard() {
        let forbidden = ["IOPMAssertion", "CoreDock", "SLSSetMenuBar", "rusage", "CGEvent", "event tap", "bundle ID"]
        for language in AppLanguage.allCases {
            for key in MacConsoleStringKey.allCases {
                let value = MacConsoleStrings.text(key, language: language).trimmingCharacters(in: .whitespacesAndNewlines)
                #expect(!value.isEmpty, "Empty string for \(key) in \(language)")
                for banned in forbidden {
                    #expect(!value.localizedCaseInsensitiveContains(banned), "Jargon '\(banned)' in \(language).\(key)")
                }
                #expect(value.range(of: #"\bPID\b"#, options: [.regularExpression, .caseInsensitive]) == nil, "Jargon 'PID' in \(language).\(key)")
            }
        }
    }
}
