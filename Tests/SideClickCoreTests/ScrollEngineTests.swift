import SideClickCore
import Testing

@Suite("ScrollEngine & Mos Scroll Tests")
struct ScrollEngineTests {
    private func activePolicy(
        smooth: Bool = true,
        reverse: Bool = false,
        reverseHorizontal: Bool = false,
        blockHorizontal: Bool = false,
        step: Double = 35.0,
        speed: Double = 3.0,
        duration: Double = 2.2
    ) -> EffectiveAppPolicy {
        EffectiveAppPolicy(
            buttonRemappingEnabled: true,
            smoothScrollEnabled: smooth,
            reverseScrollEnabled: reverse,
            reverseHorizontalEnabled: reverseHorizontal,
            blockHorizontalEnabled: blockHorizontal,
            step: step,
            speed: speed,
            duration: duration,
            matchedExceptionName: nil
        )
    }

    @Test("Trackpad continuous and momentum scroll events always pass through untouched")
    func trackpadEventsPassThrough() {
        let scrollCfg = ScrollConfig(smoothScrollEnabled: true, reverseScrollEnabled: true)
        let policy = activePolicy(smooth: true, reverse: true)

        let continuous = ScrollTickInput(rawLineY: -5, isContinuous: true)
        #expect(ScrollEngine.transformTick(continuous, scrollConfig: scrollCfg, policy: policy) == .passThrough)

        let withScrollPhase = ScrollTickInput(rawLineY: -5, isContinuous: false, scrollPhase: 2)
        #expect(ScrollEngine.transformTick(withScrollPhase, scrollConfig: scrollCfg, policy: policy) == .passThrough)

        let withMomentum = ScrollTickInput(rawLineY: -5, isContinuous: false, momentumPhase: 1)
        #expect(ScrollEngine.transformTick(withMomentum, scrollConfig: scrollCfg, policy: policy) == .passThrough)
    }

    @Test("Zero delta events pass through")
    func zeroDeltaPassesThrough() {
        let scrollCfg = ScrollConfig(smoothScrollEnabled: true)
        let policy = activePolicy(smooth: true)
        let zero = ScrollTickInput(rawLineY: 0, rawLineX: 0)
        #expect(ScrollEngine.transformTick(zero, scrollConfig: scrollCfg, policy: policy) == .passThrough)
    }

    @Test("Disabled policy passes through even if Shift/Option hotkeys are held")
    func disabledPolicyIgnoresScrollHotkeys() {
        let scrollCfg = ScrollConfig(horizontalToggleKey: .shift, dashKey: .option)
        let inactive = activePolicy(smooth: false, reverse: false, reverseHorizontal: false, blockHorizontal: false)

        let input = ScrollTickInput(rawLineY: -3, modifiers: [.shift, .option])
        #expect(ScrollEngine.transformTick(input, scrollConfig: scrollCfg, policy: inactive) == .passThrough)
    }

    @Test("Reverse scroll inverts vertical axis while keeping smooth mode")
    func reverseScrollInvertsVerticalAxis() {
        let scrollCfg = ScrollConfig(smoothScrollEnabled: true, reverseScrollEnabled: true)
        let policy = activePolicy(smooth: true, reverse: true)

        let decision = ScrollEngine.transformTick(ScrollTickInput(rawLineY: -2), scrollConfig: scrollCfg, policy: policy)
        #expect(decision == .enqueueSmooth(deltaY: 2, deltaX: 0, dashFactor: 1.0, isDashActive: false, isHorizontalToggled: false))
    }

    @Test("Reverse scroll without smooth scroll emits direct reversed line scroll")
    func reverseOnlyEmitsDirectLine() {
        let scrollCfg = ScrollConfig(smoothScrollEnabled: false, reverseScrollEnabled: true)
        let policy = activePolicy(smooth: false, reverse: true)

        let decision = ScrollEngine.transformTick(ScrollTickInput(rawLineY: 3), scrollConfig: scrollCfg, policy: policy)
        #expect(decision == .emitDirectLine(deltaY: -3, deltaX: 0, isDashActive: false, isHorizontalToggled: false))
    }

    @Test("Block horizontal swallows pure horizontal ticks and zeroes horizontal component")
    func blockHorizontalBehavior() {
        let scrollCfg = ScrollConfig(smoothScrollEnabled: false, blockHorizontalEnabled: true)
        let policy = activePolicy(smooth: false, blockHorizontal: true)

        let pureHorizontal = ScrollTickInput(rawLineY: 0, rawLineX: 4)
        #expect(ScrollEngine.transformTick(pureHorizontal, scrollConfig: scrollCfg, policy: policy) == .swallowSilently)

        let mixed = ScrollTickInput(rawLineY: -2, rawLineX: 5)
        #expect(ScrollEngine.transformTick(mixed, scrollConfig: scrollCfg, policy: policy) == .emitDirectLine(deltaY: -2, deltaX: 0, isDashActive: false, isHorizontalToggled: false))
    }

    @Test("Horizontal Toggle key (Shift) converts vertical scroll into horizontal scroll even when blockHorizontal is on")
    func horizontalToggleConvertsVerticalToHorizontal() {
        let scrollCfg = ScrollConfig(
            smoothScrollEnabled: true,
            reverseHorizontalEnabled: false,
            blockHorizontalEnabled: true,
            horizontalToggleKey: .shift
        )
        let policy = activePolicy(smooth: true, reverseHorizontal: false, blockHorizontal: true)

        let decision = ScrollEngine.transformTick(
            ScrollTickInput(rawLineY: -3, modifiers: [.shift]),
            scrollConfig: scrollCfg,
            policy: policy
        )
        #expect(decision == .enqueueSmooth(deltaY: 0, deltaX: -3, dashFactor: 1.0, isDashActive: false, isHorizontalToggled: true))
    }

    @Test("Dash hotkey (Option) applies dashMultiplier to smooth and direct scroll")
    func dashHotkeyAppliesMultiplier() {
        let scrollCfg = ScrollConfig(smoothScrollEnabled: true, dashKey: .option, dashMultiplier: 4.0)
        let smoothPolicy = activePolicy(smooth: true)
        let smoothDecision = ScrollEngine.transformTick(
            ScrollTickInput(rawLineY: -2, modifiers: [.option]),
            scrollConfig: scrollCfg,
            policy: smoothPolicy
        )
        #expect(smoothDecision == .enqueueSmooth(deltaY: -2, deltaX: 0, dashFactor: 4.0, isDashActive: true, isHorizontalToggled: false))

        let directPolicy = activePolicy(smooth: false, reverse: true)
        let directDecision = ScrollEngine.transformTick(
            ScrollTickInput(rawLineY: 2, modifiers: [.option]),
            scrollConfig: scrollCfg,
            policy: directPolicy
        )
        #expect(directDecision == .emitDirectLine(deltaY: -8, deltaX: 0, isDashActive: true, isHorizontalToggled: false))
    }

    @Test("Block smooth hotkey (Control) temporarily bypasses smooth scroll")
    func blockSmoothKeyBypassesSmoothing() {
        let scrollCfg = ScrollConfig(smoothScrollEnabled: true, reverseScrollEnabled: true, blockSmoothKey: .control)
        let policy = activePolicy(smooth: true, reverse: true)

        let decision = ScrollEngine.transformTick(
            ScrollTickInput(rawLineY: -2, modifiers: [.control]),
            scrollConfig: scrollCfg,
            policy: policy
        )
        #expect(decision == .emitDirectLine(deltaY: 2, deltaX: 0, isDashActive: false, isHorizontalToggled: false))
    }

    @Test("Smoothing step converges monotonically without overshoot and respects duration")
    func smoothingStepPhysicsAndConvergence() {
        let fast = ScrollEngine.computeSmoothingStep(remaining: 100.0, duration: 0.8)
        let slow = ScrollEngine.computeSmoothingStep(remaining: 100.0, duration: 4.0)
        #expect(fast.emit > slow.emit)
        #expect(fast.emit + fast.nextRemaining == 100.0)
        #expect(slow.emit + slow.nextRemaining == 100.0)

        // Simülasyon: -120 px hedefi sonlu karede 0'a ulaşmalı ve işaret değiştirmemeli.
        var remaining = -120.0
        var totalEmitted = 0.0
        var frames = 0
        while remaining != 0 && frames < 300 {
            let step = ScrollEngine.computeSmoothingStep(remaining: remaining, duration: 2.2)
            #expect(step.emit <= 0.0)
            totalEmitted += step.emit
            remaining = step.nextRemaining
            frames += 1
        }
        #expect(remaining == 0.0)
        #expect(frames > 10 && frames < 200)
        #expect(abs(totalEmitted - (-120.0)) < 0.4)
    }

    @Test("ScrollModifierKey matches expected ModifierFlags")
    func scrollModifierKeyMatching() {
        #expect(ScrollModifierKey.none.isActive(in: .allSupported) == false)
        #expect(ScrollModifierKey.shift.isActive(in: [.shift]) == true)
        #expect(ScrollModifierKey.option.isActive(in: [.option, .command]) == true)
        #expect(ScrollModifierKey.control.isActive(in: [.shift]) == false)
        #expect(ScrollModifierKey.command.isActive(in: [.command]) == true)
    }

    @Test("Residual accumulation conserves integer-quantized scroll distance across 60Hz and 120Hz")
    func integerQuantizedDistanceConservation() {
        for hz in [60, 120] {
            for target in [10.0, 35.0, 120.0] {
                for duration in [0.8, 2.2, 5.0] {
                    var remaining = target
                    var residual = 0.0
                    var emittedInt = 0
                    var frames = 0
                    while frames < 600 {
                        let step = ScrollEngine.computeSmoothingStep(remaining: remaining, duration: duration, refreshRateHz: hz)
                        remaining = step.nextRemaining
                        let total = residual + step.emit
                        let intStep = Int(total.rounded())
                        if step.emit == 0 {
                            emittedInt += intStep
                            break
                        }
                        emittedInt += intStep
                        residual = total - Double(intStep)
                        frames += 1
                    }
                    #expect(abs(Double(emittedInt) - target) <= 1.0)
                }
            }
        }
    }
}
