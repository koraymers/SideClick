import Foundation

/// One-click onboarding feel presets for the "How should it feel?" step.
/// Pure model so preset behavior is 100% deterministic and unit-testable.
public enum OnboardingFeelPreset: String, CaseIterable, Identifiable, Sendable {
    case likeMac
    case likeWindows
    case setUpLater

    public var id: String { rawValue }

    public var sfSymbolName: String {
        switch self {
        case .likeMac:
            return "laptopcomputer"
        case .likeWindows:
            return "computermouse.fill"
        case .setUpLater:
            return "clock"
        }
    }

    public var title: String {
        localizedTitle(language: AppLanguage.current)
    }

    public func localizedTitle(language: AppLanguage) -> String {
        switch self {
        case .likeMac:
            return OnboardingStrings.text(.presetLikeMacTitle, language: language)
        case .likeWindows:
            return OnboardingStrings.text(.presetLikeWindowsTitle, language: language)
        case .setUpLater:
            return OnboardingStrings.text(.presetSetUpLaterTitle, language: language)
        }
    }

    public var subtitle: String {
        localizedSubtitle(language: AppLanguage.current)
    }

    public func localizedSubtitle(language: AppLanguage) -> String {
        switch self {
        case .likeMac:
            return OnboardingStrings.text(.presetLikeMacSubtitle, language: language)
        case .likeWindows:
            return OnboardingStrings.text(.presetLikeWindowsSubtitle, language: language)
        case .setUpLater:
            return OnboardingStrings.text(.presetSetUpLaterSubtitle, language: language)
        }
    }

    public var badge: String {
        localizedBadge(language: AppLanguage.current)
    }

    public func localizedBadge(language: AppLanguage) -> String {
        switch self {
        case .likeMac:
            return OnboardingStrings.text(.presetLikeMacBadge, language: language)
        case .likeWindows:
            return OnboardingStrings.text(.presetLikeWindowsBadge, language: language)
        case .setUpLater:
            return OnboardingStrings.text(.presetSetUpLaterBadge, language: language)
        }
    }

    /// Applies the selected onboarding feel preset to scroll settings and button mappings.
    /// - `.likeMac`: iPhone Feel smooth scrolling + natural direction (preserves existing mappings).
    /// - `.likeWindows`: Classic discrete wheel + reversed scroll direction + Standard 5-Button shortcuts.
    /// - `.setUpLater`: Leaves scroll settings and mappings untouched.
    public func apply(to scroll: inout ScrollConfig, mappings: inout [ButtonMapping]) {
        apply(to: &scroll, mappings: &mappings, language: AppLanguage.current)
    }

    /// Language-explicit overload for deterministic testing and localized shortcut notes.
    public func apply(
        to scroll: inout ScrollConfig,
        mappings: inout [ButtonMapping],
        language: AppLanguage
    ) {
        switch self {
        case .likeMac:
            ScrollPreset.iphoneWeighted.apply(to: &scroll)
            scroll.reverseScrollEnabled = false
            scroll.reverseHorizontalEnabled = false

        case .likeWindows:
            ScrollPreset.classicRaw.apply(to: &scroll)
            scroll.reverseScrollEnabled = true
            scroll.reverseHorizontalEnabled = false
            mappings = MappingPreset.standardFiveButton.localizedMappings(language: language)

        case .setUpLater:
            break
        }
    }
}
