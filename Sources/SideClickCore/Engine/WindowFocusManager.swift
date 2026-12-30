import AppKit
import ApplicationServices
import CoreGraphics
import Foundation

/// Ekrandaki tek bir pencerenin odaklama kararları için hafif meta verisi.
public struct WindowCandidateInfo: Equatable, Sendable {
    public let windowID: UInt32
    public let ownerPID: pid_t
    public let ownerName: String
    public let bundleIdentifier: String?
    public let bounds: CGRect
    public let layer: Int

    public init(
        windowID: UInt32,
        ownerPID: pid_t,
        ownerName: String,
        bundleIdentifier: String?,
        bounds: CGRect,
        layer: Int
    ) {
        self.windowID = windowID
        self.ownerPID = ownerPID
        self.ownerName = ownerName
        self.bundleIdentifier = bundleIdentifier
        self.bounds = bounds
        self.layer = layer
    }
}

/// Hover-to-Focus / Auto-Raise tetiklendiğinde üretilen olay bilgisi (Canlı Olay Günlüğü için).
public struct AutoRaiseEvent: Equatable, Sendable {
    public let targetAppName: String
    public let targetBundleID: String?
    public let targetPID: pid_t
    public let windowID: UInt32
    public let triggerMode: HoverToFocusMode
    public let didRaiseWindow: Bool

    public init(
        targetAppName: String,
        targetBundleID: String?,
        targetPID: pid_t,
        windowID: UInt32,
        triggerMode: HoverToFocusMode,
        didRaiseWindow: Bool
    ) {
        self.targetAppName = targetAppName
        self.targetBundleID = targetBundleID
        self.targetPID = targetPID
        self.windowID = windowID
        self.triggerMode = triggerMode
        self.didRaiseWindow = didRaiseWindow
    }
}

/// İmleç altındaki arka plan penceresini tespit eden, sistem/menü/tam-ekran korumalarını uygulayan
/// ve Accessibility API (`AXUIElement`) + `NSRunningApplication` ile pencereyi öne getiren yönetici.
public final class WindowFocusManager: @unchecked Sendable {
    /// Asla otomatik odaklanmayacak sistem süreçleri (Dock, Menu Bar, Spotlight, ControlCenter vb.).
    public static let excludedSystemBundleIDs: Set<String> = [
        "com.apple.dock",
        "com.apple.controlcenter",
        "com.apple.notificationcenterui",
        "com.apple.systemuiserver",
        "com.apple.spotlight",
        "com.apple.loginwindow",
        "com.apple.windowmanager",
        "com.apple.accessibility.universalaccessauthwarn",
        "com.apple.securityagent",
        "com.apple.coreservices.uiagent"
    ]

    public static let excludedSystemOwnerNames: Set<String> = [
        "window server",
        "dock",
        "control center",
        "notification center",
        "systemuiserver",
        "spotlight",
        "universalcontrol",
        "theboringnotch"
    ]

    private let lock = NSLock()
    private var hoverTimer: DispatchSourceTimer?
    private var cursorPollTimer: DispatchSourceTimer?
    private var shouldMonitorHover: Bool = false
    private var lastScrollEvalTimestamp: TimeInterval = 0
    private var lastPolledCursorPoint: CGPoint?
    private var pendingHoverPoint: CGPoint?
    private var lastFocusedWindowID: UInt32 = 0
    private var lastFocusTimestamp: TimeInterval = 0
    private var isWheelOverlayOpen: Bool = false
    private var activeHoverConfig: AppConfig?
    private var globalMouseMonitor: Any?
    private var localMouseMonitor: Any?

    public var onAutoRaiseTriggered: (@Sendable (AutoRaiseEvent) -> Void)?

    public init() {}

    deinit {
        stopHoverMonitor()
        cancelPendingHover()
    }

    /// Yalnızca `onHover` modu gerçekten açıkken NSEvent `.mouseMoved` dinleyicisi kurar;
    /// kapalıyken veya `onScroll` modundayken sıfır arka plan fare olayı yükü oluşturur.
    public func syncHoverMonitor(config: AppConfig, isEngineRunning: Bool) {
        let shouldMonitor = isEngineRunning
            && !config.isPaused
            && config.hoverToFocus.enabled
            && config.hoverToFocus.mode == .onHover

        lock.lock()
        activeHoverConfig = config
        shouldMonitorHover = shouldMonitor
        let alreadyInstalled = (globalMouseMonitor != nil || cursorPollTimer != nil)
        lock.unlock()

        if !shouldMonitor {
            if alreadyInstalled {
                stopHoverMonitor()
            }
            cancelPendingHover()
            return
        }

        guard !alreadyInstalled else { return }

        let installBlock: @Sendable () -> Void = { [weak self] in
            guard let self else { return }
            self.lock.lock()
            guard self.shouldMonitorHover,
                  self.globalMouseMonitor == nil && self.cursorPollTimer == nil else {
                self.lock.unlock()
                return
            }
            let globalMon = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved]) { [weak self] _ in
                self?.handleCurrentCursorMove()
            }
            let localMon = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved]) { [weak self] event in
                self?.handleCurrentCursorMove()
                return event
            }
            // Arka planda / aksesuar modunda macOS `.mouseMoved` global monitor olaylarını düşürebildiği için
            // yalnızca `onHover` etkinken 60ms aralıkla hafif, sıfır-I/O imleç konum izleyicisi eşlik eder.
            let pollTimer = DispatchSource.makeTimerSource(queue: DispatchQueue.main)
            pollTimer.schedule(deadline: .now() + .milliseconds(60), repeating: .milliseconds(60), leeway: .milliseconds(15))
            pollTimer.setEventHandler { [weak self] in
                self?.pollCursorLocationIfMoved()
            }
            self.globalMouseMonitor = globalMon
            self.localMouseMonitor = localMon
            self.cursorPollTimer = pollTimer
            self.lastPolledCursorPoint = NSEvent.mouseLocation
            self.lock.unlock()
            pollTimer.resume()
        }

        if Thread.isMainThread {
            installBlock()
        } else {
            DispatchQueue.main.async(execute: installBlock)
        }
    }

    public func stopHoverMonitor() {
        lock.lock()
        shouldMonitorHover = false
        let hadMonitors = (globalMouseMonitor != nil || localMouseMonitor != nil || cursorPollTimer != nil)
        lock.unlock()
        guard hadMonitors else { return }

        let removeBlock: @Sendable () -> Void = { [weak self] in
            guard let self else { return }
            self.lock.lock()
            let globalMon = self.globalMouseMonitor
            let localMon = self.localMouseMonitor
            let pollTimer = self.cursorPollTimer
            self.globalMouseMonitor = nil
            self.localMouseMonitor = nil
            self.cursorPollTimer = nil
            self.lastPolledCursorPoint = nil
            self.lock.unlock()
            pollTimer?.cancel()
            if let globalMon {
                NSEvent.removeMonitor(globalMon)
            }
            if let localMon {
                NSEvent.removeMonitor(localMon)
            }
        }
        if Thread.isMainThread {
            removeBlock()
        } else {
            DispatchQueue.main.async(execute: removeBlock)
        }
    }

    private func pollCursorLocationIfMoved() {
        let currentAppKitPoint = NSEvent.mouseLocation
        lock.lock()
        let previous = lastPolledCursorPoint
        let cfg = activeHoverConfig
        let movedEnough = previous == nil
            || hypot(currentAppKitPoint.x - previous!.x, currentAppKitPoint.y - previous!.y) > 2.0
        if movedEnough {
            lastPolledCursorPoint = currentAppKitPoint
        }
        lock.unlock()

        guard movedEnough, let cfg else { return }
        let mainHeight = CGDisplayBounds(CGMainDisplayID()).height
        let cgPoint = Self.appKitToCoreGraphicsPoint(currentAppKitPoint, mainDisplayHeight: mainHeight)
        handleMouseMoved(at: cgPoint, config: cfg)
    }

    private func handleCurrentCursorMove() {
        let currentAppKitPoint = NSEvent.mouseLocation
        lock.lock()
        lastPolledCursorPoint = currentAppKitPoint
        let cfg = activeHoverConfig
        lock.unlock()
        guard let cfg else { return }
        let mainHeight = CGDisplayBounds(CGMainDisplayID()).height
        let cgPoint = Self.appKitToCoreGraphicsPoint(currentAppKitPoint, mainDisplayHeight: mainHeight)
        handleMouseMoved(at: cgPoint, config: cfg)
    }

    public func setWheelOverlayOpen(_ isOpen: Bool) {
        lock.lock()
        isWheelOverlayOpen = isOpen
        lock.unlock()
        if isOpen {
            cancelPendingHover()
        }
    }

    public func cancelPendingHover() {
        lock.lock()
        let timer = hoverTimer
        hoverTimer = nil
        pendingHoverPoint = nil
        lock.unlock()
        timer?.cancel()
    }

    // MARK: - Koordinat Dönüşümü (Çoklu Monitör & Y-Ekseni)

    /// AppKit koordinatını (sol-alt orijin) CoreGraphics / Accessibility global koordinatına (ana ekran sol-üst orijin) çevirir.
    public static func appKitToCoreGraphicsPoint(_ appKitPoint: CGPoint, mainDisplayHeight: CGFloat) -> CGPoint {
        CGPoint(x: appKitPoint.x, y: mainDisplayHeight - appKitPoint.y)
    }

    /// CoreGraphics global koordinatını (ana ekran sol-üst orijin) AppKit koordinatına (sol-alt orijin) çevirir.
    public static func coreGraphicsToAppKitPoint(_ cgPoint: CGPoint, mainDisplayHeight: CGFloat) -> CGPoint {
        CGPoint(x: cgPoint.x, y: mainDisplayHeight - cgPoint.y)
    }

    // MARK: - Otomatik Yapıştırma (Auto-Paste) Hedef Pencere Doğrulaması

    /// Belirtilen PID'e ait en üstteki normal (layer == 0) görünür pencerenin kimliğini döndürür.
    public static func topmostNormalWindowID(forPID pid: pid_t) -> UInt32? {
        guard pid > 0 else { return nil }
        let candidates = snapshotOnScreenWindows()
        return candidates.first(where: { $0.ownerPID == pid && $0.layer == 0 })?.windowID
    }

    /// Otomatik yapıştırma (`⌘V`) gönderilmeden önce hedef uygulamanın ve en üst penceresinin
    /// değişmediğini ve Secure Event Input (parola alanı) etkin olmadığını doğrular.
    public static func isAutoPasteTargetVerified(
        expectedPID: pid_t?,
        expectedWindowID: UInt32?,
        currentFrontmostPID: pid_t?,
        currentTopWindowID: UInt32?,
        isSecureInputActive: Bool
    ) -> Bool {
        guard !isSecureInputActive,
              let expectedPID,
              expectedPID > 0,
              let currentFrontmostPID,
              currentFrontmostPID == expectedPID else {
            return false
        }
        if let expectedWindowID {
            guard let currentTopWindowID, currentTopWindowID == expectedWindowID else {
                return false
            }
        }
        return true
    }

    // MARK: - Saf Odaklama Karar Motoru (Birim Testi Dostu)

    public static func isSystemWindowExcluded(
        bundleIdentifier: String?,
        ownerName: String,
        layer: Int
    ) -> Bool {
        // Yalnızca standart uygulama pencereleri (layer == 0) odaklanabilir.
        if layer != 0 {
            return true
        }
        if let bid = bundleIdentifier?.lowercased(), excludedSystemBundleIDs.contains(bid) {
            return true
        }
        let lowerOwner = ownerName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if excludedSystemOwnerNames.contains(lowerOwner) {
            return true
        }
        return false
    }

    /// Ekrandaki pencereler listesinde açık bir bağlam menüsü / açılır menü (`layer` 100...102, ör. `kCGPopUpMenuWindowLevel == 101`) var mı?
    /// Kalıcı sistem üst katmanları (`Window Server`, `ControlCenter`, `TheBoringNotch`, `SideClick` HUD vb.) ve yüksek sistem katmanları (`>= 1000`) hariç tutulur.
    public static func hasVisiblePopupMenuWindow(in windows: [WindowCandidateInfo]) -> Bool {
        let selfBundle = Bundle.main.bundleIdentifier?.lowercased()
        return windows.contains { win in
            guard win.layer >= 100 && win.layer <= 105 else { return false }
            guard win.bounds.width >= 20 && win.bounds.height >= 20 else { return false }
            if let bid = win.bundleIdentifier?.lowercased() {
                if bid == selfBundle || excludedSystemBundleIDs.contains(bid) {
                    return false
                }
            }
            let lowerOwner = win.ownerName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if excludedSystemOwnerNames.contains(lowerOwner) || lowerOwner == "sideclick" {
                return false
            }
            return true
        }
    }

    /// Pencerenin verilen ekran sınırlarını tamamen kaplayan tam ekran (oyun / video) penceresi olup olmadığını kontrol eder.
    public static func isFullscreenWindow(_ windowBounds: CGRect, screenBounds: [CGRect]) -> Bool {
        guard windowBounds.width > 0, windowBounds.height > 0 else { return false }
        for screen in screenBounds {
            if abs(windowBounds.minX - screen.minX) <= 2.0 &&
                abs(windowBounds.minY - screen.minY) <= 2.0 &&
                abs(windowBounds.width - screen.width) <= 2.0 &&
                abs(windowBounds.height - screen.height) <= 2.0 {
                return true
            }
        }
        return false
    }

    /// Belirli bir hedef uygulamanın Hover-to-Focus açısından izinli olup olmadığını çözümler.
    public static func shouldAllowAutoFocus(
        targetBundleID: String?,
        config: AppConfig
    ) -> Bool {
        guard !config.isPaused, config.hoverToFocus.enabled else {
            return false
        }
        if let bid = targetBundleID {
            let lower = bid.lowercased()
            if config.hoverToFocus.excludedBundleIds.contains(where: { $0.lowercased() == lower }) {
                return false
            }
        }
        let policy = EffectiveAppPolicy.resolve(bundleIdentifier: targetBundleID, config: config)
        return policy.hoverToFocusEnabled
    }

    /// Z-sıralı (önden arkaya) pencere listesinden `cgPoint` noktasındaki en üstteki hedef pencereyi seçer.
    /// İmlecin üzerinde üst katmanda (ör. HUD, bildirim, açılır panel) başka bir pencere varsa arkadaki pencereye odak çalmaz.
    public static func selectTargetWindow(
        at cgPoint: CGPoint,
        windowsFrontToBack: [WindowCandidateInfo],
        frontmostPID: pid_t,
        frontmostTopWindowID: UInt32?,
        screenBounds: [CGRect],
        config: AppConfig
    ) -> WindowCandidateInfo? {
        guard !config.isPaused, config.hoverToFocus.enabled else {
            return nil
        }

        // Açık bir bağlam menüsü / menü çubuğu açılır menüsü varsa odak çalma (Bölüm 4.4).
        if hasVisiblePopupMenuWindow(in: windowsFrontToBack) {
            return nil
        }

        // Eğer ön plandaki uygulama şu an tam ekran (oyun / video) modundaysa ve imleç aynı ekrandaysa müdahale etme.
        if let frontWindow = windowsFrontToBack.first(where: { $0.ownerPID == frontmostPID && $0.layer == 0 }),
           isFullscreenWindow(frontWindow.bounds, screenBounds: screenBounds),
           frontWindow.bounds.contains(cgPoint) {
            return nil
        }

        for win in windowsFrontToBack {
            guard win.bounds.width >= 60, win.bounds.height >= 40 else {
                continue
            }
            guard win.bounds.contains(cgPoint) else {
                continue
            }

            // İmlecin tam altında sistem üst katman penceresi (Dock, Menu Bar, Notification, Spotlight, Panel) varsa dur.
            if isSystemWindowExcluded(bundleIdentifier: win.bundleIdentifier, ownerName: win.ownerName, layer: win.layer) {
                return nil
            }

            // Zaten ön plandaki uygulamanın en üst penceresindeysek tekrar odaklamaya gerek yok.
            if win.ownerPID == frontmostPID {
                if frontmostTopWindowID == nil || frontmostTopWindowID == win.windowID {
                    return nil
                }
                // Aynı uygulamanın arkadaki başka bir penceresiyse yalnız `raiseWindow` açıksa öne getir.
                if !config.hoverToFocus.raiseWindow {
                    return nil
                }
            }

            guard shouldAllowAutoFocus(targetBundleID: win.bundleIdentifier, config: config) else {
                return nil
            }

            return win
        }

        return nil
    }

    // MARK: - Canlı Tetikleyiciler (Scroll & Debounced Hover)

    /// Scroll-to-Focus: Harici fare kaydırma anında çağrılır.
    public func handleScrollEvent(at cgPoint: CGPoint, config: AppConfig) {
        guard !config.isPaused,
              config.hoverToFocus.enabled,
              config.hoverToFocus.mode == .onScroll else {
            return
        }
        let now = ProcessInfo.processInfo.systemUptime
        lock.lock()
        let wheelOpen = isWheelOverlayOpen
        let elapsed = now - lastScrollEvalTimestamp
        if wheelOpen || elapsed < 0.08 {
            lock.unlock()
            return
        }
        lastScrollEvalTimestamp = now
        lock.unlock()

        DispatchQueue.main.async { [weak self] in
            self?.evaluateAndFocusLive(at: cgPoint, config: config, mode: .onScroll)
        }
    }

    /// Hover Auto-Raise: İmleç hareket ettiğinde gecikmeli (debounced) zamanlayıcıyı sıfırlayıp kurar.
    public func handleMouseMoved(at cgPoint: CGPoint, config: AppConfig) {
        guard !config.isPaused,
              config.hoverToFocus.enabled,
              config.hoverToFocus.mode == .onHover else {
            cancelPendingHover()
            return
        }

        lock.lock()
        if isWheelOverlayOpen {
            lock.unlock()
            cancelPendingHover()
            return
        }
        // Çok küçük titreşimlerde (<= 2pt) zamanlayıcıyı gereksiz sıfırlama.
        if let prev = pendingHoverPoint,
           hypot(cgPoint.x - prev.x, cgPoint.y - prev.y) <= 2.0,
           hoverTimer != nil {
            lock.unlock()
            return
        }
        hoverTimer?.cancel()
        pendingHoverPoint = cgPoint

        let clampedDelay = min(max(config.hoverToFocus.delayMs, HoverToFocusConfig.minDelayMs), HoverToFocusConfig.maxDelayMs)
        let timer = DispatchSource.makeTimerSource(queue: DispatchQueue.main)
        timer.schedule(deadline: .now() + .milliseconds(clampedDelay))
        timer.setEventHandler { [weak self] in
            guard let self else { return }
            self.lock.lock()
            self.hoverTimer = nil
            self.pendingHoverPoint = nil
            self.lock.unlock()
            DispatchQueue.main.async { [weak self] in
                self?.evaluateAndFocusLive(at: cgPoint, config: config, mode: .onHover)
            }
        }
        hoverTimer = timer
        lock.unlock()
        timer.resume()
    }

    @MainActor
    private func evaluateAndFocusLive(
        at cgPoint: CGPoint,
        config: AppConfig,
        mode: HoverToFocusMode
    ) {
        // Fare tuşu basılıysa (sürükle-bırak veya metin seçimi sırasında) odak çalma.
        guard NSEvent.pressedMouseButtons == 0 else { return }
        lock.lock()
        let wheelOpenNow = isWheelOverlayOpen
        lock.unlock()
        guard !wheelOpenNow else { return }

        let now = ProcessInfo.processInfo.systemUptime
        let frontApp = NSWorkspace.shared.frontmostApplication
        let frontPID = frontApp?.processIdentifier ?? -1

        // Accessibility ile açık bir menü (kAXMenuRole) varsa odak çalma (Bölüm 4.4).
        if frontPID > 0, Self.frontmostAppHasOpenAXMenu(pid: frontPID) {
            return
        }

        let candidates = Self.snapshotOnScreenWindows()
        let frontTopWindowID = candidates.first(where: { $0.ownerPID == frontPID && $0.layer == 0 })?.windowID
        let screenBounds = Self.activeCoreGraphicsScreenBounds()

        guard let target = Self.selectTargetWindow(
            at: cgPoint,
            windowsFrontToBack: candidates,
            frontmostPID: frontPID,
            frontmostTopWindowID: frontTopWindowID,
            screenBounds: screenBounds,
            config: config
        ) else {
            return
        }

        // Aynı pencereye 120ms içinde art arda odak isteği gönderme (scroll wheel tick fırtınasını önle).
        lock.lock()
        if target.windowID == lastFocusedWindowID && (now - lastFocusTimestamp) < 0.12 {
            lock.unlock()
            return
        }
        lastFocusedWindowID = target.windowID
        lastFocusTimestamp = now
        lock.unlock()

        guard let runningTarget = NSRunningApplication(processIdentifier: target.ownerPID),
              !runningTarget.isTerminated else {
            return
        }

        var didRaise = false
        if config.hoverToFocus.raiseWindow {
            didRaise = Self.raiseAXWindow(pid: target.ownerPID, targetBounds: target.bounds)
        }
        // macOS 14+ Cooperative Activation arka plandaki SideClick'in `NSRunningApplication.activate` çağrısını
        // 1. geçişten sonra engelleyebildiği için Accessibility `kAXFrontmostAttribute` ile hedef uygulamayı
        // kesin olarak öne getiriyoruz, ardından `NSRunningApplication.activate` yedeğini çağırıyoruz.
        Self.focusApplicationViaAccessibility(pid: target.ownerPID)
        runningTarget.activate(options: [.activateIgnoringOtherApps])

        let appName = runningTarget.localizedName ?? target.ownerName
        let event = AutoRaiseEvent(
            targetAppName: appName,
            targetBundleID: runningTarget.bundleIdentifier ?? target.bundleIdentifier,
            targetPID: target.ownerPID,
            windowID: target.windowID,
            triggerMode: mode,
            didRaiseWindow: didRaise
        )
        onAutoRaiseTriggered?(event)
    }

    // MARK: - macOS Pencere & AX Yardımcıları

    private static func snapshotOnScreenWindows() -> [WindowCandidateInfo] {
        guard let rawList = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] else {
            return []
        }

        var pidBundleCache: [pid_t: String?] = [:]
        var result: [WindowCandidateInfo] = []
        result.reserveCapacity(rawList.count)

        for entry in rawList {
            guard let pidInt = entry[kCGWindowOwnerPID as String] as? Int32,
                  let winNum = entry[kCGWindowNumber as String] as? UInt32,
                  let layer = entry[kCGWindowLayer as String] as? Int else {
                continue
            }
            let alpha = (entry[kCGWindowAlpha as String] as? Double) ?? 1.0
            guard alpha > 0.01 else { continue }

            var rect = CGRect.zero
            if let boundsDict = entry[kCGWindowBounds as String] as? NSDictionary,
               CGRectMakeWithDictionaryRepresentation(boundsDict, &rect) {
                // Geçerli bounds
            } else {
                continue
            }

            let ownerName = (entry[kCGWindowOwnerName as String] as? String) ?? ""
            let bundleID: String?
            if let cached = pidBundleCache[pidInt] {
                bundleID = cached
            } else {
                let resolved = NSRunningApplication(processIdentifier: pidInt)?.bundleIdentifier
                pidBundleCache[pidInt] = resolved
                bundleID = resolved
            }

            result.append(
                WindowCandidateInfo(
                    windowID: winNum,
                    ownerPID: pidInt,
                    ownerName: ownerName,
                    bundleIdentifier: bundleID,
                    bounds: rect,
                    layer: layer
                )
            )
        }

        return result
    }

    private static func activeCoreGraphicsScreenBounds() -> [CGRect] {
        var displayCount: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &displayCount) == .success, displayCount > 0 else {
            return [CGDisplayBounds(CGMainDisplayID())]
        }
        var displays = [CGDirectDisplayID](repeating: 0, count: Int(displayCount))
        guard CGGetActiveDisplayList(displayCount, &displays, &displayCount) == .success else {
            return [CGDisplayBounds(CGMainDisplayID())]
        }
        return displays.prefix(Int(displayCount)).map { CGDisplayBounds($0) }
    }

    /// Ön plandaki uygulamada açık bir menü çubuğu menüsü veya bağlam menüsü (`kAXMenuRole`) olup olmadığını denetler.
    private static func frontmostAppHasOpenAXMenu(pid: pid_t) -> Bool {
        let appElem = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(appElem, 0.15)
        var focusedRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(appElem, kAXFocusedUIElementAttribute as CFString, &focusedRef) == .success,
           let focused = focusedRef,
           CFGetTypeID(focused) == AXUIElementGetTypeID() {
            let focusedElem = unsafeDowncast(focused, to: AXUIElement.self)
            AXUIElementSetMessagingTimeout(focusedElem, 0.15)
            var roleRef: CFTypeRef?
            if AXUIElementCopyAttributeValue(focusedElem, kAXRoleAttribute as CFString, &roleRef) == .success,
               let role = roleRef as? String,
               (role == kAXMenuRole as String || role == kAXMenuItemRole as String || role == kAXMenuBarItemRole as String) {
                return true
            }
        }

        var menuBarRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(appElem, kAXMenuBarAttribute as CFString, &menuBarRef) == .success,
           let menuBar = menuBarRef,
           CFGetTypeID(menuBar) == AXUIElementGetTypeID() {
            let menuBarElem = unsafeDowncast(menuBar, to: AXUIElement.self)
            AXUIElementSetMessagingTimeout(menuBarElem, 0.15)
            var selectedRef: CFTypeRef?
            if AXUIElementCopyAttributeValue(menuBarElem, kAXSelectedChildrenAttribute as CFString, &selectedRef) == .success,
               let selected = selectedRef as? [AXUIElement],
               !selected.isEmpty {
                return true
            }
        }
        return false
    }

    /// macOS 14+ arka plandan uygulama aktivasyonu kısıtını aşmak için Erişilebilirlik (`kAXFrontmostAttribute`) ile hedef uygulamayı ön plana alır.
    @discardableResult
    public static func focusApplicationViaAccessibility(pid: pid_t) -> Bool {
        guard pid > 0 else { return false }
        let appElem = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(appElem, 0.15)
        let err = AXUIElementSetAttributeValue(appElem, kAXFrontmostAttribute as CFString, kCFBooleanTrue)
        return err == .success
    }

    /// Hedef uygulamanın `targetBounds` ile eşleşen penceresine `kAXRaiseAction` uygular.
    @discardableResult
    private static func raiseAXWindow(pid: pid_t, targetBounds: CGRect) -> Bool {
        let appElem = AXUIElementCreateApplication(pid)
        var windowsRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appElem, kAXWindowsAttribute as CFString, &windowsRef) == .success,
              let axWindows = windowsRef as? [AXUIElement],
              !axWindows.isEmpty else {
            return false
        }

        var bestMatch: AXUIElement?
        var bestDistance = CGFloat.greatestFiniteMagnitude

        for axWin in axWindows {
            var posRef: CFTypeRef?
            var sizeRef: CFTypeRef?
            var pos = CGPoint.zero
            var size = CGSize.zero
            if AXUIElementCopyAttributeValue(axWin, kAXPositionAttribute as CFString, &posRef) == .success,
               let posVal = posRef,
               CFGetTypeID(posVal) == AXValueGetTypeID(),
               AXValueGetValue(posVal as! AXValue, .cgPoint, &pos),
               AXUIElementCopyAttributeValue(axWin, kAXSizeAttribute as CFString, &sizeRef) == .success,
               let sizeVal = sizeRef,
               CFGetTypeID(sizeVal) == AXValueGetTypeID(),
               AXValueGetValue(sizeVal as! AXValue, .cgSize, &size) {
                let dist = abs(pos.x - targetBounds.origin.x)
                    + abs(pos.y - targetBounds.origin.y)
                    + abs(size.width - targetBounds.width)
                    + abs(size.height - targetBounds.height)
                if dist < bestDistance {
                    bestDistance = dist
                    bestMatch = axWin
                }
            }
        }

        let chosen = bestMatch ?? axWindows[0]
        let err = AXUIElementPerformAction(chosen, kAXRaiseAction as CFString)
        _ = AXUIElementSetAttributeValue(chosen, kAXMainAttribute as CFString, kCFBooleanTrue)
        return err == .success
    }
}
