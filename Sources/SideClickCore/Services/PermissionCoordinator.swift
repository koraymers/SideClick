import AppKit
import Combine
import Foundation

/// Least-privilege permissions managed by SideClick.
/// Only `.accessibility` is required at first launch; `.downloads` and `.automation`
/// are strictly Just-in-Time and never triggered at startup.
public enum JustInTimePermissionKind: String, CaseIterable, Identifiable, Equatable, Hashable, Sendable {
    case accessibility
    case downloads
    case automation

    public var id: String { rawValue }

    /// Only Accessibility is requested on first launch.
    public var isRequiredAtFirstLaunch: Bool {
        self == .accessibility
    }

    public func localizedTitle(language: AppLanguage = .current) -> String {
        switch self {
        case .accessibility:
            return PlatformStrings.text(.permissionAccessibilityTitle, language: language)
        case .downloads:
            return PlatformStrings.text(.permissionDownloadsTitle, language: language)
        case .automation:
            return PlatformStrings.text(.permissionAutomationTitle, language: language)
        }
    }

    public func localizedDescription(language: AppLanguage = .current) -> String {
        switch self {
        case .accessibility:
            return PlatformStrings.text(.permissionAccessibilityDescription, language: language)
        case .downloads:
            return PlatformStrings.text(.permissionDownloadsDescription, language: language)
        case .automation:
            return PlatformStrings.text(.permissionAutomationDescription, language: language)
        }
    }
}

/// Lifecycle state for a Just-in-Time permission.
public enum JustInTimePermissionState: String, CaseIterable, Equatable, Hashable, Sendable {
    case notRequested
    case granted
    case denied

    public func localizedBadge(language: AppLanguage = .current) -> String {
        switch self {
        case .notRequested:
            return PlatformStrings.text(.permissionStatusNotRequested, language: language)
        case .granted:
            return PlatformStrings.text(.permissionStatusGranted, language: language)
        case .denied:
            return PlatformStrings.text(.permissionStatusDenied, language: language)
        }
    }
}

/// macOS Fn (🌐) key conflict state based on `com.apple.HIToolbox` `AppleFnUsageType`.
/// `0` ("Do Nothing") is configured without conflict; any non-zero value conflicts with SideClick's Fn trigger.
public enum FnKeyConflictStatus: Equatable, Sendable {
    case configured
    case conflictDetected(usageType: Int)

    public static let hiToolboxSuiteName = "com.apple.HIToolbox"
    public static let appleFnUsageTypeKey = "AppleFnUsageType"
    public static let keyboardSettingsPrimaryURL = URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension")!
    public static let keyboardSettingsFallbackURL = URL(string: "x-apple.systempreferences:com.apple.preference.keyboard")!

    public var isConflict: Bool {
        if case .conflictDetected = self {
            return true
        }
        return false
    }

    /// Pure testable resolver for `AppleFnUsageType` (0 = Do Nothing / configured; non-zero = conflict).
    public static func resolveFnConflict(appleFnUsageType: Int) -> FnKeyConflictStatus {
        appleFnUsageType == 0 ? .configured : .conflictDetected(usageType: appleFnUsageType)
    }

    /// Reads the live macOS `AppleFnUsageType` preference from `com.apple.HIToolbox`.
    public static func currentFnConflictStatus(
        defaults: UserDefaults? = UserDefaults(suiteName: hiToolboxSuiteName)
    ) -> FnKeyConflictStatus {
        let usageType = defaults?.integer(forKey: appleFnUsageTypeKey) ?? 0
        return resolveFnConflict(appleFnUsageType: usageType)
    }

    /// Opens macOS Keyboard Settings, trying the modern Ventura+ extension URL first and
    /// falling back to the legacy preference pane URL.
    @discardableResult
    public static func openKeyboardSettings(opener: (URL) -> Bool) -> Bool {
        if opener(keyboardSettingsPrimaryURL) {
            return true
        }
        return opener(keyboardSettingsFallbackURL)
    }

    @discardableResult
    public static func openKeyboardSettings() -> Bool {
        openKeyboardSettings { NSWorkspace.shared.open($0) }
    }

    public func localizedTitle(language: AppLanguage = .current) -> String {
        switch self {
        case .configured:
            return PlatformStrings.text(.fnKeyStatusConfiguredTitle, language: language)
        case .conflictDetected:
            return PlatformStrings.text(.fnKeyConflictTitle, language: language)
        }
    }

    public func localizedMessage(language: AppLanguage = .current) -> String {
        switch self {
        case .configured:
            return PlatformStrings.text(.fnKeyStatusConfiguredMessage, language: language)
        case .conflictDetected:
            return PlatformStrings.text(.fnKeyConflictMessage, language: language)
        }
    }
}

/// Coordinates least-privilege Just-in-Time permissions, Fn (🌐) conflict detection,
/// and bounded polling (`<= 1s`, active ONLY while `isPermissionsViewOpen == true`).
///
/// Privacy guarantees:
/// - First launch only checks/requests Accessibility.
/// - `~/Downloads` and Automation are NEVER triggered at startup.
/// - Screen Recording, Camera, Microphone, Location, Contacts, and Full Disk Access are never requested.
@MainActor
public final class PermissionCoordinator: ObservableObject {
    public nonisolated static let defaultPollingIntervalNanoseconds: UInt64 = 750_000_000
    public nonisolated static let minimumPollingIntervalNanoseconds: UInt64 = 50_000_000
    public nonisolated static let maximumPollingIntervalNanoseconds: UInt64 = 1_000_000_000

    public nonisolated static let accessibilitySettingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
    public nonisolated static let downloadsSettingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_FilesAndFolders")!
    public nonisolated static let automationSettingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")!

    /// Permissions allowed to be prompted during first launch.
    public nonisolated static let firstLaunchAllowedPermissions: [JustInTimePermissionKind] = [.accessibility]

    @Published public private(set) var accessibilityStatus: PermissionStatus
    @Published public private(set) var states: [JustInTimePermissionKind: JustInTimePermissionState]
    @Published public private(set) var fnConflictStatus: FnKeyConflictStatus
    @Published public var isPermissionsViewOpen: Bool = false {
        didSet {
            guard isPermissionsViewOpen != oldValue else { return }
            updatePollingLifecycle()
        }
    }

    public let pollingIntervalNanoseconds: UInt64

    public var accessibilityState: JustInTimePermissionState {
        states[.accessibility] ?? .notRequested
    }

    public var downloadsState: JustInTimePermissionState {
        states[.downloads] ?? .notRequested
    }

    public var automationState: JustInTimePermissionState {
        states[.automation] ?? .notRequested
    }

    public var isPollingActive: Bool {
        pollingTask != nil
    }

    private var hasRequestedAccessibility: Bool = false
    private var hasRequestedDownloads: Bool = false
    private var hasRequestedAutomation: Bool = false

    private let accessibilityProvider: @Sendable () -> PermissionStatus
    private let accessibilityPrompter: @MainActor () -> Bool
    private let downloadsProbe: @Sendable () -> JustInTimePermissionState
    private let fnUsageTypeProvider: @Sendable () -> Int
    private let urlOpener: @MainActor (URL) -> Bool

    private let notificationCenter: NotificationCenter
    nonisolated(unsafe) private var didBecomeActiveObserver: NSObjectProtocol?
    nonisolated(unsafe) private var pollingTask: Task<Void, Never>?

    public init(
        accessibilityProvider: @escaping @Sendable () -> PermissionStatus = { PermissionManager.currentStatus() },
        accessibilityPrompter: @escaping @MainActor () -> Bool = { PermissionManager.promptForMinimumAccessibility() },
        downloadsProbe: @escaping @Sendable () -> JustInTimePermissionState = { PermissionCoordinator.probeDownloadsAccess() },
        fnUsageTypeProvider: @escaping @Sendable () -> Int = { PermissionCoordinator.readSystemFnUsageType() },
        urlOpener: @escaping @MainActor (URL) -> Bool = { NSWorkspace.shared.open($0) },
        notificationCenter: NotificationCenter = .default,
        pollingIntervalNanoseconds: UInt64 = PermissionCoordinator.defaultPollingIntervalNanoseconds
    ) {
        self.accessibilityProvider = accessibilityProvider
        self.accessibilityPrompter = accessibilityPrompter
        self.downloadsProbe = downloadsProbe
        self.fnUsageTypeProvider = fnUsageTypeProvider
        self.urlOpener = urlOpener
        self.notificationCenter = notificationCenter
        self.pollingIntervalNanoseconds = Self.clampedPollingIntervalNanoseconds(pollingIntervalNanoseconds)

        let initialAccessibility = accessibilityProvider()
        self.accessibilityStatus = initialAccessibility
        self.states = [
            .accessibility: Self.resolvePermissionState(
                isGranted: initialAccessibility.minimumGranted,
                hasRequested: false
            ),
            .downloads: .notRequested,
            .automation: .notRequested
        ]
        self.fnConflictStatus = Self.resolveFnConflict(appleFnUsageType: fnUsageTypeProvider())

        self.didBecomeActiveObserver = notificationCenter.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshStatus()
            }
        }
    }

    deinit {
        pollingTask?.cancel()
        if let observer = didBecomeActiveObserver {
            notificationCenter.removeObserver(observer)
        }
    }

    // MARK: - Pure Testable Helpers

    /// Resolves a permission's UI state from live grant status and whether the user has already initiated a request.
    public nonisolated static func resolvePermissionState(
        isGranted: Bool,
        hasRequested: Bool
    ) -> JustInTimePermissionState {
        if isGranted {
            return .granted
        }
        return hasRequested ? .denied : .notRequested
    }

    /// Pure testable Fn (🌐) conflict resolver.
    public nonisolated static func resolveFnConflict(appleFnUsageType: Int) -> FnKeyConflictStatus {
        FnKeyConflictStatus.resolveFnConflict(appleFnUsageType: appleFnUsageType)
    }

    /// Reads live macOS Fn (🌐) conflict status from `com.apple.HIToolbox`.
    public nonisolated static func currentFnConflictStatus(
        defaults: UserDefaults? = UserDefaults(suiteName: FnKeyConflictStatus.hiToolboxSuiteName)
    ) -> FnKeyConflictStatus {
        FnKeyConflictStatus.currentFnConflictStatus(defaults: defaults)
    }

    /// Opens Keyboard Settings with modern extension URL and legacy fallback.
    @discardableResult
    public nonisolated static func openKeyboardSettings(opener: (URL) -> Bool) -> Bool {
        FnKeyConflictStatus.openKeyboardSettings(opener: opener)
    }

    /// Opens macOS Keyboard Settings using `NSWorkspace.shared`.
    @discardableResult
    public nonisolated static func openKeyboardSettings() -> Bool {
        FnKeyConflictStatus.openKeyboardSettings()
    }

    /// Polling is strictly allowed ONLY while the Permissions view is open.
    public nonisolated static func shouldPoll(isPermissionsViewOpen: Bool) -> Bool {
        isPermissionsViewOpen
    }

    /// Clamps polling cadence to `[50ms, 1s]` so status updates remain `<= 1s`.
    public nonisolated static func clampedPollingIntervalNanoseconds(_ requested: UInt64) -> UInt64 {
        min(max(requested, minimumPollingIntervalNanoseconds), maximumPollingIntervalNanoseconds)
    }

    public nonisolated static func readSystemFnUsageType(
        defaults: UserDefaults? = UserDefaults(suiteName: FnKeyConflictStatus.hiToolboxSuiteName)
    ) -> Int {
        defaults?.integer(forKey: FnKeyConflictStatus.appleFnUsageTypeKey) ?? 0
    }

    /// Performs a Just-in-Time probe of `~/Downloads`. Must NEVER be invoked at startup.
    public nonisolated static func probeDownloadsAccess(directoryURL: URL? = nil) -> JustInTimePermissionState {
        let targetURL = directoryURL ?? FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Downloads", isDirectory: true)
        let (_, accessStatus) = DownloadsWatcher.scanDirectory(targetURL, maxItems: 1)
        switch accessStatus {
        case .active:
            return .granted
        case .permissionDenied, .directoryMissing, .inactive:
            return .denied
        }
    }

    // MARK: - Live Actions & State Refresh

    public func state(for kind: JustInTimePermissionKind) -> JustInTimePermissionState {
        states[kind] ?? .notRequested
    }

    /// Refreshes Accessibility and Fn conflict status without ever triggering Downloads or Automation prompts.
    public func refreshStatus() {
        let currentAccessibility = accessibilityProvider()
        accessibilityStatus = currentAccessibility
        states[.accessibility] = Self.resolvePermissionState(
            isGranted: currentAccessibility.minimumGranted,
            hasRequested: hasRequestedAccessibility
        )
        fnConflictStatus = Self.resolveFnConflict(appleFnUsageType: fnUsageTypeProvider())

        // Re-check Downloads ONLY after the user has explicitly initiated a Just-in-Time Downloads request.
        if hasRequestedDownloads {
            states[.downloads] = downloadsProbe()
        }
    }

    /// Requests Accessibility permission (the only permission requested at first launch).
    @discardableResult
    public func requestAccessibilityPermission() -> JustInTimePermissionState {
        hasRequestedAccessibility = true
        _ = accessibilityPrompter()
        refreshStatus()
        return accessibilityState
    }

    /// Just-in-Time request for `~/Downloads` folder access (only called when user enables Recent Downloads).
    @discardableResult
    public func requestDownloadsPermission() -> JustInTimePermissionState {
        hasRequestedDownloads = true
        let result = downloadsProbe()
        states[.downloads] = result
        return result
    }

    /// Opens macOS Privacy & Security -> Accessibility settings.
    @discardableResult
    public func openAccessibilitySettings() -> Bool {
        urlOpener(Self.accessibilitySettingsURL)
    }

    /// Opens macOS Privacy & Security -> Files and Folders settings for Downloads recovery.
    @discardableResult
    public func openDownloadsSettings() -> Bool {
        urlOpener(Self.downloadsSettingsURL)
    }

    /// Opens macOS Privacy & Security -> Automation settings (Just-in-Time; never called at startup).
    @discardableResult
    public func openAutomationSettings() -> Bool {
        hasRequestedAutomation = true
        return urlOpener(Self.automationSettingsURL)
    }

    /// Records the outcome of a Just-in-Time Automation action so the status badge stays accurate.
    public func recordAutomationResult(granted: Bool) {
        hasRequestedAutomation = true
        states[.automation] = Self.resolvePermissionState(
            isGranted: granted,
            hasRequested: hasRequestedAutomation
        )
    }

    /// Opens macOS Keyboard Settings with modern extension URL and legacy fallback.
    @discardableResult
    public func openKeyboardSettings() -> Bool {
        Self.openKeyboardSettings(opener: urlOpener)
    }

    // MARK: - Bounded Polling Lifecycle

    private func updatePollingLifecycle() {
        if Self.shouldPoll(isPermissionsViewOpen: isPermissionsViewOpen) {
            refreshStatus()
            startPolling()
        } else {
            stopPolling()
        }
    }

    private func startPolling() {
        guard pollingTask == nil else { return }
        let interval = pollingIntervalNanoseconds
        pollingTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                do {
                    try await Task.sleep(nanoseconds: interval)
                } catch {
                    break
                }
                guard !Task.isCancelled, let self, self.isPermissionsViewOpen else {
                    break
                }
                self.refreshStatus()
            }
        }
    }

    private func stopPolling() {
        pollingTask?.cancel()
        pollingTask = nil
    }
}
