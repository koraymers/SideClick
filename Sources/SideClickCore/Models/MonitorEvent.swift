import Foundation

/// Canlı Kaydırma Grafiği (Mos Monitor) için anlık ham ve yumuşatılmış delta örneği.
public struct ScrollMonitorSample: Identifiable, Sendable {
    public let id: UUID
    public let timestamp: Date
    public let rawDeltaY: Double
    public let rawDeltaX: Double
    public let smoothDeltaY: Double
    public let smoothDeltaX: Double
    public let isDashActive: Bool
    public let isHorizontalToggled: Bool

    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        rawDeltaY: Double,
        rawDeltaX: Double,
        smoothDeltaY: Double,
        smoothDeltaX: Double,
        isDashActive: Bool = false,
        isHorizontalToggled: Bool = false
    ) {
        self.id = id
        self.timestamp = timestamp
        self.rawDeltaY = rawDeltaY
        self.rawDeltaX = rawDeltaX
        self.smoothDeltaY = smoothDeltaY
        self.smoothDeltaX = smoothDeltaX
        self.isDashActive = isDashActive
        self.isHorizontalToggled = isHorizontalToggled
    }
}

/// Canlı Olay Günlüğü (Event Monitor) kaydı.
public struct MouseMonitorEntry: Identifiable, Sendable {
    public enum Kind: String, CaseIterable, Sendable {
        case buttonMatched
        case buttonPassThrough
        case scrollRaw
        case scrollSmooth
        case internalControl
        case autoRaise

        public var title: String {
            localizedTitle(language: AppLanguage.current)
        }

        public func localizedTitle(language: AppLanguage) -> String {
            switch self {
            case .buttonMatched: return L10n.text(.monitorKindShortcut, language: language)
            case .buttonPassThrough: return L10n.text(.monitorKindButton, language: language)
            case .scrollRaw: return L10n.text(.monitorKindScrollRaw, language: language)
            case .scrollSmooth: return L10n.text(.monitorKindScrollSmooth, language: language)
            case .internalControl: return L10n.text(.monitorKindInternal, language: language)
            case .autoRaise: return L10n.text(.monitorKindAutoRaise, language: language)
            }
        }
    }

    public let id: UUID
    public let timestamp: Date
    public let kind: Kind
    public let summary: String
    public let detail: String
    public let appName: String

    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        kind: Kind,
        summary: String,
        detail: String,
        appName: String
    ) {
        self.id = id
        self.timestamp = timestamp
        self.kind = kind
        self.summary = summary
        self.detail = detail
        self.appName = appName
    }
}

/// O an ön planda olan macOS uygulamasının özeti.
public struct FrontmostAppInfo: Equatable, Hashable, Sendable {
    public let bundleIdentifier: String?
    public let appName: String
    public let bundlePath: String?

    public init(bundleIdentifier: String?, appName: String, bundlePath: String?) {
        self.bundleIdentifier = bundleIdentifier
        self.appName = appName
        self.bundlePath = bundlePath
    }
}
