import Foundation
import os

/// Tracks unified-log signals from `MenuBarAgent` so live allowlist flips can wait for
/// preference reload or scene unregistration (ported from Disbar's `WakeSignals.swift`, MIT).
/// Log delivery is advisory; when Accessibility is trusted, always verify via AX hit-testing.
public final class ProtectionWakeSignals: Sendable {
    private let registration = OSAllocatedUnfairLock(initialState: Date.distantPast)
    private let lastSnapshotRegistration = OSAllocatedUnfairLock(initialState: Date.distantPast)
    private let lastUnregister = OSAllocatedUnfairLock(initialState: Date.distantPast)
    private let pending = OSAllocatedUnfairLock<DispatchSemaphore?>(initialState: nil)
    private let unregisterWaiter = OSAllocatedUnfairLock<DispatchSemaphore?>(initialState: nil)
    private let streamReady = OSAllocatedUnfairLock(initialState: false)

    public init() {}

    public func observe(_ line: String) {
        if line.hasPrefix("Filtering the log data") {
            markStreamReady()
            return
        }
        guard line.contains(" MenuBarAgent[") else { return }
        let isAgentStatusItem = line.contains("com.apple.accessibility.AXVisualSupportAgent")
            && line.contains("com.apple.appkit.status-items:")
        if isAgentStatusItem, line.contains("Registered new scene:") {
            let now = Date()
            registration.withLock { $0 = now }
            if line.contains("Snapshot-") {
                lastSnapshotRegistration.withLock { $0 = now }
            }
        } else if isAgentStatusItem, line.contains("Unregistering scene:") {
            lastUnregister.withLock { $0 = Date() }
            unregisterWaiter.withLock { waiter in
                waiter?.signal()
                waiter = nil
            }
        } else if line.contains("Preferences: changed 'trackedApplications'") {
            pending.withLock { waiter in
                waiter?.signal()
                waiter = nil
            }
        }
    }

    public func registered(since wake: Date) -> Bool {
        registration.withLock { $0 >= wake && Date().timeIntervalSince($0) < 3 }
    }

    /// Any status-item scene of the fallback icon registered (no freshness limit, unlike `registered`).
    public func statusItemRegistered(since date: Date) -> Bool {
        registration.withLock { $0 >= date }
    }

    /// A Snapshot scene of the fallback icon registered, as happens when it is allowed again.
    public func snapshotRegistered(since date: Date) -> Bool {
        lastSnapshotRegistration.withLock { $0 >= date }
    }

    public func unregistered(since date: Date) -> Bool {
        lastUnregister.withLock { $0 >= date }
    }

    public func arm() -> DispatchSemaphore {
        let waiter = DispatchSemaphore(value: 0)
        pending.withLock { $0 = waiter }
        return waiter
    }

    /// Armed right before the allowlist change that should make `MenuBarAgent` drop the icon.
    public func armUnregister() -> DispatchSemaphore {
        let waiter = DispatchSemaphore(value: 0)
        unregisterWaiter.withLock { $0 = waiter }
        return waiter
    }

    /// True once `log stream` has printed its header, so lines that follow won't be missed.
    public var isStreamReady: Bool {
        streamReady.withLock { $0 }
    }

    public func markStreamReady() {
        streamReady.withLock { $0 = true }
    }

    public func markStreamStopped() {
        streamReady.withLock { $0 = false }
    }
}

/// Bridges KVO on `UserDefaults` for `DisplayInUseState`, passing the new `Data?` directly so
/// callers avoid re-allocating `UserDefaults` or re-reading preferences on every tick
/// (ported from Disbar's `DisplayInUseStateObserver.swift`, MIT).
public final class DisplayInUseStateObserver: NSObject, @unchecked Sendable {
    private static let keyPath = "DisplayInUseState"
    private let defaults: UserDefaults
    private let onChange: @Sendable (Data?) -> Void
    private let active = OSAllocatedUnfairLock(initialState: true)
    private var context = 0

    public init(defaults: UserDefaults, onChange: @escaping @Sendable (Data?) -> Void) {
        self.defaults = defaults
        self.onChange = onChange
        super.init()
        defaults.addObserver(self, forKeyPath: Self.keyPath, options: [.new], context: &context)
    }

    public func invalidate() {
        let shouldRemove = active.withLock { isActive -> Bool in
            defer { isActive = false }
            return isActive
        }
        guard shouldRemove else { return }
        defaults.removeObserver(self, forKeyPath: Self.keyPath, context: &context)
    }

    deinit {
        invalidate()
    }

    public override func observeValue(
        forKeyPath keyPath: String?,
        of object: Any?,
        change: [NSKeyValueChangeKey: Any]?,
        context: UnsafeMutableRawPointer?
    ) {
        guard context == &self.context else {
            super.observeValue(forKeyPath: keyPath, of: object, change: change, context: context)
            return
        }
        onChange(change?[.newKey] as? Data)
    }

    /// Extracts normalized client IDs (`bundle:` and `path:` prefixes stripped) from a
    /// `DisplayInUseState` binary plist payload.
    public static func clientIDs(in stateData: Data?) -> Set<String>? {
        ProtectionTrustEvaluator.parseDisplayInUseClientIDs(from: stateData)
    }
}

/// Observes a restart command (`killall MenuBarAgent`) and its replacement PID independently
/// so a slow command never occupies the serial queue used for preference writes and AX verification
/// (ported from Disbar's `RestartMonitor.swift`, MIT).
public enum MenuBarRestartMonitor {
    public static func observe(
        command: Process,
        oldPID: pid_t,
        replacement: @Sendable () -> pid_t?,
        timeout: TimeInterval = 90
    ) async -> Bool {
        let start = ProcessInfo.processInfo.systemUptime
        do {
            try command.run()
        } catch {
            return false
        }
        var status: Int32?
        var newPID: pid_t?
        while true {
            if status == nil && !command.isRunning {
                status = command.terminationStatus
            }
            if newPID == nil, let pid = replacement(), pid != oldPID {
                newPID = pid
            }
            if let status, status != 0 || newPID != nil {
                return newPID != nil
            }
            if ProcessInfo.processInfo.systemUptime - start >= timeout {
                if command.isRunning {
                    command.terminate()
                }
                return newPID != nil
            }
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
    }
}
