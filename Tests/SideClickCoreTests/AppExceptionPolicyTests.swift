import SideClickCore
import Testing

@Suite("AppException & EffectiveAppPolicy Tests")
struct AppExceptionPolicyTests {
    @Test("Paused config disables all scrolling and button remapping regardless of mode")
    func pausedConfigDisablesEverything() {
        let ex = AppException(
            bundleIdentifier: "com.apple.Safari",
            appName: "Safari",
            smoothScrollEnabled: true,
            reverseScrollEnabled: true,
            buttonRemappingEnabled: true
        )

        for mode in ExceptionListMode.allCases {
            let config = AppConfig(
                isPaused: true,
                scroll: ScrollConfig(smoothScrollEnabled: true, reverseScrollEnabled: true, reverseHorizontalEnabled: true, blockHorizontalEnabled: true),
                exceptions: ExceptionConfig(mode: mode, apps: [ex])
            )
            let policy = EffectiveAppPolicy.resolve(bundleIdentifier: "com.apple.Safari", config: config)
            #expect(policy.buttonRemappingEnabled == false)
            #expect(policy.smoothScrollEnabled == false)
            #expect(policy.reverseScrollEnabled == false)
            #expect(policy.reverseHorizontalEnabled == false)
            #expect(policy.blockHorizontalEnabled == false)
        }
    }

    @Test("Blacklist mode applies custom per-app physics and flags only to listed app")
    func blacklistCustomPhysicsAndFlags() {
        let figma = AppException(
            bundleIdentifier: "com.figma.Desktop",
            appName: "Figma",
            smoothScrollEnabled: false,
            reverseScrollEnabled: false,
            buttonRemappingEnabled: true,
            customStep: 20.0,
            customSpeed: 2.0,
            customDuration: 1.1
        )
        let config = AppConfig(
            isPaused: false,
            scroll: ScrollConfig(smoothScrollEnabled: true, reverseScrollEnabled: true, reverseHorizontalEnabled: true, step: 40.0, speed: 5.0, duration: 2.5),
            exceptions: ExceptionConfig(mode: .blacklist, apps: [figma])
        )

        let figmaPolicy = EffectiveAppPolicy.resolve(bundleIdentifier: "com.figma.Desktop", config: config)
        #expect(figmaPolicy.matchedExceptionName == "Figma")
        #expect(figmaPolicy.smoothScrollEnabled == false)
        #expect(figmaPolicy.reverseScrollEnabled == false)
        #expect(figmaPolicy.reverseHorizontalEnabled == false)
        #expect(figmaPolicy.buttonRemappingEnabled == true)
        #expect(figmaPolicy.step == 20.0)
        #expect(figmaPolicy.speed == 2.0)
        #expect(figmaPolicy.duration == 1.1)

        let chromePolicy = EffectiveAppPolicy.resolve(bundleIdentifier: "com.google.Chrome", config: config)
        #expect(chromePolicy.matchedExceptionName == nil)
        #expect(chromePolicy.smoothScrollEnabled == true)
        #expect(chromePolicy.reverseScrollEnabled == true)
        #expect(chromePolicy.reverseHorizontalEnabled == true)
        #expect(chromePolicy.buttonRemappingEnabled == true)
        #expect(chromePolicy.step == 40.0)
        #expect(chromePolicy.speed == 5.0)
        #expect(chromePolicy.duration == 2.5)
    }

    @Test("Whitelist mode activates only listed apps and leaves others untouched")
    func whitelistRestrictsToListedApps() {
        let safari = AppException(
            bundleIdentifier: "com.apple.Safari",
            appName: "Safari",
            smoothScrollEnabled: true,
            reverseScrollEnabled: true,
            buttonRemappingEnabled: true
        )
        let config = AppConfig(
            isPaused: false,
            scroll: ScrollConfig(smoothScrollEnabled: true, reverseScrollEnabled: true),
            exceptions: ExceptionConfig(mode: .whitelist, apps: [safari])
        )

        let safariPolicy = EffectiveAppPolicy.resolve(bundleIdentifier: "com.apple.Safari", config: config)
        #expect(safariPolicy.matchedExceptionName == "Safari")
        #expect(safariPolicy.smoothScrollEnabled == true)
        #expect(safariPolicy.reverseScrollEnabled == true)
        #expect(safariPolicy.buttonRemappingEnabled == true)

        let finderPolicy = EffectiveAppPolicy.resolve(bundleIdentifier: "com.apple.finder", config: config)
        #expect(finderPolicy.matchedExceptionName == nil)
        #expect(finderPolicy.smoothScrollEnabled == false)
        #expect(finderPolicy.reverseScrollEnabled == false)
        #expect(finderPolicy.buttonRemappingEnabled == false)
    }
}
