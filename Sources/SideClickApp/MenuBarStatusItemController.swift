import AppKit
import Combine
import SideClickCore
import SwiftUI

/// macOS 27+ üzerinde SwiftUI `MenuBarExtra(isInserted:)` kaynaklı `AppGraph` sonsuz döngüsüne girmeden
/// native AppKit `NSStatusItem` + `NSPopover` (Quick Console) ile menü çubuğu ikonunu %0 boşta CPU ile yönetir.
@MainActor
public final class MenuBarStatusItemController: NSObject, NSMenuDelegate, NSPopoverDelegate {
    private var statusItem: NSStatusItem?
    private let menu: NSMenu
    private let popover: NSPopover
    private weak var appState: AppState?
    private var cancellables: Set<AnyCancellable> = []
    private nonisolated(unsafe) var lifecycleObservers: [NSObjectProtocol] = []
    private var lastPopoverCloseUptime: TimeInterval = 0

    public override init() {
        self.menu = NSMenu()
        self.popover = NSPopover()
        super.init()
        self.menu.delegate = self
        self.popover.behavior = .transient
        self.popover.animates = true
        self.popover.delegate = self

        let center = NotificationCenter.default
        for name in [NSApplication.didFinishLaunchingNotification, Notification.Name.sideClickRefreshMenuBarIcon] {
            let obs = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.updateButtonAppearance()
                }
            }
            lifecycleObservers.append(obs)
        }
    }

    deinit {
        for obs in lifecycleObservers {
            NotificationCenter.default.removeObserver(obs)
        }
    }

    public func attach(to appState: AppState) {
        self.appState = appState
        cancellables.removeAll()
        popover.contentViewController = nil

        // @Published willSet aşamasında yayın yaptığı için `appState.config`'i tekrar okumak yerine
        // doğrudan yayıncının gönderdiği güncel değerleri kullanıyoruz.
        let appearanceState = appState.$config
            .map { (cfg: AppConfig) -> [Bool] in [cfg.hideMenuBarIcon, cfg.isPaused] }
            .removeDuplicates()

        Publishers.CombineLatest4(appearanceState, appState.$permissionStatus, appState.$tapState, appState.$tapHealthStatus)
            .sink { [weak self] flags, permissionStatus, tapState, tapHealthStatus in
                self?.applyAppearance(
                    hideMenuBarIcon: flags[0],
                    isPaused: flags[1],
                    permissionStatus: permissionStatus,
                    tapState: tapState,
                    tapHealthStatus: tapHealthStatus
                )
            }
            .store(in: &cancellables)

        applyAppearance(
            hideMenuBarIcon: appState.config.hideMenuBarIcon,
            isPaused: appState.config.isPaused,
            permissionStatus: appState.permissionStatus,
            tapState: appState.tapState,
            tapHealthStatus: appState.tapHealthStatus
        )
    }

    private func makePopoverContentViewController(appState: AppState) -> NSHostingController<AnyView> {
        let popoverRoot = MenuBarConsolePopoverView(
            onOpenSystemTools: { [weak self, weak appState] in
                self?.closePopover()
                appState?.selectedWorkspace = .macConsole
                appState?.openSettingsWindow()
            },
            onOpenSettings: { [weak self, weak appState] in
                self?.closePopover()
                appState?.selectedWorkspace = .settings
                appState?.openSettingsWindow()
            },
            onShowClassicMenu: { [weak self] in
                self?.closePopover()
                Task { @MainActor [weak self] in
                    try? await Task.sleep(nanoseconds: 80_000_000)
                    self?.showClassicMenu()
                }
            },
            onClosePopover: { [weak self] in
                self?.closePopover()
            }
        )
        .environmentObject(appState)
        return NSHostingController(rootView: AnyView(popoverRoot))
    }

    public func updateButtonAppearance() {
        guard let appState else { return }
        applyAppearance(
            hideMenuBarIcon: appState.config.hideMenuBarIcon,
            isPaused: appState.config.isPaused,
            permissionStatus: appState.permissionStatus,
            tapState: appState.tapState,
            tapHealthStatus: appState.tapHealthStatus
        )
    }

    private static let statusItemAutosaveName = "SideClick.MenuBarStatusItem"

    private func applyAppearance(
        hideMenuBarIcon: Bool,
        isPaused: Bool,
        permissionStatus: PermissionStatus,
        tapState: EventTapState,
        tapHealthStatus: TapHealthStatus
    ) {
        let shouldBeVisible = !hideMenuBarIcon
        guard shouldBeVisible else {
            closePopover()
            if let existing = statusItem {
                NSStatusBar.system.removeStatusItem(existing)
                statusItem = nil
            }
            return
        }

        let item: NSStatusItem
        if let existing = statusItem {
            if !existing.isVisible {
                clearStaleStatusItemVisibilityDefaults()
                existing.isVisible = true
            }
            item = existing
        } else {
            // macOS 26/27 ControlCenter, eski `NSStatusItem VisibleCC Item-0 = 0` değerini UserDefaults'ta
            // önbellekleyip yeni oluşturulan ikonu bile gizli tutabiliyor; oluşturmadan önce temizle.
            clearStaleStatusItemVisibilityDefaults()
            let created = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            created.autosaveName = Self.statusItemAutosaveName
            created.behavior = []
            created.menu = nil
            if let button = created.button {
                button.target = self
                button.action = #selector(statusItemButtonClicked(_:))
                button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            }
            created.isVisible = true
            statusItem = created
            item = created
        }

        if let button = item.button {
            let symbolName: String
            let stateText: String
            if !permissionStatus.minimumGranted || tapHealthStatus.requiresAttention {
                symbolName = "exclamationmark.triangle"
                stateText = L10n.text(.permissionRequired)
            } else if isPaused || tapState != .running {
                symbolName = "computermouse"
                stateText = L10n.text(.paused)
            } else {
                symbolName = "computermouse.fill"
                stateText = L10n.text(.active)
            }
            let fullDescription = "\(L10n.text(.appName)) — \(stateText)"
            let image: NSImage?
            if permissionStatus.minimumGranted && !tapHealthStatus.requiresAttention && !isPaused && tapState == .running,
               let customIcon = Bundle.main.image(forResource: NSImage.Name("MenuBarIcon"))?.copy() as? NSImage {
                customIcon.size = NSSize(width: 18, height: 18)
                customIcon.isTemplate = true
                image = customIcon
            } else {
                let symbolConfig = NSImage.SymbolConfiguration(pointSize: 14, weight: .medium)
                let baseImage = NSImage(
                    systemSymbolName: symbolName,
                    accessibilityDescription: fullDescription
                ) ?? NSImage(
                    systemSymbolName: "cursorarrow.click.2",
                    accessibilityDescription: fullDescription
                )
                image = baseImage?.withSymbolConfiguration(symbolConfig) ?? baseImage
                image?.isTemplate = true
            }
            button.image = image
            button.title = image == nil ? L10n.text(.appName) : ""
            button.toolTip = fullDescription
            button.setAccessibilityLabel(fullDescription)
        }
    }

    private func clearStaleStatusItemVisibilityDefaults() {
        let defaults = UserDefaults.standard
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix("NSStatusItem Visible") {
            defaults.removeObject(forKey: key)
        }
    }

    public func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        guard let appState else { return }

        // Başlık & durum
        let headerItem = NSMenuItem(
            title: "\(L10n.text(.appName)) — \(appState.statusTitle)",
            action: nil,
            keyEquivalent: ""
        )
        headerItem.isEnabled = false
        menu.addItem(headerItem)

        if let last = appState.lastTriggeredSummary {
            let lastItem = NSMenuItem(
                title: "\(L10n.text(.menuLastTriggered)): \(last)",
                action: nil,
                keyEquivalent: ""
            )
            lastItem.isEnabled = false
            menu.addItem(lastItem)
        }

        if appState.tapHealthStatus.requiresAttention {
            let alertItem = makeItem(
                title: CoreResilienceStrings.text(.whatHappenedLabel),
                action: #selector(showTapHealthExplanationAction)
            )
            let warningImage = NSImage(
                systemSymbolName: "exclamationmark.triangle",
                accessibilityDescription: CoreResilienceStrings.text(.whatHappenedLabel)
            )
            warningImage?.isTemplate = true
            alertItem.image = warningImage
            menu.addItem(alertItem)
        }

        menu.addItem(.separator())

        if !appState.permissionStatus.minimumGranted {
            let permItem = makeItem(
                title: L10n.text(.menuConfigurePermissions),
                action: #selector(openPermissionsAction)
            )
            menu.addItem(permItem)
        } else {
            let smoothItem = makeItem(
                title: L10n.text(.menuSmoothScroll),
                action: #selector(toggleSmoothScrollAction)
            )
            smoothItem.state = appState.config.scroll.smoothScrollEnabled ? .on : .off
            menu.addItem(smoothItem)

            let reverseItem = makeItem(
                title: L10n.text(.menuReverseScroll),
                action: #selector(toggleReverseScrollAction)
            )
            reverseItem.state = appState.config.scroll.reverseScrollEnabled ? .on : .off
            menu.addItem(reverseItem)

            let enabledMappings = appState.config.mappings.filter(\.isEnabled)
            if !enabledMappings.isEmpty {
                menu.addItem(.separator())
                let subItem = NSMenuItem(title: L10n.text(.menuActiveShortcutsHeader), action: nil, keyEquivalent: "")
                let subMenu = NSMenu()
                for mapping in enabledMappings {
                    let badge = MouseButtonLabel.shortBadge(for: mapping.trigger.buttonNumber)
                    let desc = mapping.note.isEmpty
                        ? mapping.action.displayTitle
                        : "\(mapping.note) (\(mapping.action.displayTitle))"
                    subMenu.addItem(makeItem(title: "\(badge) • \(desc)", action: #selector(openMappingsAction)))
                }
                subItem.submenu = subMenu
                menu.addItem(subItem)
            }

            if appState.config.windowManager.isEnabled && !appState.config.isPaused {
                let wmRoot = NSMenuItem(
                    title: WindowManagerStrings.text(.menuSubmenuTitle),
                    action: nil,
                    keyEquivalent: ""
                )
                let wmMenu = NSMenu()
                let wmCfg = appState.config.windowManager
                for action in WindowManagerAction.menuBarQuickActions {
                    if action.tier == .extra && !wmCfg.showExtraInMenu { continue }
                    let baseTitle = WindowManagerStrings.actionTitle(action)
                    let fullTitle: String
                    if let combo = wmCfg.shortcuts[action] {
                        fullTitle = "\(baseTitle)  \(combo.displayTitle)"
                    } else {
                        fullTitle = baseTitle
                    }
                    let item = makeItem(title: fullTitle, action: #selector(windowManagerActionClicked(_:)))
                    item.representedObject = action.rawValue
                    wmMenu.addItem(item)
                }

                if wmCfg.todoModeEnabled {
                    wmMenu.addItem(.separator())
                    wmMenu.addItem(makeItem(title: WindowManagerStrings.text(.menuTodoToggle), action: #selector(windowManagerTodoToggleClicked)))
                    wmMenu.addItem(makeItem(title: WindowManagerStrings.text(.menuTodoReflow), action: #selector(windowManagerTodoReflowClicked)))
                    let frontApp = appState.frontmostApp
                    if let bid = frontApp.bundleIdentifier, !bid.isEmpty, bid != Bundle.main.bundleIdentifier {
                        let setTodo = makeItem(
                            title: WindowManagerStrings.setTodoAppMenuLabel(frontApp.appName),
                            action: #selector(windowManagerSetTodoAppClicked)
                        )
                        wmMenu.addItem(setTodo)
                    }
                }

                let frontApp = appState.frontmostApp
                if let bid = frontApp.bundleIdentifier, !bid.isEmpty, bid != Bundle.main.bundleIdentifier {
                    wmMenu.addItem(.separator())
                    let ignored = appState.windowManagerRuntime.isAppIgnored(bid)
                    let ignItem = makeItem(
                        title: WindowManagerStrings.ignoreAppMenuLabel(frontApp.appName, isIgnored: ignored),
                        action: #selector(windowManagerToggleIgnoreAppClicked)
                    )
                    ignItem.state = ignored ? .on : .off
                    wmMenu.addItem(ignItem)
                }

                wmRoot.submenu = wmMenu
                menu.addItem(wmRoot)
            }

            menu.addItem(.separator())

            let pauseBase = appState.config.isPaused ? L10n.text(.menuResume) : L10n.text(.menuPause)
            let pauseTitle: String
            if let hotkey = appState.config.pauseHotkey {
                pauseTitle = "\(pauseBase) (\(hotkey.displayTitle))"
            } else {
                pauseTitle = pauseBase
            }
            menu.addItem(makeItem(title: pauseTitle, action: #selector(togglePausedAction), keyEquivalent: "p"))
        }

        menu.addItem(makeItem(title: L10n.text(.menuOpenPreferences), action: #selector(openMappingsAction), keyEquivalent: ","))

        let frontApp = appState.frontmostApp
        if let frontBid = frontApp.bundleIdentifier, !frontBid.isEmpty, frontBid != Bundle.main.bundleIdentifier {
            let customizeTitle = AppRulesStrings.customizeForApp(frontApp.appName)
            menu.addItem(makeItem(title: customizeTitle, action: #selector(customizeFrontmostAppAction)))
        }

        menu.addItem(.separator())
        menu.addItem(makeItem(title: L10n.text(.quitApp), action: #selector(quitAppAction), keyEquivalent: "q"))
    }

    private func makeItem(title: String, action: Selector, keyEquivalent: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: keyEquivalent)
        item.target = self
        return item
    }

    @objc private func statusItemButtonClicked(_ sender: NSStatusBarButton) {
        guard let appState else { return }
        let isRightClick = NSApp.currentEvent?.type == .rightMouseUp
            || (NSApp.currentEvent?.modifierFlags.contains(.control) == true)

        if isRightClick {
            if appState.config.menuBarRightClickAction != .off {
                switch appState.config.menuBarRightClickAction {
                case .off:
                    break
                case .toggleGlobalPause:
                    appState.togglePaused()
                case .toggleReverseScroll:
                    appState.toggleReverseScroll()
                case .openMouseTest:
                    appState.openMonitorWindow()
                }
                return
            }
            closePopover()
            showClassicMenu()
            return
        }

        if popover.isShown {
            closePopover()
        } else if ProcessInfo.processInfo.systemUptime - lastPopoverCloseUptime >= 0.2 {
            if popover.contentViewController == nil {
                popover.contentViewController = makePopoverContentViewController(appState: appState)
            }
            appState.macConsoleRuntime.beginObserving()
            popover.show(relativeTo: sender.bounds, of: sender, preferredEdge: .minY)
        }
    }

    public func closePopover() {
        if popover.isShown {
            popover.performClose(nil)
        }
    }

    public func popoverDidClose(_ notification: Notification) {
        lastPopoverCloseUptime = ProcessInfo.processInfo.systemUptime
        appState?.mirrorCameraController.stop(from: .popover)
        appState?.macConsoleRuntime.endObserving()
        popover.contentViewController = nil
    }

    private func showClassicMenu() {
        guard let statusItem else { return }
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func customizeFrontmostAppAction() {
        appState?.openCustomizeForFrontmostApp()
    }

    @objc private func openPermissionsAction() {
        appState?.selectedWorkspace = .settings
        appState?.openSettingsWindow()
    }

    @objc private func openMappingsAction() {
        appState?.selectedWorkspace = .buttons
        appState?.openSettingsWindow()
    }

    @objc private func toggleSmoothScrollAction() {
        appState?.toggleSmoothScroll()
    }

    @objc private func toggleReverseScrollAction() {
        appState?.toggleReverseScroll()
    }

    @objc private func togglePausedAction() {
        appState?.togglePaused()
    }

    @objc private func showTapHealthExplanationAction() {
        guard let appState else { return }
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = CoreResilienceStrings.statusTitle(for: appState.tapHealthStatus)
        alert.informativeText = CoreResilienceStrings.whatHappenedDetail(for: appState.tapHealthStatus)
        alert.addButton(withTitle: CoreResilienceStrings.text(.recoveryActionRetry))
        alert.addButton(withTitle: CoreResilienceStrings.text(.recoveryActionOpenPermissions))
        alert.addButton(withTitle: L10n.text(.close))
        NSApp.activate(ignoringOtherApps: true)
        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            appState.refreshPermissions()
        } else if response == .alertSecondButtonReturn {
            appState.selectedWorkspace = .settings
            appState.openSettingsWindow()
        }
    }

    @objc private func quitAppAction() {
        appState?.shutdownAndQuit()
    }

    @objc private func windowManagerActionClicked(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let action = WindowManagerAction(rawValue: raw) else { return }
        appState?.windowManagerRuntime.perform(action: action, useCursorWindow: false, fromKeyboard: false)
    }

    @objc private func windowManagerTodoToggleClicked() {
        appState?.windowManagerRuntime.toggleTodoMode()
    }

    @objc private func windowManagerTodoReflowClicked() {
        appState?.windowManagerRuntime.reflowTodoMode()
    }

    @objc private func windowManagerSetTodoAppClicked() {
        guard let appState else { return }
        let front = appState.frontmostApp
        guard let bid = front.bundleIdentifier, !bid.isEmpty else { return }
        appState.updateWindowManagerConfig { wm in
            wm.todoAppBundleID = bid
            wm.todoAppName = front.appName
        }
    }

    @objc private func windowManagerToggleIgnoreAppClicked() {
        guard let appState,
              let bid = appState.frontmostApp.bundleIdentifier,
              !bid.isEmpty else { return }
        appState.toggleWindowManagerIgnoredApp(bundleID: bid)
    }
}
