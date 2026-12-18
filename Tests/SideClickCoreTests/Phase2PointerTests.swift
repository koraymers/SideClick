import Foundation
import SideClickCore
import Testing

private final class MockPointerSystemBackend: PointerSystemBackend, @unchecked Sendable {
    private let lock = NSLock()
    private var currentScalingValue: Double?
    private var writtenValuesStorage: [Double] = []
    private var readCountStorage: Int = 0
    private var shouldSucceedWrites: Bool

    init(initialScaling: Double? = 0.6875, shouldSucceedWrites: Bool = true) {
        self.currentScalingValue = initialScaling
        self.shouldSucceedWrites = shouldSucceedWrites
    }

    var currentScaling: Double? {
        lock.lock()
        let value = currentScalingValue
        lock.unlock()
        return value
    }

    var writtenValues: [Double] {
        lock.lock()
        let copy = writtenValuesStorage
        lock.unlock()
        return copy
    }

    var readCount: Int {
        lock.lock()
        let count = readCountStorage
        lock.unlock()
        return count
    }

    func setExternalSystemScaling(_ value: Double?) {
        lock.lock()
        currentScalingValue = value
        lock.unlock()
    }

    func readMouseScaling() -> Double? {
        lock.lock()
        readCountStorage += 1
        let value = currentScalingValue
        lock.unlock()
        return value
    }

    @discardableResult
    func writeMouseScaling(_ scaling: Double) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard shouldSucceedWrites else { return false }
        currentScalingValue = scaling
        writtenValuesStorage.append(scaling)
        return true
    }
}

@Suite("Phase 2 Pointer Precision & Sniper Mode (US-5.1 & US-5.2) Tests")
struct Phase2PointerTests {
    private static let bannedTechnicalJargon: [String] = [
        "hid++",
        "iohidmanager",
        "cgevent",
        "event tap",
        "eventtap",
        "delta",
        "bundle id",
        "bundleid",
        "pid",
        "tcc",
        "quartz",
        "iokit",
        "spi"
    ]

    @Test("PointerConfig defaults OFF with safe, non-destructive settings")
    func pointerConfigDefaultsOff() {
        let config = PointerConfig()
        #expect(config.isEnabled == false)
        #expect(config.preset == .macDefault)
        #expect(config.speedMultiplier == 1.0)
        #expect(config.disableAcceleration == false)
        #expect(config.accelerationCurve == 0.6875)
        #expect(config.sniperModeEnabled == false)
        #expect(config.sniperButtonNumber == 4)
        #expect(config.sniperReductionPercent == 40)
        #expect(config.externalMouseOnly == true)
        #expect(abs(config.sniperSpeedFactor - 0.60) < 0.0001)
    }

    @Test("PointerConfig.sanitized clamps extreme/NaN values and rejects protected mouse buttons")
    func pointerConfigSanitizationAndCodableRoundTrip() throws {
        let dirty = PointerConfig(
            isEnabled: true,
            preset: .likeWindows,
            speedMultiplier: 99.0,
            disableAcceleration: false,
            accelerationCurve: -5.0,
            sniperModeEnabled: true,
            sniperButtonNumber: 0, // Left click is protected
            sniperReductionPercent: 95,
            externalMouseOnly: true
        )
        let clean = dirty.sanitized()
        #expect(clean.speedMultiplier == 3.0)
        #expect(clean.accelerationCurve == 0.0)
        #expect(clean.sniperButtonNumber == 4)
        #expect(clean.sniperReductionPercent == 70)

        let nanConfig = PointerConfig(
            speedMultiplier: .nan,
            accelerationCurve: .infinity,
            sniperButtonNumber: 1, // Right click is protected
            sniperReductionPercent: 5
        ).sanitized()
        #expect(nanConfig.speedMultiplier == 1.0)
        #expect(nanConfig.accelerationCurve == 0.6875)
        #expect(nanConfig.sniperButtonNumber == 4)
        #expect(nanConfig.sniperReductionPercent == 30)

        // Full Codable round-trip
        let valid = PointerConfig(
            isEnabled: true,
            preset: .precisionNoAccel,
            speedMultiplier: 0.85,
            disableAcceleration: true,
            accelerationCurve: 0.0,
            sniperModeEnabled: true,
            sniperButtonNumber: 3,
            sniperReductionPercent: 55,
            externalMouseOnly: true
        )
        let encoded = try JSONEncoder().encode(valid)
        let decoded = try JSONDecoder().decode(PointerConfig.self, from: encoded)
        #expect(decoded == valid)

        // Partial JSON decodes with safe OFF defaults
        let partialDecoded = try JSONDecoder().decode(PointerConfig.self, from: Data("{}".utf8))
        #expect(partialDecoded == PointerConfig())
    }

    @Test("All 3 PointerPresets apply cleanly, sanitize, match, and preserve unrelated flags")
    func allThreePointerPresetsApplyAndSanitize() {
        #expect(PointerPreset.allCases == [.macDefault, .likeWindows, .precisionNoAccel])
        #expect(Set(PointerPreset.allCases.map(\.id)).count == 3)

        var config = PointerConfig(
            isEnabled: true,
            speedMultiplier: 999.0,
            accelerationCurve: -42.0,
            sniperModeEnabled: true,
            sniperButtonNumber: 3,
            sniperReductionPercent: 50,
            externalMouseOnly: true
        )

        PointerPreset.macDefault.apply(to: &config)
        #expect(config.preset == .macDefault)
        #expect(config.speedMultiplier == 1.0)
        #expect(config.disableAcceleration == false)
        #expect(config.accelerationCurve == 0.6875)
        #expect(PointerPreset.macDefault.matches(config))
        #expect(config.isEnabled == true && config.sniperModeEnabled == true && config.sniperButtonNumber == 3 && config.sniperReductionPercent == 50)

        PointerPreset.likeWindows.apply(to: &config)
        #expect(config.preset == .likeWindows)
        #expect(config.speedMultiplier == 1.15)
        #expect(config.disableAcceleration == false)
        #expect(config.accelerationCurve == 0.25)
        #expect(PointerPreset.likeWindows.matches(config))
        #expect(config.isEnabled == true && config.sniperModeEnabled == true && config.sniperButtonNumber == 3)

        PointerPreset.precisionNoAccel.apply(to: &config)
        #expect(config.preset == .precisionNoAccel)
        #expect(config.speedMultiplier == 0.85)
        #expect(config.disableAcceleration == true)
        #expect(config.accelerationCurve == 0.0)
        #expect(PointerPreset.precisionNoAccel.matches(config))
        #expect(config.isEnabled == true && config.sniperModeEnabled == true && config.externalMouseOnly == true)

        for preset in PointerPreset.allCases {
            #expect(!preset.sfSymbolName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    @Test("PointerControlManager captures baseline once, applies custom scaling, and restores exact baseline on disable, pause, and quit")
    func pointerControlManagerBaselineCaptureApplyAndRestore() {
        let fixedDate = Date(timeIntervalSince1970: 1_750_000_000)
        let backend = MockPointerSystemBackend(initialScaling: 1.25)
        let manager = PointerControlManager(backend: backend, now: { fixedDate })

        // Applying default OFF config must not touch macOS system scaling
        #expect(manager.apply(config: PointerConfig()) == true)
        #expect(backend.readCount == 0)
        #expect(backend.writtenValues.isEmpty)
        #expect(manager.baselineSnapshot == nil)
        #expect(manager.isSystemOverrideActive == false)

        // First activation captures exact baseline (1.25) and applies Like Windows preset
        var config = PointerConfig(isEnabled: true)
        PointerPreset.likeWindows.apply(to: &config)
        #expect(manager.apply(config: config) == true)
        #expect(manager.baselineSnapshot == SystemPointerSnapshot(mouseScaling: 1.25, capturedAt: fixedDate))
        #expect(manager.isSystemOverrideActive == true)
        #expect(abs((backend.currentScaling ?? -99) - (0.25 * 1.15)) < 0.0001)

        // Subsequent active update to Precision (no accel -> -1.0) MUST keep original 1.25 baseline!
        PointerPreset.precisionNoAccel.apply(to: &config)
        #expect(manager.apply(config: config) == true)
        #expect(manager.baselineSnapshot?.mouseScaling == 1.25)
        #expect(backend.currentScaling == PointerControlManager.macOSDisabledAccelerationValue)

        // Global Pause restores exact 1.25 baseline
        #expect(manager.handleGlobalPauseChanged(isPaused: true) == true)
        #expect(backend.currentScaling == 1.25)
        #expect(manager.isSystemOverrideActive == false)
        #expect(manager.lastRestoredSnapshot?.mouseScaling == 1.25)
        #expect(manager.lastStatusNotice == .restoredSystemSettingsNotice)

        // Unpausing re-captures current system value (simulate user changed macOS setting to 0.875 while paused) and re-applies
        backend.setExternalSystemScaling(0.875)
        #expect(manager.handleGlobalPauseChanged(isPaused: false) == true)
        #expect(manager.baselineSnapshot?.mouseScaling == 0.875)
        #expect(manager.isSystemOverrideActive == true)
        #expect(backend.currentScaling == PointerControlManager.macOSDisabledAccelerationValue)

        // Toggle OFF restores exact 0.875 baseline
        config.isEnabled = false
        #expect(manager.apply(config: config) == true)
        #expect(backend.currentScaling == 0.875)
        #expect(manager.isSystemOverrideActive == false)

        // Re-enable and verify quit hook restores exact baseline
        backend.setExternalSystemScaling(1.5)
        config.isEnabled = true
        config.disableAcceleration = false
        config.accelerationCurve = 0.75
        config.speedMultiplier = 2.0
        #expect(manager.apply(config: config) == true)
        #expect(backend.currentScaling == 1.5)
        #expect(manager.handleApplicationWillTerminate() == true)
        #expect(backend.currentScaling == 1.5)
        #expect(manager.isSystemOverrideActive == false)

        // Repeated restoreSystemDefaults() is an idempotent no-op
        let writesBefore = backend.writtenValues.count
        #expect(manager.restoreSystemDefaults() == true)
        #expect(backend.writtenValues.count == writesBefore)
    }

    @Test("applySniperScale reduces external mouse deltas by 30-70% (default 40% -> 0.6x) and leaves trackpad untouched")
    func sniperScaleExternalMouseOnlyAndClamping() {
        // Default 40% reduction -> 0.6x speed, preserving macOS Y-axis polarity (dy < 0 up, dy > 0 down)
        let defaultScaled = PointerControlManager.applySniperScale(
            deltaX: 10.0,
            deltaY: -20.0,
            reductionPercent: 40,
            isSniperHeld: true,
            isExternalMouse: true
        )
        #expect(abs(defaultScaled.dx - 6.0) < 0.0001)
        #expect(abs(defaultScaled.dy - (-12.0)) < 0.0001)

        // 30% lower bound -> 0.7x
        let minScaled = PointerControlManager.applySniperScale(
            deltaX: -10.0,
            deltaY: 10.0,
            reductionPercent: 30,
            isSniperHeld: true,
            isExternalMouse: true
        )
        #expect(abs(minScaled.dx - (-7.0)) < 0.0001)
        #expect(abs(minScaled.dy - 7.0) < 0.0001)

        // 70% upper bound -> 0.3x
        let maxScaled = PointerControlManager.applySniperScale(
            deltaX: 10.0,
            deltaY: 20.0,
            reductionPercent: 70,
            isSniperHeld: true,
            isExternalMouse: true
        )
        #expect(abs(maxScaled.dx - 3.0) < 0.0001)
        #expect(abs(maxScaled.dy - 6.0) < 0.0001)

        // Out-of-bounds reduction percents clamp strictly to 30...70
        let clampedLow = PointerControlManager.applySniperScale(
            deltaX: 10.0,
            deltaY: 10.0,
            reductionPercent: 5,
            isSniperHeld: true,
            isExternalMouse: true
        )
        #expect(abs(clampedLow.dx - 7.0) < 0.0001)
        #expect(abs(clampedLow.dy - 7.0) < 0.0001)

        let clampedHigh = PointerControlManager.applySniperScale(
            deltaX: 10.0,
            deltaY: 10.0,
            reductionPercent: 95,
            isSniperHeld: true,
            isExternalMouse: true
        )
        #expect(abs(clampedHigh.dx - 3.0) < 0.0001)
        #expect(abs(clampedHigh.dy - 3.0) < 0.0001)

        // Built-in trackpad (isExternalMouse == false) is ALWAYS untouched even while held
        let trackpad = PointerControlManager.applySniperScale(
            deltaX: 14.5,
            deltaY: -22.25,
            reductionPercent: 60,
            isSniperHeld: true,
            isExternalMouse: false
        )
        #expect(trackpad.dx == 14.5)
        #expect(trackpad.dy == -22.25)

        // External mouse when sniper is NOT held is completely untouched
        let released = PointerControlManager.applySniperScale(
            deltaX: -8.0,
            deltaY: 15.0,
            reductionPercent: 50,
            isSniperHeld: false,
            isExternalMouse: true
        )
        #expect(released.dx == -8.0)
        #expect(released.dy == 15.0)

        // Non-finite inputs never leak NaN or Infinity when sniper is active
        let nonFinite = PointerControlManager.applySniperScale(
            deltaX: .nan,
            deltaY: .infinity,
            reductionPercent: 40,
            isSniperHeld: true,
            isExternalMouse: true
        )
        #expect(nonFinite.dx == 0.0)
        #expect(nonFinite.dy == 0.0)
    }

    @Test("SniperDeltaAccumulator preserves sub-pixel precision without drift")
    func sniperDeltaAccumulatorPreservesSubPixelMovement() {
        var accumulator = SniperDeltaAccumulator()
        var emittedX: Int64 = 0
        var emittedY: Int64 = 0

        // 10 ticks of (1, -1) scaled at 40% reduction -> (0.6, -0.6) each -> exact total (6, -6)
        for _ in 0..<10 {
            let scaled = PointerControlManager.applySniperScale(
                deltaX: 1.0,
                deltaY: -1.0,
                reductionPercent: 40,
                isSniperHeld: true,
                isExternalMouse: true
            )
            let quantized = accumulator.accumulateAndQuantize(deltaX: scaled.dx, deltaY: scaled.dy)
            emittedX += quantized.dx
            emittedY += quantized.dy
        }

        #expect(emittedX == 6)
        #expect(emittedY == -6)
        #expect(abs(accumulator.remainderX) < 0.0001)
        #expect(abs(accumulator.remainderY) < 0.0001)
    }

    @Test("CoreGraphicsPointerBackend 16.16 fixed-point conversion round-trips accurately")
    func fixedPointConversionRoundTrip() {
        for sample in [-1.0, 0.0, 0.25, 0.6875, 1.5, 3.0] {
            let raw = CoreGraphicsPointerBackend.fixedPoint16_16(from: sample)
            let decoded = CoreGraphicsPointerBackend.scaling(fromFixedPoint16_16: raw)
            #expect(abs(decoded - sample) < 0.0001)
        }
        #expect(CoreGraphicsPointerBackend.fixedPoint16_16(from: .nan) == 0)
    }

    @Test("PointerStrings and PointerPreset copy are complete and jargon-free across all 8 languages")
    func pointerStringsEightLanguageCompletenessAndZeroJargon() {
        #expect(AppLanguage.allCases.count == 8)
        #expect(!PointerStringKey.allCases.isEmpty)

        // Spot-check English preset & core labels
        #expect(PointerStrings.text(.tabPointer, language: .english) == "Pointer")
        #expect(PointerPreset.macDefault.localizedTitle(language: .english) == "Mac Default")
        #expect(PointerPreset.likeWindows.localizedTitle(language: .english) == "Like Windows")
        #expect(PointerPreset.precisionNoAccel.localizedTitle(language: .english) == "Precision")
        #expect(PointerStrings.text(.resetToDefaultsTitle, language: .english) == "Reset to Defaults")

        for language in AppLanguage.allCases {
            for key in PointerStringKey.allCases {
                let value = PointerStrings.text(key, language: language)
                let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                #expect(
                    !trimmed.isEmpty,
                    "Empty PointerStrings value for key '\(key.rawValue)' in '\(language.rawValue)'"
                )
                let lowered = trimmed.lowercased()
                for jargon in Self.bannedTechnicalJargon {
                    #expect(
                        !lowered.contains(jargon),
                        "Banned jargon '\(jargon)' found in key '\(key.rawValue)' (\(language.rawValue)): \(value)"
                    )
                }
            }

            var seenPresetTitles = Set<String>()
            for preset in PointerPreset.allCases {
                let title = preset.localizedTitle(language: language).trimmingCharacters(in: .whitespacesAndNewlines)
                let desc = preset.localizedDescription(language: language).trimmingCharacters(in: .whitespacesAndNewlines)
                #expect(!title.isEmpty)
                #expect(!desc.isEmpty)
                seenPresetTitles.insert(title)
            }
            #expect(seenPresetTitles.count == PointerPreset.allCases.count)

            let summary = PointerStrings.slowdownSummary(reductionPercent: 40, language: language)
            #expect(summary.contains("40"))
            #expect(summary.contains("60"))
        }
    }
}
