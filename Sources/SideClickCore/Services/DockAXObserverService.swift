import AppKit
import ApplicationServices
import AudioToolbox
import CoreAudio
import CoreGraphics
import Foundation

// MARK: - Dock Observer Payloads

public enum DockHoverTarget: Equatable, Sendable {
    case app(bundleID: String, appName: String, pid: pid_t?, iconFrame: CGRect, dockEdge: DockEdge, restingEdgeCoord: CGFloat)
    case folder(url: URL, title: String, iconFrame: CGRect, dockEdge: DockEdge)
}

public struct NativeSwitcherState: Equatable, Sendable {
    public let bundleID: String
    public let appName: String
    public let pid: pid_t?
    public let switcherFrameAppKit: CGRect

    public init(bundleID: String, appName: String, pid: pid_t?, switcherFrameAppKit: CGRect) {
        self.bundleID = bundleID
        self.appName = appName
        self.pid = pid
        self.switcherFrameAppKit = switcherFrameAppKit
    }
}

public struct DockActiveAppAnchor: Equatable, Sendable {
    public let bundleID: String
    public let iconFrame: CGRect
    public let dockEdge: DockEdge
    public let restingEdgeCoord: CGFloat

    public init(bundleID: String, iconFrame: CGRect, dockEdge: DockEdge, restingEdgeCoord: CGFloat) {
        self.bundleID = bundleID
        self.iconFrame = iconFrame
        self.dockEdge = dockEdge
        self.restingEdgeCoord = restingEdgeCoord
    }
}

// MARK: - Coordinate Helpers

public enum DockCoordinateSpace {
    public static var primaryScreenMaxY: CGFloat {
        NSScreen.screens.first?.frame.maxY ?? 0
    }

    public static func quartzToAppKit(rect: CGRect) -> CGRect {
        let maxY = primaryScreenMaxY
        return CGRect(
            x: rect.origin.x,
            y: maxY - rect.origin.y - rect.size.height,
            width: rect.size.width,
            height: rect.size.height
        )
    }

    public static func appKitToQuartz(rect: CGRect) -> CGRect {
        let maxY = primaryScreenMaxY
        return CGRect(
            x: rect.origin.x,
            y: maxY - rect.origin.y - rect.size.height,
            width: rect.size.width,
            height: rect.size.height
        )
    }

    public static func appKitToQuartz(point: CGPoint) -> CGPoint {
        CGPoint(x: point.x, y: primaryScreenMaxY - point.y)
    }

    public static func quartzToAppKit(point: CGPoint) -> CGPoint {
        CGPoint(x: point.x, y: primaryScreenMaxY - point.y)
    }

    public static func currentDockEdge() -> DockEdge {
        if let raw = UserDefaults(suiteName: "com.apple.dock")?.string(forKey: "orientation")?.lowercased() {
            if raw == "left" { return .left }
            if raw == "right" { return .right }
        }
        return .bottom
    }

    public static func isDockAutoHideEnabled() -> Bool {
        UserDefaults(suiteName: "com.apple.dock")?.bool(forKey: "autohide") ?? false
    }
}

// MARK: - Clean-Room Dock AX & Native Cmd+Tab Observer Service

/// Observes `com.apple.dock` for icon hover (`AXList`), folder pop targets, active app anchor geometry,
/// and native `⌘Tab` (`AXProcessSwitcherList`) appearances using Accessibility APIs (ZERO `.keyDown` monitors).
/// Also manages an optional mouse/scroll-only CGEventTap strictly for Dock scroll & quick-quit gestures.
@MainActor
public final class DockAXObserverService {
    public var onHoverChanged: ((DockHoverTarget?) -> Void)?
    public var onNativeSwitcherChanged: ((NativeSwitcherState?) -> Void)?
    public var onDockEdgeOrLayoutChanged: (() -> Void)?

    private var dockPID: pid_t = 0
    private var dockElement: AXUIElement?
    private var dockListElement: AXUIElement?
    private var switcherListElement: AXUIElement?
    nonisolated(unsafe) private var observer: AXObserver?
    nonisolated(unsafe) private var healthTimer: Timer?
    nonisolated(unsafe) private var flagsGlobalMonitor: Any?
    private var registeredCreatedNotif: Bool = false
    private var registeredHoverNotif: Bool = false

    private var isHoverEnabled: Bool = false
    private var isSwitcherEnhanceEnabled: Bool = false

    // Dedicated mouse/scroll-only Dock gesture tap (NEVER subscribes to keyDown/keyUp!)
    nonisolated(unsafe) private var gestureTap: CFMachPort?
    nonisolated(unsafe) private var gestureRunLoopSource: CFRunLoopSource?
    private var scrollAction: DockScrollAction = .disabled
    private var quickQuitEnabled: Bool = false
    private var lastScrollActionTime: TimeInterval = 0

    public init() {}

    deinit {
        healthTimer?.invalidate()
        if let flagsGlobalMonitor { NSEvent.removeMonitor(flagsGlobalMonitor) }
        if let gestureRunLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), gestureRunLoopSource, .commonModes)
        }
        if let gestureTap {
            CGEvent.tapEnable(tap: gestureTap, enable: false)
            CFMachPortInvalidate(gestureTap)
        }
        if let observer {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
        }
    }

    public func sync(
        hoverEnabled: Bool,
        switcherEnhanceEnabled: Bool,
        scrollAction: DockScrollAction,
        quickQuitEnabled: Bool
    ) {
        self.isHoverEnabled = hoverEnabled
        self.isSwitcherEnhanceEnabled = switcherEnhanceEnabled
        self.scrollAction = scrollAction
        self.quickQuitEnabled = quickQuitEnabled

        let needsAX = hoverEnabled || switcherEnhanceEnabled
        if needsAX && AXIsProcessTrusted() {
            attachObserverIfNeeded()
            startHealthTimerIfNeeded()
            if switcherEnhanceEnabled {
                installCommandFlagMonitorIfNeeded()
            } else {
                removeCommandFlagMonitor()
                clearSwitcherObservation()
            }
        } else {
            stopHealthTimer()
            removeCommandFlagMonitor()
            detachObserver()
        }

        let needsGestureTap = (scrollAction != .disabled || quickQuitEnabled) && AXIsProcessTrusted()
        if needsGestureTap {
            installGestureTapIfNeeded()
        } else {
            removeGestureTap()
        }
    }

    public func stopAll() {
        isHoverEnabled = false
        isSwitcherEnhanceEnabled = false
        scrollAction = .disabled
        quickQuitEnabled = false
        stopHealthTimer()
        removeCommandFlagMonitor()
        detachObserver()
        removeGestureTap()
    }

    // MARK: Active App Anchor Lookup (Magnification-Safe Resting Edge)

    public func activeAppAnchor(for bundleID: String) -> DockActiveAppAnchor? {
        guard AXIsProcessTrusted(),
              let list = ensureDockListElement() else { return nil }
        let items = Self.copyAXChildren(of: list)
        guard !items.isEmpty else { return nil }

        let edge = DockCoordinateSpace.currentDockEdge()
        var targetFrame: CGRect?
        var restingEdge: CGFloat?

        let lowerTarget = bundleID.lowercased()
        for item in items {
            let subrole = Self.copyStringAttr(item, kAXSubroleAttribute as CFString) ?? ""
            guard subrole == "AXApplicationDockItem" else { continue }
            guard let quartzFrame = Self.copyFrame(of: item), quartzFrame.width >= 16, quartzFrame.height >= 16 else { continue }
            let appKitFrame = DockCoordinateSpace.quartzToAppKit(rect: quartzFrame)

            // Use the outermost resting edge across ALL Dock app icons so magnification cannot drift the indicator
            switch edge {
            case .bottom:
                restingEdge = min(restingEdge ?? appKitFrame.minY, appKitFrame.minY)
            case .left:
                restingEdge = min(restingEdge ?? appKitFrame.minX, appKitFrame.minX)
            case .right:
                restingEdge = max(restingEdge ?? appKitFrame.maxX, appKitFrame.maxX)
            }

            if let itemBundle = Self.resolveBundleIdentifier(forDockItem: item),
               itemBundle.lowercased() == lowerTarget {
                targetFrame = appKitFrame
            }
        }

        guard let iconFrame = targetFrame, let edgeCoord = restingEdge else { return nil }
        return DockActiveAppAnchor(
            bundleID: bundleID,
            iconFrame: iconFrame,
            dockEdge: edge,
            restingEdgeCoord: edgeCoord
        )
    }

    // MARK: Hover Resolution

    public func resolveDockItemAtCursor() -> DockHoverTarget? {
        guard AXIsProcessTrusted(),
              let list = ensureDockListElement() else { return nil }
        let cursor = NSEvent.mouseLocation
        let edge = DockCoordinateSpace.currentDockEdge()
        let items = Self.copyAXChildren(of: list)

        var restingEdge: CGFloat?
        var matchedItem: AXUIElement?
        var matchedFrame: CGRect = .zero

        for item in items {
            guard let qFrame = Self.copyFrame(of: item), qFrame.width >= 16, qFrame.height >= 16 else { continue }
            let frame = DockCoordinateSpace.quartzToAppKit(rect: qFrame)
            let subrole = Self.copyStringAttr(item, kAXSubroleAttribute as CFString) ?? ""
            if subrole == "AXApplicationDockItem" {
                switch edge {
                case .bottom: restingEdge = min(restingEdge ?? frame.minY, frame.minY)
                case .left: restingEdge = min(restingEdge ?? frame.minX, frame.minX)
                case .right: restingEdge = max(restingEdge ?? frame.maxX, frame.maxX)
                }
            }
            if frame.insetBy(dx: -4, dy: -4).contains(cursor) {
                matchedItem = item
                matchedFrame = frame
            }
        }

        guard let item = matchedItem else { return nil }
        let subrole = Self.copyStringAttr(item, kAXSubroleAttribute as CFString) ?? ""
        let title = Self.copyStringAttr(item, kAXTitleAttribute as CFString) ?? ""

        if subrole == "AXApplicationDockItem" {
            guard let bundleID = Self.resolveBundleIdentifier(forDockItem: item) else { return nil }
            let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first
            let edgeCoord: CGFloat
            if let restingEdge {
                edgeCoord = restingEdge
            } else {
                switch edge {
                case .bottom: edgeCoord = matchedFrame.minY
                case .left: edgeCoord = matchedFrame.minX
                case .right: edgeCoord = matchedFrame.maxX
                }
            }
            return .app(
                bundleID: bundleID,
                appName: running?.localizedName ?? title,
                pid: running?.processIdentifier,
                iconFrame: matchedFrame,
                dockEdge: edge,
                restingEdgeCoord: edgeCoord
            )
        }

        if subrole == "AXFolderDockItem" || subrole == "AXFileDockItem" {
            if let url = Self.copyURLAttr(item, kAXURLAttribute as CFString), url.isFileURL {
                var isDir: ObjCBool = false
                if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue {
                    return .folder(url: url, title: title.isEmpty ? url.lastPathComponent : title, iconFrame: matchedFrame, dockEdge: edge)
                }
            }
        }

        return nil
    }

    // MARK: AXObserver Lifecycle

    private func attachObserverIfNeeded() {
        guard let dockApp = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first else {
            return
        }
        let pid = dockApp.processIdentifier
        if pid == dockPID, let obs = observer, let element = dockElement {
            let refcon = Unmanaged.passUnretained(self).toOpaque()
            if isSwitcherEnhanceEnabled && !registeredCreatedNotif {
                if AXObserverAddNotification(obs, element, kAXCreatedNotification as CFString, refcon) == .success {
                    registeredCreatedNotif = true
                }
            } else if !isSwitcherEnhanceEnabled && registeredCreatedNotif {
                AXObserverRemoveNotification(obs, element, kAXCreatedNotification as CFString)
                registeredCreatedNotif = false
            }
            if isHoverEnabled && !registeredHoverNotif, let list = ensureDockListElement() {
                if AXObserverAddNotification(obs, list, kAXSelectedChildrenChangedNotification as CFString, refcon) == .success {
                    registeredHoverNotif = true
                }
            } else if !isHoverEnabled && registeredHoverNotif, let list = dockListElement {
                AXObserverRemoveNotification(obs, list, kAXSelectedChildrenChangedNotification as CFString)
                registeredHoverNotif = false
            }
            return
        }
        detachObserver()

        dockPID = pid
        let element = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(element, 0.20)
        dockElement = element

        var createdObserver: AXObserver?
        let refcon = Unmanaged.passUnretained(self).toOpaque()
        let status = AXObserverCreate(pid, { _, observedElement, notification, refcon in
            guard let refcon else { return }
            let service = Unmanaged<DockAXObserverService>.fromOpaque(refcon).takeUnretainedValue()
            let notifName = notification as String
            Task { @MainActor [weak service] in
                service?.handleAXNotification(element: observedElement, name: notifName)
            }
        }, &createdObserver)

        guard status == .success, let obs = createdObserver else { return }
        observer = obs

        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(obs), .commonModes)

        if isSwitcherEnhanceEnabled {
            registeredCreatedNotif = (AXObserverAddNotification(obs, element, kAXCreatedNotification as CFString, refcon) == .success)
        }
        if isHoverEnabled, let list = ensureDockListElement() {
            registeredHoverNotif = (AXObserverAddNotification(obs, list, kAXSelectedChildrenChangedNotification as CFString, refcon) == .success)
        }
        onDockEdgeOrLayoutChanged?()
    }

    private func detachObserver() {
        registeredCreatedNotif = false
        registeredHoverNotif = false
        if let obs = observer {
            if let dockElement {
                AXObserverRemoveNotification(obs, dockElement, kAXCreatedNotification as CFString)
            }
            if let dockListElement {
                AXObserverRemoveNotification(obs, dockListElement, kAXSelectedChildrenChangedNotification as CFString)
            }
            if let switcherListElement {
                AXObserverRemoveNotification(obs, switcherListElement, kAXSelectedChildrenChangedNotification as CFString)
                AXObserverRemoveNotification(obs, switcherListElement, kAXUIElementDestroyedNotification as CFString)
            }
            CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(obs), .commonModes)
            observer = nil
        }
        switcherListElement = nil
        dockListElement = nil
        dockElement = nil
        dockPID = 0
    }

    private func clearSwitcherObservation() {
        if let obs = observer, let sw = switcherListElement {
            AXObserverRemoveNotification(obs, sw, kAXSelectedChildrenChangedNotification as CFString)
            AXObserverRemoveNotification(obs, sw, kAXUIElementDestroyedNotification as CFString)
        }
        switcherListElement = nil
    }

    private func ensureDockListElement() -> AXUIElement? {
        if let dockListElement {
            var roleRef: CFTypeRef?
            if AXUIElementCopyAttributeValue(dockListElement, kAXRoleAttribute as CFString, &roleRef) == .success {
                return dockListElement
            }
            if let obs = observer, registeredHoverNotif {
                AXObserverRemoveNotification(obs, dockListElement, kAXSelectedChildrenChangedNotification as CFString)
            }
            self.dockListElement = nil
            self.registeredHoverNotif = false
        }
        guard let dockElement else {
            guard let dockApp = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first else {
                return nil
            }
            let el = AXUIElementCreateApplication(dockApp.processIdentifier)
            AXUIElementSetMessagingTimeout(el, 0.20)
            self.dockElement = el
            self.dockPID = dockApp.processIdentifier
            self.registeredHoverNotif = false
            return findDockList(in: el)
        }
        let list = findDockList(in: dockElement)
        if list != nil {
            self.registeredHoverNotif = false
        }
        self.dockListElement = list
        return list
    }

    private func findDockList(in root: AXUIElement) -> AXUIElement? {
        for child in Self.copyAXChildren(of: root) {
            let role = Self.copyStringAttr(child, kAXRoleAttribute as CFString)
            if role == (kAXListRole as String) {
                return child
            }
        }
        return nil
    }

    private func handleAXNotification(element: AXUIElement, name: String) {
        if name == (kAXSelectedChildrenChangedNotification as String) {
            if let sw = switcherListElement, CFEqual(element, sw) {
                emitCurrentSwitcherSelection(from: sw)
                return
            }
            if isHoverEnabled {
                onHoverChanged?(resolveDockItemAtCursor())
            }
            return
        }

        if name == (kAXCreatedNotification as String), isSwitcherEnhanceEnabled {
            probeForProcessSwitcherList(hint: element)
            return
        }

        if name == (kAXUIElementDestroyedNotification as String) {
            if let sw = switcherListElement, CFEqual(element, sw) {
                clearSwitcherObservation()
                onNativeSwitcherChanged?(nil)
            }
        }
    }

    private func installCommandFlagMonitorIfNeeded() {
        guard flagsGlobalMonitor == nil else { return }
        flagsGlobalMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.flagsChanged]) { [weak self] event in
            let commandHeld = event.modifierFlags.contains(.command)
            Task { @MainActor [weak self] in
                guard let self, self.isSwitcherEnhanceEnabled else { return }
                if commandHeld {
                    self.probeForProcessSwitcherList(hint: nil)
                } else if self.switcherListElement != nil {
                    self.clearSwitcherObservation()
                    self.onNativeSwitcherChanged?(nil)
                }
            }
        }
    }

    private func removeCommandFlagMonitor() {
        if let flagsGlobalMonitor {
            NSEvent.removeMonitor(flagsGlobalMonitor)
            self.flagsGlobalMonitor = nil
        }
    }

    private func probeForProcessSwitcherList(hint: AXUIElement?) {
        let candidates: [AXUIElement]
        if let hint {
            candidates = [hint] + (dockElement.map { Self.copyAXChildren(of: $0) } ?? [])
        } else {
            candidates = dockElement.map { Self.copyAXChildren(of: $0) } ?? []
        }

        for candidate in candidates {
            let subrole = Self.copyStringAttr(candidate, kAXSubroleAttribute as CFString)
            if subrole == "AXProcessSwitcherList" {
                if let existing = switcherListElement, CFEqual(existing, candidate) {
                    emitCurrentSwitcherSelection(from: candidate)
                    return
                }
                clearSwitcherObservation()
                switcherListElement = candidate
                if let obs = observer {
                    let refcon = Unmanaged.passUnretained(self).toOpaque()
                    AXObserverAddNotification(obs, candidate, kAXSelectedChildrenChangedNotification as CFString, refcon)
                    AXObserverAddNotification(obs, candidate, kAXUIElementDestroyedNotification as CFString, refcon)
                }
                emitCurrentSwitcherSelection(from: candidate)
                return
            }
        }
    }

    private func emitCurrentSwitcherSelection(from switcher: AXUIElement) {
        guard let qFrame = Self.copyFrame(of: switcher), qFrame.width > 10, qFrame.height > 10 else {
            return
        }
        let appKitFrame = DockCoordinateSpace.quartzToAppKit(rect: qFrame)

        var selectedRef: CFTypeRef?
        var selectedItem: AXUIElement?
        if AXUIElementCopyAttributeValue(switcher, kAXSelectedChildrenAttribute as CFString, &selectedRef) == .success,
           let list = selectedRef as? [AXUIElement],
           let first = list.first {
            selectedItem = first
        }
        guard let item = selectedItem else { return }
        let title = Self.copyStringAttr(item, kAXTitleAttribute as CFString) ?? ""
        let bundleID = Self.resolveBundleIdentifier(forDockItem: item)
            ?? NSWorkspace.shared.runningApplications.first(where: { $0.localizedName == title })?.bundleIdentifier
        guard let resolvedBundle = bundleID, !resolvedBundle.isEmpty else { return }
        let running = NSRunningApplication.runningApplications(withBundleIdentifier: resolvedBundle).first
        onNativeSwitcherChanged?(
            NativeSwitcherState(
                bundleID: resolvedBundle,
                appName: running?.localizedName ?? title,
                pid: running?.processIdentifier,
                switcherFrameAppKit: appKitFrame
            )
        )
    }

    // MARK: 5s Health Timer (Re-attaches if Dock restarts)

    private func startHealthTimerIfNeeded() {
        guard healthTimer == nil else { return }
        healthTimer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let currentDockPID = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first?.processIdentifier ?? 0
                if currentDockPID != 0 && currentDockPID != self.dockPID {
                    self.attachObserverIfNeeded()
                }
            }
        }
    }

    private func stopHealthTimer() {
        healthTimer?.invalidate()
        healthTimer = nil
    }

    // MARK: Dedicated Dock Scroll & Quick-Quit Tap (Mouse/Scroll ONLY — Zero keyDown/keyUp!)

    private func installGestureTapIfNeeded() {
        guard gestureTap == nil else { return }
        let mask: CGEventMask =
            (1 << CGEventType.scrollWheel.rawValue) |
            (1 << CGEventType.rightMouseDown.rawValue)
        let refcon = Unmanaged.passUnretained(self).toOpaque()

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, refcon in
                guard let refcon else { return Unmanaged.passUnretained(event) }
                let service = Unmanaged<DockAXObserverService>.fromOpaque(refcon).takeUnretainedValue()
                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                    if let tap = service.gestureTap {
                        CGEvent.tapEnable(tap: tap, enable: true)
                    }
                    return Unmanaged.passUnretained(event)
                }
                let consumed = service.handleDockGestureEvent(type: type, event: event)
                return consumed ? nil : Unmanaged.passUnretained(event)
            },
            userInfo: refcon
        ) else { return }

        gestureTap = tap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        gestureRunLoopSource = source
        if let source {
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        }
        CGEvent.tapEnable(tap: tap, enable: true)
    }

    private func removeGestureTap() {
        if let source = gestureRunLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
            gestureRunLoopSource = nil
        }
        if let tap = gestureTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
            gestureTap = nil
        }
    }

    private func handleDockGestureEvent(type: CGEventType, event: CGEvent) -> Bool {
        // Fast spatial pre-filter: immediately pass through if cursor is outside 220pt Dock edge band
        let cursorAppKit = DockCoordinateSpace.quartzToAppKit(point: event.location)
        guard isCursorNearDockEdge(cursorAppKit, bandWidth: 220) else {
            return false
        }

        if type == .rightMouseDown && quickQuitEnabled {
            let flags = event.flags
            guard flags.contains(.maskCommand) else { return false }
            let force = flags.contains(.maskAlternate)
            guard case let .app(bundleID, _, pid, _, _, _) = resolveDockItemAtCursor(),
                  bundleID != "com.apple.finder",
                  bundleID != "com.apple.dock",
                  let pid,
                  pid != ProcessInfo.processInfo.processIdentifier,
                  let app = NSRunningApplication(processIdentifier: pid) else {
                return false
            }
            if force {
                _ = app.forceTerminate()
            } else {
                _ = app.terminate()
            }
            return true
        }

        if type == .scrollWheel && scrollAction != .disabled {
            // Ignore inertia/momentum scroll ticks
            let momentum = event.getIntegerValueField(.scrollWheelEventMomentumPhase)
            guard momentum == 0 else { return false }
            let deltaY = event.getDoubleValueField(.scrollWheelEventPointDeltaAxis1)
            let lineDelta = event.getIntegerValueField(.scrollWheelEventDeltaAxis1)
            guard abs(deltaY) > 1.5 || lineDelta != 0 else { return false }

            // Resolve Dock app target BEFORE throttling so normal app scrolling near the Dock edge is never swallowed
            guard case let .app(_, _, pid, _, _, _) = resolveDockItemAtCursor(),
                  let pid else {
                return false
            }

            let now = CFAbsoluteTimeGetCurrent()
            guard now - lastScrollActionTime >= 0.30 else { return true }
            lastScrollActionTime = now
            let isUp = (lineDelta != 0 ? lineDelta > 0 : deltaY > 0)

            switch scrollAction {
            case .disabled:
                return false
            case .hideOrShow:
                if let app = NSRunningApplication(processIdentifier: pid) {
                    if isUp {
                        app.unhide()
                        app.activate(options: [])
                    } else {
                        app.hide()
                    }
                }
                return true
            case .cycleWindows:
                Task.detached(priority: .userInitiated) {
                    CmdTabWindowActionExecutor.cycleWindows(forPID: pid, reverse: !isUp)
                }
                return true
            case .adjustVolume:
                Self.adjustSystemOutputVolume(step: isUp ? 0.0625 : -0.0625)
                return true
            }
        }

        return false
    }

    private func isCursorNearDockEdge(_ cursor: CGPoint, bandWidth: CGFloat) -> Bool {
        let edge = DockCoordinateSpace.currentDockEdge()
        for screen in NSScreen.screens {
            let f = screen.frame
            guard f.contains(cursor) else { continue }
            switch edge {
            case .bottom: return (cursor.y - f.minY) <= bandWidth
            case .left: return (cursor.x - f.minX) <= bandWidth
            case .right: return (f.maxX - cursor.x) <= bandWidth
            }
        }
        return false
    }

    // MARK: CoreAudio Output Volume Adjustment (No shell execution)

    private static func adjustSystemOutputVolume(step: Float) {
        var defaultOutputID = AudioDeviceID(kAudioObjectUnknown)
        var propSize = UInt32(MemoryLayout<AudioDeviceID>.size)
        var defaultAddress = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &defaultAddress,
            0,
            nil,
            &propSize,
            &defaultOutputID
        ) == noErr, defaultOutputID != kAudioObjectUnknown else { return }

        var volumeAddress = AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        var volume: Float32 = 0
        var volSize = UInt32(MemoryLayout<Float32>.size)
        guard AudioObjectGetPropertyData(defaultOutputID, &volumeAddress, 0, nil, &volSize, &volume) == noErr else { return }
        var next = min(max(volume + step, 0.0), 1.0)
        AudioObjectSetPropertyData(defaultOutputID, &volumeAddress, 0, nil, volSize, &next)
    }

    // MARK: AX Helpers

    nonisolated static func copyAXChildren(of element: AXUIElement) -> [AXUIElement] {
        AXUIElementSetMessagingTimeout(element, 0.20)
        var ref: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &ref) == .success,
              let list = ref as? [AXUIElement] else { return [] }
        return list
    }

    nonisolated static func copyStringAttr(_ element: AXUIElement, _ attr: CFString) -> String? {
        AXUIElementSetMessagingTimeout(element, 0.20)
        var ref: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attr, &ref) == .success else { return nil }
        return ref as? String
    }

    nonisolated static func copyURLAttr(_ element: AXUIElement, _ attr: CFString) -> URL? {
        AXUIElementSetMessagingTimeout(element, 0.20)
        var ref: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attr, &ref) == .success else { return nil }
        if let url = ref as? URL { return url }
        if let nsurl = ref as? NSURL { return nsurl as URL }
        return nil
    }

    nonisolated static func copyFrame(of element: AXUIElement) -> CGRect? {
        AXUIElementSetMessagingTimeout(element, 0.20)
        var posRef: CFTypeRef?
        var sizeRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXPositionAttribute as CFString, &posRef) == .success,
              AXUIElementCopyAttributeValue(element, kAXSizeAttribute as CFString, &sizeRef) == .success,
              let pVal = posRef, CFGetTypeID(pVal) == AXValueGetTypeID(),
              let sVal = sizeRef, CFGetTypeID(sVal) == AXValueGetTypeID() else {
            return nil
        }
        var pt = CGPoint.zero
        var sz = CGSize.zero
        guard AXValueGetValue(pVal as! AXValue, .cgPoint, &pt),
              AXValueGetValue(sVal as! AXValue, .cgSize, &sz) else { return nil }
        return CGRect(origin: pt, size: sz)
    }

    nonisolated static func resolveBundleIdentifier(forDockItem item: AXUIElement) -> String? {
        if let url = copyURLAttr(item, kAXURLAttribute as CFString),
           let bundle = Bundle(url: url),
           let bid = bundle.bundleIdentifier {
            return bid
        }
        if let title = copyStringAttr(item, kAXTitleAttribute as CFString), !title.isEmpty {
            return NSWorkspace.shared.runningApplications.first { $0.localizedName == title }?.bundleIdentifier
        }
        return nil
    }
}

// MARK: - Window Snap AX Executor (Size -> Position -> Size + AXEnhancedUserInterface Guard)

public enum DockWindowSnapExecutor: Sendable {
    public struct WindowTarget: @unchecked Sendable {
        public let element: AXUIElement
        public let pid: pid_t
        public let initialFrameQuartz: CGRect
        public let selfWindowNumber: Int?

        public init(element: AXUIElement, pid: pid_t, initialFrameQuartz: CGRect, selfWindowNumber: Int? = nil) {
            self.element = element
            self.pid = pid
            self.initialFrameQuartz = initialFrameQuartz
            self.selfWindowNumber = selfWindowNumber
        }
    }

    public static func windowTarget(atCursorAppKit cursorAppKit: CGPoint) -> WindowTarget? {
        let ownPID = ProcessInfo.processInfo.processIdentifier
        let quartzPt = DockCoordinateSpace.appKitToQuartz(point: cursorAppKit)

        // Check SideClick's own normal titled window directly on the main thread (never synchronous self-AX)
        if Thread.isMainThread,
           let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] {
            for info in list {
                guard let layer = info[kCGWindowLayer as String] as? Int, layer == 0,
                      let pid = (info[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value,
                      let winID = (info[kCGWindowNumber as String] as? NSNumber)?.intValue,
                      let boundsDict = info[kCGWindowBounds as String] as? [String: Any],
                      let bounds = CGRect(dictionaryRepresentation: boundsDict as CFDictionary),
                      bounds.contains(quartzPt),
                      bounds.width >= 100, bounds.height >= 80 else {
                    continue
                }
                if pid == ownPID {
                    let matched = MainActor.assumeIsolated {
                        NSApp.windows.first {
                            $0.isVisible && !($0 is NSPanel) && $0.level == .normal
                                && $0.styleMask.contains(.titled)
                                && $0.windowNumber == winID
                        }
                    }
                    if let win = matched {
                        let frameQ = MainActor.assumeIsolated {
                            DockCoordinateSpace.appKitToQuartz(rect: win.frame)
                        }
                        return WindowTarget(
                            element: AXUIElementCreateApplication(ownPID),
                            pid: ownPID,
                            initialFrameQuartz: frameQ,
                            selfWindowNumber: winID
                        )
                    }
                }
                break
            }
        }

        guard AXIsProcessTrusted() else { return nil }
        let systemWide = AXUIElementCreateSystemWide()

        var elementRef: AXUIElement?
        guard AXUIElementCopyElementAtPosition(systemWide, Float(quartzPt.x), Float(quartzPt.y), &elementRef) == .success,
              var current = elementRef else { return nil }

        var pid: pid_t = 0
        AXUIElementGetPid(current, &pid)
        guard pid != 0, pid != ownPID else { return nil }

        // Walk up to the enclosing AXWindow element
        for _ in 0..<16 {
            let role = DockAXObserverService.copyStringAttr(current, kAXRoleAttribute as CFString)
            if role == (kAXWindowRole as String) {
                guard let frame = DockAXObserverService.copyFrame(of: current) else { return nil }
                AXUIElementSetMessagingTimeout(current, 0.20)
                return WindowTarget(element: current, pid: pid, initialFrameQuartz: frame)
            }
            var parentRef: CFTypeRef?
            guard AXUIElementCopyAttributeValue(current, kAXParentAttribute as CFString, &parentRef) == .success,
                  let parent = parentRef,
                  CFGetTypeID(parent) == AXUIElementGetTypeID() else {
                break
            }
            current = parent as! AXUIElement
        }
        return nil
    }

    /// Applies an AppKit-coordinate frame using `Size -> Position -> Size` with temporary
    /// `AXEnhancedUserInterface = false` workaround for Chromium/Electron apps.
    public static func applyFrameAppKit(_ appKitFrame: CGRect, to target: WindowTarget) {
        if target.pid == ProcessInfo.processInfo.processIdentifier {
            guard appKitFrame.width >= 120, appKitFrame.height >= 80,
                  appKitFrame.origin.x.isFinite, appKitFrame.origin.y.isFinite,
                  appKitFrame.size.width.isFinite, appKitFrame.size.height.isFinite else { return }
            let winNum = target.selfWindowNumber
            DispatchQueue.main.async {
                if let win = NSApp.windows.first(where: {
                    !($0 is NSPanel) && $0.styleMask.contains(.titled)
                        && (winNum == nil || $0.windowNumber == winNum)
                }) {
                    win.setFrame(appKitFrame, display: true)
                }
            }
            return
        }
        let quartzFrame = DockCoordinateSpace.appKitToQuartz(rect: appKitFrame)
        applyFrameQuartz(quartzFrame, to: target.element, pid: target.pid)
    }

    public static func applyFrameQuartz(_ quartzFrame: CGRect, to windowElement: AXUIElement, pid: pid_t) {
        guard pid != ProcessInfo.processInfo.processIdentifier else { return }
        guard quartzFrame.width >= 120, quartzFrame.height >= 80,
              quartzFrame.origin.x.isFinite, quartzFrame.origin.y.isFinite,
              quartzFrame.size.width.isFinite, quartzFrame.size.height.isFinite else { return }

        let appElement = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(appElement, 0.20)
        AXUIElementSetMessagingTimeout(windowElement, 0.20)

        // Temporarily disable AXEnhancedUserInterface on Chromium/Electron apps so resize doesn't stall
        var enhancedRef: CFTypeRef?
        let hadEnhanced = AXUIElementCopyAttributeValue(appElement, "AXEnhancedUserInterface" as CFString, &enhancedRef) == .success
            && ((enhancedRef as? NSNumber)?.boolValue == true)
        if hadEnhanced {
            AXUIElementSetAttributeValue(appElement, "AXEnhancedUserInterface" as CFString, kCFBooleanFalse)
        }
        defer {
            if hadEnhanced {
                AXUIElementSetAttributeValue(appElement, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue)
            }
        }

        var size = quartzFrame.size
        var origin = quartzFrame.origin
        if let sizeVal = AXValueCreate(.cgSize, &size) {
            AXUIElementSetAttributeValue(windowElement, kAXSizeAttribute as CFString, sizeVal)
        }
        if let posVal = AXValueCreate(.cgPoint, &origin) {
            AXUIElementSetAttributeValue(windowElement, kAXPositionAttribute as CFString, posVal)
        }
        if let sizeVal = AXValueCreate(.cgSize, &size) {
            AXUIElementSetAttributeValue(windowElement, kAXSizeAttribute as CFString, sizeVal)
        }
    }
}
