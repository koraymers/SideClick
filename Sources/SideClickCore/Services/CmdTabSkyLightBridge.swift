import Carbon.HIToolbox
import CoreGraphics
import Darwin
import Foundation
import os

/// Snapshot of displays and Spaces retrieved via dynamic SkyLight bridge.
public struct CmdTabSpaceTopology: Equatable, Sendable {
    public let orderedSpaceIDs: [UInt64]
    public let spaceNumberByID: [UInt64: Int]
    public let activeSpaceIDByDisplayUUID: [String: UInt64]
    public let allActiveSpaceIDs: Set<UInt64>

    public static let empty = CmdTabSpaceTopology(
        orderedSpaceIDs: [],
        spaceNumberByID: [:],
        activeSpaceIDByDisplayUUID: [:],
        allActiveSpaceIDs: []
    )
}

/// Safe, zero-link runtime `dlopen` bridge to macOS SkyLight symbols.
/// Gracefully degrades on any macOS version where private symbols are absent or changed.
public final class CmdTabSkyLightBridge: @unchecked Sendable {
    public static let shared = CmdTabSkyLightBridge()

    private typealias CGSMainConnectionIDFn = @convention(c) () -> UInt32
    private typealias CGSCopyManagedDisplaySpacesFn = @convention(c) (UInt32) -> CFArray?
    private typealias CGSManagedDisplayGetCurrentSpaceFn = @convention(c) (UInt32, CFString) -> UInt64
    private typealias CGSCopySpacesForWindowsFn = @convention(c) (UInt32, Int, CFArray) -> CFArray?
    private typealias CGSCopyWindowsWithOptionsAndTagsFn = @convention(c) (
        UInt32, Int, CFArray, Int, UnsafeMutablePointer<Int>, UnsafeMutablePointer<Int>
    ) -> CFArray?
    private typealias CGSSetSymbolicHotKeyEnabledFn = @convention(c) (Int, Bool) -> CGError
    private typealias CGSHWCaptureWindowListFn = @convention(c) (
        UInt32, UnsafeMutablePointer<CGWindowID>, UInt32, UInt32
    ) -> Unmanaged<CFArray>?
    private typealias SLPSSetFrontProcessWithOptionsFn = @convention(c) (
        UnsafeMutablePointer<ProcessSerialNumber>, CGWindowID, UInt32
    ) -> CGError
    private typealias SLSSpaceSetFrontPSNFn = @convention(c) (
        UInt32, UInt64, ProcessSerialNumber
    ) -> CGError
    private typealias GetProcessForPIDFn = @convention(c) (
        pid_t, UnsafeMutablePointer<ProcessSerialNumber>
    ) -> OSStatus

    // Symbolic hotkey IDs for macOS native Command+Tab and Command+Shift+Tab
    private static let commandTabHotKeyID = 1
    private static let commandShiftTabHotKeyID = 2

    private let mainConnectionIDFn: CGSMainConnectionIDFn?
    private let copyManagedDisplaySpacesFn: CGSCopyManagedDisplaySpacesFn?
    private let getCurrentSpaceFn: CGSManagedDisplayGetCurrentSpaceFn?
    private let copySpacesForWindowsFn: CGSCopySpacesForWindowsFn?
    private let copyWindowsWithOptionsAndTagsFn: CGSCopyWindowsWithOptionsAndTagsFn?
    private let setSymbolicHotKeyEnabledFn: CGSSetSymbolicHotKeyEnabledFn?
    private let hwCaptureWindowListFn: CGSHWCaptureWindowListFn?
    private let setFrontProcessWithOptionsFn: SLPSSetFrontProcessWithOptionsFn?
    private let spaceSetFrontPSNFn: SLSSpaceSetFrontPSNFn?
    private let getProcessForPIDFn: GetProcessForPIDFn?

    private let lock = OSAllocatedUnfairLock<Bool>(initialState: false) // didDisableNativeCommandTab

    private init() {
        let skyLight = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY)
        let hiservices = dlopen("/System/Library/Frameworks/ApplicationServices.framework/ApplicationServices", RTLD_LAZY)

        func load<T>(_ handle: UnsafeMutableRawPointer?, _ name: String, as type: T.Type) -> T? {
            guard let handle, let sym = dlsym(handle, name) else { return nil }
            return unsafeBitCast(sym, to: type)
        }

        self.mainConnectionIDFn = load(skyLight, "CGSMainConnectionID", as: CGSMainConnectionIDFn.self)
        self.copyManagedDisplaySpacesFn = load(skyLight, "CGSCopyManagedDisplaySpaces", as: CGSCopyManagedDisplaySpacesFn.self)
        self.getCurrentSpaceFn = load(skyLight, "CGSManagedDisplayGetCurrentSpace", as: CGSManagedDisplayGetCurrentSpaceFn.self)
        self.copySpacesForWindowsFn = load(skyLight, "CGSCopySpacesForWindows", as: CGSCopySpacesForWindowsFn.self)
        self.copyWindowsWithOptionsAndTagsFn = load(skyLight, "CGSCopyWindowsWithOptionsAndTags", as: CGSCopyWindowsWithOptionsAndTagsFn.self)
        self.setSymbolicHotKeyEnabledFn = load(skyLight, "CGSSetSymbolicHotKeyEnabled", as: CGSSetSymbolicHotKeyEnabledFn.self)
        self.hwCaptureWindowListFn = load(skyLight, "CGSHWCaptureWindowList", as: CGSHWCaptureWindowListFn.self)
        self.setFrontProcessWithOptionsFn = load(skyLight, "_SLPSSetFrontProcessWithOptions", as: SLPSSetFrontProcessWithOptionsFn.self)
        self.spaceSetFrontPSNFn = load(skyLight, "SLSSpaceSetFrontPSN", as: SLSSpaceSetFrontPSNFn.self)
        self.getProcessForPIDFn = load(hiservices, "GetProcessForPID", as: GetProcessForPIDFn.self)
    }

    public var isAvailable: Bool {
        mainConnectionIDFn != nil && copyManagedDisplaySpacesFn != nil
    }

    public var canOverrideNativeCommandTab: Bool {
        setSymbolicHotKeyEnabledFn != nil
    }

    private func connectionID() -> UInt32? {
        guard let fn = mainConnectionIDFn else { return nil }
        let cid = fn()
        return cid != 0 ? cid : nil
    }

    public func fetchSpaceTopology() -> CmdTabSpaceTopology {
        guard let cid = connectionID(),
              let copySpaces = copyManagedDisplaySpacesFn,
              let raw = copySpaces(cid) as? [[String: Any]] else {
            return .empty
        }

        var ordered: [UInt64] = []
        var numberByID: [UInt64: Int] = [:]
        var activeByDisplay: [String: UInt64] = [:]
        var activeSet = Set<UInt64>()
        var nextIndex = 1

        for displayEntry in raw {
            let displayID = displayEntry["Display Identifier"] as? String
            if let spaces = displayEntry["Spaces"] as? [[String: Any]] {
                for space in spaces {
                    if let num = space["id64"] as? NSNumber {
                        let sid = num.uint64Value
                        if numberByID[sid] == nil {
                            ordered.append(sid)
                            numberByID[sid] = nextIndex
                            nextIndex += 1
                        }
                    }
                }
            }
            if let current = displayEntry["Current Space"] as? [String: Any],
               let num = current["id64"] as? NSNumber {
                let sid = num.uint64Value
                if let displayID { activeByDisplay[displayID] = sid }
                activeSet.insert(sid)
            } else if let displayID, let getCurrent = getCurrentSpaceFn {
                let sid = getCurrent(cid, displayID as CFString)
                if sid != 0 {
                    activeByDisplay[displayID] = sid
                    activeSet.insert(sid)
                }
            }
        }

        return CmdTabSpaceTopology(
            orderedSpaceIDs: ordered,
            spaceNumberByID: numberByID,
            activeSpaceIDByDisplayUUID: activeByDisplay,
            allActiveSpaceIDs: activeSet
        )
    }

    public func spacesForWindows(_ windowIDs: [CGWindowID]) -> [CGWindowID: [UInt64]] {
        guard !windowIDs.isEmpty,
              let cid = connectionID(),
              let copySpaces = copySpacesForWindowsFn else {
            return [:]
        }

        var result: [CGWindowID: [UInt64]] = [:]
        result.reserveCapacity(windowIDs.count)

        // Mask 7 = all spaces (current + other)
        for wid in windowIDs {
            let single = [NSNumber(value: wid)] as CFArray
            if let raw = copySpaces(cid, 7, single) as? [NSNumber], !raw.isEmpty {
                result[wid] = raw.map(\.uint64Value)
            }
        }
        return result
    }

    public func allSpaceWindowIDs(spaces: [UInt64]) -> [CGWindowID] {
        guard !spaces.isEmpty,
              let cid = connectionID(),
              let copyWindows = copyWindowsWithOptionsAndTagsFn else {
            return []
        }

        let spaceNumbers = spaces.map { NSNumber(value: $0) } as CFArray
        var setTags = 0
        var clearTags = 0
        // Options 0x7 = include invisible / all-spaces windows across inactive spaces
        guard let raw = copyWindows(cid, 0, spaceNumbers, 0x7, &setTags, &clearTags) as? [NSNumber] else {
            return []
        }
        return raw.map { CGWindowID($0.uint32Value) }
    }

    @discardableResult
    public func setNativeCommandTabOverridden(_ override: Bool) -> Bool {
        guard let setHotKey = setSymbolicHotKeyEnabledFn else { return false }

        if override {
            let err1 = setHotKey(Self.commandTabHotKeyID, false)
            let err2 = setHotKey(Self.commandShiftTabHotKeyID, false)
            let ok = (err1 == .success && err2 == .success)
            if ok {
                lock.withLock { $0 = true }
            } else {
                // Roll back partial override immediately
                _ = setHotKey(Self.commandTabHotKeyID, true)
                _ = setHotKey(Self.commandShiftTabHotKeyID, true)
                lock.withLock { $0 = false }
            }
            return ok
        } else {
            let didDisable = lock.withLock { current -> Bool in
                let prev = current
                current = false
                return prev
            }
            if didDisable {
                _ = setHotKey(Self.commandTabHotKeyID, true)
                _ = setHotKey(Self.commandShiftTabHotKeyID, true)
            }
            return true
        }
    }

    /// Guaranteed fail-safe called on pause, disable, quit, and app termination.
    public func restoreNativeCommandTabIfNeeded() {
        let shouldRestore = lock.withLock { current -> Bool in
            let prev = current
            current = false
            return prev
        }
        guard shouldRestore, let setHotKey = setSymbolicHotKeyEnabledFn else { return }
        _ = setHotKey(Self.commandTabHotKeyID, true)
        _ = setHotKey(Self.commandShiftTabHotKeyID, true)
    }

    public func focusWindow(pid: pid_t, windowID: CGWindowID, spaceID: UInt64?) -> Bool {
        guard let getPSN = getProcessForPIDFn,
              let setFront = setFrontProcessWithOptionsFn else {
            return false
        }

        var psn = ProcessSerialNumber()
        guard getPSN(pid, &psn) == noErr else { return false }

        // 0x200 = userGenerated switch so macOS does not suppress cross-app activation
        let err = setFront(&psn, windowID, 0x200)
        if let cid = connectionID(),
           let spaceID,
           spaceID != 0,
           let setSpaceFront = spaceSetFrontPSNFn {
            _ = setSpaceFront(cid, spaceID, psn)
        }
        return err == .success
    }

    /// Optional fallback thumbnail capture for minimized / inactive-Space windows when Screen Recording is granted.
    public func captureWindowThumbnailCGImage(windowID: CGWindowID) -> CGImage? {
        guard windowID != 0,
              let cid = connectionID(),
              let capture = hwCaptureWindowListFn else {
            return nil
        }

        var wid = windowID
        // Options: ignoreGlobalClipShape (1<<11) | fullSize (1<<19); omit bestResolution for fast small thumbnails
        let options: UInt32 = (1 << 11) | (1 << 19)
        guard let unmanaged = capture(cid, &wid, 1, options) else { return nil }
        let array = unmanaged.takeRetainedValue() as NSArray
        guard let first = array.firstObject else { return nil }
        if CFGetTypeID(first as CFTypeRef) == CGImage.typeID {
            return (first as! CGImage)
        }
        return nil
    }
}
