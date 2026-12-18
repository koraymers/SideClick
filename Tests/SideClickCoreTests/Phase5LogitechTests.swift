import Carbon.HIToolbox
import Foundation
import SideClickCore
import Testing

@Suite("Phase 5: Optional Logitech Hardware Support (US-11.1 – US-11.4)")
struct Phase5LogitechTests {
    // MARK: - 1. Defaults OFF & Codable Resilience (US-11.1, US-11.4)

    @Test("LogitechOptionalConfig defaults strictly OFF and survives Codable round-trips")
    func logitechOptionalConfigDefaultsOffAndCodable() throws {
        let defaults = LogitechOptionalConfig()
        #expect(defaults.isEnabled == false)
        #expect(defaults.thumbWheelEnabled == false)
        #expect(defaults.thumbWheelLeftAction == nil)
        #expect(defaults.thumbWheelRightAction == nil)
        #expect(defaults.gestureButtonEnabled == false)
        #expect(defaults.gestureButtonAction == nil)
        #expect(defaults.restoreAfterWakeEnabled == true)
        #expect(defaults.bleKeyboardCompatEnabled == false)
        #expect(defaults.bleCompatButtonActions.isEmpty)
        #expect(defaults.bannerDismissed == false)
        #expect(LogitechOptionalConfig.defaults == defaults)

        // Decoding empty JSON safely preserves OFF-by-default invariants
        let decodedEmpty = try JSONDecoder().decode(LogitechOptionalConfig.self, from: Data("{}".utf8))
        #expect(decodedEmpty == defaults)
        #expect(decodedEmpty.isEnabled == false)
        #expect(decodedEmpty.thumbWheelEnabled == false)
        #expect(decodedEmpty.gestureButtonEnabled == false)
        #expect(decodedEmpty.bleKeyboardCompatEnabled == false)

        // Full populated Codable round-trip preserves all fields and drops non-positive usage codes
        let custom = LogitechOptionalConfig(
            isEnabled: true,
            thumbWheelEnabled: true,
            thumbWheelLeftAction: .systemAction(.spaceLeft),
            thumbWheelRightAction: .systemAction(.spaceRight),
            gestureButtonEnabled: true,
            gestureButtonAction: .systemAction(.missionControl),
            restoreAfterWakeEnabled: true,
            bleKeyboardCompatEnabled: true,
            bleCompatButtonActions: [
                0: .systemAction(.copy),
                -3: .systemAction(.paste),
                0x00C3: .keyCombo(KeyCombo(keyCode: UInt16(kVK_ANSI_Tab), modifiers: [.command]))
            ],
            bannerDismissed: true
        )
        #expect(custom.bleCompatButtonActions.count == 1)
        #expect(custom.bleCompatButtonActions[0x00C3] != nil)

        let encoded = try JSONEncoder().encode(custom)
        let decoded = try JSONDecoder().decode(LogitechOptionalConfig.self, from: encoded)
        #expect(decoded == custom)
    }

    // MARK: - 2. Logitech Detection & Opt-In Banner Visibility (US-11.1)

    @Test("LogitechDeviceDetector identifies models and shows banner ONLY for Logitech (0x046D) when OFF and not dismissed")
    func logitechDeviceDetectionAndBannerVisibility() {
        #expect(LogitechDeviceDetector.logitechVendorID == 0x046D)

        let appleTrackpad = DeviceIdentity(
            vendorID: 0x05AC,
            productID: 0x0340,
            productName: "Apple Internal Keyboard / Trackpad",
            category: .trackpad
        )
        let razerMouse = DeviceIdentity(
            vendorID: 0x1532,
            productID: 0x0084,
            productName: "Razer DeathAdder V2",
            category: .externalMouse
        )
        let mxMaster3 = DeviceIdentity(
            vendorID: 0x046D,
            productID: 0xB023,
            productName: "MX Master 3",
            category: .externalMouse
        )
        let mxMaster3S = DeviceIdentity(
            vendorID: 0x046D,
            productID: 0xB034,
            productName: "MX Master 3S",
            category: .externalMouse
        )
        let mxAnywhere3 = DeviceIdentity(
            vendorID: 0x046D,
            productID: 0xB025,
            productName: "MX Anywhere 3",
            category: .externalMouse
        )
        let mxAnywhere3S = DeviceIdentity(
            vendorID: 0x046D,
            productID: 0xB037,
            productName: "MX Anywhere 3S",
            category: .externalMouse
        )
        let m720 = DeviceIdentity(
            vendorID: 0x046D,
            productID: 0xB015,
            productName: "M720 Triathlon",
            category: .externalMouse
        )
        let genericLogi = DeviceIdentity(
            vendorID: 0x046D,
            productID: 0xC077,
            productName: "Logitech B100 Optical Mouse",
            category: .externalMouse
        )

        #expect(LogitechDeviceDetector.isLogitechDevice(appleTrackpad) == false)
        #expect(LogitechDeviceDetector.isLogitechDevice(razerMouse) == false)
        #expect(LogitechDeviceDetector.isLogitechDevice(mxMaster3) == true)
        #expect(LogitechDeviceDetector.isLogitechDevice(m720) == true)

        #expect(LogitechDeviceDetector.identifyModel(for: razerMouse) == nil)
        #expect(LogitechDeviceDetector.identifyModel(for: mxMaster3) == .mxMaster3)
        #expect(LogitechDeviceDetector.identifyModel(for: mxMaster3S) == .mxMaster3S)
        #expect(LogitechDeviceDetector.identifyModel(for: mxAnywhere3) == .mxAnywhere3)
        #expect(LogitechDeviceDetector.identifyModel(for: mxAnywhere3S) == .mxAnywhere3S)
        #expect(LogitechDeviceDetector.identifyModel(for: m720) == .m720Triathlon)
        #expect(LogitechDeviceDetector.identifyModel(for: genericLogi) == .genericLogitech)

        // Model capability metadata
        #expect(LogitechKnownModel.mxMaster3.supportsThumbWheel == true)
        #expect(LogitechKnownModel.mxMaster3S.supportsThumbWheel == true)
        #expect(LogitechKnownModel.mxAnywhere3.supportsThumbWheel == false)
        #expect(LogitechKnownModel.m720Triathlon.benefitsFromBluetoothCompat == true)
        #expect(LogitechKnownModel.mxMaster3.benefitsFromBluetoothCompat == false)

        let defaultConfig = LogitechOptionalConfig()

        // No devices -> hidden
        let emptyBanner = LogitechDeviceDetector.evaluateBanner(devices: [], config: defaultConfig)
        #expect(emptyBanner.shouldShowBanner == false)
        #expect(emptyBanner.detectedModelName.isEmpty)

        // Non-Logitech mice only -> hidden
        let nonLogitechBanner = LogitechDeviceDetector.evaluateBanner(
            devices: [appleTrackpad, razerMouse],
            config: defaultConfig
        )
        #expect(nonLogitechBanner.shouldShowBanner == false)
        #expect(nonLogitechBanner.detectedModelName.isEmpty)

        // Logitech present + OFF + not dismissed -> SHOWN
        let shownBanner = LogitechDeviceDetector.evaluateBanner(
            devices: [appleTrackpad, mxMaster3S],
            config: defaultConfig
        )
        #expect(shownBanner.shouldShowBanner == true)
        #expect(shownBanner.detectedModelName == "Logitech MX Master 3S")
        #expect(shownBanner.detectedModel == .mxMaster3S)

        // Logitech present + already enabled -> HIDDEN
        let enabledBanner = LogitechDeviceDetector.evaluateBanner(
            devices: [mxMaster3S],
            config: LogitechOptionalConfig(isEnabled: true)
        )
        #expect(enabledBanner.shouldShowBanner == false)

        // Logitech present + banner dismissed -> HIDDEN
        let dismissedBanner = LogitechDeviceDetector.evaluateBanner(
            devices: [m720],
            config: LogitechOptionalConfig(isEnabled: false, bannerDismissed: true)
        )
        #expect(dismissedBanner.shouldShowBanner == false)
    }

    // MARK: - 3. Strict Isolation When Disabled (US-11.1, US-11.3)

    @Test("LogitechOptionalController performs zero routing and zero HID/wake traffic when disabled")
    func controllerZeroTrafficWhenDisabled() {
        #expect(LogitechOptionalController.touchesContinuousKeyboardEventTapMask == false)

        let wakeHookCounter = LockedCounter()
        // Even if sub-toggles and actions are populated, isEnabled == false MUST keep everything completely inert.
        let disabledConfig = LogitechOptionalConfig(
            isEnabled: false,
            thumbWheelEnabled: true,
            thumbWheelLeftAction: .systemAction(.spaceLeft),
            thumbWheelRightAction: .systemAction(.spaceRight),
            gestureButtonEnabled: true,
            gestureButtonAction: .systemAction(.missionControl),
            restoreAfterWakeEnabled: true,
            bleKeyboardCompatEnabled: true,
            bleCompatButtonActions: [0x00C3: .systemAction(.showDesktop)]
        )
        let controller = LogitechOptionalController(config: disabledConfig) {
            wakeHookCounter.increment()
        }

        #expect(controller.isModuleActive == false)
        #expect(controller.isHIDSessionActive == false)
        #expect(controller.routeEvent(.thumbWheel(delta: -1)) == nil)
        #expect(controller.routeEvent(.thumbWheel(delta: 2)) == nil)
        #expect(controller.routeEvent(.gestureButtonDown) == nil)
        #expect(controller.routeEvent(.gestureButtonUp) == nil)
        #expect(controller.routeEvent(.bleCompatibilityButton(usageCode: 0x00C3)) == nil)
        #expect(controller.isGestureButtonPressed == false)

        #expect(controller.handleSystemWake() == false)
        #expect(controller.handleDeviceReconnected() == false)
        #expect(controller.wakeRestoreCount == 0)
        #expect(controller.hidTrafficCount == 0)
        #expect(wakeHookCounter.value == 0)
    }

    // MARK: - 4. Enabled Routing: Thumb Wheel, Gesture Button, M720 BLE Compat & Wake Restore (US-11.2, US-11.3, US-11.4)

    @Test("LogitechOptionalController routes thumb wheel, gesture button, M720 Bluetooth compat, and records wake restore")
    func controllerRoutingAndWakeRestoreWhenEnabled() {
        let wakeHookCounter = LockedCounter()
        let leftAction = ShortcutAction.systemAction(.spaceLeft)
        let rightAction = ShortcutAction.systemAction(.spaceRight)
        let gestureAction = ShortcutAction.systemAction(.missionControl)
        let bleSpecificAction = ShortcutAction.systemAction(.appExpose)

        let enabledConfig = LogitechOptionalConfig(
            isEnabled: true,
            thumbWheelEnabled: true,
            thumbWheelLeftAction: leftAction,
            thumbWheelRightAction: rightAction,
            gestureButtonEnabled: true,
            gestureButtonAction: gestureAction,
            restoreAfterWakeEnabled: true,
            bleKeyboardCompatEnabled: true,
            bleCompatButtonActions: [0x00C3: bleSpecificAction]
        )

        let controller = LogitechOptionalController(config: enabledConfig) {
            wakeHookCounter.increment()
        }

        #expect(controller.isModuleActive == true)
        #expect(controller.isHIDSessionActive == true)

        // Thumb wheel routing
        #expect(controller.routeEvent(.thumbWheel(delta: -3)) == leftAction)
        #expect(controller.routeEvent(.thumbWheel(delta: 1)) == rightAction)
        #expect(controller.routeEvent(.thumbWheel(delta: 0)) == nil)

        // Gesture button down/up routing
        #expect(controller.routeEvent(.gestureButtonDown) == gestureAction)
        #expect(controller.isGestureButtonPressed == true)
        #expect(controller.routeEvent(.gestureButtonUp) == nil)
        #expect(controller.isGestureButtonPressed == false)

        // M720 Bluetooth multi-device compatibility routing (US-11.4)
        #expect(controller.routeEvent(.bleCompatibilityButton(usageCode: 0x00C3)) == bleSpecificAction)
        // Unlisted positive usage code falls back cleanly to gestureButtonAction
        #expect(controller.routeEvent(.bleCompatibilityButton(usageCode: 0x0050)) == gestureAction)
        // Non-positive usage codes are safely ignored
        #expect(controller.routeEvent(.bleCompatibilityButton(usageCode: 0)) == nil)
        #expect(controller.routeEvent(.bleCompatibilityButton(usageCode: -1)) == nil)

        // Sub-feature toggles independently gate routing
        var subToggledOff = enabledConfig
        subToggledOff.thumbWheelEnabled = false
        subToggledOff.gestureButtonEnabled = false
        subToggledOff.bleKeyboardCompatEnabled = false
        controller.updateConfig(subToggledOff)
        #expect(controller.routeEvent(.thumbWheel(delta: -1)) == nil)
        #expect(controller.routeEvent(.thumbWheel(delta: 1)) == nil)
        #expect(controller.routeEvent(.gestureButtonDown) == nil)
        #expect(controller.routeEvent(.bleCompatibilityButton(usageCode: 0x00C3)) == nil)

        // Restore after wake (US-11.3)
        controller.updateConfig(enabledConfig)
        _ = controller.routeEvent(.gestureButtonDown)
        #expect(controller.isGestureButtonPressed == true)

        #expect(controller.handleSystemWake() == true)
        #expect(controller.wakeRestoreCount == 1)
        #expect(controller.hidTrafficCount == 1)
        #expect(wakeHookCounter.value == 1)
        #expect(controller.isGestureButtonPressed == false)

        #expect(controller.handleDeviceReconnected() == true)
        #expect(controller.wakeRestoreCount == 2)
        #expect(controller.hidTrafficCount == 2)
        #expect(wakeHookCounter.value == 2)

        // Respects restoreAfterWakeEnabled == false
        var noWakeRestore = enabledConfig
        noWakeRestore.restoreAfterWakeEnabled = false
        controller.updateConfig(noWakeRestore)
        #expect(controller.handleSystemWake() == false)
        #expect(controller.wakeRestoreCount == 2)
        #expect(wakeHookCounter.value == 2)

        // Reset to defaults turns module OFF completely
        controller.resetToDefaults()
        #expect(controller.config == LogitechOptionalConfig.defaults)
        #expect(controller.isModuleActive == false)
        #expect(controller.isHIDSessionActive == false)
        #expect(controller.routeEvent(.thumbWheel(delta: 1)) == nil)
        #expect(controller.handleSystemWake() == false)
    }

    // MARK: - 5. 8-Language Jargon-Free Localization Guard

    @Test("LogitechStrings covers all 8 languages with non-empty, strictly jargon-free copy")
    func logitechStringsEightLanguageJargonFreeCheck() {
        #expect(AppLanguage.allCases.count == 8)

        // Verify banned jargon detector catches all required technical terms
        let requiredForbiddenTerms = ["HID++", "VID", "PID", "IOHIDManager", "BLE", "CGEvent", "event tap", "bundle ID", "delta"]
        for term in requiredForbiddenTerms {
            #expect(
                LogitechStrings.containsBannedJargon("Sample copy mentioning \(term) inside"),
                "Expected jargon guard to flag '\(term)'"
            )
        }
        #expect(!LogitechStrings.containsBannedJargon("Enhanced Logitech Mouse Support"))
        #expect(!LogitechStrings.containsBannedJargon("Bluetooth Multi-Device Compatibility (M720 & Similar)"))

        // Verify every key in every supported language is non-empty and jargon-free
        let strictCaseSensitiveSubstrings = ["HID++", "VID", "PID", "BLE", "CGEvent", "IOHIDManager"]
        for key in LogitechStringKey.allCases {
            for lang in AppLanguage.allCases {
                let value = LogitechStrings.text(key, language: lang)
                let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                #expect(!trimmed.isEmpty, "Missing LogitechStringKey.\(key.rawValue) for \(lang.rawValue)")
                #expect(
                    !LogitechStrings.containsBannedJargon(trimmed),
                    "Banned jargon found in LogitechStringKey.\(key.rawValue) (\(lang.rawValue)): \(trimmed)"
                )
                for forbidden in strictCaseSensitiveSubstrings {
                    #expect(
                        !trimmed.contains(forbidden),
                        "Forbidden token '\(forbidden)' found in LogitechStringKey.\(key.rawValue) (\(lang.rawValue)): \(trimmed)"
                    )
                }
            }
        }

        // Verify expected friendly English UI labels
        #expect(LogitechStrings.text(.sectionTitle, language: .english) == "Enhanced Logitech Mouse Support")
        #expect(LogitechStrings.text(.bannerTitle, language: .english) == "Logitech Mouse Detected")
        #expect(LogitechStrings.text(.enableEnhancedControls, language: .english) == "Enable Enhanced Controls")
        #expect(LogitechStrings.text(.thumbWheelTitle, language: .english) == "Thumb Wheel")
        #expect(LogitechStrings.text(.gestureButtonTitle, language: .english) == "Gesture Button")
        #expect(LogitechStrings.text(.restoreAfterWakeToggle, language: .english) == "Restore Mouse Controls After Sleep")
        #expect(
            LogitechStrings.text(.bluetoothMultiDeviceCompatToggle, language: .english)
                == "Bluetooth Multi-Device Compatibility (M720 & Similar)"
        )
        #expect(LogitechStrings.text(.resetToDefaults, language: .english) == "Reset to Defaults")

        // Verify all known model display names across all 8 languages are non-empty and jargon-free
        for model in LogitechKnownModel.allCases {
            for lang in AppLanguage.allCases {
                let name = model.localizedDisplayName(language: lang)
                #expect(!name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                #expect(!LogitechStrings.containsBannedJargon(name))
            }
        }
    }
}

private final class LockedCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0

    var value: Int {
        lock.lock()
        let current = count
        lock.unlock()
        return current
    }

    func increment() {
        lock.lock()
        count += 1
        lock.unlock()
    }
}
