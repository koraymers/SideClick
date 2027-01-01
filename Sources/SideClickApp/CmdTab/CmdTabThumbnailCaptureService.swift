import AppKit
import CoreGraphics
import Foundation
import os
import ScreenCaptureKit
import SideClickCore

/// Ephemeral, bounded LRU thumbnail capture service for Cmd+Tab.
/// Strictly gated on live Screen Recording grant and wiped on screen sleep/lock.
public final class CmdTabThumbnailCaptureService: @unchecked Sendable {
    public static let shared = CmdTabThumbnailCaptureService()

    private let maxEntries = 48
    public static let captureTimeoutSeconds: TimeInterval = 2.0
    private struct CacheState {
        var images: [CGWindowID: CGImage] = [:]
        var order: [CGWindowID] = []
    }
    private let cache = OSAllocatedUnfairLock<CacheState>(initialState: CacheState())
    private let contentCacheLock = NSLock()
    private var cachedShareableWindows: [AnyObject] = []
    private var cachedShareableFetchedAt: TimeInterval = 0
    private var sleepObserver: NSObjectProtocol?
    private var lockObserver: NSObjectProtocol?

    private init() {
        sleepObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.screensDidSleepNotification,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            self?.clearCache()
        }
        lockObserver = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.apple.screenIsLocked"),
            object: nil,
            queue: nil
        ) { [weak self] _ in
            self?.clearCache()
        }
    }

    deinit {
        if let sleepObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(sleepObserver)
        }
        if let lockObserver {
            DistributedNotificationCenter.default().removeObserver(lockObserver)
        }
    }

    public func cachedThumbnail(for windowID: CGWindowID) -> CGImage? {
        cache.withLock { state in
            guard let img = state.images[windowID] else { return nil }
            if let idx = state.order.firstIndex(of: windowID) {
                state.order.remove(at: idx)
                state.order.append(windowID)
            }
            return img
        }
    }

    public func clearCache() {
        cache.withLock { state in
            state.images.removeAll()
            state.order.removeAll()
        }
    }

    public func captureThumbnail(
        windowID: CGWindowID,
        maxDimension: Int = 420
    ) async -> CGImage? {
        guard windowID != 0, CmdTabScreenRecordingPermission.hasLiveGrant() else {
            return nil
        }

        // Prefer ScreenCaptureKit on macOS 14+ (zero deprecated CGWindowListCreateImage dependency)
        // Bounded with a 2.0s timeout so a stalled capture never blocks subsequent thumbnails.
        if #available(macOS 14.0, *) {
            if let scImage = await captureWithScreenCaptureKitBounded(
                windowID: windowID,
                maxDimension: maxDimension,
                timeoutSeconds: Self.captureTimeoutSeconds
            ) {
                store(scImage, for: windowID)
                return scImage
            }
        }

        // Fallback via dynamic SkyLight bridge for minimized / inactive-Space / macOS 13 windows
        let fallback = await Task.detached(priority: .userInitiated) { () -> CGImage? in
            guard let raw = CmdTabSkyLightBridge.shared.captureWindowThumbnailCGImage(windowID: windowID) else {
                return nil
            }
            return Self.downscale(raw, maxDimension: maxDimension)
        }.value

        if let fallback {
            store(fallback, for: windowID)
        }
        return fallback
    }

    public func prefetchShareableWindows() async {
        guard CmdTabScreenRecordingPermission.hasLiveGrant() else { return }
        if #available(macOS 14.0, *) {
            let now = ProcessInfo.processInfo.systemUptime
            guard cachedSCWindows(now: now) == nil else { return }
            if let content = try? await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: false) {
                storeSCWindows(content.windows, at: ProcessInfo.processInfo.systemUptime)
            }
        }
    }

    @available(macOS 14.0, *)
    private func captureWithScreenCaptureKitBounded(
        windowID: CGWindowID,
        maxDimension: Int,
        timeoutSeconds: TimeInterval
    ) async -> CGImage? {
        await withCheckedContinuation { continuation in
            let resumed = OSAllocatedUnfairLock<Bool>(initialState: false)
            func finish(_ image: CGImage?) {
                let shouldResume = resumed.withLock { done -> Bool in
                    if done { return false }
                    done = true
                    return true
                }
                if shouldResume {
                    continuation.resume(returning: image)
                }
            }
            Task.detached(priority: .userInitiated) { [self] in
                let img = await self.captureWithScreenCaptureKit(windowID: windowID, maxDimension: maxDimension)
                finish(img)
            }
            Task.detached(priority: .userInitiated) {
                try? await Task.sleep(for: .milliseconds(Int(timeoutSeconds * 1000)))
                finish(nil)
            }
        }
    }

    @available(macOS 14.0, *)
    private func cachedSCWindows(now: TimeInterval) -> [SCWindow]? {
        contentCacheLock.lock()
        defer { contentCacheLock.unlock() }
        guard now - cachedShareableFetchedAt < 1.5, !cachedShareableWindows.isEmpty else { return nil }
        return cachedShareableWindows as? [SCWindow]
    }

    @available(macOS 14.0, *)
    private func storeSCWindows(_ windows: [SCWindow], at now: TimeInterval) {
        contentCacheLock.lock()
        cachedShareableWindows = windows
        cachedShareableFetchedAt = now
        contentCacheLock.unlock()
    }

    @available(macOS 14.0, *)
    private func captureWithScreenCaptureKit(windowID: CGWindowID, maxDimension: Int) async -> CGImage? {
        do {
            let now = ProcessInfo.processInfo.systemUptime
            let scWindows: [SCWindow]
            if let cachedWindows = cachedSCWindows(now: now) {
                scWindows = cachedWindows
            } else {
                let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: false)
                scWindows = content.windows
                storeSCWindows(content.windows, at: now)
            }
            guard let target = scWindows.first(where: { $0.windowID == windowID }) else {
                return nil
            }
            let frame = target.frame
            guard frame.width >= 20, frame.height >= 20 else { return nil }

            let scale = min(1.0, CGFloat(maxDimension) / max(frame.width, frame.height))
            let width = max(1, Int((frame.width * scale).rounded()))
            let height = max(1, Int((frame.height * scale).rounded()))

            let filter = SCContentFilter(desktopIndependentWindow: target)
            let config = SCStreamConfiguration()
            config.width = width
            config.height = height
            config.showsCursor = false
            config.ignoreShadowsDisplay = true
            config.ignoreShadowsSingleWindow = true

            return try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
        } catch {
            return nil
        }
    }

    private func store(_ image: CGImage, for windowID: CGWindowID) {
        cache.withLock { state in
            state.images[windowID] = image
            if let idx = state.order.firstIndex(of: windowID) {
                state.order.remove(at: idx)
            }
            state.order.append(windowID)
            while state.order.count > maxEntries {
                let oldest = state.order.removeFirst()
                state.images.removeValue(forKey: oldest)
            }
        }
    }

    private static func downscale(_ source: CGImage, maxDimension: Int) -> CGImage {
        let w = source.width
        let h = source.height
        let longest = max(w, h)
        guard longest > maxDimension, longest > 0 else { return source }
        let ratio = CGFloat(maxDimension) / CGFloat(longest)
        let targetW = max(1, Int((CGFloat(w) * ratio).rounded()))
        let targetH = max(1, Int((CGFloat(h) * ratio).rounded()))
        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(
                  data: nil,
                  width: targetW,
                  height: targetH,
                  bitsPerComponent: 8,
                  bytesPerRow: 0,
                  space: colorSpace,
                  bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
              ) else {
            return source
        }
        ctx.interpolationQuality = .medium
        ctx.draw(source, in: CGRect(x: 0, y: 0, width: targetW, height: targetH))
        return ctx.makeImage() ?? source
    }
}
