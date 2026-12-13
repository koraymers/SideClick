import AppKit
import Carbon.HIToolbox
import CoreGraphics
import Foundation
import SideClickCore

private var passed = 0
private var failed = 0

@MainActor
private func check(_ condition: Bool, _ name: String) {
    if condition {
        passed += 1
        print("  PASS: \(name)")
    } else {
        failed += 1
        print("  FAIL: \(name)")
    }
}

private func makePolicy(
    buttonRemapping: Bool = true,
    smooth: Bool = true,
    reverse: Bool = false,
    reverseHorizontal: Bool = false,
    blockHorizontal: Bool = false,
    step: Double = 35.0,
    speed: Double = 3.0,
    duration: Double = 2.2
) -> EffectiveAppPolicy {
    EffectiveAppPolicy(
        buttonRemappingEnabled: buttonRemapping,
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

print("=== Running SideClickCore Exhaustive Unit Test Suite ===")

// 1. Localization (6 Languages: TR / EN / ES / zh-Hans / DE / FR + Theme + ScrollPresets)
print("\n[1] Localization (6 Languages), Themes & ScrollPresets")
do {
    check(AppLanguage.allCases.count == 6, "Supports all 6 languages (TR, EN, ES, zh-Hans, DE, FR)")
    check(AppLanguage.resolve(preferredLanguages: ["tr-TR", "en-US"]) == .turkish, "Resolves tr-TR to Turkish")
    check(AppLanguage.resolve(preferredLanguages: ["en-US", "tr-TR"]) == .english, "Resolves en-US to English")
    check(AppLanguage.resolve(preferredLanguages: ["es-ES", "en-US"]) == .spanish, "Resolves es-ES to Spanish")
    check(AppLanguage.resolve(preferredLanguages: ["zh-Hans-CN", "en-US"]) == .simplifiedChinese, "Resolves zh-Hans-CN to Simplified Chinese")
    check(AppLanguage.resolve(preferredLanguages: ["zh-CN"]) == .simplifiedChinese, "Resolves zh-CN to Simplified Chinese")
    check(AppLanguage.resolve(preferredLanguages: ["de-DE", "en-US"]) == .german, "Resolves de-DE to German")
    check(AppLanguage.resolve(preferredLanguages: ["fr-FR", "en-US"]) == .french, "Resolves fr-FR to French")
    check(AppLanguage.resolve(preferredLanguages: ["ja-JP", "ko-KR"]) == .english, "Falls back to English for unsupported languages (ja-JP/ko-KR)")
    check(AppLanguage.resolve(preferredLanguages: []) == .english, "Empty preferredLanguages falls back to English")

    AppLanguage.setOverride(.german)
    check(AppLanguage.current == .german, "Language override switches to German")
    AppLanguage.setOverride(.french)
    check(AppLanguage.current == .french, "Language override switches to French")
    AppLanguage.setOverride(nil)

    let allKeysNonEmpty = L10nKey.allCases.allSatisfy { key in
        AppLanguage.allCases.allSatisfy { lang in
            !L10n.text(key, language: lang).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }
    check(allKeysNonEmpty, "All \(L10nKey.allCases.count) L10nKeys non-empty in all 6 languages (TR/EN/ES/zh-Hans/DE/FR)")

    check(SystemAction.appExpose.localizedTitle(language: .turkish).contains("Uygulama Pencerelerini")
          && SystemAction.appExpose.localizedTitle(language: .english).contains("Show App Windows")
          && SystemAction.appExpose.localizedTitle(language: .spanish).contains("Mostrar ventanas")
          && SystemAction.appExpose.localizedTitle(language: .simplifiedChinese).contains("显示当前应用所有窗口")
          && SystemAction.appExpose.localizedTitle(language: .german).contains("App-Fenster anzeigen")
          && SystemAction.appExpose.localizedTitle(language: .french).contains("Afficher les fenêtres"),
          "App Exposé clearly explained in all 6 languages")

    check(AppLanguage.allCases.allSatisfy { SystemAction.browserMiddleClick.localizedCategory(language: $0) == L10n.text(.catNavigation, language: $0) },
          "Browser Middle Click categorized under Navigation in all 6 languages")

    check(AppAccentColor.allCases.count == 8 && AppAccentColor.allCases.allSatisfy { c in
        c.hexString.hasPrefix("#") && AppLanguage.allCases.allSatisfy { !c.localizedTitle(language: $0).isEmpty }
    }, "All 8 Theme Accent Colors localized in 6 languages")

    check(AppSurfaceStyle.frostedGlass.usesFrostedBlur && !AppSurfaceStyle.classicSystem.usesFrostedBlur, "SurfaceStyle frosted blur flags accurate")
    check(ThemeConfig().accentColor == .amber, "Default ThemeConfig accent color is Amber (Yellow)")
    check(ScrollPreset.iphoneWeighted.matches(ScrollConfig()), "Default ScrollConfig matches iPhone Feel (Heavy) preset")

    var presetScroll = ScrollConfig(reverseScrollEnabled: true)
    let allScrollPresetsOk = ScrollPreset.allCases.count == 5
        && ScrollPreset.iphoneWeighted.duration > ScrollPreset.defaultBalanced.duration
        && ScrollPreset.allCases.allSatisfy { preset in
            preset.apply(to: &presetScroll)
            return preset.matches(presetScroll) && presetScroll.reverseScrollEnabled
        }
    check(allScrollPresetsOk, "All 5 ScrollPresets (including iPhone weighted) apply & match while preserving reverseScroll")

    check(L10n.presetConfirmMessage(presetTitle: "Media", existingCount: 3, language: .turkish).contains("3")
          && L10n.presetConfirmMessage(presetTitle: "Media", existingCount: 3, language: .spanish).contains("3")
          && L10n.presetConfirmMessage(presetTitle: "Media", existingCount: 3, language: .simplifiedChinese).contains("3"),
          "Preset overwrite confirmation message localized in all languages")

    check(L10n.extraMouseButton(6, language: .turkish) == "Ekstra Tuş #6", "extraMouseButton Turkish")
    check(L10n.extraMouseButton(6, language: .english) == "Extra Button #6", "extraMouseButton English")
    check(L10n.extraMouseButton(6, language: .spanish) == "Botón extra #6", "extraMouseButton Spanish")
    check(L10n.extraMouseButton(6, language: .simplifiedChinese) == "扩展按键 #6", "extraMouseButton Simplified Chinese")
    check(L10n.activeShortcutsStatus(3, language: .turkish) == "Aktif (3 kısayol)", "activeShortcutsStatus Turkish")
    check(L10n.activeShortcutsStatus(3, language: .english) == "Active (3 shortcuts)", "activeShortcutsStatus English")
    check(L10n.appsCount(1, language: .english) == "1 app" && L10n.appsCount(3, language: .english) == "3 apps", "appsCount singular/plural English")
    check(L10n.recordsCount(1, language: .english) == "1 event" && L10n.recordsCount(2, language: .turkish) == "2 kayıt", "recordsCount TR/EN")
    check(L10n.mediaKeyCaptured("Volume Up", language: .english).contains("Volume Up"), "mediaKeyCaptured formats action")
    check(L10n.presetApplied("Std", language: .turkish).contains("Std"), "presetApplied formats preset")
    check(L10n.exceptionAdded("Safari", language: .english).contains("Safari"), "exceptionAdded formats app name")
    check(L10n.exportedFile("cfg.json", language: .turkish).contains("cfg.json"), "exportedFile formats filename")
    check(L10n.importedSummary(mappings: 3, exceptions: 1, language: .english).contains("3"), "importedSummary formats counts")

    let trigger = MouseTrigger(buttonNumber: 3, modifiers: [.command])
    check(trigger.localizedTitle(language: .turkish) == "⌘ + Yan Tuş 1 (Geri)", "MouseTrigger localizes to Turkish")
    check(trigger.localizedTitle(language: .english) == "⌘ + Side Button 1 (Back)", "MouseTrigger localizes to English")
    check(ShortcutAction.disabled.localizedTitle(language: .english) == "Suppress Click", "ShortcutAction.disabled localizes to English")
    check(ScrollModifierKey.none.localizedTitle(language: .english) == "Off" && ScrollModifierKey.none.localizedTitle(language: .turkish) == "Kapalı", "ScrollModifierKey localizes TR/EN")
    check(ExceptionListMode.blacklist.localizedTitle(language: .english) == "Blacklist" && ExceptionListMode.whitelist.localizedTitle(language: .turkish).contains("Beyaz"), "ExceptionListMode localizes TR/EN")

    var modelsLocalized = true
    for lang in AppLanguage.allCases {
        let grouped = SystemAction.groupedByCategory(language: lang)
        if grouped.reduce(0, { $0 + $1.actions.count }) != SystemAction.allCases.count { modelsLocalized = false }
        for action in SystemAction.allCases where action.localizedTitle(language: lang).isEmpty || action.localizedCategory(language: lang).isEmpty {
            modelsLocalized = false
        }
        for preset in MappingPreset.allCases where preset.localizedTitle(language: lang).isEmpty || preset.localizedSubtitle(language: lang).isEmpty || preset.localizedMappings(language: lang).isEmpty {
            modelsLocalized = false
        }
        for kind in MouseMonitorEntry.Kind.allCases where kind.localizedTitle(language: lang).isEmpty {
            modelsLocalized = false
        }
    }
    check(modelsLocalized, "All 50 SystemActions, Presets & MonitorKinds localize cleanly in all 4 languages")
}

// 2. Permissions, Modifiers, KeyCodes & Core Helpers
print("\n[2] Permissions, Modifiers, KeyCodes & Helpers")
do {
    let none = PermissionStatus(accessibilityGranted: false, postEventGranted: false, inputMonitoringGranted: false, canCreateEventTap: false)
    check(!none.minimumGranted && !none.allGranted && none.needsInputMonitoring, "PermissionStatus: none granted")

    let scoped = PermissionStatus(accessibilityGranted: false, postEventGranted: false, inputMonitoringGranted: false, canCreateEventTap: true)
    check(scoped.minimumGranted && scoped.allGranted && !scoped.needsInputMonitoring, "PermissionStatus: macOS 27 per-app tap counts as granted")

    let postOnly = PermissionStatus(accessibilityGranted: false, postEventGranted: true, inputMonitoringGranted: false, canCreateEventTap: false)
    check(postOnly.minimumGranted && !postOnly.allGranted && postOnly.needsInputMonitoring, "PermissionStatus: postEvent only satisfies minimumGranted")

    check(
        none.shouldPresentOnboarding(hasCompletedOnboarding: false) &&
        !none.shouldPresentOnboarding(hasCompletedOnboarding: true) &&
        !scoped.shouldPresentOnboarding(hasCompletedOnboarding: false) &&
        !postOnly.shouldPresentOnboarding(hasCompletedOnboarding: false),
        "PermissionStatus: shouldPresentOnboarding skips onboarding when granted or already completed"
    )

    let allMods: ModifierFlags = [.control, .option, .shift, .command]
    check(allMods.displaySymbols == "⌃⌥⇧⌘" && allMods.specificityCount == 4, "ModifierFlags displaySymbols & specificityCount")
    check(ModifierFlags(cgEventFlags: allMods.cgEventFlags) == allMods, "ModifierFlags CGEventFlags round-trip")
    check(ModifierFlags(nsEventFlags: [.command, .shift]) == [.command, .shift], "ModifierFlags NSEvent.ModifierFlags conversion")

    check(KeyCodeLookup.displayName(for: UInt16(kVK_ANSI_A)) == "A" && KeyCodeLookup.displayName(for: UInt16(kVK_ANSI_Z)) == "Z", "KeyCodeLookup A-Z")
    check(KeyCodeLookup.displayName(for: UInt16(kVK_ANSI_0)) == "0" && KeyCodeLookup.displayName(for: UInt16(kVK_ANSI_9)) == "9", "KeyCodeLookup 0-9")
    check(KeyCodeLookup.displayName(for: UInt16(kVK_F1)) == "F1" && KeyCodeLookup.displayName(for: UInt16(kVK_F11)) == "F11" && KeyCodeLookup.displayName(for: UInt16(kVK_F12)) == "F12" && KeyCodeLookup.displayName(for: UInt16(kVK_F20)) == "F20", "KeyCodeLookup F1-F20")
    let allF1ToF12Valid = KeyCodeLookup.functionKeysF1ToF12.count == 12 && KeyCodeLookup.functionKeysF1ToF12.enumerated().allSatisfy { idx, item in
        item.label == "F\(idx + 1)" && KeyCodeLookup.displayName(for: item.keyCode) == "F\(idx + 1)"
    }
    check(allF1ToF12Valid, "All F1...F12 function keys listed and mapped accurately")
    check(KeyCodeLookup.displayName(for: UInt16(kVK_ISO_Section)) == "§" && KeyCodeLookup.displayName(for: UInt16(kVK_ANSI_KeypadDecimal)) == "Num." && KeyCodeLookup.displayName(for: 160) == "Mission Control", "ISO Section, Numpad Decimal & Apple extended keycodes")
    check(KeyCodeLookup.displayName(for: UInt16(kVK_LeftArrow)) == "←" && KeyCodeLookup.displayName(for: UInt16(kVK_Return)) == "↩" && KeyCodeLookup.displayName(for: UInt16(kVK_ANSI_Keypad5)) == "Num5" && KeyCodeLookup.displayName(for: 999) == "Key(999)", "KeyCodeLookup arrows, return, keypad & fallback")

    let modCodes = [kVK_Command, kVK_RightCommand, kVK_Shift, kVK_RightShift, kVK_Option, kVK_RightOption, kVK_Control, kVK_RightControl, kVK_CapsLock, kVK_Function]
    check(modCodes.allSatisfy { KeyCodeLookup.isModifierKeyCode(UInt16($0)) } && !KeyCodeLookup.isModifierKeyCode(UInt16(kVK_F12)), "KeyCodeLookup detects all 10 modifier keycodes")

    check(MouseButtonLabel.shortBadge(for: 2) == "M3" && MouseButtonLabel.shortBadge(for: 3) == "M4" && MouseButtonLabel.shortBadge(for: 4) == "M5" && MouseButtonLabel.shortBadge(for: 8) == "B8", "MouseButtonLabel shortBadges")

    let engine = ScrollEngine()
    engine.stop()
    engine.stop()
    let tapMgr = EventTapManager(config: AppConfig())
    tapMgr.updateConfig(AppConfig(isPaused: true))
    tapMgr.setButtonCaptureMode(true)
    tapMgr.setButtonCaptureMode(false)
    tapMgr.setMonitorLoggingEnabled(true)
    tapMgr.setMonitorLoggingEnabled(false)
    tapMgr.stop()
    check(tapMgr.state == .stopped, "ScrollEngine & EventTapManager lifecycle helpers are idempotent")

    check(DeveloperContact.developerName == "Koray Mersinli" && DeveloperContact.developerEmail == "koray.mers@outlook.com", "DeveloperContact stores Koray Mersinli & koray.mers@outlook.com")
    check(DeveloperContact.buyMeACoffeeURL?.absoluteString == "https://buymeacoffee.com/koraymers", "DeveloperContact provides valid Buy Me a Coffee URL")
    let directMail = DeveloperContact.directEmailURL(subject: "SideClick Feedback")
    check(directMail?.scheme == "mailto" && (directMail?.absoluteString.hasPrefix("mailto:koray.mers@outlook.com") ?? false), "directEmailURL creates valid mailto:koray.mers@outlook.com URL")
    let fbMail = DeveloperContact.feedbackEmailURL(
        category: .featureRequest,
        subject: "Yeni özellik",
        message: "Çok güzel olmuş!",
        appVersion: "1.0.0",
        osVersion: "macOS 27.3",
        includeSystemInfo: true,
        language: .turkish
    )
    let fbComps = fbMail.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }
    let fbBody = fbComps?.queryItems?.first(where: { $0.name == "body" })?.value ?? ""
    check(fbMail?.scheme == "mailto" && fbBody.contains("Çok güzel olmuş!") && fbBody.contains("SideClick 1.0.0"), "feedbackEmailURL encodes Turkish text and optional system info")
    let categoriesLocalized = DeveloperContact.FeedbackCategory.allCases.allSatisfy { cat in
        AppLanguage.allCases.allSatisfy { !cat.localizedTitle(language: $0).isEmpty }
    }
    check(categoriesLocalized, "All FeedbackCategory titles localized in all 6 languages")
}

// 3. RuleMatcher & Safety Guard
print("\n[3] RuleMatcher & Button Safety")
do {
    let config = AppConfig(
        isPaused: false,
        mappings: [
            ButtonMapping(trigger: MouseTrigger(buttonNumber: 0), action: .disabled),
            ButtonMapping(trigger: MouseTrigger(buttonNumber: 1), action: .disabled)
        ]
    )
    check(RuleMatcher.match(buttonNumber: 0, modifiers: [], in: config) == nil, "Left click (0) is protected")
    check(RuleMatcher.match(buttonNumber: 1, modifiers: [], in: config) == nil, "Right click (1) is protected")
    check(!MouseButtonLabel.isRemappable(-1) && !MouseButtonLabel.isRemappable(32), "Out-of-range button numbers rejected")
    check(MouseButtonLabel.isRemappable(2) && MouseButtonLabel.isRemappable(31), "Buttons 2...31 are remappable")

    let paused = AppConfig(
        isPaused: true,
        mappings: [ButtonMapping(trigger: MouseTrigger(buttonNumber: 3), action: .systemAction(.navigateBack))]
    )
    check(RuleMatcher.match(buttonNumber: 3, modifiers: [], in: paused) == nil, "Paused config ignores triggers")

    let disabled = AppConfig(
        isPaused: false,
        mappings: [ButtonMapping(trigger: MouseTrigger(buttonNumber: 3), action: .systemAction(.navigateBack), isEnabled: false)]
    )
    check(RuleMatcher.match(buttonNumber: 3, modifiers: [], in: disabled) == nil, "Disabled mapping is ignored")

    let plain = ButtonMapping(trigger: MouseTrigger(buttonNumber: 3, modifiers: []), action: .systemAction(.navigateBack))
    let withCmd = ButtonMapping(
        trigger: MouseTrigger(buttonNumber: 3, modifiers: [.command]),
        action: .keyCombo(KeyCombo(keyCode: UInt16(kVK_ANSI_C), modifiers: [.command]))
    )
    let withAllMods = ButtonMapping(
        trigger: MouseTrigger(buttonNumber: 4, modifiers: [.control, .option, .shift, .command]),
        action: .systemAction(.doubleClick)
    )
    let multi = AppConfig(isPaused: false, mappings: [plain, withCmd, withAllMods])

    check(RuleMatcher.match(buttonNumber: 3, modifiers: [], in: multi)?.id == plain.id, "Plain side button matches plain rule")
    check(RuleMatcher.match(buttonNumber: 3, modifiers: [.command], in: multi)?.id == withCmd.id, "Cmd + side button matches Cmd rule")
    check(RuleMatcher.match(buttonNumber: 3, modifiers: [.shift], in: multi) == nil, "Unmapped Shift + side button does not match")
    check(RuleMatcher.match(buttonNumber: 4, modifiers: .allSupported, in: multi)?.id == withAllMods.id, "All 4 modifiers match accurately")
}

// 4. ScrollEngine (Mos Smooth / Reverse / Toggle / Dash / Block / Trackpad Bypass)
print("\n[4] ScrollEngine (Mos Scroll Features)")
do {
    let scrollCfg = ScrollConfig(
        smoothScrollEnabled: true,
        reverseScrollEnabled: true,
        reverseHorizontalEnabled: false,
        blockHorizontalEnabled: true,
        horizontalToggleKey: .shift,
        dashKey: .option,
        dashMultiplier: 4.0,
        blockSmoothKey: .control
    )
    let fullPolicy = makePolicy(smooth: true, reverse: true, reverseHorizontal: false, blockHorizontal: true)

    check(ScrollEngine.transformTick(ScrollTickInput(rawLineY: -5, isContinuous: true), scrollConfig: scrollCfg, policy: fullPolicy) == .passThrough, "Trackpad continuous scroll passes through untouched")
    check(ScrollEngine.transformTick(ScrollTickInput(rawLineY: -5, scrollPhase: 2), scrollConfig: scrollCfg, policy: fullPolicy) == .passThrough, "Scroll phase event passes through untouched")
    check(ScrollEngine.transformTick(ScrollTickInput(rawLineY: -5, momentumPhase: 1), scrollConfig: scrollCfg, policy: fullPolicy) == .passThrough, "Momentum phase event passes through untouched")
    check(ScrollEngine.transformTick(ScrollTickInput(rawLineY: 0, rawLineX: 0), scrollConfig: scrollCfg, policy: fullPolicy) == .passThrough, "Zero-delta scroll passes through")

    let inactivePolicy = makePolicy(buttonRemapping: false, smooth: false, reverse: false, reverseHorizontal: false, blockHorizontal: false)
    check(ScrollEngine.transformTick(ScrollTickInput(rawLineY: -3, modifiers: [.shift, .option]), scrollConfig: scrollCfg, policy: inactivePolicy) == .passThrough, "Disabled policy passes through even with Shift/Option held")

    check(ScrollEngine.transformTick(ScrollTickInput(rawLineY: -2), scrollConfig: scrollCfg, policy: fullPolicy) == .enqueueSmooth(deltaY: 2, deltaX: 0, dashFactor: 1.0, isDashActive: false, isHorizontalToggled: false), "Reverse + Smooth inverts vertical delta")

    let reverseHorizPolicy = makePolicy(smooth: false, reverse: false, reverseHorizontal: true, blockHorizontal: false)
    check(ScrollEngine.transformTick(ScrollTickInput(rawLineY: 0, rawLineX: 3), scrollConfig: scrollCfg, policy: reverseHorizPolicy) == .emitDirectLine(deltaY: 0, deltaX: -3, isDashActive: false, isHorizontalToggled: false), "Reverse horizontal inverts X axis")

    let blockOnlyPolicy = makePolicy(smooth: false, reverse: false, blockHorizontal: true)
    check(ScrollEngine.transformTick(ScrollTickInput(rawLineY: 0, rawLineX: 4), scrollConfig: scrollCfg, policy: blockOnlyPolicy) == .swallowSilently, "Block horizontal swallows pure horizontal tick")
    check(ScrollEngine.transformTick(ScrollTickInput(rawLineY: -2, rawLineX: 5), scrollConfig: scrollCfg, policy: blockOnlyPolicy) == .emitDirectLine(deltaY: -2, deltaX: 0, isDashActive: false, isHorizontalToggled: false), "Block horizontal strips X while preserving Y")

    check(ScrollEngine.transformTick(ScrollTickInput(rawLineY: -3, modifiers: [.shift]), scrollConfig: scrollCfg, policy: fullPolicy) == .enqueueSmooth(deltaY: 0, deltaX: -3, dashFactor: 1.0, isDashActive: false, isHorizontalToggled: true), "Toggle key (Shift) maps vertical scroll to horizontal")
    check(ScrollEngine.transformTick(ScrollTickInput(rawLineY: -2, modifiers: [.option]), scrollConfig: scrollCfg, policy: fullPolicy) == .enqueueSmooth(deltaY: 2, deltaX: 0, dashFactor: 4.0, isDashActive: true, isHorizontalToggled: false), "Dash key (Option) applies dashMultiplier")
    check(ScrollEngine.transformTick(ScrollTickInput(rawLineY: -2, modifiers: [.control, .option]), scrollConfig: scrollCfg, policy: fullPolicy) == .emitDirectLine(deltaY: 8, deltaX: 0, isDashActive: true, isHorizontalToggled: false), "Block Smooth (Control) bypasses smoothing while preserving Reverse & Dash")

    let fastStep = ScrollEngine.computeSmoothingStep(remaining: 100.0, duration: 0.8)
    let slowStep = ScrollEngine.computeSmoothingStep(remaining: 100.0, duration: 4.0)
    check(fastStep.emit > slowStep.emit && fastStep.emit + fastStep.nextRemaining == 100.0, "Smoothing step respects duration and conserves distance")

    var rem = -120.0
    var emitted = 0.0
    var frames = 0
    var noOvershoot = true
    while rem != 0 && frames < 300 {
        let s = ScrollEngine.computeSmoothingStep(remaining: rem, duration: 2.2)
        if s.emit > 0 { noOvershoot = false }
        emitted += s.emit
        rem = s.nextRemaining
        frames += 1
    }
    check(rem == 0 && noOvershoot && frames > 10 && frames < 200 && abs(emitted - (-120.0)) < 0.4, "Smooth scroll converges monotonically without overshoot")
    check(!ScrollModifierKey.none.isActive(in: .allSupported) && ScrollModifierKey.shift.isActive(in: [.shift]) && ScrollModifierKey.command.isActive(in: [.command, .option]), "ScrollModifierKey matches flags accurately")
}

// 5. App Exceptions (Blacklist / Whitelist / Paused / Custom Physics)
print("\n[5] App Exceptions & EffectiveAppPolicy")
do {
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
    let blacklist = AppConfig(
        isPaused: false,
        scroll: ScrollConfig(smoothScrollEnabled: true, reverseScrollEnabled: true, reverseHorizontalEnabled: true, step: 40.0, speed: 5.0, duration: 2.5),
        exceptions: ExceptionConfig(mode: .blacklist, apps: [figma])
    )

    let figmaPolicy = EffectiveAppPolicy.resolve(bundleIdentifier: "com.figma.Desktop", config: blacklist)
    check(figmaPolicy.matchedExceptionName == "Figma" && !figmaPolicy.smoothScrollEnabled && !figmaPolicy.reverseScrollEnabled && !figmaPolicy.reverseHorizontalEnabled && figmaPolicy.buttonRemappingEnabled && figmaPolicy.step == 20.0 && figmaPolicy.speed == 2.0 && figmaPolicy.duration == 1.1, "Blacklist exception overrides smooth/reverse/physics")

    let safariPolicy = EffectiveAppPolicy.resolve(bundleIdentifier: "com.apple.Safari", config: blacklist)
    check(safariPolicy.matchedExceptionName == nil && safariPolicy.smoothScrollEnabled && safariPolicy.reverseScrollEnabled && safariPolicy.buttonRemappingEnabled && safariPolicy.step == 40.0, "Blacklist non-listed app inherits global settings")

    var whitelist = blacklist
    whitelist.exceptions.mode = .whitelist
    let safariWhitelist = EffectiveAppPolicy.resolve(bundleIdentifier: "com.apple.Safari", config: whitelist)
    check(!safariWhitelist.smoothScrollEnabled && !safariWhitelist.reverseScrollEnabled && !safariWhitelist.buttonRemappingEnabled, "Whitelist disables all features for non-listed apps")

    var pausedConfig = blacklist
    pausedConfig.isPaused = true
    let pausedSafari = EffectiveAppPolicy.resolve(bundleIdentifier: "com.apple.Safari", config: pausedConfig)
    check(!pausedSafari.smoothScrollEnabled && !pausedSafari.reverseScrollEnabled && !pausedSafari.buttonRemappingEnabled, "Paused state overrides all policies to disabled")
}

// 6. Predefined SystemActions, Presets & Media Key Capture Parsing
print("\n[6] Predefined Actions, Presets & Media Key Capture")
do {
    let grouped = SystemAction.groupedByCategory.flatMap(\.actions)
    check(grouped.count == SystemAction.allCases.count && Set(grouped).count == SystemAction.allCases.count, "All 47 SystemActions uniquely categorized")
    check(SystemAction.allCases.allSatisfy { !$0.title.isEmpty && !$0.category.isEmpty && !$0.sfSymbolName.isEmpty }, "All SystemActions have valid title/category/SF Symbol")

    let expectedInternal: Set<SystemAction> = [.toggleSmoothScroll, .toggleReverseScroll, .openMonitor, .openAppWheel]
    check(Set(SystemAction.allCases.filter(\.isInternalSideClickAction)) == expectedInternal, "Exactly 4 internal SideClick control actions flagged")

    var allPresetsValid = true
    for preset in MappingPreset.allCases {
        var seen = Set<MouseTrigger>()
        if preset.mappings.isEmpty { allPresetsValid = false }
        for m in preset.mappings {
            if !MouseButtonLabel.isRemappable(m.trigger.buttonNumber) || !seen.insert(m.trigger).inserted {
                allPresetsValid = false
            }
        }
    }
    check(allPresetsValid, "All MappingPresets have safe, conflict-free triggers")

    let mediaCases: [(Int, SystemAction)] = [
        (0, .volumeUp), (1, .volumeDown), (2, .brightnessUp), (3, .brightnessDown),
        (7, .volumeMute), (16, .mediaPlayPause), (17, .mediaNext), (18, .mediaPrevious),
        (19, .mediaNext), (20, .mediaPrevious), (21, .keyboardBrightnessUp), (22, .keyboardBrightnessDown)
    ]
    let allMediaParsed = mediaCases.allSatisfy { code, expected in
        let d = ShortcutCaptureSession.parseSystemDefinedKey(data1: (code << 16) | 0x0A00)
        let u = ShortcutCaptureSession.parseSystemDefinedKey(data1: (code << 16) | 0x0B00)
        return d?.action == expected && d?.isKeyDown == true && u?.action == expected && u?.isKeyDown == false
    }
    check(allMediaParsed, "ShortcutCaptureSession parses all 12 NX_KEYTYPE codes (F1/F2/F5-F12) for keyDown & keyUp")

    let specialVirtualOk =
        ShortcutCaptureSession.mapSpecialVirtualKey(keyCode: 145, modifiers: []) == .brightnessDown &&
        ShortcutCaptureSession.mapSpecialVirtualKey(keyCode: 144, modifiers: []) == .brightnessUp &&
        ShortcutCaptureSession.mapSpecialVirtualKey(keyCode: 160, modifiers: []) == .missionControl &&
        ShortcutCaptureSession.mapSpecialVirtualKey(keyCode: 131, modifiers: []) == .launchpad &&
        ShortcutCaptureSession.mapSpecialVirtualKey(keyCode: 177, modifiers: []) == .spotlight &&
        ShortcutCaptureSession.mapSpecialVirtualKey(keyCode: UInt16(kVK_VolumeUp), modifiers: []) == .volumeUp &&
        ShortcutCaptureSession.mapSpecialVirtualKey(keyCode: UInt16(kVK_VolumeDown), modifiers: []) == .volumeDown &&
        ShortcutCaptureSession.mapSpecialVirtualKey(keyCode: UInt16(kVK_Mute), modifiers: []) == .volumeMute &&
        ShortcutCaptureSession.mapSpecialVirtualKey(keyCode: 160, modifiers: [.command]) == nil
    check(specialVirtualOk, "Maps Apple top-row F1–F4 special virtual keys and external keyboard volume keys")
    check(ShortcutCaptureSession.parseSystemDefinedKey(data1: (0 << 16) | 0x0C00) == nil && ShortcutCaptureSession.parseSystemDefinedKey(data1: (99 << 16) | 0x0A00) == nil, "Rejects invalid states and unknown media keycodes")
}

// 7. ConfigStore Persistence, v1 Migration & Safety Filter
print("\n[7] ConfigStore & JSON Migration")
do {
    let dir = FileManager.default.temporaryDirectory
        .appendingPathComponent("SideClickVerify-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }

    let store = ConfigStore(fileURL: dir.appendingPathComponent("config.json"))
    let initial = store.load()
    check(initial.schemaVersion == AppConfig.currentSchemaVersion && initial.mappings.count == AppConfig.defaultMappings.count, "Missing config initializes v2 defaults")

    let custom = AppConfig(
        schemaVersion: AppConfig.currentSchemaVersion,
        isPaused: true,
        mappings: [
            ButtonMapping(
                trigger: MouseTrigger(buttonNumber: 4, modifiers: [.command, .option]),
                action: .keyCombo(KeyCombo(keyCode: UInt16(kVK_ANSI_V), modifiers: [.command])),
                isEnabled: true,
                note: "Yapıştır"
            ),
            ButtonMapping(
                trigger: MouseTrigger(buttonNumber: 5),
                action: .systemAction(.doubleClick),
                isEnabled: true,
                note: "Çift tık"
            )
        ],
        scroll: ScrollConfig(smoothScrollEnabled: true, reverseScrollEnabled: true, step: 45.0, speed: 4.0, duration: 2.5, dashMultiplier: 5.0),
        exceptions: ExceptionConfig(
            mode: .blacklist,
            apps: [AppException(bundleIdentifier: "com.apple.Terminal", appName: "Terminal", smoothScrollEnabled: false, customStep: 25.0)]
        )
    )
    try store.save(custom)
    check(store.load() == custom, "ConfigStore save/load round-trip preserves full v2 config")

    let legacyV1 = Data(#"{"schemaVersion":1,"isPaused":false,"mappings":[]}"#.utf8)
    let migrated = try store.importConfig(from: legacyV1)
    check(migrated.schemaVersion == AppConfig.currentSchemaVersion && migrated.scroll == ScrollConfig() && migrated.exceptions == ExceptionConfig(), "Legacy v1 JSON migrates cleanly with defaults")

    let corruptURL = dir.appendingPathComponent("corrupt.json")
    try Data("not-valid-json".utf8).write(to: corruptURL)
    let corruptStore = ConfigStore(fileURL: corruptURL)
    check(corruptStore.load().mappings.count == AppConfig.defaultMappings.count, "Corrupted config.json falls back cleanly to defaults")

    let unsafe = AppConfig(
        isPaused: false,
        mappings: [
            ButtonMapping(trigger: MouseTrigger(buttonNumber: -1), action: .disabled),
            ButtonMapping(trigger: MouseTrigger(buttonNumber: 0), action: .disabled),
            ButtonMapping(trigger: MouseTrigger(buttonNumber: 1), action: .disabled),
            ButtonMapping(trigger: MouseTrigger(buttonNumber: 32), action: .disabled),
            ButtonMapping(trigger: MouseTrigger(buttonNumber: 3), action: .systemAction(.navigateBack))
        ]
    )
    let exported = try JSONEncoder().encode(unsafe)
    let imported = try store.importConfig(from: exported)
    check(imported.mappings.count == 1 && imported.mappings[0].trigger.buttonNumber == 3, "Import strips protected and out-of-range buttons (-1, 0, 1, 32)")

    // Security Audit Regression Tests
    let longNote = String(repeating: "X", count: 1200)
    var manyMappings: [ButtonMapping] = [
        ButtonMapping(trigger: MouseTrigger(buttonNumber: 0), action: .disabled)
    ]
    for idx in 0..<320 {
        manyMappings.append(ButtonMapping(trigger: MouseTrigger(buttonNumber: 3), action: .systemAction(.copy), note: idx == 0 ? longNote : ""))
    }
    var manyApps: [AppException] = [
        AppException(bundleIdentifier: "com.example.dup", appName: "First", customStep: 1e30, customSpeed: -50.0, customDuration: 999.0),
        AppException(bundleIdentifier: "com.example.dup", appName: "Duplicate", customStep: 50.0)
    ]
    for idx in 0..<320 {
        manyApps.append(AppException(bundleIdentifier: "com.example.app.\(idx)", appName: "App \(idx)"))
    }
    let crafted = AppConfig(
        isPaused: false,
        mappings: manyMappings,
        scroll: ScrollConfig(step: 1e30, speed: -99.0, duration: 1e10, dashMultiplier: 1e30),
        exceptions: ExceptionConfig(mode: .blacklist, apps: manyApps),
        theme: ThemeConfig(glassIntensity: 1e30)
    )
    let rawCrafted = try JSONEncoder().encode(crafted)
    let sanitizedImport = try store.importConfig(from: rawCrafted)
    check(
        sanitizedImport.theme.glassIntensity == 1.0 &&
        sanitizedImport.scroll.step == 100.0 &&
        sanitizedImport.scroll.speed == 1.0 &&
        sanitizedImport.scroll.duration == 5.0 &&
        sanitizedImport.scroll.dashMultiplier == 8.0,
        "Security: importConfig clamps extreme numeric config values safely"
    )
    check(
        sanitizedImport.mappings.count == ConfigStore.maxMappingsCount &&
        sanitizedImport.mappings.first?.note.count == ConfigStore.maxStringLength &&
        sanitizedImport.exceptions.apps.count == ConfigStore.maxExceptionsCount &&
        sanitizedImport.exceptions.apps.first?.customStep == 100.0 &&
        sanitizedImport.exceptions.apps.first?.customSpeed == 1.0 &&
        sanitizedImport.exceptions.apps.first?.customDuration == 5.0,
        "Security: importConfig caps collections, deduplicates bundleIDs, and truncates strings"
    )

    let nanConfig = AppConfig(
        scroll: ScrollConfig(step: .nan, speed: .infinity, duration: -.infinity, dashMultiplier: .nan),
        theme: ThemeConfig(glassIntensity: .nan)
    )
    let sanitizedNaN = ConfigStore.sanitize(nanConfig)
    check(
        sanitizedNaN.theme.glassIntensity == 0.65 &&
        sanitizedNaN.scroll.step == ScrollPreset.iphoneWeighted.step &&
        sanitizedNaN.scroll.speed == ScrollPreset.iphoneWeighted.speed &&
        sanitizedNaN.scroll.duration == ScrollPreset.iphoneWeighted.duration &&
        sanitizedNaN.scroll.dashMultiplier == 3.0,
        "Security: sanitize replaces NaN/Infinity with safe finite defaults"
    )

    let oversized = Data(repeating: 0x20, count: ConfigStore.maxConfigFileBytes + 1)
    var rejectedOversized = false
    do { _ = try store.importConfig(from: oversized) } catch ConfigStoreError.fileTooLarge { rejectedOversized = true }
    check(rejectedOversized, "Security: importConfig rejects payloads exceeding 1 MiB")

    let oversizedFileURL = dir.appendingPathComponent("huge.json")
    try oversized.write(to: oversizedFileURL)
    var rejectedOversizedFile = false
    do { _ = try store.readBoundedData(from: oversizedFileURL) } catch ConfigStoreError.fileTooLarge { rejectedOversizedFile = true }
    check(rejectedOversizedFile, "Security: readBoundedData rejects files exceeding 1 MiB")

    var rejectedDirectory = false
    do { _ = try store.readBoundedData(from: dir) } catch ConfigStoreError.fileNotRegular { rejectedDirectory = true }
    check(rejectedDirectory, "Security: readBoundedData rejects non-regular files (directories/FIFOs)")

    // ScrollEngine overflow safety
    check(ScrollEngine.safeInt32(.infinity) == 0 && ScrollEngine.safeInt32(.nan) == 0 && ScrollEngine.safeInt32(1e30) == 10_000 && ScrollEngine.safeInt32(-1e30) == -10_000, "Security: ScrollEngine.safeInt32 never traps on NaN/Infinity/huge values")
    let nanStep = ScrollEngine.computeSmoothingStep(remaining: .nan, duration: .infinity)
    check(nanStep.emit == 0.0 && nanStep.nextRemaining == 0.0, "Security: computeSmoothingStep handles NaN/Infinity cleanly")
    let extremeScroll = ScrollConfig(smoothScrollEnabled: false, reverseScrollEnabled: true, dashKey: .option, dashMultiplier: 1e30)
    let extremePolicy = EffectiveAppPolicy.resolve(bundleIdentifier: nil, config: AppConfig(scroll: extremeScroll))
    let extremeTick = ScrollTickInput(rawLineY: 1e20, rawLineX: -1e20, isContinuous: false, modifiers: [.option])
    check(ScrollEngine.transformTick(extremeTick, scrollConfig: extremeScroll, policy: extremePolicy) == .emitDirectLine(deltaY: -10_000, deltaX: -10_000, isDashActive: true, isHorizontalToggled: false), "Security: transformTick clamps extreme direct-line scroll deltas without trapping")

    // ShortcutCaptureSession focus & Secure Event Input guards
    check(
        ShortcutCaptureSession.shouldAcceptCapture(isAppActive: true, isSecureInputEnabled: false) &&
        !ShortcutCaptureSession.shouldAcceptCapture(isAppActive: false, isSecureInputEnabled: false) &&
        !ShortcutCaptureSession.shouldAcceptCapture(isAppActive: true, isSecureInputEnabled: true),
        "Security: ShortcutCaptureSession.shouldAcceptCapture enforces active app & !SecureEventInput"
    )
    let inactiveCapture = ShortcutCaptureSession(isActiveAppCheck: { false }, isSecureInputCheck: { false })
    let secureCapture = ShortcutCaptureSession(isActiveAppCheck: { true }, isSecureInputCheck: { true })
    check(!inactiveCapture.start() && !secureCapture.start(), "Security: ShortcutCaptureSession.start refuses when inactive or Secure Event Input active")

    // [8] Visual Mouse Map, Mini OSD HUD & Global Pause Hotkey
    print("\n[8] Visual Mouse Map, Mini OSD HUD & Global Pause Hotkey")
    let mapM4Disabled = ButtonMapping(trigger: MouseTrigger(buttonNumber: 3), action: .systemAction(.copy), isEnabled: false)
    let mapM4Cmd = ButtonMapping(trigger: MouseTrigger(buttonNumber: 3, modifiers: [.command]), action: .systemAction(.paste), isEnabled: true)
    let mapM5Plain = ButtonMapping(trigger: MouseTrigger(buttonNumber: 4), action: .systemAction(.navigateForward), isEnabled: true)
    let mapExtra6 = ButtonMapping(trigger: MouseTrigger(buttonNumber: 6), action: .systemAction(.missionControl), isEnabled: true)
    let mapUnsafe0 = ButtonMapping(trigger: MouseTrigger(buttonNumber: 0), action: .disabled, isEnabled: true)
    let mouseMap = VisualMouseMapModel.build(
        from: [mapM4Disabled, mapM4Cmd, mapM5Plain, mapExtra6, mapUnsafe0],
        livePressedButtons: [0, 1, 8, 32]
    )
    check(!mouseMap.middleButton.isAssigned && mouseMap.middleButton.shortBadge == "M3", "VisualMouseMap: unassigned M3 slot")
    check(mouseMap.sideBackButton.primaryMapping?.id == mapM4Cmd.id && mouseMap.sideBackButton.additionalVariantsCount == 1, "VisualMouseMap: prioritizes enabled rule and counts modifier variants")
    check(mouseMap.sideForwardButton.primaryMapping?.id == mapM5Plain.id, "VisualMouseMap: resolves plain M5 rule")
    check(mouseMap.extraButtons.map(\.buttonNumber) == [6, 8], "VisualMouseMap: lists mapped + live extra buttons while excluding protected 0/1/32")

    var allHudLocalized = true
    for lang in AppLanguage.allCases {
        let items = [
            OSDHudNotification.smoothScrollToggled(enabled: true, language: lang),
            OSDHudNotification.smoothScrollToggled(enabled: false, language: lang),
            OSDHudNotification.reverseScrollToggled(enabled: true, language: lang),
            OSDHudNotification.scrollPresetApplied(.iphoneWeighted, language: lang),
            OSDHudNotification.mappingPresetApplied(.productivityDeveloper, language: lang),
            OSDHudNotification.pauseStateChanged(isPaused: true, language: lang),
            OSDHudNotification.pauseStateChanged(isPaused: false, language: lang)
        ]
        if items.contains(where: { $0.title.isEmpty || $0.symbolName.isEmpty }) {
            allHudLocalized = false
        }
    }
    check(allHudLocalized, "OSDHudNotification: all HUD factories localize cleanly in all 6 languages")
    check(
        OSDHudNotification(symbolName: "star", title: "T", durationSeconds: .nan).durationSeconds == 1.05 &&
        OSDHudNotification(symbolName: "star", title: "T", durationSeconds: 99).durationSeconds == 3.0 &&
        OSDHudNotification(symbolName: "star", title: "T", durationSeconds: -1).durationSeconds == 0.4,
        "OSDHudNotification: clamps invalid durationSeconds safely"
    )

    check(
        GlobalHotkeyManager.isValidGlobalHotkey(AppConfig.defaultPauseHotkey) &&
        !GlobalHotkeyManager.isValidGlobalHotkey(KeyCombo(keyCode: UInt16(kVK_ANSI_A), modifiers: [])) &&
        !GlobalHotkeyManager.isValidGlobalHotkey(KeyCombo(keyCode: UInt16(kVK_Command), modifiers: [.command])),
        "GlobalHotkeyManager: enforces modifier requirement and rejects modifier-only keys"
    )
    check(
        GlobalHotkeyManager.carbonModifierMask(from: [.command, .shift, .option, .control]) == UInt32(cmdKey | shiftKey | optionKey | controlKey),
        "GlobalHotkeyManager: maps ModifierFlags to Carbon modifier masks accurately"
    )

    let customPauseCombo = KeyCombo(keyCode: UInt16(kVK_F6), modifiers: [.option, .command])
    try store.save(AppConfig(osdHudEnabled: false, pauseHotkey: customPauseCombo))
    let reloadedV4 = store.load()
    check(reloadedV4.osdHudEnabled == false && reloadedV4.pauseHotkey == customPauseCombo, "ConfigStore: persists osdHudEnabled and custom pauseHotkey")

    try store.save(AppConfig(osdHudEnabled: true, pauseHotkey: nil))
    check(store.load().pauseHotkey == nil, "ConfigStore: preserves explicitly cleared nil pauseHotkey")

    let unsafeHotkeyRaw = try JSONEncoder().encode(AppConfig(pauseHotkey: KeyCombo(keyCode: UInt16(kVK_ANSI_A), modifiers: [])))
    let sanitizedHotkey = try store.importConfig(from: unsafeHotkeyRaw)
    check(sanitizedHotkey.pauseHotkey == nil, "Security: importConfig strips modifier-less single-key pauseHotkey")

    // [9] App Wheel (Radial Launcher)
    print("\n[9] App Wheel (Radial Launcher)")
    let defaultWheel = RadialLauncherConfig()
    let pocItemsTR = RadialLauncherConfig.defaultPoCItems(language: .turkish)
    check(
        defaultWheel.isEnabled &&
        defaultWheel.trigger == .fnKey &&
        defaultWheel.activationMode == .holdAndRelease &&
        defaultWheel.positionMode == .atCursor &&
        defaultWheel.sourceMode == .customItems &&
        pocItemsTR.count == 5 &&
        pocItemsTR.compactMap(\.bundleIdentifier) == [
            "com.google.Chrome",
            "com.apple.mail",
            "com.apple.calculator",
            "com.apple.systempreferences",
            "com.apple.finder"
        ],
        "RadialLauncherConfig: default Fn Hold & Release at cursor with 5 PoC apps"
    )

    let topPt = RadialWheelMath.itemOffset(index: 0, total: 4, ringMidRadius: 100)
    let rightPt = RadialWheelMath.itemOffset(index: 1, total: 4, ringMidRadius: 100)
    check(abs(topPt.x) < 0.001 && abs(topPt.y + 100) < 0.001 && abs(rightPt.x - 100) < 0.001 && abs(rightPt.y) < 0.001, "RadialWheelMath: itemOffset aligns 12 o'clock & 3 o'clock accurately")
    check(
        RadialWheelMath.sliceIndex(dx: 0, dy: 0, itemCount: 5, innerDeadZoneRadius: 50, outerMaxRadius: 200) == nil &&
        RadialWheelMath.sliceIndex(dx: 0, dy: -260, itemCount: 5, innerDeadZoneRadius: 50, outerMaxRadius: 200) == nil &&
        RadialWheelMath.sliceIndex(dx: 0, dy: -90, itemCount: 4, innerDeadZoneRadius: 40, outerMaxRadius: 200) == 0 &&
        RadialWheelMath.sliceIndex(dx: 90, dy: 0, itemCount: 4, innerDeadZoneRadius: 40, outerMaxRadius: 200) == 1 &&
        RadialWheelMath.sliceIndex(dx: 0, dy: 90, itemCount: 4, innerDeadZoneRadius: 40, outerMaxRadius: 200) == 2 &&
        RadialWheelMath.sliceIndex(dx: -90, dy: 0, itemCount: 4, innerDeadZoneRadius: 40, outerMaxRadius: 200) == 3 &&
        RadialWheelMath.sliceIndex(dx: .nan, dy: -80, itemCount: 4, innerDeadZoneRadius: 40) == nil,
        "RadialWheelMath: sliceIndex handles 4 quadrants, center dead-zone, outer tolerance & NaN"
    )

    let screenRect = CGRect(x: 0, y: 0, width: 1440, height: 900)
    let clampedTopRight = RadialWheelMath.clampedPanelOrigin(anchorCenter: CGPoint(x: 1435, y: 895), panelSize: CGSize(width: 300, height: 300), visibleFrame: screenRect, margin: 12)
    let clampedBottomLeft = RadialWheelMath.clampedPanelOrigin(anchorCenter: CGPoint(x: 5, y: 5), panelSize: CGSize(width: 300, height: 300), visibleFrame: screenRect, margin: 12)
    check(clampedTopRight == CGPoint(x: 1128, y: 588) && clampedBottomLeft == CGPoint(x: 12, y: 12), "RadialWheelMath: clampedPanelOrigin keeps wheel inside visible screen bounds")

    let wheelNames = ["Google Chrome", "Mail", "Calculator", "Calendar", "Finder"]
    check(
        RadialWheelMath.steppedIndex(current: 4, delta: 1, count: 5) == 0 &&
        RadialWheelMath.steppedIndex(current: 0, delta: -1, count: 5) == 4 &&
        RadialWheelMath.matchingIndex(forCharacter: "c", in: wheelNames, after: nil) == 2 &&
        RadialWheelMath.matchingIndex(forCharacter: "c", in: wheelNames, after: 2) == 3 &&
        RadialWheelMath.matchingIndex(forCharacter: "z", in: wheelNames, after: nil) == nil,
        "RadialWheelMath: Arrow wrap-around & A-Z cyclic matching"
    )

    var fnSM = FnTriggerStateMachine()
    let fnHoldOk =
        fnSM.handleFlagsChanged(isFnPressed: true, hasOtherModifiers: false, mode: .holdAndRelease, isEnabled: true) == .openWheel &&
        fnSM.handleFlagsChanged(isFnPressed: false, hasOtherModifiers: false, mode: .holdAndRelease, isEnabled: true) == .commitAndCloseWheel
    let fnChordCancelOk =
        fnSM.handleFlagsChanged(isFnPressed: true, hasOtherModifiers: false, mode: .holdAndRelease, isEnabled: true) == .openWheel &&
        fnSM.handleFlagsChanged(isFnPressed: true, hasOtherModifiers: true, mode: .holdAndRelease, isEnabled: true) == .cancelWheel &&
        fnSM.handleFlagsChanged(isFnPressed: false, hasOtherModifiers: false, mode: .holdAndRelease, isEnabled: true) == .none
    let fnTapOk =
        fnSM.handleFlagsChanged(isFnPressed: true, hasOtherModifiers: false, mode: .tapToToggle, isEnabled: true) == .none &&
        fnSM.handleFlagsChanged(isFnPressed: false, hasOtherModifiers: false, mode: .tapToToggle, isEnabled: true) == .toggleWheel
    check(fnHoldOk && fnChordCancelOk && fnTapOk, "FnTriggerStateMachine: Hold & Release, chord cancellation, and Tap to Toggle")

    let customWheelCombo = KeyCombo(keyCode: UInt16(kVK_Space), modifiers: [.option])
    let v5Config = AppConfig(
        radialLauncher: RadialLauncherConfig(
            isEnabled: true,
            trigger: .keyCombo(customWheelCombo),
            activationMode: .tapToToggle,
            sourceMode: .runningApps,
            positionMode: .screenCenter,
            diameter: 320,
            ringThickness: 84,
            iconSize: 48,
            selectionTolerance: 180,
            items: [RadialWheelItem(kind: .folder, displayName: "Shared", path: "/Users/Shared")]
        )
    )
    try store.save(v5Config)
    let reloadedV5 = store.load()
    check(
        reloadedV5.schemaVersion == AppConfig.currentSchemaVersion &&
        reloadedV5.radialLauncher.trigger == .keyCombo(customWheelCombo) &&
        reloadedV5.radialLauncher.positionMode == .screenCenter &&
        reloadedV5.radialLauncher.items.count == 1 &&
        reloadedV5.radialLauncher.items[0].kind == .folder,
        "ConfigStore: persists v5 radialLauncher settings & folder items"
    )

    var tooManyWheelItems: [RadialWheelItem] = [
        RadialWheelItem(kind: .application, displayName: "Invalid", bundleIdentifier: nil, path: nil)
    ]
    for i in 0..<24 {
        tooManyWheelItems.append(RadialWheelItem(kind: .file, displayName: "F\(i)", path: "/tmp/f-\(i).txt"))
    }
    let untrustedWheel = AppConfig(
        radialLauncher: RadialLauncherConfig(
            trigger: .keyCombo(KeyCombo(keyCode: UInt16(kVK_ANSI_A), modifiers: [])),
            diameter: 9999,
            ringThickness: -10,
            iconSize: .nan,
            selectionTolerance: .infinity,
            items: tooManyWheelItems
        )
    )
    let sanitizedWheel = ConfigStore.sanitize(untrustedWheel)
    check(
        sanitizedWheel.radialLauncher.trigger == .fnKey &&
        sanitizedWheel.radialLauncher.diameter == 420.0 &&
        sanitizedWheel.radialLauncher.ringThickness == 56.0 &&
        sanitizedWheel.radialLauncher.iconSize == RadialLauncherConfig.defaultIconSize &&
        sanitizedWheel.radialLauncher.selectionTolerance == RadialLauncherConfig.defaultSelectionTolerance &&
        sanitizedWheel.radialLauncher.items.count == RadialLauncherConfig.maxItemsCount,
        "Security: ConfigStore.sanitize clamps App Wheel geometry, caps items at 16, and resets unsafe trigger"
    )

    let sampleFileURL = dir.appendingPathComponent("wheel-note.txt")
    try Data("ok".utf8).write(to: sampleFileURL)
    let madeFolder = AppLauncherService.makeItem(from: dir)
    let madeFile = AppLauncherService.makeItem(from: sampleFileURL)
    check(
        madeFolder?.kind == .folder &&
        madeFile?.kind == .file &&
        madeFile != nil && AppLauncherService.resolveURL(for: madeFile!) != nil &&
        AppLauncherService.resolveURL(for: RadialWheelItem(kind: .file, displayName: "Missing", path: "/nonexistent/sideclick-nope.txt")) == nil,
        "AppLauncherService: classifies & resolves local folders/files safely"
    )

    let allWheelKindsLocalized = RadialWheelItemKind.allCases.allSatisfy { kind in
        AppLanguage.allCases.allSatisfy { !L10n.wheelItemKind(kind, language: $0).isEmpty }
    }
    check(allWheelKindsLocalized, "L10n: wheelItemKind localized in all 6 languages")

    // Size Presets (Tiny -> XLarge) & Icon Tiers
    var sizedCfg = RadialLauncherConfig()
    let allSizePresetsOk = RadialWheelSizePreset.allCases.count == 5 && RadialWheelSizePreset.allCases.allSatisfy { preset in
        preset.apply(to: &sizedCfg)
        return preset.matches(sizedCfg) && AppLanguage.allCases.allSatisfy { !preset.localizedTitle(language: $0).isEmpty }
    }
    check(
        allSizePresetsOk &&
        RadialWheelSizePreset.xlarge.diameter == 400.0 &&
        RadialWheelSizePreset.xlarge.ringThickness == 120.0 &&
        RadialWheelSizePreset.iconTier(for: 32) == .tiny &&
        RadialWheelSizePreset.iconTier(for: 56) == .large &&
        RadialWheelSizePreset.iconTier(for: 64) == .xlarge,
        "RadialWheelSizePreset: Tiny..XLarge presets & icon tiers work cleanly in all 6 languages"
    )

    // Double-press & hold Fn trigger state machine
    var dpSM = FnTriggerStateMachine()
    let dpFirstIgnored =
        dpSM.handleFlagsChanged(isFnPressed: true, hasOtherModifiers: false, mode: .holdAndRelease, isEnabled: true, doublePressToTrigger: true, timestamp: 10.0) == .none &&
        dpSM.handleFlagsChanged(isFnPressed: false, hasOtherModifiers: false, mode: .holdAndRelease, isEnabled: true, doublePressToTrigger: true, timestamp: 10.10) == .none
    let dpSecondOpensAndCommits =
        dpSM.handleFlagsChanged(isFnPressed: true, hasOtherModifiers: false, mode: .holdAndRelease, isEnabled: true, doublePressToTrigger: true, timestamp: 10.25) == .openWheel &&
        dpSM.handleFlagsChanged(isFnPressed: false, hasOtherModifiers: false, mode: .holdAndRelease, isEnabled: true, doublePressToTrigger: true, timestamp: 11.00) == .commitAndCloseWheel
    let dpTimeoutIgnored =
        dpSM.handleFlagsChanged(isFnPressed: true, hasOtherModifiers: false, mode: .holdAndRelease, isEnabled: true, doublePressToTrigger: true, timestamp: 20.0) == .none &&
        dpSM.handleFlagsChanged(isFnPressed: false, hasOtherModifiers: false, mode: .holdAndRelease, isEnabled: true, doublePressToTrigger: true, timestamp: 20.10) == .none &&
        dpSM.handleFlagsChanged(isFnPressed: true, hasOtherModifiers: false, mode: .holdAndRelease, isEnabled: true, doublePressToTrigger: true, timestamp: 20.80) == .none
    check(dpFirstIgnored && dpSecondOpensAndCommits && dpTimeoutIgnored, "FnTriggerStateMachine: Double-press & hold window works and ignores slow taps")

    // Launchy JSON Import/Export Codec & Security Scheme Guard
    let sampleLaunchyJSON = """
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
        "url": "https://evil.example/app"
      }
    ]
    """
    let launchyImported = try LaunchyWheelCodec.importItems(from: Data(sampleLaunchyJSON.utf8))
    let launchyExported = try LaunchyWheelCodec.exportLaunchyJSON(launchyImported)
    let launchyRoundTrip = try LaunchyWheelCodec.importItems(from: launchyExported)
    check(
        launchyImported.count == 3 &&
        launchyImported[0].bundleIdentifier == "company.thebrowser.dia" &&
        launchyImported[0].excludeFromRunningApps == true &&
        launchyImported[0].hideOthersOnLaunch == true &&
        launchyImported[1].path == "/Applications/Microsoft Outlook.app" &&
        launchyImported[2].kind == .folder &&
        launchyImported[2].displayName == "Downloads" &&
        launchyRoundTrip.count == 3,
        "LaunchyWheelCodec: imports Launchy JSON (percent-encoded apps & folders), strips non-file URLs & round-trips"
    )

    // Extended AppConfig & RadialLauncherConfig Persistence
    var extCfg = AppConfig(hideMenuBarIcon: true, showPreferencesOnLaunch: false)
    extCfg.radialLauncher.doublePressToTrigger = true
    extCfg.radialLauncher.hideOtherAppsOnSwitch = true
    extCfg.radialLauncher.showAppNames = true
    extCfg.radialLauncher.animateSelectionChanges = false
    extCfg.radialLauncher.keepMenuVisibleAfterActivation = true
    extCfg.radialLauncher.allowKeyboardSelection = false
    extCfg.radialLauncher.enableHapticFeedback = false
    extCfg.radialLauncher.hapticIntensity = RadialHapticPreset.strong.intensity
    extCfg.radialLauncher.selectionToleranceEnabled = false
    extCfg.radialLauncher.showLauncherWithAnimation = true
    try store.save(extCfg)
    let reloadedExt = store.load()
    check(
        reloadedExt.hideMenuBarIcon == true &&
        reloadedExt.showPreferencesOnLaunch == false &&
        reloadedExt.radialLauncher.doublePressToTrigger == true &&
        reloadedExt.radialLauncher.hideOtherAppsOnSwitch == true &&
        reloadedExt.radialLauncher.showAppNames == true &&
        reloadedExt.radialLauncher.animateSelectionChanges == false &&
        reloadedExt.radialLauncher.keepMenuVisibleAfterActivation == true &&
        reloadedExt.radialLauncher.allowKeyboardSelection == false &&
        reloadedExt.radialLauncher.enableHapticFeedback == false &&
        reloadedExt.radialLauncher.hapticIntensity == RadialHapticPreset.strong.intensity &&
        reloadedExt.radialLauncher.selectionToleranceEnabled == false &&
        reloadedExt.radialLauncher.showLauncherWithAnimation == true,
        "ConfigStore: persists hideMenuBarIcon, showPreferencesOnLaunch, and all extended App Wheel preferences"
    )

    // Haptic Intensity Presets (Az / Orta / Çok), default Light (0.25) & sanitization
    let hapticPresetsOk = RadialHapticPreset.allCases.count == 3 && RadialHapticPreset.allCases.allSatisfy { preset in
        AppLanguage.allCases.allSatisfy { !preset.localizedTitle(language: $0).isEmpty }
    }
    let hapticSanitized = ConfigStore.sanitize(AppConfig(radialLauncher: RadialLauncherConfig(hapticIntensity: 42.0))).radialLauncher.hapticIntensity
    let hapticNaN = ConfigStore.sanitize(AppConfig(radialLauncher: RadialLauncherConfig(hapticIntensity: .nan))).radialLauncher.hapticIntensity
    check(
        hapticPresetsOk &&
        RadialLauncherConfig().hapticIntensity == 0.25 &&
        RadialHapticStep.resolve(intensity: 0.25, enabled: false) == .none &&
        RadialHapticStep.resolve(intensity: 0.25, enabled: true) == .light &&
        RadialHapticStep.resolve(intensity: 0.60, enabled: true) == .medium &&
        RadialHapticStep.resolve(intensity: 0.80, enabled: true) == .strong &&
        RadialHapticStep.resolve(intensity: 0.95, enabled: true) == .maximum &&
        hapticSanitized == 1.0 &&
        hapticNaN == 0.25,
        "RadialHapticPreset & Step: defaults to Light (25%), resolves all tiers & clamps safely"
    )

    // Middle-Click Wheel Trigger, openAppWheel in Predefined List & Fade-in Animation Speed
    let animSpeedsOk =
        RadialAnimationSpeed.fast.durationSeconds < RadialAnimationSpeed.medium.durationSeconds &&
        RadialAnimationSpeed.medium.durationSeconds < RadialAnimationSpeed.slow.durationSeconds &&
        RadialAnimationSpeed.allCases.allSatisfy { speed in
            AppLanguage.allCases.allSatisfy { !speed.localizedTitle(language: $0).isEmpty }
        }
    var midCfg = AppConfig()
    midCfg.radialLauncher.middleClickOpensWheel = true
    midCfg.radialLauncher.animationSpeed = .slow
    try store.save(midCfg)
    let reloadedMid = store.load()
    check(
        animSpeedsOk &&
        SystemAction.groupedByCategory.flatMap(\.actions).contains(.openAppWheel) &&
        reloadedMid.radialLauncher.middleClickOpensWheel == true &&
        reloadedMid.radialLauncher.animationSpeed == .slow,
        "App Wheel: middle-click switch, SystemAction.openAppWheel in list & fade-in speed (Fast/Medium/Slow)"
    )
} catch {
    failed += 1
    print("  FAIL: Unexpected error: \(error)")
}

print("\nSummary: \(passed) passed, \(failed) failed")
if failed > 0 {
    exit(1)
}
