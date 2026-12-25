import AppKit
import Combine
import Darwin
import Foundation
import os

/// Result of running `/usr/bin/defaults` directly (zero shell invocation).
public struct MenuBarDefaultsOutput: Equatable, Sendable {
    public let exitCode: Int32
    public let stdout: String
    public let stderr: String

    public init(exitCode: Int32, stdout: String = "", stderr: String = "") {
        self.exitCode = exitCode
        self.stdout = stdout
        self.stderr = stderr
    }
}

/// Injectable command runner so unit tests never mutate host macOS preferences.
public typealias MenuBarDefaultsRunner = @Sendable ([String]) -> MenuBarDefaultsOutput

public enum MenuBarHoverApplyResult: Equatable, Sendable {
    case applied(enabled: Bool)
    case permissionRequired(detail: String)
    case failed(detail: String)
}

public enum MenuBarHoverReadResult: Equatable, Sendable {
    case value(Bool)
    case notSet
    case permissionRequired(detail: String)
    case failed(detail: String)
}

public enum MenuBarHoverPermissionIssue: Equatable, Sendable {
    case needsScopedAccess
    case needsFullDiskAccess
    case commandFailed(String)
}

/// Runs macOS `defaults` against the global user domain (`-g` / `NSGlobalDomain`)
/// without shell interpolation, keeping `MenuBarShowMenuItemsOnHover` synced with
/// `~/Library/Preferences/.GlobalPreferences.plist`.
public struct MenuBarHoverService: Sendable {
    public static let domainFlag = "-g"
    public static let preferenceKey = "MenuBarShowMenuItemsOnHover"

    public static let enableArguments: [String] = [
        "write", domainFlag, preferenceKey, "-bool", "true"
    ]
    public static let disableWriteArguments: [String] = [
        "write", domainFlag, preferenceKey, "-bool", "false"
    ]
    public static let restoreDefaultArguments: [String] = [
        "delete", domainFlag, preferenceKey
    ]
    public static let legacyContainerDeleteArguments: [String] = [
        "-container", "com.apple.MenuBar", "delete", "com.apple.MenuBar", preferenceKey
    ]
    public static let readArguments: [String] = [
        "read", domainFlag, preferenceKey
    ]

    private let runner: MenuBarDefaultsRunner
    private let reloader: @Sendable () -> Void

    public init() {
        self.runner = Self.runLiveDefaults
        self.reloader = Self.reloadMenuBarAfterRestore
    }

    public init(
        runner: @escaping MenuBarDefaultsRunner,
        reloader: @escaping @Sendable () -> Void = {}
    ) {
        self.runner = runner
        self.reloader = reloader
    }

    public func enable() -> MenuBarHoverApplyResult {
        let output = runner(Self.enableArguments)
        if output.exitCode == 0 {
            CFPreferencesAppSynchronize(kCFPreferencesAnyApplication)
            return .applied(enabled: true)
        }
        let message = Self.combinedMessage(output)
        if Self.isPermissionError(message) {
            return .permissionRequired(detail: message)
        }
        return .failed(detail: message)
    }

    public func restoreDefault() -> MenuBarHoverApplyResult {
        // Step 1: Write explicit `false` so cfprefsd broadcasts a concrete OFF update to MenuBarAgent.
        let writeFalse = runner(Self.disableWriteArguments)
        if writeFalse.exitCode != 0 {
            let writeMessage = Self.combinedMessage(writeFalse)
            if Self.isPermissionError(writeMessage) {
                return .permissionRequired(detail: writeMessage)
            }
        }

        // Step 2: Delete the key to restore macOS's factory default state.
        let output = runner(Self.restoreDefaultArguments)
        if output.exitCode == 0 {
            reloader()
            return .applied(enabled: false)
        }
        let message = Self.combinedMessage(output)
        if Self.isMissingKeyOrDomain(message) {
            reloader()
            return .applied(enabled: false)
        }
        if Self.isPermissionError(message) {
            return .permissionRequired(detail: message)
        }
        return .failed(detail: message)
    }

    /// Flushes preferences, clears any legacy container key, and cleanly reloads `MenuBarAgent`
    /// so macOS immediately restores standard Menu Bar behavior when switched off.
    public static func reloadMenuBarAfterRestore() {
        _ = runLiveDefaults(arguments: legacyContainerDeleteArguments, timeout: 2.0)
        CFPreferencesAppSynchronize(kCFPreferencesAnyApplication)

        guard !NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.MenuBarAgent").isEmpty else {
            return
        }
        let killProc = Process()
        killProc.executableURL = URL(fileURLWithPath: "/usr/bin/killall")
        killProc.arguments = ["MenuBarAgent"]
        killProc.standardOutput = Pipe()
        killProc.standardError = Pipe()
        let done = DispatchSemaphore(value: 0)
        killProc.terminationHandler = { _ in done.signal() }
        do {
            try killProc.run()
            if done.wait(timeout: .now() + 2.0) == .timedOut, killProc.isRunning {
                killProc.terminate()
            }
        } catch {
            // Best-effort refresh only; preference write/delete already succeeded.
        }
    }

    public func readState() -> MenuBarHoverReadResult {
        let output = runner(Self.readArguments)
        if output.exitCode == 0 {
            let trimmed = output.stdout.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if trimmed == "1" || trimmed == "true" || trimmed == "yes" {
                return .value(true)
            }
            if trimmed == "0" || trimmed == "false" || trimmed == "no" {
                return .value(false)
            }
            return .notSet
        }
        let message = Self.combinedMessage(output)
        if Self.isMissingKeyOrDomain(message) {
            return .notSet
        }
        if Self.isPermissionError(message) {
            return .permissionRequired(detail: message)
        }
        return .failed(detail: message)
    }

    private static func combinedMessage(_ output: MenuBarDefaultsOutput) -> String {
        let err = output.stderr.trimmingCharacters(in: .whitespacesAndNewlines)
        if !err.isEmpty { return err }
        return output.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func isPermissionError(_ message: String) -> Bool {
        let lower = message.lowercased()
        return lower.contains("operation not permitted")
            || lower.contains("permission denied")
            || lower.contains("not permitted")
            || lower.contains("could not write")
            || lower.contains("cannot write")
            || lower.contains("could not delete")
            || lower.contains("access denied")
    }

    private static func isMissingKeyOrDomain(_ message: String) -> Bool {
        let lower = message.lowercased()
        return lower.contains("does not exist")
            || lower.contains("not found")
    }

    /// Executes `/usr/bin/defaults` directly with concurrent bounded pipe draining
    /// and a strict 5-second timeout so a stuck child process can never hang a worker thread.
    public static func runLiveDefaults(arguments: [String]) -> MenuBarDefaultsOutput {
        runLiveDefaults(arguments: arguments, timeout: 5.0)
    }

    public static func runLiveDefaults(arguments: [String], timeout: TimeInterval) -> MenuBarDefaultsOutput {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/defaults")
        process.arguments = arguments

        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe

        let doneSemaphore = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in
            doneSemaphore.signal()
        }

        do {
            try process.run()
        } catch {
            return MenuBarDefaultsOutput(exitCode: -1, stderr: error.localizedDescription)
        }

        let maxBytes = 65_536
        let outStorage = OSAllocatedUnfairLock<Data>(initialState: Data())
        let errStorage = OSAllocatedUnfairLock<Data>(initialState: Data())
        let drainGroup = DispatchGroup()

        drainGroup.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            let data = stdoutPipe.fileHandleForReading.readData(ofLength: maxBytes)
            outStorage.withLock { $0 = data }
            drainGroup.leave()
        }

        drainGroup.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            let data = stderrPipe.fileHandleForReading.readData(ofLength: maxBytes)
            errStorage.withLock { $0 = data }
            drainGroup.leave()
        }

        let waitResult = doneSemaphore.wait(timeout: .now() + timeout)
        if waitResult == .timedOut {
            if process.isRunning {
                process.terminate()
            }
            _ = drainGroup.wait(timeout: .now() + 0.5)
            return MenuBarDefaultsOutput(exitCode: -1, stderr: "Timed out running defaults command.")
        }

        _ = drainGroup.wait(timeout: .now() + 1.0)
        let stdout = String(decoding: outStorage.withLock { $0 }, as: UTF8.self)
        let stderr = String(decoding: errStorage.withLock { $0 }, as: UTF8.self)
        return MenuBarDefaultsOutput(
            exitCode: process.terminationStatus,
            stdout: stdout,
            stderr: stderr
        )
    }
}

@MainActor
private final class MenuBarFilePanelDelegate: NSObject, NSOpenSavePanelDelegate {
    let targetPath: String

    init(targetPath: String) {
        self.targetPath = targetPath
    }

    func panel(_ sender: Any, shouldEnable url: URL) -> Bool {
        url.standardizedFileURL.path == targetPath
    }
}

/// Manages Just-in-Time scoped access to `~/Library/Preferences/.GlobalPreferences.plist`
/// with a security-scoped bookmark, plus a hardcoded System Settings deep link for Full Disk Access fallback.
public enum MenuBarHoverAccess {
    public static let globalPreferencesFileURL: URL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Preferences/.GlobalPreferences.plist", isDirectory: false)

    private static let bookmarkKey = "SideClick.MenuBarHover.globalBookmark"
    private static let activeScopedURL = OSAllocatedUnfairLock<URL?>(initialState: nil)

    public static func restoreBookmark() {
        if activeScopedURL.withLock({ $0 != nil }) {
            return
        }
        guard let data = UserDefaults.standard.data(forKey: bookmarkKey) else { return }
        var stale = false
        guard let url = try? URL(
            resolvingBookmarkData: data,
            options: .withSecurityScope,
            bookmarkDataIsStale: &stale
        ) else { return }
        retainScopedAccess(url)
        if stale, let fresh = try? url.bookmarkData(
            options: .withSecurityScope,
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        ) {
            UserDefaults.standard.set(fresh, forKey: bookmarkKey)
        }
    }

    @MainActor
    @discardableResult
    public static func requestScopedAccess() -> Bool {
        let targetToPick = globalPreferencesFileURL.standardizedFileURL

        NSApp.activate(ignoringOtherApps: true)
        let delegate = MenuBarFilePanelDelegate(targetPath: targetToPick.path)
        let panel = NSOpenPanel()
        panel.delegate = delegate
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = false
        panel.showsHiddenFiles = true
        panel.prompt = MenuBarHoverStrings.text(.panelPrompt)
        panel.directoryURL = targetToPick.deletingLastPathComponent()
        panel.title = MenuBarHoverStrings.text(.cardTitle)
        panel.message = MenuBarHoverStrings.text(.permissionScopedBody)

        let response = withExtendedLifetime(delegate) {
            panel.runModal()
        }
        guard response == .OK,
              let picked = panel.url?.standardizedFileURL,
              picked.path == targetToPick.path else {
            return false
        }

        if let bookmark = try? picked.bookmarkData(
            options: .withSecurityScope,
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        ) {
            UserDefaults.standard.set(bookmark, forKey: bookmarkKey)
        }
        retainScopedAccess(picked)
        return true
    }

    @MainActor
    public static func openFullDiskAccessSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    private static func retainScopedAccess(_ url: URL) {
        if activeScopedURL.withLock({ $0 == url }) {
            return
        }
        guard url.startAccessingSecurityScopedResource() else { return }
        let previous = activeScopedURL.withLock { current -> URL? in
            let old = current
            current = url
            return old
        }
        if let previous, previous != url {
            previous.stopAccessingSecurityScopedResource()
        }
    }
}

/// Observable runtime controller backing the Focus & Shield switch.
/// Strictly zero writes and zero prompts until the user flips the switch;
/// all `defaults` subprocess work runs off the main actor so the UI stays responsive.
@MainActor
public final class MenuBarHoverRuntime: ObservableObject {
    @Published public private(set) var isEnabled: Bool = false
    @Published public private(set) var permissionIssue: MenuBarHoverPermissionIssue? = nil
    @Published public private(set) var isBusy: Bool = false
    @Published public private(set) var desiredStatePendingPermission: Bool? = nil

    private let service: MenuBarHoverService
    private var mutationGeneration: UInt64 = 0

    public init(service: MenuBarHoverService = MenuBarHoverService()) {
        self.service = service
    }

    /// Reads current macOS state off the main actor without prompting or modifying any file.
    /// Returns the live system value when readable so `AppState` can keep persisted config in sync.
    @discardableResult
    public func refreshReadOnly(configuredEnabled: Bool) async -> Bool? {
        guard !isBusy else { return nil }
        let startGeneration = mutationGeneration
        MenuBarHoverAccess.restoreBookmark()
        let svc = self.service
        let result = await Task.detached(priority: .utility) {
            svc.readState()
        }.value

        // Discard stale read results if a write started or finished while the read was in flight.
        guard !isBusy && mutationGeneration == startGeneration else {
            return nil
        }

        switch result {
        case .value(let actual):
            isEnabled = actual
            permissionIssue = nil
            desiredStatePendingPermission = nil
            return actual
        case .notSet:
            isEnabled = false
            permissionIssue = nil
            desiredStatePendingPermission = nil
            return false
        case .permissionRequired:
            isEnabled = configuredEnabled
            permissionIssue = .needsScopedAccess
            if desiredStatePendingPermission == nil {
                desiredStatePendingPermission = configuredEnabled
            }
            return nil
        case .failed(let detail):
            isEnabled = configuredEnabled
            permissionIssue = .commandFailed(detail)
            return nil
        }
    }

    /// Applies `true` (`write -g ... -bool true`) or `false` (`delete -g ...` to restore macOS default).
    /// Automatically asks for scoped file access when macOS rejects the change due to missing permission.
    @discardableResult
    public func setEnabled(_ targetEnabled: Bool) async -> Bool {
        guard !isBusy else { return false }
        isBusy = true
        mutationGeneration &+= 1
        defer {
            mutationGeneration &+= 1
            isBusy = false
        }

        MenuBarHoverAccess.restoreBookmark()
        let firstAttempt = await runApplyOffMain(targetEnabled)

        switch firstAttempt {
        case .applied(let appliedEnabled):
            isEnabled = appliedEnabled
            permissionIssue = nil
            desiredStatePendingPermission = nil
            return true

        case .permissionRequired:
            desiredStatePendingPermission = targetEnabled
            let granted = MenuBarHoverAccess.requestScopedAccess()
            if !granted {
                permissionIssue = .needsScopedAccess
                return false
            }

            let secondAttempt = await runApplyOffMain(targetEnabled)
            return handleFinalAttempt(secondAttempt, fallbackTarget: targetEnabled)

        case .failed(let detail):
            desiredStatePendingPermission = targetEnabled
            permissionIssue = .commandFailed(detail)
            return false
        }
    }

    @discardableResult
    public func grantScopedAccessAndRetry(fallbackTarget: Bool) async -> Bool {
        let target = desiredStatePendingPermission ?? fallbackTarget
        desiredStatePendingPermission = target
        guard MenuBarHoverAccess.requestScopedAccess() else {
            permissionIssue = .needsScopedAccess
            return false
        }
        return await retryWithoutPrompt(targetEnabled: target)
    }

    @discardableResult
    public func retryPendingAction(fallbackTarget: Bool) async -> Bool {
        let target = desiredStatePendingPermission ?? fallbackTarget
        desiredStatePendingPermission = target
        return await retryWithoutPrompt(targetEnabled: target)
    }

    public func openPrivacySettings() {
        MenuBarHoverAccess.openFullDiskAccessSettings()
    }

    private func retryWithoutPrompt(targetEnabled: Bool) async -> Bool {
        guard !isBusy else { return false }
        isBusy = true
        mutationGeneration &+= 1
        defer {
            mutationGeneration &+= 1
            isBusy = false
        }

        MenuBarHoverAccess.restoreBookmark()
        let attempt = await runApplyOffMain(targetEnabled)
        return handleFinalAttempt(attempt, fallbackTarget: targetEnabled)
    }

    private func handleFinalAttempt(_ attempt: MenuBarHoverApplyResult, fallbackTarget: Bool) -> Bool {
        switch attempt {
        case .applied(let appliedEnabled):
            isEnabled = appliedEnabled
            permissionIssue = nil
            desiredStatePendingPermission = nil
            return true
        case .permissionRequired:
            desiredStatePendingPermission = fallbackTarget
            permissionIssue = .needsFullDiskAccess
            return false
        case .failed(let detail):
            desiredStatePendingPermission = fallbackTarget
            permissionIssue = .commandFailed(detail)
            return false
        }
    }

    private func runApplyOffMain(_ enabled: Bool) async -> MenuBarHoverApplyResult {
        let svc = self.service
        return await Task.detached(priority: .userInitiated) {
            enabled ? svc.enable() : svc.restoreDefault()
        }.value
    }
}
