import AppKit
import PermissionFlow
import SideClickCore
import SwiftUI

public enum SideClickWindowID {
    public static let settings = "sideclick-settings"
    public static let monitor = "sideclick-monitor"
}

@main
struct SideClickApp: App {
    @NSApplicationDelegateAdaptor(SideClickAppDelegate.self) private var appDelegate
    @StateObject private var appState = AppState()

    init() {
        #if DEBUG
        StudioPreviewRenderer.runIfRequested()
        #endif
        CmdTabSkyLightBridge.shared.recoverNativeCommandTabAfterCrashIfNeeded()
        SideClickPermissionFlowBridge.registerOptionalStatusProviders()
    }

    var body: some Scene {
        Window(L10n.text(.appName), id: SideClickWindowID.settings) {
            RootContentView()
                .environmentObject(appState)
                .preferredColorScheme(appState.config.theme.preferredColorScheme)
                .background(FrostedWindowBackground(theme: appState.config.theme))
                .background(WindowCenteringView(usesFrostedGlass: appState.config.theme.surfaceStyle.usesFrostedBlur))
                .id(appState.languageRenderToken)
                .frame(minWidth: 880, minHeight: 600)
        }
        .defaultSize(width: 1040, height: 700)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(after: .appInfo) {
                CheckForUpdatesCommand(updates: appState.updates)
            }
            CommandGroup(replacing: .appTermination) {
                Button(L10n.text(.quitApp)) {
                    appState.shutdownAndQuit()
                }
                .keyboardShortcut("q", modifiers: .command)
            }
        }

        Window(L10n.text(.monitorWindowTitle), id: SideClickWindowID.monitor) {
            MonitorWindowRootView()
                .environmentObject(appState)
                .preferredColorScheme(appState.config.theme.preferredColorScheme)
                .background(FrostedWindowBackground(theme: appState.config.theme))
                .background(WindowCenteringView(usesFrostedGlass: appState.config.theme.surfaceStyle.usesFrostedBlur))
                .id(appState.languageRenderToken)
                .frame(minWidth: 520, minHeight: 420)
        }
        .defaultSize(width: 600, height: 480)
        .windowResizability(.contentMinSize)
    }
}

private struct CheckForUpdatesCommand: View {
    @ObservedObject var updates: UpdateCoordinator

    var body: some View {
        Button(L10n.text(.updateCheckButton)) { updates.checkManually() }
            .disabled(updates.isChecking)
    }
}

private struct MonitorWindowRootView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        MonitorView(isStandaloneWindow: true)
            .tint(appState.config.theme.accentColor.swiftUIColor(isDark: colorScheme == .dark))
    }
}

private struct RootContentView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.openWindow) private var openWindow
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if appState.showOnboarding {
                OnboardingView()
                    .transition(
                        reduceMotion
                            ? .opacity
                            : .asymmetric(
                                insertion: .opacity,
                                removal: .scale(scale: 0.98).combined(with: .opacity)
                            )
                    )
                    .zIndex(1)
            } else {
                MainSettingsView()
                    .transition(.opacity)
                    .zIndex(0)
            }
        }
        .tint(appState.config.theme.accentColor.swiftUIColor(isDark: colorScheme == .dark))
        .animation(
            SideClickTokens.Motion.resolve(SideClickTokens.Motion.gentle, reduceMotion: reduceMotion, opacityFallback: 0.15),
            value: appState.showOnboarding
        )
        .onAppear {
            appState.registerOpenWindowHandler { windowID in
                openWindow(id: windowID)
            }
            guard !appState.didHandleInitialLaunchVisibility else { return }
            appState.didHandleInitialLaunchVisibility = true
            // Kullanıcı "Başlangıçta tercihleri göster" seçeneğini kapattıysa ve izinler tamsa pencereyi sessizce gizle.
            if !appState.config.showPreferencesOnLaunch && !appState.showOnboarding {
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(60))
                    for window in NSApp.windows where DockVisibilityController.isMainAppWindow(window) {
                        window.close()
                    }
                    DockVisibilityController.hideFromDockIfNoWindowsVisible()
                }
            }
        }
    }
}

/// Pencere açıkken Dock ikonunu gösterir (.regular), tüm pencereler kapatıldığında Dock'tan gizleyip yalnızca menü çubuğunda çalıştırır (.accessory).
@MainActor
enum DockVisibilityController {
    static func isMainAppWindow(_ window: NSWindow) -> Bool {
        window.level == .normal &&
        window.styleMask.contains(.titled) &&
        window.styleMask.contains(.closable) &&
        !(window is NSPanel)
    }

    static func showInDock() {
        if NSApp.activationPolicy() != .regular {
            NSApp.setActivationPolicy(.regular)
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    static func hideFromDockIfNoWindowsVisible(excludingWindowNumber: Int? = nil) {
        let hasVisibleWindow = NSApp.windows.contains { win in
            if let excluded = excludingWindowNumber, win.windowNumber == excluded {
                return false
            }
            return isMainAppWindow(win) && (win.isVisible || win.isMiniaturized)
        }
        if !hasVisibleWindow {
            if NSApp.activationPolicy() != .accessory {
                NSApp.setActivationPolicy(.accessory)
            }
            NSApp.deactivate()
            NotificationCenter.default.post(name: .sideClickRefreshMenuBarIcon, object: nil)
        }
    }
}

extension Notification.Name {
    static let sideClickReopenSettingsRequested = Notification.Name("SideClick.reopenSettingsRequested")
    static let sideClickRefreshMenuBarIcon = Notification.Name("SideClick.refreshMenuBarIcon")
}

final class SideClickAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // İlk açılışta ana pencere açıldığı için Dock'ta görünür başla.
        DockVisibilityController.showInDock()

        let center = NotificationCenter.default
        center.addObserver(
            self,
            selector: #selector(handleWindowDidBecomeKey(_:)),
            name: NSWindow.didBecomeKeyNotification,
            object: nil
        )
        center.addObserver(
            self,
            selector: #selector(handleWindowWillClose(_:)),
            name: NSWindow.willCloseNotification,
            object: nil
        )
    }

    func applicationWillTerminate(_ notification: Notification) {
        CmdTabSkyLightBridge.shared.restoreNativeCommandTabIfNeeded()
        NotificationCenter.default.removeObserver(self)
    }

    @objc @MainActor
    private func handleWindowDidBecomeKey(_ notification: Notification) {
        guard let win = notification.object as? NSWindow,
              DockVisibilityController.isMainAppWindow(win) else {
            return
        }
        DockVisibilityController.showInDock()
    }

    @objc @MainActor
    private func handleWindowWillClose(_ notification: Notification) {
        guard let win = notification.object as? NSWindow,
              DockVisibilityController.isMainAppWindow(win) else {
            return
        }
        let closingNumber = win.windowNumber
        DockVisibilityController.hideFromDockIfNoWindowsVisible(excludingWindowNumber: closingNumber)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(80))
            DockVisibilityController.hideFromDockIfNoWindowsVisible()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        .terminateNow
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        DockVisibilityController.showInDock()
        if !flag {
            NotificationCenter.default.post(name: .sideClickReopenSettingsRequested, object: nil)
            for window in sender.windows where DockVisibilityController.isMainAppWindow(window) {
                window.center()
                window.makeKeyAndOrderFront(nil)
            }
        }
        sender.activate(ignoringOtherApps: true)
        return true
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        let wantsSettings = urls.contains { url in
            guard url.scheme?.lowercased() == "sideclick" else { return false }
            let host = url.host?.lowercased() ?? ""
            return host.isEmpty || host == "settings"
        }
        guard wantsSettings else { return }
        DockVisibilityController.showInDock()
        NotificationCenter.default.post(name: .sideClickReopenSettingsRequested, object: nil)
        for window in application.windows where DockVisibilityController.isMainAppWindow(window) {
            window.makeKeyAndOrderFront(nil)
        }
        application.activate(ignoringOtherApps: true)
    }
}
