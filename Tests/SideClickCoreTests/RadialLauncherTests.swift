import Carbon.HIToolbox
import CoreGraphics
import Foundation
import SideClickCore
import Testing

@Suite("App Wheel (Radial Launcher) Tests")
struct RadialLauncherTests {
    @Test("Default PoC config uses Fn hold-and-release at cursor with 5 predefined apps")
    func defaultPoCConfigMatchesRequirements() {
        let cfg = RadialLauncherConfig()
        #expect(cfg.isEnabled == true)
        #expect(cfg.trigger == .fnKey)
        #expect(cfg.activationMode == .holdAndRelease)
        #expect(cfg.positionMode == .atCursor)
        #expect(cfg.sourceMode == .customItems)

        let items = RadialLauncherConfig.defaultPoCItems(language: .turkish)
        #expect(items.count == 5)
        let bundleIDs = items.compactMap(\.bundleIdentifier)
        #expect(bundleIDs == [
            "com.google.Chrome",
            "com.apple.mail",
            "com.apple.calculator",
            "com.apple.systempreferences",
            "com.apple.finder"
        ])
        #expect(items[2].displayName == "Hesap Makinesi")
        #expect(items[3].displayName == "Sistem Ayarları")
    }

    @Test("RadialWheelMath computes slice angles, offsets, dead-zone, and outer tolerance accurately")
    func wheelMathGeometryAndHitTesting() {
        // 4 dilim: 0 = yukarı (12), 1 = sağ (3), 2 = aşağı (6), 3 = sol (9)
        let top = RadialWheelMath.itemOffset(index: 0, total: 4, ringMidRadius: 100)
        #expect(abs(top.x) < 0.001)
        #expect(abs(top.y + 100) < 0.001)

        let right = RadialWheelMath.itemOffset(index: 1, total: 4, ringMidRadius: 100)
        #expect(abs(right.x - 100) < 0.001)
        #expect(abs(right.y) < 0.001)

        // Merkez iptal deliği (< innerDeadZone) -> nil
        #expect(RadialWheelMath.sliceIndex(dx: 0, dy: 0, itemCount: 5, innerDeadZoneRadius: 50, outerMaxRadius: 200) == nil)
        #expect(RadialWheelMath.sliceIndex(dx: 20, dy: -20, itemCount: 5, innerDeadZoneRadius: 50, outerMaxRadius: 200) == nil)

        // Dış tolerans sınırı (> outerMaxRadius) -> nil
        #expect(RadialWheelMath.sliceIndex(dx: 0, dy: -260, itemCount: 5, innerDeadZoneRadius: 50, outerMaxRadius: 200) == nil)

        // 4 yönlü kesin dilim seçimi
        #expect(RadialWheelMath.sliceIndex(dx: 0, dy: -90, itemCount: 4, innerDeadZoneRadius: 40, outerMaxRadius: 200) == 0)
        #expect(RadialWheelMath.sliceIndex(dx: 90, dy: 0, itemCount: 4, innerDeadZoneRadius: 40, outerMaxRadius: 200) == 1)
        #expect(RadialWheelMath.sliceIndex(dx: 0, dy: 90, itemCount: 4, innerDeadZoneRadius: 40, outerMaxRadius: 200) == 2)
        #expect(RadialWheelMath.sliceIndex(dx: -90, dy: 0, itemCount: 4, innerDeadZoneRadius: 40, outerMaxRadius: 200) == 3)

        // NaN / Infinity koruması
        #expect(RadialWheelMath.sliceIndex(dx: .nan, dy: -80, itemCount: 5, innerDeadZoneRadius: 40) == nil)
        #expect(RadialWheelMath.sliceIndex(dx: .infinity, dy: 0, itemCount: 5, innerDeadZoneRadius: 40) == nil)
    }

    @Test("RadialWheelMath clamps panel origin inside visible screen bounds")
    func panelOriginClamping() {
        let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let size = CGSize(width: 300, height: 300)

        let centerOrigin = RadialWheelMath.clampedPanelOrigin(
            anchorCenter: CGPoint(x: 720, y: 450),
            panelSize: size,
            visibleFrame: screen
        )
        #expect(centerOrigin == CGPoint(x: 570, y: 300))

        let topRightClamped = RadialWheelMath.clampedPanelOrigin(
            anchorCenter: CGPoint(x: 1435, y: 895),
            panelSize: size,
            visibleFrame: screen,
            margin: 12
        )
        #expect(topRightClamped == CGPoint(x: 1128, y: 588))

        let bottomLeftClamped = RadialWheelMath.clampedPanelOrigin(
            anchorCenter: CGPoint(x: 5, y: 5),
            panelSize: size,
            visibleFrame: screen,
            margin: 12
        )
        #expect(bottomLeftClamped == CGPoint(x: 12, y: 12))
    }

    @Test("RadialWheelMath keyboard stepping and A-Z cycling navigation")
    func keyboardNavigationHelpers() {
        #expect(RadialWheelMath.steppedIndex(current: nil, delta: 1, count: 5) == 0)
        #expect(RadialWheelMath.steppedIndex(current: nil, delta: -1, count: 5) == 4)
        #expect(RadialWheelMath.steppedIndex(current: 4, delta: 1, count: 5) == 0)
        #expect(RadialWheelMath.steppedIndex(current: 0, delta: -1, count: 5) == 4)
        #expect(RadialWheelMath.steppedIndex(current: 0, delta: 1, count: 0) == nil)

        let names = ["Google Chrome", "Mail", "Calculator", "Calendar", "Finder"]
        #expect(RadialWheelMath.matchingIndex(forCharacter: "c", in: names, after: nil) == 2)
        #expect(RadialWheelMath.matchingIndex(forCharacter: "c", in: names, after: 2) == 3)
        #expect(RadialWheelMath.matchingIndex(forCharacter: "c", in: names, after: 3) == 2)
        #expect(RadialWheelMath.matchingIndex(forCharacter: "z", in: names, after: nil) == nil)
    }

    @Test("FnTriggerStateMachine handles Hold & Release, chord cancellation, and Tap to Toggle")
    func fnStateMachineTransitions() {
        var sm = FnTriggerStateMachine()

        // Hold & Release normal akışı
        #expect(sm.handleFlagsChanged(isFnPressed: true, hasOtherModifiers: false, mode: .holdAndRelease, isEnabled: true) == .openWheel)
        #expect(sm.isWheelActiveFromFn == true)
        #expect(sm.handleFlagsChanged(isFnPressed: false, hasOtherModifiers: false, mode: .holdAndRelease, isEnabled: true) == .commitAndCloseWheel)
        #expect(sm.isWheelActiveFromFn == false)

        // Hold & Release sırasında başka modifier (Fn + ⌘) basılırsa iptal et
        #expect(sm.handleFlagsChanged(isFnPressed: true, hasOtherModifiers: false, mode: .holdAndRelease, isEnabled: true) == .openWheel)
        #expect(sm.handleFlagsChanged(isFnPressed: true, hasOtherModifiers: true, mode: .holdAndRelease, isEnabled: true) == .cancelWheel)
        #expect(sm.handleFlagsChanged(isFnPressed: false, hasOtherModifiers: false, mode: .holdAndRelease, isEnabled: true) == .none)

        // Tap to Toggle temiz bas-bırak
        #expect(sm.handleFlagsChanged(isFnPressed: true, hasOtherModifiers: false, mode: .tapToToggle, isEnabled: true) == .none)
        #expect(sm.handleFlagsChanged(isFnPressed: false, hasOtherModifiers: false, mode: .tapToToggle, isEnabled: true) == .toggleWheel)

        // Tap to Toggle chord iptali
        #expect(sm.handleFlagsChanged(isFnPressed: true, hasOtherModifiers: false, mode: .tapToToggle, isEnabled: true) == .none)
        #expect(sm.handleFlagsChanged(isFnPressed: true, hasOtherModifiers: true, mode: .tapToToggle, isEnabled: true) == .none)
        #expect(sm.handleFlagsChanged(isFnPressed: false, hasOtherModifiers: false, mode: .tapToToggle, isEnabled: true) == .none)

        // Açıkken devre dışı bırakılırsa temiz iptal
        #expect(sm.handleFlagsChanged(isFnPressed: true, hasOtherModifiers: false, mode: .holdAndRelease, isEnabled: true) == .openWheel)
        #expect(sm.handleFlagsChanged(isFnPressed: true, hasOtherModifiers: false, mode: .holdAndRelease, isEnabled: false) == .cancelWheel)
    }

    @Test("ConfigStore persists v5 radialLauncher config and sanitizes extreme or untrusted inputs")
    func configStoreV5PersistenceAndSanitization() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("SideClickRadialTest-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = ConfigStore(fileURL: tempDir.appendingPathComponent("config.json"))
        let customTrigger = KeyCombo(keyCode: UInt16(kVK_Space), modifiers: [.option])
        let customFolder = RadialWheelItem(
            kind: .folder,
            displayName: "Projects",
            bundleIdentifier: nil,
            path: "/Users/Shared",
            hideOthersOnLaunch: false
        )
        let v5 = AppConfig(
            radialLauncher: RadialLauncherConfig(
                isEnabled: true,
                trigger: .keyCombo(customTrigger),
                activationMode: .tapToToggle,
                sourceMode: .runningApps,
                positionMode: .screenCenter,
                diameter: 320,
                ringThickness: 84,
                iconSize: 48,
                selectionTolerance: 180,
                showCenterLabel: false,
                showRunningDots: true,
                instantAppearance: false,
                items: [customFolder]
            )
        )
        try store.save(v5)
        let loaded = store.load()
        #expect(loaded.schemaVersion == AppConfig.currentSchemaVersion)
        #expect(loaded.radialLauncher.trigger == .keyCombo(customTrigger))
        #expect(loaded.radialLauncher.activationMode == .tapToToggle)
        #expect(loaded.radialLauncher.positionMode == .screenCenter)
        #expect(loaded.radialLauncher.items.count == 1)
        #expect(loaded.radialLauncher.items[0].kind == .folder)

        // Güvenlik sanitizasyonu: aşırı boyutlar, >16 öğe, geçersiz öğe ve modifier'sız kısayol
        var oversizedItems: [RadialWheelItem] = [
            RadialWheelItem(kind: .application, displayName: "Invalid Empty", bundleIdentifier: nil, path: nil)
        ]
        for i in 0..<25 {
            oversizedItems.append(
                RadialWheelItem(kind: .file, displayName: "Doc \(i)", bundleIdentifier: nil, path: "/tmp/doc-\(i).txt")
            )
        }
        let untrusted = AppConfig(
            radialLauncher: RadialLauncherConfig(
                trigger: .keyCombo(KeyCombo(keyCode: UInt16(kVK_ANSI_A), modifiers: [])),
                diameter: 9999,
                ringThickness: -50,
                iconSize: .nan,
                selectionTolerance: .infinity,
                items: oversizedItems
            )
        )
        let sanitized = ConfigStore.sanitize(untrusted)
        #expect(sanitized.radialLauncher.trigger == .fnKey)
        #expect(sanitized.radialLauncher.diameter == 420.0)
        #expect(sanitized.radialLauncher.ringThickness == 56.0)
        #expect(sanitized.radialLauncher.iconSize == RadialLauncherConfig.defaultIconSize)
        #expect(sanitized.radialLauncher.selectionTolerance == RadialLauncherConfig.defaultSelectionTolerance)
        #expect(sanitized.radialLauncher.items.count == RadialLauncherConfig.maxItemsCount)
    }

    @Test("AppLauncherService classifies folders, files, and resolves valid paths")
    func appLauncherServiceFileAndFolderItems() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("SideClickLauncherItem-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let tempFile = tempDir.appendingPathComponent("notes.txt")
        try Data("hello".utf8).write(to: tempFile)

        let folderItem = AppLauncherService.makeItem(from: tempDir)
        #expect(folderItem?.kind == .folder)
        #expect(folderItem != nil && AppLauncherService.resolveURL(for: folderItem!) != nil)

        let fileItem = AppLauncherService.makeItem(from: tempFile)
        #expect(fileItem?.kind == .file)
        #expect(fileItem?.displayName == "notes.txt")
        #expect(fileItem != nil && AppLauncherService.resolveURL(for: fileItem!) != nil)

        let missingItem = RadialWheelItem(kind: .file, displayName: "Ghost", path: "/nonexistent/sideclick-ghost.txt")
        #expect(AppLauncherService.resolveURL(for: missingItem) == nil)
    }

    @Test("RadialWheelSizePreset applies all 5 presets (Tiny to XLarge) and icon tiers accurately")
    func wheelSizePresetsAndTiers() {
        var cfg = RadialLauncherConfig()
        for preset in RadialWheelSizePreset.allCases {
            preset.apply(to: &cfg)
            #expect(preset.matches(cfg))
            for lang in AppLanguage.allCases {
                #expect(!preset.localizedTitle(language: lang).isEmpty)
            }
        }
        #expect(RadialWheelSizePreset.xlarge.diameter == 400.0)
        #expect(RadialWheelSizePreset.xlarge.ringThickness == 120.0)
        #expect(RadialWheelSizePreset.iconTier(for: 32) == .tiny)
        #expect(RadialWheelSizePreset.iconTier(for: 56) == .large)
        #expect(RadialWheelSizePreset.iconTier(for: 64) == .xlarge)
    }

    @Test("FnTriggerStateMachine supports Double-press and hold with timeout and chord cancellation")
    func fnDoublePressStateMachine() {
        var sm = FnTriggerStateMachine()

        // 1. İlk basış & bırakış menüyü açmaz
        #expect(sm.handleFlagsChanged(isFnPressed: true, hasOtherModifiers: false, mode: .holdAndRelease, isEnabled: true, doublePressToTrigger: true, timestamp: 10.0) == .none)
        #expect(sm.handleFlagsChanged(isFnPressed: false, hasOtherModifiers: false, mode: .holdAndRelease, isEnabled: true, doublePressToTrigger: true, timestamp: 10.10) == .none)

        // 2. 0.38sn içinde ikinci basışta basılı tut -> açar, bırakınca onaylayıp kapatır
        #expect(sm.handleFlagsChanged(isFnPressed: true, hasOtherModifiers: false, mode: .holdAndRelease, isEnabled: true, doublePressToTrigger: true, timestamp: 10.25) == .openWheel)
        #expect(sm.handleFlagsChanged(isFnPressed: false, hasOtherModifiers: false, mode: .holdAndRelease, isEnabled: true, doublePressToTrigger: true, timestamp: 11.00) == .commitAndCloseWheel)

        // 3. Süre aşımı (>0.38sn) yeni bir ilk basış sayılır
        #expect(sm.handleFlagsChanged(isFnPressed: true, hasOtherModifiers: false, mode: .holdAndRelease, isEnabled: true, doublePressToTrigger: true, timestamp: 20.0) == .none)
        #expect(sm.handleFlagsChanged(isFnPressed: false, hasOtherModifiers: false, mode: .holdAndRelease, isEnabled: true, doublePressToTrigger: true, timestamp: 20.10) == .none)
        #expect(sm.handleFlagsChanged(isFnPressed: true, hasOtherModifiers: false, mode: .holdAndRelease, isEnabled: true, doublePressToTrigger: true, timestamp: 20.70) == .none)
        #expect(sm.handleFlagsChanged(isFnPressed: false, hasOtherModifiers: false, mode: .holdAndRelease, isEnabled: true, doublePressToTrigger: true, timestamp: 20.75) == .none)

        // 4. Tap-to-toggle modunda çift basış toggleWheel üretir
        #expect(sm.handleFlagsChanged(isFnPressed: true, hasOtherModifiers: false, mode: .tapToToggle, isEnabled: true, doublePressToTrigger: true, timestamp: 30.0) == .none)
        #expect(sm.handleFlagsChanged(isFnPressed: false, hasOtherModifiers: false, mode: .tapToToggle, isEnabled: true, doublePressToTrigger: true, timestamp: 30.08) == .none)
        #expect(sm.handleFlagsChanged(isFnPressed: true, hasOtherModifiers: false, mode: .tapToToggle, isEnabled: true, doublePressToTrigger: true, timestamp: 30.20) == .none)
        #expect(sm.handleFlagsChanged(isFnPressed: false, hasOtherModifiers: false, mode: .tapToToggle, isEnabled: true, doublePressToTrigger: true, timestamp: 30.28) == .toggleWheel)
    }

    @Test("LaunchyWheelCodec imports Launchy JSON format with percent-encoded paths and folders, rejects unsafe schemes")
    func launchyCodecImportExportAndSecurity() throws {
        let launchyJSON = """
        [
          {
            "appData": {
              "activateAllWindows": false,
              "bundleId": "company.thebrowser.dia",
              "excludeFromRunningApps": true,
              "hideOtherApps": true,
              "hides": false,
              "launchArguments": "--ignored"
            },
            "url": "file:///Applications/Dia.app/"
          },
          {
            "appData": {
              "activateAllWindows": true,
              "bundleId": "com.microsoft.Outlook",
              "excludeFromRunningApps": false,
              "hideOtherApps": false,
              "hides": true,
              "launchArguments": ""
            },
            "url": "file:///Applications/Microsoft%20Outlook.app/"
          },
          {
            "url": "file:///Users/koray/Downloads/"
          },
          {
            "url": "https://evil.example/malicious.app"
          }
        ]
        """
        let imported = try LaunchyWheelCodec.importItems(from: Data(launchyJSON.utf8))
        #expect(imported.count == 3)
        #expect(imported[0].bundleIdentifier == "company.thebrowser.dia")
        #expect(imported[0].excludeFromRunningApps == true)
        #expect(imported[0].hideOthersOnLaunch == true)
        #expect(imported[1].path == "/Applications/Microsoft Outlook.app")
        #expect(imported[1].toggleHideIfFrontmost == true)
        #expect(imported[1].activateAllWindows == true)
        #expect(imported[2].kind == .folder)
        #expect(imported[2].displayName == "Downloads")
        #expect(imported[2].path == "/Users/koray/Downloads")

        // Round-trip export -> import
        let exported = try LaunchyWheelCodec.exportLaunchyJSON(imported)
        let roundTripped = try LaunchyWheelCodec.importItems(from: exported)
        #expect(roundTripped.count == 3)
        #expect(roundTripped[0].bundleIdentifier == "company.thebrowser.dia")
        #expect(roundTripped[2].kind == .folder)
    }

    @Test("RadialHapticPreset defaults to Light (25%) and RadialHapticStep resolves intensities safely")
    func hapticIntensityPresetsAndSanitization() {
        let defaultCfg = RadialLauncherConfig()
        #expect(defaultCfg.enableHapticFeedback == true)
        #expect(defaultCfg.hapticIntensity == RadialHapticPreset.light.intensity)
        #expect(RadialHapticPreset.light.matches(defaultCfg.hapticIntensity))

        #expect(RadialHapticStep.resolve(intensity: 0.25, enabled: false) == .none)
        #expect(RadialHapticStep.resolve(intensity: 0.0, enabled: true) == .none)
        #expect(RadialHapticStep.resolve(intensity: .nan, enabled: true) == .none)
        #expect(RadialHapticStep.resolve(intensity: 0.25, enabled: true) == .light)
        #expect(RadialHapticStep.resolve(intensity: 0.60, enabled: true) == .medium)
        #expect(RadialHapticStep.resolve(intensity: 0.80, enabled: true) == .strong)
        #expect(RadialHapticStep.resolve(intensity: 0.95, enabled: true) == .maximum)

        for preset in RadialHapticPreset.allCases {
            for lang in AppLanguage.allCases {
                #expect(!preset.localizedTitle(language: lang).isEmpty)
            }
        }

        let extreme = AppConfig(radialLauncher: RadialLauncherConfig(hapticIntensity: 99.0))
        #expect(ConfigStore.sanitize(extreme).radialLauncher.hapticIntensity == 1.0)
        let nanHaptic = AppConfig(radialLauncher: RadialLauncherConfig(hapticIntensity: .nan))
        #expect(ConfigStore.sanitize(nanHaptic).radialLauncher.hapticIntensity == RadialLauncherConfig.defaultHapticIntensity)
    }

    @Test("RadialAnimationSpeed durations are ordered and middleClickOpensWheel + openAppWheel work")
    func animationSpeedAndMiddleClickSettings() throws {
        #expect(RadialAnimationSpeed.fast.durationSeconds < RadialAnimationSpeed.medium.durationSeconds)
        #expect(RadialAnimationSpeed.medium.durationSeconds < RadialAnimationSpeed.slow.durationSeconds)
        for speed in RadialAnimationSpeed.allCases {
            for lang in AppLanguage.allCases {
                #expect(!speed.localizedTitle(language: lang).isEmpty)
            }
        }

        let defaultCfg = RadialLauncherConfig()
        #expect(defaultCfg.middleClickOpensWheel == false)
        #expect(defaultCfg.animationSpeed == .medium)

        // SystemAction.openAppWheel ön tanımlı uzun listede mevcut
        let flattened = SystemAction.groupedByCategory.flatMap(\.actions)
        #expect(flattened.contains(.openAppWheel))

        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("SideClickAnimSpeedTest-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = ConfigStore(fileURL: tempDir.appendingPathComponent("config.json"))
        var cfg = AppConfig()
        cfg.radialLauncher.middleClickOpensWheel = true
        cfg.radialLauncher.animationSpeed = .slow
        try store.save(cfg)
        let loaded = store.load()
        #expect(loaded.radialLauncher.middleClickOpensWheel == true)
        #expect(loaded.radialLauncher.animationSpeed == .slow)
    }
}
