import AppKit
import ApplicationServices
import Carbon.HIToolbox
import CoreGraphics
import Foundation

/// Thread-safe window enumerator combining public `NSWorkspace` / `CGWindowListCopyWindowInfo` / AX
/// with optional SkyLight Space enrichment for inactive Spaces and Space badges.
public final class CmdTabWindowCatalogService: Sendable {
    public init() {}

    public func fetchSnapshot(
        mruBundleOrder: [String],
        activeBundleID: String?,
        includeOwnWindow: Bool = true
    ) -> (items: [CmdTabWindowItem], activeSpaceID: UInt64?, activeScreenID: CGDirectDisplayID?) {
        let ownPID = ProcessInfo.processInfo.processIdentifier
        let bridge = CmdTabSkyLightBridge.shared
        let topology = bridge.fetchSpaceTopology()

        let activeScreenID: CGDirectDisplayID? = NSScreen.main?.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
        let activeSpaceID: UInt64? = topology.allActiveSpaceIDs.first

        // Rank lookup for MRU ordering
        var mruRank: [String: Int] = [:]
        for (idx, bundle) in mruBundleOrder.enumerated() {
            let key = bundle.lowercased()
            if mruRank[key] == nil {
                mruRank[key] = idx
            }
        }

        let runningApps = NSWorkspace.shared.runningApplications.filter { app in
            guard app.activationPolicy == .regular else { return false }
            if app.processIdentifier == ownPID && !includeOwnWindow { return false }
            if app.bundleIdentifier == "com.apple.dock" || app.bundleIdentifier == "com.apple.finder" {
                return app.bundleIdentifier == "com.apple.finder"
            }
            return true
        }

        var appsByPID: [pid_t: NSRunningApplication] = [:]
        appsByPID.reserveCapacity(runningApps.count)
        for app in runningApps {
            appsByPID[app.processIdentifier] = app
        }

        // Gather CG window records (layer 0, reasonable size)
        var cgRecordsByPID: [pid_t: [(id: CGWindowID, title: String, bounds: CGRect, order: Int)]] = [:]
        var allCGWindowIDs: [CGWindowID] = []
        let cgList = (CGWindowListCopyWindowInfo([.optionAll, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]) ?? []
        for (order, entry) in cgList.enumerated() {
            guard let pid = entry[kCGWindowOwnerPID as String] as? pid_t,
                  appsByPID[pid] != nil else { continue }
            guard let layer = entry[kCGWindowLayer as String] as? Int, layer == 0 else { continue }
            guard let wid = entry[kCGWindowNumber as String] as? CGWindowID, wid != 0 else { continue }
            let boundsDict = entry[kCGWindowBounds as String] as? [String: Any]
            let bounds = boundsDict.flatMap { CGRect(dictionaryRepresentation: $0 as CFDictionary) } ?? .zero
            guard bounds.width >= 100 && bounds.height >= 80 else { continue }
            let title = (entry[kCGWindowName as String] as? String) ?? ""
            cgRecordsByPID[pid, default: []].append((wid, title, bounds, order))
            allCGWindowIDs.append(wid)
        }

        let spacesByWindowID = bridge.spacesForWindows(allCGWindowIDs)
        let primaryMaxY = NSScreen.screens.first?.frame.maxY ?? 0
        let screenFramesQuartz: [(CGDirectDisplayID, CGRect)] = NSScreen.screens.compactMap { screen in
            guard let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID else {
                return nil
            }
            let f = screen.frame
            let quartzFrame = CGRect(x: f.origin.x, y: primaryMaxY - f.maxY, width: f.width, height: f.height)
            return (id, quartzFrame)
        }

        func screenIDForBounds(_ bounds: CGRect) -> CGDirectDisplayID? {
            guard !screenFramesQuartz.isEmpty else { return activeScreenID }
            let center = CGPoint(x: bounds.midX, y: bounds.midY)
            for (id, frame) in screenFramesQuartz where frame.contains(center) {
                return id
            }
            return activeScreenID
        }

        let axTrusted = AXIsProcessTrusted()
        var items: [CmdTabWindowItem] = []
        var appsWithWindows = Set<pid_t>()

        for app in runningApps {
            let pid = app.processIdentifier
            let bundle = app.bundleIdentifier ?? "pid.\(pid)"
            let appName = app.localizedName ?? bundle
            let baseRank = mruRank[bundle.lowercased()] ?? (bundle.caseInsensitiveCompare(activeBundleID ?? "") == .orderedSame ? 0 : 500)
            let records = cgRecordsByPID[pid] ?? []

            if axTrusted {
                let axWindows = fetchAXWindows(
                    pid: pid,
                    isOwnProcess: (pid == ownPID),
                    fallbackRecords: records
                )
                if !axWindows.isEmpty {
                    appsWithWindows.insert(pid)
                    for (localIdx, win) in axWindows.enumerated() {
                        let spaceIDs = spacesByWindowID[win.windowID] ?? []
                        let spaceID = spaceIDs.first
                        let spaceNumber = spaceID.flatMap { topology.spaceNumberByID[$0] }
                        items.append(
                            CmdTabWindowItem(
                                windowID: win.windowID,
                                ownerPID: pid,
                                bundleIdentifier: bundle,
                                appName: appName,
                                title: win.title.isEmpty ? appName : win.title,
                                bounds: win.bounds,
                                spaceNumber: spaceNumber,
                                spaceID: spaceID,
                                screenID: screenIDForBounds(win.bounds),
                                isMinimized: win.isMinimized,
                                isHidden: app.isHidden,
                                isFullscreen: win.isFullscreen,
                                isWindowlessApp: false,
                                lastFocusedRank: baseRank * 100 + localIdx,
                                creationOrder: win.order,
                                bundlePath: app.bundleURL?.standardizedFileURL.path
                            )
                        )
                    }
                    continue
                }
            }

            // Fallback when AX is unavailable or app returned zero AX windows: use CGWindowList
            let cgCandidates = (pid == ownPID)
                ? records.filter { !$0.title.isEmpty || ($0.bounds.width >= 320 && $0.bounds.height >= 240) }
                : records
            if !cgCandidates.isEmpty {
                appsWithWindows.insert(pid)
                for (localIdx, rec) in cgCandidates.prefix(12).enumerated() {
                    let spaceIDs = spacesByWindowID[rec.id] ?? []
                    let spaceID = spaceIDs.first
                    let spaceNumber = spaceID.flatMap { topology.spaceNumberByID[$0] }
                    items.append(
                        CmdTabWindowItem(
                            windowID: rec.id,
                            ownerPID: pid,
                            bundleIdentifier: bundle,
                            appName: appName,
                            title: rec.title.isEmpty ? appName : rec.title,
                            bounds: rec.bounds,
                            spaceNumber: spaceNumber,
                            spaceID: spaceID,
                            screenID: screenIDForBounds(rec.bounds),
                            isMinimized: false,
                            isHidden: app.isHidden,
                            isFullscreen: false,
                            isWindowlessApp: false,
                            lastFocusedRank: baseRank * 100 + localIdx,
                            creationOrder: rec.order,
                            bundlePath: app.bundleURL?.standardizedFileURL.path
                        )
                    )
                }
            }
        }

        // Add windowless running apps
        for (idx, app) in runningApps.enumerated() where !appsWithWindows.contains(app.processIdentifier) {
            let bundle = app.bundleIdentifier ?? "pid.\(app.processIdentifier)"
            let appName = app.localizedName ?? bundle
            let baseRank = mruRank[bundle.lowercased()] ?? 500
            items.append(
                CmdTabWindowItem(
                    windowID: 0,
                    ownerPID: app.processIdentifier,
                    bundleIdentifier: bundle,
                    appName: appName,
                    title: appName,
                    bounds: .zero,
                    spaceNumber: nil,
                    spaceID: nil,
                    screenID: nil,
                    isMinimized: false,
                    isHidden: app.isHidden,
                    isFullscreen: false,
                    isWindowlessApp: true,
                    lastFocusedRank: baseRank * 100 + 99,
                    creationOrder: 10_000 + idx,
                    bundlePath: app.bundleURL?.standardizedFileURL.path
                )
            )
        }

        return (items, activeSpaceID, activeScreenID)
    }

    private struct AXWindowSnapshot {
        let windowID: CGWindowID
        let title: String
        let bounds: CGRect
        let isMinimized: Bool
        let isFullscreen: Bool
        let isStandard: Bool
        let order: Int
    }

    private struct AXElementMeta {
        let element: AXUIElement
        let index: Int
        let subrole: String?
        let title: String
        let isMinimized: Bool
        let isFullscreen: Bool
        let bounds: CGRect
        let hasParentWindow: Bool
        let hasMinimizeButton: Bool
    }

    private func fetchAXWindows(
        pid: pid_t,
        isOwnProcess: Bool = false,
        fallbackRecords: [(id: CGWindowID, title: String, bounds: CGRect, order: Int)]
    ) -> [AXWindowSnapshot] {
        let appElement = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(appElement, 0.20)

        var rawWindows: CFTypeRef?
        let err = AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &rawWindows)
        guard err == .success, let axElements = rawWindows as? [AXUIElement], !axElements.isEmpty else {
            return []
        }

        // Pass 1: gather metadata & standard window frames so auxiliary dialogs/Find bars can be filtered cleanly.
        var metas: [AXElementMeta] = []
        metas.reserveCapacity(axElements.count)
        var standardFrames: [CGRect] = []

        for (idx, element) in axElements.enumerated() {
            AXUIElementSetMessagingTimeout(element, 0.15)
            let role = copyStringAttr(element, kAXRoleAttribute as CFString)
            if let role, role != (kAXWindowRole as String) { continue }
            let subrole = copyStringAttr(element, kAXSubroleAttribute as CFString)
            if isOwnProcess {
                guard subrole == (kAXStandardWindowSubrole as String) else { continue }
            } else if let subrole, subrole != (kAXStandardWindowSubrole as String), subrole != (kAXDialogSubrole as String) {
                continue
            }

            let title = copyStringAttr(element, kAXTitleAttribute as CFString) ?? ""
            let isMinimized = copyBoolAttr(element, kAXMinimizedAttribute as CFString) ?? false
            let isFullscreen = copyBoolAttr(element, "AXFullScreen" as CFString) ?? false
            let pos = copyPointAttr(element, kAXPositionAttribute as CFString) ?? .zero
            let size = copySizeAttr(element, kAXSizeAttribute as CFString) ?? .zero
            let bounds = CGRect(origin: pos, size: size)
            if isOwnProcess && !isMinimized && (bounds.width < 200 || bounds.height < 150) {
                continue
            }
            let hasParentWindow = hasAXParentWindow(element)
            let hasMinimizeButton = hasAXAttributeElement(element, kAXMinimizeButtonAttribute as CFString)

            if subrole == (kAXStandardWindowSubrole as String), bounds.width >= 100, bounds.height >= 80 {
                standardFrames.append(bounds)
            }

            metas.append(
                AXElementMeta(
                    element: element,
                    index: idx,
                    subrole: subrole,
                    title: title,
                    isMinimized: isMinimized,
                    isFullscreen: isFullscreen,
                    bounds: bounds,
                    hasParentWindow: hasParentWindow,
                    hasMinimizeButton: hasMinimizeButton
                )
            )
        }

        // Pass 2: filter auxiliary bars (e.g. Chrome Find-in-Page), match CGWindowID, and deduplicate by windowID.
        var usedCGIDs = Set<CGWindowID>()
        var results: [AXWindowSnapshot] = []
        results.reserveCapacity(metas.count)

        for meta in metas {
            guard !CmdTabWindowFilterEngine.shouldExcludeAuxiliaryWindow(
                subrole: meta.subrole,
                bounds: meta.bounds,
                hasParentWindow: meta.hasParentWindow,
                hasMinimizeButton: meta.hasMinimizeButton,
                parentWindowFrames: standardFrames,
                isMinimized: meta.isMinimized
            ) else {
                continue
            }

            let isStandard = (meta.subrole == (kAXStandardWindowSubrole as String))
            var matchedID: CGWindowID = 0
            var matchedOrder = meta.index
            if let cgMatch = matchCGWindowID(
                axElement: meta.element,
                title: meta.title,
                bounds: meta.bounds,
                records: fallbackRecords,
                used: usedCGIDs,
                maxGeometryMismatch: isStandard ? nil : 240
            ) {
                matchedID = cgMatch.id
                matchedOrder = cgMatch.order
                usedCGIDs.insert(cgMatch.id)
            }

            let snapshot = AXWindowSnapshot(
                windowID: matchedID,
                title: meta.title,
                bounds: meta.bounds,
                isMinimized: meta.isMinimized,
                isFullscreen: meta.isFullscreen,
                isStandard: isStandard,
                order: matchedOrder
            )

            // Deduplicate per PID by non-zero CGWindowID, preferring AXStandardWindow (or larger bounds).
            if matchedID != 0, let dupIdx = results.firstIndex(where: { $0.windowID == matchedID }) {
                let existing = results[dupIdx]
                let newArea = snapshot.bounds.width * snapshot.bounds.height
                let oldArea = existing.bounds.width * existing.bounds.height
                if (snapshot.isStandard && !existing.isStandard)
                    || (snapshot.isStandard == existing.isStandard && newArea > oldArea) {
                    results[dupIdx] = snapshot
                }
                continue
            }

            results.append(snapshot)
        }
        return results
    }

    private func matchCGWindowID(
        axElement: AXUIElement,
        title: String,
        bounds: CGRect,
        records: [(id: CGWindowID, title: String, bounds: CGRect, order: Int)],
        used: Set<CGWindowID>,
        maxGeometryMismatch: CGFloat? = nil
    ) -> (id: CGWindowID, order: Int)? {
        if let exact = Self.windowIDFromAXElement(axElement), exact != 0 {
            if let rec = records.first(where: { $0.id == exact }) {
                return (rec.id, rec.order)
            }
            return (exact, 0)
        }
        // Fallback: match by geometry proximity + title
        var best: (id: CGWindowID, order: Int, score: CGFloat, rawDelta: CGFloat)?
        for rec in records where !used.contains(rec.id) {
            let dx = abs(rec.bounds.origin.x - bounds.origin.x)
            let dy = abs(rec.bounds.origin.y - bounds.origin.y)
            let dw = abs(rec.bounds.width - bounds.width)
            let dh = abs(rec.bounds.height - bounds.height)
            let rawDelta = dx + dy + dw + dh
            var score = rawDelta
            if !title.isEmpty && !rec.title.isEmpty && rec.title == title {
                score -= 500
            }
            if best == nil || score < best!.score {
                best = (rec.id, rec.order, score, rawDelta)
            }
        }
        guard let best else { return nil }
        if let limit = maxGeometryMismatch, best.rawDelta > limit {
            return nil
        }
        return (best.id, best.order)
    }

    private func hasAXParentWindow(_ element: AXUIElement) -> Bool {
        var parentRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXParentAttribute as CFString, &parentRef) == .success,
              let parent = parentRef,
              CFGetTypeID(parent) == AXUIElementGetTypeID() else {
            return false
        }
        let parentEl = parent as! AXUIElement
        AXUIElementSetMessagingTimeout(parentEl, 0.08)
        return copyStringAttr(parentEl, kAXRoleAttribute as CFString) == (kAXWindowRole as String)
    }

    private func hasAXAttributeElement(_ element: AXUIElement, _ attr: CFString) -> Bool {
        var val: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, attr, &val) == .success && val != nil
    }

    private static let axGetWindowFn: (@convention(c) (AXUIElement, UnsafeMutablePointer<CGWindowID>) -> AXError)? = {
        guard let handle = dlopen("/System/Library/Frameworks/ApplicationServices.framework/ApplicationServices", RTLD_LAZY),
              let sym = dlsym(handle, "_AXUIElementGetWindow") else { return nil }
        return unsafeBitCast(sym, to: (@convention(c) (AXUIElement, UnsafeMutablePointer<CGWindowID>) -> AXError).self)
    }()

    fileprivate static func windowIDFromAXElement(_ element: AXUIElement) -> CGWindowID? {
        guard let fn = axGetWindowFn else { return nil }
        var wid: CGWindowID = 0
        return fn(element, &wid) == .success && wid != 0 ? wid : nil
    }

    fileprivate func copyStringAttr(_ element: AXUIElement, _ attr: CFString) -> String? {
        var val: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attr, &val) == .success else { return nil }
        return val as? String
    }

    fileprivate func copyBoolAttr(_ element: AXUIElement, _ attr: CFString) -> Bool? {
        var val: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attr, &val) == .success else { return nil }
        return (val as? NSNumber)?.boolValue
    }

    fileprivate func copyPointAttr(_ element: AXUIElement, _ attr: CFString) -> CGPoint? {
        var val: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attr, &val) == .success,
              let axVal = val,
              CFGetTypeID(axVal) == AXValueGetTypeID() else { return nil }
        var point = CGPoint.zero
        return AXValueGetValue(axVal as! AXValue, .cgPoint, &point) ? point : nil
    }

    fileprivate func copySizeAttr(_ element: AXUIElement, _ attr: CFString) -> CGSize? {
        var val: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attr, &val) == .success,
              let axVal = val,
              CFGetTypeID(axVal) == AXValueGetTypeID() else { return nil }
        var size = CGSize.zero
        return AXValueGetValue(axVal as! AXValue, .cgSize, &size) ? size : nil
    }

    /// Lightweight check for `.whenFullscreen` App Exceptions with a strict 0.10s AX timeout.
    public static func isFrontmostWindowFullscreen(pid: pid_t) -> Bool {
        guard AXIsProcessTrusted() else { return false }
        let appElement = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(appElement, 0.10)
        var focusedRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appElement, kAXFocusedWindowAttribute as CFString, &focusedRef) == .success,
              let focused = focusedRef,
              CFGetTypeID(focused) == AXUIElementGetTypeID() else {
            return false
        }
        let windowElement = focused as! AXUIElement
        AXUIElementSetMessagingTimeout(windowElement, 0.10)
        var fsRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(windowElement, "AXFullScreen" as CFString, &fsRef) == .success,
              let isFS = fsRef as? NSNumber else {
            return false
        }
        return isFS.boolValue
    }
}

/// Executes focus, close, minimize, fullscreen, hide, and quit actions on Cmd+Tab items.
public enum CmdTabWindowActionExecutor: Sendable {
    private static func isOwn(_ item: CmdTabWindowItem) -> Bool {
        item.ownerPID == ProcessInfo.processInfo.processIdentifier
    }

    @MainActor
    private static func findOwnWindow(for windowID: CGWindowID) -> NSWindow? {
        let standard = NSApp.windows.filter { !($0 is NSPanel) && $0.styleMask.contains(.titled) }
        if windowID != 0, let exact = standard.first(where: { CGWindowID($0.windowNumber) == windowID }) {
            return exact
        }
        return standard.first(where: { $0.isMainWindow || $0.isKeyWindow }) ?? standard.first
    }

    public static func focus(
        item: CmdTabWindowItem,
        cursorFollowFocus: CmdTabCursorFollowFocus
    ) {
        if isOwn(item) {
            let wid = item.windowID
            let isMin = item.isMinimized
            DispatchQueue.main.async {
                if NSApp.isHidden { NSApp.unhide(nil) }
                if let win = findOwnWindow(for: wid) {
                    if isMin || win.isMiniaturized { win.deminiaturize(nil) }
                    win.makeKeyAndOrderFront(nil)
                } else {
                    NotificationCenter.default.post(name: Notification.Name("SideClick.reopenSettingsRequested"), object: nil)
                }
                NSApp.activate(ignoringOtherApps: true)
            }
            maybeWarpCursor(to: item, policy: cursorFollowFocus)
            return
        }
        guard let app = NSRunningApplication(processIdentifier: item.ownerPID) else { return }
        if app.isHidden {
            app.unhide()
        }

        if !item.isWindowlessApp, let element = findAXWindowElement(for: item) {
            if item.isMinimized {
                AXUIElementSetAttributeValue(element, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
            }
            _ = AXUIElementPerformAction(element, kAXRaiseAction as CFString)
            AXUIElementSetAttributeValue(element, kAXMainAttribute as CFString, kCFBooleanTrue)
        }

        let usedSkyLight = CmdTabSkyLightBridge.shared.focusWindow(
            pid: item.ownerPID,
            windowID: item.windowID,
            spaceID: item.spaceID
        )
        if !usedSkyLight || item.isWindowlessApp {
            app.activate(options: [.activateIgnoringOtherApps])
        } else {
            // Ensure app becomes frontmost even on single-Space setups
            app.activate(options: [])
        }

        maybeWarpCursor(to: item, policy: cursorFollowFocus)
    }

    @discardableResult
    public static func close(item: CmdTabWindowItem) -> Bool {
        if isOwn(item) {
            guard !item.isWindowlessApp else { return false }
            let wid = item.windowID
            DispatchQueue.main.async {
                findOwnWindow(for: wid)?.performClose(nil)
            }
            return true
        }
        guard !item.isWindowlessApp,
              let element = findAXWindowElement(for: item) else { return false }
        AXUIElementSetMessagingTimeout(element, 0.20)
        var closeBtn: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXCloseButtonAttribute as CFString, &closeBtn) == .success,
              let closeBtn else { return false }
        let btnEl = closeBtn as! AXUIElement
        AXUIElementSetMessagingTimeout(btnEl, 0.20)
        return AXUIElementPerformAction(btnEl, kAXPressAction as CFString) == .success
    }

    @discardableResult
    public static func toggleMinimize(item: CmdTabWindowItem) -> Bool {
        if isOwn(item) {
            guard !item.isWindowlessApp else { return false }
            let wid = item.windowID
            let isMin = item.isMinimized
            DispatchQueue.main.async {
                guard let win = findOwnWindow(for: wid) else { return }
                if isMin || win.isMiniaturized {
                    win.deminiaturize(nil)
                } else {
                    win.miniaturize(nil)
                }
            }
            return true
        }
        guard !item.isWindowlessApp,
              let element = findAXWindowElement(for: item) else { return false }
        AXUIElementSetMessagingTimeout(element, 0.20)
        let target: CFBoolean = item.isMinimized ? kCFBooleanFalse : kCFBooleanTrue
        return AXUIElementSetAttributeValue(element, kAXMinimizedAttribute as CFString, target) == .success
    }

    @discardableResult
    public static func toggleFullscreen(item: CmdTabWindowItem) -> Bool {
        if isOwn(item) {
            guard !item.isWindowlessApp else { return false }
            let wid = item.windowID
            DispatchQueue.main.async {
                findOwnWindow(for: wid)?.toggleFullScreen(nil)
            }
            return true
        }
        guard !item.isWindowlessApp,
              let element = findAXWindowElement(for: item) else { return false }
        AXUIElementSetMessagingTimeout(element, 0.20)
        let target: CFBoolean = item.isFullscreen ? kCFBooleanFalse : kCFBooleanTrue
        return AXUIElementSetAttributeValue(element, "AXFullScreen" as CFString, target) == .success
    }

    @discardableResult
    public static func toggleHideApp(item: CmdTabWindowItem) -> Bool {
        if isOwn(item) {
            let isHid = item.isHidden
            DispatchQueue.main.async {
                if isHid || NSApp.isHidden {
                    NSApp.unhide(nil)
                } else {
                    NSApp.hide(nil)
                }
            }
            return true
        }
        guard let app = NSRunningApplication(processIdentifier: item.ownerPID) else { return false }
        return item.isHidden ? app.unhide() : app.hide()
    }

    @discardableResult
    public static func quitApp(item: CmdTabWindowItem) -> Bool {
        if isOwn(item) {
            DispatchQueue.main.async { NSApp.terminate(nil) }
            return true
        }
        guard let app = NSRunningApplication(processIdentifier: item.ownerPID) else { return false }
        return app.terminate()
    }

    @discardableResult
    public static func forceQuitApp(item: CmdTabWindowItem) -> Bool {
        if isOwn(item) {
            DispatchQueue.main.async { NSApp.terminate(nil) }
            return true
        }
        guard let app = NSRunningApplication(processIdentifier: item.ownerPID) else { return false }
        return app.forceTerminate()
    }

    /// Opens dropped file URLs with the target window's application.
    public static func openFiles(_ urls: [URL], in item: CmdTabWindowItem) {
        let fileURLs = urls.filter(\.isFileURL)
        guard !fileURLs.isEmpty,
              item.ownerPID != ProcessInfo.processInfo.processIdentifier,
              let appURL = NSRunningApplication(processIdentifier: item.ownerPID)?.bundleURL
                ?? item.bundlePath.map({ URL(fileURLWithPath: $0) }) else {
            return
        }
        if !item.isWindowlessApp && !item.isBrowserTab {
            focus(item: item, cursorFollowFocus: .never)
        }
        let openConfig = NSWorkspace.OpenConfiguration()
        openConfig.activates = true
        NSWorkspace.shared.open(fileURLs, withApplicationAt: appURL, configuration: openConfig) { _, _ in }
    }

    @discardableResult
    public static func maximize(item: CmdTabWindowItem) -> Bool {
        if isOwn(item) {
            guard !item.isWindowlessApp else { return false }
            let wid = item.windowID
            DispatchQueue.main.async {
                guard let win = findOwnWindow(for: wid),
                      let screen = win.screen ?? NSScreen.main ?? NSScreen.screens.first else { return }
                if win.isMiniaturized { win.deminiaturize(nil) }
                win.setFrame(screen.visibleFrame, display: true)
                win.makeKeyAndOrderFront(nil)
            }
            return true
        }
        guard !item.isWindowlessApp,
              AXIsProcessTrusted(),
              let element = findAXWindowElement(for: item) else { return false }
        AXUIElementSetMessagingTimeout(element, 0.20)
        guard let primaryHeight = NSScreen.screens.first?.frame.height else { return false }
        let targetScreen = NSScreen.screens.first { screen in
            let axScreen = CGRect(
                x: screen.frame.minX,
                y: primaryHeight - screen.frame.maxY,
                width: screen.frame.width,
                height: screen.frame.height
            )
            return axScreen.intersects(item.bounds)
        } ?? NSScreen.main ?? NSScreen.screens.first
        guard let targetScreen else { return false }
        let vf = targetScreen.visibleFrame
        var origin = CGPoint(x: vf.minX, y: primaryHeight - vf.maxY)
        var size = CGSize(width: vf.width, height: vf.height)
        guard let posValue = AXValueCreate(.cgPoint, &origin),
              let sizeValue = AXValueCreate(.cgSize, &size) else { return false }
        _ = AXUIElementSetAttributeValue(element, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
        let posErr = AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, posValue)
        let sizeErr = AXUIElementSetAttributeValue(element, kAXSizeAttribute as CFString, sizeValue)
        _ = AXUIElementPerformAction(element, kAXRaiseAction as CFString)
        return posErr == .success || sizeErr == .success
    }

    /// Performs a macOS Dock-click-style reopen on a windowless or background app so it restores
    /// its main window cleanly. Optionally triggers a New Window fallback when requested.
    public static func reopenApp(item: CmdTabWindowItem, openNewWindowFallback: Bool = false) {
        if isOwn(item) {
            let wid = item.windowID
            DispatchQueue.main.async {
                if NSApp.isHidden { NSApp.unhide(nil) }
                if let win = findOwnWindow(for: wid) {
                    if win.isMiniaturized { win.deminiaturize(nil) }
                    win.makeKeyAndOrderFront(nil)
                } else {
                    NotificationCenter.default.post(name: Notification.Name("SideClick.reopenSettingsRequested"), object: nil)
                }
                NSApp.activate(ignoringOtherApps: true)
            }
            return
        }
        let runningApp = NSRunningApplication(processIdentifier: item.ownerPID)
            ?? NSRunningApplication.runningApplications(withBundleIdentifier: item.bundleIdentifier).first
        if let runningApp, runningApp.isHidden {
            runningApp.unhide()
        }
        let appURL = runningApp?.bundleURL
            ?? item.bundlePath.map { URL(fileURLWithPath: $0) }
            ?? NSWorkspace.shared.urlForApplication(withBundleIdentifier: item.bundleIdentifier)

        if let appURL {
            let openConfig = NSWorkspace.OpenConfiguration()
            openConfig.activates = true
            NSWorkspace.shared.openApplication(at: appURL, configuration: openConfig) { _, _ in
                if openNewWindowFallback {
                    DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 0.18) {
                        guard AXIsProcessTrusted() else { return }
                        let appEl = AXUIElementCreateApplication(item.ownerPID)
                        AXUIElementSetMessagingTimeout(appEl, 0.15)
                        var rawWins: CFTypeRef?
                        let hasWindow: Bool = {
                            guard AXUIElementCopyAttributeValue(appEl, kAXWindowsAttribute as CFString, &rawWins) == .success,
                                  let wins = rawWins as? [AXUIElement] else {
                                return false
                            }
                            return !wins.isEmpty
                        }()
                        if !hasWindow && !openNewWindow(item: item) {
                            sendCommandN(to: item.ownerPID)
                        }
                    }
                }
            }
        } else {
            focus(item: item, cursorFollowFocus: .never)
        }
    }

    private static func sendCommandN(to pid: pid_t) {
        guard AXIsProcessTrusted(),
              let source = CGEventSource(stateID: .hidSystemState),
              let keyDown = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_N), keyDown: true),
              let keyUp = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_N), keyDown: false) else {
            return
        }
        keyDown.flags = .maskCommand
        keyUp.flags = .maskCommand
        keyDown.postToPid(pid)
        keyUp.postToPid(pid)
    }

    @discardableResult
    public static func openNewWindow(item: CmdTabWindowItem) -> Bool {
        guard item.ownerPID != ProcessInfo.processInfo.processIdentifier,
              AXIsProcessTrusted(),
              let app = NSRunningApplication(processIdentifier: item.ownerPID) else { return false }
        app.activate(options: [])
        let appElement = AXUIElementCreateApplication(item.ownerPID)
        AXUIElementSetMessagingTimeout(appElement, 0.20)
        var menuBarRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appElement, kAXMenuBarAttribute as CFString, &menuBarRef) == .success,
              let menuBar = menuBarRef else { return false }
        let menuBarEl = menuBar as! AXUIElement
        var barItemsRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(menuBarEl, kAXChildrenAttribute as CFString, &barItemsRef) == .success,
              let barItems = barItemsRef as? [AXUIElement] else { return false }
        // Inspect the File menu (typically index 2 after Apple + App menus, capped to first 6 menus).
        let candidates = ["new window", "new document", "new tab", "new"]
        for barItem in barItems.prefix(6) {
            AXUIElementSetMessagingTimeout(barItem, 0.20)
            var subMenusRef: CFTypeRef?
            guard AXUIElementCopyAttributeValue(barItem, kAXChildrenAttribute as CFString, &subMenusRef) == .success,
                  let subMenus = subMenusRef as? [AXUIElement],
                  let menu = subMenus.first else { continue }
            var itemsRef: CFTypeRef?
            guard AXUIElementCopyAttributeValue(menu, kAXChildrenAttribute as CFString, &itemsRef) == .success,
                  let menuItems = itemsRef as? [AXUIElement] else { continue }
            for keyword in candidates {
                for menuItem in menuItems.prefix(20) {
                    AXUIElementSetMessagingTimeout(menuItem, 0.20)
                    var titleRef: CFTypeRef?
                    if AXUIElementCopyAttributeValue(menuItem, kAXTitleAttribute as CFString, &titleRef) == .success,
                       let title = titleRef as? String {
                        let lower = title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                        if lower == keyword || (keyword == "new window" && lower.contains("new window")) {
                            return AXUIElementPerformAction(menuItem, kAXPressAction as CFString) == .success
                        }
                    }
                }
            }
        }
        return false
    }

    public static func cycleWindows(forPID pid: pid_t, reverse: Bool) {
        if pid == ProcessInfo.processInfo.processIdentifier {
            DispatchQueue.main.async {
                let standard = NSApp.windows.filter { $0.isVisible && !($0 is NSPanel) && $0.styleMask.contains(.titled) }
                guard standard.count > 1 else {
                    if let first = standard.first {
                        first.makeKeyAndOrderFront(nil)
                        NSApp.activate(ignoringOtherApps: true)
                    }
                    return
                }
                let target = reverse ? standard.last! : standard[1]
                if target.isMiniaturized { target.deminiaturize(nil) }
                target.makeKeyAndOrderFront(nil)
                NSApp.activate(ignoringOtherApps: true)
            }
            return
        }
        guard AXIsProcessTrusted() else { return }
        let appElement = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(appElement, 0.20)
        var rawWindows: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &rawWindows) == .success,
              let windows = rawWindows as? [AXUIElement],
              windows.count > 1 else { return }
        let standard = windows.filter { el in
            var roleRef: CFTypeRef?
            if AXUIElementCopyAttributeValue(el, kAXRoleAttribute as CFString, &roleRef) == .success,
               let role = roleRef as? String, role != (kAXWindowRole as String) {
                return false
            }
            return true
        }
        guard standard.count > 1 else { return }
        let target = reverse ? standard.last! : standard[1]
        AXUIElementSetMessagingTimeout(target, 0.20)
        AXUIElementSetAttributeValue(target, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
        _ = AXUIElementPerformAction(target, kAXRaiseAction as CFString)
        AXUIElementSetAttributeValue(target, kAXMainAttribute as CFString, kCFBooleanTrue)
        NSRunningApplication(processIdentifier: pid)?.activate(options: [])
    }

    private static func findAXWindowElement(for item: CmdTabWindowItem) -> AXUIElement? {
        let appElement = AXUIElementCreateApplication(item.ownerPID)
        AXUIElementSetMessagingTimeout(appElement, 0.25)
        var rawWindows: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &rawWindows) == .success,
              let windows = rawWindows as? [AXUIElement] else {
            return nil
        }

        if item.windowID != 0 {
            for element in windows {
                AXUIElementSetMessagingTimeout(element, 0.20)
                if CmdTabWindowCatalogService.windowIDFromAXElement(element) == item.windowID {
                    return element
                }
            }
        }
        // Fallback by title match
        if !item.title.isEmpty {
            for element in windows {
                AXUIElementSetMessagingTimeout(element, 0.20)
                var val: CFTypeRef?
                if AXUIElementCopyAttributeValue(element, kAXTitleAttribute as CFString, &val) == .success,
                   let title = val as? String,
                   title == item.title {
                    return element
                }
            }
        }
        // Never fall back to an arbitrary window when a specific windowID or title was requested.
        if item.windowID != 0 || !item.title.isEmpty {
            return nil
        }
        return windows.first
    }

    private static func maybeWarpCursor(to item: CmdTabWindowItem, policy: CmdTabCursorFollowFocus) {
        guard policy != .never, item.bounds.width > 10, item.bounds.height > 10 else { return }
        let center = CGPoint(x: item.bounds.midX, y: item.bounds.midY)
        if policy == .differentScreen {
            let currentMouse = NSEvent.mouseLocation
            let mouseScreen = NSScreen.screens.first { $0.frame.contains(currentMouse) }?.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
            if let mouseScreen, let targetScreen = item.screenID, mouseScreen == targetScreen {
                return
            }
        }
        CGWarpMouseCursorPosition(center)
    }
}
