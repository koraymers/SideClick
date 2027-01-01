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
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("sideclick-cmdtab-test-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: tempURL) }
        let store = ConfigStore(fileURL: tempURL)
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

    @Test("CmdTabDeckLayoutEngine balances rows, navigates 2D, and respects Reduce Motion")
    func deckLayoutAndAnimationPolicy() {
        let singleRow = CmdTabDeckLayoutEngine.computeDeck(
            aspects: [1.6, 1.6, 1.6, 1.6],
            size: .auto,
            available: CGSize(width: 1200, height: 700)
        )
        #expect(singleRow.rows.count == 1)
        #expect(singleRow.frames.count == 4)

        let multiRow = CmdTabDeckLayoutEngine.computeDeck(
            aspects: [1.6, 1.6, 1.6, 1.6, 1.6, 1.6],
            size: .auto,
            available: CGSize(width: 900, height: 600)
        )
        #expect(multiRow.rows.count == 2)
        #expect(multiRow.rows[0].count >= multiRow.rows[1].count)
        let down = multiRow.targetIndex(from: 0, dx: 0, dy: 1)
        #expect(multiRow.rows[1].contains(down))
        #expect(multiRow.targetIndex(from: 0, dx: -1, dy: 0) == 5)

        // Balanced rows DP never leaves a tiny orphan row when avoidable
        let balanced = CmdTabDeckLayoutEngine.balancedRows(
            widths: [200, 200, 200, 200, 200],
            maxWidth: 700,
            spacing: 10
        )
        #expect(balanced == [0..<3, 3..<5])

        // Animation policy honors Reduce Motion
        #expect(CmdTabDeckLayoutEngine.resolveAnimationPolicy(settingEnabled: true, reduceMotion: false) == (true, true))
        #expect(CmdTabDeckLayoutEngine.resolveAnimationPolicy(settingEnabled: true, reduceMotion: true) == (false, true))
        #expect(CmdTabDeckLayoutEngine.resolveAnimationPolicy(settingEnabled: false, reduceMotion: false) == (false, false))
    }

    @Test("5-layout styles, everyScreen, initials/multi-word search, browser tab parsing, and import consent reset")
    func layoutsSearchTabsAndImportReset() throws {
        var cfg = AppConfig()
        cfg.cmdTab.appearance.style = .stage
        cfg.cmdTab.appearance.showOnScreen = .everyScreen
        cfg.cmdTab.appearance.panelAnimations = false
        cfg.cmdTab.appearance.showDockBadges = false
        cfg.cmdTab.appearance.liveThumbnailRefresh = false
        cfg.cmdTab.appearance.searchBrowserTabs = true

        let encoded = try JSONEncoder().encode(cfg)
        let decoded = try JSONDecoder().decode(AppConfig.self, from: encoded)
        #expect(decoded.cmdTab.appearance.style == .stage)
        #expect(decoded.cmdTab.appearance.showOnScreen == .everyScreen)
        #expect(decoded.cmdTab.appearance.panelAnimations == false)
        #expect(decoded.cmdTab.appearance.showDockBadges == false)
        #expect(decoded.cmdTab.appearance.liveThumbnailRefresh == false)
        #expect(decoded.cmdTab.appearance.searchBrowserTabs == true)

        // Untrusted import must reset searchBrowserTabs to false
        let store = ConfigStore(fileURL: FileManager.default.temporaryDirectory.appendingPathComponent("sideclick-cmdtab-tabs-test.json"))
        let imported = try store.importConfig(from: encoded)
        #expect(imported.cmdTab.appearance.searchBrowserTabs == false)

        // Initials and multi-word search matching
        let vsc = CmdTabWindowItem(windowID: 10, ownerPID: 1, bundleIdentifier: "com.microsoft.VSCode", appName: "Visual Studio Code", title: "AppState.swift")
        let safari = CmdTabWindowItem(windowID: 11, ownerPID: 2, bundleIdentifier: "com.apple.Safari", appName: "Safari", title: "Release Notes")
        #expect(CmdTabWindowFilterEngine.matchesSearch(item: vsc, query: "vsc").matched == true)
        #expect(CmdTabWindowFilterEngine.matchesSearch(item: safari, query: "saf rel").matched == true)

        // Browser tab output parsing (US=31, RS=30)
        let us = "\u{1F}"
        let rs = "\u{1E}"
        let rawOutput = "12\(us)3\(us)GitHub Docs\(us)https://docs.github.com/en\(rs)badrow\(rs)0\(us)1\(us)Skip\(us)https://skip.test\(rs)"
        let parsed = CmdTabBrowserTabsService.parseTabsOutput(rawOutput, pid: 55, bundleID: "com.apple.Safari", appName: "Safari")
        #expect(parsed.count == 1)
        #expect(parsed[0].isBrowserTab == true)
        #expect(parsed[0].title == "GitHub Docs")
        #expect(parsed[0].browserTab?.host == "docs.github.com")
        #expect(parsed[0].browserTab?.windowID == 12)
        #expect(parsed[0].browserTab?.tabIndex == 3)
    }

    @Test("List-mode scoped thumbnail planner captures only selected + immediate neighbors")
    func scopedThumbnailPlanner() {
        let items: [CmdTabWindowItem] = (0..<20).map { idx in
            CmdTabWindowItem(
                windowID: CGWindowID(100 + idx),
                ownerPID: pid_t(10 + idx),
                bundleIdentifier: "com.example.app\(idx)",
                appName: "App \(idx)",
                title: "Window \(idx)"
            )
        }

        let listIDs = CmdTabThumbnailCapturePlanner.scopedWindowIDs(
            items: items,
            selectedIndex: 0,
            style: .list,
            cachedWindowIDs: [],
            listNeighborRadius: 2
        )
        #expect(listIDs == [100, 101, 119, 102, 118])

        let listWithCache = CmdTabThumbnailCapturePlanner.scopedWindowIDs(
            items: items,
            selectedIndex: 5,
            style: .list,
            cachedWindowIDs: [105, 104],
            listNeighborRadius: 2
        )
        #expect(listWithCache == [106, 107, 103])

        #expect(CmdTabThumbnailCapturePlanner.scopedWindowIDs(items: items, selectedIndex: 0, style: .titles).isEmpty)
        #expect(CmdTabThumbnailCapturePlanner.scopedWindowIDs(items: items, selectedIndex: 0, style: .appIcons).isEmpty)

        let deckIDs = CmdTabThumbnailCapturePlanner.scopedWindowIDs(items: items, selectedIndex: 3, style: .thumbnails)
        #expect(deckIDs.count == 20)
        #expect(deckIDs.first == 103)
    }

    @Test("Pinyin and Pinyin-initials search match Chinese window and app titles")
    func pinyinSearchMatching() {
        let wechat = CmdTabWindowItem(windowID: 201, ownerPID: 1, bundleIdentifier: "com.tencent.xinWeChat", appName: "微信", title: "聊天")
        let wordDoc = CmdTabWindowItem(windowID: 202, ownerPID: 2, bundleIdentifier: "com.microsoft.Word", appName: "Word", title: "项目管理报告.docx")
        let turkish = CmdTabWindowItem(windowID: 203, ownerPID: 3, bundleIdentifier: "com.example.tr", appName: "İletişim", title: "İstanbul Notları")

        #expect(CmdTabWindowFilterEngine.matchesSearch(item: wechat, query: "wx").matched == true)
        #expect(CmdTabWindowFilterEngine.matchesSearch(item: wechat, query: "weixin").matched == true)
        #expect(CmdTabWindowFilterEngine.matchesSearch(item: wordDoc, query: "xmgl").matched == true)
        #expect(CmdTabWindowFilterEngine.matchesSearch(item: wordDoc, query: "xiangmu").matched == true)
        #expect(CmdTabWindowFilterEngine.matchesSearch(item: turkish, query: "istanbul").matched == true)
    }

    @Test("Auxiliary window filter excludes Chrome Find-in-Page bar and attached child dialogs")
    func auxiliaryWindowFiltering() {
        let chromeMain = CGRect(x: 100, y: 80, width: 1200, height: 820)
        let findBarThin = CGRect(x: 920, y: 160, width: 320, height: 42)
        let findBarDialog = CGRect(x: 900, y: 150, width: 340, height: 140)
        let standaloneDialog = CGRect(x: 1400, y: 200, width: 420, height: 280)

        // Thin bar must be excluded even with non-empty title
        #expect(CmdTabWindowFilterEngine.shouldExcludeAuxiliaryWindow(
            subrole: "AXDialog",
            bounds: findBarThin,
            hasParentWindow: false,
            hasMinimizeButton: false,
            parentWindowFrames: [chromeMain],
            isMinimized: false
        ) == true)

        // Child dialog attached to a parent AXWindow must be excluded
        #expect(CmdTabWindowFilterEngine.shouldExcludeAuxiliaryWindow(
            subrole: "AXDialog",
            bounds: findBarDialog,
            hasParentWindow: true,
            hasMinimizeButton: false,
            parentWindowFrames: [chromeMain],
            isMinimized: false
        ) == true)

        // Floating overlay dialog inside parent frame without minimize button must be excluded
        #expect(CmdTabWindowFilterEngine.shouldExcludeAuxiliaryWindow(
            subrole: "AXDialog",
            bounds: findBarDialog,
            hasParentWindow: false,
            hasMinimizeButton: false,
            parentWindowFrames: [chromeMain],
            isMinimized: false
        ) == true)

        // Legitimate standalone dialog, standard window, and minimized window stay visible
        #expect(CmdTabWindowFilterEngine.shouldExcludeAuxiliaryWindow(
            subrole: "AXDialog",
            bounds: standaloneDialog,
            hasParentWindow: false,
            hasMinimizeButton: false,
            parentWindowFrames: [chromeMain],
            isMinimized: false
        ) == false)

        #expect(CmdTabWindowFilterEngine.shouldExcludeAuxiliaryWindow(
            subrole: "AXStandardWindow",
            bounds: chromeMain,
            hasParentWindow: false,
            hasMinimizeButton: true,
            parentWindowFrames: [chromeMain],
            isMinimized: false
        ) == false)

        #expect(CmdTabWindowFilterEngine.shouldExcludeAuxiliaryWindow(
            subrole: "AXStandardWindow",
            bounds: .zero,
            hasParentWindow: false,
            hasMinimizeButton: true,
            parentWindowFrames: [],
            isMinimized: true
        ) == false)
    }

    @Test("Custom Chromium bundle ID validation rejects injection and preserves valid browsers")
    func customChromiumValidationAndConfigRoundTrip() throws {
        let parsed = CmdTabBrowserTabsService.parseCustomBundleIDsCSV(
            "company.thebrowser.Browser, net.imput.helium; com.foo\" & do shell script \"id\n../bad\ncom.custom.browser"
        )
        #expect(parsed == ["company.thebrowser.Browser", "net.imput.helium", "com.custom.browser"])
        #expect(CmdTabBrowserTabsService.isValidBundleIdentifier("company.thebrowser.dia") == true)
        #expect(CmdTabBrowserTabsService.isValidBundleIdentifier("com.bad space") == false)
        #expect(CmdTabBrowserTabsService.isValidBundleIdentifier("com.bad\"quote") == false)
        #expect(CmdTabBrowserTabsService.isValidBundleIdentifier("..double.dot") == false)

        let merged = CmdTabBrowserTabsService.mergedSupportedBrowsers(customChromiumBundleIDs: ["com.custom.browser", "com.apple.Safari"])
        #expect(merged["com.apple.Safari"] == .safari)
        #expect(merged["company.thebrowser.Browser"] == .chromium)
        #expect(merged["net.imput.helium"] == .chromium)
        #expect(merged["com.custom.browser"] == .chromium)

        // Clamping & backward-compatible decode
        let emptyAppearance = try JSONDecoder().decode(CmdTabAppearanceConfig.self, from: Data("{}".utf8))
        #expect(emptyAppearance.backgroundPrewarm == true)
        #expect(emptyAppearance.listPanelWidthScale == 1.0)
        #expect(emptyAppearance.customChromiumBrowserBundleIDs.isEmpty)

        var cfg = CmdTabAppearanceConfig(
            backgroundPrewarm: false,
            listPanelWidthScale: 9.0,
            customChromiumBrowserBundleIDs: ["org.example.MyChromium", "bad\"id"]
        )
        #expect(cfg.listPanelWidthScale == CmdTabAppearanceConfig.maxListPanelWidthScale)
        cfg.listPanelWidthScale = 0.2
        let encoded = try JSONEncoder().encode(cfg)
        let decoded = try JSONDecoder().decode(CmdTabAppearanceConfig.self, from: encoded)
        #expect(decoded.backgroundPrewarm == false)
        #expect(decoded.listPanelWidthScale == CmdTabAppearanceConfig.minListPanelWidthScale)
        #expect(decoded.customChromiumBrowserBundleIDs == ["org.example.MyChromium"])
    }

    @Test("Default Cmd+Tab appearance matches requested production presets")
    func defaultAppearancePresets() {
        let defaults = CmdTabAppearanceConfig()
        #expect(defaults.style == .thumbnails)
        #expect(defaults.size == .medium)
        #expect(defaults.theme == .system)
        #expect(defaults.showOnScreen == .active)
        #expect(defaults.titleDisplay == .appName)
        #expect(defaults.titleTruncation == .middle)
        #expect(defaults.windowDisplayDelayMs == 80)
        #expect(defaults.autoCompactThreshold == nil)
        #expect(defaults.showStatusIcons == true)
        #expect(defaults.showSpaceBadges == true)
        #expect(defaults.showTrafficLightsOnHover == false)
        #expect(defaults.previewSelectedWindow == false)
        #expect(defaults.fadeOutAnimation == true)
        #expect(defaults.panelAnimations == true)
        #expect(defaults.showDockBadges == true)
        #expect(defaults.liveThumbnailRefresh == true)
        #expect(defaults.backgroundPrewarm == true)
        #expect(defaults.searchBrowserTabs == false)
    }
}
