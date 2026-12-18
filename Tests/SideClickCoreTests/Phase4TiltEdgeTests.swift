import CoreGraphics
import Foundation
import SideClickCore
import Testing

@Suite("Phase 4 Horizontal/Tilt Wheel & Screen-Edge Scroll (US-10.1, US-10.2) Tests")
struct Phase4TiltEdgeTests {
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

    // MARK: - Default-OFF & Sanitization Tests

    @Test("HorizontalTiltConfig defaults OFF, decodes empty JSON safely, and sanitizes cooldownMs to 80...800")
    func horizontalTiltConfigDefaultsAndSanitization() throws {
        let config = HorizontalTiltConfig()
        #expect(config.isEnabled == false)
        #expect(config.tiltLeftAction == nil)
        #expect(config.tiltRightAction == nil)
        #expect(config.cooldownMs == 220)

        let decodedEmpty = try JSONDecoder().decode(HorizontalTiltConfig.self, from: Data("{}".utf8))
        #expect(decodedEmpty == HorizontalTiltConfig())
        #expect(decodedEmpty.isEnabled == false)

        let low = HorizontalTiltConfig(isEnabled: true, cooldownMs: 10).sanitized()
        #expect(low.cooldownMs == 80)

        let high = HorizontalTiltConfig(isEnabled: true, cooldownMs: 2500).sanitized()
        #expect(high.cooldownMs == 800)

        let custom = HorizontalTiltConfig(
            isEnabled: true,
            tiltLeftAction: .systemAction(.spaceLeft),
            tiltRightAction: .systemAction(.spaceRight),
            cooldownMs: 320
        )
        let encoded = try JSONEncoder().encode(custom)
        let decoded = try JSONDecoder().decode(HorizontalTiltConfig.self, from: encoded)
        #expect(decoded == custom)
    }

    @Test("ScreenEdgeScrollConfig defaults OFF, decodes empty JSON safely, and sanitizes geometry ranges")
    func screenEdgeScrollConfigDefaultsAndSanitization() throws {
        let config = ScreenEdgeScrollConfig()
        #expect(config.isEnabled == false)
        #expect(config.menuBarScrollBrightness == false)
        #expect(config.leftEdgeScrollVolume == false)
        #expect(config.rightEdgeScrollVolume == false)
        #expect(config.edgeWidthPt == 8.0)
        #expect(config.menuBarHeightPt == 28.0)
        #expect(config.disableInFullscreen == true)

        let decodedEmpty = try JSONDecoder().decode(ScreenEdgeScrollConfig.self, from: Data("{}".utf8))
        #expect(decodedEmpty == ScreenEdgeScrollConfig())
        #expect(decodedEmpty.isEnabled == false)

        let low = ScreenEdgeScrollConfig(
            isEnabled: true,
            edgeWidthPt: 1.0,
            menuBarHeightPt: 5.0
        ).sanitized()
        #expect(low.edgeWidthPt == 4.0)
        #expect(low.menuBarHeightPt == 20.0)

        let high = ScreenEdgeScrollConfig(
            isEnabled: true,
            edgeWidthPt: 99.0,
            menuBarHeightPt: 120.0
        ).sanitized()
        #expect(high.edgeWidthPt == 24.0)
        #expect(high.menuBarHeightPt == 44.0)

        let nonFinite = ScreenEdgeScrollConfig(
            isEnabled: true,
            edgeWidthPt: .nan,
            menuBarHeightPt: .infinity
        ).sanitized()
        #expect(nonFinite.edgeWidthPt == 8.0)
        #expect(nonFinite.menuBarHeightPt == 28.0)

        let custom = ScreenEdgeScrollConfig(
            isEnabled: true,
            menuBarScrollBrightness: true,
            leftEdgeScrollVolume: true,
            rightEdgeScrollVolume: false,
            edgeWidthPt: 12.0,
            menuBarHeightPt: 32.0,
            disableInFullscreen: false
        )
        let encoded = try JSONEncoder().encode(custom)
        let decoded = try JSONDecoder().decode(ScreenEdgeScrollConfig.self, from: encoded)
        #expect(decoded == custom)
    }

    // MARK: - HorizontalTiltRecognizer Tests (US-10.1)

    @Test("HorizontalTiltRecognizer maps negative/positive pulses to left/right actions and debounces within cooldown")
    func horizontalTiltRecognizerMappingAndCooldown() {
        let leftAction: ShortcutAction = .systemAction(.spaceLeft)
        let rightAction: ShortcutAction = .systemAction(.spaceRight)
        let config = HorizontalTiltConfig(
            isEnabled: true,
            tiltLeftAction: leftAction,
            tiltRightAction: rightAction,
            cooldownMs: 220
        )

        var recognizer = HorizontalTiltRecognizer()
        #expect(recognizer.lastTriggerTimestampMs == nil)

        // Disabled config always returns nil and leaves timestamp untouched.
        let disabledConfig = HorizontalTiltConfig(
            isEnabled: false,
            tiltLeftAction: leftAction,
            tiltRightAction: rightAction
        )
        #expect(recognizer.processHorizontalPulse(deltaX: -1, timestampMs: 1_000, config: disabledConfig) == nil)
        #expect(recognizer.lastTriggerTimestampMs == nil)

        // Zero delta is ignored.
        #expect(recognizer.processHorizontalPulse(deltaX: 0, timestampMs: 1_000, config: config) == nil)
        #expect(recognizer.lastTriggerTimestampMs == nil)

        // Negative delta triggers left action and records timestamp.
        let first = recognizer.processHorizontalPulse(deltaX: -2, timestampMs: 1_000, config: config)
        #expect(first == leftAction)
        #expect(recognizer.lastTriggerTimestampMs == 1_000)

        // Within cooldown window (< 220ms) is suppressed.
        #expect(recognizer.processHorizontalPulse(deltaX: 2, timestampMs: 1_100, config: config) == nil)
        #expect(recognizer.processHorizontalPulse(deltaX: -1, timestampMs: 1_219, config: config) == nil)
        #expect(recognizer.lastTriggerTimestampMs == 1_000)

        // Exactly at cooldown boundary (1000 + 220 = 1220) triggers right action.
        let second = recognizer.processHorizontalPulse(deltaX: 1, timestampMs: 1_220, config: config)
        #expect(second == rightAction)
        #expect(recognizer.lastTriggerTimestampMs == 1_220)

        // Out-of-order (older) timestamp does not trigger.
        #expect(recognizer.processHorizontalPulse(deltaX: -1, timestampMs: 1_200, config: config) == nil)
        #expect(recognizer.lastTriggerTimestampMs == 1_220)

        // Reset clears cooldown history so immediate next pulse triggers.
        recognizer.reset()
        #expect(recognizer.lastTriggerTimestampMs == nil)
        #expect(recognizer.processHorizontalPulse(deltaX: -1, timestampMs: 1_250, config: config) == leftAction)
    }

    @Test("HorizontalTiltRecognizer enforces sanitized cooldown bounds and ignores unmapped directions")
    func horizontalTiltRecognizerSanitizedCooldownAndUnmappedDirection() {
        let rightAction: ShortcutAction = .systemAction(.volumeUp)
        // Below minimum cooldown (10ms) should sanitize to 80ms; left is nil.
        let config = HorizontalTiltConfig(
            isEnabled: true,
            tiltLeftAction: nil,
            tiltRightAction: rightAction,
            cooldownMs: 10
        )

        var recognizer = HorizontalTiltRecognizer()
        // Unmapped left tilt returns nil without consuming cooldown.
        #expect(recognizer.processHorizontalPulse(deltaX: -1, timestampMs: 500, config: config) == nil)
        #expect(recognizer.lastTriggerTimestampMs == nil)

        // Immediate right tilt triggers.
        #expect(recognizer.processHorizontalPulse(deltaX: 1, timestampMs: 505, config: config) == rightAction)
        #expect(recognizer.lastTriggerTimestampMs == 505)

        // 50ms later is still inside sanitized 80ms minimum cooldown.
        #expect(recognizer.processHorizontalPulse(deltaX: 1, timestampMs: 555, config: config) == nil)
        // 80ms later triggers.
        #expect(recognizer.processHorizontalPulse(deltaX: 1, timestampMs: 585, config: config) == rightAction)
    }

    // MARK: - ScreenEdgeScrollResolver Tests (US-10.2)

    @Test("ScreenEdgeScrollResolver resolves menu bar brightness, left/right volume, center none, and fullscreen suppression")
    func screenEdgeScrollResolverZonesAndFullscreenSuppression() {
        let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let config = ScreenEdgeScrollConfig(
            isEnabled: true,
            menuBarScrollBrightness: true,
            leftEdgeScrollVolume: true,
            rightEdgeScrollVolume: true,
            edgeWidthPt: 8.0,
            menuBarHeightPt: 28.0,
            disableInFullscreen: true
        )

        // Default-OFF config returns .none everywhere.
        let offConfig = ScreenEdgeScrollConfig()
        #expect(
            ScreenEdgeScrollResolver.resolve(
                cursor: CGPoint(x: 500, y: 10),
                screenFrame: screen,
                isFullscreen: false,
                deltaY: 1,
                config: offConfig
            ) == .none
        )

        // Zero deltaY returns .none.
        #expect(
            ScreenEdgeScrollResolver.resolve(
                cursor: CGPoint(x: 500, y: 10),
                screenFrame: screen,
                isFullscreen: false,
                deltaY: 0,
                config: config
            ) == .none
        )

        // Top menu bar -> brightness up/down (CoreGraphics Y-down: y <= 28).
        #expect(
            ScreenEdgeScrollResolver.resolve(
                cursor: CGPoint(x: 720, y: 14),
                screenFrame: screen,
                isFullscreen: false,
                deltaY: 3,
                config: config
            ) == .adjustBrightness(stepUp: true)
        )
        #expect(
            ScreenEdgeScrollResolver.resolve(
                cursor: CGPoint(x: 720, y: 28),
                screenFrame: screen,
                isFullscreen: false,
                deltaY: -2,
                config: config
            ) == .adjustBrightness(stepUp: false)
        )

        // Left edge -> volume up/down (x <= 8, below menu bar).
        #expect(
            ScreenEdgeScrollResolver.resolve(
                cursor: CGPoint(x: 4, y: 450),
                screenFrame: screen,
                isFullscreen: false,
                deltaY: 1,
                config: config
            ) == .adjustVolume(stepUp: true)
        )
        #expect(
            ScreenEdgeScrollResolver.resolve(
                cursor: CGPoint(x: 8, y: 450),
                screenFrame: screen,
                isFullscreen: false,
                deltaY: -1,
                config: config
            ) == .adjustVolume(stepUp: false)
        )

        // Right edge -> volume up/down (x >= 1432, including exact maxX 1440).
        #expect(
            ScreenEdgeScrollResolver.resolve(
                cursor: CGPoint(x: 1432, y: 450),
                screenFrame: screen,
                isFullscreen: false,
                deltaY: 2,
                config: config
            ) == .adjustVolume(stepUp: true)
        )
        #expect(
            ScreenEdgeScrollResolver.resolve(
                cursor: CGPoint(x: 1440, y: 450),
                screenFrame: screen,
                isFullscreen: false,
                deltaY: -4,
                config: config
            ) == .adjustVolume(stepUp: false)
        )

        // Center of screen -> .none.
        #expect(
            ScreenEdgeScrollResolver.resolve(
                cursor: CGPoint(x: 720, y: 450),
                screenFrame: screen,
                isFullscreen: false,
                deltaY: 1,
                config: config
            ) == .none
        )

        // Outside screen bounds -> .none.
        #expect(
            ScreenEdgeScrollResolver.resolve(
                cursor: CGPoint(x: -50, y: 450),
                screenFrame: screen,
                isFullscreen: false,
                deltaY: 1,
                config: config
            ) == .none
        )

        // Fullscreen suppression when disableInFullscreen == true.
        #expect(
            ScreenEdgeScrollResolver.resolve(
                cursor: CGPoint(x: 720, y: 10),
                screenFrame: screen,
                isFullscreen: true,
                deltaY: 1,
                config: config
            ) == .none
        )
        #expect(
            ScreenEdgeScrollResolver.resolve(
                cursor: CGPoint(x: 2, y: 450),
                screenFrame: screen,
                isFullscreen: true,
                deltaY: 1,
                config: config
            ) == .none
        )

        // When disableInFullscreen == false, fullscreen does not suppress.
        var allowFullscreenConfig = config
        allowFullscreenConfig.disableInFullscreen = false
        #expect(
            ScreenEdgeScrollResolver.resolve(
                cursor: CGPoint(x: 2, y: 450),
                screenFrame: screen,
                isFullscreen: true,
                deltaY: 1,
                config: allowFullscreenConfig
            ) == .adjustVolume(stepUp: true)
        )

        // Secondary display with non-zero origin works cleanly.
        let secondaryScreen = CGRect(x: 1440, y: 100, width: 1920, height: 1080)
        #expect(
            ScreenEdgeScrollResolver.resolve(
                cursor: CGPoint(x: 2000, y: 120),
                screenFrame: secondaryScreen,
                isFullscreen: false,
                deltaY: 1,
                config: config
            ) == .adjustBrightness(stepUp: true)
        )
        #expect(
            ScreenEdgeScrollResolver.resolve(
                cursor: CGPoint(x: 3356, y: 600),
                screenFrame: secondaryScreen,
                isFullscreen: false,
                deltaY: -1,
                config: config
            ) == .adjustVolume(stepUp: false)
        )
    }

    @Test("ScreenEdgeScrollAction builds localized HUD notifications for brightness and volume, and nil for none")
    func screenEdgeScrollActionHudNotifications() {
        #expect(ScreenEdgeScrollAction.none.hudNotification(language: .english) == nil)

        for language in AppLanguage.allCases {
            let brightUp = ScreenEdgeScrollAction.adjustBrightness(stepUp: true).hudNotification(language: language)
            #expect(brightUp != nil)
            #expect(brightUp?.symbolName == "sun.max.fill")
            #expect(brightUp?.title == TiltEdgeStrings.text(.brightnessHudTitle, language: language))
            #expect(brightUp?.subtitle == TiltEdgeStrings.text(.brightnessHudIncreaseSubtitle, language: language))

            let brightDown = ScreenEdgeScrollAction.adjustBrightness(stepUp: false).hudNotification(language: language)
            #expect(brightDown != nil)
            #expect(brightDown?.symbolName == "sun.min.fill")
            #expect(brightDown?.title == TiltEdgeStrings.text(.brightnessHudTitle, language: language))
            #expect(brightDown?.subtitle == TiltEdgeStrings.text(.brightnessHudDecreaseSubtitle, language: language))

            let volUp = ScreenEdgeScrollAction.adjustVolume(stepUp: true).hudNotification(language: language)
            #expect(volUp != nil)
            #expect(volUp?.symbolName == "speaker.wave.3.fill")
            #expect(volUp?.title == TiltEdgeStrings.text(.volumeHudTitle, language: language))
            #expect(volUp?.subtitle == TiltEdgeStrings.text(.volumeHudIncreaseSubtitle, language: language))

            let volDown = ScreenEdgeScrollAction.adjustVolume(stepUp: false).hudNotification(language: language)
            #expect(volDown != nil)
            #expect(volDown?.symbolName == "speaker.wave.1.fill")
            #expect(volDown?.title == TiltEdgeStrings.text(.volumeHudTitle, language: language))
            #expect(volDown?.subtitle == TiltEdgeStrings.text(.volumeHudDecreaseSubtitle, language: language))
        }
    }

    // MARK: - 8-Language Localization & Jargon-Free Tests

    @Test("Every TiltEdgeStringKey is complete across all 8 languages and contains zero banned technical jargon")
    func tiltEdgeStringsCompleteAndJargonFreeAcrossAllEightLanguages() {
        #expect(AppLanguage.allCases.count == 8)
        #expect(!TiltEdgeStringKey.allCases.isEmpty)

        for key in TiltEdgeStringKey.allCases {
            for language in AppLanguage.allCases {
                let value = TiltEdgeStrings.text(key, language: language)
                let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                #expect(
                    !trimmed.isEmpty,
                    "Missing or empty TiltEdge string for '\(key.rawValue)' in '\(language.rawValue)'"
                )

                let lowered = trimmed.lowercased()
                for term in Self.bannedTechnicalSubstrings {
                    #expect(
                        !lowered.contains(term),
                        "Banned jargon '\(term)' found in '\(key.rawValue)' (\(language.rawValue)): \(value)"
                    )
                }
                let tokens = lowered.components(separatedBy: CharacterSet.alphanumerics.inverted)
                for acronym in Self.bannedTechnicalAcronyms {
                    #expect(
                        !tokens.contains(acronym),
                        "Banned jargon token '\(acronym)' found in '\(key.rawValue)' (\(language.rawValue)): \(value)"
                    )
                }
            }
        }
    }
}
