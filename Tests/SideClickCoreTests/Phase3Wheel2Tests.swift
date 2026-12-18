import Foundation
import SideClickCore
import Testing

@Suite("Phase 3 App Wheel 2.0 (US-7.1, US-7.2, US-7.3, US-7.4) Tests")
struct Phase3Wheel2Tests {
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
        "json"
    ]

    private static let bannedTechnicalAcronyms: [String] = [
        "pid",
        "tcc",
        "spi"
    ]

    @Test("AppWheel2Config defaults OFF and empty JSON decodes safely OFF")
    func appWheel2ConfigDefaultsOff() throws {
        let config = AppWheel2Config()
        #expect(config.isEnabled == false)
        #expect(config.globalSlices.isEmpty)
        #expect(config.perAppPalettes.isEmpty)
        #expect(config.resolvedSlices(forBundleId: "com.apple.Safari").isEmpty)

        let decodedEmpty = try JSONDecoder().decode(AppWheel2Config.self, from: Data("{}".utf8))
        #expect(decodedEmpty == AppWheel2Config())
        #expect(decodedEmpty.isEnabled == false)
    }

    @Test("US-7.1: All slice types Codable round-trip and Wheel2URLValidator strictly allows only http/https")
    func sliceTypesCodableAndURLValidation() throws {
        let macroID = UUID()
        let builtInSlice = Wheel2Slice(
            title: "Mission Control",
            symbolName: "rectangle.3.group",
            action: .builtInAction(.missionControl)
        )
        let macroSlice = Wheel2Slice(
            title: "Format & Save",
            symbolName: "bolt.horizontal.circle.fill",
            action: .macro(id: macroID, name: "Format & Save")
        )
        let shortcutSlice = Wheel2Slice(
            title: "Daily Standup",
            symbolName: "square.stack.3d.up.fill",
            action: .macOSShortcut(name: "Daily Standup")
        )
        let webSlice = Wheel2Slice(
            title: "Apple",
            symbolName: "globe",
            action: .webURL("https://apple.com")
        )
        let groupSlice = Wheel2Slice(
            title: "Editing Tools",
            symbolName: "folder.badge.gearshape",
            action: .nestedGroup(children: [
                Wheel2Slice(title: "Copy", action: .builtInAction(.copy)),
                Wheel2Slice(title: "Paste", action: .builtInAction(.paste))
            ])
        )

        let config = AppWheel2Config(
            isEnabled: true,
            globalSlices: [builtInSlice, macroSlice, shortcutSlice, webSlice, groupSlice]
        )

        let encoded = try JSONEncoder().encode(config)
        let decoded = try JSONDecoder().decode(AppWheel2Config.self, from: encoded)
        #expect(decoded == config)

        // Valid http / https URLs accepted
        #expect(Wheel2URLValidator.sanitizedWebURL("https://apple.com")?.absoluteString == "https://apple.com")
        #expect(Wheel2URLValidator.sanitizedWebURL("  HTTPS://apple.com/macos?tab=1#top  ")?.absoluteString == "https://apple.com/macos?tab=1#top")
        #expect(Wheel2URLValidator.sanitizedWebURL("http://example.com/docs")?.absoluteString == "http://example.com/docs")

        // Dangerous or malformed schemes strictly rejected
        let rejectedInputs = [
            "javascript:alert(1)",
            "JAVASCRIPT:alert(document.cookie)",
            "file:///etc/passwd",
            "data:text/html,<script>alert(1)</script>",
            "applescript://com.apple.scripteditor?action=new&script=do+shell+script",
            "ftp://example.com/file.zip",
            "mailto:test@example.com",
            "shortcuts://run-shortcut?name=Evil",
            "https://",
            "http://",
            "https:///no-host",
            "https://apple.com@evil.example",
            "https://apple.com\njavascript:alert(1)",
            "",
            "   ",
            "not a url at all"
        ]

        for candidate in rejectedInputs {
            #expect(
                Wheel2URLValidator.sanitizedWebURL(candidate) == nil,
                "Expected Wheel2URLValidator to reject unsafe/invalid URL: \(candidate)"
            )
        }

        // Unsafe URL slice is stripped by sanitized()
        let badWebSlice = Wheel2Slice(title: "XSS", action: .webURL("javascript:alert(1)"))
        #expect(badWebSlice.sanitized() == nil)

        let fileWebSlice = Wheel2Slice(title: "Passwd", action: .webURL("file:///etc/passwd"))
        #expect(fileWebSlice.sanitized() == nil)

        let dataWebSlice = Wheel2Slice(title: "Data", action: .webURL("data:text/html,<h1>Hi</h1>"))
        #expect(dataWebSlice.sanitized() == nil)

        let mixedConfig = AppWheel2Config(
            isEnabled: true,
            globalSlices: [webSlice, badWebSlice, fileWebSlice, dataWebSlice]
        ).sanitized()
        #expect(mixedConfig.globalSlices == [webSlice])
    }

    @Test("US-7.2: Nested groups allow 2 levels (root -> group -> leaf) and strictly strip 3rd-level groups")
    func nestedGroupMaxTwoLevelsEnforcement() {
        #expect(Wheel2Slice.maxNestingDepth == 2)

        let level3Leaf = Wheel2Slice(title: "Deep Action", action: .builtInAction(.undo))
        let level3Group = Wheel2Slice(
            title: "Forbidden Level 3 Group",
            action: .nestedGroup(children: [level3Leaf])
        )
        let level2Leaf = Wheel2Slice(title: "Allowed Level 2 Leaf", action: .builtInAction(.copy))
        let rootGroup = Wheel2Slice(
            title: "Editing Sub-Wheel",
            action: .nestedGroup(children: [level2Leaf, level3Group])
        )
        let rootLeaf = Wheel2Slice(title: "Spotlight", action: .builtInAction(.spotlight))

        // Direct depth check before sanitization shows depth 3
        #expect(Wheel2Slice.nestingDepth(of: [rootLeaf, rootGroup]) == 3)

        // Direct depth=2 sanitization rejects any nestedGroup
        #expect(level3Group.sanitized(currentDepth: 2) == nil)
        #expect(level2Leaf.sanitized(currentDepth: 2) == level2Leaf)

        // Sanitizing the config preserves root -> group -> leaf and strips level 3 group
        let sanitizedConfig = AppWheel2Config(
            isEnabled: true,
            globalSlices: [rootLeaf, rootGroup]
        ).sanitized()

        #expect(sanitizedConfig.globalSlices.count == 2)
        #expect(sanitizedConfig.globalSlices[0] == rootLeaf)
        if case .nestedGroup(let children) = sanitizedConfig.globalSlices[1].action {
            #expect(children == [level2Leaf])
            #expect(children.allSatisfy { !$0.action.isNestedGroup })
        } else {
            Issue.record("Expected second root slice to remain a nestedGroup")
        }
        #expect(Wheel2Slice.nestingDepth(of: sanitizedConfig.globalSlices) == 2)
    }

    @Test("US-7.3: Per-app wheel palettes resolve App > Global precedence and enforce 16-slice cap")
    func perAppWheelPalettePrecedenceAndCaps() {
        let globalSlice = Wheel2Slice(title: "Global Copy", action: .builtInAction(.copy))
        let safariSlice = Wheel2Slice(title: "New Tab", action: .builtInAction(.newTab))
        let figmaSlice = Wheel2Slice(title: "Zoom Reset", action: .builtInAction(.zoomReset))

        let safariPalette = PerAppWheelPalette(
            bundleIdentifier: "com.apple.Safari",
            displayName: "Safari",
            slices: [safariSlice]
        )
        let figmaPalette = PerAppWheelPalette(
            bundleIdentifier: "com.figma.Desktop",
            displayName: "Figma",
            slices: [figmaSlice]
        )
        let emptyNotesPalette = PerAppWheelPalette(
            bundleIdentifier: "com.apple.Notes",
            displayName: "Notes",
            slices: []
        )

        let config = AppWheel2Config(
            isEnabled: true,
            globalSlices: [globalSlice],
            perAppPalettes: [safariPalette, figmaPalette, emptyNotesPalette]
        )

        // Exact & case-insensitive App match wins over Global
        #expect(config.resolvedSlices(forBundleId: "com.apple.Safari") == [safariSlice])
        #expect(config.resolvedSlices(forBundleId: "COM.APPLE.SAFARI") == [safariSlice])
        #expect(config.resolvedSlices(forBundleId: "com.figma.Desktop") == [figmaSlice])

        // Unconfigured app, nil bundleId, or empty app palette falls back to Global
        #expect(config.resolvedSlices(forBundleId: "com.apple.Terminal") == [globalSlice])
        #expect(config.resolvedSlices(forBundleId: nil) == [globalSlice])
        #expect(config.resolvedSlices(forBundleId: "com.apple.Notes") == [globalSlice])

        // Max 16 slices cap and duplicate bundle identifier deduplication
        let twentySlices = (1...20).map { idx in
            Wheel2Slice(title: "Slice \(idx)", action: .builtInAction(.copy))
        }
        let oversizedPalette = PerAppWheelPalette(
            bundleIdentifier: "com.apple.Xcode",
            displayName: "Xcode",
            slices: twentySlices
        )
        let duplicatePalette = PerAppWheelPalette(
            bundleIdentifier: "COM.APPLE.XCODE",
            displayName: "Xcode Duplicate",
            slices: [globalSlice]
        )
        let sanitized = AppWheel2Config(
            isEnabled: true,
            globalSlices: twentySlices,
            perAppPalettes: [oversizedPalette, duplicatePalette]
        ).sanitized()

        #expect(sanitized.globalSlices.count == PerAppWheelPalette.maxSlicesCount)
        #expect(sanitized.perAppPalettes.count == 1)
        #expect(sanitized.perAppPalettes[0].slices.count == PerAppWheelPalette.maxSlicesCount)
    }

    @Test("US-7.4: DownloadsPermissionCTA shows inline Grant Permission button unless status is active")
    func downloadsPermissionCTAResolution() {
        for language in AppLanguage.allCases {
            let denied = DownloadsPermissionCTA.resolve(accessStatus: .permissionDenied, language: language)
            #expect(denied.shouldShowGrantButton == true)
            #expect(!denied.title.isEmpty)
            #expect(!denied.message.isEmpty)
            #expect(denied.buttonTitle == Wheel2Strings.text(.grantPermissionButton, language: language))

            let inactive = DownloadsPermissionCTA.resolve(accessStatus: .inactive, language: language)
            #expect(inactive.shouldShowGrantButton == true)
            #expect(!inactive.title.isEmpty)
            #expect(!inactive.message.isEmpty)
            #expect(inactive.buttonTitle == Wheel2Strings.text(.grantPermissionButton, language: language))

            let missing = DownloadsPermissionCTA.resolve(accessStatus: .directoryMissing, language: language)
            #expect(missing.shouldShowGrantButton == true)
            #expect(!missing.title.isEmpty)
            #expect(!missing.message.isEmpty)
            #expect(missing.buttonTitle == Wheel2Strings.text(.grantPermissionButton, language: language))

            let active = DownloadsPermissionCTA.resolve(accessStatus: .active, language: language)
            #expect(active.shouldShowGrantButton == false)
            #expect(active.buttonTitle == nil)
            #expect(!active.title.isEmpty)
            #expect(!active.message.isEmpty)
        }

        let enDenied = DownloadsPermissionCTA.resolve(accessStatus: .permissionDenied, language: .english)
        #expect(enDenied.title == "Downloads folder permission required")
        #expect(enDenied.buttonTitle == "Grant Permission")
    }

    @Test("Wheel2LaunchyBridge seamlessly converts existing RadialWheelItem and Launchy JSON palettes")
    func launchyBridgeInteroperability() throws {
        let launchyJSON = Data("""
        [
          {
            "url": "file:///Applications/Safari.app/",
            "appData": {
              "bundleId": "com.apple.Safari",
              "activateAllWindows": true,
              "hideOtherApps": false,
              "hides": true,
              "excludeFromRunningApps": false
            }
          },
          {
            "url": "file:///Users/test/Documents/"
          }
        ]
        """.utf8)

        let importedSlices = try Wheel2LaunchyBridge.importLaunchyJSON(launchyJSON)
        #expect(importedSlices.count == 2)
        #expect(importedSlices[0].title == "Safari")
        #expect(importedSlices[1].title == "Documents")

        let roundTrippedRadial = Wheel2LaunchyBridge.convertToRadialItems(importedSlices)
        #expect(roundTrippedRadial.count == 2)
        #expect(roundTrippedRadial[0].bundleIdentifier == "com.apple.Safari")
        #expect(roundTrippedRadial[1].kind == .folder)

        let exportedData = try Wheel2LaunchyBridge.exportLaunchyJSON(importedSlices)
        let reimported = try Wheel2LaunchyBridge.importLaunchyJSON(exportedData)
        #expect(reimported.count == 2)
        #expect(reimported.map(\.title) == importedSlices.map(\.title))

        // Direct convertFromRadialItems caps at 16 and preserves valid items
        let pocSlices = Wheel2LaunchyBridge.convertFromRadialItems(RadialLauncherConfig.defaultPoCItems(language: .english))
        #expect(pocSlices.count == 5)
        #expect(pocSlices.allSatisfy { !$0.title.isEmpty && !$0.symbolName.isEmpty })
    }

    @Test("Wheel2Strings covers all 8 languages with zero technical jargon")
    func wheel2StringsEightLanguagesZeroJargon() {
        #expect(AppLanguage.allCases.count == 8)
        #expect(!Wheel2StringKey.allCases.isEmpty)

        // Spot-check exact English copy
        #expect(Wheel2Strings.text(.sliceTypeBuiltInAction, language: .english) == "Built-in Action")
        #expect(Wheel2Strings.text(.sliceTypeMacro, language: .english) == "Macro")
        #expect(Wheel2Strings.text(.sliceTypeAppleShortcut, language: .english) == "Apple Shortcut")
        #expect(Wheel2Strings.text(.sliceTypeWebLink, language: .english) == "Web Link")
        #expect(Wheel2Strings.text(.sliceTypeGroupSubWheel, language: .english) == "Group Sub-Wheel")
        #expect(Wheel2Strings.text(.perAppWheelPalettes, language: .english) == "Per-App Wheel Palettes")
        #expect(Wheel2Strings.text(.maxTwoLevelsDeep, language: .english) == "Max 2 levels deep")
        #expect(Wheel2Strings.text(.grantPermissionButton, language: .english) == "Grant Permission")
        #expect(Wheel2Strings.text(.downloadsPermissionRequiredTitle, language: .english) == "Downloads folder permission required")
        #expect(Wheel2Strings.text(.backToParentWheel, language: .english) == "Back to Parent Wheel")
        #expect(Wheel2Strings.text(.resetToDefaultsTitle, language: .english) == "Reset to Defaults")

        for language in AppLanguage.allCases {
            for key in Wheel2StringKey.allCases {
                let value = Wheel2Strings.text(key, language: language)
                let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                #expect(
                    !trimmed.isEmpty,
                    "Empty Wheel2Strings value for key '\(key.rawValue)' in '\(language.rawValue)'"
                )
                let lowered = trimmed.lowercased()
                for jargon in Self.bannedTechnicalSubstrings {
                    #expect(
                        !lowered.contains(jargon),
                        "Banned jargon '\(jargon)' found in key '\(key.rawValue)' (\(language.rawValue)): \(value)"
                    )
                }
                let tokens = lowered.components(separatedBy: CharacterSet.alphanumerics.inverted)
                for acronym in Self.bannedTechnicalAcronyms {
                    #expect(
                        !tokens.contains(acronym),
                        "Banned jargon token '\(acronym)' found in key '\(key.rawValue)' (\(language.rawValue)): \(value)"
                    )
                }
            }
        }
    }
}
