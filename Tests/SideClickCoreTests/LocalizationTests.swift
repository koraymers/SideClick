import Carbon.HIToolbox
import SideClickCore
import Testing

@Suite("Localization (8 Languages), Themes & ScrollPresets Tests")
struct LocalizationTests {
    @Test("AppLanguage resolves all 8 supported macOS languages with English fallback")
    func preferredLanguageResolution() {
        #expect(AppLanguage.resolve(preferredLanguages: ["tr-TR", "en-US"]) == .turkish)
        #expect(AppLanguage.resolve(preferredLanguages: ["en-US", "tr-TR"]) == .english)
        #expect(AppLanguage.resolve(preferredLanguages: ["es-ES", "en-US"]) == .spanish)
        #expect(AppLanguage.resolve(preferredLanguages: ["es-MX"]) == .spanish)
        #expect(AppLanguage.resolve(preferredLanguages: ["zh-Hans-CN", "en-US"]) == .simplifiedChinese)
        #expect(AppLanguage.resolve(preferredLanguages: ["zh-CN"]) == .simplifiedChinese)
        #expect(AppLanguage.resolve(preferredLanguages: ["de-DE", "en-US"]) == .german)
        #expect(AppLanguage.resolve(preferredLanguages: ["de-AT"]) == .german)
        #expect(AppLanguage.resolve(preferredLanguages: ["fr-FR", "en-US"]) == .french)
        #expect(AppLanguage.resolve(preferredLanguages: ["fr-CA"]) == .french)
        #expect(AppLanguage.resolve(preferredLanguages: ["it-IT", "en-US"]) == .italian)
        #expect(AppLanguage.resolve(preferredLanguages: ["it-CH"]) == .italian)
        #expect(AppLanguage.resolve(preferredLanguages: ["ru-RU", "en-US"]) == .russian)
        #expect(AppLanguage.resolve(preferredLanguages: ["ru"]) == .russian)
        #expect(AppLanguage.resolve(preferredLanguages: ["ja-JP", "ko-KR"]) == .english)
        #expect(AppLanguage.resolve(preferredLanguages: []) == .english)

        AppLanguage.setOverride(.italian)
        #expect(AppLanguage.current == .italian)
        AppLanguage.setOverride(.russian)
        #expect(AppLanguage.current == .russian)
        AppLanguage.setOverride(nil)
    }

    @Test("Every L10nKey returns non-empty text in all 8 languages")
    func allL10nKeysNonEmptyInAllEightLanguages() {
        #expect(AppLanguage.allCases.count == 8)
        for key in L10nKey.allCases {
            for lang in AppLanguage.allCases {
                let text = L10n.text(key, language: lang)
                #expect(!text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }

    @Test("App Exposé and Browser Middle Click are clearly localized in all 8 languages")
    func appExposeAndBrowserMiddleClickLocalized() {
        #expect(SystemAction.appExpose.localizedTitle(language: .turkish).contains("Uygulama Pencerelerini"))
        #expect(SystemAction.appExpose.localizedTitle(language: .english).contains("Show App Windows"))
        #expect(SystemAction.appExpose.localizedTitle(language: .spanish).contains("Mostrar ventanas"))
        #expect(SystemAction.appExpose.localizedTitle(language: .simplifiedChinese).contains("显示当前应用所有窗口"))
        #expect(SystemAction.appExpose.localizedTitle(language: .german).contains("App-Fenster anzeigen"))
        #expect(SystemAction.appExpose.localizedTitle(language: .french).contains("Afficher les fenêtres"))
        #expect(SystemAction.appExpose.localizedTitle(language: .italian).contains("Mostra finestre"))
        #expect(SystemAction.appExpose.localizedTitle(language: .russian).contains("Окна приложения"))

        for lang in AppLanguage.allCases {
            #expect(SystemAction.browserMiddleClick.localizedCategory(language: lang) == L10n.text(.catNavigation, language: lang))
            #expect(!SystemAction.browserMiddleClick.localizedTitle(language: lang).isEmpty)
        }
    }

    @Test("ThemeConfig provides 8 accent colors and 4 surface styles with full localization")
    func themeColorsAndSurfaceStyles() {
        #expect(AppAccentColor.allCases.count == 8)
        for color in AppAccentColor.allCases {
            let rgb = color.rgbComponents
            #expect(rgb.red >= 0 && rgb.red <= 1)
            #expect(rgb.green >= 0 && rgb.green <= 1)
            #expect(rgb.blue >= 0 && rgb.blue <= 1)
            #expect(color.hexString.hasPrefix("#") && color.hexString.count == 7)
            for lang in AppLanguage.allCases {
                #expect(!color.localizedTitle(language: lang).isEmpty)
            }
        }

        #expect(AppSurfaceStyle.frostedGlass.usesFrostedBlur)
        #expect(AppSurfaceStyle.frostedDark.usesFrostedBlur)
        #expect(AppSurfaceStyle.frostedLight.usesFrostedBlur)
        #expect(!AppSurfaceStyle.classicSystem.usesFrostedBlur)
        #expect(ThemeConfig().accentColor == .amber)
    }

    @Test("ScrollPreset profiles apply and match accurately including default iPhone heavy feel")
    func scrollPresetsApplyAndMatch() {
        #expect(ScrollPreset.allCases.count == 5)
        #expect(ScrollPreset.iphoneWeighted.matches(ScrollConfig()))
        #expect(ScrollPreset.iphoneWeighted.duration > ScrollPreset.defaultBalanced.duration)
        #expect(ScrollPreset.iphoneWeighted.step < ScrollPreset.defaultBalanced.step)
        #expect(!ScrollPreset.classicRaw.smoothEnabled)

        var cfg = ScrollConfig(reverseScrollEnabled: true)
        for preset in ScrollPreset.allCases {
            preset.apply(to: &cfg)
            #expect(preset.matches(cfg))
            #expect(cfg.reverseScrollEnabled == true)
            for lang in AppLanguage.allCases {
                #expect(!preset.localizedTitle(language: lang).isEmpty)
                #expect(!preset.localizedSubtitle(language: lang).isEmpty)
            }
        }
    }
}
