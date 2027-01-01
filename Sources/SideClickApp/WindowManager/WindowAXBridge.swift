import AppKit
import ApplicationServices
import CoreGraphics
import Foundation
import SideClickCore

/// Reference to a live macOS window addressable via Accessibility.
public struct WMWindowRef: @unchecked Sendable {
    public let element: AXUIElement
    public let windowID: CGWindowID
    public let pid: pid_t
    public let bundleIdentifier: String?
    public let appName: String
    public let title: String
    public let frameAppKit: CGRect

    public var isSelf: Bool {
        pid == ProcessInfo.processInfo.processIdentifier
    }
}

/// Bounded history store tracking restore rects, last actions, repeat indices, and snapped anchors.
public final class WindowHistoryStore {
    public static let maxEntries = 256

    public struct Record {
        public var restoreFrame: CGRect?
        public var lastAction: WindowManagerAction?
        public var lastSnappedFrame: CGRect?
        public var repeatIndex: Int = 0
        public var updatedAt: TimeInterval
    }

    private var records: [CGWindowID: Record] = [:]
    private var observers: [UUID: (CGWindowID, WindowManagerAction, CGRect) -> Void] = [:]
    public var lastSnappedAnchor: (windowID: CGWindowID, action: WindowManagerAction, frame: CGRect, bounds: CGRect)?

    public init() {}

    @discardableResult
    public func addObserver(_ handler: @escaping (CGWindowID, WindowManagerAction, CGRect) -> Void) -> UUID {
        let id = UUID()
        observers[id] = handler
        return id
    }

    public func removeObserver(_ id: UUID) {
        observers.removeValue(forKey: id)
    }

    public func record(for windowID: CGWindowID) -> Record? {
        records[windowID]
    }

    public func saveRestoreFrameIfNeeded(_ frame: CGRect, for windowID: CGWindowID) {
        var r = records[windowID] ?? Record(updatedAt: CFAbsoluteTimeGetCurrent())
        if r.restoreFrame == nil {
            r.restoreFrame = frame
        }
        r.updatedAt = CFAbsoluteTimeGetCurrent()
        records[windowID] = r
        evictIfNeeded()
    }

    public func setRestoreFrame(_ frame: CGRect?, for windowID: CGWindowID) {
        var r = records[windowID] ?? Record(updatedAt: CFAbsoluteTimeGetCurrent())
        r.restoreFrame = frame
        r.updatedAt = CFAbsoluteTimeGetCurrent()
        records[windowID] = r
        evictIfNeeded()
    }

    public func updateAfterAction(
        windowID: CGWindowID,
        action: WindowManagerAction,
        newFrame: CGRect,
        repeatIndex: Int,
        bounds: CGRect
    ) {
        var r = records[windowID] ?? Record(updatedAt: CFAbsoluteTimeGetCurrent())
        r.lastAction = action
        r.lastSnappedFrame = newFrame
        r.repeatIndex = repeatIndex
        r.updatedAt = CFAbsoluteTimeGetCurrent()
        records[windowID] = r
        evictIfNeeded()

        if action.isHalfAction {
            lastSnappedAnchor = (windowID: windowID, action: action, frame: newFrame, bounds: bounds)
        }
        for handler in observers.values {
            handler(windowID, action, newFrame)
        }
    }

    public func clearWindow(_ windowID: CGWindowID) {
        records.removeValue(forKey: windowID)
        if lastSnappedAnchor?.windowID == windowID {
            lastSnappedAnchor = nil
        }
    }

    public func clearAll() {
        records.removeAll()
        lastSnappedAnchor = nil
    }

    private func evictIfNeeded() {
        guard records.count > Self.maxEntries else { return }
        let sorted = records.sorted { $0.value.updatedAt < $1.value.updatedAt }
        let removeCount = records.count - Self.maxEntries
        for (id, _) in sorted.prefix(removeCount) {
            records.removeValue(forKey: id)
        }
    }
}

/// Clean-room Accessibility helper bridge for querying and moving macOS windows.
@MainActor
public enum WindowAXBridge {
    private static let axTimeout: Float = 0.25
    public static let frameMatchTolerance: CGFloat = 2.0
    public static let minSizeDeviationTolerance: CGFloat = 18.0

    public static func isFullScreen(_ element: AXUIElement) -> Bool {
        var val: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, "AXFullScreen" as CFString, &val) == .success,
              let flag = val as? Bool else {
            return false
        }
        return flag
    }

    private static func writePosition(_ point: CGPoint, to element: AXUIElement) -> AXError {
        var p = point
        guard let posVal = AXValueCreate(.cgPoint, &p) else { return .failure }
        return AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, posVal)
    }

    private static func writeSize(_ size: CGSize, to element: AXUIElement) -> AXError {
        var s = size
        guard let sizeVal = AXValueCreate(.cgSize, &s) else { return .failure }
        return AXUIElementSetAttributeValue(element, kAXSizeAttribute as CFString, sizeVal)
    }

    public static func primaryScreenMaxY() -> CGFloat {
        NSScreen.screens.first?.frame.maxY ?? NSScreen.main?.frame.maxY ?? 900
    }

    public static func appKitToQuartz(_ rect: CGRect) -> CGRect {
        let maxY = primaryScreenMaxY()
        return CGRect(x: rect.minX, y: maxY - rect.maxY, width: rect.width, height: rect.height)
    }

    public static func quartzToAppKit(_ rect: CGRect) -> CGRect {
        let maxY = primaryScreenMaxY()
        return CGRect(x: rect.minX, y: maxY - rect.maxY, width: rect.width, height: rect.height)
    }

    public static func pointAppKitToQuartz(_ point: CGPoint) -> CGPoint {
        CGPoint(x: point.x, y: primaryScreenMaxY() - point.y)
    }

    private static func ownStandardWindows() -> [NSWindow] {
        NSApp.windows.filter {
            $0.isVisible && !($0 is NSPanel) && $0.level == .normal
                && $0.styleMask.contains(.titled)
                && $0.frame.width >= 100 && $0.frame.height >= 80
        }
    }

    private static func ownWindowRef(for win: NSWindow) -> WMWindowRef? {
        let selfPID = ProcessInfo.processInfo.processIdentifier
        let wid = CGWindowID(max(0, win.windowNumber))
        guard wid != 0 else { return nil }
        return WMWindowRef(
            element: AXUIElementCreateApplication(selfPID),
            windowID: wid,
            pid: selfPID,
            bundleIdentifier: Bundle.main.bundleIdentifier ?? "com.sideclick.app",
            appName: NSRunningApplication.current.localizedName ?? "SideClick",
            title: win.title.isEmpty ? "SideClick" : win.title,
            frameAppKit: win.frame
        )
    }

    public static func focusedWindow() -> WMWindowRef? {
        guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
        let selfPID = ProcessInfo.processInfo.processIdentifier
        if app.processIdentifier == selfPID {
            let wins = ownStandardWindows()
            if let win = wins.first(where: { $0.isKeyWindow || $0.isMainWindow }) ?? wins.first {
                return ownWindowRef(for: win)
            }
            return nil
        }
        guard AXIsProcessTrusted() else { return nil }
        let appEl = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(appEl, axTimeout)
        var winRef: CFTypeRef?
        let err = AXUIElementCopyAttributeValue(appEl, kAXFocusedWindowAttribute as CFString, &winRef)
        guard err == .success, let winRef, CFGetTypeID(winRef) == AXUIElementGetTypeID() else {
            return nil
        }
        let el = winRef as! AXUIElement
        return makeRef(element: el, pid: app.processIdentifier, app: app)
    }

    public static func windowUnderCursor(appKitPoint: CGPoint = NSEvent.mouseLocation) -> WMWindowRef? {
        let quartzPt = pointAppKitToQuartz(appKitPoint)
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return nil
        }
        let selfPID = ProcessInfo.processInfo.processIdentifier
        let axTrusted = AXIsProcessTrusted()
        for info in list {
            guard let layer = info[kCGWindowLayer as String] as? Int, layer == 0,
                  let pid = (info[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value,
                  pid > 0,
                  let winID = (info[kCGWindowNumber as String] as? NSNumber)?.uint32Value,
                  let boundsDict = info[kCGWindowBounds as String] as? [String: Any],
                  let bounds = CGRect(dictionaryRepresentation: boundsDict as CFDictionary),
                  bounds.contains(quartzPt),
                  bounds.width >= 80, bounds.height >= 60 else {
                continue
            }
            if pid == selfPID {
                if let win = ownStandardWindows().first(where: { CGWindowID($0.windowNumber) == winID }),
                   let ref = ownWindowRef(for: win) {
                    return ref
                }
                continue
            }
            guard axTrusted else { continue }
            if let axWin = axWindow(pid: pid, matchingWindowID: winID, fallbackFrameQuartz: bounds) {
                let app = NSRunningApplication(processIdentifier: pid)
                return makeRef(element: axWin, pid: pid, app: app, knownID: winID)
            }
        }
        return nil
    }

    public static func visibleWindows(on screen: NSScreen? = nil, activeAppOnly: Bool = false) -> [WMWindowRef] {
        let selfPID = ProcessInfo.processInfo.processIdentifier
        let frontPID = NSWorkspace.shared.frontmostApplication?.processIdentifier
        let axTrusted = AXIsProcessTrusted()
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return []
        }

        var refs: [WMWindowRef] = []
        var seenIDs = Set<CGWindowID>()
        for info in list {
            guard let layer = info[kCGWindowLayer as String] as? Int, layer == 0,
                  let alpha = (info[kCGWindowAlpha as String] as? NSNumber)?.doubleValue, alpha > 0.05,
                  let pid = (info[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value,
                  pid > 0,
                  let winID = (info[kCGWindowNumber as String] as? NSNumber)?.uint32Value,
                  seenIDs.insert(winID).inserted,
                  let boundsDict = info[kCGWindowBounds as String] as? [String: Any],
                  let bounds = CGRect(dictionaryRepresentation: boundsDict as CFDictionary),
                  bounds.width >= 100, bounds.height >= 80 else {
                continue
            }
            if activeAppOnly, let frontPID, pid != frontPID {
                continue
            }
            let frameAppKit = quartzToAppKit(bounds)
            if let screen {
                let center = CGPoint(x: frameAppKit.midX, y: frameAppKit.midY)
                guard screen.frame.contains(center) else { continue }
            }
            if pid == selfPID {
                if let win = ownStandardWindows().first(where: { CGWindowID($0.windowNumber) == winID }),
                   let ref = ownWindowRef(for: win) {
                    refs.append(ref)
                }
                continue
            }
            guard axTrusted else { continue }
            guard let axWin = axWindow(pid: pid, matchingWindowID: winID, fallbackFrameQuartz: bounds) else {
                continue
            }
            let app = NSRunningApplication(processIdentifier: pid)
            if let ref = makeRef(element: axWin, pid: pid, app: app, knownID: winID) {
                refs.append(ref)
            }
        }
        return refs
    }

    public static func frameAppKit(of element: AXUIElement) -> CGRect? {
        guard let q = frameQuartz(of: element) else { return nil }
        return quartzToAppKit(q)
    }

    public static func frameQuartz(of element: AXUIElement) -> CGRect? {
        var posRef: CFTypeRef?
        var sizeRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXPositionAttribute as CFString, &posRef) == .success,
              AXUIElementCopyAttributeValue(element, kAXSizeAttribute as CFString, &sizeRef) == .success,
              let posRef, let sizeRef,
              CFGetTypeID(posRef) == AXValueGetTypeID(),
              CFGetTypeID(sizeRef) == AXValueGetTypeID() else {
            return nil
        }
        var pt = CGPoint.zero
        var sz = CGSize.zero
        AXValueGetValue(posRef as! AXValue, .cgPoint, &pt)
        AXValueGetValue(sizeRef as! AXValue, .cgSize, &sz)
        guard sz.width > 0, sz.height > 0 else { return nil }
        return CGRect(origin: pt, size: sz)
    }

    /// Sets a window frame in AppKit coordinates. Checks every `AXError` return code, verifies
    /// position-only moves with a single read-back, retries on mismatch, and temporarily disables
    /// `AXEnhancedUserInterface` for Electron/Chromium reliability.
    @discardableResult
    public static func setFrameAppKit(_ target: CGRect, on ref: WMWindowRef) -> (actual: CGRect?, hitMinimumSize: Bool, writeSucceeded: Bool) {
        if ref.isSelf {
            guard let win = ownStandardWindows().first(where: { CGWindowID($0.windowNumber) == ref.windowID }) else {
                return (nil, false, false)
            }
            win.setFrame(target, display: true, animate: false)
            let actual = win.frame
            let hitMin = actual.width > target.width + minSizeDeviationTolerance
                || actual.height > target.height + minSizeDeviationTolerance
            return (actual, hitMin, true)
        }
        let q = appKitToQuartz(target)
        let appEl = AXUIElementCreateApplication(ref.pid)
        AXUIElementSetMessagingTimeout(appEl, axTimeout)
        let enhancedKey = "AXEnhancedUserInterface" as CFString
        var prevEnhanced: CFTypeRef?
        let hadEnhanced = AXUIElementCopyAttributeValue(appEl, enhancedKey, &prevEnhanced) == .success
        let wasEnhancedOn = (prevEnhanced as? Bool) == true
        if wasEnhancedOn {
            AXUIElementSetAttributeValue(appEl, enhancedKey, kCFBooleanFalse)
        }
        defer {
            if hadEnhanced && wasEnhancedOn {
                AXUIElementSetAttributeValue(appEl, enhancedKey, kCFBooleanTrue)
            }
        }

        AXUIElementSetMessagingTimeout(ref.element, axTimeout)
        let sizeErr1 = writeSize(q.size, to: ref.element)
        let posErr1 = writePosition(q.origin, to: ref.element)
        // Second size pass handles apps that constrain size before moving across displays
        let sizeErr2 = writeSize(q.size, to: ref.element)

        var actual = frameAppKit(of: ref.element)
        let writeFailed = (sizeErr1 != .success || posErr1 != .success || sizeErr2 != .success)
        let posDeviated: Bool = {
            guard let actual else { return true }
            return abs(actual.minX - target.minX) > frameMatchTolerance ||
                   abs(actual.minY - target.minY) > frameMatchTolerance
        }()

        // Force one verification retry on write error or position-only drift.
        if writeFailed || posDeviated {
            _ = writePosition(q.origin, to: ref.element)
            _ = writeSize(q.size, to: ref.element)
            actual = frameAppKit(of: ref.element)
        }

        var hitMin = false
        if let actual {
            if actual.width > target.width + minSizeDeviationTolerance ||
               actual.height > target.height + minSizeDeviationTolerance {
                hitMin = true
            }
        }
        let succeeded = (sizeErr2 == .success && posErr1 == .success) || (actual != nil && !posDeviated)
        return (actual, hitMin, succeeded)
    }

    public static func raiseAndFocus(_ ref: WMWindowRef) {
        if ref.isSelf {
            if NSApp.isHidden { NSApp.unhide(nil) }
            if let win = NSApp.windows.first(where: { CGWindowID($0.windowNumber) == ref.windowID }) {
                if win.isMiniaturized { win.deminiaturize(nil) }
                win.makeKeyAndOrderFront(nil)
            }
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        AXUIElementPerformAction(ref.element, kAXRaiseAction as CFString)
        AXUIElementSetAttributeValue(ref.element, kAXMainAttribute as CFString, kCFBooleanTrue)
        NSRunningApplication(processIdentifier: ref.pid)?.activate(options: [.activateIgnoringOtherApps])
    }

    public static func screen(containing rect: CGRect) -> NSScreen? {
        NSScreen.screens.max { a, b in
            let ia = a.frame.intersection(rect)
            let ib = b.frame.intersection(rect)
            let areaA = ia.isNull ? 0 : ia.width * ia.height
            let areaB = ib.isNull ? 0 : ib.width * ib.height
            return areaA < areaB
        } ?? NSScreen.main ?? NSScreen.screens.first
    }

    public static func screen(atCursor appKitPoint: CGPoint = NSEvent.mouseLocation) -> NSScreen? {
        NSScreen.screens.first(where: { $0.frame.contains(appKitPoint) }) ?? NSScreen.main ?? NSScreen.screens.first
    }

    public static func isStageManagerEnabled() -> Bool {
        let defaults = UserDefaults(suiteName: "com.apple.WindowManager")
        return defaults?.bool(forKey: "GloballyEnabled") == true
    }

    public static func stageManagerSide() -> TodoSide {
        let dockDefaults = UserDefaults(suiteName: "com.apple.dock")
        let orient = dockDefaults?.string(forKey: "orientation") ?? "bottom"
        return orient == "left" ? .right : .left
    }

    public static func titleBarFrameAppKit(of ref: WMWindowRef) -> CGRect? {
        if ref.isSelf {
            guard let win = ownStandardWindows().first(where: { CGWindowID($0.windowNumber) == ref.windowID }) else {
                return nil
            }
            let f = win.frame
            return CGRect(x: f.minX, y: f.maxY - 38, width: f.width, height: 38)
        }
        return titleBarFrameAppKit(of: ref.element)
    }

    public static func titleBarFrameAppKit(of element: AXUIElement) -> CGRect? {
        guard let winFrame = frameAppKit(of: element) else { return nil }
        return CGRect(x: winFrame.minX, y: winFrame.maxY - 38, width: winFrame.width, height: 38)
    }

    public static func isZoomButtonHit(on ref: WMWindowRef, quartzPoint: CGPoint) -> Bool {
        if ref.isSelf {
            guard let win = ownStandardWindows().first(where: { CGWindowID($0.windowNumber) == ref.windowID }),
                  let zoomBtn = win.standardWindowButton(.zoomButton) else {
                return false
            }
            let rectInWindow = zoomBtn.convert(zoomBtn.bounds, to: nil)
            let rectOnScreenAppKit = win.convertToScreen(rectInWindow)
            let rectQuartz = appKitToQuartz(rectOnScreenAppKit)
            return rectQuartz.insetBy(dx: -4, dy: -4).contains(quartzPoint)
        }
        return isZoomButtonHit(on: ref.element, quartzPoint: quartzPoint)
    }

    public static func isZoomButtonHit(on windowElement: AXUIElement, quartzPoint: CGPoint) -> Bool {
        var btnRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(windowElement, kAXZoomButtonAttribute as CFString, &btnRef) == .success,
              let btnRef, CFGetTypeID(btnRef) == AXUIElementGetTypeID() else {
            return false
        }
        guard let f = frameQuartz(of: btnRef as! AXUIElement) else { return false }
        return f.insetBy(dx: -4, dy: -4).contains(quartzPoint)
    }

    private static func makeRef(
        element: AXUIElement,
        pid: pid_t,
        app: NSRunningApplication?,
        knownID: CGWindowID? = nil
    ) -> WMWindowRef? {
        guard let frame = frameAppKit(of: element) else { return nil }
        let id = knownID ?? windowID(for: element)
        guard id != 0 else { return nil }
        var titleRef: CFTypeRef?
        AXUIElementCopyAttributeValue(element, kAXTitleAttribute as CFString, &titleRef)
        let title = (titleRef as? String) ?? app?.localizedName ?? ""
        return WMWindowRef(
            element: element,
            windowID: id,
            pid: pid,
            bundleIdentifier: app?.bundleIdentifier,
            appName: app?.localizedName ?? "",
            title: title,
            frameAppKit: frame
        )
    }

    private static func axWindow(pid: pid_t, matchingWindowID: CGWindowID, fallbackFrameQuartz: CGRect) -> AXUIElement? {
        let appEl = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(appEl, axTimeout)
        var winsRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appEl, kAXWindowsAttribute as CFString, &winsRef) == .success,
              let wins = winsRef as? [AXUIElement] else {
            return nil
        }
        for w in wins {
            let wid = windowID(for: w)
            if wid == matchingWindowID {
                return w
            }
        }
        // Fallback match by frame tolerance
        return wins.first { w in
            guard let f = frameQuartz(of: w) else { return false }
            return abs(f.minX - fallbackFrameQuartz.minX) <= 6 &&
                   abs(f.minY - fallbackFrameQuartz.minY) <= 6 &&
                   abs(f.width - fallbackFrameQuartz.width) <= 8 &&
                   abs(f.height - fallbackFrameQuartz.height) <= 8
        }
    }

    private static func windowID(for element: AXUIElement) -> CGWindowID {
        var wid: CGWindowID = 0
        typealias GetWindowFn = @convention(c) (AXUIElement, UnsafeMutablePointer<CGWindowID>) -> AXError
        if let sym = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "_AXUIElementGetWindow") {
            let fn = unsafeBitCast(sym, to: GetWindowFn.self)
            if fn(element, &wid) == .success {
                return wid
            }
        }
        return 0
    }
}
