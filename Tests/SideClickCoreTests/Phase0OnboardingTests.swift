import Foundation
import SideClickCore
import Testing

@Suite("Phase 0 Onboarding Feel Presets & 8-Language Copy Tests")
struct Phase0OnboardingTests {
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

    @Test("OnboardingFeelPreset exposes the 3 expected presets with valid metadata")
    func presetCasesAndMetadata() {
        #expect(OnboardingFeelPreset.allCases == [.likeMac, .likeWindows, .setUpLater])
        let uniqueIds = Set(OnboardingFeelPreset.allCases.map(\.id))
        #expect(uniqueIds.count == 3)

        for preset in OnboardingFeelPreset.allCases {
            #expect(!preset.sfSymbolName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            for language in AppLanguage.allCases {
                #expect(!preset.localizedTitle(language: language).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                #expect(!preset.localizedSubtitle(language: language).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                #expect(!preset.localizedBadge(language: language).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }

    @Test("Like Mac preset applies iPhone Feel smooth scrolling and natural direction while preserving mappings")
    func likeMacPresetAppliesSmoothAndNatural() {
        var scroll = ScrollConfig(
            smoothScrollEnabled: false,
            reverseScrollEnabled: true,
            reverseHorizontalEnabled: true,
            step: 52.0,
            speed: 4.8,
            duration: 1.2
        )
        let customMapping = ButtonMapping(
            trigger: MouseTrigger(buttonNumber: 3),
            action: .systemAction(.copy),
            note: "Custom copy"
        )
        var mappings = [customMapping]

        OnboardingFeelPreset.likeMac.apply(to: &scroll, mappings: &mappings)

        #expect(scroll.smoothScrollEnabled == true)
        #expect(ScrollPreset.iphoneWeighted.matches(scroll))
        #expect(scroll.reverseScrollEnabled == false)
        #expect(scroll.reverseHorizontalEnabled == false)
        #expect(mappings == [customMapping])
    }

    @Test("Like Windows preset applies classic wheel, reversed direction, and Standard 5-Button shortcuts")
    func likeWindowsPresetAppliesClassicReversedAndStandardMappings() {
        var scroll = ScrollConfig(
            smoothScrollEnabled: true,
            reverseScrollEnabled: false,
            reverseHorizontalEnabled: true
        )
        var mappings: [ButtonMapping] = []

        OnboardingFeelPreset.likeWindows.apply(to: &scroll, mappings: &mappings, language: .english)

        #expect(scroll.smoothScrollEnabled == false)
        #expect(ScrollPreset.classicRaw.matches(scroll))
        #expect(scroll.reverseScrollEnabled == true)
        #expect(scroll.reverseHorizontalEnabled == false)

        let expectedStandard = MappingPreset.standardFiveButton.localizedMappings(language: .english)
        #expect(mappings.count == expectedStandard.count)
        #expect(mappings.contains { $0.trigger == MouseTrigger(buttonNumber: 3) && $0.action == .systemAction(.navigateBack) })
        #expect(mappings.contains { $0.trigger == MouseTrigger(buttonNumber: 4) && $0.action == .systemAction(.navigateForward) })
        #expect(mappings.contains {
            $0.trigger == MouseTrigger(buttonNumber: 2, modifiers: [.command])
                && $0.action == .systemAction(.missionControl)
        })
    }

    @Test("Set up later preset leaves scroll settings and mappings completely unchanged")
    func setUpLaterPresetIsNoOp() {
        let initialScroll = ScrollConfig(
            smoothScrollEnabled: true,
            reverseScrollEnabled: true,
            reverseHorizontalEnabled: false,
            blockHorizontalEnabled: true,
            step: 44.0,
            speed: 3.6,
            duration: 2.0
        )
        let initialMappings = [
            ButtonMapping(
                trigger: MouseTrigger(buttonNumber: 4),
                action: .systemAction(.paste),
                note: "Keep me"
            )
        ]

        var scroll = initialScroll
        var mappings = initialMappings

        OnboardingFeelPreset.setUpLater.apply(to: &scroll, mappings: &mappings)

        #expect(scroll == initialScroll)
        #expect(mappings == initialMappings)
    }

    @Test("Switching from Like Windows to Like Mac restores smooth natural scrolling")
    func switchingFromWindowsToMacRestoresSmoothNatural() {
        var scroll = ScrollConfig()
        var mappings = AppConfig.defaultMappings(language: .english)

        OnboardingFeelPreset.likeWindows.apply(to: &scroll, mappings: &mappings, language: .english)
        #expect(!scroll.smoothScrollEnabled)
        #expect(scroll.reverseScrollEnabled)

        OnboardingFeelPreset.likeMac.apply(to: &scroll, mappings: &mappings, language: .english)
        #expect(scroll.smoothScrollEnabled)
        #expect(ScrollPreset.iphoneWeighted.matches(scroll))
        #expect(!scroll.reverseScrollEnabled)
    }

    @Test("Every OnboardingStringKey is non-empty across all 8 languages")
    func onboardingStringsCompleteInAllEightLanguages() {
        #expect(AppLanguage.allCases.count == 8)
        #expect(!OnboardingStringKey.allCases.isEmpty)

        for key in OnboardingStringKey.allCases {
            for language in AppLanguage.allCases {
                let value = OnboardingStrings.text(key, language: language)
                #expect(
                    !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                    "Missing or empty onboarding copy for key '\(key.rawValue)' in '\(language.rawValue)'"
                )
            }
        }
    }

    @Test("All onboarding strings across all 8 languages contain zero banned technical jargon")
    func onboardingStringsContainZeroTechnicalJargon() {
        for key in OnboardingStringKey.allCases {
            for language in AppLanguage.allCases {
                let value = OnboardingStrings.text(key, language: language)
                let lowered = value.lowercased()
                for term in Self.bannedTechnicalJargon {
                    #expect(
                        !lowered.contains(term),
                        "Banned jargon '\(term)' found in key '\(key.rawValue)' (\(language.rawValue)): \(value)"
                    )
                }
            }
        }
    }

    @Test("Sample scroll preview rows format cleanly in all 8 languages")
    func sampleScrollPreviewRowFormatting() {
        for language in AppLanguage.allCases {
            let formatted = OnboardingStrings.sampleRowTitle(index: 7, language: language)
            #expect(formatted.contains("7"))
            #expect(!formatted.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }
}
