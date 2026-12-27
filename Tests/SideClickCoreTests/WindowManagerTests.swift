import CoreGraphics
import Foundation
import Testing
@testable import SideClickCore

@Suite("Window Manager Core Engine Tests")
struct WindowManagerTests {
    private let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)

    @Test("Default configuration starts OFF with empty shortcuts")
    func defaultsOffAndEmpty() {
        let cfg = WindowManagerConfig()
        #expect(cfg.isEnabled == false)
        #expect(cfg.shortcuts.isEmpty)
        #expect(cfg.todoModeEnabled == false)
        #expect(cfg.layoutHelperEnabled == false)
        #expect(cfg.stackBadgeEnabled == false)
        #expect(cfg.doubleClickTitleBar == false)
        #expect(cfg.greenButtonMaximizes == false)
    }

    @Test("Presets populate valid global shortcuts and clear empties map")
    func presetsWork() {
        let std = WindowManagerConfig.presetShortcuts(for: .standard)
        let cls = WindowManagerConfig.presetShortcuts(for: .classic)
        let emp = WindowManagerConfig.presetShortcuts(for: .empty)
        #expect(!std.isEmpty)
        #expect(!cls.isEmpty)
        #expect(emp.isEmpty)
        #expect(std.values.allSatisfy { GlobalHotkeyManager.isValidGlobalHotkey($0) })
        #expect(cls.values.allSatisfy { GlobalHotkeyManager.isValidGlobalHotkey($0) })
    }

    @Test("Geometry engine computes halves, quarters, thirds, gaps and skipTopGap")
    func geometryCalculations() {
        var cfg = WindowManagerConfig()
        let ctx = WindowPlacementContext(currentFrame: CGRect(x: 100, y: 100, width: 600, height: 400), visibleFrame: screen)

        let left = WindowGeometryEngine.calculate(action: .leftHalf, context: ctx, config: cfg)?.targetFrame
        #expect(left == CGRect(x: 0, y: 0, width: 720, height: 900))

        let topRight = WindowGeometryEngine.calculate(action: .topRight, context: ctx, config: cfg)?.targetFrame
        #expect(topRight == CGRect(x: 720, y: 450, width: 720, height: 450))

        let centerThird = WindowGeometryEngine.calculate(action: .centerThird, context: ctx, config: cfg)?.targetFrame
        #expect(centerThird != nil)
        #expect(abs((centerThird?.minX ?? 0) - 480) < 0.5)
        #expect(abs((centerThird?.width ?? 0) - 480) < 0.5)

        cfg.gapSizePx = 10
        cfg.skipTopGap = true
        let leftGap = WindowGeometryEngine.calculate(action: .leftHalf, context: ctx, config: cfg)?.targetFrame
        #expect(leftGap?.minX == 10)
        #expect(leftGap?.minY == 10)
        #expect(leftGap?.maxY == 900)
    }

    @Test("Repeat cycling cycles widths and respects Todo reserve")
    func repeatCyclingAndTodo() {
        var cfg = WindowManagerConfig()
        cfg.repeatMode = .resize
        cfg.cycleFractions = [.half, .twoThirds, .oneThird]
        cfg.todoModeEnabled = true
        cfg.todoWidth = 240
        cfg.todoWidthUnit = .pixels
        cfg.todoSide = .right

        let ctx1 = WindowPlacementContext(currentFrame: screen, visibleFrame: screen, lastAction: .leftHalf, repeatIndex: 0)
        let r1 = WindowGeometryEngine.calculate(action: .leftHalf, context: ctx1, config: cfg, todoReservedWidth: 240)
        #expect(r1 != nil)
        #expect(abs((r1?.targetFrame.width ?? 0) - 800) < 1.0) // 2/3 of 1200

        let ctx2 = WindowPlacementContext(currentFrame: screen, visibleFrame: screen, lastAction: .leftHalf, repeatIndex: 1)
        let r2 = WindowGeometryEngine.calculate(action: .leftHalf, context: ctx2, config: cfg, todoReservedWidth: 240)
        #expect(abs((r2?.targetFrame.width ?? 0) - 400) < 1.0) // 1/3 of 1200
    }

    @Test("Compound snap areas, snapped fit, cooperative resize and multi-window layouts")
    func advancedEngines() {
        let cfg = WindowManagerConfig()
        let leftTop = SnapEdgeDetector.resolveAction(cursor: CGPoint(x: 4, y: 800), in: screen, config: cfg)
        #expect(leftTop?.action == .topLeft)

        let leftMid = SnapEdgeDetector.resolveAction(cursor: CGPoint(x: 4, y: 450), in: screen, config: cfg)
        #expect(leftMid?.action == .leftHalf)

        let anchor = CGRect(x: 0, y: 0, width: 500, height: 900)
        let fitted = SnappedWindowFitEngine.fit(action: .rightHalf, anchorAction: .leftHalf, anchorFrame: anchor, bounds: screen, gap: 10)
        #expect(fitted != nil)
        #expect(fitted?.minX == 510)
        #expect(fitted?.maxX == 1430)

        let coop = CooperativeResizeEngine.complementaryFrame(
            for: CGRect(x: 720, y: 0, width: 720, height: 900),
            neighborAction: .rightHalf,
            primaryAction: .leftHalf,
            primaryNewFrame: CGRect(x: 0, y: 0, width: 960, height: 900),
            bounds: screen,
            gap: 0
        )
        #expect(coop?.minX == 960)
        #expect(coop?.width == 480)

        let tiles = MultiWindowLayoutEngine.tileFrames(count: 4, in: screen, gap: 8)
        #expect(tiles.count == 4)

        let regions = LayoutHelperRegionEngine.remainingRegions(for: .leftHalf, in: screen, gap: 8, includeDenseGrids: false)
        #expect(regions.count == 1)
        #expect(regions.first?.minX ?? 0 > 700)
    }

    @Test("Sanitizer clamps values and resets untrusted import consent flags")
    func sanitizerAndImportReset() {
        var cfg = WindowManagerConfig()
        cfg.isEnabled = true
        cfg.todoModeEnabled = true
        cfg.layoutHelperEnabled = true
        cfg.stackBadgeEnabled = true
        cfg.doubleClickTitleBar = true
        cfg.greenButtonMaximizes = true
        cfg.gapSizePx = 999
        cfg.horizontalSplitRatioPercent = 5

        let sanitized = WindowManagerConfigSanitizer.sanitize(cfg)
        #expect(sanitized.gapSizePx == 100)
        #expect(sanitized.horizontalSplitRatioPercent == 10)

        var imported = sanitized
        WindowManagerConfigSanitizer.resetUntrustedConsentFlags(&imported)
        #expect(imported.isEnabled == false)
        #expect(imported.todoModeEnabled == false)
        #expect(imported.layoutHelperEnabled == false)
        #expect(imported.stackBadgeEnabled == false)
        #expect(imported.doubleClickTitleBar == false)
        #expect(imported.greenButtonMaximizes == false)

        // Full backup import must also reset Window Manager opt-in flags
        var full = AppConfig()
        full.windowManager = sanitized
        let backupData = try? SideClickBackupCodec.exportBackup(from: full, scope: .fullBackup)
        #expect(backupData != nil)
        if let backupData,
           let inspection = try? SideClickBackupCodec.inspectImport(from: backupData),
           let restored = try? SideClickBackupCodec.applyImport(inspection, onto: AppConfig(), userConfirmedDangerousActions: true) {
            #expect(restored.windowManager.isEnabled == false)
            #expect(restored.windowManager.todoModeEnabled == false)
            #expect(restored.windowManager.layoutHelperEnabled == false)
            #expect(restored.windowManager.stackBadgeEnabled == false)
            #expect(restored.windowManager.doubleClickTitleBar == false)
            #expect(restored.windowManager.greenButtonMaximizes == false)
        }
    }

    @Test("All 8 languages are non-empty and free of forbidden brand terms")
    func localizationClean() {
        let forbidden = ["rect" + "angle", "dis" + "bar", "axuielement", "cgwindowid"]
        for lang in AppLanguage.allCases {
            for key in WindowManagerStringKey.allCases {
                let s = WindowManagerStrings.text(key, language: lang).lowercased()
                #expect(!s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                for bad in forbidden {
                    #expect(!s.contains(bad))
                }
            }
        }
        #expect(WindowManagerStrings.text(.workspaceTitle, language: .turkish) == "Pencere Yöneticisi")
    }

    @Test("All WindowManagerAction rawValues are unique and shortcuts round-trip through JSON")
    func uniqueRawValuesAndShortcutRoundTrip() throws {
        let rawValues = WindowManagerAction.allCases.map(\.rawValue)
        #expect(Set(rawValues).count == WindowManagerAction.allCases.count)

        var cfg = WindowManagerConfig()
        cfg.shortcuts = WindowManagerConfig.presetShortcuts(for: .standard)
        cfg.stackBadgeToggleShortcut = KeyCombo(keyCode: 17, modifiers: [.control, .option])
        cfg.todoToggleShortcut = KeyCombo(keyCode: 16, modifiers: [.control, .option])
        cfg.todoReflowShortcut = KeyCombo(keyCode: 32, modifiers: [.control, .option])

        let data = try JSONEncoder().encode(cfg)
        let decoded = try JSONDecoder().decode(WindowManagerConfig.self, from: data)
        #expect(decoded.shortcuts == cfg.shortcuts)
        #expect(decoded.stackBadgeToggleShortcut == cfg.stackBadgeToggleShortcut)
        #expect(decoded.todoToggleShortcut == cfg.todoToggleShortcut)
        #expect(decoded.todoReflowShortcut == cfg.todoReflowShortcut)

        let registry = WindowManagerShortcutRegistry.allBindings(in: decoded)
        #expect(registry.count == cfg.shortcuts.count + 3)
    }

    @Test("Crash-safe native Command+Tab override persists marker before disabling and rolls back on failure")
    func crashSafeNativeHotKeyCoordinator() {
        var events: [String] = []
        var active = false
        var marker: (Bool, Bool)? = nil
        var hotKeys: [Int: Bool] = [1: true, 2: false]

        // 1. Success path: read -> saveMarker -> write(1,false) -> write(2,false)
        let ok = NativeHotKeyOverrideCoordinator.apply(
            override: true,
            isActive: { active },
            setActive: { active = $0 },
            readHotKey: { events.append("read:\($0)"); return hotKeys[$0] ?? true },
            writeHotKey: { id, val in events.append("write:\(id):\(val)"); hotKeys[id] = val; return true },
            readMarker: { marker },
            saveMarker: { a, b in events.append("save:\(a):\(b)"); marker = (a, b) },
            clearMarker: { events.append("clear"); marker = nil }
        )
        #expect(ok == true)
        #expect(active == true)
        #expect(events == ["read:1", "read:2", "save:true:false", "write:1:false", "write:2:false"])

        // 2. Restore restores exact original values (1 -> true, 2 -> false)
        events.removeAll()
        let restored = NativeHotKeyOverrideCoordinator.apply(
            override: false,
            isActive: { active },
            setActive: { active = $0 },
            readHotKey: { hotKeys[$0] ?? true },
            writeHotKey: { id, val in events.append("write:\(id):\(val)"); hotKeys[id] = val; return true },
            readMarker: { marker },
            saveMarker: { a, b in marker = (a, b) },
            clearMarker: { events.append("clear"); marker = nil }
        )
        #expect(restored == true)
        #expect(active == false)
        #expect(hotKeys[1] == true && hotKeys[2] == false)
        #expect(marker == nil)

        // 3. Partial write failure rolls back and clears marker
        events.removeAll()
        let failed = NativeHotKeyOverrideCoordinator.apply(
            override: true,
            isActive: { active },
            setActive: { active = $0 },
            readHotKey: { hotKeys[$0] ?? true },
            writeHotKey: { id, val in
                if id == 2 && !val { return false }
                hotKeys[id] = val
                return true
            },
            readMarker: { marker },
            saveMarker: { a, b in marker = (a, b) },
            clearMarker: { marker = nil }
        )
        #expect(failed == false)
        #expect(active == false)
        #expect(marker == nil)
        #expect(hotKeys[1] == true)
    }

    @Test("StackBadgeVisibilityStateMachine handles leave delays, click classification, and sanitizer cap")
    func stackBadgeVisibilityAndClamp() {
        var dirty = WindowManagerConfig()
        dirty.stackListLeaveDelaySec = 999
        #expect(WindowManagerConfigSanitizer.sanitize(dirty).stackListLeaveDelaySec == 5.0)

        let panel = CGRect(x: 100, y: 100, width: 200, height: 150)
        var sm = StackBadgeVisibilityStateMachine()
        // delay=0 closes immediately
        #expect(sm.evaluatePointer(at: CGPoint(x: 10, y: 10), panelFrame: panel, now: 1.0, leaveDelay: 0.0) == true)
        // Return inside delay cancels close
        #expect(sm.evaluatePointer(at: CGPoint(x: 10, y: 10), panelFrame: panel, now: 2.0, leaveDelay: 0.5) == false)
        #expect(sm.evaluatePointer(at: CGPoint(x: 150, y: 150), panelFrame: panel, now: 2.2, leaveDelay: 0.5) == false)
        // Staying outside past delay closes
        #expect(sm.evaluatePointer(at: CGPoint(x: 10, y: 10), panelFrame: panel, now: 3.0, leaveDelay: 0.5) == false)
        #expect(sm.evaluatePointer(at: CGPoint(x: 10, y: 10), panelFrame: panel, now: 3.6, leaveDelay: 0.5) == true)
        // Outside click closes immediately; click inside after return stays open
        #expect(sm.handleClick(at: CGPoint(x: 10, y: 10), panelFrame: panel) == true)
        #expect(sm.handleClick(at: CGPoint(x: 150, y: 150), panelFrame: panel) == false)
    }

    @Test("Todo Mode width units round-trip cleanly in both pixels and percent")
    func todoWidthUnitsRoundTrip() throws {
        var pxCfg = WindowManagerConfig()
        pxCfg.todoWidthUnit = .pixels
        pxCfg.todoWidth = 420
        let pxDecoded = try JSONDecoder().decode(WindowManagerConfig.self, from: JSONEncoder().encode(pxCfg))
        #expect(pxDecoded.todoWidthUnit == .pixels && pxDecoded.todoWidth == 420)

        var pctCfg = WindowManagerConfig()
        pctCfg.todoWidthUnit = .percent
        pctCfg.todoWidth = 30
        let pctDecoded = try JSONDecoder().decode(WindowManagerConfig.self, from: JSONEncoder().encode(pctCfg))
        #expect(pctDecoded.todoWidthUnit == .percent && pctDecoded.todoWidth == 30)
    }

    @Test("SnapEdgeDetector hits full screenFrame edges (Menu Bar, Dock) and WindowDragMovementDetector classifies gestures")
    func edgeDetectorWithFullScreenAndDragMovement() {
        let fullScreen = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let visibleWithBars = CGRect(x: 0, y: 68, width: 1440, height: 800) // Dock bottom 68pt, Menu Bar top 32pt
        let cfg = WindowManagerConfig()

        // Top edge inside Menu Bar
        let topMatch = SnapEdgeDetector.resolveAction(
            cursor: CGPoint(x: 720, y: 899),
            in: visibleWithBars,
            screenFrame: fullScreen,
            config: cfg
        )
        #expect(topMatch?.direction == .top)
        #expect(topMatch?.action == .maximize)

        // Bottom edge inside Dock
        let bottomMatch = SnapEdgeDetector.resolveAction(
            cursor: CGPoint(x: 720, y: 1),
            in: visibleWithBars,
            screenFrame: fullScreen,
            config: cfg
        )
        #expect(bottomMatch?.direction == .bottom)

        // Right edge
        let rightMatch = SnapEdgeDetector.resolveAction(
            cursor: CGPoint(x: 1439, y: 450),
            in: visibleWithBars,
            screenFrame: fullScreen,
            config: cfg
        )
        #expect(rightMatch?.direction == .right)
        #expect(rightMatch?.action == .rightHalf)

        // Drag movement classification
        let initial = CGRect(x: 100, y: 100, width: 800, height: 600)
        #expect(WindowDragMovementDetector.classify(initialFrame: initial, currentFrame: initial) == .stationary)
        #expect(WindowDragMovementDetector.classify(initialFrame: initial, currentFrame: initial.offsetBy(dx: 40, dy: 0)) == .moving)
        #expect(WindowDragMovementDetector.classify(initialFrame: initial, currentFrame: CGRect(x: 100, y: 100, width: 860, height: 600)) == .resizing)
    }
}
