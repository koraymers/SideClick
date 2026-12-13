import AppKit
import Combine
import SideClickCore
import SwiftUI

/// macOS 27+ üzerinde SwiftUI `MenuBarExtra(isInserted:)` kaynaklı `AppGraph` sonsuz döngüsüne girmeden
/// native AppKit `NSStatusItem` ile menü çubuğu ikonunu ve açılır menüsünü %0 boşta CPU ile yönetir.
@MainActor
public final class MenuBarStatusItemController: NSObject, NSMenuDelegate {
    private let statusItem: NSStatusItem
    private let menu: NSMenu
    private weak var appState: AppState?
    private var cancellables: Set<AnyCancellable> = []

    public override init() {
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.menu = NSMenu()
        super.init()
        self.menu.delegate = self
        self.statusItem.menu = self.menu
    }

    public func attach(to appState: AppState) {
        self.appState = appState
        cancellables.removeAll()

        // @Published willSet aşamasında yayın yaptığı için `appState.config`'i tekrar okumak yerine
        // doğrudan yayıncının gönderdiği güncel değerleri kullanıyoruz.
        Publishers.CombineLatest3(appState.$config, appState.$permissionStatus, appState.$tapState)
            .sink { [weak self] config, permissionStatus, tapState in
                self?.applyAppearance(
                    config: config,
                    permissionStatus: permissionStatus,
                    tapState: tapState
                )
            }
            .store(in: &cancellables)

        applyAppearance(
            config: appState.config,
            permissionStatus: appState.permissionStatus,
            tapState: appState.tapState
        )
    }

    public func updateButtonAppearance() {
        guard let appState else { return }
        applyAppearance(
            config: appState.config,
            permissionStatus: appState.permissionStatus,
            tapState: appState.tapState
        )
    }

    private func applyAppearance(
        config: AppConfig,
        permissionStatus: PermissionStatus,
        tapState: EventTapState
    ) {
        let shouldBeVisible = !config.hideMenuBarIcon
        if statusItem.isVisible != shouldBeVisible {
            statusItem.isVisible = shouldBeVisible
        }

        if let button = statusItem.button {
            let symbolName: String
            if !permissionStatus.minimumGranted {
                symbolName = "exclamationmark.triangle"
            } else if config.isPaused || tapState != .running {
                symbolName = "computermouse"
            } else {
                symbolName = "computermouse.fill"
            }
            let image = NSImage(
                systemSymbolName: symbolName,
                accessibilityDescription: L10n.text(.appName)
            )
            image?.isTemplate = true
            button.image = image
            button.toolTip = L10n.text(.appName)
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

            menu.addItem(.separator())

            if appState.config.radialLauncher.isEnabled {
                let wheelTitle = "\(L10n.text(.menuOpenAppWheel)) (\(appState.config.radialLauncher.trigger.displayTitle()))"
                menu.addItem(makeItem(title: wheelTitle, action: #selector(openAppWheelAction)))
            }

            let pauseBase = appState.config.isPaused ? L10n.text(.menuResume) : L10n.text(.menuPause)
            let pauseTitle: String
            if let hotkey = appState.config.pauseHotkey {
                pauseTitle = "\(pauseBase) (\(hotkey.displayTitle))"
            } else {
                pauseTitle = pauseBase
            }
            menu.addItem(makeItem(title: pauseTitle, action: #selector(togglePausedAction), keyEquivalent: "p"))
        }

        menu.addItem(makeItem(title: L10n.text(.menuOpenMonitor), action: #selector(openMonitorAction), keyEquivalent: "m"))
        menu.addItem(makeItem(title: L10n.text(.menuOpenPreferences), action: #selector(openMappingsAction), keyEquivalent: ","))

        menu.addItem(.separator())
        menu.addItem(makeItem(title: L10n.text(.quitApp), action: #selector(quitAppAction), keyEquivalent: "q"))
    }

    private func makeItem(title: String, action: Selector, keyEquivalent: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: keyEquivalent)
        item.target = self
        return item
    }

    @objc private func openPermissionsAction() {
        appState?.selectedTab = .permissions
        appState?.openSettingsWindow()
    }

    @objc private func openMappingsAction() {
        appState?.selectedTab = .mappings
        appState?.openSettingsWindow()
    }

    @objc private func openMonitorAction() {
        appState?.openMonitorWindow()
    }

    @objc private func openAppWheelAction() {
        appState?.testOpenAppWheel()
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

    @objc private func quitAppAction() {
        appState?.shutdownAndQuit()
    }
}
