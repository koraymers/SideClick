import CoreGraphics
import Foundation
import SideClickCore
import Testing

@Suite("Phase 2 Gestures, Auto-Scroll, Drag-to-Scroll & Smooth Spaces Tests")
struct Phase2GesturesTests {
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
        "quartz"
    ]

    // MARK: - 1. Default OFF Safety & Config Codable Resilience

    @Test("GestureConfig defaults all features OFF and round-trips cleanly via JSON Codable")
    func gestureConfigDefaultsOffAndCodable() throws {
        let config = GestureConfig()
        #expect(config.isEnabled == false)
        #expect(config.showCompassHUD == true)
        #expect(config.showMotionTrail == false)
        #expect(config.bindings.isEmpty)
        #expect(config.autoScrollEnabled == false)
        #expect(config.autoScrollButtonNumber == 2)
        #expect(config.autoScrollSensitivity == 1.0)
        #expect(config.dragScrollEnabled == false)
        #expect(config.dragScrollButtonNumber == 3)
        #expect(config.smoothSpacesTransitionEnabled == false)

        var mutated = GestureConfig(
            isEnabled: true,
            showCompassHUD: false,
            showMotionTrail: true,
            bindings: [.spacesPreset, .browserPreset],
            autoScrollEnabled: true,
            autoScrollButtonNumber: 4,
            autoScrollSensitivity: 2.25,
            dragScrollEnabled: true,
            dragScrollButtonNumber: 5,
            smoothSpacesTransitionEnabled: true
        )

        let encoded = try JSONEncoder().encode(mutated)
        let decoded = try JSONDecoder().decode(GestureConfig.self, from: encoded)
        #expect(decoded == mutated)

        // Decoding empty JSON object must fall back to all-OFF defaults
        let fallbackDecoded = try JSONDecoder().decode(GestureConfig.self, from: Data("{}".utf8))
        #expect(fallbackDecoded == GestureConfig())

        mutated.resetToDefaults()
        #expect(mutated == GestureConfig())
    }

    @Test("GestureBinding defaults OFF and clamps deadzonePt strictly to 10...120 pt")
    func gestureBindingDefaultsAndDeadzoneClamping() throws {
        let defaultBinding = GestureBinding()
        #expect(defaultBinding.isEnabled == false)
        #expect(defaultBinding.sectorMode == .fourWay)
        #expect(defaultBinding.deadzonePt == 25.0)
        #expect(defaultBinding.directions.isEmpty)
        #expect(defaultBinding.wheelUpAction == nil)
        #expect(defaultBinding.wheelDownAction == nil)

        let tooSmall = GestureBinding(deadzonePt: 2.0)
        #expect(tooSmall.deadzonePt == 10.0)

        let tooLarge = GestureBinding(deadzonePt: 500.0)
        #expect(tooLarge.deadzonePt == 120.0)

        let nanDeadzone = GestureBinding(deadzonePt: .nan)
        #expect(nanDeadzone.deadzonePt == 25.0)

        let encoded = try JSONEncoder().encode(GestureBinding.spacesPreset)
        let decoded = try JSONDecoder().decode(GestureBinding.self, from: encoded)
        #expect(decoded == GestureBinding.spacesPreset)
    }

    // MARK: - 2. macOS CoreGraphics Y-Axis Polarity (US-4.1)

    @Test("GestureRecognizerEngine classifyDirection honors macOS CGEvent Y-down polarity for 4-way and 8-way")
    func macOSYAxisPolarityClassification() {
        // Cardinal 4-way: dy < 0 is UP, dy > 0 is DOWN, dx > 0 is RIGHT, dx < 0 is LEFT
        #expect(GestureRecognizerEngine.classifyDirection(dx: 0, dy: -40, mode: .fourWay) == .up)
        #expect(GestureRecognizerEngine.classifyDirection(dx: 0, dy: 40, mode: .fourWay) == .down)
        #expect(GestureRecognizerEngine.classifyDirection(dx: 40, dy: 0, mode: .fourWay) == .right)
        #expect(GestureRecognizerEngine.classifyDirection(dx: -40, dy: 0, mode: .fourWay) == .left)

        // Cardinal 8-way
        #expect(GestureRecognizerEngine.classifyDirection(dx: 0, dy: -40, mode: .eightWay) == .up)
        #expect(GestureRecognizerEngine.classifyDirection(dx: 0, dy: 40, mode: .eightWay) == .down)
        #expect(GestureRecognizerEngine.classifyDirection(dx: 40, dy: 0, mode: .eightWay) == .right)
        #expect(GestureRecognizerEngine.classifyDirection(dx: -40, dy: 0, mode: .eightWay) == .left)

        // Diagonal 8-way in Y-down CGEvent coordinates
        #expect(GestureRecognizerEngine.classifyDirection(dx: 40, dy: -40, mode: .eightWay) == .upRight)
        #expect(GestureRecognizerEngine.classifyDirection(dx: 40, dy: 40, mode: .eightWay) == .downRight)
        #expect(GestureRecognizerEngine.classifyDirection(dx: -40, dy: 40, mode: .eightWay) == .downLeft)
        #expect(GestureRecognizerEngine.classifyDirection(dx: -40, dy: -40, mode: .eightWay) == .upLeft)
    }

    @Test("GestureRecognizerEngine drag transitions respect Y-down polarity and fire directional actions on release")
    func gestureRecognizerDragAndRelease() {
        var engine = GestureRecognizerEngine()
        let binding = GestureBinding.spacesPreset
        let anchor = CGPoint(x: 400, y: 400)

        #expect(engine.handleMouseDown(buttonNumber: 2, at: anchor, binding: binding) == .none)
        #expect(engine.phase == .pending(anchor: anchor, buttonNumber: 2))

        // Drag upward in CGEvent Y-down coordinates (y decreases by 40 pt)
        let upPoint = CGPoint(x: 400, y: 360)
        let dragOutcome = engine.handleMouseDragged(to: upPoint, binding: binding)
        #expect(dragOutcome == .updateHUD(direction: .up, anchor: anchor, current: upPoint))
        #expect(engine.phase == .active(anchor: anchor, buttonNumber: 2, direction: .up))

        let releaseOutcome = engine.handleMouseUp(at: upPoint, binding: binding)
        #expect(releaseOutcome == .fireAction(.systemAction(.missionControl)))
        #expect(engine.phase == .idle)

        // Drag downward (y increases by 40 pt) -> App Exposé
        let downPoint = CGPoint(x: 400, y: 440)
        _ = engine.handleMouseDown(buttonNumber: 2, at: anchor, binding: binding)
        #expect(engine.handleMouseDragged(to: downPoint, binding: binding) == .updateHUD(direction: .down, anchor: anchor, current: downPoint))
        #expect(engine.handleMouseUp(at: downPoint, binding: binding) == .fireAction(.systemAction(.appExpose)))
    }

    // MARK: - 3. Deadzone Click Replay, Wheel Combos & Presets (US-4.1)

    @Test("GestureRecognizerEngine replays original click when release stays within deadzone (< 25pt)")
    func deadzoneClickReplay() {
        var engine = GestureRecognizerEngine()
        let binding = GestureBinding.spacesPreset
        let anchor = CGPoint(x: 200, y: 200)

        #expect(engine.handleMouseDown(buttonNumber: 2, at: anchor, binding: binding) == .none)

        // Move 12 pt (< 25 pt default deadzone)
        let smallMove = CGPoint(x: 212, y: 200)
        let dragOutcome = engine.handleMouseDragged(to: smallMove, binding: binding)
        #expect(dragOutcome == .updateHUD(direction: nil, anchor: anchor, current: smallMove))
        #expect(engine.phase == .pending(anchor: anchor, buttonNumber: 2))

        // Releasing before crossing deadzone replays the original middle-click
        let releaseOutcome = engine.handleMouseUp(at: smallMove, binding: binding)
        #expect(releaseOutcome == .replayOriginalClick(buttonNumber: 2))
        #expect(engine.phase == .idle)
    }

    @Test("GestureRecognizerEngine wheel combo fires wheelUp/wheelDown and cancels directional release trigger")
    func wheelComboCancelsDirectionalRelease() {
        var engine = GestureRecognizerEngine()
        let binding = GestureBinding.browserPreset
        let anchor = CGPoint(x: 300, y: 300)

        _ = engine.handleMouseDown(buttonNumber: 3, at: anchor, binding: binding)
        // Cross deadzone right first
        _ = engine.handleMouseDragged(to: CGPoint(x: 350, y: 300), binding: binding)
        #expect(engine.phase == .active(anchor: anchor, buttonNumber: 3, direction: .right))

        // Wheel up while holding fires previousTab and cancels directional release
        #expect(engine.handleScrollWhileHeld(deltaY: 1.0, binding: binding) == .fireWheelCombo(.systemAction(.previousTab)))
        // Subsequent wheel down in the same hold fires nextTab
        #expect(engine.handleScrollWhileHeld(deltaY: -1.0, binding: binding) == .fireWheelCombo(.systemAction(.nextTab)))

        // Further drag after wheel combo does not re-arm directional trigger
        #expect(engine.handleMouseDragged(to: CGPoint(x: 380, y: 300), binding: binding) == .none)

        // Releasing button neither fires directional action nor replays original click
        #expect(engine.handleMouseUp(at: CGPoint(x: 380, y: 300), binding: binding) == .none)
        #expect(engine.phase == .idle)
    }

    @Test("Spaces and Browser presets configure expected 4-way directions and wheel combos")
    func spacesAndBrowserPresets() {
        let spaces = GestureBinding.spacesPreset
        #expect(spaces.sectorMode == .fourWay)
        #expect(spaces.directions[.up] == .systemAction(.missionControl))
        #expect(spaces.directions[.down] == .systemAction(.appExpose))
        #expect(spaces.directions[.left] == .systemAction(.spaceLeft))
        #expect(spaces.directions[.right] == .systemAction(.spaceRight))
        #expect(spaces.wheelUpAction != nil)
        #expect(spaces.wheelDownAction != nil)

        let browser = GestureBinding.browserPreset
        #expect(browser.sectorMode == .fourWay)
        #expect(browser.directions[.up] == .systemAction(.newTab))
        #expect(browser.directions[.down] == .systemAction(.closeTab))
        #expect(browser.directions[.left] == .systemAction(.navigateBack))
        #expect(browser.directions[.right] == .systemAction(.navigateForward))
        #expect(browser.wheelUpAction == .systemAction(.previousTab))
        #expect(browser.wheelDownAction == .systemAction(.nextTab))
    }

    // MARK: - 4. Auto-Scroll Conflict Split & Nonlinear Velocity (US-4.3)

    @Test("AutoScrollEngine short tap (< deadzone & < 250ms) toggles Auto-Scroll anchor; next click deactivates")
    func autoScrollShortTapToggle() {
        var engine = AutoScrollEngine()
        let anchor = CGPoint(x: 500, y: 500)

        // Press middle button at t = 1.000
        #expect(
            engine.handleButtonDown(buttonNumber: 2, at: anchor, timestamp: 1.000, enabled: true, targetButtonNumber: 2)
                == .none
        )
        // Small jitter (< 25pt)
        #expect(
            engine.handleMouseDragged(to: CGPoint(x: 505, y: 504), deadzonePt: 25, gesturesShareButton: true)
                == .none
        )
        // Release after 120ms (< 250ms) -> activates Auto-Scroll
        #expect(
            engine.handleButtonUp(at: CGPoint(x: 505, y: 504), timestamp: 1.120, deadzonePt: 25)
                == .activateAutoScroll(anchor: anchor)
        )
        #expect(engine.isActive == true)
        #expect(engine.anchorPoint == anchor)

        // Any button click while scrolling deactivates Auto-Scroll
        #expect(
            engine.handleButtonDown(buttonNumber: 0, at: CGPoint(x: 505, y: 600), timestamp: 1.800, enabled: true, targetButtonNumber: 2)
                == .deactivateAutoScroll
        )
        #expect(engine.isActive == false)
    }

    @Test("AutoScrollEngine hold-drag (>= deadzonePt) hands off cleanly to GestureRecognizerEngine")
    func autoScrollHoldDragHandsOffToGesture() {
        var autoScroll = AutoScrollEngine()
        let anchor = CGPoint(x: 500, y: 500)
        let dragged = CGPoint(x: 540, y: 500) // 40 pt >= 25 pt

        #expect(
            autoScroll.handleButtonDown(buttonNumber: 2, at: anchor, timestamp: 2.000, enabled: true, targetButtonNumber: 2)
                == .none
        )
        #expect(
            autoScroll.handleMouseDragged(to: dragged, deadzonePt: 25, gesturesShareButton: true)
                == .handOffToGesture(anchor: anchor, current: dragged, buttonNumber: 2)
        )
        #expect(autoScroll.phase == .handedOffToGesture)
        #expect(autoScroll.isActive == false)

        // Releasing after handoff resets back to inactive without activating Auto-Scroll
        #expect(
            autoScroll.handleButtonUp(at: dragged, timestamp: 2.090, deadzonePt: 25)
                == .none
        )
        #expect(autoScroll.phase == .inactive)

        // Slow stationary hold (>= 250ms) also does not trigger tap-to-toggle Auto-Scroll
        _ = autoScroll.handleButtonDown(buttonNumber: 2, at: anchor, timestamp: 3.000, enabled: true, targetButtonNumber: 2)
        #expect(autoScroll.handleButtonUp(at: anchor, timestamp: 3.300, deadzonePt: 25) == .none)
        #expect(autoScroll.isActive == false)
    }

    @Test("AutoScrollEngine scrollVelocity is zero inside deadzone and ramps nonlinearly outside")
    func autoScrollVelocityNonlinearRamp() {
        let anchor = CGPoint(x: 300, y: 300)
        let deadzone = 16.0

        // Inside and on boundary of deadzone -> strictly zero
        #expect(AutoScrollEngine.scrollVelocity(anchor: anchor, cursor: CGPoint(x: 300, y: 300), deadzonePt: deadzone, sensitivity: 1.0) == .zero)
        #expect(AutoScrollEngine.scrollVelocity(anchor: anchor, cursor: CGPoint(x: 310, y: 310), deadzonePt: deadzone, sensitivity: 1.0) == .zero)
        #expect(AutoScrollEngine.scrollVelocity(anchor: anchor, cursor: CGPoint(x: 300, y: 316), deadzonePt: deadzone, sensitivity: 1.0) == .zero)

        // Outside deadzone: moving downward (dy > 0) produces positive velocityY
        let near = AutoScrollEngine.scrollVelocity(anchor: anchor, cursor: CGPoint(x: 300, y: 366), deadzonePt: deadzone, sensitivity: 1.0) // excess 50
        let mid = AutoScrollEngine.scrollVelocity(anchor: anchor, cursor: CGPoint(x: 300, y: 416), deadzonePt: deadzone, sensitivity: 1.0)  // excess 100
        let far = AutoScrollEngine.scrollVelocity(anchor: anchor, cursor: CGPoint(x: 300, y: 516), deadzonePt: deadzone, sensitivity: 1.0)  // excess 200

        #expect(near.velocityY > 0)
        #expect(mid.velocityY > near.velocityY * 2.0) // Superlinear acceleration
        #expect(far.velocityY > mid.velocityY * 2.5)  // Nonlinear quadratic ramp

        // Upward cursor (dy < 0) produces negative velocityY
        let up = AutoScrollEngine.scrollVelocity(anchor: anchor, cursor: CGPoint(x: 300, y: 200), deadzonePt: deadzone, sensitivity: 1.0)
        #expect(up.velocityY < 0)
        #expect(up.velocityX == 0)

        // Sensitivity scales velocity proportionally
        let doubled = AutoScrollEngine.scrollVelocity(anchor: anchor, cursor: CGPoint(x: 300, y: 416), deadzonePt: deadzone, sensitivity: 2.0)
        #expect(abs(doubled.velocityY - (mid.velocityY * 2.0)) < 0.001)
    }

    // MARK: - 5. Drag-to-Scroll 360° & 60–120 Hz Decay (US-4.4)

    @Test("DragScrollEngine converts 360-degree drags with invert/multiplier and normalizes 60 Hz vs 120 Hz decay")
    func dragScroll360And120HzNormalizedDecay() {
        var drag = DragScrollEngine()
        drag.beginDrag()

        // Diagonal 360° step
        let normalStep = drag.step(dx: 12.0, dy: -16.0, invert: false, multiplier: 1.5)
        #expect(abs(normalStep.scrollX - 18.0) < 0.0001)
        #expect(abs(normalStep.scrollY - (-24.0)) < 0.0001)

        // Inverted grab step flips both axes
        let invertedStep = drag.step(dx: 10.0, dy: 20.0, invert: true, multiplier: 1.0)
        #expect(abs(invertedStep.scrollX - (-10.0)) < 0.0001)
        #expect(abs(invertedStep.scrollY - (-20.0)) < 0.0001)

        // Compare 60 Hz (30 frames = 0.5s) vs 120 Hz (60 frames = 0.5s) decay invariance
        var engine60 = DragScrollEngine(velocityX: 30.0, velocityY: -40.0, isDragging: false)
        var engine120 = DragScrollEngine(velocityX: 30.0, velocityY: -40.0, isDragging: false)

        var totalX60 = 0.0
        var totalY60 = 0.0
        for _ in 0..<30 {
            let out = engine60.decayStep(refreshRateHz: 60.0)
            totalX60 += out.scrollX
            totalY60 += out.scrollY
        }

        var totalX120 = 0.0
        var totalY120 = 0.0
        for _ in 0..<60 {
            let out = engine120.decayStep(refreshRateHz: 120.0)
            totalX120 += out.scrollX
            totalY120 += out.scrollY
        }

        // Remaining velocities after 0.5s must match closely across 60 Hz and 120 Hz
        #expect(abs(engine60.velocityX - engine120.velocityX) < 0.01)
        #expect(abs(engine60.velocityY - engine120.velocityY) < 0.01)
        // Total glide distance over 0.5s should stay tightly aligned (within small discrete Riemann step difference)
        #expect(abs(totalX60 - totalX120) / max(1.0, abs(totalX60)) < 0.05)
        #expect(abs(totalY60 - totalY120) / max(1.0, abs(totalY60)) < 0.05)

        // Continued decay at 120 Hz must converge cleanly to zero
        for _ in 0..<400 {
            _ = engine120.decayStep(refreshRateHz: 120.0)
        }
        #expect(engine120.hasMomentum == false)
        #expect(engine120.decayStep(refreshRateHz: 120.0) == .zero)
    }

    // MARK: - 6. Smooth Spaces Transition Planner & Reduce Motion Fallback (US-4.5)

    @Test("SmoothSpacesPlanner emits smoothSwipe when enabled and falls back discretely when disabled or Reduce Motion is on")
    func smoothSpacesPlannerAndReduceMotionFallback() {
        // Enabled & Reduce Motion OFF -> smoothSwipe
        let rightSwipe = SmoothSpacesPlanner.plan(dx: 90.0, fullSwipeDistancePt: 180.0, isEnabled: true, reduceMotionEnabled: false)
        #expect(rightSwipe == .smoothSwipe(progress: 0.5))

        let leftSwipe = SmoothSpacesPlanner.plan(dx: -180.0, fullSwipeDistancePt: 180.0, isEnabled: true, reduceMotionEnabled: false)
        #expect(leftSwipe == .smoothSwipe(progress: -1.0))

        // Disabled -> discreteFallback
        let disabledLeft = SmoothSpacesPlanner.plan(dx: -90.0, isEnabled: false, reduceMotionEnabled: false)
        #expect(disabledLeft == .discreteFallback(action: .systemAction(.spaceLeft)))

        let disabledRight = SmoothSpacesPlanner.plan(dx: 90.0, isEnabled: false, reduceMotionEnabled: false)
        #expect(disabledRight == .discreteFallback(action: .systemAction(.spaceRight)))

        // Enabled BUT Accessibility Reduce Motion ON -> discreteFallback
        let reduceMotionLeft = SmoothSpacesPlanner.plan(dx: -90.0, isEnabled: true, reduceMotionEnabled: true)
        #expect(reduceMotionLeft == .discreteFallback(action: .systemAction(.spaceLeft)))

        let reduceMotionRight = SmoothSpacesPlanner.plan(direction: .right, progress: 0.6, isEnabled: true, reduceMotionEnabled: true)
        #expect(reduceMotionRight == .discreteFallback(action: .systemAction(.spaceRight)))

        // Commit threshold evaluation
        #expect(SmoothSpacesPlanner.shouldCommitTransition(progress: 0.2) == false)
        #expect(SmoothSpacesPlanner.shouldCommitTransition(progress: 0.4) == true)
        #expect(SmoothSpacesPlanner.shouldCommitTransition(progress: -0.4) == true)
    }

    // MARK: - 7. 8-Language Localization & Zero Banned Technical Jargon

    @Test("GesturesStrings and gesture enum titles are complete across all 8 languages with zero technical jargon")
    func gesturesStringsCompleteAndJargonFree() {
        #expect(AppLanguage.allCases.count == 8)
        #expect(!GesturesStringKey.allCases.isEmpty)

        for key in GesturesStringKey.allCases {
            for language in AppLanguage.allCases {
                let value = GesturesStrings.text(key, language: language)
                let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                #expect(
                    !trimmed.isEmpty,
                    "Empty GesturesStrings value for key '\(key.rawValue)' in '\(language.rawValue)'"
                )
                let lowered = trimmed.lowercased()
                for term in Self.bannedTechnicalJargon {
                    #expect(
                        !lowered.contains(term),
                        "Banned jargon '\(term)' found in key '\(key.rawValue)' (\(language.rawValue)): \(value)"
                    )
                }
            }
        }

        // Verify all 8 directions have distinct localized titles in every language
        for language in AppLanguage.allCases {
            let titles = GestureDirection.allCases.map { $0.localizedTitle(language: language) }
            #expect(Set(titles).count == 8, "Duplicate direction titles in '\(language.rawValue)'")

            for mode in GestureSectorMode.allCases {
                #expect(!mode.localizedTitle(language: language).isEmpty)
            }
            for wheelDir in GestureWheelDirection.allCases {
                #expect(!wheelDir.localizedTitle(language: language).isEmpty)
            }
        }
    }
}
