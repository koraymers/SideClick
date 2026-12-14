import Foundation

/// Buzlu Cam Mini OSD (HUD) bildiriminin vurgu tonu.
public enum OSDHudTone: String, Equatable, Sendable {
    case accent
    case positive
    case warning
    case neutral
}

/// Ekranın altında kısa süreli (~1 sn) beliren buzlu cam OSD bildiriminin veri modeli.
public struct OSDHudNotification: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let symbolName: String
    public let title: String
    public let subtitle: String?
    public let tone: OSDHudTone
    public let durationSeconds: TimeInterval

    public init(
        id: UUID = UUID(),
        symbolName: String,
        title: String,
        subtitle: String? = nil,
        tone: OSDHudTone = .accent,
        durationSeconds: TimeInterval = 1.05
    ) {
        self.id = id
        self.symbolName = symbolName
        self.title = title
        self.subtitle = subtitle
        self.tone = tone
        self.durationSeconds = max(0.4, min(3.0, durationSeconds.isFinite ? durationSeconds : 1.05))
    }

    public static func smoothScrollToggled(
        enabled: Bool,
        language: AppLanguage = AppLanguage.current
    ) -> OSDHudNotification {
        OSDHudNotification(
            symbolName: enabled ? "waveform.path" : "minus.circle",
            title: L10n.text(enabled ? .hudSmoothScrollOn : .hudSmoothScrollOff, language: language),
            subtitle: L10n.text(.appName, language: language),
            tone: enabled ? .positive : .neutral
        )
    }

    public static func reverseScrollToggled(
        enabled: Bool,
        language: AppLanguage = AppLanguage.current
    ) -> OSDHudNotification {
        OSDHudNotification(
            symbolName: "arrow.up.arrow.down",
            title: L10n.text(enabled ? .hudReverseScrollOn : .hudReverseScrollOff, language: language),
            subtitle: L10n.text(.appName, language: language),
            tone: enabled ? .accent : .neutral
        )
    }

    public static func scrollPresetApplied(
        _ preset: ScrollPreset,
        language: AppLanguage = AppLanguage.current
    ) -> OSDHudNotification {
        OSDHudNotification(
            symbolName: preset.sfSymbolName,
            title: L10n.text(.hudPresetChanged, language: language),
            subtitle: preset.localizedTitle(language: language),
            tone: .accent
        )
    }

    public static func mappingPresetApplied(
        _ preset: MappingPreset,
        language: AppLanguage = AppLanguage.current
    ) -> OSDHudNotification {
        OSDHudNotification(
            symbolName: "sparkles",
            title: L10n.text(.hudPresetChanged, language: language),
            subtitle: preset.localizedTitle(language: language),
            tone: .accent
        )
    }

    public static func pauseStateChanged(
        isPaused: Bool,
        language: AppLanguage = AppLanguage.current
    ) -> OSDHudNotification {
        OSDHudNotification(
            symbolName: isPaused ? "pause.circle.fill" : "play.circle.fill",
            title: L10n.text(isPaused ? .hudPausedTitle : .hudResumedTitle, language: language),
            subtitle: L10n.text(isPaused ? .hudPausedSubtitle : .hudResumedSubtitle, language: language),
            tone: isPaused ? .warning : .positive
        )
    }

    public static func wheelModeChanged(
        _ mode: RadialWheelSourceMode,
        language: AppLanguage = AppLanguage.current
    ) -> OSDHudNotification {
        OSDHudNotification(
            symbolName: mode.sfSymbolName,
            title: L10n.text(.hudWheelModeChanged, language: language),
            subtitle: mode.localizedTitle(language: language),
            tone: .accent
        )
    }

    public static func clipboardAction(
        autoPasted: Bool,
        previewTitle: String,
        language: AppLanguage = AppLanguage.current
    ) -> OSDHudNotification {
        OSDHudNotification(
            symbolName: autoPasted ? "doc.on.clipboard.fill" : "doc.on.doc.fill",
            title: L10n.text(autoPasted ? .hudClipboardPasted : .hudClipboardCopied, language: language),
            subtitle: previewTitle,
            tone: .positive
        )
    }
}
