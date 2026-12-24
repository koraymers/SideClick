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
}

public enum MenuBarHoverPermissionIssue: Equatable, Sendable {
    case needsScopedAccess
    case needsFullDiskAccess
}

/// Runs the exact macOS `defaults -container com.apple.MenuBar` commands without shell interpolation.
public struct MenuBarHoverService: Sendable {
    public static let containerIdentifier = "com.apple.MenuBar"
    public static let domainName = "com.apple.MenuBar"
    public static let preferenceKey = "MenuBarShowMenuItemsOnHover"

    public static let enableArguments: [String] = [
        "-container", containerIdentifier,
        "write", domainName, preferenceKey, "-bool", "true"
    ]
    public static let restoreDefaultArguments: [String] = [
        "-container", containerIdentifier,
        "delete", domainName, preferenceKey
    ]
    public static let readArguments: [String] = [
        "-container", containerIdentifier,
        "read", domainName, preferenceKey
    ]

    private let runner: MenuBarDefaultsRunner

    public init(runner: @escaping MenuBarDefaultsRunner = MenuBarHoverService.runLiveDefaults) {
        self.runner = runner
    }

    public func enable() -> MenuBarHoverApplyResult {
        let output = runner(Self.enableArguments)
        if output.exitCode == 0 {
            return .applied(enabled: true)
        }
        let message = Self.combinedMessage(output)
        if Self.isPermissionError(message) {
            return .permissionRequired(detail: message)
        }
        return .failed(detail: message)
    }

    public func restoreDefault() -> MenuBarHoverApplyResult {
        let output = runner(Self.restoreDefaultArguments)
        if output.exitCode == 0 {
            return .applied(enabled: false)
        }
        let message = Self.combinedMessage(output)
        if Self.isMissingKeyOrDomain(message) {
            return .applied(enabled: false)
        }
        if Self.isPermissionError(message) {
            return .permissionRequired(detail: message)
        }
        return .failed(detail: message)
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
        return .notSet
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

    /// Executes `/usr/bin/defaults` directly with bounded pipe reading.
    public static func runLiveDefaults(arguments: [String]) -> MenuBarDefaultsOutput {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/defaults")
        process.arguments = arguments

        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe

        do {
            try process.run()
        } catch {
            return MenuBarDefaultsOutput(exitCode: -1, stderr: error.localizedDescription)
        }

        let maxBytes = 65_536
        let outData = stdoutPipe.fileHandleForReading.readData(ofLength: maxBytes)
        let errData = stderrPipe.fileHandleForReading.readData(ofLength: maxBytes)
        process.waitUntilExit()

        let stdout = String(decoding: outData, as: UTF8.self)
        let stderr = String(decoding: errData, as: UTF8.self)
        return MenuBarDefaultsOutput(
            exitCode: process.terminationStatus,
            stdout: stdout,
            stderr: stderr
        )
    }
}

@MainActor
private final class MenuBarFolderPanelDelegate: NSObject, NSOpenSavePanelDelegate {
    let targetPath: String

    init(targetPath: String) {
        self.targetPath = targetPath
    }

    func panel(_ sender: Any, shouldEnable url: URL) -> Bool {
        url.standardizedFileURL.path == targetPath
    }
}

/// Manages Just-in-Time scoped access to `~/Library/Group Containers/com.apple.MenuBar/Library/Preferences`
/// with a security-scoped bookmark, plus a hardcoded System Settings deep link for Full Disk Access fallback.
public enum MenuBarHoverAccess {
    public static let preferencesDirectoryURL: URL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Group Containers/com.apple.MenuBar/Library/Preferences", isDirectory: true)
    public static let containerDirectoryURL: URL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Group Containers/com.apple.MenuBar", isDirectory: true)

    private static let bookmarkKey = "SideClick.MenuBarHover.bookmark"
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
        let target = preferencesDirectoryURL.standardizedFileURL
        let fm = FileManager.default
        let targetToPick = fm.fileExists(atPath: target.path) ? target : containerDirectoryURL.standardizedFileURL

        NSApp.activate(ignoringOtherApps: true)
        let fd = open(targetToPick.path, O_RDONLY)
        if fd >= 0 { close(fd) }

        let delegate = MenuBarFolderPanelDelegate(targetPath: targetToPick.path)
        let panel = NSOpenPanel()
        panel.delegate = delegate
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = false
        panel.showsHiddenFiles = true
        panel.prompt = MenuBarHoverStrings.text(.panelPrompt)
        panel.directoryURL = targetToPick
        panel.title = MenuBarHoverStrings.text(.cardTitle)
        panel.message = MenuBarHoverStrings.text(.permissionScopedBody)

        guard panel.runModal() == .OK,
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
        if url.startAccessingSecurityScopedResource() {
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
}

/// Observable runtime controller backing the Focus & Shield switch.
/// Strictly zero writes and zero prompts until the user flips the switch.
@MainActor
public final class MenuBarHoverRuntime: ObservableObject {
    @Published public private(set) var isEnabled: Bool = false
    @Published public private(set) var permissionIssue: MenuBarHoverPermissionIssue? = nil
    @Published public private(set) var isBusy: Bool = false
    @Published public private(set) var desiredStatePendingPermission: Bool = false

    private let service: MenuBarHoverService

    public init(service: MenuBarHoverService = MenuBarHoverService()) {
        self.service = service
    }

    /// Reads current macOS state without prompting or modifying any file.
    public func refreshReadOnly(configuredEnabled: Bool) {
        MenuBarHoverAccess.restoreBookmark()
        switch service.readState() {
        case .value(let actual):
            isEnabled = actual
            permissionIssue = nil
            desiredStatePendingPermission = false
        case .notSet:
            isEnabled = false
            permissionIssue = nil
            desiredStatePendingPermission = false
        case .permissionRequired:
            isEnabled = configuredEnabled
            permissionIssue = .needsScopedAccess
        }
    }

    /// Applies `true` (write `-bool true`) or `false` (delete key to restore macOS default).
    /// Automatically asks for scoped folder access when macOS rejects the change due to missing permission.
    @discardableResult
    public func setEnabled(_ targetEnabled: Bool) -> Bool {
        isBusy = true
        defer { isBusy = false }

        MenuBarHoverAccess.restoreBookmark()
        let firstAttempt = apply(targetEnabled)

        switch firstAttempt {
        case .applied(let appliedEnabled):
            isEnabled = appliedEnabled
            permissionIssue = nil
            desiredStatePendingPermission = false
            return true

        case .permissionRequired:
            desiredStatePendingPermission = targetEnabled
            let granted = MenuBarHoverAccess.requestScopedAccess()
            if !granted {
                permissionIssue = .needsScopedAccess
                return false
            }

            let secondAttempt = apply(targetEnabled)
            switch secondAttempt {
            case .applied(let appliedEnabled):
                isEnabled = appliedEnabled
                permissionIssue = nil
                desiredStatePendingPermission = false
                return true
            case .permissionRequired:
                permissionIssue = .needsFullDiskAccess
                return false
            case .failed:
                permissionIssue = .needsFullDiskAccess
                return false
            }

        case .failed:
            desiredStatePendingPermission = targetEnabled
            permissionIssue = .needsFullDiskAccess
            return false
        }
    }

    @discardableResult
    public func grantScopedAccessAndRetry() -> Bool {
        let target = desiredStatePendingPermission
        guard MenuBarHoverAccess.requestScopedAccess() else {
            permissionIssue = .needsScopedAccess
            return false
        }
        return retryWithoutPrompt(targetEnabled: target)
    }

    @discardableResult
    public func retryPendingAction() -> Bool {
        retryWithoutPrompt(targetEnabled: desiredStatePendingPermission)
    }

    public func openPrivacySettings() {
        MenuBarHoverAccess.openFullDiskAccessSettings()
    }

    private func retryWithoutPrompt(targetEnabled: Bool) -> Bool {
        isBusy = true
        defer { isBusy = false }

        MenuBarHoverAccess.restoreBookmark()
        switch apply(targetEnabled) {
        case .applied(let appliedEnabled):
            isEnabled = appliedEnabled
            permissionIssue = nil
            desiredStatePendingPermission = false
            return true
        case .permissionRequired:
            permissionIssue = .needsFullDiskAccess
            return false
        case .failed:
            permissionIssue = .needsFullDiskAccess
            return false
        }
    }

    private func apply(_ enabled: Bool) -> MenuBarHoverApplyResult {
        enabled ? service.enable() : service.restoreDefault()
    }
}
