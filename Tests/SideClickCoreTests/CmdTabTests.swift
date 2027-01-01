import Carbon.HIToolbox
import Foundation
import SideClickCore
import Testing

@Suite("Cmd+Tab Window Switcher Tests")
struct CmdTabTests {
    @Test("Schema v15 defaults OFF, decodes v14 JSON, and imports reset consent flags")
    func configMigrationAndConsentReset() throws {
        #expect(AppConfig.currentSchemaVersion >= 15)
        let fresh = AppConfig()
        #expect(fresh.cmdTab.isEnabled == false)
        #expect(fresh.cmdTab.overrideNativeCommandTab == false)
        #expect(fresh.cmdTab.controls.actionKeysEnabled == false)
        #expect(fresh.cmdTab.shortcuts.count == 2)

        var enabled = AppConfig()
        enabled.cmdTab.isEnabled = true
        enabled.cmdTab.overrideNativeCommandTab = true
        enabled.cmdTab.appearance.windowDisplayDelayMs = 999
        enabled.cmdTab.exceptions = [
            CmdTabAppException(bundleIdentifier: "com.example.App", displayName: "App", hidePolicy: .always),
            CmdTabAppException(bundleIdentifier: "COM.EXAMPLE.APP", displayName: "Dup", hidePolicy: .never)
        ]

        let encoded = try JSONEncoder().encode(enabled)
        let decoded = try JSONDecoder().decode(AppConfig.self, from: encoded)
        #expect(decoded.cmdTab.appearance.windowDisplayDelayMs == CmdTabConfig.maxDisplayDelayMs)
        #expect(decoded.cmdTab.exceptions.count == 1)

        // Simulate v14 JSON missing cmdTab
        var json = try JSONSerialization.jsonObject(with: encoded) as! [String: Any]
        json.removeValue(forKey: "cmdTab")
        json["schemaVersion"] = 14
        let v14Data = try JSONSerialization.data(withJSONObject: json)
        let migrated = try JSONDecoder().decode(AppConfig.self, from: v14Data)
        #expect(migrated.cmdTab.isEnabled == false)
        #expect(migrated.cmdTab.overrideNativeCommandTab == false)
        #expect(migrated.cmdTab.nativeMode == .off)

        // Legacy v15 JSON with overrideNativeCommandTab=true and no nativeMode migrates to .replace
        var v15Legacy = try JSONSerialization.jsonObject(with: encoded) as! [String: Any]
        if var ct = v15Legacy["cmdTab"] as? [String: Any] {
            ct.removeValue(forKey: "nativeMode")
            ct["overrideNativeCommandTab"] = true
            v15Legacy["cmdTab"] = ct
        }
        let v15Data = try JSONSerialization.data(withJSONObject: v15Legacy)
        let v15Migrated = try JSONDecoder().decode(AppConfig.self, from: v15Data)
        #expect(v15Migrated.cmdTab.nativeMode == .replace)
        #expect(v15Migrated.cmdTab.controls.middleClickToClose == true)

        // autoCompactThreshold clamping (2 -> nil, 6 -> 6, 99 -> 12)
        var compactCfg = CmdTabConfig()
        compactCfg.appearance.autoCompactThreshold = 2
        #expect(CmdTabConfigSanitizer.sanitize(compactCfg).appearance.autoCompactThreshold == nil)
        compactCfg.appearance.autoCompactThreshold = 6
        #expect(CmdTabConfigSanitizer.sanitize(compactCfg).appearance.autoCompactThreshold == 6)
        compactCfg.appearance.autoCompactThreshold = 99
        #expect(CmdTabConfigSanitizer.sanitize(compactCfg).appearance.autoCompactThreshold == 12)

        // ConfigStore import must reset opt-in flags including nativeMode
        let store = ConfigStore(fileURL: FileManager.default.temporaryDirectory.appendingPathComponent("sideclick-cmdtab-test.json"))
        let imported = try store.importConfig(from: encoded)
        #expect(imported.cmdTab.isEnabled == false)
        #expect(imported.cmdTab.overrideNativeCommandTab == false)
        #expect(imported.cmdTab.nativeMode == .off)

        // Backup codec full import must also reset opt-in flags
        let backup = try SideClickBackupCodec.exportBackup(from: enabled, scope: .fullBackup, appVersion: "2.2.0")
        let inspection = try SideClickBackupCodec.inspectImport(from: backup)
        let restored = try SideClickBackupCodec.applyImport(inspection, onto: AppConfig(), userConfirmedDangerousActions: true)
        #expect(restored.cmdTab.isEnabled == false)
        #expect(restored.cmdTab.overrideNativeCommandTab == false)
    }

    @Test("CmdTabWindowFilterEngine filters by apps, spaces, screens, state, grouping, exceptions, and search")
    func filteringSortingAndSearch() {
        let windows: [CmdTabWindowItem] = [
            CmdTabWindowItem(windowID: 1, ownerPID: 10, bundleIdentifier: "com.apple.Safari", appName: "Safari", title: "Release Notes", spaceNumber: 1, spaceID: 100, screenID: 1, lastFocusedRank: 0, creationOrder: 1),
            CmdTabWindowItem(windowID: 2, ownerPID: 10, bundleIdentifier: "com.apple.Safari", appName: "Safari", title: "İstanbul Rehberi", spaceNumber: 2, spaceID: 200, screenID: 2, lastFocusedRank: 2, creationOrder: 2),
            CmdTabWindowItem(windowID: 3, ownerPID: 20, bundleIdentifier: "com.apple.finder", appName: "Finder", title: "Downloads", spaceNumber: 1, spaceID: 100, screenID: 1, isMinimized: true, lastFocusedRank: 1, creationOrder: 3),
            CmdTabWindowItem(windowID: 4, ownerPID: 30, bundleIdentifier: "com.apple.Notes", appName: "Notes", title: "Notes", isWindowlessApp: true, lastFocusedRank: 3, creationOrder: 4),
            CmdTabWindowItem(windowID: 5, ownerPID: 40, bundleIdentifier: "com.secret.Hidden", appName: "HiddenApp", title: "Secret", spaceNumber: 1, spaceID: 100, screenID: 1, lastFocusedRank: 4, creationOrder: 5)
        ]

        let exceptions = [
            CmdTabAppException(bundleIdentifier: "com.secret.Hidden", displayName: "HiddenApp", hidePolicy: .always, ignoreShortcutPolicy: .always),
            CmdTabAppException(bundleIdentifier: "com.game.FS", displayName: "FSGame", hidePolicy: .never, ignoreShortcutPolicy: .whenFullscreen)
        ]

        #expect(CmdTabConfig.nativeCommandTabSlotID != CmdTabConfig.defaultAllWindowsSlotID)
        #expect(CmdTabWindowFilterEngine.shouldIgnoreTrigger(frontmostBundleID: "com.secret.Hidden", isFrontmostFullscreen: false, exceptions: exceptions) == true)
        #expect(CmdTabWindowFilterEngine.shouldIgnoreTrigger(frontmostBundleID: "com.apple.Safari", isFrontmostFullscreen: false, exceptions: exceptions) == false)
        #expect(CmdTabWindowFilterEngine.shouldIgnoreTrigger(frontmostBundleID: "com.game.FS", isFrontmostFullscreen: true, exceptions: exceptions) == true)
        #expect(CmdTabWindowFilterEngine.shouldIgnoreTrigger(frontmostBundleID: "com.game.FS", isFrontmostFullscreen: false, exceptions: exceptions) == false)

        var slot = CmdTabConfig.defaultShortcuts[0]
        slot.showWindowlessApps = .showAtEnd
        slot.showMinimized = .show
        let all = CmdTabWindowFilterEngine.filterAndSort(windows: windows, slot: slot, activeBundleID: "com.apple.Safari", activeSpaceID: 100, activeScreenID: 1, exceptions: exceptions)
        #expect(all.map(\.windowID) == [1, 3, 2, 4]) // Hidden excluded, windowless at end

        slot.groupByApp = .onePerApp
        let grouped = CmdTabWindowFilterEngine.filterAndSort(windows: windows, slot: slot, activeBundleID: "com.apple.Safari", activeSpaceID: 100, activeScreenID: 1, exceptions: exceptions)
        #expect(grouped.count == 3)

        slot.groupByApp = .allWindows
        slot.appsToShow = .active
        slot.showWindowlessApps = .hide
        let activeOnly = CmdTabWindowFilterEngine.filterAndSort(windows: windows, slot: slot, activeBundleID: "com.apple.Safari", activeSpaceID: 100, activeScreenID: 1, exceptions: exceptions)
        #expect(activeOnly.map(\.windowID) == [1, 2])

        slot.appsToShow = .all
        slot.spacesToShow = .active
        let spaceOnly = CmdTabWindowFilterEngine.filterAndSort(windows: windows, slot: slot, activeBundleID: "com.apple.Safari", activeSpaceID: 100, activeScreenID: 1, exceptions: exceptions)
        #expect(spaceOnly.map(\.windowID) == [1, 3])

        // Turkish-safe search (istanbul matches İstanbul)
        slot.spacesToShow = .all
        let searched = CmdTabWindowFilterEngine.filterAndSort(windows: windows, slot: slot, activeBundleID: "com.apple.Safari", activeSpaceID: 100, activeScreenID: 1, exceptions: exceptions, searchQuery: "istanbul")
        #expect(searched.map(\.windowID) == [2])

        // Alphabetical order
        slot.windowOrder = .alphabetical
        let alpha = CmdTabWindowFilterEngine.filterAndSort(windows: windows, slot: slot, activeBundleID: "com.apple.Safari", activeSpaceID: 100, activeScreenID: 1, exceptions: exceptions)
        #expect(alpha.first?.appName == "Finder")
    }

    @Test("CmdTabSessionStateMachine handles begin, wrap, grid moves, search, removal, and confirm")
    func sessionStateMachine() {
        let items = (0..<5).map { idx in
            CmdTabWindowItem(windowID: CGWindowID(idx + 1), ownerPID: pid_t(idx + 10), bundleIdentifier: "com.app.\(idx)", appName: "App\(idx)", title: "Win\(idx)")
        }
        var sm = CmdTabSessionStateMachine()
        sm.begin(slot: CmdTabConfig.defaultShortcuts[0], items: items, initialReverse: false)
        #expect(sm.selectedIndex == 1)

        sm.cycle(delta: -2)
        #expect(sm.selectedIndex == 4) // wraps around

        sm.moveGrid(dx: 0, dy: 1, columns: 3)
        #expect(sm.selectedIndex == 1)

        sm.setSearching(true)
        sm.updateSearch("Win3")
        #expect(sm.filteredItems.count == 1)
        #expect(sm.selectedItem?.windowID == 4)

        sm.removeItem(id: sm.filteredItems[0].id)
        #expect(sm.filteredItems.isEmpty)
        #expect(sm.selectedIndex == 0)

        sm.setSearching(false)
        #expect(sm.filteredItems.count == 4)

        let picked = sm.confirmSelection()
        #expect(picked != nil)
        #expect(sm.isActive == false)
    }

    @Test("CmdTabStrings covers all 8 languages with title Cmd+Tab and zero forbidden jargon")
    func localizationAndJargonGuard() {
        let forbidden = [
            "SkyLight", "dlopen", "dlsym", "CGEvent", "AXUIElement",
            "bundle ID", "PID", "TCC", "NSPanel"
        ]
        for lang in AppLanguage.allCases {
            #expect(CmdTabStrings.text(.workspaceTitle, language: lang) == "Cmd+Tab")
            for key in CmdTabStringKey.allCases {
                let value = CmdTabStrings.text(key, language: lang).trimmingCharacters(in: .whitespacesAndNewlines)
                #expect(!value.isEmpty, "Empty string for \(key) in \(lang)")
                for banned in forbidden {
                    if banned == "PID" {
                        let hasPIDWord = value.range(of: #"\bPID\b"#, options: .regularExpression) != nil
                        #expect(!hasPIDWord, "Jargon '\(banned)' in \(lang).\(key)")
                    } else {
                        #expect(!value.localizedCaseInsensitiveContains(banned), "Jargon '\(banned)' in \(lang).\(key)")
                    }
                }
            }
            #expect(!SystemAction.openCmdTab.localizedTitle(language: lang).isEmpty)
        }
    }

    @Test("CmdTabThumbnailCapturePlanner prioritizes selected and visible windows and skips ineligible IDs")
    func thumbnailCapturePlannerOrdering() {
        let items: [CmdTabWindowItem] = [
            CmdTabWindowItem(windowID: 10, ownerPID: 1, bundleIdentifier: "com.app.min", appName: "Min", title: "Minimized", isMinimized: true),
            CmdTabWindowItem(windowID: 20, ownerPID: 2, bundleIdentifier: "com.app.vis1", appName: "Vis1", title: "Visible 1"),
            CmdTabWindowItem(windowID: 0, ownerPID: 3, bundleIdentifier: "com.app.zero", appName: "Zero", title: "ZeroID"),
            CmdTabWindowItem(windowID: 30, ownerPID: 4, bundleIdentifier: "com.app.hid", appName: "Hid", title: "Hidden", isHidden: true),
            CmdTabWindowItem(windowID: 40, ownerPID: 5, bundleIdentifier: "com.app.winless", appName: "Winless", title: "Winless", isWindowlessApp: true),
            CmdTabWindowItem(windowID: 50, ownerPID: 6, bundleIdentifier: "com.app.vis2", appName: "Vis2", title: "Selected Visible"),
            CmdTabWindowItem(windowID: 20, ownerPID: 2, bundleIdentifier: "com.app.vis1", appName: "Vis1", title: "Duplicate"),
            CmdTabWindowItem(windowID: 60, ownerPID: 7, bundleIdentifier: "com.app.cached", appName: "Cached", title: "Already Cached")
        ]

        let ordered = CmdTabThumbnailCapturePlanner.prioritizedWindowIDs(
            items: items,
            selectedIndex: 5,
            cachedWindowIDs: [60]
        )
        #expect(ordered == [50, 20, 10, 30])

        // Out-of-bounds selectedIndex falls back to visible-then-minimized/hidden
        let noSelection = CmdTabThumbnailCapturePlanner.prioritizedWindowIDs(
            items: items,
            selectedIndex: 99,
            cachedWindowIDs: []
        )
        #expect(noSelection == [20, 50, 60, 10, 30])
    }
}
