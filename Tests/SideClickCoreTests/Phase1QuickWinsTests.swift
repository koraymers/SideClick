import Foundation
import SideClickCore
import Testing

@Suite("Phase 1 UI Quick Wins (US-3.1 & US-3.2) Tests")
struct Phase1QuickWinsTests {
    private static let bannedTechnicalJargon: [String] = [
        "hid++",
        "iohidmanager",
        "cgevent",
        "event tap",
        "eventtap",
        "delta",
        "bundle id",
        "bundleid",
        "pid",
        "tcc",
        "quartz"
    ]

    @Test("MenuBarRightClickAction exposes all 4 cases, unique IDs, SF symbols, and defaults to .off")
    func menuBarRightClickActionCasesAndDefault() {
        #expect(MenuBarRightClickAction.allCases == [
            .off,
            .toggleGlobalPause,
            .toggleReverseScroll,
            .openMouseTest
        ])
        #expect(MenuBarRightClickAction() == .off)
        #expect(MenuBarRightClickAction.defaultAction == .off)

        let uniqueIds = Set(MenuBarRightClickAction.allCases.map(\.id))
        #expect(uniqueIds.count == 4)

        for action in MenuBarRightClickAction.allCases {
            #expect(!action.sfSymbolName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    @Test("MenuBarRightClickAction round-trips cleanly through JSON Codable for every case")
    func menuBarRightClickActionCodableRoundTrip() throws {
        struct Wrapper: Codable, Equatable {
            let action: MenuBarRightClickAction
        }

        let encoder = JSONEncoder()
        let decoder = JSONDecoder()

        for action in MenuBarRightClickAction.allCases {
            let data = try encoder.encode(Wrapper(action: action))
            let decoded = try decoder.decode(Wrapper.self, from: data)
            #expect(decoded.action == action)

            let rawString = try decoder.decode([String: String].self, from: data)["action"]
            #expect(rawString == action.rawValue)
        }
    }

    @Test("MenuBarRightClickAction displayTitle is localized, non-empty, and distinct across all 8 languages")
    func menuBarRightClickActionLocalizedTitlesAllEightLanguages() {
        #expect(AppLanguage.allCases.count == 8)

        #expect(MenuBarRightClickAction.off.displayTitle(language: .english) == "Off")
        #expect(MenuBarRightClickAction.toggleGlobalPause.displayTitle(language: .english) == "Pause or Resume")
        #expect(MenuBarRightClickAction.toggleReverseScroll.displayTitle(language: .english) == "Reverse Scroll Direction")
        #expect(MenuBarRightClickAction.openMouseTest.displayTitle(language: .english) == "Open Mouse Test")

        for language in AppLanguage.allCases {
            var seenTitles = Set<String>()
            for action in MenuBarRightClickAction.allCases {
                let title = action.displayTitle(language: language)
                let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
                #expect(
                    !trimmed.isEmpty,
                    "Empty displayTitle for action '\(action.rawValue)' in '\(language.rawValue)'"
                )
                seenTitles.insert(trimmed)
            }
            #expect(
                seenTitles.count == MenuBarRightClickAction.allCases.count,
                "Duplicate MenuBarRightClickAction titles detected in '\(language.rawValue)'"
            )
        }
    }

    @Test("Every QuickWinsStringKey is non-empty across all 8 languages")
    func quickWinsStringsCompleteInAllEightLanguages() {
        #expect(AppLanguage.allCases.count == 8)
        #expect(!QuickWinsStringKey.allCases.isEmpty)

        for key in QuickWinsStringKey.allCases {
            for language in AppLanguage.allCases {
                let value = QuickWinsStrings.text(key, language: language)
                #expect(
                    !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                    "Missing or empty quick-wins copy for key '\(key.rawValue)' in '\(language.rawValue)'"
                )
            }
        }
    }

    @Test("All QuickWinsStrings and MenuBarRightClickAction titles contain zero banned technical jargon")
    func quickWinsStringsContainZeroTechnicalJargon() {
        for key in QuickWinsStringKey.allCases {
            for language in AppLanguage.allCases {
                let value = QuickWinsStrings.text(key, language: language)
                let lowered = value.lowercased()
                for term in Self.bannedTechnicalJargon {
                    #expect(
                        !lowered.contains(term),
                        "Banned jargon '\(term)' found in key '\(key.rawValue)' (\(language.rawValue)): \(value)"
                    )
                }
            }
        }

        for action in MenuBarRightClickAction.allCases {
            for language in AppLanguage.allCases {
                let title = action.displayTitle(language: language)
                let lowered = title.lowercased()
                for term in Self.bannedTechnicalJargon {
                    #expect(
                        !lowered.contains(term),
                        "Banned jargon '\(term)' found in action '\(action.rawValue)' (\(language.rawValue)): \(title)"
                    )
                }
            }
        }
    }

    @Test("Slider live readout VoiceOver formatters format cleanly across all 8 languages")
    func sliderReadoutAccessibilityFormatters() {
        for language in AppLanguage.allCases {
            let stepValue = QuickWinsStrings.stepAccessibilityValue(35, language: language)
            #expect(stepValue.contains("35"))
            #expect(!stepValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

            let multiplierValue = QuickWinsStrings.multiplierAccessibilityValue(3.5, language: language)
            #expect(multiplierValue.contains("3.5"))
            #expect(!multiplierValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }
}
