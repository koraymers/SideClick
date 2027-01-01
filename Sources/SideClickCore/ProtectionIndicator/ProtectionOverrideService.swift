import AppKit
import ApplicationServices
import Combine
import CoreGraphics
import Darwin
import Foundation
import notify
import os

/// Restricts the macOS Open panel so the user can select only the exact settings file or folder requested.
@MainActor
private final class OnlyTargetPanelDelegate: NSObject, NSOpenSavePanelDelegate {
    let targetPath: String

    init(targetPath: String) {
        self.targetPath = targetPath
    }

    func panel(_ sender: Any, shouldEnable url: URL) -> Bool {
        url.standardizedFileURL.path == targetPath
    }
}

/// Manages scoped per-file access to the two protected macOS preference locations used by Indicator Shield.
/// Full Disk Access is not required; security-scoped bookmarks are stored under `SideClick.Disbar.bookmark.*`.
public enum ProtectionFileAccess {
    public static let controlCenterURL: URL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Group Containers/group.com.apple.controlcenter/Library/Preferences", isDirectory: true)
    public static let universalAccessURL: URL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Preferences/com.apple.universalaccess.plist", isDirectory: false)
    public static let controlCenterDomainPath: String = controlCenterURL
        .appendingPathComponent("group.com.apple.controlcenter")
        .path

    public enum Location: String, CaseIterable, Sendable {
        case controlCenter
        case universalAccess

        public var url: URL {
            switch self {
            case .controlCenter: return ProtectionFileAccess.controlCenterURL
            case .universalAccess: return ProtectionFileAccess.universalAccessURL
            }
        }

        fileprivate var bookmarkKey: String {
            "SideClick.Disbar.bookmark.\(rawValue)"
        }
    }

    private static let probeKey = "SideClickDisbarAccessCheck"
    private static let probeCache = OSAllocatedUnfairLock<(writable: Bool, checked: Date)?>(initialState: nil)
    /// Retains active security-scoped URLs so macOS does not revoke access when local variables exit scope.
    private static let activeScopedURLs = OSAllocatedUnfairLock<[Location: URL]>(initialState: [:])

    /// Single source of truth: returns `true` ONLY when `ControlCenterAllowlistCodec.readTrackedArray`
    /// genuinely succeeds (matches the exact path used when applying settings).
    public static func controlCenterReadable(domainPath: String = controlCenterDomainPath) -> Bool {
        ControlCenterAllowlistCodec.canReadTrackedArray(domainPath: domainPath)
    }

    /// Probes write access to `com.apple.universalaccess` (only invoke when tab is visible or feature is enabled).
    public static func preferencesWritable(maxAge: TimeInterval = 30) -> Bool {
        if let cached = probeCache.withLock({ $0 }), Date().timeIntervalSince(cached.checked) < maxAge {
            return cached.writable
        }
        let writable = runDefaults(["write", "com.apple.universalaccess", probeKey, "-bool", "true"])
        if writable {
            _ = runDefaults(["delete", "com.apple.universalaccess", probeKey])
        }
        probeCache.withLock { $0 = (writable, Date()) }
        return writable
    }

    public static func forgetCachedAnswer() {
        probeCache.withLock { $0 = nil }
    }

    @MainActor
    @discardableResult
    public static func requestAccess(locations: [Location]) -> Bool {
        for location in locations {
            guard requestSingleLocation(location) else { return false }
        }
        forgetCachedAnswer()
        return true
    }

    @MainActor
    private static func requestSingleLocation(_ location: Location) -> Bool {
        let target = location.url.standardizedFileURL
        NSApp.activate(ignoringOtherApps: true)
        if location == .controlCenter {
            let fd = open(target.path, O_RDONLY)
            if fd >= 0 { close(fd) }
        }

        let delegate = OnlyTargetPanelDelegate(targetPath: target.path)
        let panel = NSOpenPanel()
        panel.delegate = delegate
        panel.canChooseFiles = (location == .universalAccess)
        panel.canChooseDirectories = (location == .controlCenter)
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = false
        panel.showsHiddenFiles = true
        panel.prompt = "Allow"
        panel.directoryURL = target

        switch location {
        case .controlCenter:
            panel.title = ProtectionIndicatorStrings.text(.accessMenuBarSettings)
            panel.message = ProtectionIndicatorStrings.text(.accessMenuBarSettingsDesc)
        case .universalAccess:
            panel.title = ProtectionIndicatorStrings.text(.accessLiveActivitySettings)
            panel.message = ProtectionIndicatorStrings.text(.accessLiveActivitySettingsDesc)
        }

        let modalResponse = withExtendedLifetime(delegate) { panel.runModal() }
        guard modalResponse == .OK,
              let picked = panel.url?.standardizedFileURL,
              picked.path == target.path else {
            return false
        }

        if let bookmark = try? picked.bookmarkData(
            options: .withSecurityScope,
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        ) {
            UserDefaults.standard.set(bookmark, forKey: location.bookmarkKey)
        }
        retainScopedAccess(picked, for: location)
        return true
    }

    public static func restoreBookmarks() {
        for location in Location.allCases {
            if activeScopedURLs.withLock({ $0[location] != nil }) {
                continue
            }
            guard let data = UserDefaults.standard.data(forKey: location.bookmarkKey) else { continue }
            var stale = false
            guard let url = try? URL(
                resolvingBookmarkData: data,
                options: .withSecurityScope,
                bookmarkDataIsStale: &stale
            ) else { continue }
            retainScopedAccess(url, for: location)
            if stale, let fresh = try? url.bookmarkData(
                options: .withSecurityScope,
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            ) {
                UserDefaults.standard.set(fresh, forKey: location.bookmarkKey)
            }
        }
    }

    private static func retainScopedAccess(_ url: URL, for location: Location) {
        if url.startAccessingSecurityScopedResource() {
            let previous = activeScopedURLs.withLock { map -> URL? in
                let old = map[location]
                map[location] = url
                return old
            }
            if let previous, previous != url {
                previous.stopAccessingSecurityScopedResource()
            }
        }
    }

    fileprivate static func runDefaults(_ arguments: [String]) -> Bool {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/defaults")
        proc.arguments = arguments
        proc.standardOutput = FileHandle.nullDevice
        proc.standardError = FileHandle.nullDevice
        do { try proc.run() } catch { return false }
        proc.waitUntilExit()
        return proc.terminationStatus == 0
    }

    fileprivate static func runDefaultsData(_ arguments: [String]) -> Data? {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/defaults")
        proc.arguments = arguments
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = FileHandle.nullDevice
        do { try proc.run() } catch { return nil }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        proc.waitUntilExit()
        return proc.terminationStatus == 0 ? data : nil
    }
}

/// Full clean-room port of Disbar's Protection Override Live Activity & Menu Bar Icon hiding engine
/// (`ProtectionOverrideManager` + `ControlCenterMenuBarHider` + `MenuBarHidingManager` +
/// `LiveActivityLogWatcher` + `LiveActivityClientWatcher`).
///
/// Strictly OFF by default (`config.isEnabled == false`): runs ZERO subprocesses, ZERO KVO observers,
/// ZERO timers, ZERO workspace observers, and performs ZERO writes to macOS preferences when disabled.
@MainActor
public final class ProtectionOverrideRuntime: ObservableObject {
    public nonisolated static let universalAccessDomainName = "com.apple.universalaccess"
    private nonisolated static let menuBarAgentBundleID = "com.apple.MenuBarAgent"
    private nonisolated static let visualSupportBundleID = "com.apple.accessibility.AXVisualSupportAgent"
    private nonisolated static let hiddenClientsKey = "APIUsageLiveActivityHiddenClients"
    private nonisolated static let hiddenClientsChangedNotification = "com.apple.accessibility.api-usage.live-activity-hidden-clients.changed"
    private nonisolated static let originalsBackupKey = "SideClick.Disbar.originalLiveActivityHidden"
    private nonisolated static let lastUsedBackupKey = "SideClick.Disbar.liveActivityLastUsed"
    private nonisolated static let unregisterProvenKey = "SideClick.Disbar.fallbackUnregisterProvenOS"

    private nonisolated static let confirmHiddenAfter: TimeInterval = 60
    private nonisolated static let launchWindow: TimeInterval = 120
    private nonisolated static let iconSettleDelay: TimeInterval = 3
    private nonisolated static let loginSettleDelay: TimeInterval = 1.5

    private typealias GetHiddenFn = @convention(c) (CFString) -> Bool
    private typealias SetHiddenFn = @convention(c) (CFString, Bool) -> Bool

    private nonisolated static func libAccessibilityHandle() -> UnsafeMutableRawPointer? {
        dlopen("/usr/lib/libAccessibility.dylib", RTLD_LAZY)
    }

    private nonisolated static let getHiddenSymbol: GetHiddenFn? = {
        guard let handle = libAccessibilityHandle(),
              let sym = dlsym(handle, "_AXAPIUsageLiveActivityHiddenForClient") else { return nil }
        return unsafeBitCast(sym, to: GetHiddenFn.self)
    }()

    private nonisolated static let setHiddenSymbol: SetHiddenFn? = {
        guard let handle = libAccessibilityHandle(),
              let sym = dlsym(handle, "_AXAPIUsageSetLiveActivityHiddenForClient") else { return nil }
        return unsafeBitCast(sym, to: SetHiddenFn.self)
    }()

    /// True only on macOS builds (27.3+) exposing the private Protection Override symbols.
    public nonisolated static var isPrivateAPIAvailable: Bool {
        getHiddenSymbol != nil && setHiddenSymbol != nil
    }

    // MARK: - Restart Budget (1:1 port of Disbar's ControlCenterMenuBarHider)

    private struct RestartBudget {
        var remaining = 3
        var episodeActive = false
        var launchEpisode = false
        var hiddenSince: Date?
    }

    private nonisolated static let budget = OSAllocatedUnfairLock(initialState: RestartBudget())

    nonisolated static var automaticRestartsRemaining: Int { budget.withLock { $0.remaining } }
    nonisolated static var episodeActive: Bool { budget.withLock { $0.episodeActive } }
    nonisolated static var isAbsenceClockRunning: Bool { budget.withLock { $0.hiddenSince != nil } }

    nonisolated static var flipsBeforeRestart: Int {
        budget.withLock { ($0.launchEpisode && $0.remaining > 0) ? 1 : 2 }
    }

    private nonisolated static func noteIconVisible(inLaunchWindow: Bool) {
        budget.withLock { b in
            b.hiddenSince = nil
            guard !b.episodeActive else { return }
            b.episodeActive = true
            b.launchEpisode = inLaunchWindow
            if !inLaunchWindow { b.remaining = min(b.remaining, 1) }
        }
    }

    private nonisolated static func noteIconAbsent() -> Bool {
        let now = Date()
        return budget.withLock { b -> Bool in
            if b.hiddenSince == nil { b.hiddenSince = now }
            guard b.episodeActive,
                  let since = b.hiddenSince,
                  now.timeIntervalSince(since) >= confirmHiddenAfter else { return false }
            b.episodeActive = false
            b.remaining = 1
            return true
        }
    }

    private nonisolated static func interruptAbsence() {
        budget.withLock { $0.hiddenSince = nil }
    }

    private nonisolated static func takeAutomaticRestart() -> Bool {
        budget.withLock { b -> Bool in
            guard b.remaining > 0 else { return false }
            b.remaining -= 1
            return true
        }
    }

    private nonisolated static func resetBudgetForFreshRun() {
        budget.withLock { $0 = RestartBudget() }
    }

    // MARK: - Fallback State Machine

    private enum BlindFlipTrigger: Int, Comparable {
        case retry
        case launch
        case agentRestart
        case wake
        case expected
        case logSignal

        static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }

        func settle(manual: Bool) -> TimeInterval {
            switch self {
            case .retry: return 0
            case .logSignal, .expected: return 1.5
            case .wake: return 2.5
            case .launch, .agentRestart: return manual ? 1.5 : 4
            }
        }
    }

    private enum FallbackOutcome: Equatable {
        case removed
        case failed
        case unknown
        case noIcon
        case cancelled
    }

    private enum IconState {
        case unavailable
        case hidden
        case visible(CGRect)

        var visible: Bool? {
            switch self {
            case .visible: return true
            case .hidden: return false
            case .unavailable: return nil
            }
        }
    }

    // MARK: - Published UI State

    @Published public private(set) var isSystemAPIAvailable: Bool
    @Published public private(set) var controlCenterAccess: Bool = false
    @Published public private(set) var preferencesAccess: Bool = false
    @Published public private(set) var detectedClients: [ProtectionIndicatorClient] = []
    @Published public private(set) var untrustedInControlIDs: [String] = []
    @Published public private(set) var isApplying: Bool = false
    @Published public private(set) var isHidingIcon: Bool = false
    @Published public private(set) var iconCurrentlyVisible: Bool = false
    @Published public private(set) var hasGivenUpOnIcon: Bool = false
    @Published public private(set) var statusError: String? = nil
    @Published public private(set) var statusErrorKind: ControlCenterAllowlistCodec.ApplyErrorKind? = nil

    public var accessLevel: ProtectionIndicatorAccessLevel {
        if controlCenterAccess && preferencesAccess { return .full }
        if controlCenterAccess || preferencesAccess { return .partial }
        return .none
    }

    // MARK: - Internal Coordinator State

    private let workQueue = DispatchQueue(label: "com.sideclick.disbar.runtime", qos: .utility)
    private let session = OSAllocatedUnfairLock(initialState: 0)
    private nonisolated var currentSession: Int { session.withLock { $0 } }
    private func bumpSession() { session.withLock { $0 += 1 } }

    private nonisolated static let liveActivityQueue = DispatchQueue(label: "com.sideclick.disbar.liveActivity", qos: .utility)
    private nonisolated static let applyQueued = OSAllocatedUnfairLock(initialState: false)
    private nonisolated static let tapCheckQueued = OSAllocatedUnfairLock(initialState: false)
    private nonisolated static let restoringFlag = OSAllocatedUnfairLock(initialState: false)

    private var logProcess: Process?
    private let wakeSignals = ProtectionWakeSignals()
    private var shouldRunLogStream: Bool = false
    private var kvoObserver: DisplayInUseStateObserver?
    private var lastSeenClientIDs: Set<String>?
    private var eventTapNotifyToken: Int32 = NOTIFY_TOKEN_INVALID
    nonisolated(unsafe) private var workspaceObservers: [NSObjectProtocol] = []
    private final class TimerBox: @unchecked Sendable {
        private let lock = NSLock()
        private var timer: Timer?

        func set(_ newTimer: Timer?) {
            lock.lock()
            let old = timer
            timer = newTimer
            lock.unlock()
            old?.invalidate()
        }

        func invalidate() {
            set(nil)
        }
    }

    private let verifyTimer = TimerBox()
    nonisolated(unsafe) private var pendingEventWork: [DispatchWorkItem] = []

    private var isMonitoring: Bool = false
    private var wasEnabled: Bool = false
    private var didStartOnce: Bool = false
    private var launchWindowEnds: Date = .distantPast
    private var iconExpectedUntil: Date = .distantPast

    private var isFlipping: Bool = false
    private var restartPending: Bool = false
    private var restoresInFlight: Int = 0
    private var pacing = MenuBarPacingState()
    private var consecutiveFlipFailures: Int = 0
    private var flipCooldownRounds: Int = 0
    private var flipCooldown: TimeInterval { min(120 * pow(2, Double(flipCooldownRounds)), 30 * 60) }
    private var lastFlipAttempt: Date = .distantPast
    private var lastPrefApply: Date = .distantPast
    private var lastBlindFlipFinished: Date = .distantPast
    private var lastConnectedAgent: pid_t?
    private var connectedAgent: pid_t?
    nonisolated(unsafe) private var replacementRetry: Task<Void, Never>?

    private var blindFlipPending: BlindFlipTrigger?
    nonisolated(unsafe) private var blindFlipWork: DispatchWorkItem?
    private var flipSettling: Bool = false
    private var flipSawLogSignal: Bool = false

    private var appliedHides: Bool?
    private var untrustedKnown: Bool = false
    private var evaluatingUntrusted: Bool = false
    private var evaluateAgain: Bool = false
    private var lastConfig: ProtectionIndicatorConfig = ProtectionIndicatorConfig()
    private var uptime: TimeInterval { ProcessInfo.processInfo.systemUptime }

    public init() {
        self.isSystemAPIAvailable = Self.isPrivateAPIAvailable
    }

    deinit {
        if let proc = logProcess, proc.isRunning {
            proc.terminate()
        }
        if eventTapNotifyToken != NOTIFY_TOKEN_INVALID {
            notify_cancel(eventTapNotifyToken)
        }
        for obs in workspaceObservers {
            NSWorkspace.shared.notificationCenter.removeObserver(obs)
        }
        replacementRetry?.cancel()
        pendingEventWork.forEach { $0.cancel() }
        blindFlipWork?.cancel()
        kvoObserver?.invalidate()
        verifyTimer.invalidate()
    }

    // MARK: - Public Lifecycle

    public func refreshStatus(config: ProtectionIndicatorConfig) {
        lastConfig = config
        isSystemAPIAvailable = Self.isPrivateAPIAvailable
        guard isSystemAPIAvailable else {
            controlCenterAccess = false
            preferencesAccess = false
            return
        }
        ProtectionFileAccess.restoreBookmarks()
        let cc = ProtectionFileAccess.controlCenterReadable()
        let prefs = ProtectionFileAccess.preferencesWritable(maxAge: preferencesAccess ? 30 : 3)
        controlCenterAccess = cc
        preferencesAccess = prefs
        if prefs {
            refreshClientsInBackground(config: config)
        }
    }

    public func sync(config: ProtectionIndicatorConfig, isPaused: Bool) {
        let previousConfig = lastConfig
        let modeChanged = previousConfig.indicator != config.indicator
            || previousConfig.audience != config.audience
            || previousConfig.trustedClientIDs != config.trustedClientIDs
            || previousConfig.trustNewAppsAutomatically != config.trustNewAppsAutomatically
        lastConfig = config

        // Master switch OFF or SideClick paused
        guard config.isEnabled && !isPaused else {
            if wasEnabled && !config.isEnabled {
                wasEnabled = false
                appliedHides = nil
                untrustedKnown = false
                disableAndRestore(restartMenuBar: false, stopAllWatchers: true)
            } else {
                if !config.isEnabled { wasEnabled = false }
                stopAllWatchers()
            }
            return
        }

        isSystemAPIAvailable = Self.isPrivateAPIAvailable
        guard isSystemAPIAvailable else {
            stopAllWatchers()
            return
        }

        // Fix Bug #1: restore bookmarks & probe access flags before giving up during startup sync().
        if !controlCenterAccess || !preferencesAccess {
            ProtectionFileAccess.restoreBookmarks()
            controlCenterAccess = ProtectionFileAccess.controlCenterReadable()
            preferencesAccess = ProtectionFileAccess.preferencesWritable(maxAge: preferencesAccess ? 30 : 3)
        }
        guard controlCenterAccess && preferencesAccess else {
            stopAllWatchers()
            return
        }

        let turnedOn = !wasEnabled
        wasEnabled = true
        Self.restoringFlag.withLock { $0 = false }

        if modeChanged || turnedOn {
            untrustedKnown = false
            untrustedInControlIDs = []
            if turnedOn {
                Self.resetBudgetForFreshRun()
                resetEpisodePacing()
            }
        }

        startWatchersIfNeeded()
        applyIconState()
        evaluateUntrusted(hold: false)
    }

    public func requestMissingAccess(config: ProtectionIndicatorConfig) {
        var needed: [ProtectionFileAccess.Location] = []
        if !controlCenterAccess { needed.append(.controlCenter) }
        if !preferencesAccess { needed.append(.universalAccess) }
        guard !needed.isEmpty else { return }
        _ = ProtectionFileAccess.requestAccess(locations: needed)
        refreshStatus(config: config)
        if config.isEnabled && controlCenterAccess && preferencesAccess && isSystemAPIAvailable {
            sync(config: config, isPaused: false)
        }
    }

    /// Manual "Try Again" trigger: restarts `MenuBarAgent` if hiding is active, otherwise re-applies state.
    public func retryIconChange(config: ProtectionIndicatorConfig) {
        lastConfig = config
        guard config.isEnabled, isSystemAPIAvailable else { return }
        if !controlCenterAccess || !preferencesAccess {
            ProtectionFileAccess.restoreBookmarks()
            controlCenterAccess = ProtectionFileAccess.controlCenterReadable()
            preferencesAccess = ProtectionFileAccess.preferencesWritable(maxAge: 3)
        }
        guard controlCenterAccess && preferencesAccess else { return }
        startWatchersIfNeeded()
        if effectiveHidesIcon && !holdingIcon {
            ensureHidden(forceRestart: true)
        } else {
            appliedHides = nil
            applyIconState()
            evaluateUntrusted(hold: false)
        }
    }

    public func setTrusted(_ isTrusted: Bool, for clientID: String, config: ProtectionIndicatorConfig) {
        var updated = config
        let normalized = ProtectionTrustEvaluator.normalizeIdentityKey(clientID)
        var set = Set(updated.trustedClientIDs)
        if isTrusted {
            set.insert(normalized)
        } else {
            set.remove(normalized)
        }
        updated.trustedClientIDs = Array(set).sorted()
        sync(config: updated, isPaused: false)
    }

    @discardableResult
    public func restoreMacOSDefaults() -> Bool {
        wasEnabled = false
        appliedHides = nil
        untrustedKnown = false
        untrustedInControlIDs = []
        bumpSession()
        stopAllWatchers()
        guard isSystemAPIAvailable else { return true }

        let hadCCChanges = ControlCenterAllowlistCodec.hasSavedOriginals()
        let ccRestored = ControlCenterAllowlistCodec.restore(domain: ProtectionFileAccess.controlCenterDomainPath)
        Self.restoringFlag.withLock { $0 = true }
        let signals = wakeSignals
        workQueue.async {
            if ccRestored && hadCCChanges && !Self.iconReturnsWithoutRestart(signals: signals) {
                Self.runProcess("/usr/bin/killall", arguments: ["MenuBarAgent"])
            }
        }
        Self.liveActivityQueue.async {
            _ = Self.restoreOriginalLiveActivities()
            Self.restoringFlag.withLock { $0 = false }
        }
        statusError = nil
        statusErrorKind = nil
        iconCurrentlyVisible = false
        isHidingIcon = false
        hasGivenUpOnIcon = false
        return ccRestored
    }

    public func stopAllWatchers() {
        bumpSession()
        isMonitoring = false
        shouldRunLogStream = false
        isHidingIcon = false
        iconExpectedUntil = .distantPast
        pendingEventWork.forEach { $0.cancel() }
        pendingEventWork.removeAll()
        verifyTimer.invalidate()
        replacementRetry?.cancel()
        replacementRetry = nil
        cancelBlindFlips()
        connectedAgent = nil
        lastConnectedAgent = nil
        wakeSignals.markStreamStopped()

        if let proc = logProcess {
            if proc.isRunning { proc.terminate() }
            (proc.standardOutput as? Pipe)?.fileHandleForReading.readabilityHandler = nil
            logProcess = nil
        }
        kvoObserver?.invalidate()
        kvoObserver = nil
        lastSeenClientIDs = nil

        if eventTapNotifyToken != NOTIFY_TOKEN_INVALID {
            notify_cancel(eventTapNotifyToken)
            eventTapNotifyToken = NOTIFY_TOKEN_INVALID
        }
        removeWorkspaceObservers()
    }

    // MARK: - Derived Hiding State (1:1 port of Disbar's MenuBarHidingManager)

    private var tellsAppsApart: Bool {
        lastConfig.showsIconForUntrustedApps && lastConfig.hidesMenuBarIcon
    }

    private var holdingIcon: Bool {
        tellsAppsApart && !untrustedKnown
    }

    private var effectiveHidesIcon: Bool {
        guard lastConfig.isEnabled, lastConfig.hidesMenuBarIcon else { return false }
        guard lastConfig.showsIconForUntrustedApps else { return true }
        return untrustedKnown && untrustedInControlIDs.isEmpty
    }

    private func updateHidingIndicators() {
        let hidingFallback: Bool = {
            guard effectiveHidesIcon, !AXIsProcessTrusted() else { return false }
            if isFlipping || restartPending || blindFlipPending != nil { return true }
            return Self.episodeActive && !Self.isAbsenceClockRunning && !hasGivenUpOnIcon
        }()
        hasGivenUpOnIcon = effectiveHidesIcon
            && Self.automaticRestartsRemaining == 0
            && consecutiveFlipFailures >= 2
            && !isApplying && !isFlipping && !restartPending
        isHidingIcon = isFlipping || restartPending || hidingFallback
            || (effectiveHidesIcon && iconCurrentlyVisible && !hasGivenUpOnIcon)
    }

    private func applyIconState() {
        guard lastConfig.isEnabled else { return }
        if holdingIcon {
            startWatchersIfNeeded()
            applyLiveActivitiesInBackground(config: lastConfig)
            updateHidingIndicators()
            return
        }
        let hides = effectiveHidesIcon
        if hides {
            if appliedHides != true { expectIcon() }
            appliedHides = true
            startWatchersIfNeeded()
            ensureHidden(forceRestart: false)
        } else {
            applyLiveActivitiesInBackground(config: lastConfig)
            if appliedHides != false {
                appliedHides = false
                let hadChanges = ControlCenterAllowlistCodec.hasSavedOriginals()
                if hadChanges {
                    disableAndRestore(restartMenuBar: false, stopAllWatchers: false) { [weak self] in
                        guard let self else { return }
                        if self.statusError != nil { self.appliedHides = nil }
                        if self.lastConfig.isEnabled { self.startWatchersIfNeeded() }
                    }
                }
            }
        }
        updateHidingIndicators()
    }

    private func disableAndRestore(
        restartMenuBar: Bool,
        stopAllWatchers shouldStopAll: Bool,
        then completion: @escaping @MainActor () -> Void = {}
    ) {
        restoresInFlight += 1
        let finish: @MainActor (Bool) -> Void = { [weak self] ok in
            guard let self else { return }
            self.restoresInFlight = max(0, self.restoresInFlight - 1)
            if !ok {
                self.statusErrorKind = .accessUnavailable
                self.statusError = ControlCenterAllowlistCodec.ApplyErrorKind.accessUnavailable.localizedMessage()
            }
            self.updateHidingIndicators()
            completion()
        }

        if shouldStopAll {
            stopAllWatchers()
        } else {
            bumpSession()
            iconExpectedUntil = .distantPast
            replacementRetry?.cancel()
            cancelBlindFlips()
        }

        iconCurrentlyVisible = false
        statusError = nil
        statusErrorKind = nil
        let domain = ProtectionFileAccess.controlCenterDomainPath
        let signals = wakeSignals

        workQueue.async {
            let changed = ControlCenterAllowlistCodec.hasSavedOriginals()
            let ok = ControlCenterAllowlistCodec.restore(domain: domain)
            if ok && changed && (restartMenuBar || !Self.iconReturnsWithoutRestart(signals: signals)) {
                Self.runProcess("/usr/bin/killall", arguments: ["MenuBarAgent"])
            }
            if shouldStopAll {
                Self.restoringFlag.withLock { $0 = true }
                Self.liveActivityQueue.async {
                    _ = Self.restoreOriginalLiveActivities()
                    Self.restoringFlag.withLock { $0 = false }
                }
            }
            Task { @MainActor in
                finish(ok)
            }
        }
    }

    // MARK: - Background Watchers (started ONLY when enabled & permitted)

    private func startWatchersIfNeeded() {
        if !didStartOnce {
            didStartOnce = true
            launchWindowEnds = Date().addingTimeInterval(Self.launchWindow)
        }
        guard !isMonitoring else { return }
        isMonitoring = true
        installWorkspaceObservers()

        lastConnectedAgent = NSRunningApplication.runningApplications(
            withBundleIdentifier: Self.menuBarAgentBundleID
        ).first?.processIdentifier

        shouldRunLogStream = true
        startLogStream()
        installKVOObserver()
        installEventTapObserver()

        if effectiveHidesIcon && !holdingIcon {
            scheduleBlindFlip(.launch)
        }

        let timer = Timer.scheduledTimer(withTimeInterval: 15.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isMonitoring else { return }
                self.noteClientActivity(hold: false)
                self.ensureHidden(forceRestart: false)
            }
        }
        timer.tolerance = 3.0
        verifyTimer.set(timer)
    }

    private func startLogStream() {
        guard shouldRunLogStream, logProcess == nil else { return }
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/log")
        proc.arguments = [
            "stream", "--style", "compact", "--level", "default", "--predicate",
            #"(process == "MenuBarAgent" AND ((category == "SystemItemMenuBarPreferences" AND eventMessage CONTAINS "trackedApplications") OR (category == "ProcessWorkspace" AND eventMessage CONTAINS "AXVisualSupportAgent" AND eventMessage CONTAINS "com.apple.appkit.status-items:" AND (eventMessage CONTAINS "Registered new scene" OR eventMessage CONTAINS "Unregistering scene")))) OR (process == "MenuBarAgent" AND category == "liveActivities" AND eventMessage CONTAINS "active") OR (process == "MenuBarAgent" AND category == "scenes" AND eventMessage CONTAINS "clientDidConnectWith" AND eventMessage CONTAINS "AXVisualSupportAgent") OR (process == "AXVisualSupportAgent" AND eventMessage CONTAINS "Showing the menu extra")"#
        ]
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = FileHandle.nullDevice
        let signals = wakeSignals
        let buffer = OSAllocatedUnfairLock(initialState: Data())

        pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty else {
                handle.readabilityHandler = nil
                return
            }
            let maxLineBufferBytes = 256 * 1024
            let lines = buffer.withLock { buf -> [String] in
                buf.append(data)
                var out: [String] = []
                while let nl = buf.firstIndex(of: 0x0A) {
                    out.append(String(decoding: buf[..<nl], as: UTF8.self))
                    buf.removeSubrange(...nl)
                }
                if buf.count > maxLineBufferBytes {
                    buf.removeAll(keepingCapacity: false)
                }
                return out
            }
            for line in lines {
                if line.hasPrefix("Filtering the log data") {
                    signals.markStreamReady()
                    continue
                }
                signals.observe(line)
                if let pid = ProtectionTrustEvaluator.connectedMenuBarAgentPID(in: line) {
                    Task { @MainActor [weak self] in
                        guard let self, self.isMonitoring else { return }
                        self.handleAgentConnection(pid)
                    }
                } else if let event = ProtectionTrustEvaluator.classifyLogLine(line) {
                    switch event {
                    case .statusItemUnregistered, .trackedPreferencesChanged:
                        break
                    default:
                        Task { @MainActor [weak self] in
                            guard let self, self.isMonitoring else { return }
                            self.handleLogEvent(event)
                        }
                    }
                }
            }
        }

        proc.terminationHandler = { [weak self] ended in
            signals.markStreamStopped()
            Task { @MainActor [weak self] in
                pipe.fileHandleForReading.readabilityHandler = nil
                guard let self, self.logProcess === ended else { return }
                self.logProcess = nil
                guard self.shouldRunLogStream, self.isMonitoring else { return }
                try? await Task.sleep(for: .seconds(2))
                if self.shouldRunLogStream && self.isMonitoring {
                    self.startLogStream()
                }
            }
        }

        do {
            try proc.run()
            logProcess = proc
        } catch {
            logProcess = nil
        }
    }

    private func installKVOObserver() {
        guard kvoObserver == nil,
              let defaults = UserDefaults(suiteName: Self.universalAccessDomainName) else { return }
        lastSeenClientIDs = DisplayInUseStateObserver.clientIDs(in: defaults.data(forKey: "DisplayInUseState"))
        kvoObserver = DisplayInUseStateObserver(defaults: defaults) { [weak self] stateData in
            Task { @MainActor [weak self] in
                guard let self, self.isMonitoring else { return }
                let ids = DisplayInUseStateObserver.clientIDs(in: stateData)
                if let ids, ids == self.lastSeenClientIDs { return }
                self.lastSeenClientIDs = ids
                self.noteClientActivity(hold: true)
                self.applyLiveActivitiesInBackground(config: self.lastConfig)
            }
        }
    }

    private func installEventTapObserver() {
        guard eventTapNotifyToken == NOTIFY_TOKEN_INVALID else { return }
        var token: Int32 = NOTIFY_TOKEN_INVALID
        let status = notify_register_dispatch(
            "com.apple.coregraphics.eventTapAdded",
            &token,
            .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isMonitoring else { return }
                self.noteClientActivity(hold: true)
                self.hideActiveTapOwnersInBackground(config: self.lastConfig) { [weak self] in
                    guard let self, self.isMonitoring, self.effectiveHidesIcon else { return }
                    self.expectIcon()
                    self.ensureHidden(forceRestart: false)
                }
                self.applyLiveActivitiesInBackground(config: self.lastConfig)
            }
        }
        if status == NOTIFY_STATUS_OK {
            eventTapNotifyToken = token
        }
    }

    private func installWorkspaceObservers() {
        removeWorkspaceObservers()
        let nc = NSWorkspace.shared.notificationCenter

        workspaceObservers.append(
            nc.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self, self.isMonitoring else { return }
                    self.expectIcon(schedulesFlip: false)
                    self.scheduleBlindFlip(.wake)
                    self.ensureHidden(forceRestart: false)
                    let startedSession = self.currentSession
                    try? await Task.sleep(for: .seconds(5))
                    guard self.currentSession == startedSession else { return }
                    self.ensureHidden(forceRestart: false)
                }
            }
        )

        workspaceObservers.append(
            nc.addObserver(forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main) { [weak self] note in
                let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                let bid = app?.bundleIdentifier ?? ""
                Task { @MainActor [weak self] in
                    guard let self, self.isMonitoring else { return }
                    self.applyLiveActivitiesInBackground(config: self.lastConfig)
                    if bid == Self.menuBarAgentBundleID || bid == Self.visualSupportBundleID {
                        self.scheduleBlindFlip(.agentRestart)
                        try? await Task.sleep(for: .seconds(1))
                        self.ensureHidden(forceRestart: false)
                    }
                }
            }
        )
    }

    private func removeWorkspaceObservers() {
        let nc = NSWorkspace.shared.notificationCenter
        for obs in workspaceObservers {
            nc.removeObserver(obs)
        }
        workspaceObservers.removeAll()
    }

    // MARK: - Event Handling & Untrusted Client Evaluation

    private func noteClientActivity(hold: Bool) {
        guard tellsAppsApart else { return }
        if hold && untrustedKnown {
            untrustedKnown = false
            applyIconState()
        }
        evaluateUntrusted(hold: hold)
    }

    private func evaluateUntrusted(hold: Bool) {
        guard tellsAppsApart else {
            untrustedKnown = true
            untrustedInControlIDs = []
            return
        }
        guard !evaluatingUntrusted else {
            evaluateAgain = true
            return
        }
        evaluatingUntrusted = true
        let trustedSet = Set(lastConfig.trustedClientIDs.map(ProtectionTrustEvaluator.normalizeIdentityKey))
        workQueue.async { [weak self] in
            let clients = Self.readDetectedClients()
            let tapOwners = Set(Self.activeModifyingTapBundleIDs())
            let untrusted = ProtectionTrustEvaluator.untrustedInControl(
                clients,
                trusted: trustedSet,
                tapOwners: tapOwners
            ).map(\.id)
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.evaluatingUntrusted = false
                self.detectedClients = clients
                self.untrustedInControlIDs = untrusted
                self.untrustedKnown = true
                if self.evaluateAgain {
                    self.evaluateAgain = false
                    self.evaluateUntrusted(hold: hold)
                } else {
                    self.applyIconState()
                }
            }
        }
    }

    private func handleLogEvent(_ event: ProtectionLogEvent) {
        guard isMonitoring else { return }
        switch event {
        case .liveActivityActive:
            handleActivity()
        case .menuExtraShown:
            if effectiveHidesIcon, !AXIsProcessTrusted() {
                Self.interruptAbsence()
                scheduleBlindFlip(.logSignal)
            }
            handleActivity()
        case .statusItemRegistered(let isSnapshot):
            guard effectiveHidesIcon, !AXIsProcessTrusted() else { return }
            if isSnapshot && (isFlipping || Date().timeIntervalSince(lastBlindFlipFinished) < 2) { return }
            Self.interruptAbsence()
            scheduleBlindFlip(.logSignal)
        case .statusItemUnregistered, .trackedPreferencesChanged:
            break
        }
    }

    private func handleAgentConnection(_ pid: pid_t) {
        connectedAgent = pid
        let restarted = lastConnectedAgent != nil && lastConnectedAgent != pid
        lastConnectedAgent = pid
        if restarted && !restartPending {
            scheduleBlindFlip(.agentRestart)
        }
    }

    private func handleActivity() {
        noteClientActivity(hold: true)
        hideActiveTapOwnersInBackground(config: lastConfig) { [weak self] in
            guard let self, self.isMonitoring, self.effectiveHidesIcon else { return }
            self.expectIcon()
            self.ensureHidden(forceRestart: false)
        }
        if Date() < iconExpectedUntil {
            ensureHidden(forceRestart: false)
        }
        pendingEventWork.forEach { $0.cancel() }
        let configSnapshot = lastConfig
        pendingEventWork = [
            (0.25, DispatchWorkItem { [weak self] in self?.ensureHidden(forceRestart: false) }),
            (1.25, DispatchWorkItem { [weak self] in
                guard let self else { return }
                self.applyLiveActivitiesInBackground(config: configSnapshot)
                self.noteClientActivity(hold: true)
            }),
            (2.75, DispatchWorkItem { [weak self] in self?.ensureHidden(forceRestart: false) })
        ].map { delay, work in
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
            return work
        }
    }

    private func expectIcon(schedulesFlip: Bool = true) {
        iconExpectedUntil = Date().addingTimeInterval(15)
        if schedulesFlip { scheduleBlindFlip(.expected) }
    }

    // MARK: - Core Control Center Hide / Flip / Restart Escalation

    private func ensureHidden(forceRestart: Bool) {
        guard isMonitoring || forceRestart else { return }
        applyLiveActivitiesInBackground(config: lastConfig)
        guard effectiveHidesIcon && !holdingIcon else {
            updateHidingIndicators()
            return
        }
        guard controlCenterAccess else {
            statusErrorKind = .accessUnavailable
            statusError = ControlCenterAllowlistCodec.ApplyErrorKind.accessUnavailable.localizedMessage()
            updateHidingIndicators()
            return
        }
        guard !isApplying, forceRestart || !isFlipping else { return }
        isApplying = true
        updateHidingIndicators()

        let domain = ProtectionFileAccess.controlCenterDomainPath
        let canRestart = !restartPending && (forceRestart ||
            (Self.automaticRestartsRemaining > 0 && uptime >= pacing.restartAfter))
        let trusted = AXIsProcessTrusted()
        let applyStart = Date()
        let inLaunchWindow = Date() < launchWindowEnds
        let mayEscalate = ProtectionTrustEvaluator.shouldEscalateToMenuBarRestart(
            forceRestart: forceRestart,
            automaticRestartsRemaining: Self.automaticRestartsRemaining,
            consecutiveFlipFailures: consecutiveFlipFailures,
            flipsBeforeRestart: Self.flipsBeforeRestart,
            isAXTrusted: trusted,
            episodeActive: Self.episodeActive,
            isAbsenceClockRunning: Self.isAbsenceClockRunning,
            canRestart: canRestart
        )
        let watchIcon = !forceRestart && trusted && Self.episodeActive
        let confirmsQuietly = !forceRestart && !trusted && Self.episodeActive && Self.isAbsenceClockRunning
        let startedSession = currentSession

        workQueue.async { [weak self] in
            var escalate = false
            var confirmedHidden = false
            var currentVisible: Bool?
            if trusted {
                if mayEscalate || watchIcon {
                    switch Self.iconState() {
                    case .visible:
                        currentVisible = true
                        Self.noteIconVisible(inLaunchWindow: inLaunchWindow)
                        escalate = mayEscalate
                    case .unavailable:
                        Self.interruptAbsence()
                    case .hidden:
                        currentVisible = false
                        confirmedHidden = Self.noteIconAbsent()
                    }
                }
            } else if mayEscalate {
                escalate = true
            } else if confirmsQuietly {
                confirmedHidden = Self.noteIconAbsent()
            }

            let result = ControlCenterAllowlistCodec.applyIfNeeded(domainPath: domain)
            let requested = forceRestart || escalate

            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isApplying = false
                guard self.currentSession == startedSession else {
                    self.updateHidingIndicators()
                    return
                }
                if let currentVisible {
                    self.iconCurrentlyVisible = currentVisible
                }
                if confirmedHidden {
                    self.resetEpisodePacing()
                    self.iconCurrentlyVisible = false
                }
                switch result {
                case .alreadyApplied, .applied:
                    self.statusError = nil
                    self.statusErrorKind = nil
                    if result.changed { self.lastPrefApply = applyStart }
                    if canRestart && requested {
                        self.requestRestart(manual: forceRestart)
                    } else if !forceRestart {
                        if !trusted && result.changed && self.blindFlipPending == nil {
                            self.blindFlipPending = .expected
                        }
                        self.removeIconIfVisible(manual: false)
                    }
                case .failed(let kind), .unsupported(let kind):
                    self.statusErrorKind = kind
                    self.statusError = kind.localizedMessage()
                    if kind == .accessUnavailable {
                        self.controlCenterAccess = false
                    }
                }
                self.updateHidingIndicators()
            }
        }
    }

    private func resetEpisodePacing() {
        pacing = MenuBarPacingState()
        consecutiveFlipFailures = 0
        flipCooldownRounds = 0
    }

    private func retryAfterReplacement(oldPID: pid_t) {
        replacementRetry?.cancel()
        replacementRetry = Task { @MainActor [weak self] in
            guard let self else { return }
            let deadline = self.uptime + 3
            while !Task.isCancelled && self.isMonitoring {
                let current = NSRunningApplication.runningApplications(
                    withBundleIdentifier: Self.menuBarAgentBundleID
                ).first?.processIdentifier
                if let pid = current, pid != oldPID,
                   self.connectedAgent == pid || self.uptime >= deadline,
                   !self.isApplying && !self.isFlipping {
                    guard self.pacing.replacementReady(at: self.uptime) else { return }
                    if !AXIsProcessTrusted() { self.blindFlipPending = .agentRestart }
                    self.removeIconIfVisible(manual: false)
                    return
                }
                if self.uptime >= deadline + 2 { return }
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
    }

    private func requestRestart(manual: Bool) {
        guard !restartPending, isMonitoring || manual,
              let oldPID = NSRunningApplication.runningApplications(
                  withBundleIdentifier: Self.menuBarAgentBundleID
              ).first?.processIdentifier,
              manual || Self.takeAutomaticRestart() else { return }
        replacementRetry?.cancel()
        connectedAgent = nil
        restartPending = true
        consecutiveFlipFailures = 0
        pacing.restarted(at: uptime)
        updateHidingIndicators()
        let startedSession = currentSession
        Task { @MainActor [weak self] in
            let command = Process()
            command.executableURL = URL(fileURLWithPath: "/usr/bin/killall")
            command.arguments = ["MenuBarAgent"]
            command.standardError = FileHandle.nullDevice
            let replaced = await MenuBarRestartMonitor.observe(command: command, oldPID: oldPID) {
                NSRunningApplication.runningApplications(
                    withBundleIdentifier: ProtectionOverrideRuntime.menuBarAgentBundleID
                ).first?.processIdentifier
            }
            guard let self else { return }
            self.restartPending = false
            guard self.currentSession == startedSession, self.isMonitoring || manual else {
                self.updateHidingIndicators()
                return
            }
            let trusted = AXIsProcessTrusted()
            if manual {
                if !trusted { self.blindFlipPending = .agentRestart }
                self.removeIconIfVisible(manual: true)
            } else if replaced && (Date() < self.launchWindowEnds || !trusted) {
                self.retryAfterReplacement(oldPID: oldPID)
            } else {
                if !trusted { self.blindFlipPending = .agentRestart }
                self.ensureHidden(forceRestart: false)
            }
            self.updateHidingIndicators()
        }
    }

    private func removeIconIfVisible(manual: Bool) {
        guard isMonitoring || manual, effectiveHidesIcon && !holdingIcon else {
            blindFlipPending = nil
            updateHidingIndicators()
            return
        }
        guard AXIsProcessTrusted() else {
            removeIconViaLogFallback(manual: manual)
            return
        }
        blindFlipPending = nil
        guard !isFlipping else { return }
        if manual {
            consecutiveFlipFailures = 0
        } else if consecutiveFlipFailures >= 2,
                  Self.automaticRestartsRemaining == 0,
                  Date().timeIntervalSince(lastFlipAttempt) > flipCooldown {
            consecutiveFlipFailures = 0
            flipCooldownRounds += 1
        }
        guard manual || pacing.canFlip(
            at: uptime,
            pending: restartPending,
            remaining: Self.automaticRestartsRemaining,
            failures: consecutiveFlipFailures,
            limit: Self.flipsBeforeRestart
        ) else { return }

        isFlipping = true
        updateHidingIndicators()
        let domain = ProtectionFileAccess.controlCenterDomainPath
        let inLaunchWindow = Date() < launchWindowEnds
        let firstLoginFlip = !manual && inLaunchWindow && lastFlipAttempt == .distantPast
        let waking = !manual && Date() < iconExpectedUntil
        let signals = (waking && consecutiveFlipFailures == 0) ? wakeSignals : nil
        let wake = iconExpectedUntil.addingTimeInterval(-15)
        let normalSettle = inLaunchWindow ? Self.loginSettleDelay : Self.iconSettleDelay
        let settle = manual ? 0 : (waking ? 0.3 : normalSettle)
        let startedSession = currentSession

        workQueue.async { [weak self] in
            var lastState = IconState.unavailable
            var stable: CGRect?
            var prev: CGRect?
            var count = 0
            var firstSeen: Date?
            let deadline = Date().addingTimeInterval(waking ? 4 : (manual ? 6 : 1) + settle)
            while Date() < deadline {
                guard self?.currentSession == startedSession else { break }
                lastState = Self.iconState()
                if case .unavailable = lastState { Self.interruptAbsence() }
                if case .visible(let frame) = lastState {
                    if signals?.registered(since: wake) == true {
                        stable = frame
                        break
                    }
                    if firstSeen == nil { firstSeen = Date() }
                    if let p = prev, abs(p.midX - frame.midX) < 1, abs(p.midY - frame.midY) < 1 {
                        count += 1
                        if count >= 2, let firstSeen, Date().timeIntervalSince(firstSeen) >= settle {
                            stable = frame
                            break
                        }
                    } else {
                        count = 0
                    }
                    prev = frame
                } else {
                    prev = nil
                    count = 0
                    firstSeen = nil
                    if !waking && !manual && !inLaunchWindow, case .hidden = lastState { break }
                }
                Thread.sleep(forTimeInterval: waking ? 0.1 : 0.15)
            }

            if self?.currentSession != startedSession {
                Task { @MainActor [weak self] in
                    self?.isFlipping = false
                    self?.updateHidingIndicators()
                }
                return
            }

            var confirmedHidden = false
            if stable != nil {
                Self.noteIconVisible(inLaunchWindow: inLaunchWindow)
            } else if case .hidden = lastState {
                confirmedHidden = Self.noteIconAbsent()
            } else {
                Self.interruptAbsence()
            }

            var removed = false
            let attempted = (stable != nil)
            if attempted {
                let waiter = signals?.arm()
                _ = ControlCenterAllowlistCodec.writeTrackedEntry(domainPath: domain, allowed: true)
                if let waiter {
                    _ = waiter.wait(timeout: .now() + 0.5)
                } else {
                    Thread.sleep(forTimeInterval: 1.5)
                }
                _ = ControlCenterAllowlistCodec.writeTrackedEntry(domainPath: domain, allowed: false)
                let verification: TimeInterval = firstLoginFlip ? 1.2 : 3.0
                let verifyDeadline = Date().addingTimeInterval(verification)
                while Date() < verifyDeadline {
                    guard self?.currentSession == startedSession else { break }
                    Thread.sleep(forTimeInterval: 0.3)
                    lastState = Self.iconState()
                    if case .hidden = lastState {
                        removed = true
                        break
                    }
                }
            }

            if removed { confirmedHidden = Self.noteIconAbsent() }
            let observedVisibility = lastState.visible
            let sawHidden = confirmedHidden

            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isFlipping = false
                guard self.currentSession == startedSession else {
                    self.updateHidingIndicators()
                    return
                }
                if sawHidden {
                    self.resetEpisodePacing()
                } else if attempted && !manual {
                    self.pacing.flipped(at: self.uptime)
                }
                if attempted {
                    self.lastFlipAttempt = Date()
                    self.consecutiveFlipFailures = removed ? 0 : (self.consecutiveFlipFailures + 1)
                    if removed { self.flipCooldownRounds = 0 }
                }
                if let observedVisibility {
                    self.iconCurrentlyVisible = observedVisibility
                }
                self.updateHidingIndicators()

                if attempted && !removed && !manual && inLaunchWindow && !self.restartPending &&
                    Self.automaticRestartsRemaining > 0 && self.uptime >= self.pacing.restartAfter {
                    Task { @MainActor [weak self] in
                        try? await Task.sleep(for: .seconds(1))
                        guard let self, self.currentSession == startedSession else { return }
                        self.ensureHidden(forceRestart: false)
                    }
                }
            }
        }
    }

    // MARK: - Log Fallback (when Accessibility isn't granted)

    private func cancelBlindFlips() {
        blindFlipWork?.cancel()
        blindFlipWork = nil
        blindFlipPending = nil
        flipSettling = false
    }

    private func scheduleBlindFlip(_ trigger: BlindFlipTrigger) {
        guard isMonitoring, effectiveHidesIcon && !holdingIcon, !AXIsProcessTrusted() else { return }
        if flipSettling {
            if trigger == .logSignal { flipSawLogSignal = true }
            return
        }
        blindFlipPending = max(blindFlipPending ?? trigger, trigger)
        blindFlipWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.removeIconIfVisible(manual: false) }
        blindFlipWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: work)
    }

    private nonisolated static var unregisterProven: Bool {
        UserDefaults.standard.string(forKey: unregisterProvenKey) == ProcessInfo.processInfo.operatingSystemVersionString
    }

    private nonisolated static func noteUnregisterProven() {
        UserDefaults.standard.set(ProcessInfo.processInfo.operatingSystemVersionString, forKey: unregisterProvenKey)
    }

    private nonisolated static func shouldTryFallbackFlip(
        manual: Bool,
        pending: BlindFlipTrigger?,
        episodeActive: Bool,
        absenceClockRunning: Bool
    ) -> Bool {
        manual || pending != nil || (episodeActive && !absenceClockRunning)
    }

    private nonisolated static func fallbackOutcome(
        removed: Bool,
        streamAttached: Bool,
        iconExpected: Bool,
        unregisterProven: Bool
    ) -> FallbackOutcome {
        if removed { return .removed }
        if !streamAttached { return .unknown }
        if !iconExpected { return .noIcon }
        return unregisterProven ? .failed : .unknown
    }

    private nonisolated static func isLifecycleTrigger(_ trigger: BlindFlipTrigger) -> Bool {
        trigger == .launch || trigger == .wake || trigger == .agentRestart
    }

    private nonisolated static func fallbackExpectsIcon(
        trigger: BlindFlipTrigger,
        manual: Bool,
        sawLogSignal: Bool,
        episodeActive: Bool,
        hasActiveClient: Bool,
        atLogin: Bool
    ) -> Bool {
        if manual || sawLogSignal || hasActiveClient { return true }
        if isLifecycleTrigger(trigger) { return trigger == .launch && atLogin }
        return episodeActive
    }

    private func removeIconViaLogFallback(manual: Bool) {
        guard !isFlipping, !restartPending,
              Self.shouldTryFallbackFlip(
                  manual: manual,
                  pending: blindFlipPending,
                  episodeActive: Self.episodeActive,
                  absenceClockRunning: Self.isAbsenceClockRunning
              ) else { return }
        if manual {
            consecutiveFlipFailures = 0
        } else if consecutiveFlipFailures >= 2,
                  Self.automaticRestartsRemaining == 0,
                  Date().timeIntervalSince(lastFlipAttempt) > flipCooldown {
            consecutiveFlipFailures = 0
            flipCooldownRounds += 1
        }
        guard manual || pacing.canFlip(
            at: uptime,
            pending: restartPending,
            remaining: Self.automaticRestartsRemaining,
            failures: consecutiveFlipFailures,
            limit: Self.flipsBeforeRestart
        ) else { return }

        let trigger = blindFlipPending ?? .retry
        blindFlipPending = nil
        blindFlipWork?.cancel()
        blindFlipWork = nil
        isFlipping = true
        flipSettling = true
        flipSawLogSignal = false
        updateHidingIndicators()

        let domain = ProtectionFileAccess.controlCenterDomainPath
        let inLaunchWindow = Date() < launchWindowEnds
        let episodeActive = Self.episodeActive
        let appliedAt = lastPrefApply
        let signals = wakeSignals
        let settle = trigger.settle(manual: manual)
        let startedSession = currentSession

        Task { @MainActor [weak self] in
            let began = ProcessInfo.processInfo.systemUptime
            while true {
                guard let self, self.currentSession == startedSession else {
                    self?.isFlipping = false
                    self?.flipSettling = false
                    self?.updateHidingIndicators()
                    return
                }
                let elapsed = ProcessInfo.processInfo.systemUptime - began
                if elapsed >= settle && (signals.isStreamReady || elapsed >= 1.5) { break }
                try? await Task.sleep(for: .milliseconds(100))
            }
            guard let self else { return }
            self.flipSettling = false
            let sawLogSignal = (trigger == .logSignal) || self.flipSawLogSignal

            self.workQueue.async { [weak self] in
                let cancelled: () -> Bool = { self?.currentSession != startedSession }
                let streamAttached = signals.isStreamReady
                let hasActiveClient = Self.hasRecentlyUsedHiddenClient()
                let expectedUpFront = Self.fallbackExpectsIcon(
                    trigger: trigger,
                    manual: manual,
                    sawLogSignal: sawLogSignal,
                    episodeActive: episodeActive,
                    hasActiveClient: hasActiveClient,
                    atLogin: ProcessInfo.processInfo.systemUptime < 300
                )
                var outcome = FallbackOutcome.noIcon

                if cancelled() {
                    outcome = .cancelled
                } else if !expectedUpFront {
                    outcome = .noIcon
                } else if trigger == .expected,
                          Date().timeIntervalSince(appliedAt) < 10,
                          signals.unregistered(since: appliedAt) {
                    outcome = .removed
                } else {
                    let flipStart = Date()
                    let preferenceChanged = signals.arm()
                    _ = ControlCenterAllowlistCodec.writeTrackedEntry(domainPath: domain, allowed: true)
                    if streamAttached {
                        _ = preferenceChanged.wait(timeout: .now() + 1.5)
                    } else {
                        Thread.sleep(forTimeInterval: 1.5)
                    }
                    if cancelled() {
                        outcome = .cancelled
                    } else {
                        let unregistered = signals.armUnregister()
                        let disallowedAt = Date()
                        _ = ControlCenterAllowlistCodec.writeTrackedEntry(domainPath: domain, allowed: false)
                        var removed = false
                        let deadline = Date().addingTimeInterval(3.0)
                        while Date() < deadline, !cancelled() {
                            removed = unregistered.wait(timeout: .now() + 0.25) == .success
                            if removed || signals.unregistered(since: disallowedAt) {
                                removed = true
                                break
                            }
                        }
                        let sawSnapshot = signals.snapshotRegistered(since: flipStart)
                        outcome = cancelled() ? .cancelled : Self.fallbackOutcome(
                            removed: removed,
                            streamAttached: streamAttached,
                            iconExpected: expectedUpFront || sawSnapshot,
                            unregisterProven: Self.unregisterProven
                        )
                    }
                }

                switch outcome {
                case .removed:
                    Self.noteUnregisterProven()
                    Self.noteIconVisible(inLaunchWindow: inLaunchWindow)
                    _ = Self.noteIconAbsent()
                case .failed:
                    Self.noteIconVisible(inLaunchWindow: inLaunchWindow)
                case .unknown:
                    Self.interruptAbsence()
                case .noIcon, .cancelled:
                    break
                }

                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.isFlipping = false
                    self.lastBlindFlipFinished = Date()
                    guard self.currentSession == startedSession else {
                        self.updateHidingIndicators()
                        return
                    }
                    switch outcome {
                    case .removed:
                        self.lastFlipAttempt = Date()
                        self.consecutiveFlipFailures = 0
                        self.flipCooldownRounds = 0
                        self.iconCurrentlyVisible = false
                    case .failed:
                        if !manual { self.pacing.flipped(at: self.uptime) }
                        self.lastFlipAttempt = Date()
                        self.consecutiveFlipFailures += 1
                        if !manual && inLaunchWindow && !self.restartPending &&
                            Self.automaticRestartsRemaining > 0 && self.uptime >= self.pacing.restartAfter {
                            Task { @MainActor [weak self] in
                                try? await Task.sleep(for: .seconds(1))
                                guard let self, self.currentSession == startedSession else { return }
                                self.ensureHidden(forceRestart: false)
                            }
                        }
                    case .unknown:
                        if !manual { self.pacing.flipped(at: self.uptime) }
                    case .noIcon, .cancelled:
                        break
                    }
                    self.updateHidingIndicators()
                    if self.blindFlipPending != nil {
                        self.removeIconIfVisible(manual: false)
                    }
                }
            }
        }
    }

    // MARK: - AX Extras Menu Bar Verification (1:1 port of Disbar's iconState())

    private nonisolated static func iconState() -> IconState {
        guard let app = NSRunningApplication.runningApplications(
            withBundleIdentifier: visualSupportBundleID
        ).first else {
            return .unavailable
        }

        let axPID = app.processIdentifier
        let appEl = AXUIElementCreateApplication(axPID)
        AXUIElementSetMessagingTimeout(appEl, 0.2)

        var extrasRef: CFTypeRef?
        let extrasStatus = AXUIElementCopyAttributeValue(appEl, "AXExtrasMenuBar" as CFString, &extrasRef)
        guard extrasStatus == .success,
              let extrasRef,
              CFGetTypeID(extrasRef) == AXUIElementGetTypeID() else {
            return .unavailable
        }
        let extrasEl = extrasRef as! AXUIElement

        var childrenRef: CFTypeRef?
        let childrenStatus = AXUIElementCopyAttributeValue(extrasEl, kAXChildrenAttribute as CFString, &childrenRef)
        guard childrenStatus == .success,
              let children = childrenRef as? [AXUIElement] else {
            return .unavailable
        }

        let systemWide = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(systemWide, 0.2)

        var uncertain = false
        for child in children {
            guard let rect = axElementFrame(child), rect.width > 4, rect.height > 4 else {
                uncertain = true
                continue
            }
            var hitEl: AXUIElement?
            let err = AXUIElementCopyElementAtPosition(
                systemWide,
                Float(rect.midX),
                Float(rect.midY),
                &hitEl
            )
            if err == .success, let hitEl {
                var hitPID: pid_t = 0
                guard AXUIElementGetPid(hitEl, &hitPID) == .success, hitPID > 0 else {
                    uncertain = true
                    continue
                }
                if hitPID == axPID {
                    return .visible(rect)
                }
            } else {
                uncertain = true
            }
        }
        return uncertain ? .unavailable : .hidden
    }

    private nonisolated static func axElementFrame(_ element: AXUIElement) -> CGRect? {
        var posRef: CFTypeRef?
        var sizeRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXPositionAttribute as CFString, &posRef) == .success,
              AXUIElementCopyAttributeValue(element, kAXSizeAttribute as CFString, &sizeRef) == .success,
              let posRef, let sizeRef,
              CFGetTypeID(posRef) == AXValueGetTypeID(),
              CFGetTypeID(sizeRef) == AXValueGetTypeID() else {
            return nil
        }
        var pos = CGPoint.zero
        var size = CGSize.zero
        AXValueGetValue(posRef as! AXValue, .cgPoint, &pos)
        AXValueGetValue(sizeRef as! AXValue, .cgSize, &size)
        return CGRect(origin: pos, size: size)
    }

    private nonisolated static func iconReturnsWithoutRestart(signals: ProtectionWakeSignals) -> Bool {
        let trusted = AXIsProcessTrusted()
        guard trusted || signals.isStreamReady else { return false }
        let start = Date()
        guard hasRecentlyUsedHiddenClient() else { return false }
        let deadline = Date().addingTimeInterval(3)
        while Date() < deadline {
            let back: Bool
            if trusted {
                if case .visible = iconState() { back = true } else { back = false }
            } else {
                back = signals.statusItemRegistered(since: start)
            }
            if back { return true }
            Thread.sleep(forTimeInterval: 0.25)
        }
        return false
    }

    // MARK: - Live Activity Client Management (1:1 port of Disbar's ProtectionOverrideManager)

    private func hideActiveTapOwnersInBackground(
        config: ProtectionIndicatorConfig,
        onHidden: @escaping @MainActor @Sendable () -> Void
    ) {
        guard Self.isPrivateAPIAvailable, config.derivedLiveActivityMode == .allApps else { return }
        let alreadyQueued = Self.tapCheckQueued.withLock { queued in
            defer { queued = true }
            return queued
        }
        guard !alreadyQueued else { return }
        Self.liveActivityQueue.async {
            Self.tapCheckQueued.withLock { $0 = false }
            guard !Self.restoringFlag.withLock({ $0 }) else { return }
            var owners = Self.activeModifyingTapBundleIDs()
            if let me = Bundle.main.bundleIdentifier, !owners.contains(me) {
                owners.append(me)
            }
            guard !owners.isEmpty,
                  let before = Self.persistedHiddenClients() else { return }
            let toHide = owners.filter { !before.contains($0) }
            guard !toHide.isEmpty, ProtectionFileAccess.preferencesWritable() else { return }
            _ = Self.setClients(toHide, hidden: true, savedBefore: before)
            DispatchQueue.main.async {
                onHidden()
            }
        }
    }

    private func applyLiveActivitiesInBackground(config: ProtectionIndicatorConfig) {
        guard Self.isPrivateAPIAvailable, config.isEnabled else { return }
        let alreadyQueued = Self.applyQueued.withLock { queued in
            defer { queued = true }
            return queued
        }
        guard !alreadyQueued else { return }
        let mode = config.derivedLiveActivityMode
        let trustedSet = Set(config.trustedClientIDs.map(ProtectionTrustEvaluator.normalizeIdentityKey))
        let trustNew = config.trustNewAppsAutomatically

        Self.liveActivityQueue.async { [weak self] in
            Self.applyQueued.withLock { $0 = false }
            guard !Self.restoringFlag.withLock({ $0 }) else { return }

            let saved = Self.readPersistedDomain()
            let before = Self.hiddenClients(in: saved)
            let clients = Self.readDetectedClients(saved: saved)
            let me = Bundle.main.bundleIdentifier
            var allIDs = clients.map(\.id)
            for tapOwner in Self.activeModifyingTapBundleIDs() where !allIDs.contains(tapOwner) {
                allIDs.append(tapOwner)
            }

            switch mode {
            case .allApps:
                if let me, !allIDs.contains(me) { allIDs.append(me) }
                if let originals = UserDefaults.standard.dictionary(forKey: Self.originalsBackupKey) as? [String: Bool] {
                    for id in originals.keys where !allIDs.contains(id) { allIDs.append(id) }
                }
                _ = Self.setClients(allIDs, hidden: true, savedBefore: before)

            case .selectedApps:
                var hideIDs = Array(trustedSet)
                if trustNew {
                    for id in allIDs where !hideIDs.contains(id) {
                        hideIDs.append(id)
                    }
                }
                if let me, !hideIDs.contains(me) { hideIDs.append(me) }
                let hideSet = Set(hideIDs)
                let showIDs = allIDs.filter { !hideSet.contains($0) && $0 != me }
                let afterHide = Self.setClients(hideIDs, hidden: true, savedBefore: before)
                if !showIDs.isEmpty {
                    _ = Self.setClients(showIDs, hidden: false, savedBefore: afterHide ?? before)
                }

            case .shown:
                _ = Self.restoreOriginalLiveActivities()
            }

            let updatedClients = Self.readDetectedClients()
            let tapOwners = Set(Self.activeModifyingTapBundleIDs())
            let untrusted = ProtectionTrustEvaluator.untrustedInControl(
                updatedClients,
                trusted: trustedSet,
                tapOwners: tapOwners
            ).map(\.id)
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.detectedClients = updatedClients
                self.untrustedInControlIDs = untrusted
            }
        }
    }

    private func refreshClientsInBackground(config: ProtectionIndicatorConfig) {
        let trusted = Set(config.trustedClientIDs.map(ProtectionTrustEvaluator.normalizeIdentityKey))
        workQueue.async { [weak self] in
            let clients = Self.readDetectedClients()
            let tapOwners = Set(Self.activeModifyingTapBundleIDs())
            let untrusted = ProtectionTrustEvaluator.untrustedInControl(
                clients,
                trusted: trusted,
                tapOwners: tapOwners
            ).map(\.id)
            Task { @MainActor [weak self] in
                self?.detectedClients = clients
                self?.untrustedInControlIDs = untrusted
            }
        }
    }

    /// Bundle IDs of third-party apps currently owning an enabled, modifying (`defaultTap`) event tap.
    private nonisolated static func activeModifyingTapBundleIDs() -> [String] {
        var taps = Array(repeating: CGEventTapInformation(), count: 128)
        var count: UInt32 = 0
        guard CGGetEventTapList(UInt32(taps.count), &taps, &count) == .success else { return [] }
        let entries = taps.prefix(Int(min(count, UInt32(taps.count)))).map {
            (enabled: $0.enabled, isDefault: $0.options == .defaultTap, pid: $0.tappingProcess)
        }
        return ProtectionTrustEvaluator.filterTapOwners(
            entries,
            excludingBundleID: Bundle.main.bundleIdentifier
        ) { pid in
            NSRunningApplication(processIdentifier: pid)?.bundleIdentifier
        }
    }

    private nonisolated static func hasRecentlyUsedHiddenClient(window: TimeInterval = 90) -> Bool {
        let cutoff = Date().addingTimeInterval(-window)
        return readDetectedClients().contains { client in
            client.isLiveActivityHidden && (client.lastUsed.map { $0 >= cutoff } ?? false)
        }
    }

    // MARK: - Private Disk Helpers

    private nonisolated static func readPersistedDomain() -> [String: Any]? {
        guard let data = ProtectionFileAccess.runDefaultsData(["export", universalAccessDomainName, "-"]) else {
            return nil
        }
        return (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [String: Any]
    }

    private nonisolated static func hiddenClients(in saved: [String: Any]?) -> [String]? {
        guard let saved else { return nil }
        if saved[hiddenClientsKey] == nil { return [] }
        return saved[hiddenClientsKey] as? [String]
    }

    private nonisolated static func persistedHiddenClients() -> [String]? {
        hiddenClients(in: readPersistedDomain())
    }

    private nonisolated static func readDetectedClients(saved provided: [String: Any]? = nil) -> [ProtectionIndicatorClient] {
        guard let saved = provided ?? readPersistedDomain() else { return [] }
        let hiddenIDs = (saved[hiddenClientsKey] as? [String]) ?? []
        var clientsByID: [String: (name: String, path: String?)] = [:]
        var seen: [String: Date] = [:]

        if let stateData = saved["DisplayInUseState"] as? Data,
           let plist = try? PropertyListSerialization.propertyList(from: stateData, options: [], format: nil) as? [String: Any],
           let entries = plist["clients"] as? [[String: Any]] {
            for entry in entries {
                guard let clientDict = entry["client"] as? [String: Any],
                      let rawKey = clientDict["identityKey"] as? String else { continue }
                let id = ProtectionTrustEvaluator.normalizeIdentityKey(rawKey)
                guard !id.isEmpty else { continue }
                let name = (clientDict["displayName"] as? String) ?? friendlyName(for: id)
                clientsByID[id] = (name, clientDict["bundlePath"] as? String)
                if let used = extractLastUseDate(from: entry) {
                    seen[id] = max(seen[id] ?? .distantPast, used)
                }
            }
        }

        for rawID in hiddenIDs {
            let id = ProtectionTrustEvaluator.normalizeIdentityKey(rawID)
            guard !id.isEmpty, clientsByID[id] == nil else { continue }
            clientsByID[id] = (friendlyName(for: id), nil)
        }

        let defaults = UserDefaults.standard
        var storedLastUsed = (defaults.dictionary(forKey: lastUsedBackupKey) as? [String: Date]) ?? [:]
        var changed = false
        let cutoff = Date().addingTimeInterval(-30 * 24 * 3600)
        for (id, date) in storedLastUsed where date < cutoff {
            storedLastUsed.removeValue(forKey: id)
            changed = true
        }
        for (id, date) in seen where date > (storedLastUsed[id] ?? .distantPast).addingTimeInterval(30) {
            storedLastUsed[id] = date
            changed = true
        }
        if storedLastUsed.count > ProtectionIndicatorConfig.maxTrustedClients {
            let keep = storedLastUsed.sorted { $0.value > $1.value }.prefix(ProtectionIndicatorConfig.maxTrustedClients)
            storedLastUsed = Dictionary(uniqueKeysWithValues: keep.map { ($0.key, $0.value) })
            changed = true
        }
        if changed {
            defaults.set(storedLastUsed, forKey: lastUsedBackupKey)
        }

        let hiddenSet = Set(hiddenIDs.map(ProtectionTrustEvaluator.normalizeIdentityKey))
        return clientsByID.map { id, info in
            ProtectionIndicatorClient(
                id: id,
                displayName: info.name,
                isLiveActivityHidden: hiddenSet.contains(id),
                bundlePath: info.path,
                lastUsed: storedLastUsed[id]
            )
        }
        .sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
    }

    private nonisolated static func friendlyName(for clientID: String) -> String {
        if clientID.hasPrefix("/") {
            return URL(fileURLWithPath: clientID).lastPathComponent
        }
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: clientID) {
            return url.deletingPathExtension().lastPathComponent
        }
        return clientID
    }

    private nonisolated static func extractLastUseDate(from entry: [String: Any]) -> Date? {
        var times: [Double] = []
        for key in ["addedTime", "lastTimedActivityTime"] {
            if let t = entry[key] as? Double { times.append(t) }
        }
        for tap in (entry["taps"] as? [[String: Any]]) ?? [] {
            if let t = tap["lastAssertedTime"] as? Double { times.append(t) }
        }
        guard let latest = times.max() else { return nil }
        return Date().addingTimeInterval(min(0, latest - ProcessInfo.processInfo.systemUptime))
    }

    /// Calls `_AXAPIUsageSetLiveActivityHiddenForClient` first, verifies persistence by reading back
    /// from disk, and falls back to `/usr/bin/defaults write` + `notify_post` only for unsaved IDs.
    @discardableResult
    private nonisolated static func setClients(
        _ rawIDs: [String],
        hidden: Bool,
        savedBefore: [String]? = nil
    ) -> [String]? {
        let ids = rawIDs.map(ProtectionTrustEvaluator.normalizeIdentityKey).filter { !$0.isEmpty }
        guard !ids.isEmpty else { return savedBefore }
        guard let before = savedBefore ?? persistedHiddenClients() else { return nil }
        let pending = ids.filter { before.contains($0) != hidden }
        guard !pending.isEmpty else { return before }

        let defaults = UserDefaults.standard
        var originals = (defaults.dictionary(forKey: originalsBackupKey) as? [String: Bool]) ?? [:]
        let candidates = pending.filter { originals[$0] == nil }

        let after = setHidden(hidden, forClients: pending, savedBefore: before)

        // Record originals ONLY for changes that actually reached disk.
        if !candidates.isEmpty, let after {
            let changed = candidates.filter { after.contains($0) == hidden }
            if !changed.isEmpty {
                for id in changed { originals[id] = !hidden }
                defaults.set(originals, forKey: originalsBackupKey)
            }
        }
        return after
    }

    @discardableResult
    private nonisolated static func setHidden(
        _ hidden: Bool,
        forClients ids: [String],
        savedBefore: [String]
    ) -> [String]? {
        let pending = ids.filter { savedBefore.contains($0) != hidden }
        guard !pending.isEmpty else { return savedBefore }

        if let setter = setHiddenSymbol {
            for id in pending {
                _ = setter(id as CFString, hidden)
            }
        }

        guard let afterSetter = persistedHiddenClients() else {
            return nil
        }
        let unsaved = pending.filter { afterSetter.contains($0) != hidden }
        if unsaved.isEmpty {
            return afterSetter
        }

        let updated = ProtectionTrustEvaluator.updatedHiddenClients(afterSetter, ids: unsaved, hidden: hidden)
        let args = ["write", universalAccessDomainName, hiddenClientsKey, "-array"] + updated
        if ProtectionFileAccess.runDefaults(args) {
            notify_post(hiddenClientsChangedNotification)
        }
        return persistedHiddenClients()
    }

    @discardableResult
    private nonisolated static func restoreOriginalLiveActivities() -> Bool {
        let defaults = UserDefaults.standard
        guard let originals = defaults.dictionary(forKey: originalsBackupKey) as? [String: Bool] else {
            return true
        }
        for hidden in [true, false] {
            let ids = originals.filter { $0.value == hidden }.map(\.key)
            guard !ids.isEmpty else { continue }
            guard let saved = persistedHiddenClients() else { return false }
            _ = setHidden(hidden, forClients: ids, savedBefore: saved)
        }
        guard let saved = persistedHiddenClients(),
              originals.allSatisfy({ saved.contains($0.key) == $0.value }) else {
            return false
        }
        defaults.removeObject(forKey: originalsBackupKey)
        return true
    }

    private nonisolated static func runProcess(_ path: String, arguments: [String]) {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: path)
        proc.arguments = arguments
        proc.standardOutput = FileHandle.nullDevice
        proc.standardError = FileHandle.nullDevice
        do {
            try proc.run()
            proc.waitUntilExit()
        } catch {
            return
        }
    }
}
