import AppKit
import PermissionFlow
import PermissionFlowInputMonitoringStatus
import PermissionFlowStatusStore
import SideClickCore
import SystemSettingsKit

/// Bridges SideClick's least-privilege permission requests to `PermissionFlow` (floating guidance
/// panel including macOS 27.3+ "System & App Protection Override" picker support) and
/// `SystemSettingsKit` typed privacy destinations.
///
/// Only the permissions SideClick actually needs are exposed here:
/// - `.accessibility` (required minimum)
/// - `.inputMonitoring` (external mouse button detection)
/// - Files & Folders (`~/Downloads` Just-in-Time)
/// - Automation (Just-in-Time macro/app actions)
@MainActor
public final class SideClickPermissionFlowBridge {
    public static let shared = SideClickPermissionFlowBridge()

    private static var didRegisterOptionalProviders = false

    private var controller: PermissionFlowController?
    private var configuredLocale: String?

    private init() {}

    /// Registers optional `PermissionFlow` status detection providers needed by SideClick.
    /// Intentionally excludes Camera, Microphone, Bluetooth, Media, and Screen Recording.
    public static func registerOptionalStatusProviders() {
        guard !didRegisterOptionalProviders else { return }
        didRegisterOptionalProviders = true
        PermissionFlowInputMonitoringStatus.register()
    }

    private func activeController(localeIdentifier: String?) -> PermissionFlowController {
        let normalizedLocale = localeIdentifier?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let controller, configuredLocale == normalizedLocale {
            return controller
        }
        let config = PermissionFlowConfiguration(
            requiredAppURLs: [Bundle.main.bundleURL],
            promptForAccessibilityTrust: false,
            localeIdentifier: normalizedLocale?.isEmpty == false ? normalizedLocale : nil
        )
        let created = PermissionFlow.makeController(configuration: config)
        self.controller = created
        self.configuredLocale = normalizedLocale
        return created
    }

    /// Triggers the macOS Accessibility prompt and launches `PermissionFlow`'s floating guide.
    public func requestAccessibility(
        localeIdentifier: String? = AppLanguage.current.rawValue,
        sourceFrame: CGRect? = nil
    ) {
        PermissionManager.promptForMinimumAccessibility()
        openAccessibilitySettings(localeIdentifier: localeIdentifier, sourceFrame: sourceFrame)
    }

    /// Opens Privacy & Security > Accessibility with `PermissionFlow`'s floating guide.
    public func openAccessibilitySettings(
        localeIdentifier: String? = AppLanguage.current.rawValue,
        sourceFrame: CGRect? = nil
    ) {
        activeController(localeIdentifier: localeIdentifier).authorize(
            pane: .accessibility,
            suggestedAppURLs: [Bundle.main.bundleURL],
            sourceFrameInScreen: sourceFrame ?? Self.cursorSourceFrame()
        )
    }

    /// Triggers the macOS Input Monitoring prompt and launches `PermissionFlow`'s floating guide.
    public func requestInputMonitoring(
        localeIdentifier: String? = AppLanguage.current.rawValue,
        sourceFrame: CGRect? = nil
    ) {
        PermissionManager.promptForInputMonitoring()
        openInputMonitoringSettings(localeIdentifier: localeIdentifier, sourceFrame: sourceFrame)
    }

    /// Opens Privacy & Security > Input Monitoring with `PermissionFlow`'s floating guide.
    public func openInputMonitoringSettings(
        localeIdentifier: String? = AppLanguage.current.rawValue,
        sourceFrame: CGRect? = nil
    ) {
        activeController(localeIdentifier: localeIdentifier).authorize(
            pane: .inputMonitoring,
            suggestedAppURLs: [Bundle.main.bundleURL],
            sourceFrameInScreen: sourceFrame ?? Self.cursorSourceFrame()
        )
    }

    /// Opens Privacy & Security > Files & Folders via `SystemSettingsKit`.
    @discardableResult
    public func openFilesAndFoldersSettings() -> Bool {
        SystemSettings.open(.privacy(anchor: .privacyFilesAndFolders))
    }

    /// Opens Privacy & Security > Automation via `SystemSettingsKit`.
    @discardableResult
    public func openAutomationSettings() -> Bool {
        SystemSettings.open(.privacy(anchor: .privacyAutomation))
    }

    /// Triggers the macOS Screen Recording prompt (Just-in-Time for Cmd+Tab previews) and opens the floating guide.
    public func requestScreenRecording(
        localeIdentifier: String? = AppLanguage.current.rawValue,
        sourceFrame: CGRect? = nil
    ) {
        CGRequestScreenCaptureAccess()
        openScreenRecordingSettings(localeIdentifier: localeIdentifier, sourceFrame: sourceFrame)
    }

    /// Opens Privacy & Security > Screen Recording with `PermissionFlow`'s floating guide.
    public func openScreenRecordingSettings(
        localeIdentifier: String? = AppLanguage.current.rawValue,
        sourceFrame: CGRect? = nil
    ) {
        activeController(localeIdentifier: localeIdentifier).authorize(
            pane: .screenRecording,
            suggestedAppURLs: [Bundle.main.bundleURL],
            sourceFrameInScreen: sourceFrame ?? Self.cursorSourceFrame()
        )
    }

    private static func cursorSourceFrame() -> CGRect {
        let mouse = NSEvent.mouseLocation
        return CGRect(x: mouse.x - 16, y: mouse.y - 16, width: 32, height: 32)
    }
}
