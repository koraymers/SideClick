import AppKit
import SideClickCore
import SwiftUI

struct MenuBarView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.openWindow) private var openWindow

    private var enabledMappings: [ButtonMapping] {
        appState.config.mappings.filter(\.isEnabled)
    }

    private var pauseMenuTitle: String {
        let base = appState.config.isPaused ? L10n.text(.menuResume) : L10n.text(.menuPause)
        if let hotkey = appState.config.pauseHotkey {
            return "\(base) (\(hotkey.displayTitle))"
        }
        return base
    }

    var body: some View {
        Text("\(L10n.text(.appName)) — \(appState.statusTitle)")
            .font(.headline)

        if let last = appState.lastTriggeredSummary {
            Text("\(L10n.text(.menuLastTriggered)): \(last)")
                .font(.caption)
        }

        Divider()

        if !appState.permissionStatus.minimumGranted {
            Button(L10n.text(.menuConfigurePermissions)) {
                appState.selectedTab = .permissions
                openSettingsWindow()
            }
        } else {
            Toggle(L10n.text(.menuSmoothScroll), isOn: Binding(
                get: { appState.config.scroll.smoothScrollEnabled },
                set: { value in
                    if appState.config.scroll.smoothScrollEnabled != value {
                        appState.toggleSmoothScroll()
                    }
                }
            ))

            Toggle(L10n.text(.menuReverseScroll), isOn: Binding(
                get: { appState.config.scroll.reverseScrollEnabled },
                set: { value in
                    if appState.config.scroll.reverseScrollEnabled != value {
                        appState.toggleReverseScroll()
                    }
                }
            ))

            if !enabledMappings.isEmpty {
                Divider()
                Menu(L10n.text(.menuActiveShortcutsHeader)) {
                    ForEach(enabledMappings) { mapping in
                        let badge = MouseButtonLabel.shortBadge(for: mapping.trigger.buttonNumber)
                        let descPart = mapping.note.isEmpty ? mapping.action.displayTitle : "\(mapping.note) (\(mapping.action.displayTitle))"
                        Button("\(badge) • \(descPart)") {
                            appState.selectedTab = .mappings
                            openSettingsWindow()
                        }
                    }
                }
            }

            Divider()

            if appState.config.radialLauncher.isEnabled {
                Button("\(L10n.text(.menuOpenAppWheel)) (\(appState.config.radialLauncher.trigger.displayTitle()))") {
                    appState.testOpenAppWheel()
                }
            }

            Button(pauseMenuTitle) {
                appState.togglePaused()
            }
            .keyboardShortcut("p")
        }

        Button(L10n.text(.menuOpenMonitor)) {
            openMonitorWindow()
        }
        .keyboardShortcut("m")

        Button(L10n.text(.menuOpenPreferences)) {
            appState.selectedTab = .mappings
            openSettingsWindow()
        }
        .keyboardShortcut(",")

        Divider()

        Button(L10n.text(.quitApp)) {
            appState.shutdownAndQuit()
        }
        .keyboardShortcut("q")
    }

    private func openSettingsWindow() {
        DockVisibilityController.showInDock()
        openWindow(id: SideClickWindowID.settings)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func openMonitorWindow() {
        DockVisibilityController.showInDock()
        openWindow(id: SideClickWindowID.monitor)
        NSApp.activate(ignoringOtherApps: true)
    }
}
