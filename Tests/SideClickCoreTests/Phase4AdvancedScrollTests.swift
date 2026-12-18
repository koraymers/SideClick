import Foundation
import SideClickCore
import Testing

@Suite("Phase 4 Advanced Scrolling Filters (US-9.1 to US-9.8) Tests")
struct Phase4AdvancedScrollTests {
    private static let bannedTechnicalSubstrings: [String] = [
        "hid++",
        "iohidmanager",
        "cgevent",
        "event tap",
        "eventtap",
        "delta",
        "bundle id",
        "bundleid",
        "quartz",
        "iokit",
        "applescript",
        "json",
        "synthetic"
    ]

    private static let bannedTechnicalAcronyms: [String] = [
        "pid",
        "tcc",
        "spi"
    ]

    @Test("AdvancedScrollConfig defaults ALL 8 features OFF and pipeline passes through untouched")
    func defaultsAllFeaturesOff() throws {
        let config = AdvancedScrollConfig()
        #expect(config.precisionModifierKey == .none)
        #expect(config.precisionSpeedFactor == 0.35)
        #expect(config.endOfPageBounceEnabled == false)
        #expect(config.glideStopOnDirectionChangeEnabled == false)
        #expect(config.remoteDesktopDoubleReversalGuardEnabled == false)
        #expect(config.ignoreSyntheticScrollEnabled == false)
        #expect(config.stickyScrollModifiersEnabled == false)
        #expect(config.commandScrollPinchZoomEnabled == false)
        #expect(config.reversePulseFilterEnabled == false)
        #expect(config.reversePulseWindowMs == 60)
        #expect(config.hasAnyFeatureEnabled == false)

        // Empty JSON decodes cleanly with every feature OFF
        let decodedEmpty = try JSONDecoder().decode(AdvancedScrollConfig.self, from: Data("{}".utf8))
        #expect(decodedEmpty == config)
        #expect(decodedEmpty.hasAnyFeatureEnabled == false)

        // Pipeline fast-paths directly to .passThrough when default config is used
        var pipeline = AdvancedScrollFilterPipeline()
        let outcome = pipeline.process(
            deltaY: -3.0,
            deltaX: 1.0,
            modifiers: [.command, .option],
            eventSource: .localHardware,
            frontmostBundleId: "com.apple.Safari",
            timestampMs: 1_000,
            isAtPageEdge: true,
            config: config
        )
        #expect(outcome == .passThrough)
        #expect(pipeline.handleMouseClick() == false)
    }

    @Test("AdvancedScrollConfig.sanitized clamps ranges, fixes NaN/Infinity, and round-trips via Codable")
    func configSanitizationAndCodableRoundTrip() throws {
        let lowDirty = AdvancedScrollConfig(
            precisionModifierKey: .option,
            precisionSpeedFactor: 0.01,
            endOfPageBounceEnabled: true,
            glideStopOnDirectionChangeEnabled: true,
            remoteDesktopDoubleReversalGuardEnabled: true,
            ignoreSyntheticScrollEnabled: true,
            stickyScrollModifiersEnabled: true,
            commandScrollPinchZoomEnabled: true,
            reversePulseFilterEnabled: true,
            reversePulseWindowMs: 5
        )
        let lowClean = lowDirty.sanitized()
        #expect(lowClean.precisionSpeedFactor == 0.1)
        #expect(lowClean.reversePulseWindowMs == 20)
        #expect(lowClean.hasAnyFeatureEnabled == true)

        let highDirty = AdvancedScrollConfig(
            precisionSpeedFactor: 5.0,
            reversePulseWindowMs: 999
        ).sanitized()
        #expect(highDirty.precisionSpeedFactor == 0.8)
        #expect(highDirty.reversePulseWindowMs == 150)

        let nanDirty = AdvancedScrollConfig(
            precisionSpeedFactor: .nan,
            reversePulseWindowMs: 60
        ).sanitized()
        #expect(nanDirty.precisionSpeedFactor == 0.35)

        let infDirty = AdvancedScrollConfig(
            precisionSpeedFactor: .infinity,
            reversePulseWindowMs: 60
        ).sanitized()
        #expect(infDirty.precisionSpeedFactor == 0.35)

        let encoded = try JSONEncoder().encode(lowClean)
        let decoded = try JSONDecoder().decode(AdvancedScrollConfig.self, from: encoded)
        #expect(decoded == lowClean)
    }

    @Test("US-9.1: Precision Scroll Key scales deltaY and deltaX by precisionSpeedFactor while preserving polarity")
    func precisionScrollScaling() {
        #expect(ScrollModifierKey.none.matches(.allSupported) == false)
        #expect(ScrollModifierKey.option.matches([.option]) == true)
        #expect(ScrollModifierKey.control.matches([.shift]) == false)

        let config = AdvancedScrollConfig(
            precisionModifierKey: .option,
            precisionSpeedFactor: 0.25
        )
        var pipeline = AdvancedScrollFilterPipeline()

        // Modifier held -> deltas scaled by 0.25 preserving sign (macOS Y polarity)
        let slowed = pipeline.process(
            deltaY: -4.0,
            deltaX: 2.0,
            modifiers: [.option],
            eventSource: .localHardware,
            frontmostBundleId: "com.apple.TextEdit",
            timestampMs: 100,
            config: config
        )
        #expect(
            slowed == .scroll(
                deltaY: -1.0,
                deltaX: 0.5,
                modifiers: [.option],
                stopExistingGlide: false,
                bounceImpulse: 0.0
            )
        )

        // Modifier NOT held -> deltas unchanged
        let normal = pipeline.process(
            deltaY: -4.0,
            deltaX: 2.0,
            modifiers: [],
            eventSource: .localHardware,
            frontmostBundleId: "com.apple.TextEdit",
            timestampMs: 200,
            config: config
        )
        #expect(
            normal == .scroll(
                deltaY: -4.0,
                deltaX: 2.0,
                modifiers: [],
                stopExistingGlide: false,
                bounceImpulse: 0.0
            )
        )
    }

    @Test("US-9.2: End-of-Page Rubber Bounce produces progressively damped bounceImpulse at page edge")
    func endOfPageRubberBounce() {
        let config = AdvancedScrollConfig(endOfPageBounceEnabled: true)
        var pipeline = AdvancedScrollFilterPipeline()

        // Not at edge -> bounceImpulse == 0
        let midPage = pipeline.process(
            deltaY: -4.0,
            deltaX: 0.0,
            modifiers: [],
            eventSource: .localHardware,
            frontmostBundleId: "com.apple.Safari",
            timestampMs: 100,
            isAtPageEdge: false,
            config: config
        )
        if case let .scroll(_, _, _, _, bounce) = midPage {
            #expect(bounce == 0.0)
        } else {
            Issue.record("Expected .scroll outcome")
        }

        // Consecutive pushes at page edge -> damped negative impulses decreasing in magnitude
        let firstEdge = pipeline.process(
            deltaY: -4.0,
            deltaX: 0.0,
            modifiers: [],
            eventSource: .localHardware,
            frontmostBundleId: "com.apple.Safari",
            timestampMs: 120,
            isAtPageEdge: true,
            config: config
        )
        let secondEdge = pipeline.process(
            deltaY: -4.0,
            deltaX: 0.0,
            modifiers: [],
            eventSource: .localHardware,
            frontmostBundleId: "com.apple.Safari",
            timestampMs: 140,
            isAtPageEdge: true,
            config: config
        )
        let thirdEdge = pipeline.process(
            deltaY: -4.0,
            deltaX: 0.0,
            modifiers: [],
            eventSource: .localHardware,
            frontmostBundleId: "com.apple.Safari",
            timestampMs: 160,
            isAtPageEdge: true,
            config: config
        )

        guard case let .scroll(_, _, _, _, b1) = firstEdge,
              case let .scroll(_, _, _, _, b2) = secondEdge,
              case let .scroll(_, _, _, _, b3) = thirdEdge else {
            Issue.record("Expected .scroll outcomes at page edge")
            return
        }
        #expect(b1 < 0.0 && abs(b1) < 4.0)
        #expect(b2 < 0.0 && abs(b2) < abs(b1))
        #expect(b3 < 0.0 && abs(b3) < abs(b2))

        // Extreme delta remains safely bounded
        let extreme = pipeline.process(
            deltaY: 10_000.0,
            deltaX: 0.0,
            modifiers: [],
            eventSource: .localHardware,
            frontmostBundleId: "com.apple.Safari",
            timestampMs: 180,
            isAtPageEdge: true,
            config: config
        )
        if case let .scroll(_, _, _, _, extremeBounce) = extreme {
            #expect(extremeBounce > 0.0 && extremeBounce <= AdvancedScrollFilterPipeline.maxBounceImpulse)
        } else {
            Issue.record("Expected .scroll outcome for extreme edge scroll")
        }

        // Leaving edge resets bounce accumulation
        let backInside = pipeline.process(
            deltaY: -4.0,
            deltaX: 0.0,
            modifiers: [],
            eventSource: .localHardware,
            frontmostBundleId: "com.apple.Safari",
            timestampMs: 200,
            isAtPageEdge: false,
            config: config
        )
        if case let .scroll(_, _, _, _, resetBounce) = backInside {
            #expect(resetBounce == 0.0)
        } else {
            Issue.record("Expected .scroll outcome when leaving edge")
        }
    }

    @Test("US-9.3: Instant Glide Stop triggers on direction flip and on mouse click")
    func instantGlideStopOnReverseAndClick() {
        let config = AdvancedScrollConfig(glideStopOnDirectionChangeEnabled: true)
        var pipeline = AdvancedScrollFilterPipeline()

        // No active glide yet -> click does not need to stop glide
        #expect(pipeline.handleMouseClick() == false)

        // First downward scroll establishes glide direction
        let t1 = pipeline.process(
            deltaY: -3.0,
            deltaX: 0.0,
            modifiers: [],
            eventSource: .localHardware,
            frontmostBundleId: "com.apple.Safari",
            timestampMs: 100,
            config: config
        )
        #expect(t1 == .scroll(deltaY: -3.0, deltaX: 0.0, modifiers: [], stopExistingGlide: false, bounceImpulse: 0.0))

        // Same direction continues glide without stop
        let t2 = pipeline.process(
            deltaY: -2.0,
            deltaX: 0.0,
            modifiers: [],
            eventSource: .localHardware,
            frontmostBundleId: "com.apple.Safari",
            timestampMs: 130,
            config: config
        )
        #expect(t2 == .scroll(deltaY: -2.0, deltaX: 0.0, modifiers: [], stopExistingGlide: false, bounceImpulse: 0.0))

        // Opposite direction immediately flags stopExistingGlide == true
        let t3 = pipeline.process(
            deltaY: 2.0,
            deltaX: 0.0,
            modifiers: [],
            eventSource: .localHardware,
            frontmostBundleId: "com.apple.Safari",
            timestampMs: 160,
            config: config
        )
        #expect(t3 == .scroll(deltaY: 2.0, deltaX: 0.0, modifiers: [], stopExistingGlide: true, bounceImpulse: 0.0))

        // Continuing in new direction does not re-trigger stop
        let t4 = pipeline.process(
            deltaY: 1.0,
            deltaX: 0.0,
            modifiers: [],
            eventSource: .localHardware,
            frontmostBundleId: "com.apple.Safari",
            timestampMs: 190,
            config: config
        )
        #expect(t4 == .scroll(deltaY: 1.0, deltaX: 0.0, modifiers: [], stopExistingGlide: false, bounceImpulse: 0.0))

        // Mouse click stops active glide once, then returns false until another scroll occurs
        #expect(pipeline.handleMouseClick() == true)
        #expect(pipeline.handleMouseClick() == false)

        // New scroll in opposite direction after click-stop starts fresh (stopExistingGlide == false)
        let t5 = pipeline.process(
            deltaY: -2.0,
            deltaX: 0.0,
            modifiers: [],
            eventSource: .localHardware,
            frontmostBundleId: "com.apple.Safari",
            timestampMs: 250,
            config: config
        )
        #expect(t5 == .scroll(deltaY: -2.0, deltaX: 0.0, modifiers: [], stopExistingGlide: false, bounceImpulse: 0.0))
    }

    @Test("US-9.4: Remote Desktop & Virtual Machine Scroll Guard covers known apps and prevents double-reversal")
    func remoteDesktopAndVMScrollGuard() {
        // Verify all required Remote Desktop / VM clients are represented
        let requiredClients = [
            "com.microsoft.rdc.macos",         // Microsoft Remote Desktop
            "com.microsoft.windowsapp",        // Windows App
            "com.p5sys.jump.mac.viewer",       // Jump Desktop
            "com.parallels.desktop.console",   // Parallels
            "com.vmware.fusion",               // VMware Fusion
            "com.utmapp.UTM",                  // UTM
            "com.citrix.receiver.icaviewer.mac", // Citrix
            "com.apple.ScreenSharing",         // Apple Screen Sharing
            "com.realvnc.vncviewer",           // RealVNC
            "com.philandro.anydesk",           // AnyDesk
            "com.teamviewer.TeamViewer"        // TeamViewer
        ]
        for bundleId in requiredClients {
            #expect(
                AdvancedScrollFilterPipeline.knownRemoteAndVMBundleIds.contains(bundleId),
                "Missing known remote/VM bundle identifier: \(bundleId)"
            )
            #expect(AdvancedScrollFilterPipeline.isRemoteOrVMApp(bundleId: bundleId.uppercased()) == true)
        }

        let config = AdvancedScrollConfig(
            precisionModifierKey: .option,
            remoteDesktopDoubleReversalGuardEnabled: true
        )
        var pipeline = AdvancedScrollFilterPipeline()

        // Remote/VM frontmost app passes through cleanly without double-reversal or transformation
        for bundleId in requiredClients {
            let outcome = pipeline.process(
                deltaY: -3.0,
                deltaX: 0.0,
                modifiers: [.option],
                eventSource: .localHardware,
                frontmostBundleId: bundleId,
                timestampMs: 1_000,
                config: config
            )
            #expect(outcome == .passThrough, "Expected passThrough guard for \(bundleId)")
        }

        // Remote event source also triggers guard even for an unlisted app
        let remoteSourceOutcome = pipeline.process(
            deltaY: -3.0,
            deltaX: 0.0,
            modifiers: [.option],
            eventSource: .remoteSession,
            frontmostBundleId: "com.example.CustomRemoteClient",
            timestampMs: 1_050,
            config: config
        )
        #expect(remoteSourceOutcome == .passThrough)

        // Regular local app (Safari) is NOT bypassed by the remote guard
        let localOutcome = pipeline.process(
            deltaY: -4.0,
            deltaX: 0.0,
            modifiers: [.option],
            eventSource: .localHardware,
            frontmostBundleId: "com.apple.Safari",
            timestampMs: 1_100,
            config: config
        )
        #expect(
            localOutcome == .scroll(
                deltaY: -1.4,
                deltaX: 0.0,
                modifiers: [.option],
                stopExistingGlide: false,
                bounceImpulse: 0.0
            )
        )
    }

    @Test("US-9.5: Ignore Automated Scroll Events leaves synthetic scroll untouched without polluting filter state")
    func ignoreSyntheticScrollEvents() {
        let config = AdvancedScrollConfig(
            precisionModifierKey: .option,
            glideStopOnDirectionChangeEnabled: true,
            ignoreSyntheticScrollEnabled: true,
            commandScrollPinchZoomEnabled: true
        )
        var pipeline = AdvancedScrollFilterPipeline()

        // Synthetic scroll passes through untouched even when Command/Option are present
        let syntheticZoomAttempt = pipeline.process(
            deltaY: 3.0,
            deltaX: 0.0,
            modifiers: [.command, .option],
            eventSource: .synthetic,
            frontmostBundleId: "com.apple.Safari",
            timestampMs: 100,
            config: config
        )
        #expect(syntheticZoomAttempt == .passThrough)
        #expect(pipeline.handleMouseClick() == false)

        // Local hardware scroll still gets processed normally
        let localScroll = pipeline.process(
            deltaY: -2.0,
            deltaX: 0.0,
            modifiers: [.option],
            eventSource: .localHardware,
            frontmostBundleId: "com.apple.Safari",
            timestampMs: 120,
            config: config
        )
        #expect(
            localScroll == .scroll(
                deltaY: -0.7,
                deltaX: 0.0,
                modifiers: [.option],
                stopExistingGlide: false,
                bounceImpulse: 0.0
            )
        )
    }

    @Test("US-9.6: Sticky Scroll Modifier Keys latch burst-start modifiers across rapid frames (<= 350 ms)")
    func stickyScrollModifiersLatchAndExpire() {
        let config = AdvancedScrollConfig(
            precisionModifierKey: .option,
            precisionSpeedFactor: 0.5,
            stickyScrollModifiersEnabled: true,
            commandScrollPinchZoomEnabled: true
        )
        var pipeline = AdvancedScrollFilterPipeline()

        // Burst 1 starts with Option held -> precision scroll applies
        let f1 = pipeline.process(
            deltaY: -4.0,
            deltaX: 0.0,
            modifiers: [.option],
            eventSource: .localHardware,
            frontmostBundleId: "com.apple.Safari",
            timestampMs: 1_000,
            config: config
        )
        #expect(f1 == .scroll(deltaY: -2.0, deltaX: 0.0, modifiers: [.option], stopExistingGlide: false, bounceImpulse: 0.0))

        // 150 ms later (<= 350 ms), user releases Option early -> Option remains latched!
        let f2 = pipeline.process(
            deltaY: -4.0,
            deltaX: 0.0,
            modifiers: [],
            eventSource: .localHardware,
            frontmostBundleId: "com.apple.Safari",
            timestampMs: 1_150,
            config: config
        )
        #expect(f2 == .scroll(deltaY: -2.0, deltaX: 0.0, modifiers: [.option], stopExistingGlide: false, bounceImpulse: 0.0))

        // 350 ms later (exact boundary <= 350 ms), accidental Command tap still keeps latched Option (no unwanted zoom!)
        let f3 = pipeline.process(
            deltaY: -4.0,
            deltaX: 0.0,
            modifiers: [.command],
            eventSource: .localHardware,
            frontmostBundleId: "com.apple.Safari",
            timestampMs: 1_500,
            config: config
        )
        #expect(f3 == .scroll(deltaY: -2.0, deltaX: 0.0, modifiers: [.option], stopExistingGlide: false, bounceImpulse: 0.0))

        // 351 ms later (> 350 ms), burst expired -> new burst starts with empty modifiers
        let f4 = pipeline.process(
            deltaY: -4.0,
            deltaX: 0.0,
            modifiers: [],
            eventSource: .localHardware,
            frontmostBundleId: "com.apple.Safari",
            timestampMs: 1_851,
            config: config
        )
        #expect(f4 == .scroll(deltaY: -4.0, deltaX: 0.0, modifiers: [], stopExistingGlide: false, bounceImpulse: 0.0))

        // Rapid accidental Command press mid-unmodified-burst (<= 350 ms) keeps [] latched -> prevents accidental pinch zoom!
        let f5 = pipeline.process(
            deltaY: -4.0,
            deltaX: 0.0,
            modifiers: [.command],
            eventSource: .localHardware,
            frontmostBundleId: "com.apple.Safari",
            timestampMs: 1_950,
            config: config
        )
        #expect(f5 == .scroll(deltaY: -4.0, deltaX: 0.0, modifiers: [], stopExistingGlide: false, bounceImpulse: 0.0))
    }

    @Test("US-9.7: Command + Scroll Pinch Zoom emits proportional bounded magnification deltas")
    func commandScrollPinchZoom() {
        let config = AdvancedScrollConfig(commandScrollPinchZoomEnabled: true)
        var pipeline = AdvancedScrollFilterPipeline()

        // Command + scroll up -> positive magnification (zoom in)
        let zoomIn = pipeline.process(
            deltaY: 2.0,
            deltaX: 0.0,
            modifiers: [.command],
            eventSource: .localHardware,
            frontmostBundleId: "com.apple.Preview",
            timestampMs: 100,
            config: config
        )
        #expect(zoomIn == .pinchZoom(magnificationDelta: 0.1))

        // Command + scroll down -> negative magnification (zoom out)
        let zoomOut = pipeline.process(
            deltaY: -3.0,
            deltaX: 0.0,
            modifiers: [.command],
            eventSource: .localHardware,
            frontmostBundleId: "com.apple.Preview",
            timestampMs: 140,
            config: config
        )
        if case let .pinchZoom(mag) = zoomOut {
            #expect(abs(mag - (-0.15)) < 0.0001)
        } else {
            Issue.record("Expected .pinchZoom outcome")
        }

        // Huge scroll delta clamps safely to maxPinchZoomStep
        let clampedZoom = pipeline.process(
            deltaY: 100.0,
            deltaX: 0.0,
            modifiers: [.command],
            eventSource: .localHardware,
            frontmostBundleId: "com.apple.Preview",
            timestampMs: 180,
            config: config
        )
        #expect(clampedZoom == .pinchZoom(magnificationDelta: AdvancedScrollFilterPipeline.maxPinchZoomStep))

        // Without Command -> regular scroll
        let normal = pipeline.process(
            deltaY: 2.0,
            deltaX: 0.0,
            modifiers: [],
            eventSource: .localHardware,
            frontmostBundleId: "com.apple.Preview",
            timestampMs: 220,
            config: config
        )
        #expect(normal == .scroll(deltaY: 2.0, deltaX: 0.0, modifiers: [], stopExistingGlide: false, bounceImpulse: 0.0))
    }

    @Test("US-9.8: Reverse Pulse Filter suppresses single erratic opposite tick within window while allowing deliberate reversal")
    func reversePulseFilterBehavior() {
        let config = AdvancedScrollConfig(
            reversePulseFilterEnabled: true,
            reversePulseWindowMs: 60
        )
        var pipeline = AdvancedScrollFilterPipeline()

        // Steady downward scroll
        let s1 = pipeline.process(
            deltaY: -1.0,
            deltaX: 0.0,
            modifiers: [],
            eventSource: .localHardware,
            frontmostBundleId: "com.apple.Safari",
            timestampMs: 100,
            config: config
        )
        let s2 = pipeline.process(
            deltaY: -1.0,
            deltaX: 0.0,
            modifiers: [],
            eventSource: .localHardware,
            frontmostBundleId: "com.apple.Safari",
            timestampMs: 130,
            config: config
        )
        #expect(s1 == .scroll(deltaY: -1.0, deltaX: 0.0, modifiers: [], stopExistingGlide: false, bounceImpulse: 0.0))
        #expect(s2 == .scroll(deltaY: -1.0, deltaX: 0.0, modifiers: [], stopExistingGlide: false, bounceImpulse: 0.0))

        // Single opposite-direction glitch tick 25 ms later (<= 60 ms) -> suppressed!
        let glitch = pipeline.process(
            deltaY: 1.0,
            deltaX: 0.0,
            modifiers: [],
            eventSource: .localHardware,
            frontmostBundleId: "com.apple.Safari",
            timestampMs: 155,
            config: config
        )
        #expect(glitch == .suppress)

        // Continuing downward scroll resumes normally and resets suppression counter
        let s3 = pipeline.process(
            deltaY: -1.0,
            deltaX: 0.0,
            modifiers: [],
            eventSource: .localHardware,
            frontmostBundleId: "com.apple.Safari",
            timestampMs: 180,
            config: config
        )
        #expect(s3 == .scroll(deltaY: -1.0, deltaX: 0.0, modifiers: [], stopExistingGlide: false, bounceImpulse: 0.0))

        // Deliberate reversal: 1st opposite tick within 60 ms suppressed, 2nd consecutive opposite tick accepted!
        let rev1 = pipeline.process(
            deltaY: 1.0,
            deltaX: 0.0,
            modifiers: [],
            eventSource: .localHardware,
            frontmostBundleId: "com.apple.Safari",
            timestampMs: 210,
            config: config
        )
        let rev2 = pipeline.process(
            deltaY: 1.0,
            deltaX: 0.0,
            modifiers: [],
            eventSource: .localHardware,
            frontmostBundleId: "com.apple.Safari",
            timestampMs: 235,
            config: config
        )
        #expect(rev1 == .suppress)
        #expect(rev2 == .scroll(deltaY: 1.0, deltaX: 0.0, modifiers: [], stopExistingGlide: false, bounceImpulse: 0.0))

        // Reversal AFTER reversePulseWindowMs (> 60 ms) is accepted immediately on the first tick
        let delayedReverse = pipeline.process(
            deltaY: -1.0,
            deltaX: 0.0,
            modifiers: [],
            eventSource: .localHardware,
            frontmostBundleId: "com.apple.Safari",
            timestampMs: 320,
            config: config
        )
        #expect(delayedReverse == .scroll(deltaY: -1.0, deltaX: 0.0, modifiers: [], stopExistingGlide: false, bounceImpulse: 0.0))
    }

    @Test("AdvancedScrollStrings are complete and strictly jargon-free across all 8 languages")
    func localizationEightLanguageCompletenessAndZeroJargon() {
        #expect(AppLanguage.allCases.count == 8)
        #expect(!AdvancedScrollStringKey.allCases.isEmpty)

        // Spot-check English titles and Reset to Defaults
        #expect(AdvancedScrollStrings.text(.sectionTitle, language: .english) == "Advanced Scrolling")
        #expect(AdvancedScrollStrings.text(.precisionScrollTitle, language: .english) == "Precision Scroll Key (Slow Scroll)")
        #expect(AdvancedScrollStrings.text(.endOfPageBounceTitle, language: .english) == "End-of-Page Rubber Bounce")
        #expect(AdvancedScrollStrings.text(.instantGlideStopTitle, language: .english) == "Instant Glide Stop")
        #expect(AdvancedScrollStrings.text(.remoteDesktopGuardTitle, language: .english) == "Remote Desktop & Virtual Machine Scroll Guard")
        #expect(AdvancedScrollStrings.text(.ignoreAutomatedScrollTitle, language: .english) == "Ignore Automated Scroll Events")
        #expect(AdvancedScrollStrings.text(.stickyScrollModifiersTitle, language: .english) == "Sticky Scroll Modifier Keys")
        #expect(AdvancedScrollStrings.text(.commandScrollPinchZoomTitle, language: .english) == "Command + Scroll Pinch Zoom")
        #expect(AdvancedScrollStrings.text(.reversePulseFilterTitle, language: .english) == "Filter Erratic Opposite-Direction Wheel Ticks")
        #expect(AdvancedScrollStrings.text(.resetToDefaultsTitle, language: .english) == "Reset to Defaults")

        for language in AppLanguage.allCases {
            for key in AdvancedScrollStringKey.allCases {
                let value = AdvancedScrollStrings.text(key, language: language)
                let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                #expect(
                    !trimmed.isEmpty,
                    "Empty AdvancedScrollStrings value for key '\(key.rawValue)' in '\(language.rawValue)'"
                )
                assertNoBannedJargon(in: trimmed, context: "\(key.rawValue) (\(language.rawValue))")
            }

            let speedSummary = AdvancedScrollStrings.precisionSpeedSummary(speedFactor: 0.35, language: language)
            #expect(speedSummary.contains("35"))
            assertNoBannedJargon(in: speedSummary, context: "precisionSpeedSummary (\(language.rawValue))")

            let windowSummary = AdvancedScrollStrings.reversePulseWindowSummary(milliseconds: 60, language: language)
            #expect(windowSummary.contains("60"))
            assertNoBannedJargon(in: windowSummary, context: "reversePulseWindowSummary (\(language.rawValue))")
        }
    }

    private func assertNoBannedJargon(in text: String, context: String) {
        let lowered = text.lowercased()
        for jargon in Self.bannedTechnicalSubstrings {
            #expect(
                !lowered.contains(jargon),
                "Banned technical jargon '\(jargon)' found in \(context): \(text)"
            )
        }
        let tokens = lowered.split { !$0.isLetter && !$0.isNumber }
        for acronym in Self.bannedTechnicalAcronyms {
            #expect(
                !tokens.contains(Substring(acronym)),
                "Banned technical acronym '\(acronym)' found in \(context): \(text)"
            )
        }
    }
}
