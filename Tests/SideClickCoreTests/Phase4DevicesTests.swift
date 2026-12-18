import Carbon.HIToolbox
import Foundation
import SideClickCore
import Testing

@Suite("Phase 4: Device Profiles & Per-Device Scroll Direction (US-8.1, US-8.2)")
struct Phase4DevicesTests {
    // MARK: - 1. Defaults OFF & Single-Mouse Clean State (US-8.1)

    @Test("DeviceProfilesConfig defaults OFF with empty profiles and hides single-mouse clutter")
    func deviceProfilesConfigDefaultsOffAndClutterHiding() throws {
        let config = DeviceProfilesConfig()
        #expect(config.isEnabled == false)
        #expect(config.profiles.isEmpty)
        #expect(config.hasCustomDeviceProfiles == false)
        #expect(config.shouldHideProfileClutter == true)
        #expect(config.shouldHideProfileClutter(connectedExternalMouseCount: 0) == true)
        #expect(config.shouldHideProfileClutter(connectedExternalMouseCount: 1) == true)
        #expect(config.shouldHideProfileClutter(connectedExternalMouseCount: 2) == false)

        // Trackpad + 1 external mouse still hides clutter when no custom profiles exist
        let singleMouseDevices = [
            DeviceIdentity(
                vendorID: 0x05AC,
                productID: 0x0340,
                productName: "Apple Internal Keyboard / Trackpad",
                category: .trackpad
            ),
            DeviceIdentity(
                vendorID: 0x046D,
                productID: 0xB023,
                productName: "MX Master 3",
                category: .externalMouse
            )
        ]
        #expect(config.shouldHideProfileClutter(connectedDevices: singleMouseDevices) == true)

        // Two external mice reveals multi-device controls automatically
        let dualMouseDevices = singleMouseDevices + [
            DeviceIdentity(
                vendorID: 0x1532,
                productID: 0x0084,
                productName: "Razer DeathAdder V2",
                category: .externalMouse
            )
        ]
        #expect(config.shouldHideProfileClutter(connectedDevices: dualMouseDevices) == false)

        // Adding a custom device profile reveals device controls even with 1 mouse
        let customProfile = DeviceProfile(
            deviceKey: DeviceIdentity.makeDeviceKey(vendorID: 0x046D, productID: 0xB023, productName: "MX Master 3"),
            displayName: "MX Master 3",
            category: .externalMouse,
            reverseVerticalScroll: true,
            buttonOverrides: [3: .custom(.systemAction(.copy))]
        )
        let configured = DeviceProfilesConfig(isEnabled: true, profiles: [customProfile])
        #expect(configured.hasCustomDeviceProfiles == true)
        #expect(configured.shouldHideProfileClutter == false)
        #expect(configured.shouldHideProfileClutter(connectedDevices: singleMouseDevices) == false)

        // Codable round-trip preserves settings and safely drops non-remappable buttons (0, 1)
        let encoded = try JSONEncoder().encode(configured)
        let decoded = try JSONDecoder().decode(DeviceProfilesConfig.self, from: encoded)
        #expect(decoded == configured)

        // Empty JSON object decodes safely with isEnabled == false
        let emptyDecoded = try JSONDecoder().decode(DeviceProfilesConfig.self, from: Data("{}".utf8))
        #expect(emptyDecoded.isEnabled == false)
        #expect(emptyDecoded.profiles.isEmpty)
    }

    // MARK: - 2. Strict App > Device > Global Button Precedence (US-8.1)

    @Test("DevicePrecedenceResolver enforces strict App > Device > Global precedence and .disabled suppression")
    func strictAppDeviceGlobalPrecedence() {
        let globalMappings: [ButtonMapping] = [
            ButtonMapping(trigger: MouseTrigger(buttonNumber: 0), action: .systemAction(.copy)),
            ButtonMapping(trigger: MouseTrigger(buttonNumber: 1), action: .systemAction(.paste)),
            ButtonMapping(trigger: MouseTrigger(buttonNumber: 2), action: .systemAction(.missionControl)),
            ButtonMapping(trigger: MouseTrigger(buttonNumber: 3), action: .systemAction(.navigateBack)),
            ButtonMapping(trigger: MouseTrigger(buttonNumber: 4), action: .systemAction(.navigateForward)),
            ButtonMapping(trigger: MouseTrigger(buttonNumber: 5), action: .systemAction(.copy)),
            ButtonMapping(trigger: MouseTrigger(buttonNumber: 6), action: .systemAction(.paste)),
            ButtonMapping(trigger: MouseTrigger(buttonNumber: 7), action: .systemAction(.undo)),
            // Modified trigger should not match plain button lookup
            ButtonMapping(trigger: MouseTrigger(buttonNumber: 8, modifiers: [.command]), action: .systemAction(.showDesktop)),
            // Disabled global mapping should be ignored
            ButtonMapping(trigger: MouseTrigger(buttonNumber: 9), action: .systemAction(.redo), isEnabled: false)
        ]

        let deviceProfile = DeviceProfile(
            deviceKey: "046d:b023:mx-master-3",
            displayName: "MX Master 3",
            category: .externalMouse,
            buttonOverrides: [
                2: .custom(.systemAction(.showDesktop)),
                3: .custom(.systemAction(.spaceLeft)),
                4: .custom(.systemAction(.spaceRight)),
                5: .disabled,
                6: .inheritGlobal,
                7: .disabled
            ]
        )

        let appProfile = AppButtonProfile(
            bundleIdentifier: "com.figma.Desktop",
            displayName: "Figma",
            buttonOverrides: [
                // App custom beats Device custom beats Global
                2: .custom(.systemAction(.zoomReset)),
                // App .disabled blocks Device custom and Global
                3: .disabled,
                // App .inheritGlobal falls through to Device custom
                4: .inheritGlobal,
                // App .inheritGlobal falls through to Device .disabled (blocks Global)
                5: .inheritGlobal,
                // App .inheritGlobal falls through to Device .inheritGlobal then Global
                6: .inheritGlobal,
                // App .custom overrides Device .disabled
                7: .custom(.systemAction(.redo))
            ]
        )

        // Left (0) & right (1) clicks are always protected
        #expect(
            DevicePrecedenceResolver.resolveButtonAction(
                buttonNumber: 0,
                appProfile: appProfile,
                deviceProfile: deviceProfile,
                globalMappings: globalMappings
            ) == nil
        )
        #expect(
            DevicePrecedenceResolver.resolveButtonAction(
                buttonNumber: 1,
                appProfile: appProfile,
                deviceProfile: deviceProfile,
                globalMappings: globalMappings
            ) == nil
        )

        // Button 2: App custom (.zoomReset) beats Device custom (.showDesktop) beats Global (.missionControl)
        #expect(
            DevicePrecedenceResolver.resolveButtonAction(
                buttonNumber: 2,
                appProfile: appProfile,
                deviceProfile: deviceProfile,
                globalMappings: globalMappings
            ) == .systemAction(.zoomReset)
        )

        // Without App profile, Button 2 resolves to Device custom (.showDesktop) beating Global (.missionControl)
        #expect(
            DevicePrecedenceResolver.resolveButtonAction(
                buttonNumber: 2,
                appProfile: nil,
                deviceProfile: deviceProfile,
                globalMappings: globalMappings
            ) == .systemAction(.showDesktop)
        )

        // Without App or Device profile, Button 2 resolves to Global (.missionControl)
        #expect(
            DevicePrecedenceResolver.resolveButtonAction(
                buttonNumber: 2,
                appProfile: nil,
                deviceProfile: nil,
                globalMappings: globalMappings
            ) == .systemAction(.missionControl)
        )

        // Button 3: App .disabled blocks Device custom (.spaceLeft) and Global (.navigateBack)
        #expect(
            DevicePrecedenceResolver.resolveButtonAction(
                buttonNumber: 3,
                appProfile: appProfile,
                deviceProfile: deviceProfile,
                globalMappings: globalMappings
            ) == nil
        )

        // Button 4: App .inheritGlobal falls through to Device custom (.spaceRight)
        #expect(
            DevicePrecedenceResolver.resolveButtonAction(
                buttonNumber: 4,
                appProfile: appProfile,
                deviceProfile: deviceProfile,
                globalMappings: globalMappings
            ) == .systemAction(.spaceRight)
        )

        // Button 5: App .inheritGlobal falls through to Device .disabled, blocking Global (.copy)
        #expect(
            DevicePrecedenceResolver.resolveButtonAction(
                buttonNumber: 5,
                appProfile: appProfile,
                deviceProfile: deviceProfile,
                globalMappings: globalMappings
            ) == nil
        )
        #expect(
            DevicePrecedenceResolver.resolveButtonAction(
                buttonNumber: 5,
                appProfile: nil,
                deviceProfile: deviceProfile,
                globalMappings: globalMappings
            ) == nil
        )

        // Button 6: App .inheritGlobal -> Device .inheritGlobal -> Global (.paste)
        #expect(
            DevicePrecedenceResolver.resolveButtonAction(
                buttonNumber: 6,
                appProfile: appProfile,
                deviceProfile: deviceProfile,
                globalMappings: globalMappings
            ) == .systemAction(.paste)
        )

        // Button 7: App .custom (.redo) beats Device .disabled
        #expect(
            DevicePrecedenceResolver.resolveButtonAction(
                buttonNumber: 7,
                appProfile: appProfile,
                deviceProfile: deviceProfile,
                globalMappings: globalMappings
            ) == .systemAction(.redo)
        )

        // Modified & disabled global mappings do not match plain lookup
        #expect(
            DevicePrecedenceResolver.resolveButtonAction(
                buttonNumber: 8,
                appProfile: nil,
                deviceProfile: nil,
                globalMappings: globalMappings
            ) == nil
        )
        #expect(
            DevicePrecedenceResolver.resolveButtonAction(
                buttonNumber: 9,
                appProfile: nil,
                deviceProfile: nil,
                globalMappings: globalMappings
            ) == nil
        )
    }

    // MARK: - 3. Per-Device Scroll Direction for Trackpad & Magic Mouse (US-8.2)

    @Test("US-8.2 default system rows and Device > Global scroll direction resolution for Trackpad & Magic Mouse")
    func perDeviceScrollDirectionTrackpadAndMagicMouse() {
        let systemRows = DeviceProfilesConfig.defaultSystemDeviceRows(language: .english)
        #expect(systemRows.count == 2)
        #expect(systemRows[0].category == .trackpad)
        #expect(systemRows[0].deviceKey == DeviceIdentity.builtInTrackpadKey)
        #expect(systemRows[0].reverseVerticalScroll == nil)
        #expect(systemRows[0].reverseHorizontalScroll == nil)
        #expect(systemRows[1].category == .magicMouse)
        #expect(systemRows[1].deviceKey == DeviceIdentity.appleMagicMouseKey)
        #expect(systemRows[1].reverseVerticalScroll == nil)
        #expect(systemRows[1].reverseHorizontalScroll == nil)

        // Untouched system rows should not trigger multi-device clutter
        let untouchedConfig = DeviceProfilesConfig(isEnabled: true, profiles: systemRows)
        #expect(untouchedConfig.hasCustomDeviceProfiles == false)
        #expect(untouchedConfig.shouldHideProfileClutter == true)

        let globalScroll = ScrollConfig(
            reverseScrollEnabled: true,
            reverseHorizontalEnabled: false
        )

        // Inheriting global when deviceProfile is nil or nil fields
        let inheritedNil = DevicePrecedenceResolver.resolveScrollDirection(
            deviceProfile: nil,
            globalScroll: globalScroll
        )
        #expect(inheritedNil.reverseVertical == true)
        #expect(inheritedNil.reverseHorizontal == false)

        let inheritedDefaultTrackpad = DevicePrecedenceResolver.resolveScrollDirection(
            deviceProfile: systemRows[0],
            globalScroll: globalScroll
        )
        #expect(inheritedDefaultTrackpad.reverseVertical == true)
        #expect(inheritedDefaultTrackpad.reverseHorizontal == false)

        // Built-in Trackpad overrides vertical to false (Natural), inherits horizontal (false)
        var trackpadProfile = systemRows[0]
        trackpadProfile.reverseVerticalScroll = false
        let resolvedTrackpad = DevicePrecedenceResolver.resolveScrollDirection(
            deviceProfile: trackpadProfile,
            globalScroll: globalScroll
        )
        #expect(resolvedTrackpad.reverseVertical == false)
        #expect(resolvedTrackpad.reverseHorizontal == false)

        // Apple Magic Mouse inherits vertical (true) and overrides horizontal to true
        var magicMouseProfile = systemRows[1]
        magicMouseProfile.reverseHorizontalScroll = true
        let resolvedMagicMouse = DevicePrecedenceResolver.resolveScrollDirection(
            deviceProfile: magicMouseProfile,
            globalScroll: globalScroll
        )
        #expect(resolvedMagicMouse.reverseVertical == true)
        #expect(resolvedMagicMouse.reverseHorizontal == true)

        // Both axes explicitly overridden on Magic Mouse
        magicMouseProfile.reverseVerticalScroll = false
        magicMouseProfile.reverseHorizontalScroll = true
        let resolvedBoth = DevicePrecedenceResolver.resolveScrollDirection(
            deviceProfile: magicMouseProfile,
            globalScroll: globalScroll
        )
        #expect(resolvedBoth.reverseVertical == false)
        #expect(resolvedBoth.reverseHorizontal == true)

        // Config profile lookup matches physical Trackpad and Magic Mouse identities via system rows
        let activeConfig = DeviceProfilesConfig(
            isEnabled: true,
            profiles: [trackpadProfile, magicMouseProfile]
        )
        #expect(activeConfig.hasCustomDeviceProfiles == true)

        let physicalTrackpad = DeviceIdentity(
            vendorID: 0x05AC,
            productID: 0x0340,
            productName: "Apple Internal Keyboard / Trackpad",
            category: .trackpad
        )
        let physicalMagicMouse = DeviceIdentity(
            vendorID: 0x004C,
            productID: 0x0269,
            productName: "Magic Mouse",
            category: .magicMouse
        )
        #expect(activeConfig.profile(for: physicalTrackpad) == trackpadProfile)
        #expect(activeConfig.profile(for: physicalMagicMouse) == magicMouseProfile)
    }

    // MARK: - 4. IOHIDDeviceWatcher Classification & Device Keys

    @Test("IOHIDDeviceWatcher.classifyDevice distinguishes Apple Trackpad, Magic Mouse, and external mice")
    func iohidDeviceWatcherClassifyDevice() {
        // Apple Trackpads (built-in & Magic Trackpad)
        #expect(
            IOHIDDeviceWatcher.classifyDevice(
                vendorID: 0x05AC,
                productID: 0x0340,
                productName: "Apple Internal Keyboard / Trackpad"
            ) == .trackpad
        )
        #expect(
            IOHIDDeviceWatcher.classifyDevice(
                vendorID: 0x004C,
                productID: 0x0265,
                productName: "Magic Trackpad"
            ) == .trackpad
        )
        #expect(
            IOHIDDeviceWatcher.classifyDevice(
                vendorID: 0x05AC,
                productID: 0x0265,
                productName: ""
            ) == .trackpad
        )

        // Apple Magic Mouse (Bluetooth SIG 0x004C and USB/Apple 0x05AC)
        #expect(
            IOHIDDeviceWatcher.classifyDevice(
                vendorID: 0x004C,
                productID: 0x0269,
                productName: "Magic Mouse"
            ) == .magicMouse
        )
        #expect(
            IOHIDDeviceWatcher.classifyDevice(
                vendorID: 0x05AC,
                productID: 0x030D,
                productName: "Apple Wireless Mouse"
            ) == .magicMouse
        )
        #expect(
            IOHIDDeviceWatcher.classifyDevice(
                vendorID: 0x004C,
                productID: 0x0323,
                productName: ""
            ) == .magicMouse
        )

        // External Mice (Logitech, Razer, generic)
        #expect(
            IOHIDDeviceWatcher.classifyDevice(
                vendorID: 0x046D,
                productID: 0xB023,
                productName: "MX Master 3"
            ) == .externalMouse
        )
        #expect(
            IOHIDDeviceWatcher.classifyDevice(
                vendorID: 0x1532,
                productID: 0x0084,
                productName: "Razer DeathAdder V2"
            ) == .externalMouse
        )
        #expect(
            IOHIDDeviceWatcher.classifyDevice(
                vendorID: 0x0000,
                productID: 0x0000,
                productName: "USB Optical Mouse"
            ) == .externalMouse
        )

        // Deterministic normalized device keys
        let keyA = DeviceIdentity.makeDeviceKey(vendorID: 0x046D, productID: 0xB023, productName: "  MX   Master 3 ")
        let keyB = DeviceIdentity.makeDeviceKey(vendorID: 0x046D, productID: 0xB023, productName: "mx master 3")
        #expect(keyA == "046d:b023:mx-master-3")
        #expect(keyA == keyB)
    }

    // MARK: - 5. 8-Language Jargon-Free Localization Guard

    @Test("DevicesStrings covers all 8 languages with non-empty, strictly jargon-free copy")
    func devicesStringsEightLanguageJargonFreeCheck() {
        #expect(AppLanguage.allCases.count == 8)

        // Verify banned jargon detector catches all forbidden terms
        for term in DevicesStrings.bannedTechnicalJargon {
            #expect(
                DevicesStrings.containsBannedJargon("Sample text containing \(term) here"),
                "Expected banned jargon detector to catch '\(term)'"
            )
        }
        #expect(!DevicesStrings.containsBannedJargon("Reverse Vertical Scrolling"))

        for key in DevicesStringKey.allCases {
            for lang in AppLanguage.allCases {
                let value = DevicesStrings.text(key, language: lang)
                let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                #expect(!trimmed.isEmpty, "Missing DevicesStringKey.\(key.rawValue) for \(lang.rawValue)")
                #expect(
                    !DevicesStrings.containsBannedJargon(trimmed),
                    "Banned jargon found in DevicesStringKey.\(key.rawValue) (\(lang.rawValue)): \(trimmed)"
                )
            }
        }

        // Verify category labels and default system rows across all 8 languages
        for lang in AppLanguage.allCases {
            for category in InputDeviceCategory.allCases {
                let title = category.localizedTitle(language: lang)
                #expect(!title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                #expect(!DevicesStrings.containsBannedJargon(title))
            }
            let rows = DeviceProfilesConfig.defaultSystemDeviceRows(language: lang)
            #expect(rows.count == 2)
            for row in rows {
                #expect(!row.displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                #expect(!DevicesStrings.containsBannedJargon(row.displayName))
            }
        }
    }
}
