import AppKit
import CoreGraphics
import Foundation

/// EventTapManager'ın çalışma durumu.
public enum EventTapState: Equatable, Sendable {
    case stopped
    case running
    case failedToCreateTap
}

/// Sistem genelindeki fare buton tıklamalarını ve harici fare kaydırma olaylarını yakalayan CGEventTap yöneticisi.
public final class EventTapManager: @unchecked Sendable {
    private let lock = NSLock()
    private var config: AppConfig
    private var isCapturingButton: Bool = false
    private var consumedButtons: Set<Int> = []
    private var isMonitorLoggingEnabled: Bool = false
    private var fnStateMachine = FnTriggerStateMachine()
    private var wheelHoldMouseButton: Int?

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var wakeObserver: NSObjectProtocol?

    public let activeAppObserver: ActiveAppObserver
    public let scrollEngine: ScrollEngine
    public let windowFocusManager: WindowFocusManager

    public var onButtonCaptured: (@Sendable (MouseTrigger) -> Void)?
    public var onMouseButtonActivity: (@Sendable (Int, Bool) -> Void)?
    public var onMappingTriggered: (@Sendable (ButtonMapping) -> Void)?
    public var onInternalAction: (@Sendable (SystemAction) -> Void)?
    public var onFnTriggerAction: (@Sendable (FnTriggerAction) -> Void)?
    public var onMonitorEntry: (@Sendable (MouseMonitorEntry) -> Void)?
    public var onStateChanged: (@Sendable (EventTapState) -> Void)?

    public private(set) var state: EventTapState = .stopped {
        didSet {
            let newState = state
            if let callback = onStateChanged {
                DispatchQueue.main.async {
                    callback(newState)
                }
            }
        }
    }

    public init(
        config: AppConfig,
        activeAppObserver: ActiveAppObserver = ActiveAppObserver(),
        scrollEngine: ScrollEngine = ScrollEngine(),
        windowFocusManager: WindowFocusManager = WindowFocusManager()
    ) {
        self.config = config
        self.activeAppObserver = activeAppObserver
        self.scrollEngine = scrollEngine
        self.windowFocusManager = windowFocusManager

        self.windowFocusManager.onAutoRaiseTriggered = { [weak self] autoEvent in
            guard let self else { return }
            self.lock.lock()
            let logMonitor = self.isMonitorLoggingEnabled
            self.lock.unlock()
            guard logMonitor else { return }
            let modeLabel = autoEvent.triggerMode.title
            self.emitMonitorEntry(
                kind: .autoRaise,
                summary: "\(L10n.text(.monitorDetailAutoRaiseTriggered)): \(autoEvent.targetAppName)",
                detail: modeLabel,
                appName: autoEvent.targetAppName
            )
        }
    }

    deinit {
        stop()
    }

    public func updateConfig(_ newConfig: AppConfig) {
        lock.lock()
        let wasPaused = self.config.isPaused
        let mappingsChanged = self.config.mappings != newConfig.mappings
        let shouldCancelFn = (newConfig.isPaused || !newConfig.radialLauncher.isEnabled || !newConfig.radialLauncher.trigger.isFnKey)
            && fnStateMachine.isWheelActiveFromFn
        if newConfig.isPaused || !newConfig.radialLauncher.isEnabled || !newConfig.radialLauncher.trigger.isFnKey {
            fnStateMachine.reset()
        }
        let shouldCancelMouseWheel = (newConfig.isPaused || !newConfig.radialLauncher.isEnabled) && wheelHoldMouseButton != nil
        if newConfig.isPaused || !newConfig.radialLauncher.isEnabled {
            wheelHoldMouseButton = nil
        }
        self.config = newConfig
        if mappingsChanged || newConfig.isPaused {
            self.consumedButtons.removeAll()
        }
        lock.unlock()

        if (shouldCancelFn || shouldCancelMouseWheel), let fnCallback = onFnTriggerAction {
            DispatchQueue.main.async {
                fnCallback(.cancelWheel)
            }
        }

        if newConfig.isPaused || !newConfig.scroll.smoothScrollEnabled {
            scrollEngine.stop()
        }
        windowFocusManager.syncHoverMonitor(config: newConfig, isEngineRunning: state == .running)
        // Yalnızca duraklatmadan çıkıldığında veya kısayollar değiştiğinde tap'i yeniden etkinleştir (her slider hareketinde IPC yapma).
        if let tap = eventTap, !newConfig.isPaused, (wasPaused || mappingsChanged) {
            CGEvent.tapEnable(tap: tap, enable: true)
        }
    }

    public func setButtonCaptureMode(_ enabled: Bool) {
        lock.lock()
        self.isCapturingButton = enabled
        lock.unlock()
    }

    public func setMonitorLoggingEnabled(_ enabled: Bool) {
        lock.lock()
        self.isMonitorLoggingEnabled = enabled
        lock.unlock()
    }

    @discardableResult
    public func start() -> Bool {
        if eventTap != nil {
            if let tap = eventTap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            state = .running
            return true
        }

        let mask: CGEventMask =
            (1 << CGEventType.otherMouseDown.rawValue) |
            (1 << CGEventType.otherMouseUp.rawValue) |
            (1 << CGEventType.scrollWheel.rawValue) |
            (1 << CGEventType.flagsChanged.rawValue)

        let userInfo = Unmanaged.passUnretained(self).toOpaque()

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: EventTapManager.tapCallback,
            userInfo: userInfo
        ) else {
            state = .failedToCreateTap
            return false
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        self.eventTap = tap
        self.runLoopSource = source
        self.state = .running
        self.lock.lock()
        let activeCfg = self.config
        self.lock.unlock()
        self.windowFocusManager.syncHoverMonitor(config: activeCfg, isEngineRunning: true)

        observeSystemWake()
        return true
    }

    public func stop() {
        scrollEngine.stop()
        windowFocusManager.stopHoverMonitor()
        windowFocusManager.cancelPendingHover()

        if let observer = wakeObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
            wakeObserver = nil
        }

        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
            eventTap = nil
        }

        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
            runLoopSource = nil
        }

        lock.lock()
        consumedButtons.removeAll()
        fnStateMachine.reset()
        wheelHoldMouseButton = nil
        lock.unlock()

        state = .stopped
    }

    private func observeSystemWake() {
        guard wakeObserver == nil else { return }
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self, let tap = self.eventTap else { return }
            self.scrollEngine.stop()
            CGEvent.tapEnable(tap: tap, enable: true)
        }
    }

    private static let tapCallback: CGEventTapCallBack = { _, type, event, userInfo in
        guard let userInfo else {
            return Unmanaged.passUnretained(event)
        }
        let manager = Unmanaged<EventTapManager>.fromOpaque(userInfo).takeUnretainedValue()
        return manager.handleEvent(type: type, event: event)
    }

    private func handleEvent(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        // macOS güvenlik nedeniyle tap'i devre dışı bırakırsa anında yeniden etkinleştir.
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = eventTap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            return Unmanaged.passUnretained(event)
        }

        // Kendi ürettiğimiz sentetik olayları sonsuz döngüye girmemek için pas geç.
        if event.getIntegerValueField(.eventSourceUserData) == SideClickConstants.syntheticEventTag {
            return Unmanaged.passUnretained(event)
        }

        let modifiers = ModifierFlags(cgEventFlags: event.flags)
        let frontApp = activeAppObserver.frontmostApp

        // Kilit altında hızlı durum okuması.
        lock.lock()
        let capturing = isCapturingButton
        let currentConfig = config
        let logMonitor = isMonitorLoggingEnabled
        lock.unlock()

        // 0. Yardımcı Tuş (Modifier / Fn) Değişimi — Yalnızca App Wheel Fn (Globe) tetikleyicisi için (asla keyDown dinlemez).
        if type == .flagsChanged {
            let isFnPressed = event.flags.contains(.maskSecondaryFn)
            let hasOtherModifiers = !modifiers.isEmpty
            let fnEnabled = currentConfig.radialLauncher.isEnabled
                && currentConfig.radialLauncher.trigger.isFnKey
                && !currentConfig.isPaused
                && !capturing

            lock.lock()
            let fnAction = fnStateMachine.handleFlagsChanged(
                isFnPressed: isFnPressed,
                hasOtherModifiers: hasOtherModifiers,
                mode: currentConfig.radialLauncher.activationMode,
                isEnabled: fnEnabled,
                doublePressToTrigger: currentConfig.radialLauncher.doublePressToTrigger,
                timestamp: ProcessInfo.processInfo.systemUptime
            )
            lock.unlock()

            if fnAction != .none, let fnCallback = onFnTriggerAction {
                DispatchQueue.main.async {
                    fnCallback(fnAction)
                }
            }
            return Unmanaged.passUnretained(event)
        }

        let policy = EffectiveAppPolicy.resolve(bundleIdentifier: frontApp.bundleIdentifier, config: currentConfig)

        // A. Fare Tekerleği (Scroll) Olayları — Mos Tarzı Smooth / Reverse / Dash / Toggle + Scroll-to-Focus
        if type == .scrollWheel {
            let momentumPhase = event.getIntegerValueField(.scrollWheelEventMomentumPhase)
            if momentumPhase == 0 {
                let rawCheckY = event.getIntegerValueField(.scrollWheelEventDeltaAxis1)
                let rawCheckX = event.getIntegerValueField(.scrollWheelEventDeltaAxis2)
                if rawCheckY != 0 || rawCheckX != 0 {
                    windowFocusManager.handleScrollEvent(at: event.location, config: currentConfig)
                }
            }

            let result = scrollEngine.handleScrollEvent(
                event,
                modifiers: modifiers,
                scrollConfig: currentConfig.scroll,
                policy: policy
            )

            if logMonitor {
                let rawY = event.getIntegerValueField(.scrollWheelEventDeltaAxis1)
                let rawX = event.getIntegerValueField(.scrollWheelEventDeltaAxis2)
                if rawY != 0 || rawX != 0 {
                    let isContinuous = event.getIntegerValueField(.scrollWheelEventIsContinuous) != 0
                    let kind: MouseMonitorEntry.Kind = (result == .consume && policy.smoothScrollEnabled) ? .scrollSmooth : .scrollRaw
                    let sourceTag = isContinuous ? L10n.text(.monitorSourceTrackpad) : L10n.text(.monitorSourceMouse)
                    let detailText: String
                    if result == .consume {
                        detailText = policy.smoothScrollEnabled
                            ? L10n.text(.monitorDetailSmoothed)
                            : L10n.text(.monitorDetailTransformed)
                    } else {
                        detailText = L10n.text(.monitorDetailPassedThrough)
                    }
                    emitMonitorEntry(
                        kind: kind,
                        summary: "\(sourceTag) \(L10n.text(.monitorKindScrollRaw)) (Y:\(rawY), X:\(rawX))",
                        detail: detailText,
                        appName: frontApp.appName
                    )
                }
            }

            return result == .consume ? nil : Unmanaged.passUnretained(event)
        }

        // B. Fare Yan / Orta / Ekstra Buton Olayları
        let buttonNumber = Int(event.getIntegerValueField(.mouseEventButtonNumber))
        guard MouseButtonLabel.isRemappable(buttonNumber) else {
            return Unmanaged.passUnretained(event)
        }

        // İnteraktif Fare Şeması (Visual Mouse Map) canlı parlama geri bildirimi.
        if (type == .otherMouseDown || type == .otherMouseUp), let activityCallback = onMouseButtonActivity {
            let isDown = (type == .otherMouseDown)
            DispatchQueue.main.async {
                activityCallback(buttonNumber, isDown)
            }
        }

        lock.lock()
        let wasConsumed = consumedButtons.contains(buttonNumber)
        if type == .otherMouseUp && wasConsumed {
            consumedButtons.remove(buttonNumber)
        }
        lock.unlock()

        // 1. Buton algılama (Capture) modundaysak olayı tüketip UI'a bildir.
        if capturing {
            if type == .otherMouseDown {
                lock.lock()
                consumedButtons.insert(buttonNumber)
                lock.unlock()

                let trigger = MouseTrigger(buttonNumber: buttonNumber, modifiers: modifiers)
                if let onButtonCaptured {
                    DispatchQueue.main.async {
                        onButtonCaptured(trigger)
                    }
                }
            }
            return nil
        }

        // 2. Normal çalışma modu: mouseUp için önceki mouseDown tüketildiyse bunu da tüket.
        if type == .otherMouseUp {
            lock.lock()
            let wasWheelHoldButton = (wheelHoldMouseButton == buttonNumber)
            if wasWheelHoldButton {
                wheelHoldMouseButton = nil
            }
            lock.unlock()

            if wasWheelHoldButton, let wheelCallback = onFnTriggerAction {
                DispatchQueue.main.async {
                    wheelCallback(.commitAndCloseWheel)
                }
            }
            return wasConsumed ? nil : Unmanaged.passUnretained(event)
        }

        // 3. mouseDown: aktif uygulama politikası izin veriyorsa önce hazır Orta Tık App Wheel switch'ini, sonra kuralları kontrol et.
        if type == .otherMouseDown {
            // 3a. App Wheel sekmesindeki hazır "Fare Orta Tık (M3) ile App Wheel Aç" anahtarı
            if policy.buttonRemappingEnabled,
               buttonNumber == 2,
               modifiers.isEmpty,
               currentConfig.radialLauncher.isEnabled,
               currentConfig.radialLauncher.middleClickOpensWheel
            {
                lock.lock()
                consumedButtons.insert(buttonNumber)
                let isHoldMode = (currentConfig.radialLauncher.activationMode == .holdAndRelease)
                if isHoldMode {
                    wheelHoldMouseButton = buttonNumber
                }
                lock.unlock()

                let wheelAction: FnTriggerAction = isHoldMode ? .openWheel : .toggleWheel
                if let wheelCallback = onFnTriggerAction {
                    DispatchQueue.main.async {
                        wheelCallback(wheelAction)
                    }
                }
                if logMonitor {
                    emitMonitorEntry(
                        kind: .buttonMatched,
                        summary: MouseTrigger(buttonNumber: 2).displayTitle,
                        detail: "→ \(SystemAction.openAppWheel.title)",
                        appName: frontApp.appName
                    )
                }
                return nil
            }

            if policy.buttonRemappingEnabled,
               let mapping = RuleMatcher.match(buttonNumber: buttonNumber, modifiers: modifiers, in: currentConfig)
            {
                lock.lock()
                consumedButtons.insert(buttonNumber)
                let isWheelHoldMapping = (mapping.action == .systemAction(.openAppWheel)
                    && currentConfig.radialLauncher.activationMode == .holdAndRelease)
                if isWheelHoldMapping {
                    wheelHoldMouseButton = buttonNumber
                }
                lock.unlock()

                if isWheelHoldMapping {
                    if let wheelCallback = onFnTriggerAction {
                        DispatchQueue.main.async {
                            wheelCallback(.openWheel)
                        }
                    }
                } else {
                    let action = mapping.action
                    let internalHandler = onInternalAction
                    DispatchQueue.global(qos: .userInteractive).async {
                        ActionDispatcher.dispatch(action) { internalAction in
                            if let internalHandler {
                                DispatchQueue.main.async {
                                    internalHandler(internalAction)
                                }
                            }
                        }
                    }
                }

                if let onMappingTriggered {
                    DispatchQueue.main.async {
                        onMappingTriggered(mapping)
                    }
                }

                if logMonitor {
                    emitMonitorEntry(
                        kind: .buttonMatched,
                        summary: mapping.trigger.displayTitle,
                        detail: "→ \(mapping.action.displayTitle)",
                        appName: frontApp.appName
                    )
                }

                return nil
            } else if logMonitor {
                let trigger = MouseTrigger(buttonNumber: buttonNumber, modifiers: modifiers)
                let reason = policy.buttonRemappingEnabled
                    ? L10n.text(.monitorDetailNoMatchingRule)
                    : L10n.text(.monitorDetailExcludedOrPaused)
                emitMonitorEntry(
                    kind: .buttonPassThrough,
                    summary: trigger.displayTitle,
                    detail: reason,
                    appName: frontApp.appName
                )
            }
        }

        return Unmanaged.passUnretained(event)
    }

    private func emitMonitorEntry(
        kind: MouseMonitorEntry.Kind,
        summary: String,
        detail: String,
        appName: String
    ) {
        guard let callback = onMonitorEntry else { return }
        let entry = MouseMonitorEntry(
            kind: kind,
            summary: summary,
            detail: detail,
            appName: appName
        )
        DispatchQueue.main.async {
            callback(entry)
        }
    }
}
