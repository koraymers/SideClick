#if DEBUG
import AppKit
import PermissionFlow
import PermissionFlowStatusStore
import SideClickCore
import SwiftUI

/// Strictly DEBUG-only offscreen NSWindow snapshot renderer so we can visually inspect real
/// macOS SwiftUI Light & Dark screens (including ScrollView, Toggle, Slider, Menu, TextField)
/// BEFORE producing any DMG installer. Completely compiled out of Release builds.
@MainActor
enum StudioPreviewRenderer {
    static func runIfRequested() {
        let args = CommandLine.arguments
        guard let flagIdx = args.firstIndex(of: "--render-studio-previews"),
              flagIdx + 1 < args.count else {
            return
        }
        let outDir = URL(fileURLWithPath: args[flagIdx + 1])
        try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

        _ = NSApplication.shared
        NSApp.setActivationPolicy(.accessory)

        let state = AppState()
        state.config.theme.accentColor = .purple
        state.config.theme.languageOverride = .english
        state.config.theme.surfaceStyle = .classicSystem
        AppLanguage.setOverride(.english)
        state.config.appButtonProfiles = [
            AppButtonProfile(bundleIdentifier: "com.google.Chrome", displayName: "Chrome"),
            AppButtonProfile(bundleIdentifier: "com.figma.Desktop", displayName: "Figma")
        ]
        state.config.exceptions.apps = [
            AppException(bundleIdentifier: "com.figma.Desktop", appName: "Figma"),
            AppException(bundleIdentifier: "com.apple.Terminal", appName: "Terminal")
        ]
        state.config.macros.macros = MacroDefinition.starterTemplates()
        let permStore = PermissionFlowStatusStore(panes: [.accessibility, .inputMonitoring])

        let window = NSWindow(
            contentRect: NSRect(x: -4000, y: -4000, width: 1040, height: 700),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.isOpaque = true

        func render(_ name: String, scheme: ColorScheme, view: AnyView) {
            let appearanceName: NSAppearance.Name = (scheme == .dark) ? .darkAqua : .aqua
            window.appearance = NSAppearance(named: appearanceName)
            let wrapped = view
                .environment(\.colorScheme, scheme)
                .frame(width: 1040, height: 700)
            let host = NSHostingView(rootView: wrapped)
            host.appearance = NSAppearance(named: appearanceName)
            host.frame = NSRect(x: 0, y: 0, width: 1040, height: 700)
            window.contentView = host
            window.setContentSize(NSSize(width: 1040, height: 700))
            window.orderFrontRegardless()

            // Pump RunLoop briefly so SwiftUI lays out ScrollView / Canvas / controls
            RunLoop.main.run(until: Date().addingTimeInterval(0.18))
            host.layoutSubtreeIfNeeded()
            host.displayIfNeeded()

            guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else {
                fputs("FAILED bitmapImageRep for \(name)\n", stderr)
                return
            }
            host.cacheDisplay(in: host.bounds, to: rep)
            if let png = rep.representation(using: .png, properties: [:]) {
                let url = outDir.appendingPathComponent("\(name).png")
                try? png.write(to: url)
                print("Rendered \(url.lastPathComponent) (\(rep.pixelsWide)x\(rep.pixelsHigh))")
            }
        }

        let onlyTextBar = args.contains("--only-text-bar")
        for scheme in [ColorScheme.light, ColorScheme.dark] {
            let suffix = (scheme == .dark) ? "dark" : "light"
            state.config.theme.surfaceStyle = (scheme == .dark) ? .frostedDark : .frostedLight

            if onlyTextBar {
                state.config.textBar.isEnabled = true
                state.selectedWorkspace = .textBar
                render("11_text_bar_\(suffix)", scheme: scheme, view: AnyView(MainSettingsView().environmentObject(state)))
                continue
            }

            state.selectedWorkspace = .buttons
            render("01_buttons_hero_\(suffix)", scheme: scheme, view: AnyView(MainSettingsView().environmentObject(state)))

            render("02_buttons_popover_\(suffix)", scheme: scheme, view: AnyView(
                MappingsListView(initialSelectedButton: 3)
                    .environmentObject(state)
                    .background(scheme == .dark ? Color(red: 0x11/255, green: 0x12/255, blue: 0x16/255) : Color(red: 0xF4/255, green: 0xF5/255, blue: 0xF8/255))
            ))

            render("03_buttons_drawer_\(suffix)", scheme: scheme, view: AnyView(
                MappingsListView(initialAppDrawerOpen: true)
                    .environmentObject(state)
                    .background(scheme == .dark ? Color(red: 0x11/255, green: 0x12/255, blue: 0x16/255) : Color(red: 0xF4/255, green: 0xF5/255, blue: 0xF8/255))
            ))

            state.selectedWorkspace = .pointAndScroll
            render("04_point_and_scroll_\(suffix)", scheme: scheme, view: AnyView(MainSettingsView().environmentObject(state)))

            state.selectedWorkspace = .appWheel
            render("05_app_wheel_\(suffix)", scheme: scheme, view: AnyView(MainSettingsView().environmentObject(state)))

            state.selectedWorkspace = .automations
            state.automationsSubtab = .gestures
            render("06_automations_\(suffix)", scheme: scheme, view: AnyView(MainSettingsView().environmentObject(state)))

            state.selectedWorkspace = .focusAndShield
            render("07_focus_and_shield_\(suffix)", scheme: scheme, view: AnyView(MainSettingsView().environmentObject(state)))

            state.macConsoleRuntime.seedPreviewSample()
            state.selectedWorkspace = .macConsole
            render("10_mac_console_\(suffix)", scheme: scheme, view: AnyView(MainSettingsView().environmentObject(state)))

            state.config.textBar.isEnabled = true
            state.selectedWorkspace = .textBar
            render("11_text_bar_\(suffix)", scheme: scheme, view: AnyView(MainSettingsView().environmentObject(state)))

            state.selectedWorkspace = .settings
            render("08_settings_\(suffix)", scheme: scheme, view: AnyView(MainSettingsView().environmentObject(state)))

            render("09_onboarding_\(suffix)", scheme: scheme, view: AnyView(
                OnboardingView()
                    .environmentObject(state)
                    .environmentObject(permStore)
            ))
        }

        window.orderOut(nil)
        exit(0)
    }
}
#endif
