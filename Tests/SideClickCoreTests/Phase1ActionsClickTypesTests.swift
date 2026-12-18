import AppKit
import Carbon.HIToolbox
import CoreGraphics
import Foundation
import SideClickCore
import Testing

@Suite("Phase 1: Media, Line Start/End, Smart Zoom & Click Types")
struct Phase1ActionsClickTypesTests {
    @Test("US-3.3: All 6 Media & Audio actions exist, localize in 8 languages, and dispatch exact NX_KEYTYPE codes")
    func mediaAndAudioActionsMetadataAndDispatch() {
        let expectedMedia: [(action: SystemAction, nxKeyType: Int32)] = [
            (.mediaPlayPause, 16),
            (.mediaNext, 17),
            (.mediaPrevious, 18),
            (.volumeUp, 0),
            (.volumeDown, 1),
            (.volumeMute, 7)
        ]

        #expect(AppLanguage.allCases.count == 8)

        for entry in expectedMedia {
            #expect(SystemAction.allCases.contains(entry.action))
            #expect(!entry.action.isInternalSideClickAction)
            #expect(!entry.action.sfSymbolName.isEmpty)
            #expect(ActionDispatcher.dispatchPlan(for: entry.action) == .mediaKey(entry.nxKeyType))

            for lang in AppLanguage.allCases {
                let title = entry.action.localizedTitle(language: lang)
                #expect(!title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                #expect(entry.action.localizedCategory(language: lang) == L10n.text(.catMediaAudioBrightness, language: lang))
            }
        }
    }

    @Test("US-3.4: Line Start (⌘←) and Line End (⌘→) dispatch cleanly with zero conflict with browser Back/Forward")
    func lineStartAndLineEndKeyCombosNoConflict() {
        let lineStartPlan = ActionDispatcher.dispatchPlan(for: .lineStart)
        let lineEndPlan = ActionDispatcher.dispatchPlan(for: .lineEnd)
        let backPlan = ActionDispatcher.dispatchPlan(for: .navigateBack)
        let forwardPlan = ActionDispatcher.dispatchPlan(for: .navigateForward)
        let spaceLeftPlan = ActionDispatcher.dispatchPlan(for: .spaceLeft)
        let spaceRightPlan = ActionDispatcher.dispatchPlan(for: .spaceRight)

        #expect(lineStartPlan == .keyCombo(KeyCombo(keyCode: UInt16(kVK_LeftArrow), modifiers: [.command])))
        #expect(lineEndPlan == .keyCombo(KeyCombo(keyCode: UInt16(kVK_RightArrow), modifiers: [.command])))

        // Verify zero conflict with browser Back/Forward (⌘[ / ⌘]) and Space Left/Right (⌃← / ⌃→).
        #expect(backPlan == .keyCombo(KeyCombo(keyCode: UInt16(kVK_ANSI_LeftBracket), modifiers: [.command])))
        #expect(forwardPlan == .keyCombo(KeyCombo(keyCode: UInt16(kVK_ANSI_RightBracket), modifiers: [.command])))
        #expect(lineStartPlan != backPlan)
        #expect(lineEndPlan != forwardPlan)
        #expect(lineStartPlan != spaceLeftPlan)
        #expect(lineEndPlan != spaceRightPlan)

        for action in [SystemAction.lineStart, SystemAction.lineEnd] {
            #expect(SystemAction.allCases.contains(action))
            #expect(!action.isInternalSideClickAction)
            #expect(!action.sfSymbolName.isEmpty)
            for lang in AppLanguage.allCases {
                #expect(!action.localizedTitle(language: lang).isEmpty)
                #expect(action.localizedCategory(language: lang) == L10n.text(.catEditing, language: lang))
            }
        }
    }

    @Test("US-3.5: Smart Zoom action exists, localizes in all 8 languages, and constructs a valid native SmartMagnify CGEvent")
    func smartZoomActionAndNativeEvent() {
        #expect(SystemAction.allCases.contains(.smartZoom))
        #expect(!SystemAction.smartZoom.isInternalSideClickAction)
        #expect(!SystemAction.smartZoom.sfSymbolName.isEmpty)
        #expect(ActionDispatcher.dispatchPlan(for: .smartZoom) == .smartZoom)

        for lang in AppLanguage.allCases {
            let title = SystemAction.smartZoom.localizedTitle(language: lang)
            #expect(!title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            #expect(SystemAction.smartZoom.localizedCategory(language: lang) == L10n.text(.catZoom, language: lang))
        }

        let cgEvent = ActionDispatcher.makeSmartZoomEvent(at: CGPoint(x: 240, y: 180))
        #expect(cgEvent != nil)
        if let cgEvent {
            #expect(cgEvent.getIntegerValueField(.eventSourceUserData) == SideClickConstants.syntheticEventTag)
            let nsEvent = NSEvent(cgEvent: cgEvent)
            #expect(nsEvent?.type == .smartMagnify)
        }
    }

    @Test("ActionsStrings and MouseClickType cover all 8 languages with zero technical jargon")
    func actionsStringsLocalizedAndJargonFree() {
        let forbiddenPatterns = [
            "hid\\+\\+",
            "\\bdelta\\b",
            "\\bevent tap\\b",
            "\\bbundle id\\b",
            "\\bpid\\b",
            "\\bcgevent\\b",
            "\\bnsevent\\b",
            "\\bkeycode\\b",
            "\\bcallback\\b",
            "\\btimeout\\b",
            "smartmagnify"
        ]

        #expect(AppLanguage.allCases.count == 8)

        for lang in AppLanguage.allCases {
            for key in ActionsStringKey.allCases {
                let value = ActionsStrings.text(key, language: lang)
                #expect(!value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                for pattern in forbiddenPatterns {
                    let matched = value.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
                    #expect(!matched, "Forbidden jargon pattern '\(pattern)' found in \(key) (\(lang.rawValue)): \(value)")
                }
            }

            for clickType in MouseClickType.allCases {
                #expect(!clickType.localizedTitle(language: lang).isEmpty)
                #expect(!clickType.localizedDescription(language: lang).isEmpty)
                #expect(!clickType.sfSymbolName.isEmpty)
            }
        }
    }

    @Test("US-3.6: ButtonClickSlots defaults, clamping, binding flags, and Codable round-trip")
    func buttonClickSlotsDefaultsAndSanitization() throws {
        let defaults = ButtonClickSlots()
        #expect(defaults.singleClick == nil)
        #expect(defaults.doubleClick == nil)
        #expect(defaults.hold == nil)
        #expect(defaults.holdThresholdMs == 400)
        #expect(defaults.doubleClickWindowMs == 280)
        #expect(defaults.hasDoubleClickBinding == false)
        #expect(defaults.hasHoldBinding == false)

        let clampedLow = ButtonClickSlots(holdThresholdMs: 10, doubleClickWindowMs: 25)
        #expect(clampedLow.holdThresholdMs == 200)
        #expect(clampedLow.doubleClickWindowMs == 150)

        let clampedHigh = ButtonClickSlots(holdThresholdMs: 5_000, doubleClickWindowMs: 2_000)
        #expect(clampedHigh.holdThresholdMs == 1200)
        #expect(clampedHigh.doubleClickWindowMs == 500)

        let disabledBindings = ButtonClickSlots(
            singleClick: .systemAction(.copy),
            doubleClick: .disabled,
            hold: .disabled
        )
        #expect(disabledBindings.hasDoubleClickBinding == false)
        #expect(disabledBindings.hasHoldBinding == false)

        let populated = ButtonClickSlots(
            singleClick: .systemAction(.navigateBack),
            doubleClick: .systemAction(.smartZoom),
            hold: .systemAction(.missionControl),
            holdThresholdMs: 550,
            doubleClickWindowMs: 320
        )
        #expect(populated.hasDoubleClickBinding == true)
        #expect(populated.hasHoldBinding == true)

        let data = try JSONEncoder().encode(populated)
        let decoded = try JSONDecoder().decode(ButtonClickSlots.self, from: data)
        #expect(decoded == populated)

        // Out-of-range JSON payload must be sanitized on decode.
        let dirtyJSON = Data(#"{"holdThresholdMs":99999,"doubleClickWindowMs":5}"#.utf8)
        let decodedDirty = try JSONDecoder().decode(ButtonClickSlots.self, from: dirtyJSON)
        #expect(decodedDirty.holdThresholdMs == 1200)
        #expect(decodedDirty.doubleClickWindowMs == 150)
    }

    @Test("US-3.6: Single click fires with ZERO added delay when Double Click and Hold are empty")
    func zeroDelaySingleClickWhenDoubleAndHoldEmpty() {
        let singleAction: ShortcutAction = .systemAction(.navigateBack)
        var recognizer = ClickTypeRecognizer(
            slots: ButtonClickSlots(singleClick: singleAction, doubleClick: nil, hold: nil)
        )

        // Fires immediately on mouse down without any wait window.
        let downOutcome = recognizer.handleMouseDown(timestampMs: 1_000)
        #expect(downOutcome == .fire(.singleClick, singleAction))
        #expect(recognizer.isPending == false)
        #expect(recognizer.nextDeadlineMs == nil)

        // Matching mouse up must not double-fire.
        let upOutcome = recognizer.handleMouseUp(timestampMs: 1_045)
        #expect(upOutcome == .none)
        #expect(recognizer.checkTimeouts(nowMs: 2_000) == .none)

        // Same zero-delay guarantee when doubleClick/hold are explicitly `.disabled`.
        recognizer.updateSlots(
            ButtonClickSlots(singleClick: .systemAction(.lineStart), doubleClick: .disabled, hold: .disabled)
        )
        #expect(recognizer.handleMouseDown(timestampMs: 3_000) == .fire(.singleClick, .systemAction(.lineStart)))
        #expect(recognizer.nextDeadlineMs == nil)
        #expect(recognizer.handleMouseUp(timestampMs: 3_030) == .none)
    }

    @Test("US-3.6: Double Click fires within window; Single Click fires after window timeout")
    func doubleClickWithinWindowAndSingleClickFallback() {
        let singleAction: ShortcutAction = .systemAction(.copy)
        let doubleAction: ShortcutAction = .systemAction(.paste)
        var recognizer = ClickTypeRecognizer(
            slots: ButtonClickSlots(
                singleClick: singleAction,
                doubleClick: doubleAction,
                hold: nil,
                doubleClickWindowMs: 280
            )
        )

        // Double click within 280 ms window.
        #expect(recognizer.handleMouseDown(timestampMs: 1_000) == .pendingHoldOrDouble)
        #expect(recognizer.handleMouseUp(timestampMs: 1_040) == .pendingHoldOrDouble)
        #expect(recognizer.nextDeadlineMs == 1_320)
        #expect(recognizer.handleMouseDown(timestampMs: 1_240) == .fire(.doubleClick, doubleAction))
        #expect(recognizer.handleMouseUp(timestampMs: 1_280) == .none)
        #expect(recognizer.isPending == false)

        // Single click falls back after 280 ms expires without a second tap.
        #expect(recognizer.handleMouseDown(timestampMs: 2_000) == .pendingHoldOrDouble)
        #expect(recognizer.handleMouseUp(timestampMs: 2_050) == .pendingHoldOrDouble)
        #expect(recognizer.checkTimeouts(nowMs: 2_329) == .none)
        #expect(recognizer.checkTimeouts(nowMs: 2_330) == .fire(.singleClick, singleAction))
        #expect(recognizer.isPending == false)
    }

    @Test("US-3.6: Hold fires at default 400ms and custom thresholds; short press disambiguates cleanly to Single Click")
    func holdThresholdAndSingleClickDisambiguation() {
        let singleAction: ShortcutAction = .systemAction(.lineStart)
        let holdAction: ShortcutAction = .systemAction(.lineEnd)

        // Default 400 ms threshold.
        var recognizer = ClickTypeRecognizer(
            slots: ButtonClickSlots(singleClick: singleAction, doubleClick: nil, hold: holdAction)
        )

        // Held past 400 ms -> fires Hold via checkTimeouts, mouseUp does not fire Single Click.
        #expect(recognizer.handleMouseDown(timestampMs: 1_000) == .pendingHoldOrDouble)
        #expect(recognizer.nextDeadlineMs == 1_400)
        #expect(recognizer.checkTimeouts(nowMs: 1_399) == .none)
        #expect(recognizer.checkTimeouts(nowMs: 1_400) == .fire(.hold, holdAction))
        #expect(recognizer.handleMouseUp(timestampMs: 1_550) == .none)

        // Short release (< 400 ms) with empty doubleClick -> fires Single Click immediately on release.
        #expect(recognizer.handleMouseDown(timestampMs: 2_000) == .pendingHoldOrDouble)
        #expect(recognizer.handleMouseUp(timestampMs: 2_180) == .fire(.singleClick, singleAction))
        #expect(recognizer.nextDeadlineMs == nil)

        // Custom 650 ms hold threshold (even if released without an intermediate checkTimeouts poll).
        recognizer.updateSlots(
            ButtonClickSlots(
                singleClick: singleAction,
                doubleClick: nil,
                hold: holdAction,
                holdThresholdMs: 650
            )
        )
        #expect(recognizer.handleMouseDown(timestampMs: 5_000) == .pendingHoldOrDouble)
        #expect(recognizer.nextDeadlineMs == 5_650)
        #expect(recognizer.checkTimeouts(nowMs: 5_500) == .none)
        #expect(recognizer.handleMouseUp(timestampMs: 5_700) == .fire(.hold, holdAction))
    }

    @Test("US-3.6: Full three-way disambiguation across Single Click, Double Click, and Hold")
    func threeWaySingleDoubleHoldDisambiguation() {
        let singleAction: ShortcutAction = .systemAction(.copy)
        let doubleAction: ShortcutAction = .systemAction(.smartZoom)
        let holdAction: ShortcutAction = .systemAction(.missionControl)

        var recognizer = ClickTypeRecognizer(
            slots: ButtonClickSlots(
                singleClick: singleAction,
                doubleClick: doubleAction,
                hold: holdAction,
                holdThresholdMs: 400,
                doubleClickWindowMs: 250
            )
        )

        // 1. Hold path.
        #expect(recognizer.handleMouseDown(timestampMs: 1_000) == .pendingHoldOrDouble)
        #expect(recognizer.checkTimeouts(nowMs: 1_400) == .fire(.hold, holdAction))
        #expect(recognizer.handleMouseUp(timestampMs: 1_500) == .none)

        // 2. Double-click path.
        #expect(recognizer.handleMouseDown(timestampMs: 2_000) == .pendingHoldOrDouble)
        #expect(recognizer.handleMouseUp(timestampMs: 2_060) == .pendingHoldOrDouble)
        #expect(recognizer.handleMouseDown(timestampMs: 2_250) == .fire(.doubleClick, doubleAction))
        #expect(recognizer.handleMouseUp(timestampMs: 2_300) == .none)

        // 3. Single-click path (short tap + double-click window expires).
        #expect(recognizer.handleMouseDown(timestampMs: 3_000) == .pendingHoldOrDouble)
        #expect(recognizer.handleMouseUp(timestampMs: 3_050) == .pendingHoldOrDouble)
        #expect(recognizer.checkTimeouts(nowMs: 3_299) == .none)
        #expect(recognizer.checkTimeouts(nowMs: 3_300) == .fire(.singleClick, singleAction))
    }
}
