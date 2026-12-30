import AppKit
import Combine
import Darwin
import Foundation
import IOKit.pwr_mgt
import os

// MARK: - Keep Awake (IOPMAssertion — Zero Root Daemon)

@MainActor
public final class MacConsoleKeepAwakeService: ObservableObject {
    public typealias CreateAssertionFn = @Sendable (String) -> IOPMAssertionID?
    public typealias ReleaseAssertionFn = @Sendable (IOPMAssertionID) -> Void

    @Published public private(set) var isActive: Bool = false
    @Published public private(set) var duration: MacConsoleKeepAwakeDuration = .indefinite
    @Published public private(set) var endsAt: Date? = nil
    @Published public private(set) var notice: String? = nil

    private var assertionID: IOPMAssertionID?
    private var endTask: Task<Void, Never>?
    private nonisolated(unsafe) var powerObserver: NSObjectProtocol?
    private let createAssertion: CreateAssertionFn
    private let releaseAssertion: ReleaseAssertionFn
    private let isLowPowerMode: @Sendable () -> Bool

    public init(
        createAssertion: @escaping CreateAssertionFn = MacConsoleKeepAwakeService.defaultCreateAssertion,
        releaseAssertion: @escaping ReleaseAssertionFn = MacConsoleKeepAwakeService.defaultReleaseAssertion,
        isLowPowerMode: @escaping @Sendable () -> Bool = { ProcessInfo.processInfo.isLowPowerModeEnabled }
    ) {
        self.createAssertion = createAssertion
        self.releaseAssertion = releaseAssertion
        self.isLowPowerMode = isLowPowerMode

        powerObserver = NotificationCenter.default.addObserver(
            forName: .NSProcessInfoPowerStateDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isLowPowerMode(), self.isActive else { return }
                self.stop()
                self.notice = MacConsoleStrings.text(.keepAwakeLowPowerNotice)
            }
        }
    }

    deinit {
        if let observer = powerObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        endTask?.cancel()
        if let id = assertionID {
            releaseAssertion(id)
        }
    }

    public func toggle(duration: MacConsoleKeepAwakeDuration? = nil) {
        if isActive {
            stop()
        } else {
            start(duration: duration ?? self.duration)
        }
    }

    public func setDuration(_ newDuration: MacConsoleKeepAwakeDuration) {
        duration = newDuration
        if isActive {
            scheduleEnd(for: newDuration)
        }
    }

    public func start(duration: MacConsoleKeepAwakeDuration) {
        if isLowPowerMode() {
            notice = MacConsoleStrings.text(.keepAwakeLowPowerNotice)
            return
        }
        notice = nil
        self.duration = duration
        if assertionID == nil {
            guard let id = createAssertion("SideClick Keep Awake") else {
                notice = MacConsoleStrings.text(.toggleFailedNotice)
                return
            }
            assertionID = id
        }
        isActive = true
        scheduleEnd(for: duration)
    }

    public func stop() {
        endTask?.cancel()
        endTask = nil
        endsAt = nil
        if let id = assertionID {
            releaseAssertion(id)
            assertionID = nil
        }
        isActive = false
    }

    private func scheduleEnd(for duration: MacConsoleKeepAwakeDuration) {
        endTask?.cancel()
        endTask = nil
        guard let seconds = duration.seconds else {
            endsAt = nil
            return
        }
        endsAt = Date().addingTimeInterval(seconds)
        let nanos = UInt64(max(1, seconds) * 1_000_000_000)
        endTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: nanos)
            guard !Task.isCancelled else { return }
            self?.stop()
        }
    }

    public nonisolated static func defaultCreateAssertion(reason: String) -> IOPMAssertionID? {
        var id: IOPMAssertionID = 0
        let status = IOPMAssertionCreateWithName(
            kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            reason as CFString,
            &id
        )
        return status == kIOReturnSuccess ? id : nil
    }

    public nonisolated static func defaultReleaseAssertion(_ id: IOPMAssertionID) {
        IOPMAssertionRelease(id)
    }
}

// MARK: - Display Toggles (Dock, Menu Bar, Desktop Items — Zero Shell)

public enum MacConsoleDisplayTogglesService: Sendable {
    private static let desktopOriginalsKey = "SideClick.MacConsole.desktopOriginals"
    private static let missingSentinel = "\u{0}missing"

    // Dock (ApplicationServices CoreDock*)
    private typealias CoreDockSetter = @convention(c) (DarwinBoolean) -> Void
    private typealias CoreDockGetter = @convention(c) () -> DarwinBoolean

    private static let dockSetter: CoreDockSetter? = {
        guard let handle = dlopen("/System/Library/Frameworks/ApplicationServices.framework/ApplicationServices", RTLD_LAZY),
              let sym = dlsym(handle, "CoreDockSetAutoHideEnabled") else { return nil }
        return unsafeBitCast(sym, to: CoreDockSetter.self)
    }()
    private static let dockGetter: CoreDockGetter? = {
        guard let handle = dlopen("/System/Library/Frameworks/ApplicationServices.framework/ApplicationServices", RTLD_LAZY),
              let sym = dlsym(handle, "CoreDockGetAutoHideEnabled") else { return nil }
        return unsafeBitCast(sym, to: CoreDockGetter.self)
    }()

    public static func isDockHidden() -> Bool {
        dockGetter?().boolValue ?? false
    }

    public static func setDockHidden(_ hidden: Bool) -> Bool {
        guard let dockSetter else { return false }
        dockSetter(DarwinBoolean(hidden))
        return true
    }

    // Menu Bar (SkyLight SLS* + CFPreferences)
    private typealias SLSConnectionFn = @convention(c) () -> Int32
    private typealias SLSMenuBarSetterFn = @convention(c) (Int32, Bool) -> Int32

    private static let slsConnection: SLSConnectionFn? = {
        guard let handle = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY),
              let sym = dlsym(handle, "SLSMainConnectionID") else { return nil }
        return unsafeBitCast(sym, to: SLSConnectionFn.self)
    }()
    private static let slsSetMenuBarAutoHide: SLSMenuBarSetterFn? = {
        guard let handle = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY),
              let sym = dlsym(handle, "SLSSetMenuBarAutohideEnabled") else { return nil }
        return unsafeBitCast(sym, to: SLSMenuBarSetterFn.self)
    }()

    public static func isMenuBarHidden() -> Bool {
        _ = CFPreferencesSynchronize(kCFPreferencesAnyApplication, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        let value = CFPreferencesCopyValue(
            "_HIHideMenuBar" as CFString,
            kCFPreferencesAnyApplication,
            kCFPreferencesCurrentUser,
            kCFPreferencesAnyHost
        )
        return (value as? Bool) ?? false
    }

    public static func setMenuBarHidden(_ hidden: Bool) -> Bool {
        CFPreferencesSetValue(
            "_HIHideMenuBar" as CFString,
            hidden as CFBoolean,
            kCFPreferencesAnyApplication,
            kCFPreferencesCurrentUser,
            kCFPreferencesAnyHost
        )
        guard CFPreferencesSynchronize(kCFPreferencesAnyApplication, kCFPreferencesCurrentUser, kCFPreferencesAnyHost) else {
            return false
        }
        if let conn = slsConnection, let setter = slsSetMenuBarAutoHide {
            _ = setter(conn(), hidden)
        }
        DistributedNotificationCenter.default().postNotificationName(
            Notification.Name("AppleInterfaceMenuBarHidingChangedNotification"),
            object: nil,
            userInfo: nil,
            deliverImmediately: true
        )
        return true
    }

    // Desktop Items & Widgets (direct /usr/bin/defaults + /usr/bin/killall Finder, zero shell)
    private struct PrefPair: Sendable {
        let domain: String
        let key: String
        let targetBool: Bool
    }

    private static let desktopPrefs: [PrefPair] = [
        PrefPair(domain: "com.apple.finder", key: "CreateDesktop", targetBool: false),
        PrefPair(domain: "com.apple.WindowManager", key: "StandardHideWidgets", targetBool: true),
        PrefPair(domain: "com.apple.WindowManager", key: "StageManagerHideWidgets", targetBool: true)
    ]

    public static func isDesktopItemsHidden() -> Bool {
        desktopPrefs.allSatisfy { pair in
            let current = readDefault(domain: pair.domain, key: pair.key)
            return current == (pair.targetBool ? "1" : "0")
        }
    }

    public static func setDesktopItemsHidden(_ hidden: Bool) -> Bool {
        var originals = (UserDefaults.standard.dictionary(forKey: desktopOriginalsKey) as? [String: String]) ?? [:]
        var ok = true
        for pair in desktopPrefs {
            let mapKey = "\(pair.domain) \(pair.key)"
            if hidden {
                let current = readDefault(domain: pair.domain, key: pair.key)
                let targetPrinted = pair.targetBool ? "1" : "0"
                if current != targetPrinted || originals[mapKey] == nil {
                    originals[mapKey] = current ?? missingSentinel
                }
                ok = runTool("/usr/bin/defaults", ["write", pair.domain, pair.key, "-bool", pair.targetBool ? "true" : "false"]).exitCode == 0 && ok
            } else {
                let original = originals[mapKey] ?? missingSentinel
                if original == missingSentinel {
                    let res = runTool("/usr/bin/defaults", ["delete", pair.domain, pair.key])
                    if res.exitCode != 0 && readDefault(domain: pair.domain, key: pair.key) != nil {
                        ok = false
                    }
                } else {
                    ok = runTool("/usr/bin/defaults", ["write", pair.domain, pair.key, "-bool", original == "1" ? "true" : "false"]).exitCode == 0 && ok
                }
            }
        }
        UserDefaults.standard.set((hidden || !ok) ? originals : nil, forKey: desktopOriginalsKey)
        _ = runTool("/usr/bin/killall", ["Finder"])
        return ok
    }

    private static func readDefault(domain: String, key: String) -> String? {
        let out = runTool("/usr/bin/defaults", ["read", domain, key])
        guard out.exitCode == 0 else { return nil }
        return out.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func runTool(_ path: String, _ args: [String], timeout: TimeInterval = 5.0) -> (exitCode: Int32, stdout: String) {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: path)
        proc.arguments = args
        let outPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = FileHandle.nullDevice

        let done = DispatchSemaphore(value: 0)
        proc.terminationHandler = { _ in done.signal() }
        do { try proc.run() } catch { return (-1, "") }

        let dataBox = OSAllocatedUnfairLock<Data>(initialState: Data())
        let group = DispatchGroup()
        group.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            let data = outPipe.fileHandleForReading.readData(ofLength: 16_384)
            dataBox.withLock { $0 = data }
            group.leave()
        }

        if done.wait(timeout: .now() + timeout) == .timedOut {
            if proc.isRunning { proc.terminate() }
            _ = group.wait(timeout: .now() + 0.5)
            return (-1, "")
        }
        _ = group.wait(timeout: .now() + 0.5)
        return (proc.terminationStatus, String(decoding: dataBox.withLock { $0 }, as: UTF8.self))
    }
}

// MARK: - Live Activity (Memory & CPU — Public Kernel APIs)

public enum MacConsoleActivityService: Sendable {
    public static let memoryTotal: UInt64 = ProcessInfo.processInfo.physicalMemory

    public static func memoryUsed() -> UInt64 {
        let host = mach_host_self()
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return 0 }
        let app = UInt64(stats.internal_page_count) - min(UInt64(stats.purgeable_count), UInt64(stats.internal_page_count))
        let pages = app + UInt64(stats.wire_count) + UInt64(stats.compressor_page_count)
        return pages * UInt64(getpagesize())
    }

    public static func cpuTicksNow() -> MacConsoleCPUTicks? {
        let host = mach_host_self()
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else {
            return nil
        }
        return MacConsoleCPUTicks(
            user: info.cpu_ticks.0,
            system: info.cpu_ticks.1,
            idle: info.cpu_ticks.2,
            nice: info.cpu_ticks.3
        )
    }

    public static func topAppsByMemory(limit: Int = 5) -> [MacConsoleAppMemoryRow] {
        let running = NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular && $0.processIdentifier > 0 && !$0.isTerminated
        }
        var grouped: [String: (name: String, bundlePath: String?, bundleID: String?, bytes: UInt64, pids: [pid_t])] = [:]
        let selfBundleID = Bundle.main.bundleIdentifier

        for app in running {
            guard app.bundleIdentifier != selfBundleID else { continue }
            let pid = app.processIdentifier
            let bytes = processFootprint(pid: pid)
            guard bytes > 0 else { continue }
            let name = app.localizedName ?? app.bundleURL?.deletingPathExtension().lastPathComponent ?? "App"
            let key = app.bundleIdentifier ?? app.bundleURL?.path ?? "pid:\(pid)"
            if var existing = grouped[key] {
                existing.bytes += bytes
                existing.pids.append(pid)
                grouped[key] = existing
            } else {
                grouped[key] = (name, app.bundleURL?.path, app.bundleIdentifier, bytes, [pid])
            }
        }

        let rows = grouped.map { key, value in
            MacConsoleAppMemoryRow(
                id: key,
                displayName: value.name,
                bundlePath: value.bundlePath,
                bundleIdentifier: value.bundleID,
                bytes: value.bytes,
                pids: value.pids
            )
        }
        return Array(rows.sorted { $0.bytes > $1.bytes }.prefix(max(1, limit)))
    }

    public static func quitApp(_ row: MacConsoleAppMemoryRow) {
        if let bid = row.bundleIdentifier {
            // Re-resolve live NSRunningApplication by bundleIdentifier (never SIGTERM cached PIDs).
            for app in NSWorkspace.shared.runningApplications where app.bundleIdentifier == bid {
                app.terminate()
            }
            return
        }
        for pid in row.pids where pid > 0 {
            if let app = NSRunningApplication(processIdentifier: pid) {
                app.terminate()
            }
        }
    }

    private static func processFootprint(pid: pid_t) -> UInt64 {
        var rusage = rusage_info_v4()
        let ok = withUnsafeMutablePointer(to: &rusage) { ptr -> Int32 in
            ptr.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { rawPtr in
                proc_pid_rusage(pid, RUSAGE_INFO_V4, rawPtr)
            }
        }
        return ok == 0 ? rusage.ri_phys_footprint : 0
    }
}

// MARK: - Safe Storage Cleanup (Symlink-Safe, Home-Confined, Atomic Move-Aside)

public enum MacConsoleStorageService: Sendable {
    public static let defaultRecentThreshold: TimeInterval = 600 // 10 minutes
    private static let minimumBucketBytes: UInt64 = 1_000_000    // 1 MB

    public static func freeDiskBytes(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> UInt64? {
        let keys: Set<URLResourceKey> = [.volumeAvailableCapacityForImportantUsageKey, .volumeAvailableCapacityKey]
        guard let values = try? home.resourceValues(forKeys: keys) else { return nil }
        if let important = values.volumeAvailableCapacityForImportantUsage, important > 0 {
            return UInt64(important)
        }
        if let cap = values.volumeAvailableCapacity, cap > 0 {
            return UInt64(cap)
        }
        return nil
    }

    /// Verifies that `folder` lies strictly inside `root` and neither `folder` nor any ancestor up to `root` is a symlink.
    public static func isPlainDirectory(_ folder: URL, inside root: URL) -> Bool {
        let rootPath = root.standardizedFileURL.path
        let folderPath = folder.standardizedFileURL.path
        guard folderPath.hasPrefix(rootPath + "/") else { return false }

        var current = folder.standardizedFileURL
        while current.path.count > rootPath.count {
            guard let values = try? current.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]),
                  values.isDirectory == true,
                  values.isSymbolicLink == false else {
                return false
            }
            current.deleteLastPathComponent()
        }
        return true
    }

    /// Computes total allocated bytes for a folder, returning `nil` if any entry was modified recently or unreadable.
    public static func idleDirectorySize(
        at folder: URL,
        now: Date = Date(),
        recentThreshold: TimeInterval = defaultRecentThreshold
    ) -> UInt64? {
        let keys: Set<URLResourceKey> = [.totalFileAllocatedSizeKey, .contentModificationDateKey, .linkCountKey]
        var readable = true
        var seenInodes: [UInt64: Int] = [:]
        guard let enumerator = FileManager.default.enumerator(
            at: folder,
            includingPropertiesForKeys: Array(keys),
            errorHandler: { _, _ in
                readable = false
                return false
            }
        ) else {
            return nil
        }

        var total: UInt64 = 0
        for case let file as URL in enumerator {
            guard let values = try? file.resourceValues(forKeys: keys) else { return nil }
            if let modified = values.contentModificationDate,
               modified <= now,
               now.timeIntervalSince(modified) < recentThreshold {
                return nil
            }
            if let linkCount = values.linkCount, linkCount > 1 {
                var st = stat()
                guard lstat(file.path, &st) == 0 else { return nil }
                seenInodes[st.st_ino, default: 0] += 1
                if seenInodes[st.st_ino] != linkCount { continue }
            }
            total += UInt64(values.totalFileAllocatedSize ?? 0)
        }
        return readable ? total : nil
    }

    public static func measureBuckets(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> [MacConsoleStorageBucket] {
        let runningIDs = Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
        let fm = FileManager.default
        var buckets: [MacConsoleStorageBucket] = []

        // 1. App Caches (non-Apple, non-running, non-package-manager bundles inside ~/Library/Caches)
        let packageCacheNames: Set<String> = [
            "Homebrew", "pip", "org.swift.swiftpm", "CocoaPods", "npm", "Yarn", "pnpm", "Cargo", "go-build"
        ]
        let cachesRoot = home.appendingPathComponent("Library/Caches", isDirectory: true)
        var appPaths: [String] = []
        var appBytes: UInt64 = 0
        if let entries = try? fm.contentsOfDirectory(atPath: cachesRoot.path) {
            for entry in entries where entry.contains(".") && !entry.hasPrefix("com.apple.") && !packageCacheNames.contains(entry) && !runningIDs.contains(entry) {
                let candidate = cachesRoot.appendingPathComponent(entry, isDirectory: true)
                guard isPlainDirectory(candidate, inside: home),
                      let bytes = idleDirectorySize(at: candidate),
                      bytes > 0 else { continue }
                appBytes += bytes
                appPaths.append(candidate.path)
            }
        }
        buckets.append(MacConsoleStorageBucket(kind: .appCaches, bytes: appBytes, paths: appPaths))

        // 2. Package Downloads (Homebrew, npm, pip, SwiftPM)
        let packageRelPaths = [
            "Library/Caches/Homebrew",
            ".npm/_cacache",
            "Library/Caches/pip",
            "Library/Caches/org.swift.swiftpm"
        ]
        var pkgPaths: [String] = []
        var pkgBytes: UInt64 = 0
        var pkgExists = false
        for rel in packageRelPaths {
            let url = home.appendingPathComponent(rel, isDirectory: true)
            if fm.fileExists(atPath: url.path) { pkgExists = true }
            guard isPlainDirectory(url, inside: home),
                  let bytes = idleDirectorySize(at: url),
                  bytes > 0 else { continue }
            pkgBytes += bytes
            pkgPaths.append(url.path)
        }
        if pkgExists {
            buckets.append(MacConsoleStorageBucket(kind: .packageCaches, bytes: pkgBytes, paths: pkgPaths))
        }

        // 3. Xcode DerivedData (only when Xcode is not running)
        let xcodeURL = home.appendingPathComponent("Library/Developer/Xcode/DerivedData", isDirectory: true)
        if fm.fileExists(atPath: xcodeURL.path) {
            let xcodeRunning = runningIDs.contains("com.apple.dt.Xcode")
            if !xcodeRunning, isPlainDirectory(xcodeURL, inside: home), let bytes = idleDirectorySize(at: xcodeURL) {
                buckets.append(MacConsoleStorageBucket(
                    kind: .xcodeDerivedData,
                    bytes: bytes,
                    paths: bytes >= minimumBucketBytes ? [xcodeURL.path] : []
                ))
            } else {
                buckets.append(MacConsoleStorageBucket(kind: .xcodeDerivedData, bytes: 0, paths: [], isAvailable: !xcodeRunning))
            }
        }

        return buckets.sorted { $0.bytes > $1.bytes }
    }

    public static func clearBucket(
        _ bucket: MacConsoleStorageBucket,
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> Bool {
        let fm = FileManager.default
        let runningIDs = Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
        if bucket.kind == .xcodeDerivedData && runningIDs.contains("com.apple.dt.Xcode") {
            return false
        }
        var allOK = true
        for rawPath in bucket.paths {
            let url = URL(fileURLWithPath: rawPath, isDirectory: true)
            let name = url.lastPathComponent
            if bucket.kind == .appCaches && runningIDs.contains(name) {
                allOK = false
                continue
            }
            guard isPlainDirectory(url, inside: home),
                  idleDirectorySize(at: url, now: Date(), recentThreshold: 600) != nil else {
                allOK = false
                continue
            }
            do {
                let aside = try fm.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: url, create: true)
                defer { try? fm.removeItem(at: aside) }
                let moved = aside.appendingPathComponent(name, isDirectory: true)
                try fm.moveItem(at: url, to: moved)
                try fm.removeItem(at: moved)
            } catch {
                allOK = false
            }
        }
        return allOK
    }
}

// MARK: - Unified Runtime (Zero Idle Polling)

@MainActor
public final class MacConsoleRuntime: ObservableObject {
    @Published public private(set) var memoryUsed: UInt64 = 0
    @Published public private(set) var memoryTotal: UInt64 = MacConsoleActivityService.memoryTotal
    @Published public private(set) var cpuLoad: Double? = nil
    @Published public private(set) var topApps: [MacConsoleAppMemoryRow] = []
    @Published public private(set) var quittingAppIDs: Set<String> = []

    @Published public private(set) var freeDiskBytes: UInt64? = nil
    @Published public private(set) var storageBuckets: [MacConsoleStorageBucket] = []
    @Published public private(set) var isMeasuringStorage: Bool = false
    @Published public private(set) var clearingKinds: Set<MacConsoleStorageKind> = []

    @Published public private(set) var isDockHidden: Bool = false
    @Published public private(set) var isMenuBarHidden: Bool = false
    @Published public private(set) var isDesktopHidden: Bool = false
    @Published public private(set) var busyToggleIDs: Set<String> = []
    @Published public var statusNotice: String? = nil

    public let keepAwake: MacConsoleKeepAwakeService

    private var observerCount: Int = 0
    private var pollTask: Task<Void, Never>?
    private var previousTicks: MacConsoleCPUTicks?
    private var cancellables: Set<AnyCancellable> = []
    private var dockGeneration: UInt64 = 0
    private var menuBarGeneration: UInt64 = 0
    private var desktopGeneration: UInt64 = 0

    public init(keepAwake: MacConsoleKeepAwakeService = MacConsoleKeepAwakeService()) {
        self.keepAwake = keepAwake
        self.keepAwake.$notice
            .compactMap { $0 }
            .sink { [weak self] msg in self?.statusNotice = msg }
            .store(in: &cancellables)
    }

    public var totalClearableBytes: UInt64 {
        storageBuckets.reduce(0) { $0 + $1.bytes }
    }

    public func beginObserving() {
        observerCount += 1
        guard observerCount == 1 else { return }
        syncDisplayToggleStates()
        refreshStorageIfNeeded()
        startPolling()
    }

    public func endObserving() {
        observerCount = max(0, observerCount - 1)
        guard observerCount == 0 else { return }
        pollTask?.cancel()
        pollTask = nil
        previousTicks = nil
        cpuLoad = nil
    }

    public func refreshAll() {
        syncDisplayToggleStates()
        sampleActivity()
        refreshStorageIfNeeded(force: true)
    }

    public func shutdown() {
        observerCount = 0
        pollTask?.cancel()
        pollTask = nil
        keepAwake.stop()
    }

    public func syncDisplayToggleStates() {
        let dockGen = dockGeneration
        let barGen = menuBarGeneration
        let deskGen = desktopGeneration
        Task { @MainActor [weak self] in
            let (dock, bar, desk) = await Task.detached(priority: .utility) {
                (
                    MacConsoleDisplayTogglesService.isDockHidden(),
                    MacConsoleDisplayTogglesService.isMenuBarHidden(),
                    MacConsoleDisplayTogglesService.isDesktopItemsHidden()
                )
            }.value
            guard let self else { return }
            if !self.busyToggleIDs.contains("dock"), self.dockGeneration == dockGen {
                self.isDockHidden = dock
            }
            if !self.busyToggleIDs.contains("menubar"), self.menuBarGeneration == barGen {
                self.isMenuBarHidden = bar
            }
            if !self.busyToggleIDs.contains("desktop"), self.desktopGeneration == deskGen {
                self.isDesktopHidden = desk
            }
        }
    }

    public func setDockHidden(_ hidden: Bool) {
        statusNotice = nil
        dockGeneration &+= 1
        busyToggleIDs.insert("dock")
        defer { busyToggleIDs.remove("dock") }
        if MacConsoleDisplayTogglesService.setDockHidden(hidden) {
            isDockHidden = hidden
        } else {
            statusNotice = MacConsoleStrings.text(.toggleFailedNotice)
        }
    }

    public func setMenuBarHidden(_ hidden: Bool) {
        statusNotice = nil
        menuBarGeneration &+= 1
        busyToggleIDs.insert("menubar")
        defer { busyToggleIDs.remove("menubar") }
        if MacConsoleDisplayTogglesService.setMenuBarHidden(hidden) {
            isMenuBarHidden = hidden
        } else {
            statusNotice = MacConsoleStrings.text(.toggleFailedNotice)
        }
    }

    public func setDesktopHidden(_ hidden: Bool) {
        guard !busyToggleIDs.contains("desktop") else { return }
        statusNotice = nil
        desktopGeneration &+= 1
        busyToggleIDs.insert("desktop")
        Task { @MainActor in
            let ok = await Task.detached(priority: .userInitiated) {
                MacConsoleDisplayTogglesService.setDesktopItemsHidden(hidden)
            }.value
            busyToggleIDs.remove("desktop")
            desktopGeneration &+= 1
            if ok {
                isDesktopHidden = hidden
            } else {
                statusNotice = MacConsoleStrings.text(.toggleFailedNotice)
            }
        }
    }

    public func quitApp(_ row: MacConsoleAppMemoryRow) {
        quittingAppIDs.insert(row.id)
        MacConsoleActivityService.quitApp(row)
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            quittingAppIDs.remove(row.id)
            sampleActivity()
        }
    }

    public func clearBucket(_ bucket: MacConsoleStorageBucket) {
        guard !clearingKinds.contains(bucket.kind), !bucket.paths.isEmpty else { return }
        statusNotice = nil
        clearingKinds.insert(bucket.kind)
        Task { @MainActor in
            let ok = await Task.detached(priority: .userInitiated) {
                MacConsoleStorageService.clearBucket(bucket)
            }.value
            clearingKinds.remove(bucket.kind)
            if !ok {
                statusNotice = MacConsoleStrings.text(.toggleFailedNotice)
            }
            refreshStorageIfNeeded(force: true)
        }
    }

    public func refreshStorageIfNeeded(force: Bool = false) {
        guard !isMeasuringStorage else { return }
        if !force && !storageBuckets.isEmpty && freeDiskBytes != nil { return }
        isMeasuringStorage = true
        Task { @MainActor in
            let (free, buckets) = await Task.detached(priority: .utility) {
                (MacConsoleStorageService.freeDiskBytes(), MacConsoleStorageService.measureBuckets())
            }.value
            freeDiskBytes = free
            storageBuckets = buckets
            isMeasuringStorage = false
        }
    }

    /// Used by DEBUG preview renderer to show representative live telemetry without waiting.
    public func seedPreviewSample() {
        memoryUsed = UInt64(11.4 * 1_024 * 1_024 * 1_024)
        memoryTotal = UInt64(16 * 1_024 * 1_024 * 1_024)
        cpuLoad = 0.24
        freeDiskBytes = UInt64(214.6 * 1_000 * 1_000 * 1_000)
        storageBuckets = [
            MacConsoleStorageBucket(kind: .appCaches, bytes: 1_420_000_000, paths: ["/tmp/mock-app"]),
            MacConsoleStorageBucket(kind: .packageCaches, bytes: 680_000_000, paths: ["/tmp/mock-pkg"]),
            MacConsoleStorageBucket(kind: .xcodeDerivedData, bytes: 4_850_000_000, paths: ["/tmp/mock-xcode"])
        ]
        topApps = [
            MacConsoleAppMemoryRow(id: "com.google.Chrome", displayName: "Chrome", bundlePath: "/Applications/Google Chrome.app", bundleIdentifier: "com.google.Chrome", bytes: UInt64(2.4 * 1_024 * 1_024 * 1_024), pids: []),
            MacConsoleAppMemoryRow(id: "com.figma.Desktop", displayName: "Figma", bundlePath: "/Applications/Figma.app", bundleIdentifier: "com.figma.Desktop", bytes: UInt64(1.3 * 1_024 * 1_024 * 1_024), pids: []),
            MacConsoleAppMemoryRow(id: "com.apple.Terminal", displayName: "Terminal", bundlePath: "/System/Applications/Utilities/Terminal.app", bundleIdentifier: "com.apple.Terminal", bytes: UInt64(340 * 1_024 * 1_024), pids: [])
        ]
    }

    private func startPolling() {
        pollTask?.cancel()
        previousTicks = nil
        cpuLoad = nil
        // Sample memory + top apps + baseline CPU ticks immediately without computing a 0ms CPU delta.
        sampleActivity(computeCPU: false)
        pollTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                guard !Task.isCancelled else { break }
                self?.sampleActivity(computeCPU: true)
            }
        }
    }

    private func sampleActivity(computeCPU: Bool = true) {
        let prev = computeCPU ? previousTicks : nil
        Task { @MainActor [weak self] in
            let (mem, ticks, apps) = await Task.detached(priority: .utility) {
                (
                    MacConsoleActivityService.memoryUsed(),
                    MacConsoleActivityService.cpuTicksNow(),
                    MacConsoleActivityService.topAppsByMemory(limit: 5)
                )
            }.value
            guard let self, self.observerCount > 0 else { return }
            self.memoryUsed = mem
            if computeCPU, let prev, let ticks, let load = ticks.usage(since: prev) {
                self.cpuLoad = load
            }
            if let ticks {
                self.previousTicks = ticks
            }
            self.topApps = apps
        }
    }
}
