import AppKit
import ApplicationServices
import Foundation
import os

/// Thread-safe, read-only reader for macOS Dock notification badges (`AXStatusLabel`).
/// Cached for 2 seconds and strictly bounded by a 0.25s AX messaging timeout.
public final class CmdTabDockBadgesService: @unchecked Sendable {
    public static let shared = CmdTabDockBadgesService()

    private let cacheTTL: TimeInterval = 2.0
    private struct CacheState {
        var badges: [String: String] = [:]
        var lastReadAt: TimeInterval = -100
    }
    private let state = OSAllocatedUnfairLock<CacheState>(initialState: CacheState())

    private init() {}

    public func cachedBadges() -> [String: String] {
        state.withLock { $0.badges }
    }

    public func refreshAsync() async -> [String: String] {
        guard AXIsProcessTrusted() else {
            return [:]
        }
        let now = ProcessInfo.processInfo.systemUptime
        let check: (shouldRead: Bool, current: [String: String]) = state.withLock { s in
            if (now - s.lastReadAt) > cacheTTL {
                s.lastReadAt = now
                return (true, s.badges)
            }
            return (false, s.badges)
        }

        if !check.shouldRead {
            return check.current
        }

        let fresh = await Task.detached(priority: .userInitiated) {
            Self.readDockBadges()
        }.value

        state.withLock { s in
            s.badges = fresh
        }
        return fresh
    }

    private static func readDockBadges() -> [String: String] {
        guard let dockApp = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first else {
            return [:]
        }
        let root = AXUIElementCreateApplication(dockApp.processIdentifier)
        AXUIElementSetMessagingTimeout(root, 0.25)

        var childrenRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(root, kAXChildrenAttribute as CFString, &childrenRef) == .success,
              let rootChildren = childrenRef as? [AXUIElement] else {
            return [:]
        }

        var result: [String: String] = [:]
        for container in rootChildren {
            AXUIElementSetMessagingTimeout(container, 0.25)
            guard copyString(container, kAXRoleAttribute as CFString) == (kAXListRole as String) else {
                continue
            }
            var itemsRef: CFTypeRef?
            guard AXUIElementCopyAttributeValue(container, kAXChildrenAttribute as CFString, &itemsRef) == .success,
                  let items = itemsRef as? [AXUIElement] else {
                continue
            }
            for item in items {
                AXUIElementSetMessagingTimeout(item, 0.20)
                guard copyString(item, kAXSubroleAttribute as CFString) == "AXApplicationDockItem",
                      let badge = copyString(item, "AXStatusLabel" as CFString),
                      !badge.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                      let url = copyURL(item, kAXURLAttribute as CFString) else {
                    continue
                }
                result[url.standardizedFileURL.path] = badge.trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
        return result
    }

    private static func copyString(_ element: AXUIElement, _ attribute: CFString) -> String? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute, &value) == .success else { return nil }
        return value as? String
    }

    private static func copyURL(_ element: AXUIElement, _ attribute: CFString) -> URL? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute, &value) == .success else { return nil }
        if let url = value as? URL { return url }
        if let nsURL = value as? NSURL { return nsURL as URL }
        return nil
    }
}
