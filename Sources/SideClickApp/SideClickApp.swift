import AppKit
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

    var body: some Scene {
        Window(L10n.text(.appName), id: SideClickWindowID.settings) {
            RootContentView()
                .environmentObject(appState)
                .tint(appState.config.theme.accentColor.swiftUIColor)
                .preferredColorScheme(appState.config.theme.preferredColorScheme)
                .background(FrostedWindowBackground(theme: appState.config.theme))
                .background(WindowCenteringView(usesFrostedGlass: appState.config.theme.surfaceStyle.usesFrostedBlur))
                .id(appState.languageRenderToken)
                .frame(minWidth: 800, minHeight: 560)
        }
        .defaultSize(width: 880, height: 610)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .appTermination) {
                Button(L10n.text(.quitApp)) {
                    appState.shutdownAndQuit()
                }
                .keyboardShortcut("q", modifiers: .command)
            }
        }

        Window(L10n.text(.monitorWindowTitle), id: SideClickWindowID.monitor) {
            MonitorView(isStandaloneWindow: true)
                .environmentObject(appState)
                .tint(appState.config.theme.accentColor.swiftUIColor)
                .preferredColorScheme(appState.config.theme.preferredColorScheme)
                .background(FrostedWindowBackground(theme: appState.config.theme))
                .background(WindowCenteringView(usesFrostedGlass: appState.config.theme.surfaceStyle.usesFrostedBlur))
                .id(appState.languageRenderToken)
                .frame(minWidth: 520, minHeight: 420)
        }
        .defaultSize(width: 600, height: 480)
        .windowResizability(.contentMinSize)

        MenuBarExtra {
            MenuBarView()
                .environmentObject(appState)
                .id(appState.languageRenderToken)
        } label: {
            Image(systemName: appState.menuBarIconName)
                .accessibilityLabel(L10n.text(.appName))
        }
        .menuBarExtraStyle(.menu)
    }
}

private struct RootContentView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if appState.showOnboarding {
                OnboardingView()
                    .transition(.opacity)
            } else {
                MainSettingsView()
                    .transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.22), value: appState.showOnboarding)
    }
}

final class SideClickAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        .terminateNow
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            for window in sender.windows where window.title == L10n.text(.appName) {
                window.center()
                window.makeKeyAndOrderFront(nil)
            }
        }
        sender.activate(ignoringOtherApps: true)
        return true
    }
}
