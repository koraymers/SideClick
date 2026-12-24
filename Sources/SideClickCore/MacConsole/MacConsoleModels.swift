import Foundation

/// Duration presets for Keep Awake (display sleep prevention).
public enum MacConsoleKeepAwakeDuration: String, CaseIterable, Identifiable, Codable, Sendable {
    case indefinite
    case fifteenMinutes
    case thirtyMinutes
    case oneHour
    case twoHours

    public var id: String { rawValue }

    public var seconds: TimeInterval? {
        switch self {
        case .indefinite: return nil
        case .fifteenMinutes: return 15 * 60
        case .thirtyMinutes: return 30 * 60
        case .oneHour: return 60 * 60
        case .twoHours: return 2 * 60 * 60
        }
    }

    public func localizedShortTitle(language: AppLanguage = AppLanguage.current) -> String {
        switch self {
        case .indefinite: return MacConsoleStrings.text(.durationIndefinite, language: language)
        case .fifteenMinutes: return MacConsoleStrings.text(.duration15m, language: language)
        case .thirtyMinutes: return MacConsoleStrings.text(.duration30m, language: language)
        case .oneHour: return MacConsoleStrings.text(.duration1h, language: language)
        case .twoHours: return MacConsoleStrings.text(.duration2h, language: language)
        }
    }
}

/// Deterministic binary (memory) and decimal (storage) byte formatting.
public enum MacConsoleBytesFormatter: Sendable {
    public enum Unit: Sendable {
        case memory // 1024-based (GiB / MiB displayed as GB / MB)
        case file   // 1000-based (GB / MB)

        var base: Double {
            switch self {
            case .memory: return 1_024
            case .file: return 1_000
            }
        }
    }

    public static func format(_ bytes: UInt64, unit: Unit) -> String {
        let base = unit.base
        let value = Double(bytes)
        if value >= base * base * base {
            return String(format: "%.1f GB", value / (base * base * base))
        }
        if value >= base * base {
            return String(format: "%.0f MB", value / (base * base))
        }
        if value >= base {
            return String(format: "%.0f KB", value / base)
        }
        return "\(bytes) B"
    }

    public static func fraction(_ used: UInt64, of total: UInt64, unit: Unit) -> String {
        let base = unit.base
        let gb = base * base * base
        let usedGB = Double(used) / gb
        let totalGB = Double(total) / gb
        if totalGB >= 10 {
            return String(format: "%.1f / %.0f GB", usedGB, totalGB)
        }
        return String(format: "%.1f / %.1f GB", usedGB, totalGB)
    }
}

/// 32-bit wrap-safe CPU counter delta helper (`host_cpu_load_info`).
public struct MacConsoleCPUTicks: Equatable, Sendable {
    public let user: UInt32
    public let system: UInt32
    public let idle: UInt32
    public let nice: UInt32

    public init(user: UInt32, system: UInt32, idle: UInt32, nice: UInt32) {
        self.user = user
        self.system = system
        self.idle = idle
        self.nice = nice
    }

    public func usage(since previous: MacConsoleCPUTicks) -> Double? {
        let dUser = UInt64(user &- previous.user)
        let dSystem = UInt64(system &- previous.system)
        let dIdle = UInt64(idle &- previous.idle)
        let dNice = UInt64(nice &- previous.nice)
        let busy = dUser + dSystem + dNice
        let total = busy + dIdle
        guard total > 0 else { return nil }
        return min(max(Double(busy) / Double(total), 0), 1)
    }
}

/// Top memory-consuming running app entry.
public struct MacConsoleAppMemoryRow: Identifiable, Equatable, Sendable {
    public let id: String
    public let displayName: String
    public let bundlePath: String?
    public let bundleIdentifier: String?
    public let bytes: UInt64
    public let pids: [pid_t]

    public init(
        id: String,
        displayName: String,
        bundlePath: String?,
        bundleIdentifier: String?,
        bytes: UInt64,
        pids: [pid_t]
    ) {
        self.id = id
        self.displayName = displayName
        self.bundlePath = bundlePath
        self.bundleIdentifier = bundleIdentifier
        self.bytes = bytes
        self.pids = pids
    }
}

public enum MacConsoleStorageKind: String, CaseIterable, Identifiable, Sendable {
    case appCaches
    case packageCaches
    case xcodeDerivedData

    public var id: String { rawValue }

    public func localizedTitle(language: AppLanguage = AppLanguage.current) -> String {
        switch self {
        case .appCaches: return MacConsoleStrings.text(.bucketAppCaches, language: language)
        case .packageCaches: return MacConsoleStrings.text(.bucketPackageCaches, language: language)
        case .xcodeDerivedData: return MacConsoleStrings.text(.bucketXcodeBuilds, language: language)
        }
    }

    public var iconName: String {
        switch self {
        case .appCaches: return "square.grid.2x2"
        case .packageCaches: return "shippingbox"
        case .xcodeDerivedData: return "hammer"
        }
    }
}

/// Safe cleanup bucket representing idle directories strictly inside user's home folder.
public struct MacConsoleStorageBucket: Identifiable, Equatable, Sendable {
    public let id: String
    public let kind: MacConsoleStorageKind
    public let bytes: UInt64
    public let paths: [String]
    public var isBusy: Bool
    public var isAvailable: Bool

    public init(
        kind: MacConsoleStorageKind,
        bytes: UInt64,
        paths: [String],
        isBusy: Bool = false,
        isAvailable: Bool = true
    ) {
        self.id = kind.rawValue
        self.kind = kind
        self.bytes = bytes
        self.paths = paths
        self.isBusy = isBusy
        self.isAvailable = isAvailable
    }
}
