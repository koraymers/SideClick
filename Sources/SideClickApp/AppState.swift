import AppKit
import Carbon.HIToolbox
import Combine
import Darwin
import Foundation
import SideClickCore
import UniformTypeIdentifiers

/// SideClick v2.0 Studio üst düzey çalışma alanları (6 sakin alan).
/// Not: İleride 7. alan olarak `touchpad` eklemek için yapı genişletilebilir tasarlandı.
public enum StudioWorkspace: String, CaseIterable, Identifiable, Sendable {
    case buttons
    case pointAndScroll
    case appWheel
    case windowManager
    case cmdTab
    case dockPreview
    case automations
    case focusAndShield
    case textBar
    case macConsole
    case settings
    // Future slot: case touchpad

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .buttons: return StudioV2Strings.text(.wsButtons)
        case .pointAndScroll: return StudioV2Strings.text(.wsPointAndScroll)
        case .appWheel: return StudioV2Strings.text(.wsAppWheel)
        case .windowManager: return WindowManagerStrings.text(.workspaceTitle)
        case .cmdTab: return CmdTabStrings.text(.workspaceTitle)
        case .dockPreview: return DockPreviewStrings.text(.workspaceTitle)
        case .automations: return StudioV2Strings.text(.wsAutomations)
        case .focusAndShield: return StudioV2Strings.text(.wsFocusAndShield)
        case .macConsole: return MacConsoleStrings.text(.workspaceTitle)
        case .textBar: return TextBarStrings.text(.workspaceTitle)
        case .settings: return StudioV2Strings.text(.wsSettings)
        }
    }

    public var subtitle: String {
        switch self {
        case .buttons: return StudioV2Strings.text(.wsButtonsSubtitle)
        case .pointAndScroll: return StudioV2Strings.text(.wsPointAndScrollSubtitle)
        case .appWheel: return StudioV2Strings.text(.wsAppWheelSubtitle)
        case .windowManager: return WindowManagerStrings.text(.workspaceSubtitle)
        case .cmdTab: return CmdTabStrings.text(.workspaceSubtitle)
        case .dockPreview: return DockPreviewStrings.text(.workspaceSubtitle)
        case .automations: return StudioV2Strings.text(.wsAutomationsSubtitle)
        case .focusAndShield: return StudioV2Strings.text(.wsFocusAndShieldSubtitle)
        case .macConsole: return MacConsoleStrings.text(.workspaceSubtitle)
        case .textBar: return TextBarStrings.text(.workspaceSubtitle)
        case .settings: return StudioV2Strings.text(.wsSettingsSubtitle)
        }
    }

    public var iconName: String {
        switch self {
        case .buttons: return "computermouse"
        case .pointAndScroll: return "cursorarrow.motionlines"
        case .appWheel: return "dial.medium.fill"
        case .windowManager: return "square.split.2x1"
        case .cmdTab: return "rectangle.stack"
        case .dockPreview: return "dock.rectangle"
        case .automations: return "hand.draw"
        case .focusAndShield: return "macwindow.on.rectangle"
        case .macConsole: return "macbook"
        case .textBar: return "character.cursor.ibeam"
        case .settings: return "gearshape"
        }
    }
}

public enum AutomationsSubtab: String, CaseIterable, Identifiable, Sendable {
    case gestures
    case macros
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .gestures: return StudioV2Strings.text(.gesturesTab)
        case .macros: return StudioV2Strings.text(.macrosTab)
        }
    }
}

public enum PointAndScrollSubtab: String, CaseIterable, Identifiable, Sendable {
    case scrolling
    case pointer
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .scrolling: return StudioV2Strings.text(.scrollingSection)
        case .pointer: return StudioV2Strings.text(.pointingSection)
        }
    }
}

public enum FocusAndShieldSubtab: String, CaseIterable, Identifiable, Sendable {
    case hoverToFocus
    case exceptions
    case protectionIndicator
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .hoverToFocus: return L10n.text(.tabHoverToFocus)
        case .exceptions: return L10n.text(.tabExceptions)
        case .protectionIndicator: return ProtectionIndicatorStrings.text(.tabTitle)
        }
    }
}

public enum StudioSettingsSubtab: String, CaseIterable, Identifiable, Sendable {
    case general
    case devices
    case permissions
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .general: return L10n.text(.tabGeneral)
        case .devices: return DevicesStrings.text(.tabDevices)
        case .permissions: return L10n.text(.tabPermissions)
        }
    }
}

public enum SettingsTab: String, CaseIterable, Identifiable {
    case mappings
    case gestures
    case macros
    case appWheel
    case scroll
    case pointer
    case devices
    case hoverToFocus
    case exceptions
    case protectionIndicator
    case monitor
    case permissions
    case general

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .mappings: return L10n.text(.tabMappings)
        case .gestures: return GesturesStrings.text(.tabTitle)
        case .macros: return MacrosStrings.text(.tabMacros)
        case .appWheel: return L10n.text(.tabAppWheel)
        case .scroll: return L10n.text(.tabScroll)
        case .pointer: return PointerStrings.text(.tabPointer)
        case .devices: return DevicesStrings.text(.tabDevices)
        case .hoverToFocus: return L10n.text(.tabHoverToFocus)
        case .exceptions: return L10n.text(.tabExceptions)
        case .protectionIndicator: return ProtectionIndicatorStrings.text(.tabTitle)
        case .monitor: return L10n.text(.tabMonitor)
        case .permissions: return L10n.text(.tabPermissions)
        case .general: return L10n.text(.tabGeneral)
        }
    }

    public var workspace: StudioWorkspace {
        switch self {
        case .mappings: return .buttons
        case .scroll, .pointer, .monitor: return .pointAndScroll
        case .appWheel: return .appWheel
        case .gestures, .macros: return .automations
        case .hoverToFocus, .exceptions, .protectionIndicator: return .focusAndShield
        case .devices, .permissions, .general: return .settings
        }
    }

    public var iconName: String {
        switch self {
        case .mappings: return "computermouse"
        case .gestures: return "hand.draw"
        case .macros: return "bolt.horizontal.circle"
        case .appWheel: return "dial.medium.fill"
        case .scroll: return "waveform.path"
        case .pointer: return "cursorarrow.motionlines"
        case .devices: return "computermouse.fill"
        case .hoverToFocus: return "macwindow.on.rectangle"
        case .exceptions: return "app.badge.checkmark"
        case .protectionIndicator: return "eye.slash.circle"
        case .monitor: return "waveform.path.ecg"
        case .permissions: return "lock.shield"
        case .general: return "gearshape"
        }
    }
}

/// Uygulamanın merkezi durumu; UI ile EventTapManager / ScrollEngine / ActiveAppObserver / ConfigStore köprüsü.
@MainActor
public final class AppState: ObservableObject {
    @Published public var config: AppConfig
    @Published public var permissionStatus: PermissionStatus
    @Published public var tapState: EventTapState = .stopped
    @Published public var tapHealthStatus: TapHealthStatus = .stopped
    @Published public var selectedTab: SettingsTab = .mappings {
        didSet {
            guard !isSyncingWorkspace else { return }
            isSyncingWorkspace = true
            selectedWorkspace = selectedTab.workspace
            switch selectedTab {
            case .gestures: automationsSubtab = .gestures
            case .macros: automationsSubtab = .macros
            case .scroll: pointAndScrollSubtab = .scrolling
            case .pointer: pointAndScrollSubtab = .pointer
            case .hoverToFocus: focusAndShieldSubtab = .hoverToFocus
            case .exceptions: focusAndShieldSubtab = .exceptions
            case .protectionIndicator: focusAndShieldSubtab = .protectionIndicator
            case .general: settingsSubtab = .general
            case .devices: settingsSubtab = .devices
            case .permissions: settingsSubtab = .permissions
            default: break
            }
            isSyncingWorkspace = false
        }
    }
    @Published public var selectedWorkspace: StudioWorkspace = .buttons {
        didSet {
            guard !isSyncingWorkspace else { return }
            isSyncingWorkspace = true
            switch selectedWorkspace {
            case .buttons: selectedTab = .mappings
            case .pointAndScroll: selectedTab = (pointAndScrollSubtab == .scrolling ? .scroll : .pointer)
            case .appWheel: selectedTab = .appWheel
            case .windowManager: break
            case .cmdTab: break
            case .dockPreview: break
            case .automations: selectedTab = (automationsSubtab == .gestures ? .gestures : .macros)
            case .focusAndShield:
                switch focusAndShieldSubtab {
                case .hoverToFocus: selectedTab = .hoverToFocus
                case .exceptions: selectedTab = .exceptions
                case .protectionIndicator: selectedTab = .protectionIndicator
                }
            case .macConsole:
                break
            case .textBar:
                break
            case .settings:
                switch settingsSubtab {
                case .general: selectedTab = .general
                case .devices: selectedTab = .devices
                case .permissions: selectedTab = .permissions
                }
            }
            isSyncingWorkspace = false
        }
    }
    @Published public var automationsSubtab: AutomationsSubtab = .gestures
    @Published public var pointAndScrollSubtab: PointAndScrollSubtab = .scrolling
    @Published public var focusAndShieldSubtab: FocusAndShieldSubtab = .hoverToFocus
    @Published public var settingsSubtab: StudioSettingsSubtab = .general
    private var isSyncingWorkspace: Bool = false
    @Published public var isCapturingButton: Bool = false
    @Published public var capturedTrigger: MouseTrigger?
    @Published public var lastTriggeredMapping: ButtonMapping?
    @Published public var statusMessage: String?

    public var lastTriggeredSummary: String? {
        guard let mapping = lastTriggeredMapping else { return nil }
        return "\(mapping.trigger.displayTitle) → \(mapping.action.displayTitle)"
    }
    @Published public var showOnboarding: Bool
    @Published public var languageRenderToken: UUID = UUID()

    // Canlı Monitör ve Ön Plan Uygulaması (Mos Monitor)
    @Published public var frontmostApp: FrontmostAppInfo
    @Published public var scrollSamples: [ScrollMonitorSample] = []
    @Published public var monitorEntries: [MouseMonitorEntry] = []
    @Published public var isMonitorPaused: Bool = false
    @Published public var monitorOpenRequestCount: Int = 0
    @Published public var scrollToAboutContactToken: Int = 0
    @Published public var livePressedButtons: Set<Int> = []
    @Published public var isCheckingForUpdates: Bool = false
    @Published public private(set) var installedApplications: [FrontmostAppInfo] = []
    @Published public private(set) var hasLoadedInstalledApplications: Bool = false
    @Published public var clipboardEntries: [ClipboardHistoryEntry] = []
    @Published public var recentDownloads: [RecentDownloadEntry] = []
    @Published public var downloadsAccessStatus: DownloadsAccessStatus = .inactive
    @Published public var detectedMice: [DetectedMouseHardware] = []
    @Published public var detectedPrimaryMouse: DetectedMouseHardware?
    @Published public var sessionDiscoveredButtons: Set<Int> = []
    @Published public var selectedProfileBundleId: String? = nil
    @Published public var watchedDevices: [DeviceIdentity] = []

    /// Bağlı tüm harici farelerin desteklediği birleşik 0-tabanlı buton kümesi (`nil` = şu an harici fare bağlı değil).
    public var combinedDetectedButtons: Set<Int>? {
        guard !detectedMice.isEmpty else { return nil }
        var set = Set<Int>()
        for mouse in detectedMice {
            set.formUnion(mouse.supportedButtonNumbers)
        }
        return set
    }

    public let configStore: ConfigStore
    public let eventTapManager: EventTapManager
    public let launchAtLogin: LaunchAtLoginManager
    public let globalHotkeyManager: GlobalHotkeyManager
    public let hudController: OSDHudController
    public let radialLauncherController: RadialLauncherPanelController
    public let menuBarController: MenuBarStatusItemController
    public let clipboardHistoryManager: ClipboardHistoryManager
    public let downloadsWatcher: DownloadsWatcher
    public let mouseHardwareDetector: MouseHardwareDetector
    public let permissionCoordinator: PermissionCoordinator
    public let pointerControlManager: PointerControlManager
    public let gestureCompassHUDController: GestureCompassHUDController
    public let macroExecutionEngine: MacroExecutionEngine
    public let iohidDeviceWatcher: IOHIDDeviceWatcher
    public let logitechController: LogitechOptionalController
    public let protectionIndicatorRuntime: ProtectionOverrideRuntime
    public let menuBarHoverRuntime: MenuBarHoverRuntime
    public let macConsoleRuntime: MacConsoleRuntime
    public let mirrorCameraController: MirrorCameraController
    public let flashlightController: FlashlightOverlayController
    public let textBarRuntime: TextBarRuntime
    public let cmdTabRuntime: CmdTabRuntime
    public let dockPreviewRuntime: DockPreviewRuntime
    public let windowManagerRuntime: WindowManagerRuntime

    private var openWindowHandler: ((String) -> Void)?

    private var permissionPollTask: Task<Void, Never>?
    private var pendingSaveTask: Task<Void, Never>?
    nonisolated(unsafe) private var appActiveObserver: NSObjectProtocol?
    nonisolated(unsafe) private var reopenSettingsObserver: NSObjectProtocol?
    private var livePulseTasks: [Int: Task<Void, Never>] = [:]
    private var activeMonitorViewCount: Int = 0
    private var didStartInteractiveOnboarding: Bool = false

    public static let showMenuBarIconKey = "SideClick.showMenuBarIcon"
    private static let onboardingCompletedKey = "SideClick.hasCompletedOnboarding"
    private let maxScrollSamples = 120
    private let maxMonitorEntries = 80

    public init(configStore: ConfigStore = ConfigStore()) {
        self.configStore = configStore
        let loaded = configStore.load()
        AppLanguage.setOverride(loaded.theme.languageOverride)
        UserDefaults.standard.set(!loaded.hideMenuBarIcon, forKey: Self.showMenuBarIconKey)
        self.config = loaded
        let initialPermissions = PermissionManager.currentStatus()
        self.permissionStatus = initialPermissions
        if initialPermissions.minimumGranted {
            UserDefaults.standard.set(true, forKey: Self.onboardingCompletedKey)
        }
        let hasCompletedOnboarding = UserDefaults.standard.bool(forKey: Self.onboardingCompletedKey)
        self.showOnboarding = initialPermissions.shouldPresentOnboarding(hasCompletedOnboarding: hasCompletedOnboarding)

        let manager = EventTapManager(config: loaded)
        self.eventTapManager = manager
        self.frontmostApp = manager.activeAppObserver.frontmostApp
        self.launchAtLogin = LaunchAtLoginManager()
        self.globalHotkeyManager = GlobalHotkeyManager()
        self.hudController = OSDHudController()
        self.radialLauncherController = RadialLauncherPanelController()
        self.menuBarController = MenuBarStatusItemController()
        self.clipboardHistoryManager = ClipboardHistoryManager(maxItems: loaded.appWheelDynamicModes.clipboardMaxItems)
        self.downloadsWatcher = DownloadsWatcher(maxItems: loaded.appWheelDynamicModes.downloadsMaxItems)
        self.mouseHardwareDetector = MouseHardwareDetector()
        self.permissionCoordinator = PermissionCoordinator()
        self.pointerControlManager = PointerControlManager()
        self.gestureCompassHUDController = GestureCompassHUDController()
        self.macroExecutionEngine = MacroExecutionEngine()
        self.iohidDeviceWatcher = IOHIDDeviceWatcher()
        self.logitechController = LogitechOptionalController(config: loaded.logitechOptional)
        self.protectionIndicatorRuntime = ProtectionOverrideRuntime()
        self.menuBarHoverRuntime = MenuBarHoverRuntime()
        self.macConsoleRuntime = MacConsoleRuntime()
        self.mirrorCameraController = MirrorCameraController()
        self.flashlightController = FlashlightOverlayController()
        self.textBarRuntime = TextBarRuntime()
        self.cmdTabRuntime = CmdTabRuntime()
        self.dockPreviewRuntime = DockPreviewRuntime()
        self.windowManagerRuntime = WindowManagerRuntime()

        configureCallbacks()
        self.mouseHardwareDetector.startMonitoring()
        self.detectedMice = self.mouseHardwareDetector.detectedMice
        self.detectedPrimaryMouse = self.mouseHardwareDetector.primaryMouse
        self.iohidDeviceWatcher.onDevicesChanged = { [weak self] devices in
            Task { @MainActor in
                self?.watchedDevices = devices
            }
        }
        self.iohidDeviceWatcher.start()
        self.watchedDevices = self.iohidDeviceWatcher.detectedDevices
        self.menuBarController.attach(to: self)
        self.textBarRuntime.attach(
            configProvider: { [weak self] in self?.config ?? AppConfig() },
            configUpdater: { [weak self] mutate in
                guard let self else { return }
                mutate(&self.config)
                self.config.textBar = TextBarSanitizer.sanitize(self.config.textBar)
                self.persistAndSync()
            },
            isPausedProvider: { [weak self] in self?.config.isPaused ?? false },
            clipboardHistoryProvider: { [weak self] in self?.clipboardEntries ?? [] }
        )
        self.cmdTabRuntime.attach(configProvider: { [weak self] in self?.config ?? AppConfig() })
        self.dockPreviewRuntime.attach(configProvider: { [weak self] in self?.config ?? AppConfig() })
        self.windowManagerRuntime.attach(
            configProvider: { [weak self] in self?.config.windowManager ?? WindowManagerConfig() },
            isPausedProvider: { [weak self] in self?.config.isPaused ?? false },
            accentNSColorProvider: { [weak self] in
                guard let self else { return .controlAccentColor }
                let isDark = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                return NSColor(self.config.theme.accentColor.swiftUIColor(isDark: isDark))
            },
            accentColorProvider: { [weak self] in
                guard let self else { return .accentColor }
                let isDark = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                return self.config.theme.accentColor.swiftUIColor(isDark: isDark)
            },
            isExternalDragActive: { [weak self] in
                self?.dockPreviewRuntime.isWindowSnapDragActive ?? false
            },
            onMinSizeWarning: { [weak self] message in
                guard let self else { return }
                self.showHudIfEnabled(OSDHudNotification(
                    symbolName: "exclamationmark.triangle.fill",
                    title: message
                ))
            },
            onIgnoreStateChanged: { [weak self] in
                self?.syncWindowManagerHotkeys()
            }
        )
        SideClickScriptBridge.shared.configure(
            isAutomationAllowed: { [weak self] in
                guard let self else { return false }
                return self.config.dockPreview.automationEnabled && !self.config.isPaused
            },
            showPreviews: { [weak self] appName in
                self?.dockPreviewRuntime.showPreviewsForAppName(appName)
            },
            hidePreviews: { [weak self] in
                self?.dockPreviewRuntime.hidePreviews()
            },
            openSwitcher: { [weak self] in
                self?.cmdTabRuntime.summonFromMouseOrAction()
            },
            focusWindow: { query in
                let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !q.isEmpty else { return false }
                let snap = CmdTabWindowCatalogService().fetchSnapshot(mruBundleOrder: [], activeBundleID: nil)
                guard let target = snap.items.first(where: {
                    $0.title.localizedCaseInsensitiveContains(q) || $0.appName.localizedCaseInsensitiveContains(q)
                }) else { return false }
                CmdTabWindowActionExecutor.focus(item: target, cursorFollowFocus: .never)
                return true
            },
            minimizeWindow: { query in
                let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !q.isEmpty else { return false }
                let snap = CmdTabWindowCatalogService().fetchSnapshot(mruBundleOrder: [], activeBundleID: nil)
                guard let target = snap.items.first(where: {
                    !$0.isWindowlessApp && ($0.title.localizedCaseInsensitiveContains(q) || $0.appName.localizedCaseInsensitiveContains(q))
                }) else { return false }
                return CmdTabWindowActionExecutor.toggleMinimize(item: target)
            },
            closeWindow: { query in
                let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !q.isEmpty else { return false }
                let snap = CmdTabWindowCatalogService().fetchSnapshot(mruBundleOrder: [], activeBundleID: nil)
                guard let target = snap.items.first(where: {
                    !$0.isWindowlessApp && ($0.title.localizedCaseInsensitiveContains(q) || $0.appName.localizedCaseInsensitiveContains(q))
                }) else { return false }
                return CmdTabWindowActionExecutor.close(item: target)
            }
        )
        _ = globalHotkeyManager.register(loaded.pauseHotkey)
        syncAppWheelHotkey()
        syncTextBarHotkeys()
        syncCmdTabHotkeys()
        syncDynamicWheelWatchers()
        startEngineIfPermitted()
        startPermissionPolling()
        observeAppActivation()

        // Soğuk açılışta TCC oturumu birkaç yüz milisaniye geç yanıt verirse izinleri hemen yeniden doğrula.
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(350))
            self?.refreshPermissions()
        }

        // Kullanıcı ayarı açıksa her açılışta sessizce GitHub Releases güncelleme kontrolü yap.
        if loaded.checkForUpdatesOnLaunch {
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(1500))
                self?.checkForUpdates(userInitiated: false)
            }
        }
    }

    deinit {
        permissionPollTask?.cancel()
        pendingSaveTask?.cancel()
        if let observer = appActiveObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        if let observer = reopenSettingsObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        globalHotkeyManager.unregisterAll()
    }

    public func completeOnboarding() {
        UserDefaults.standard.set(true, forKey: Self.onboardingCompletedKey)
        didStartInteractiveOnboarding = false
        selectedTab = .mappings
        showOnboarding = false
        syncDynamicWheelWatchers()
        startEngineIfPermitted()
    }

    public func beginInteractiveOnboarding() {
        didStartInteractiveOnboarding = true
    }

    public func reopenOnboarding() {
        didStartInteractiveOnboarding = true
        refreshPermissions()
        showOnboarding = true
    }

    /// Tüm event tap ve arka plan görevlerini temizleyip süreci Activity Monitor'de kalmayacak şekilde kapatır.
    public func shutdownAndQuit() {
        permissionPollTask?.cancel()
        if pendingSaveTask != nil {
            pendingSaveTask?.cancel()
            pendingSaveTask = nil
            try? configStore.save(config)
        }
        for task in livePulseTasks.values {
            task.cancel()
        }
        livePulseTasks.removeAll()
        if let observer = appActiveObserver {
            NotificationCenter.default.removeObserver(observer)
            appActiveObserver = nil
        }
        if let observer = reopenSettingsObserver {
            NotificationCenter.default.removeObserver(observer)
            reopenSettingsObserver = nil
        }
        globalHotkeyManager.unregisterAll()
        mouseHardwareDetector.stopMonitoring()
        iohidDeviceWatcher.stop()
        clipboardHistoryManager.stopMonitoring()
        downloadsWatcher.stopWatching()
        radialLauncherController.cancelAndClose()
        gestureCompassHUDController.dismiss(animated: false)
        pointerControlManager.restoreSystemDefaults()
        protectionIndicatorRuntime.stopAllWatchers()
        mirrorCameraController.stop()
        flashlightController.turnOff()
        macConsoleRuntime.shutdown()
        textBarRuntime.shutdown()
        cmdTabRuntime.shutdown()
        dockPreviewRuntime.shutdown()
        windowManagerRuntime.shutdown()
        hudController.dismiss(animated: false)
        eventTapManager.stop()

        for window in NSApp.windows {
            if let sheet = window.attachedSheet {
                window.endSheet(sheet)
            }
            window.orderOut(nil)
        }

        Task { @MainActor in
            await Task.yield()
            NSApp.terminate(nil)
        }

        // macOS MenuBarExtra / sheet durumunda terminate yutulursa çekirdek düzeyinde kesin sonlandır.
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(150))
            Darwin._exit(0)
        }
    }

    public var activeMappingsCount: Int {
        config.mappings.filter(\.isEnabled).count
    }

    public var currentEffectivePolicy: EffectiveAppPolicy {
        EffectiveAppPolicy.resolve(bundleIdentifier: frontmostApp.bundleIdentifier, config: config)
    }

    public var statusTitle: String {
        if !permissionStatus.minimumGranted {
            return L10n.text(.permissionRequired)
        }
        if config.isPaused {
            return L10n.text(.paused)
        }
        switch tapState {
        case .running:
            return L10n.activeShortcutsStatus(activeMappingsCount)
        case .stopped:
            return L10n.text(.stopped)
        case .failedToCreateTap:
            return L10n.text(.failedToStartCheckPermissions)
        }
    }

    // MARK: - Engine & Callbacks

    private func configureCallbacks() {
        eventTapManager.onStateChanged = { [weak self] newState in
            Task { @MainActor in
                self?.tapState = newState
            }
        }

        eventTapManager.onHealthChanged = { [weak self] health in
            Task { @MainActor in
                self?.tapHealthStatus = health
            }
        }

        eventTapManager.onButtonCaptured = { [weak self] trigger in
            Task { @MainActor in
                guard let self else { return }
                self.capturedTrigger = trigger
                self.stopButtonCapture()
            }
        }

        eventTapManager.onMouseButtonActivity = { [weak self] buttonNumber, isPressed in
            Task { @MainActor in
                self?.recordLiveMouseButtonActivity(buttonNumber: buttonNumber, isPressed: isPressed)
            }
        }

        globalHotkeyManager.onTriggered = { [weak self] in
            Task { @MainActor in
                self?.togglePaused()
            }
        }

        globalHotkeyManager.onAppWheelPressed = { [weak self] in
            Task { @MainActor in
                guard let self, self.config.radialLauncher.isEnabled, !self.config.isPaused else { return }
                switch self.config.radialLauncher.activationMode {
                case .holdAndRelease:
                    self.openAppWheel()
                case .tapToToggle:
                    self.toggleAppWheel()
                }
            }
        }

        globalHotkeyManager.onAppWheelReleased = { [weak self] in
            Task { @MainActor in
                guard let self, self.config.radialLauncher.activationMode == .holdAndRelease else { return }
                self.radialLauncherController.handleHoldReleaseCommit()
            }
        }

        globalHotkeyManager.onTextBarShow = { [weak self] in
            Task { @MainActor in
                self?.textBarRuntime.triggerFromHotkeyOrMouse()
            }
        }

        globalHotkeyManager.onTextBarSearch = { [weak self] in
            Task { @MainActor in
                guard let self, self.config.textBar.isEnabled, !self.config.isPaused else { return }
                self.textBarRuntime.openSearch(standalone: !self.textBarRuntime.isBarVisible)
            }
        }

        globalHotkeyManager.onTextBarReopen = { [weak self] in
            Task { @MainActor in
                self?.textBarRuntime.reopenLastResult()
            }
        }

        globalHotkeyManager.onTextBarIndividualAction = { [weak self] actionID in
            Task { @MainActor in
                guard let self, self.config.textBar.isEnabled, !self.config.isPaused else { return }
                guard self.textBarRuntime.isAppAllowedForTextBar(bundleID: NSWorkspace.shared.frontmostApplication?.bundleIdentifier) else { return }
                if let ctx = TextSelectionMonitor.readCurrentSelectionContext() {
                    self.textBarRuntime.activeContext = ctx
                }
                self.textBarRuntime.runAction(id: actionID)
            }
        }

        globalHotkeyManager.onCmdTabSlotTriggered = { [weak self] slotID, isReverse in
            Task { @MainActor in
                self?.cmdTabRuntime.summonFromSlot(id: slotID, isReverse: isReverse)
            }
        }

        globalHotkeyManager.onCmdTabSlotReleased = { [weak self] in
            Task { @MainActor in
                self?.cmdTabRuntime.handleHotkeyReleased()
            }
        }

        globalHotkeyManager.onWindowManagerAction = { [weak self] action in
            Task { @MainActor in
                self?.windowManagerRuntime.perform(action: action, useCursorWindow: false, fromKeyboard: true)
            }
        }

        globalHotkeyManager.onWindowManagerTodoToggle = { [weak self] in
            Task { @MainActor in
                self?.windowManagerRuntime.toggleTodoMode()
            }
        }

        globalHotkeyManager.onWindowManagerTodoReflow = { [weak self] in
            Task { @MainActor in
                self?.windowManagerRuntime.reflowTodoMode()
            }
        }

        globalHotkeyManager.onWindowManagerStackBadgeToggle = { [weak self] in
            Task { @MainActor in
                self?.windowManagerRuntime.toggleStackBadge()
            }
        }

        clipboardHistoryManager.onEntriesChanged = { [weak self] items in
            Task { @MainActor in
                guard let self else { return }
                self.clipboardEntries = items
                self.radialLauncherController.refreshActiveDynamicEntriesIfOpen()
            }
        }

        mouseHardwareDetector.onHardwareChanged = { [weak self] mice, primary in
            Task { @MainActor in
                guard let self else { return }
                self.detectedMice = mice
                self.detectedPrimaryMouse = primary
            }
        }

        downloadsWatcher.onUpdate = { [weak self] entries, status in
            Task { @MainActor in
                guard let self else { return }
                self.recentDownloads = entries
                self.downloadsAccessStatus = status
                if status == .permissionDenied && self.config.appWheelDynamicModes.downloadsRingEnabled {
                    self.config.appWheelDynamicModes.downloadsRingEnabled = false
                    if self.config.radialLauncher.sourceMode == .downloads {
                        self.config.radialLauncher.sourceMode = .customItems
                    }
                    self.persistAndSync()
                } else {
                    self.radialLauncherController.refreshActiveDynamicEntriesIfOpen()
                }
            }
        }

        radialLauncherController.dynamicDataProvider = { [weak self] in
            guard let self else {
                return RadialLauncherPanelController.DynamicSnapshot(
                    config: AppWheelDynamicModesConfig(),
                    clipboard: [],
                    downloads: [],
                    downloadsStatus: .inactive
                )
            }
            if self.config.appWheelDynamicModes.downloadsRingEnabled {
                _ = self.downloadsWatcher.refreshNow()
            }
            return RadialLauncherPanelController.DynamicSnapshot(
                config: self.config.appWheelDynamicModes,
                clipboard: self.clipboardHistoryManager.entries,
                downloads: self.downloadsWatcher.entries,
                downloadsStatus: self.downloadsWatcher.status
            )
        }

        radialLauncherController.onOpenStateChanged = { [weak self] isOpen in
            self?.eventTapManager.windowFocusManager.setWheelOverlayOpen(isOpen)
        }

        radialLauncherController.onWheelModeChanged = { [weak self] mode in
            self?.showHudIfEnabled(.wheelModeChanged(mode))
        }

        radialLauncherController.onClipboardCommitted = { [weak self] clip, autoPaste, expectedPID, expectedWindowID in
            guard let self else { return }
            self.clipboardHistoryManager.writeToSystemPasteboard(clip.fullText)
            if autoPaste {
                Task { @MainActor [weak self] in
                    try? await Task.sleep(for: .milliseconds(65))
                    guard let self else { return }
                    let currentFrontPID = NSWorkspace.shared.frontmostApplication?.processIdentifier
                    let currentTopWin = currentFrontPID.flatMap { WindowFocusManager.topmostNormalWindowID(forPID: $0) }
                    let secureInput = IsSecureEventInputEnabled()
                    let verified = WindowFocusManager.isAutoPasteTargetVerified(
                        expectedPID: expectedPID,
                        expectedWindowID: expectedWindowID,
                        currentFrontmostPID: currentFrontPID,
                        currentTopWindowID: currentTopWin,
                        isSecureInputActive: secureInput
                    )
                    if verified {
                        AppLauncherService.postCommandVPaste()
                        self.showHudIfEnabled(.clipboardAction(autoPasted: true))
                    } else {
                        // Hedef pencere değiştiyse veya parola alanı aktifse yapıştırma yapma; yalnızca kopyalı bırak.
                        self.showHudIfEnabled(.clipboardAction(autoPasted: false))
                    }
                }
            } else {
                self.showHudIfEnabled(.clipboardAction(autoPasted: false))
            }
        }

        eventTapManager.onFnTriggerAction = { [weak self] action in
            Task { @MainActor in
                self?.handleFnTriggerAction(action)
            }
        }

        eventTapManager.onMappingTriggered = { [weak self] mapping in
            Task { @MainActor in
                self?.lastTriggeredMapping = mapping
            }
        }

        eventTapManager.onInternalAction = { [weak self] internalAction in
            Task { @MainActor in
                self?.handleInternalAction(internalAction)
            }
        }

        eventTapManager.activeAppObserver.onFrontmostAppChanged = { [weak self] appInfo in
            Task { @MainActor in
                self?.frontmostApp = appInfo
            }
        }

        eventTapManager.scrollEngine.onMonitorSample = { [weak self] sample in
            Task { @MainActor in
                guard let self, self.activeMonitorViewCount > 0, !self.isMonitorPaused else { return }
                self.scrollSamples.append(sample)
                if self.scrollSamples.count > self.maxScrollSamples {
                    self.scrollSamples.removeFirst(self.scrollSamples.count - self.maxScrollSamples)
                }
            }
        }

        eventTapManager.onMonitorEntry = { [weak self] entry in
            Task { @MainActor in
                guard let self, self.activeMonitorViewCount > 0, !self.isMonitorPaused else { return }
                self.monitorEntries.insert(entry, at: 0)
                if self.monitorEntries.count > self.maxMonitorEntries {
                    self.monitorEntries.removeLast(self.monitorEntries.count - self.maxMonitorEntries)
                }
            }
        }
    }

    private func handleInternalAction(_ action: SystemAction) {
        switch action {
        case .toggleSmoothScroll:
            toggleSmoothScroll()
        case .toggleReverseScroll:
            toggleReverseScroll()
        case .openMonitor:
            openMonitorWindow()
        case .openAppWheel:
            toggleAppWheel()
        case .openCmdTab:
            cmdTabRuntime.summonFromMouseOrAction()
        case .openTextBar:
            textBarRuntime.triggerFromHotkeyOrMouse()
        case .openTextBarSearch:
            if config.textBar.isEnabled && !config.isPaused {
                textBarRuntime.openSearch(standalone: !textBarRuntime.isBarVisible)
            }
        default:
            if let wmAction = action.windowManagerAction {
                windowManagerRuntime.perform(action: wmAction, useCursorWindow: true, fromKeyboard: false)
            }
            break
        }
    }

    public func registerMonitorObserver() {
        activeMonitorViewCount += 1
        eventTapManager.setMonitorLoggingEnabled(activeMonitorViewCount > 0 && !isMonitorPaused)
    }

    public func unregisterMonitorObserver() {
        activeMonitorViewCount = max(0, activeMonitorViewCount - 1)
        eventTapManager.setMonitorLoggingEnabled(activeMonitorViewCount > 0 && !isMonitorPaused)
    }

    public func toggleMonitorPaused() {
        isMonitorPaused.toggle()
        eventTapManager.setMonitorLoggingEnabled(activeMonitorViewCount > 0 && !isMonitorPaused)
    }

    public func clearMonitor() {
        scrollSamples.removeAll()
        monitorEntries.removeAll()
    }

    public func refreshPermissions() {
        let updated = PermissionManager.currentStatus()
        let wasGranted = permissionStatus.minimumGranted
        permissionStatus = updated
        cmdTabRuntime.refreshPermissions()
        dockPreviewRuntime.refreshPermissions()
        windowManagerRuntime.syncConfiguration()
        syncWindowManagerHotkeys()

        if updated.minimumGranted {
            UserDefaults.standard.set(true, forKey: Self.onboardingCompletedKey)
            // Kullanıcı aktif olarak sihirbaza başlamadıysa ve izinler zaten verildiyse onboarding'i otomatik kapat.
            if showOnboarding && !didStartInteractiveOnboarding {
                showOnboarding = false
                selectedTab = .mappings
            }
            if tapState != .running {
                startEngineIfPermitted()
            }
            if !wasGranted && selectedTab == .permissions && selectedWorkspace == .settings {
                selectedTab = .mappings
            }
        } else if tapState == .running {
            eventTapManager.stop()
        }
    }

    public func startEngineIfPermitted() {
        permissionStatus = PermissionManager.currentStatus()
        guard permissionStatus.minimumGranted else {
            eventTapManager.stop()
            return
        }
        eventTapManager.updateConfig(config)
        _ = eventTapManager.start()
    }

    private func startPermissionPolling() {
        permissionPollTask?.cancel()
        permissionPollTask = Task { [weak self] in
            while !Task.isCancelled {
                let intervalSeconds: Double = (self?.showOnboarding == true) ? 0.8 : 2.0
                try? await Task.sleep(for: .seconds(intervalSeconds))
                guard !Task.isCancelled, let self else { break }
                if self.showOnboarding || !self.permissionStatus.minimumGranted || self.tapState != .running {
                    self.refreshPermissions()
                }
            }
        }
    }

    private func observeAppActivation() {
        if let observer = appActiveObserver {
            NotificationCenter.default.removeObserver(observer)
            appActiveObserver = nil
        }
        if let observer = reopenSettingsObserver {
            NotificationCenter.default.removeObserver(observer)
            reopenSettingsObserver = nil
        }
        appActiveObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshPermissions()
                self?.rescanMouseHardware()
            }
        }

        if let observer = reopenSettingsObserver {
            NotificationCenter.default.removeObserver(observer)
            reopenSettingsObserver = nil
        }
        reopenSettingsObserver = NotificationCenter.default.addObserver(
            forName: .sideClickReopenSettingsRequested,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.openSettingsWindow()
            }
        }
    }

    // MARK: - Button Capture

    public func startButtonCapture() {
        capturedTrigger = nil
        isCapturingButton = true
        eventTapManager.setButtonCaptureMode(true)
    }

    public func stopButtonCapture() {
        isCapturingButton = false
        eventTapManager.setButtonCaptureMode(false)
    }

    private func recordLiveMouseButtonActivity(buttonNumber: Int, isPressed: Bool) {
        livePulseTasks[buttonNumber]?.cancel()
        if isPressed {
            livePressedButtons.insert(buttonNumber)
            if MouseButtonLabel.isRemappable(buttonNumber) {
                sessionDiscoveredButtons.insert(buttonNumber)
            }
            // Güvenlik zaman aşımı: mouseUp kaybolsa dahi parlama 1.5sn içinde temizlenir.
            livePulseTasks[buttonNumber] = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(1500))
                guard !Task.isCancelled else { return }
                self?.livePressedButtons.remove(buttonNumber)
                self?.livePulseTasks.removeValue(forKey: buttonNumber)
            }
        } else {
            // Hızlı tıklamalarda dahi kullanıcının parlamayı net görmesi için 320ms yumuşak sönümleme.
            livePulseTasks[buttonNumber] = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(320))
                guard !Task.isCancelled else { return }
                self?.livePressedButtons.remove(buttonNumber)
                self?.livePulseTasks.removeValue(forKey: buttonNumber)
            }
        }
    }

    public func showHudIfEnabled(_ notification: OSDHudNotification, force: Bool = false) {
        guard force || config.osdHudEnabled else { return }
        hudController.show(notification, theme: config.theme)
    }

    public func previewHud() {
        showHudIfEnabled(.smoothScrollToggled(enabled: config.scroll.smoothScrollEnabled), force: true)
    }

    public func registerOpenWindowHandler(_ handler: @escaping (String) -> Void) {
        openWindowHandler = handler
    }

    public func openSettingsWindow() {
        DockVisibilityController.showInDock()
        if let openWindowHandler {
            openWindowHandler(SideClickWindowID.settings)
        } else {
            for window in NSApp.windows where DockVisibilityController.isMainAppWindow(window) {
                window.center()
                window.makeKeyAndOrderFront(nil)
            }
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    public func openMonitorWindow() {
        DockVisibilityController.showInDock()
        if let openWindowHandler {
            openWindowHandler(SideClickWindowID.monitor)
        } else {
            monitorOpenRequestCount += 1
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    public func setOSDHudEnabled(_ enabled: Bool) {
        guard config.osdHudEnabled != enabled else { return }
        config.osdHudEnabled = enabled
        persistAndSync()
    }

    public func setHideMenuBarIcon(_ hidden: Bool) {
        guard config.hideMenuBarIcon != hidden else { return }
        config.hideMenuBarIcon = hidden
        UserDefaults.standard.set(!hidden, forKey: Self.showMenuBarIconKey)
        persistAndSync()
    }

    public func setShowPreferencesOnLaunch(_ show: Bool) {
        guard config.showPreferencesOnLaunch != show else { return }
        config.showPreferencesOnLaunch = show
        persistAndSync()
    }

    public func setCheckForUpdatesOnLaunch(_ enabled: Bool) {
        guard config.checkForUpdatesOnLaunch != enabled else { return }
        config.checkForUpdatesOnLaunch = enabled
        persistAndSync()
    }

    public func setMenuBarRightClickAction(_ action: MenuBarRightClickAction) {
        guard config.menuBarRightClickAction != action else { return }
        config.menuBarRightClickAction = action
        persistAndSync()
    }

    public func openCustomizeForFrontmostApp() {
        let bundleId = (frontmostApp.bundleIdentifier ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !bundleId.isEmpty, bundleId != Bundle.main.bundleIdentifier else {
            selectedProfileBundleId = nil
            selectedTab = .mappings
            openSettingsWindow()
            return
        }
        if !config.appButtonProfiles.contains(where: { $0.bundleIdentifier.caseInsensitiveCompare(bundleId) == .orderedSame }) {
            let profile = AppButtonProfile(bundleIdentifier: bundleId, displayName: frontmostApp.appName)
            config.appButtonProfiles.append(profile)
            persistAndSync()
        }
        selectedProfileBundleId = bundleId
        selectedTab = .mappings
        openSettingsWindow()
    }

    public func upsertAppButtonProfile(bundleIdentifier: String, displayName: String) {
        let clean = bundleIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        if !config.appButtonProfiles.contains(where: { $0.bundleIdentifier.caseInsensitiveCompare(clean) == .orderedSame }) {
            config.appButtonProfiles.append(AppButtonProfile(bundleIdentifier: clean, displayName: displayName))
            persistAndSync()
        }
        selectedProfileBundleId = clean
    }

    public func removeAppButtonProfile(bundleIdentifier: String) {
        config.appButtonProfiles.removeAll { $0.bundleIdentifier.caseInsensitiveCompare(bundleIdentifier) == .orderedSame }
        if selectedProfileBundleId?.caseInsensitiveCompare(bundleIdentifier) == .orderedSame {
            selectedProfileBundleId = nil
        }
        persistAndSync()
    }

    public func setAppButtonOverride(bundleIdentifier: String, buttonNumber: Int, override: AppButtonOverride) {
        guard let idx = config.appButtonProfiles.firstIndex(where: { $0.bundleIdentifier.caseInsensitiveCompare(bundleIdentifier) == .orderedSame }) else {
            return
        }
        if override == .inheritGlobal {
            config.appButtonProfiles[idx].buttonOverrides.removeValue(forKey: buttonNumber)
        } else {
            config.appButtonProfiles[idx].buttonOverrides[buttonNumber] = override
        }
        persistAndSync()
    }

    public func resetAppProfileToGlobal(bundleIdentifier: String) {
        guard let idx = config.appButtonProfiles.firstIndex(where: { $0.bundleIdentifier.caseInsensitiveCompare(bundleIdentifier) == .orderedSame }) else {
            return
        }
        config.appButtonProfiles[idx].buttonOverrides.removeAll()
        config.appButtonProfiles[idx].templateId = nil
        persistAndSync()
    }

    public func applyStarterTemplate(_ template: AppStarterTemplate, targetBundleId: String? = nil, targetDisplayName: String? = nil) {
        let bundleId = targetBundleId ?? template.bundleIdentifiers.first ?? ""
        guard !bundleId.isEmpty else { return }
        let name = targetDisplayName ?? template.name
        let generated = AppStarterTemplateCatalog.applyTemplate(template, to: bundleId, displayName: name)
        if let idx = config.appButtonProfiles.firstIndex(where: { $0.bundleIdentifier.caseInsensitiveCompare(bundleId) == .orderedSame }) {
            config.appButtonProfiles[idx].buttonOverrides = generated.buttonOverrides
            config.appButtonProfiles[idx].templateId = generated.templateId
        } else {
            config.appButtonProfiles.append(generated)
        }
        selectedProfileBundleId = bundleId
        persistAndSync()
        statusMessage = AppRulesStrings.text(.templateAppliedNotice)
    }

    public static var currentAppVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.2.0"
    }

    /// GitHub Releases üzerinden yeni sürüm kontrolü yapar.
    /// `userInitiated == true` ise güncel/hata durumlarında da popup gösterir;
    /// açılıştaki otomatik kontrolde yalnızca yeni sürüm bulunduğunda popup çıkarır.
    public func checkForUpdates(userInitiated: Bool) {
        guard !isCheckingForUpdates else { return }

        let policy = UpdateChecker.evaluateCheckPolicy(
            userInitiated: userInitiated,
            autoCheckEnabled: config.checkForUpdatesOnLaunch
        )
        switch policy {
        case .skippedAutoCheckDisabled:
            return
        case .managedByHomebrew(let title, let message, _):
            guard userInitiated else { return }
            let alert = NSAlert()
            alert.alertStyle = .informational
            alert.messageText = title
            alert.informativeText = message
            alert.addButton(withTitle: L10n.text(.close))
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
            return
        case .performNetworkCheck:
            break
        }

        isCheckingForUpdates = true

        Task { @MainActor [weak self] in
            guard let self else { return }
            let result = await UpdateChecker.checkLatestRelease(currentVersion: Self.currentAppVersion)
            self.isCheckingForUpdates = false

            switch result {
            case .updateAvailable(let info):
                self.presentUpdateAvailableAlert(info)

            case .upToDate:
                guard userInitiated else { return }
                let alert = NSAlert()
                alert.alertStyle = .informational
                alert.messageText = L10n.text(.updateUpToDateTitle)
                alert.informativeText = L10n.text(.updateUpToDateMessage)
                alert.addButton(withTitle: L10n.text(.close))
                NSApp.activate(ignoringOtherApps: true)
                alert.runModal()

            case .failed(let message):
                guard userInitiated else { return }
                let alert = NSAlert()
                alert.alertStyle = .warning
                alert.messageText = L10n.text(.updateErrorTitle)
                alert.informativeText = message
                alert.addButton(withTitle: L10n.text(.close))
                NSApp.activate(ignoringOtherApps: true)
                alert.runModal()
            }
        }
    }

    private func presentUpdateAvailableAlert(_ info: GitHubReleaseInfo) {
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = L10n.text(.updateAvailableTitle)
        alert.informativeText = L10n.updateAvailableMessage(
            latestVersion: info.version,
            currentVersion: Self.currentAppVersion
        )
        alert.addButton(withTitle: L10n.text(.updateButtonUpdate))
        alert.addButton(withTitle: L10n.text(.updateButtonLater))
        NSApp.activate(ignoringOtherApps: true)
        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            NSWorkspace.shared.open(info.releaseURL)
        }
    }

    @discardableResult
    public func setPauseHotkey(_ combo: KeyCombo?) -> Bool {
        if let combo, !GlobalHotkeyManager.isValidGlobalHotkey(combo) {
            return false
        }
        config.pauseHotkey = combo
        persistAndSync()
        return true
    }

    // MARK: - Mapping Mutations

    public func togglePaused() {
        guard permissionStatus.minimumGranted else { return }
        config.isPaused.toggle()
        persistAndSync()
        showHudIfEnabled(.pauseStateChanged(isPaused: config.isPaused))
    }

    public func upsertMapping(_ mapping: ButtonMapping, replaceConflicts: Bool = false) {
        if mapping.isEnabled && replaceConflicts {
            for i in config.mappings.indices {
                if config.mappings[i].id != mapping.id
                    && config.mappings[i].isEnabled
                    && config.mappings[i].trigger == mapping.trigger {
                    config.mappings[i].isEnabled = false
                }
            }
            if mapping.trigger.buttonNumber == 2 && mapping.trigger.modifiers.isEmpty {
                config.radialLauncher.middleClickOpensWheel = false
            }
        }
        if let idx = config.mappings.firstIndex(where: { $0.id == mapping.id }) {
            config.mappings[idx] = mapping
        } else {
            config.mappings.append(mapping)
        }
        persistAndSync()
    }

    public func toggleMapping(id: UUID) {
        guard let idx = config.mappings.firstIndex(where: { $0.id == id }) else { return }
        let willEnable = !config.mappings[idx].isEnabled
        if willEnable {
            let trigger = config.mappings[idx].trigger
            for i in config.mappings.indices where i != idx {
                if config.mappings[i].isEnabled && config.mappings[i].trigger == trigger {
                    config.mappings[i].isEnabled = false
                }
            }
            if trigger.buttonNumber == 2 && trigger.modifiers.isEmpty {
                config.radialLauncher.middleClickOpensWheel = false
            }
        }
        config.mappings[idx].isEnabled = willEnable
        persistAndSync()
    }

    public func deleteMapping(id: UUID) {
        config.mappings.removeAll { $0.id == id }
        persistAndSync()
    }

    public func applyPreset(_ preset: MappingPreset) {
        config.mappings = preset.mappings
        config.isPaused = false
        persistAndSync()
        startEngineIfPermitted()
        statusMessage = L10n.presetApplied(preset.title)
        showHudIfEnabled(.mappingPresetApplied(preset))
    }

    public func applyScrollPreset(_ preset: ScrollPreset) {
        updateScrollConfig { scroll in
            preset.apply(to: &scroll)
        }
        statusMessage = L10n.presetApplied(preset.title)
        showHudIfEnabled(.scrollPresetApplied(preset))
    }

    public func updateTheme(_ mutate: (inout ThemeConfig) -> Void) {
        mutate(&config.theme)
        AppLanguage.setOverride(config.theme.languageOverride)
        persistAndSync()
    }

    public func setLanguageOverride(_ language: AppLanguage?) {
        config.theme.languageOverride = language
        AppLanguage.setOverride(language)
        languageRenderToken = UUID()
        persistAndSync()
    }

    /// macOS'a tanımlı varsayılan Mail uygulamasını To: koray.mers@outlook.com ile açar.
    public func openDirectEmailToDeveloper() {
        guard let url = DeveloperContact.directEmailURL(subject: "SideClick Feedback") else { return }
        NSWorkspace.shared.open(url)
    }

    /// Aynı tuş+modifiye kombinasyonunda etkin olan çakışan kuralın (veya Orta Tık App Wheel anahtarının) adını döndürür.
    public func conflictingActionTitle(for trigger: MouseTrigger, excluding id: UUID?) -> String? {
        if trigger.buttonNumber == 2
            && trigger.modifiers.isEmpty
            && config.radialLauncher.isEnabled
            && config.radialLauncher.middleClickOpensWheel {
            return SystemAction.openAppWheel.title
        }
        if let match = config.mappings.first(where: { mapping in
            mapping.id != id
                && mapping.isEnabled
                && mapping.trigger == trigger
        }) {
            return match.action.displayTitle
        }
        return nil
    }

    // MARK: - Scroll Mutations (Mos)

    public func toggleSmoothScroll() {
        config.scroll.smoothScrollEnabled.toggle()
        persistAndSync()
        showHudIfEnabled(.smoothScrollToggled(enabled: config.scroll.smoothScrollEnabled))
    }

    public func toggleReverseScroll() {
        config.scroll.reverseScrollEnabled.toggle()
        persistAndSync()
        showHudIfEnabled(.reverseScrollToggled(enabled: config.scroll.reverseScrollEnabled))
    }

    public func updateScrollConfig(_ mutate: (inout ScrollConfig) -> Void) {
        mutate(&config.scroll)
        persistAndSync()
    }

    public func resetScrollDefaults() {
        config.scroll = ScrollConfig()
        persistAndSync()
        statusMessage = L10n.text(.statusScrollDefaultsRestored)
    }

    // MARK: - Exception Mutations (Mos Blacklist/Whitelist)

    public func setExceptionMode(_ mode: ExceptionListMode) {
        config.exceptions.mode = mode
        persistAndSync()
    }

    public func upsertException(_ exception: AppException) {
        if let idx = config.exceptions.apps.firstIndex(where: {
            $0.id == exception.id || $0.bundleIdentifier == exception.bundleIdentifier
        }) {
            config.exceptions.apps[idx] = exception
        } else {
            config.exceptions.apps.append(exception)
        }
        persistAndSync()
    }

    public func deleteException(id: UUID) {
        config.exceptions.apps.removeAll { $0.id == id }
        persistAndSync()
    }

    public func addFrontmostAppAsException() {
        guard let bundleId = frontmostApp.bundleIdentifier,
              bundleId != Bundle.main.bundleIdentifier else {
            return
        }
        let defaultSmooth = (config.exceptions.mode == .whitelist)
        let exception = AppException(
            bundleIdentifier: bundleId,
            appName: frontmostApp.appName,
            appPath: frontmostApp.bundlePath,
            smoothScrollEnabled: defaultSmooth,
            reverseScrollEnabled: true,
            buttonRemappingEnabled: true
        )
        upsertException(exception)
        statusMessage = L10n.exceptionAdded(frontmostApp.appName)
    }

    public func pickApplicationExceptionWithPanel() {
        let panel = NSOpenPanel()
        panel.title = L10n.text(.statusPickAppTitle)
        panel.directoryURL = URL(fileURLWithPath: "/Applications", isDirectory: true)
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false

        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard let bundle = Bundle(url: url), let bundleId = bundle.bundleIdentifier else {
            statusMessage = L10n.text(.statusAppBundleError)
            return
        }

        let name = (bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
            ?? (bundle.object(forInfoDictionaryKey: "CFBundleName") as? String)
            ?? url.deletingPathExtension().lastPathComponent

        let defaultSmooth = (config.exceptions.mode == .whitelist)
        let exception = AppException(
            bundleIdentifier: bundleId,
            appName: name,
            appPath: url.path,
            smoothScrollEnabled: defaultSmooth,
            reverseScrollEnabled: true,
            buttonRemappingEnabled: true
        )
        upsertException(exception)
        statusMessage = L10n.exceptionAdded(name)
    }

    public func runningUserApplications() -> [FrontmostAppInfo] {
        let ownBundleIdLower = (Bundle.main.bundleIdentifier ?? "com.sideclick.app").lowercased()
        let ownPID = ProcessInfo.processInfo.processIdentifier
        let apps = NSWorkspace.shared.runningApplications
            .filter { app in
                guard app.activationPolicy == .regular,
                      app.processIdentifier != ownPID,
                      let bid = app.bundleIdentifier,
                      bid.lowercased() != ownBundleIdLower else {
                    return false
                }
                return true
            }
            .map { app in
                FrontmostAppInfo(
                    bundleIdentifier: app.bundleIdentifier,
                    appName: app.localizedName ?? app.bundleIdentifier ?? L10n.text(.statusUnknownApp),
                    bundlePath: app.bundleURL?.path
                )
            }

        var seen = Set<String>()
        return apps.filter { info in
            guard let id = info.bundleIdentifier else { return false }
            return seen.insert(id.lowercased()).inserted
        }
        .sorted { $0.appName.localizedCaseInsensitiveCompare($1.appName) == .orderedAscending }
    }

    /// Scans standard macOS application folders off the main thread and caches the result.
    public func refreshInstalledApplications() async {
        let ownBundleId = Bundle.main.bundleIdentifier ?? "com.sideclick.app"
        let scanned = await Task.detached(priority: .userInitiated) {
            InstalledApplicationScanner.scanInstalledApplications(excludingBundleIdentifier: ownBundleId)
        }.value
        guard !Task.isCancelled else { return }
        self.installedApplications = scanned
        self.hasLoadedInstalledApplications = true
    }

    /// Merged, deduplicated catalog of running user apps and cached installed macOS bundles.
    public func discoveredApplicationsForPicker() -> [DiscoveredAppInfo] {
        InstalledApplicationScanner.merge(
            running: runningUserApplications(),
            installed: installedApplications,
            excludingBundleIdentifier: Bundle.main.bundleIdentifier ?? "com.sideclick.app"
        )
    }

    #if DEBUG
    func seedPreviewInstalledApplications(_ apps: [FrontmostAppInfo]) {
        self.installedApplications = apps
        self.hasLoadedInstalledApplications = true
    }
    #endif

    // MARK: - App Wheel (Radial Launcher)

    private func handleFnTriggerAction(_ action: FnTriggerAction) {
        switch action {
        case .none:
            break
        case .openWheel:
            openAppWheel()
        case .commitAndCloseWheel:
            radialLauncherController.handleHoldReleaseCommit()
        case .cancelWheel:
            radialLauncherController.cancelAndClose()
        case .toggleWheel:
            toggleAppWheel()
        }
    }

    private func syncAppWheelHotkey() {
        guard config.radialLauncher.isEnabled,
              !config.isPaused,
              case .keyCombo(let combo) = config.radialLauncher.trigger else {
            globalHotkeyManager.unregisterAppWheelHotkey()
            return
        }
        _ = globalHotkeyManager.registerAppWheelHotkey(combo)
    }

    public func openAppWheel() {
        guard config.radialLauncher.isEnabled, !config.isPaused else { return }
        radialLauncherController.open(config: config.radialLauncher, theme: config.theme)
    }

    public func toggleAppWheel() {
        guard config.radialLauncher.isEnabled, !config.isPaused else { return }
        radialLauncherController.toggle(config: config.radialLauncher, theme: config.theme)
    }

    /// Ayarlar sekmesindeki "Test Wheel" butonu veya menü çubuğundan anında test etmek için tekerleği açar.
    public func testOpenAppWheel() {
        radialLauncherController.open(config: config.radialLauncher, theme: config.theme)
    }

    public func updateRadialLauncher(debounceSave: Bool = false, _ mutate: (inout RadialLauncherConfig) -> Void) {
        mutate(&config.radialLauncher)
        if debounceSave {
            syncRuntimeOnly()
            scheduleDebouncedSave()
        } else {
            persistAndSync()
        }
    }

    @discardableResult
    public func setRadialTrigger(_ trigger: RadialTriggerKind) -> Bool {
        if case .keyCombo(let combo) = trigger, !GlobalHotkeyManager.isValidGlobalHotkey(combo) {
            return false
        }
        config.radialLauncher.trigger = trigger
        persistAndSync()
        return true
    }

    public func addRadialItem(_ item: RadialWheelItem) {
        guard config.radialLauncher.items.count < RadialLauncherConfig.maxItemsCount else { return }
        let alreadyExists = config.radialLauncher.items.contains { existing in
            if let bid = item.bundleIdentifier, let existingBid = existing.bundleIdentifier,
               bid.caseInsensitiveCompare(existingBid) == .orderedSame {
                return true
            }
            if let path = item.path, let existingPath = existing.path,
               path == existingPath {
                return true
            }
            return false
        }
        guard !alreadyExists else { return }
        config.radialLauncher.items.append(item)
        persistAndSync()
    }

    public func addRadialItemFromURL(_ url: URL) {
        guard let item = AppLauncherService.makeItem(from: url) else { return }
        addRadialItem(item)
    }

    public func addRadialAppWithPanel() {
        let panel = NSOpenPanel()
        panel.title = L10n.text(.wheelAddAppButton)
        panel.directoryURL = URL(fileURLWithPath: "/Applications", isDirectory: true)
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.canChooseFiles = true

        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            addRadialItemFromURL(url)
        }
    }

    public func addRadialFileOrFolderWithPanel() {
        let panel = NSOpenPanel()
        panel.title = L10n.text(.wheelAddFileOrFolderButton)
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = true
        panel.canChooseFiles = true

        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            addRadialItemFromURL(url)
        }
    }

    public func addRunningAppToWheel(_ app: FrontmostAppInfo) {
        let item = RadialWheelItem(
            kind: .application,
            displayName: app.appName,
            bundleIdentifier: app.bundleIdentifier,
            path: app.bundlePath
        )
        addRadialItem(item)
    }

    public func updateRadialItem(_ item: RadialWheelItem) {
        guard let idx = config.radialLauncher.items.firstIndex(where: { $0.id == item.id }) else { return }
        config.radialLauncher.items[idx] = item
        persistAndSync()
    }

    public func removeRadialItem(id: UUID) {
        config.radialLauncher.items.removeAll { $0.id == id }
        persistAndSync()
    }

    public func moveRadialItem(id: UUID, offset: Int) {
        guard let currentIndex = config.radialLauncher.items.firstIndex(where: { $0.id == id }) else { return }
        let targetIndex = max(0, min(config.radialLauncher.items.count - 1, currentIndex + offset))
        guard targetIndex != currentIndex else { return }
        let item = config.radialLauncher.items.remove(at: currentIndex)
        config.radialLauncher.items.insert(item, at: targetIndex)
        persistAndSync()
    }

    public func resetRadialDefaults() {
        config.radialLauncher.items = RadialLauncherConfig.defaultPoCItems()
        persistAndSync()
    }

    public func resetRadialAllSettings() {
        config.radialLauncher = RadialLauncherConfig()
        config.appWheelDynamicModes = AppWheelDynamicModesConfig()
        persistAndSync()
    }

    // MARK: - Hover-to-Focus & Dynamic App Wheel Rings

    public func updateHoverToFocus(debounceSave: Bool = false, _ mutate: (inout HoverToFocusConfig) -> Void) {
        mutate(&config.hoverToFocus)
        if debounceSave {
            syncRuntimeOnly()
            scheduleDebouncedSave()
        } else {
            persistAndSync()
        }
    }

    public func addHoverExcludedApp(bundleIdentifier: String) {
        let trimmed = bundleIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let exists = config.hoverToFocus.excludedBundleIds.contains {
            $0.caseInsensitiveCompare(trimmed) == .orderedSame
        }
        guard !exists else { return }
        config.hoverToFocus.excludedBundleIds.append(trimmed)
        persistAndSync()
    }

    public func removeHoverExcludedApp(bundleIdentifier: String) {
        config.hoverToFocus.excludedBundleIds.removeAll {
            $0.caseInsensitiveCompare(bundleIdentifier) == .orderedSame
        }
        persistAndSync()
    }

    public func pickHoverExcludedAppWithPanel() {
        let panel = NSOpenPanel()
        panel.title = L10n.text(.statusPickAppTitle)
        panel.directoryURL = URL(fileURLWithPath: "/Applications", isDirectory: true)
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true

        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard let bundle = Bundle(url: url), let bid = bundle.bundleIdentifier else {
            statusMessage = L10n.text(.statusAppBundleError)
            return
        }
        addHoverExcludedApp(bundleIdentifier: bid)
    }

    public func updateDynamicWheelModes(_ mutate: (inout AppWheelDynamicModesConfig) -> Void) {
        mutate(&config.appWheelDynamicModes)
        if config.radialLauncher.sourceMode == .clipboard && !config.appWheelDynamicModes.clipboardRingEnabled {
            config.radialLauncher.sourceMode = .customItems
        }
        if config.radialLauncher.sourceMode == .downloads && !config.appWheelDynamicModes.downloadsRingEnabled {
            config.radialLauncher.sourceMode = .customItems
        }
        persistAndSync()
    }

    public func clearClipboardHistory() {
        clipboardHistoryManager.clear()
        clipboardEntries = []
        statusMessage = L10n.text(.wheelClipboardClearedNotice)
    }

    private func syncDynamicWheelWatchers() {
        let dyn = config.appWheelDynamicModes
        let wheelActive = !config.isPaused && !showOnboarding && config.radialLauncher.isEnabled

        clipboardHistoryManager.maxItems = dyn.clipboardMaxItems
        if wheelActive && dyn.clipboardRingEnabled {
            clipboardHistoryManager.startMonitoring()
            clipboardEntries = clipboardHistoryManager.entries
        } else {
            clipboardHistoryManager.stopMonitoring()
            if !dyn.clipboardRingEnabled {
                clipboardHistoryManager.clear()
                clipboardEntries = []
            }
        }

        downloadsWatcher.maxItems = dyn.downloadsMaxItems
        if wheelActive && dyn.downloadsRingEnabled {
            let status = downloadsWatcher.startWatching()
            downloadsAccessStatus = status
            recentDownloads = downloadsWatcher.entries
            if status == .permissionDenied {
                config.appWheelDynamicModes.downloadsRingEnabled = false
                if config.radialLauncher.sourceMode == .downloads {
                    config.radialLauncher.sourceMode = .customItems
                }
            }
        } else {
            let previousDenied = (downloadsAccessStatus == .permissionDenied)
            downloadsWatcher.stopWatching()
            recentDownloads = []
            downloadsAccessStatus = previousDenied ? .permissionDenied : .inactive
        }
    }

    public func applyRadialSizePreset(_ preset: RadialWheelSizePreset) {
        updateRadialLauncher { cfg in
            preset.apply(to: &cfg)
        }
    }

    public func exportRadialPaletteWithPanel() {
        let panel = NSSavePanel()
        panel.title = L10n.text(.wheelExportPaletteTooltip)
        panel.nameFieldStringValue = "sideclick-wheel-palette.json"
        panel.allowedContentTypes = [.json]

        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let data = try LaunchyWheelCodec.exportLaunchyJSON(config.radialLauncher.items)
            try data.write(to: url, options: [.atomic])
            statusMessage = L10n.exportedFile(url.lastPathComponent)
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    public func importRadialPaletteWithPanel() {
        let panel = NSOpenPanel()
        panel.title = L10n.text(.wheelImportPaletteTooltip)
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false

        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let data = try configStore.readBoundedData(from: url)
            let importedItems = try LaunchyWheelCodec.importItems(from: data)
            config.radialLauncher.items = importedItems
            persistAndSync()
            statusMessage = L10n.importedPaletteSummary(count: importedItems.count, fileName: url.lastPathComponent)
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    // MARK: - Persistence & Import/Export

    public func resetToDefaults() {
        config = AppConfig()
        persistAndSync()
        statusMessage = L10n.text(.statusDefaultsRestored)
    }

    private func syncRuntimeOnly() {
        UserDefaults.standard.set(!config.hideMenuBarIcon, forKey: Self.showMenuBarIconKey)
        eventTapManager.updateConfig(config)
        _ = globalHotkeyManager.register(config.pauseHotkey)
        syncAppWheelHotkey()
        syncDynamicWheelWatchers()
        if config.isPaused || !config.radialLauncher.isEnabled {
            radialLauncherController.cancelAndClose()
        }
        if config.isPaused || !config.pointer.isEnabled {
            pointerControlManager.restoreSystemDefaults()
        } else {
            _ = pointerControlManager.apply(config: config.pointer)
        }
        if config.isPaused || !config.macros.isEnabled {
            Task { await macroExecutionEngine.cancelActiveMacro() }
        }
        logitechController.updateConfig(config.logitechOptional)
        protectionIndicatorRuntime.sync(config: config.protectionIndicator, isPaused: config.isPaused)
        syncTextBarHotkeys()
        textBarRuntime.syncConfiguration()
        // Disable native symbolic hotkeys before Carbon registers Command+Tab.
        cmdTabRuntime.syncConfiguration()
        syncCmdTabHotkeys()
        dockPreviewRuntime.syncConfiguration()
        windowManagerRuntime.syncConfiguration()
        syncWindowManagerHotkeys()
    }

    public func updateWindowManagerConfig(_ mutate: (inout WindowManagerConfig) -> Void) {
        mutate(&config.windowManager)
        config.windowManager = WindowManagerConfigSanitizer.sanitize(config.windowManager)
        persistAndSync()
    }

    public func resetWindowManagerToDefaults() {
        config.windowManager = WindowManagerConfig()
        persistAndSync()
    }

    public func toggleWindowManagerIgnoredApp(bundleID: String) {
        let trimmed = bundleID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        updateWindowManagerConfig { wm in
            if let idx = wm.ignoredAppBundleIDs.firstIndex(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) {
                wm.ignoredAppBundleIDs.remove(at: idx)
            } else {
                wm.ignoredAppBundleIDs.append(trimmed)
            }
        }
    }

    private func syncWindowManagerHotkeys() {
        let wm = config.windowManager
        let frontIgnored = windowManagerRuntime.isAppIgnored(windowManagerRuntime.frontmostBundleID)
        let active = wm.isEnabled && !config.isPaused && permissionStatus.minimumGranted && !frontIgnored
        globalHotkeyManager.registerWindowManagerHotkeys(
            enabled: active,
            shortcuts: wm.shortcuts,
            todoToggle: wm.todoModeEnabled ? wm.todoToggleShortcut : nil,
            todoReflow: wm.todoModeEnabled ? wm.todoReflowShortcut : nil,
            stackBadgeToggle: wm.stackBadgeEnabled ? wm.stackBadgeToggleShortcut : nil,
            allowAnyShortcut: wm.allowAnyShortcut
        )
    }

    public func updateDockPreviewConfig(_ mutate: (inout DockPreviewConfig) -> Void) {
        mutate(&config.dockPreview)
        config.dockPreview = DockPreviewConfigSanitizer.sanitize(config.dockPreview)
        persistAndSync()
    }

    public func resetDockPreviewToDefaults() {
        config.dockPreview = DockPreviewConfig()
        persistAndSync()
    }

    public func updateCmdTabConfig(_ mutate: (inout CmdTabConfig) -> Void) {
        let wasEnabled = config.cmdTab.isEnabled
        mutate(&config.cmdTab)
        if !wasEnabled && config.cmdTab.isEnabled && config.cmdTab.nativeMode == .off {
            config.cmdTab.nativeMode = cmdTabRuntime.canOverrideNativeCommandTab ? .replace : .enhance
        }
        config.cmdTab = CmdTabConfigSanitizer.sanitize(config.cmdTab)
        persistAndSync()
    }

    public func resetCmdTabToDefaults() {
        config.cmdTab = CmdTabConfig()
        persistAndSync()
    }

    private func syncCmdTabHotkeys() {
        guard config.cmdTab.isEnabled && !config.isPaused else {
            globalHotkeyManager.registerCmdTabHotkeys([])
            return
        }
        var slots = config.cmdTab.shortcuts
            .filter(\.isEnabled)
            .map { (id: $0.id, combo: $0.trigger) }
        if config.cmdTab.overrideNativeCommandTab {
            let nativeCombo = KeyCombo(keyCode: UInt16(kVK_Tab), modifiers: [.command])
            if !slots.contains(where: { $0.combo == nativeCombo }) {
                slots.append((id: CmdTabConfig.nativeCommandTabSlotID, combo: nativeCombo))
            }
        }
        globalHotkeyManager.registerCmdTabHotkeys(slots)
    }

    public func updateTextBarConfig(_ mutate: (inout TextBarConfig) -> Void) {
        mutate(&config.textBar)
        config.textBar = TextBarSanitizer.sanitize(config.textBar)
        persistAndSync()
    }

    private func syncTextBarHotkeys() {
        guard config.textBar.isEnabled && !config.isPaused else {
            globalHotkeyManager.registerTextBarHotkeys(
                show: nil,
                search: nil,
                reopen: nil,
                individualActions: [:]
            )
            return
        }
        globalHotkeyManager.registerTextBarHotkeys(
            show: config.textBar.showWidgetHotkey,
            search: config.textBar.searchActionsHotkey,
            reopen: config.textBar.reopenLastResultHotkey,
            individualActions: config.textBar.individualActionHotkeys
        )
    }

    public func updateMacros(_ mutate: (inout MacroConfig) -> Void) {
        mutate(&config.macros)
        config.macros = config.macros.sanitized()
        persistAndSync()
    }

    public func addMacroTemplate(_ template: MacroDefinition) {
        updateMacros { cfg in
            cfg.isEnabled = true
            var copy = template
            copy.id = UUID()
            cfg.macros.append(copy)
        }
    }

    public func deleteMacro(id: UUID) {
        updateMacros { cfg in
            cfg.macros.removeAll { $0.id == id }
        }
    }

    public func runMacro(id: UUID) {
        guard config.macros.isEnabled, !config.isPaused,
              let macro = config.macros.macros.first(where: { $0.id == id }) else { return }
        Task { [weak self] in
            guard let self else { return }
            let outcome = await self.macroExecutionEngine.execute(macro)
            await MainActor.run {
                switch outcome {
                case .skippedSecureInput:
                    self.showHudIfEnabled(OSDHudNotification(
                        symbolName: "lock.shield",
                        title: MacrosStrings.text(.safetyNoticeSecureInputPaused)
                    ))
                case .cancelled:
                    self.showHudIfEnabled(OSDHudNotification(
                        symbolName: "stop.circle",
                        title: MacrosStrings.text(.safetyNoticeStoppedByEscape)
                    ))
                default:
                    break
                }
            }
        }
    }

    public func cancelActiveMacro() {
        Task { await macroExecutionEngine.cancelActiveMacro() }
    }

    public func resetMacrosToDefaults() {
        config.macros = MacroConfig()
        Task { await macroExecutionEngine.cancelActiveMacro() }
        persistAndSync()
    }

    public func updateAppWheel2(_ mutate: (inout AppWheel2Config) -> Void) {
        mutate(&config.appWheel2)
        config.appWheel2 = config.appWheel2.sanitized()
        persistAndSync()
    }

    public func grantDownloadsPermissionInline() {
        let state = permissionCoordinator.requestDownloadsPermission()
        if state == .granted {
            config.appWheelDynamicModes.downloadsRingEnabled = true
            persistAndSync()
        } else {
            _ = permissionCoordinator.openDownloadsSettings()
        }
    }

    public func updateDeviceProfiles(_ mutate: (inout DeviceProfilesConfig) -> Void) {
        mutate(&config.deviceProfiles)
        persistAndSync()
    }

    public func resetDeviceProfilesToDefaults() {
        config.deviceProfiles = DeviceProfilesConfig()
        persistAndSync()
    }

    public func updateAdvancedScroll(_ mutate: (inout AdvancedScrollConfig) -> Void) {
        mutate(&config.advancedScroll)
        config.advancedScroll = config.advancedScroll.sanitized()
        persistAndSync()
    }

    public func updateHorizontalTilt(_ mutate: (inout HorizontalTiltConfig) -> Void) {
        mutate(&config.horizontalTilt)
        config.horizontalTilt = config.horizontalTilt.sanitized()
        persistAndSync()
    }

    public func updateScreenEdgeScroll(_ mutate: (inout ScreenEdgeScrollConfig) -> Void) {
        mutate(&config.screenEdgeScroll)
        config.screenEdgeScroll = config.screenEdgeScroll.sanitized()
        persistAndSync()
    }

    public func resetAdvancedScrollAndEdgeDefaults() {
        config.advancedScroll = AdvancedScrollConfig()
        config.horizontalTilt = HorizontalTiltConfig()
        config.screenEdgeScroll = ScreenEdgeScrollConfig()
        persistAndSync()
    }

    public func rescanMouseHardware() {
        let scanned = mouseHardwareDetector.refreshNow()
        detectedMice = scanned
        detectedPrimaryMouse = scanned.first
        iohidDeviceWatcher.stop()
        iohidDeviceWatcher.start()
        watchedDevices = iohidDeviceWatcher.detectedDevices
    }

    public func updateLogitechOptional(_ mutate: (inout LogitechOptionalConfig) -> Void) {
        mutate(&config.logitechOptional)
        config.logitechOptional = config.logitechOptional.sanitized()
        persistAndSync()
    }

    public func resetLogitechOptionalToDefaults() {
        config.logitechOptional = LogitechOptionalConfig()
        persistAndSync()
    }

    public func updateProtectionIndicator(_ mutate: (inout ProtectionIndicatorConfig) -> Void) {
        mutate(&config.protectionIndicator)
        config.protectionIndicator = config.protectionIndicator.sanitized()
        persistAndSync()
    }

    public func addTrustedProtectionAppWithPanel() {
        let panel = NSOpenPanel()
        panel.title = ProtectionIndicatorStrings.text(.addAppButton)
        panel.allowedContentTypes = [.applicationBundle]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.directoryURL = URL(fileURLWithPath: "/Applications", isDirectory: true)
        guard panel.runModal() == .OK,
              let url = panel.url,
              let bundle = Bundle(url: url),
              let bundleID = bundle.bundleIdentifier,
              !bundleID.isEmpty else {
            return
        }
        updateProtectionIndicator { cfg in
            if !cfg.trustedClientIDs.contains(bundleID) {
                cfg.trustedClientIDs.append(bundleID)
            }
        }
        protectionIndicatorRuntime.setTrusted(true, for: bundleID, config: config.protectionIndicator)
    }

    public func setTrustedProtectionApp(_ isTrusted: Bool, id: String) {
        updateProtectionIndicator { cfg in
            if isTrusted {
                if !cfg.trustedClientIDs.contains(id) {
                    cfg.trustedClientIDs.append(id)
                }
            } else {
                cfg.trustedClientIDs.removeAll { $0 == id }
            }
        }
        protectionIndicatorRuntime.setTrusted(isTrusted, for: id, config: config.protectionIndicator)
    }

    public func removeTrustedProtectionApp(id: String) {
        updateProtectionIndicator { cfg in
            cfg.trustedClientIDs.removeAll { $0 == id }
        }
        protectionIndicatorRuntime.setTrusted(false, for: id, config: config.protectionIndicator)
    }

    public func restoreProtectionIndicatorDefaults() {
        _ = protectionIndicatorRuntime.restoreMacOSDefaults()
        config.protectionIndicator = ProtectionIndicatorConfig()
        persistAndSync()
        statusMessage = ProtectionIndicatorStrings.text(.restoreSuccessNotice)
    }

    public func resetProtectionIndicatorToDefaults() {
        _ = protectionIndicatorRuntime.restoreMacOSDefaults()
        config.protectionIndicator = ProtectionIndicatorConfig()
        persistAndSync()
    }

    public func refreshMenuBarHoverState() {
        let configured = config.menuBarShowItemsOnHover
        Task { @MainActor in
            if let actual = await menuBarHoverRuntime.refreshReadOnly(configuredEnabled: configured),
               actual != config.menuBarShowItemsOnHover {
                config.menuBarShowItemsOnHover = actual
                persistAndSync()
            }
        }
    }

    public func setMenuBarShowItemsOnHover(_ enabled: Bool) {
        Task { @MainActor in
            if await menuBarHoverRuntime.setEnabled(enabled) {
                config.menuBarShowItemsOnHover = enabled
                persistAndSync()
                statusMessage = enabled
                    ? MenuBarHoverStrings.text(.statusActive)
                    : MenuBarHoverStrings.text(.statusDefault)
            }
        }
    }

    public func grantMenuBarHoverAccessAndRetry() {
        let fallback = config.menuBarShowItemsOnHover
        Task { @MainActor in
            let target = menuBarHoverRuntime.desiredStatePendingPermission ?? fallback
            if await menuBarHoverRuntime.grantScopedAccessAndRetry(fallbackTarget: fallback) {
                config.menuBarShowItemsOnHover = target
                persistAndSync()
                statusMessage = target
                    ? MenuBarHoverStrings.text(.statusActive)
                    : MenuBarHoverStrings.text(.statusDefault)
            }
        }
    }

    public func retryMenuBarHoverPendingAction() {
        let fallback = config.menuBarShowItemsOnHover
        Task { @MainActor in
            let target = menuBarHoverRuntime.desiredStatePendingPermission ?? fallback
            if await menuBarHoverRuntime.retryPendingAction(fallbackTarget: fallback) {
                config.menuBarShowItemsOnHover = target
                persistAndSync()
                statusMessage = target
                    ? MenuBarHoverStrings.text(.statusActive)
                    : MenuBarHoverStrings.text(.statusDefault)
            }
        }
    }

    public func openMenuBarHoverPrivacySettings() {
        menuBarHoverRuntime.openPrivacySettings()
    }

    public func exportBackupWithPanel(scope: BackupExportScope) {
        let panel = NSSavePanel()
        panel.title = BackupStrings.text(.exportFullBackup)
        panel.nameFieldStringValue = "sideclick-\(scope.rawValue).\(SideClickBackupEnvelope.fileExtension)"
        panel.allowedContentTypes = [.json]

        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let data = try SideClickBackupCodec.exportBackup(
                from: config,
                scope: scope,
                appVersion: Self.currentAppVersion
            )
            try data.write(to: url, options: [.atomic])
            statusMessage = L10n.exportedFile(url.lastPathComponent)
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    public func importBackupWithPanel() {
        let panel = NSOpenPanel()
        panel.title = BackupStrings.text(.importBackup)
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false

        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let data = try configStore.readBoundedData(from: url)
            let inspection = try SideClickBackupCodec.inspectImport(from: data)
            var confirmed = !inspection.requiresExplicitConfirmation
            if inspection.requiresExplicitConfirmation {
                let alert = NSAlert()
                alert.alertStyle = .warning
                alert.messageText = BackupStrings.text(.reviewSensitiveActionsTitle)
                let details = inspection.dangerousFindings
                    .prefix(8)
                    .map { "• \($0.kind.title): \($0.sourceLabel)" }
                    .joined(separator: "\n")
                alert.informativeText = "\(BackupStrings.text(.reviewSensitiveActionsMessage))\n\n\(details)"
                alert.addButton(withTitle: BackupStrings.text(.importAnyway))
                alert.addButton(withTitle: BackupStrings.text(.cancelImport))
                NSApp.activate(ignoringOtherApps: true)
                confirmed = (alert.runModal() == .alertFirstButtonReturn)
            }
            guard confirmed else { return }
            let merged = try SideClickBackupCodec.applyImport(
                inspection,
                onto: config,
                userConfirmedDangerousActions: confirmed
            )
            config = merged
            persistAndSync()
            statusMessage = BackupStrings.text(.backupImportedSuccessfully)
        } catch {
            statusMessage = BackupStrings.text(.invalidBackupFile)
        }
    }

    public func updateGestures(_ mutate: (inout GestureConfig) -> Void) {
        mutate(&config.gestures)
        persistAndSync()
    }

    public func resetGesturesToDefaults() {
        config.gestures = GestureConfig()
        persistAndSync()
    }

    public func previewGestureCompass() {
        let center = NSEvent.mouseLocation
        let sampleSlots: [CompassDirectionSlot] = [
            CompassDirectionSlot(id: "up", angleDegrees: 270, label: GesturesStrings.text(.directionUp), symbolName: "arrow.up", isActive: true),
            CompassDirectionSlot(id: "right", angleDegrees: 0, label: GesturesStrings.text(.directionRight), symbolName: "arrow.right", isActive: false),
            CompassDirectionSlot(id: "down", angleDegrees: 90, label: GesturesStrings.text(.directionDown), symbolName: "arrow.down", isActive: false),
            CompassDirectionSlot(id: "left", angleDegrees: 180, label: GesturesStrings.text(.directionLeft), symbolName: "arrow.left", isActive: false)
        ]
        let previewState = CompassHUDState(
            isVisible: true,
            anchorPoint: center,
            currentPoint: CGPoint(x: center.x, y: center.y + 42),
            activeSlotId: "up",
            activeActionTitle: SystemAction.missionControl.title,
            slots: sampleSlots,
            showMotionTrail: config.gestures.showMotionTrail,
            trailPoints: [center, CGPoint(x: center.x, y: center.y + 42)]
        )
        gestureCompassHUDController.show(state: previewState, theme: config.theme)
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(1200))
            self?.gestureCompassHUDController.dismiss(animated: true)
        }
    }

    public func updatePointer(_ mutate: (inout PointerConfig) -> Void) {
        mutate(&config.pointer)
        config.pointer = config.pointer.sanitized()
        persistAndSync()
    }

    public func applyPointerPreset(_ preset: PointerPreset) {
        updatePointer { cfg in
            preset.apply(to: &cfg)
        }
    }

    public func resetPointerToDefaults() {
        config.pointer = PointerConfig()
        pointerControlManager.restoreSystemDefaults()
        persistAndSync()
    }

    private func scheduleDebouncedSave() {
        pendingSaveTask?.cancel()
        pendingSaveTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled, let self else { return }
            self.pendingSaveTask = nil
            do {
                try self.configStore.save(self.config)
            } catch {
                self.statusMessage = error.localizedDescription
            }
        }
    }

    private func persistAndSync() {
        pendingSaveTask?.cancel()
        pendingSaveTask = nil
        syncRuntimeOnly()
        do {
            try configStore.save(config)
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    public func exportConfigWithPanel() {
        let panel = NSSavePanel()
        panel.title = L10n.text(.statusExportTitle)
        panel.nameFieldStringValue = "sideclick-config.json"
        panel.allowedContentTypes = [.json]

        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let data = try configStore.exportData(for: config)
            try data.write(to: url, options: [.atomic])
            statusMessage = L10n.exportedFile(url.lastPathComponent)
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    public func importConfigWithPanel() {
        let panel = NSOpenPanel()
        panel.title = L10n.text(.statusImportTitle)
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false

        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let data = try configStore.readBoundedData(from: url)
            let imported = try configStore.importConfig(from: data)
            config = imported
            persistAndSync()
            statusMessage = L10n.importedSummary(mappings: imported.mappings.count, exceptions: imported.exceptions.apps.count)
        } catch {
            statusMessage = error.localizedDescription
        }
    }
}
