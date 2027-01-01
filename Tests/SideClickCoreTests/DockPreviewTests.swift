import AppKit
import Foundation
import SideClickCore
import Testing

@Suite("Dock Preview Suite Tests")
struct DockPreviewTests {
    @Test("Schema v16 defaults strictly OFF, migrates v15 JSON, sanitizes bounds, and resets consent flags on import")
    func schemaMigrationSanitizationAndConsent() throws {
        #expect(AppConfig.currentSchemaVersion >= 16)
        let fresh = AppConfig()
        #expect(fresh.dockPreview.isEnabled == false)
        #expect(fresh.dockPreview.mediaWidget.allowOnlineLyrics == false)
        #expect(fresh.dockPreview.calendarWidget.isEnabled == false)
        #expect(fresh.dockPreview.dockGestures.quickQuitEnabled == false)
        #expect(fresh.dockPreview.activeIndicator.isEnabled == false)
        #expect(fresh.dockPreview.windowSnap.isEnabled == false)
        #expect(fresh.dockPreview.automationEnabled == false)
        #expect(fresh.dockPreview.hover.enabledTrafficLightButtons == [.close, .minimize, .fullscreen])
        #expect(fresh.dockPreview.hover.trafficLightVisibility == .fullOpacityOnPreviewHover)
        #expect(fresh.dockPreview.hover.appHeaderStyle == .hidden)
        #expect(fresh.dockPreview.hover.disableTrafficLightPillStyle == true)
        #expect(fresh.dockPreview.hover.windowTitleVisibility == .hidden)

        var dirty = AppConfig()
        dirty.dockPreview.isEnabled = true
        dirty.dockPreview.mediaWidget.allowOnlineLyrics = true
        dirty.dockPreview.calendarWidget.isEnabled = true
        dirty.dockPreview.dockGestures.quickQuitEnabled = true
        dirty.dockPreview.windowSnap.isEnabled = true
        dirty.dockPreview.automationEnabled = true
        dirty.dockPreview.hover.autoCompactThreshold = 99
        dirty.dockPreview.hover.hoverDelayMs = -10
        dirty.dockPreview.hover.dismissDelayMs = 2000
        dirty.dockPreview.hover.trafficLightButtonScale = 9.0
        dirty.dockPreview.hover.maxRowsBottomDock = 99
        dirty.dockPreview.hover.windowBufferPx = 200
        dirty.dockPreview.hover.fadeOutDurationMs = 9999
        dirty.dockPreview.hover.previewWidthPx = 999
        dirty.dockPreview.hover.previewHeightPx = 10
        dirty.dockPreview.hover.enabledTrafficLightButtons = [.fullscreen, .close, .close, .quit]
        dirty.dockPreview.folderPop.maxItems = 500
        dirty.dockPreview.calendarWidget.maxEvents = 0
        dirty.dockPreview.activeIndicator.thicknessPt = 100
        dirty.dockPreview.activeIndicator.lengthPt = 2
        dirty.dockPreview.windowSnap.windowGapPt = -5
        dirty.dockPreview.filters.excludedBundleIds = ["com.example.App", "COM.EXAMPLE.APP", "   "]
        dirty.dockPreview.filters.excludedTitleSubstrings = ["Private", "private"]

        let encoded = try JSONEncoder().encode(dirty)
        let decoded = try JSONDecoder().decode(AppConfig.self, from: encoded)
        #expect(decoded.dockPreview.hover.autoCompactThreshold == DockHoverPreviewConfig.maxCompactThreshold)
        #expect(decoded.dockPreview.hover.hoverDelayMs == DockHoverPreviewConfig.minHoverDelayMs)
        #expect(decoded.dockPreview.hover.dismissDelayMs == DockHoverPreviewConfig.maxDismissDelayMs)
        #expect(decoded.dockPreview.hover.trafficLightButtonScale == DockHoverPreviewConfig.maxTrafficLightScale)
        #expect(decoded.dockPreview.hover.maxRowsBottomDock == DockHoverPreviewConfig.maxMaxGridCount)
        #expect(decoded.dockPreview.hover.windowBufferPx == DockHoverPreviewConfig.maxWindowBufferPx)
        #expect(decoded.dockPreview.hover.fadeOutDurationMs == DockHoverPreviewConfig.maxFadeOutDurationMs)
        #expect(decoded.dockPreview.hover.previewWidthPx == DockHoverPreviewConfig.maxPreviewWidthPx)
        #expect(decoded.dockPreview.hover.previewHeightPx == DockHoverPreviewConfig.minPreviewHeightPx)
        #expect(decoded.dockPreview.hover.enabledTrafficLightButtons == [.quit, .close, .fullscreen])
        #expect(decoded.dockPreview.folderPop.maxItems == DockFolderPopConfig.maxItemsAllowed)
        #expect(decoded.dockPreview.calendarWidget.maxEvents == DockCalendarWidgetConfig.minEvents)
        #expect(decoded.dockPreview.activeIndicator.thicknessPt == DockActiveIndicatorConfig.maxThicknessPt)
        #expect(decoded.dockPreview.activeIndicator.lengthPt == DockActiveIndicatorConfig.minLengthPt)
        #expect(decoded.dockPreview.windowSnap.windowGapPt == WindowSnapConfig.minGapPt)
        #expect(decoded.dockPreview.filters.excludedBundleIds.count == 1)
        #expect(decoded.dockPreview.filters.excludedTitleSubstrings.count == 1)

        // Simulate v15 JSON missing dockPreview
        var json = try JSONSerialization.jsonObject(with: encoded) as! [String: Any]
        json.removeValue(forKey: "dockPreview")
        json["schemaVersion"] = 15
        let v15Data = try JSONSerialization.data(withJSONObject: json)
        let migrated = try JSONDecoder().decode(AppConfig.self, from: v15Data)
        #expect(migrated.dockPreview.isEnabled == false)
        #expect(migrated.dockPreview.automationEnabled == false)

        // Untrusted ConfigStore import resets all consent/network/destructive flags
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("sideclick-dock-test-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: tempURL) }
        let store = ConfigStore(fileURL: tempURL)
        let imported = try store.importConfig(from: encoded)
        #expect(imported.dockPreview.isEnabled == false)
        #expect(imported.dockPreview.mediaWidget.allowOnlineLyrics == false)
        #expect(imported.dockPreview.calendarWidget.isEnabled == false)
        #expect(imported.dockPreview.dockGestures.quickQuitEnabled == false)
        #expect(imported.dockPreview.windowSnap.isEnabled == false)
        #expect(imported.dockPreview.automationEnabled == false)
        #expect(imported.dockPreview.dockGestures.scrollAction == .disabled)
        #expect(imported.dockPreview.screenRecordingSkipped == false)
        #expect(imported.cmdTab.screenRecordingSkipped == false)

        // Untrusted full backup import also resets all consent flags
        let backup = try SideClickBackupCodec.exportBackup(from: dirty, scope: .fullBackup, appVersion: "2.2.0")
        let inspection = try SideClickBackupCodec.inspectImport(from: backup)
        let restored = try SideClickBackupCodec.applyImport(inspection, onto: AppConfig(), userConfirmedDangerousActions: true)
        #expect(restored.dockPreview.isEnabled == false)
        #expect(restored.dockPreview.mediaWidget.allowOnlineLyrics == false)
        #expect(restored.dockPreview.calendarWidget.isEnabled == false)
        #expect(restored.dockPreview.dockGestures.quickQuitEnabled == false)
        #expect(restored.dockPreview.windowSnap.isEnabled == false)
        #expect(restored.dockPreview.automationEnabled == false)
    }

    @Test("DockPreviewGeometryEngine handles anchoring, safe corridor, indicator, snap, LRC, folder sort & URL allowlist")
    func geometryEngine() {
        let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)

        // Bottom / Left / Right popover clamping
        let bottomPop = DockPreviewGeometryEngine.popoverFrame(
            anchorRect: CGRect(x: 2, y: 0, width: 60, height: 60),
            popoverSize: CGSize(width: 400, height: 180),
            dockEdge: .bottom,
            visibleScreenFrame: screen
        )
        #expect(bottomPop.minX >= 12)
        #expect(bottomPop.minY == 70)

        let leftPop = DockPreviewGeometryEngine.popoverFrame(
            anchorRect: CGRect(x: 0, y: 400, width: 60, height: 60),
            popoverSize: CGSize(width: 300, height: 160),
            dockEdge: .left,
            visibleScreenFrame: screen
        )
        #expect(leftPop.minX == 70)

        let rightPop = DockPreviewGeometryEngine.popoverFrame(
            anchorRect: CGRect(x: 1380, y: 400, width: 60, height: 60),
            popoverSize: CGSize(width: 300, height: 160),
            dockEdge: .right,
            visibleScreenFrame: screen
        )
        #expect(rightPop.maxX <= 1370)

        // Native Cmd+Tab enhancement strip auto placement
        let lowSwitcher = CGRect(x: 420, y: 200, width: 600, height: 120)
        let autoAbove = DockPreviewGeometryEngine.enhancementStripFrame(
            switcherFrame: lowSwitcher,
            stripSize: CGSize(width: 500, height: 120),
            position: .auto,
            visibleScreenFrame: screen
        )
        #expect(autoAbove.minY > lowSwitcher.maxY)

        let forcedBelow = DockPreviewGeometryEngine.enhancementStripFrame(
            switcherFrame: lowSwitcher,
            stripSize: CGSize(width: 500, height: 120),
            position: .below,
            visibleScreenFrame: screen
        )
        #expect(forcedBelow.maxY < lowSwitcher.minY)

        // Safe-corridor triangle test
        let pop = CGRect(x: 500, y: 120, width: 400, height: 160)
        let origin = CGPoint(x: 700, y: 40)
        #expect(DockPreviewGeometryEngine.isPointInSafeCorridor(point: CGPoint(x: 700, y: 80), cursorOrigin: origin, popoverFrame: pop, dockEdge: .bottom) == true)
        #expect(DockPreviewGeometryEngine.isPointInSafeCorridor(point: CGPoint(x: 100, y: 80), cursorOrigin: origin, popoverFrame: pop, dockEdge: .bottom) == false)

        // Auto-compact resolvers
        #expect(DockPreviewGeometryEngine.resolvedDisplayMode(configMode: .auto, windowCount: 5, threshold: 6) == .cards)
        #expect(DockPreviewGeometryEngine.resolvedDisplayMode(configMode: .auto, windowCount: 6, threshold: 6) == .compactList)
        #expect(DockPreviewGeometryEngine.shouldUseCompactCmdTab(style: .thumbnails, windowCount: 6, autoCompactThreshold: 6) == true)
        #expect(DockPreviewGeometryEngine.shouldUseCompactCmdTab(style: .thumbnails, windowCount: 5, autoCompactThreshold: 6) == false)
        #expect(DockPreviewGeometryEngine.shouldUseCompactCmdTab(style: .thumbnails, windowCount: 10, autoCompactThreshold: nil) == false)

        // Active indicator resting-edge anchoring
        let dotBottom = DockPreviewGeometryEngine.activeIndicatorFrame(
            iconFrame: CGRect(x: 500, y: 10, width: 64, height: 64),
            restingEdgeCoord: 4,
            dockEdge: .bottom,
            style: .dot,
            thickness: 4,
            length: 24
        )
        #expect(dotBottom.minY == 6)

        // Window Snap hit-testing & gap rect math
        #expect(DockPreviewGeometryEngine.snapZone(forCursor: CGPoint(x: 4, y: 450), in: screen, preset: .halvesAndQuarters) == .leftHalf)
        #expect(DockPreviewGeometryEngine.snapZone(forCursor: CGPoint(x: 1436, y: 890), in: screen, preset: .halvesAndQuarters) == .topRightQuarter)
        #expect(DockPreviewGeometryEngine.snapZone(forCursor: CGPoint(x: 720, y: 896), in: screen, preset: .thirds) == .centerThird)

        let leftRect = DockPreviewGeometryEngine.snapRect(for: .leftHalf, in: screen, gap: 8)
        let rightRect = DockPreviewGeometryEngine.snapRect(for: .rightHalf, in: screen, gap: 8)
        #expect(leftRect.minX == 8)
        #expect(rightRect.minX - leftRect.maxX == 8)

        // LRC synced lyrics parser
        let lrc = "[00:05.50]First line\n[00:10.00][00:20.250]Chorus\n"
        let parsed = DockPreviewGeometryEngine.parseLRC(lrc)
        #expect(parsed.count == 3)
        #expect(DockPreviewGeometryEngine.activeLineIndex(in: parsed, at: 12.0) == 1)
        #expect(DockPreviewGeometryEngine.activeLineIndex(in: parsed, at: 21.0) == 2)

        // Folder sorting
        let now = Date()
        let f1 = DockFolderItem(url: URL(fileURLWithPath: "/a"), name: "Beta.txt", isDirectory: false, fileSize: 10, modifiedAt: now.addingTimeInterval(-60), kind: "Text")
        let f2 = DockFolderItem(url: URL(fileURLWithPath: "/b"), name: "alpha.txt", isDirectory: false, fileSize: 50, modifiedAt: now, kind: "Text")
        #expect(DockPreviewGeometryEngine.sortFolderItems([f1, f2], by: .name, ascending: true).first?.name == "alpha.txt")
        #expect(DockPreviewGeometryEngine.sortFolderItems([f1, f2], by: .size, ascending: false).first?.name == "alpha.txt")
        #expect(DockPreviewGeometryEngine.sortFolderItems([f1, f2], by: .modified, ascending: false).first?.name == "alpha.txt")

        // Meeting URL allowlist (HTTPS only)
        #expect(DockPreviewGeometryEngine.extractAllowedMeetingURL(from: ["Join at https://meet.google.com/abc-defg-hij"]) != nil)
        #expect(DockPreviewGeometryEngine.extractAllowedMeetingURL(from: ["https://us05web.zoom.us/j/123456"]) != nil)
        #expect(DockPreviewGeometryEngine.extractAllowedMeetingURL(from: ["http://meet.google.com/abc-defg-hij"]) == nil)
        #expect(DockPreviewGeometryEngine.extractAllowedMeetingURL(from: ["https://evil.example.com/zoom.us"]) == nil)
        #expect(DockPreviewGeometryEngine.extractAllowedMeetingURL(from: ["https://evil.com@zoom.us/j/123"]) == nil)
        #expect(DockPreviewGeometryEngine.extractAllowedMeetingURL(from: ["https://zoom.us:9999/j/123"]) == nil)
        #expect(DockPreviewGeometryEngine.extractAllowedMeetingURL(from: ["file:///etc/passwd"]) == nil)
    }

    @Test("8-language localization completeness & zero jargon across DockPreview and CmdTab")
    func localizationAndJargonGuard() {
        let forbiddenLiterals = ["axuielement", "cgwindowid", "skylight", "eventkit", "nsapplescript", "dockdoor", "disbar", "alttab"]
        let pidRegex = try! NSRegularExpression(pattern: "\\bPID\\b")

        for lang in AppLanguage.allCases {
            for key in DockPreviewStringKey.allCases {
                let text = DockPreviewStrings.text(key, language: lang)
                #expect(!text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                let lower = text.lowercased()
                for bad in forbiddenLiterals {
                    #expect(!lower.contains(bad))
                }
                let range = NSRange(location: 0, length: (text as NSString).length)
                #expect(pidRegex.firstMatch(in: text, range: range) == nil)
            }
            for key in CmdTabStringKey.allCases {
                let text = CmdTabStrings.text(key, language: lang)
                #expect(!text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }

        #expect(DockPreviewStrings.text(.workspaceTitle, language: .turkish) == "Önizleme")
        #expect(DockPreviewStrings.text(.workspaceTitle, language: .english) == "Preview")
        #expect(DockPreviewStrings.text(.workspaceTitle, language: .spanish) == "Vista previa")
        #expect(DockPreviewStrings.text(.workspaceTitle, language: .simplifiedChinese) == "预览")
        #expect(DockPreviewStrings.text(.workspaceTitle, language: .german) == "Vorschau")
        #expect(DockPreviewStrings.text(.workspaceTitle, language: .french) == "Aperçu")
        #expect(DockPreviewStrings.text(.workspaceTitle, language: .italian) == "Anteprima")
        #expect(DockPreviewStrings.text(.workspaceTitle, language: .russian) == "Предпросмотр")

        // Ensure new Onboarding protection override strings and menu bar hidden hint are non-empty and jargon-free
        let extraForbidden = ["axuielement", "cgwindowid", "skylight", "dlopen", "dlsym", "cgevent", "bundle id", "riffle", "rectangle", "disbar", "nspanel"]
        for lang in AppLanguage.allCases {
            for key in OnboardingStringKey.allCases {
                let text = OnboardingStrings.text(key, language: lang)
                #expect(!text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                let lower = text.lowercased()
                for bad in extraForbidden {
                    #expect(!lower.contains(bad))
                }
            }
            for key in CmdTabStringKey.allCases {
                let lower = CmdTabStrings.text(key, language: lang).lowercased()
                for bad in extraForbidden {
                    #expect(!lower.contains(bad))
                }
            }
            let hint = L10n.text(.generalMenuBarHiddenHint, language: lang)
            #expect(hint.contains("sideclick://settings"))
        }
    }

    @Test("DockPreviewGeometryEngine.filterDockWindows compares Quartz bounds against AppKit screen frame")
    func filterDockWindowsCoordinateSpace() {
        let primaryMaxY = NSScreen.screens.first?.frame.maxY ?? 900
        let quartzBounds = CGRect(x: 100, y: 40, width: 400, height: 300)
        let primaryAppKitFrame = CGRect(x: 0, y: 0, width: 1440, height: primaryMaxY)
        let offscreenAppKitFrame = CGRect(x: 0, y: -900, width: 1440, height: 900)
        let item = CmdTabWindowItem(
            windowID: 42,
            ownerPID: 10,
            bundleIdentifier: "com.apple.Safari",
            appName: "Safari",
            title: "Docs",
            bounds: quartzBounds
        )
        var cfg = DockPreviewConfig()
        cfg.hover.showCurrentMonitorOnly = true
        cfg.hover.ignoreSingleWindowApps = false
        cfg.hover.showCurrentSpaceOnly = false
        let onPrimary = DockPreviewGeometryEngine.filterDockWindows([item], bundleID: "com.apple.Safari", config: cfg, hoveredScreenFrame: primaryAppKitFrame)
        let onOffscreen = DockPreviewGeometryEngine.filterDockWindows([item], bundleID: "com.apple.Safari", config: cfg, hoveredScreenFrame: offscreenAppKitFrame)
        #expect(onPrimary.count == 1)
        #expect(onOffscreen.isEmpty)
    }

    @Test("DockFolderScanner sorts all entries before truncating and rejects symlink escapes")
    func folderScannerSortAndSymlinkGuard() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("sideclick-folder-test-\(UUID().uuidString)")
        let outside = fm.temporaryDirectory.appendingPathComponent("sideclick-folder-outside-\(UUID().uuidString)")
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        try fm.createDirectory(at: outside, withIntermediateDirectories: true)
        defer {
            try? fm.removeItem(at: root)
            try? fm.removeItem(at: outside)
        }
        let secret = outside.appendingPathComponent("secret.txt")
        try Data("secret".utf8).write(to: secret)
        let symlink = root.appendingPathComponent("escape.txt")
        try? fm.createSymbolicLink(at: symlink, withDestinationURL: secret)

        let baseDate = Date(timeIntervalSince1970: 1_700_000_000)
        for i in 0..<60 {
            let file = root.appendingPathComponent("file-\(String(format: "%02d", i)).txt")
            try Data("x".utf8).write(to: file)
            try fm.setAttributes([.modificationDate: baseDate.addingTimeInterval(Double(i * 10))], ofItemAtPath: file.path)
        }
        var cfg = DockFolderPopConfig()
        cfg.isEnabled = true
        cfg.maxItems = 10
        cfg.defaultSort = .modified
        cfg.sortAscending = false
        cfg.showHiddenFiles = false
        let result = DockFolderScanner.scanWithSummary(url: root, rootBoundaryURL: root, config: cfg)
        #expect(result.items.count == 10)
        #expect(result.items.contains { $0.name == "file-59.txt" })
        #expect(!result.items.contains { $0.name == "escape.txt" })
    }
}
