import AppKit
import Combine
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

        guard panel.runModal() == .OK,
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

/// Dynamic runtime probe and coordinator for Disbar's Protection Override Live Activity & Menu Bar Icon hiding.
/// When `config.isEnabled == false` (default), runs ZERO background processes, ZERO KVO observers,
/// and performs ZERO writes to macOS preferences.
@MainActor
public final class ProtectionOverrideRuntime: ObservableObject {
    public nonisolated static let universalAccessDomainName = "com.apple.universalaccess"
    private nonisolated static let hiddenClientsKey = "APIUsageLiveActivityHiddenClients"
    private nonisolated static let hiddenClientsChangedNotification = "com.apple.accessibility.api-usage.live-activity-hidden-clients.changed"
    private nonisolated static let originalsBackupKey = "SideClick.Disbar.originalLiveActivityHidden"
    private nonisolated static let lastUsedBackupKey = "SideClick.Disbar.liveActivityLastUsed"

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

    @Published public private(set) var isSystemAPIAvailable: Bool
    @Published public private(set) var controlCenterAccess: Bool = false
    @Published public private(set) var preferencesAccess: Bool = false
    @Published public private(set) var detectedClients: [ProtectionIndicatorClient] = []
    @Published public private(set) var untrustedInControlIDs: [String] = []
    @Published public private(set) var isApplying: Bool = false
    @Published public private(set) var statusError: String? = nil
    @Published public private(set) var statusErrorKind: ControlCenterAllowlistCodec.ApplyErrorKind? = nil

    public var accessLevel: ProtectionIndicatorAccessLevel {
        if controlCenterAccess && preferencesAccess { return .full }
        if controlCenterAccess || preferencesAccess { return .partial }
        return .none
    }

    private let workQueue = DispatchQueue(label: "com.sideclick.disbar.runtime", qos: .utility)
    private var logProcess: Process?
    private var eventTapNotifyToken: Int32 = NOTIFY_TOKEN_INVALID
    private var isMonitoring: Bool = false
    private var pacing = MenuBarPacingState()
    private var lastConfig: ProtectionIndicatorConfig = ProtectionIndicatorConfig()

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
        lastConfig = config
        let shouldRun = config.isEnabled
            && !isPaused
            && isSystemAPIAvailable
            && controlCenterAccess
            && preferencesAccess

        guard shouldRun else {
            stopAllWatchers()
            return
        }

        startWatchersIfNeeded()
        applyConfig(config)
    }

    public func requestMissingAccess(config: ProtectionIndicatorConfig) {
        var needed: [ProtectionFileAccess.Location] = []
        if !controlCenterAccess { needed.append(.controlCenter) }
        if !preferencesAccess { needed.append(.universalAccess) }
        guard !needed.isEmpty else { return }
        _ = ProtectionFileAccess.requestAccess(locations: needed)
        refreshStatus(config: config)
        if config.isEnabled && controlCenterAccess && preferencesAccess && isSystemAPIAvailable {
            startWatchersIfNeeded()
            applyConfig(config)
        }
    }

    public func applyConfig(_ config: ProtectionIndicatorConfig) {
        lastConfig = config
        guard config.isEnabled, isSystemAPIAvailable else {
            stopAllWatchers()
            return
        }
        guard controlCenterAccess && preferencesAccess else {
            return
        }
        isApplying = true
        statusError = nil
        statusErrorKind = nil

        let mode = config.derivedLiveActivityMode
        let hidesIcon = config.hidesMenuBarIcon
        let trustedSet = Set(config.trustedClientIDs)

        workQueue.async { [weak self] in
            var errorKind: ControlCenterAllowlistCodec.ApplyErrorKind?

            // 1. Update Live Activity hidden clients list
            if Self.isPrivateAPIAvailable {
                let clients = Self.readDetectedClients()
                let me = Bundle.main.bundleIdentifier
                switch mode {
                case .allApps:
                    var ids = clients.map(\.id)
                    if let me, !ids.contains(me) { ids.append(me) }
                    Self.setHidden(true, forClients: ids)
                case .selectedApps:
                    let hiddenIDs = Array(trustedSet)
                    Self.setHidden(true, forClients: hiddenIDs)
                    let showIDs = clients.map(\.id).filter { !trustedSet.contains($0) && $0 != me }
                    if !showIDs.isEmpty {
                        Self.setHidden(false, forClients: showIDs)
                    }
                case .shown:
                    Self.restoreOriginalLiveActivities()
                }
            }

            // 2. Update Control Center allowlist for fallback menu bar icon + live flip
            if hidesIcon {
                let result = ControlCenterAllowlistCodec.applyIfNeeded(
                    domainPath: ProtectionFileAccess.controlCenterDomainPath
                )
                switch result {
                case .alreadyApplied, .applied:
                    _ = ControlCenterAllowlistCodec.writeTrackedEntry(
                        domainPath: ProtectionFileAccess.controlCenterDomainPath,
                        allowed: true
                    )
                    Thread.sleep(forTimeInterval: 1.0)
                    _ = ControlCenterAllowlistCodec.writeTrackedEntry(
                        domainPath: ProtectionFileAccess.controlCenterDomainPath,
                        allowed: false
                    )
                case .failed(let kind), .unsupported(let kind):
                    errorKind = kind
                }
            } else if ControlCenterAllowlistCodec.hasSavedOriginals() {
                _ = ControlCenterAllowlistCodec.restore(domain: ProtectionFileAccess.controlCenterDomainPath)
            }

            let updatedClients = Self.readDetectedClients()
            let untrusted = ProtectionTrustEvaluator.untrustedInControl(
                updatedClients,
                trusted: trustedSet
            ).map(\.id)

            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isApplying = false
                self.statusErrorKind = errorKind
                self.statusError = errorKind?.localizedMessage()
                if errorKind == .accessUnavailable {
                    self.controlCenterAccess = false
                }
                self.detectedClients = updatedClients
                self.untrustedInControlIDs = untrusted
            }
        }
    }

    public func setTrusted(_ isTrusted: Bool, for clientID: String, config: ProtectionIndicatorConfig) {
        var updated = config
        var set = Set(updated.trustedClientIDs)
        if isTrusted {
            set.insert(clientID)
        } else {
            set.remove(clientID)
        }
        updated.trustedClientIDs = Array(set).sorted()
        applyConfig(updated)
    }

    public func restoreMacOSDefaults() -> Bool {
        stopAllWatchers()
        guard isSystemAPIAvailable else { return true }
        let ccRestored = ControlCenterAllowlistCodec.restore(domain: ProtectionFileAccess.controlCenterDomainPath)
        workQueue.async {
            Self.restoreOriginalLiveActivities()
        }
        statusError = nil
        statusErrorKind = nil
        return ccRestored
    }

    public func stopAllWatchers() {
        isMonitoring = false
        if let proc = logProcess {
            if proc.isRunning { proc.terminate() }
            (proc.standardOutput as? Pipe)?.fileHandleForReading.readabilityHandler = nil
            logProcess = nil
        }
        if eventTapNotifyToken != NOTIFY_TOKEN_INVALID {
            notify_cancel(eventTapNotifyToken)
            eventTapNotifyToken = NOTIFY_TOKEN_INVALID
        }
    }

    // MARK: - Background Watchers (started ONLY when enabled & permitted)

    private func startWatchersIfNeeded() {
        guard !isMonitoring else { return }
        isMonitoring = true
        startLogStream()
        installEventTapObserver()
    }

    private func startLogStream() {
        guard logProcess == nil else { return }
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/log")
        proc.arguments = [
            "stream", "--style", "compact", "--level", "default", "--predicate",
            #"(process == "MenuBarAgent" AND ((category == "SystemItemMenuBarPreferences" AND eventMessage CONTAINS "trackedApplications") OR (category == "ProcessWorkspace" AND eventMessage CONTAINS "AXVisualSupportAgent" AND eventMessage CONTAINS "com.apple.appkit.status-items:" AND (eventMessage CONTAINS "Registered new scene" OR eventMessage CONTAINS "Unregistering scene")))) OR (process == "MenuBarAgent" AND category == "liveActivities" AND eventMessage CONTAINS "active") OR (process == "AXVisualSupportAgent" AND eventMessage CONTAINS "Showing the menu extra")"#
        ]
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = FileHandle.nullDevice
        let buffer = OSAllocatedUnfairLock(initialState: Data())
        pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty else {
                handle.readabilityHandler = nil
                return
            }
            let lines = buffer.withLock { buf -> [String] in
                buf.append(data)
                var out: [String] = []
                while let nl = buf.firstIndex(of: 0x0A) {
                    out.append(String(decoding: buf[..<nl], as: UTF8.self))
                    buf.removeSubrange(...nl)
                }
                return out
            }
            for line in lines {
                guard let event = ProtectionTrustEvaluator.classifyLogLine(line) else { continue }
                switch event {
                case .liveActivityActive, .menuExtraShown, .statusItemRegistered:
                    Task { @MainActor [weak self] in
                        guard let self, self.isMonitoring else { return }
                        self.handleWatcherSignal()
                    }
                case .statusItemUnregistered, .trackedPreferencesChanged:
                    break
                }
            }
        }
        proc.terminationHandler = { [weak self] ended in
            Task { @MainActor [weak self] in
                pipe.fileHandleForReading.readabilityHandler = nil
                guard let self, self.logProcess === ended else { return }
                self.logProcess = nil
            }
        }
        do {
            try proc.run()
            logProcess = proc
        } catch {
            logProcess = nil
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
                self.handleWatcherSignal()
            }
        }
        if status == NOTIFY_STATUS_OK {
            eventTapNotifyToken = token
        }
    }

    private func handleWatcherSignal() {
        let now = ProcessInfo.processInfo.systemUptime
        guard pacing.canFlip(at: now, pending: false, remaining: 0, failures: 0, limit: 3) else {
            return
        }
        pacing.flipped(at: now)
        applyConfig(lastConfig)
    }

    private func refreshClientsInBackground(config: ProtectionIndicatorConfig) {
        let trusted = Set(config.trustedClientIDs)
        workQueue.async { [weak self] in
            let clients = Self.readDetectedClients()
            let untrusted = ProtectionTrustEvaluator.untrustedInControl(clients, trusted: trusted).map(\.id)
            Task { @MainActor [weak self] in
                self?.detectedClients = clients
                self?.untrustedInControlIDs = untrusted
            }
        }
    }

    // MARK: - Private Disk Helpers

    private nonisolated static func readPersistedDomain() -> [String: Any]? {
        guard let data = ProtectionFileAccess.runDefaultsData(["export", universalAccessDomainName, "-"]) else {
            return nil
        }
        return (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [String: Any]
    }

    private nonisolated static func readDetectedClients() -> [ProtectionIndicatorClient] {
        guard let saved = readPersistedDomain() else { return [] }
        let hiddenIDs = (saved[hiddenClientsKey] as? [String]) ?? []
        var clientsByID: [String: (name: String, path: String?)] = [:]
        var seen: [String: Date] = [:]

        if let stateData = saved["DisplayInUseState"] as? Data,
           let plist = try? PropertyListSerialization.propertyList(from: stateData, options: [], format: nil) as? [String: Any],
           let entries = plist["clients"] as? [[String: Any]] {
            for entry in entries {
                guard let clientDict = entry["client"] as? [String: Any],
                      let identityKey = clientDict["identityKey"] as? String else { continue }
                let id = identityKey.trimmingCharacters(in: .whitespacesAndNewlines)
                let name = (clientDict["displayName"] as? String) ?? id
                clientsByID[id] = (name, clientDict["bundlePath"] as? String)
                if let used = extractLastUseDate(from: entry) {
                    seen[id] = max(seen[id] ?? .distantPast, used)
                }
            }
        }

        for id in hiddenIDs where clientsByID[id] == nil {
            clientsByID[id] = (id, nil)
        }

        let defaults = UserDefaults.standard
        var storedLastUsed = (defaults.dictionary(forKey: lastUsedBackupKey) as? [String: Date]) ?? [:]
        for (id, date) in seen {
            if let existing = storedLastUsed[id], existing >= date { continue }
            storedLastUsed[id] = date
        }
        defaults.set(storedLastUsed, forKey: lastUsedBackupKey)

        return clientsByID.map { id, info in
            ProtectionIndicatorClient(
                id: id,
                displayName: info.name,
                isLiveActivityHidden: hiddenIDs.contains(id),
                bundlePath: info.path,
                lastUsed: storedLastUsed[id]
            )
        }
        .sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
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

    private nonisolated static func setHidden(_ hidden: Bool, forClients ids: [String]) {
        guard !ids.isEmpty,
              let saved = readPersistedDomain(),
              let before = (saved[hiddenClientsKey] as? [String]) ?? (saved[hiddenClientsKey] == nil ? [] : nil) else {
            return
        }
        let defaults = UserDefaults.standard
        var originals = (defaults.dictionary(forKey: originalsBackupKey) as? [String: Bool]) ?? [:]
        for id in ids where originals[id] == nil && before.contains(id) != hidden {
            originals[id] = before.contains(id)
        }
        if let setter = setHiddenSymbol {
            for id in ids where before.contains(id) != hidden {
                _ = setter(id as CFString, hidden)
            }
        }
        let updated = ProtectionTrustEvaluator.updatedHiddenClients(before, ids: ids, hidden: hidden)
        let args = ["write", universalAccessDomainName, hiddenClientsKey, "-array"] + updated
        if ProtectionFileAccess.runDefaults(args) {
            defaults.set(originals, forKey: originalsBackupKey)
            notify_post(hiddenClientsChangedNotification)
        }
    }

    private nonisolated static func restoreOriginalLiveActivities() {
        let defaults = UserDefaults.standard
        guard let originals = defaults.dictionary(forKey: originalsBackupKey) as? [String: Bool] else { return }
        let toHide = originals.filter { $0.value }.map(\.key)
        let toShow = originals.filter { !$0.value }.map(\.key)
        if !toHide.isEmpty { setHidden(true, forClients: toHide) }
        if !toShow.isEmpty { setHidden(false, forClients: toShow) }
        defaults.removeObject(forKey: originalsBackupKey)
    }
}
