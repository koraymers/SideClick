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
    private let interactiveSessionLock = OSAllocatedUnfairLock<UInt64>(initialState: 0)
    private var sleepObserver: NSObjectProtocol?
    private var lockObserver: NSObjectProtocol?
    private var memoryPressureSource: DispatchSourceMemoryPressure?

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
        let source = DispatchSource.makeMemoryPressureSource(
            eventMask: [.warning, .critical],
            queue: .global(qos: .utility)
        )
        source.setEventHandler { [weak self, weak source] in
            guard let self, let source else { return }
            let event = source.data
            if event.contains(.critical) {
                self.clearCache()
            } else if event.contains(.warning) {
                self.evictColdHalf()
            }
        }
        source.resume()
        memoryPressureSource = source
    }

    deinit {
        if let sleepObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(sleepObserver)
        }
        if let lockObserver {
            DistributedNotificationCenter.default().removeObserver(lockObserver)
        }
        memoryPressureSource?.cancel()
    }

    public func beginInteractiveSession() -> UInt64 {
        interactiveSessionLock.withLock { id in
            id &+= 1
            return id
        }
    }

    public func cancelInteractiveCaptures() {
        interactiveSessionLock.withLock { id in
            id &+= 1
        }
    }

    private func isInteractiveSessionValid(_ expected: UInt64?) -> Bool {
        guard let expected else { return true }
        return interactiveSessionLock.withLock { $0 == expected }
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
        clearShareableWindowsCache()
    }

    public func evictColdHalf() {
        cache.withLock { state in
            let dropCount = max(1, state.order.count / 2)
            guard !state.order.isEmpty else { return }
            let toRemove = state.order.prefix(min(dropCount, state.order.count))
            for wid in toRemove {
                state.images.removeValue(forKey: wid)
            }
            state.order.removeFirst(min(dropCount, state.order.count))
        }
        clearShareableWindowsCache()
    }

    private func clearShareableWindowsCache() {
        contentCacheLock.lock()
        cachedShareableWindows.removeAll()
        cachedShareableFetchedAt = 0
        contentCacheLock.unlock()
    }

    /// Detects fully transparent or flat uniform single-color captured frames (e.g. purged background surfaces).
    public static func isLikelyBlankFrame(_ image: CGImage) -> Bool {
        let sampleSize = 16
        let bytesPerPixel = 4
        let bytesPerRow = sampleSize * bytesPerPixel
        var pixels = [UInt8](repeating: 0, count: sampleSize * bytesPerRow)
        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) else { return false }
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        let drawn = pixels.withUnsafeMutableBytes { rawBuffer -> Bool in
            guard let base = rawBuffer.baseAddress,
                  let ctx = CGContext(
                      data: base,
                      width: sampleSize,
                      height: sampleSize,
                      bitsPerComponent: 8,
                      bytesPerRow: bytesPerRow,
                      space: colorSpace,
                      bitmapInfo: bitmapInfo
                  ) else {
                return false
            }
            ctx.interpolationQuality = .low
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: sampleSize, height: sampleSize))
            return true
        }
        guard drawn else { return false }

        var maxAlpha: UInt8 = 0
        var minR: UInt8 = 255, maxR: UInt8 = 0
        var minG: UInt8 = 255, maxG: UInt8 = 0
        var minB: UInt8 = 255, maxB: UInt8 = 0
        var opaqueCount = 0

        for i in stride(from: 0, to: pixels.count, by: bytesPerPixel) {
            let r = pixels[i]
            let g = pixels[i + 1]
            let b = pixels[i + 2]
            let a = pixels[i + 3]
            if a > maxAlpha { maxAlpha = a }
            if a >= 16 {
                opaqueCount += 1
                if r < minR { minR = r }
                if r > maxR { maxR = r }
                if g < minG { minG = g }
                if g > maxG { maxG = g }
                if b < minB { minB = b }
                if b > maxB { maxB = b }
            }
        }

        if maxAlpha < 12 || opaqueCount == 0 {
            return true
        }
        return (Int(maxR) - Int(minR) <= 4)
            && (Int(maxG) - Int(minG) <= 4)
            && (Int(maxB) - Int(minB) <= 4)
    }

    public func captureThumbnail(
        windowID: CGWindowID,
        maxDimension: Int = 420,
        interactiveSession: UInt64? = nil,
        priority: TaskPriority = .userInitiated
    ) async -> CGImage? {
        guard windowID != 0,
              isInteractiveSessionValid(interactiveSession),
              CmdTabScreenRecordingPermission.hasLiveGrant() else {
            return nil
        }

        // Prefer ScreenCaptureKit on macOS 14+ (zero deprecated CGWindowListCreateImage dependency)
        // Bounded with a 2.0s timeout so a stalled capture never blocks subsequent thumbnails.
        if #available(macOS 14.0, *) {
            if let scImage = await captureWithScreenCaptureKitBounded(
                windowID: windowID,
                maxDimension: maxDimension,
                timeoutSeconds: Self.captureTimeoutSeconds,
                interactiveSession: interactiveSession,
                priority: priority
            ) {
                guard isInteractiveSessionValid(interactiveSession) else { return nil }
                guard !Self.isLikelyBlankFrame(scImage) else { return nil }
                store(scImage, for: windowID)
                return scImage
            }
        }

        guard isInteractiveSessionValid(interactiveSession) else { return nil }

        // Fallback via dynamic SkyLight bridge for minimized / inactive-Space / macOS 13 windows
        let fallback = await Task.detached(priority: priority) { () -> CGImage? in
            guard let raw = CmdTabSkyLightBridge.shared.captureWindowThumbnailCGImage(windowID: windowID) else {
                return nil
            }
            return Self.downscale(raw, maxDimension: maxDimension)
        }.value

        guard isInteractiveSessionValid(interactiveSession) else { return nil }
        if let fallback {
            guard !Self.isLikelyBlankFrame(fallback) else { return nil }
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
        timeoutSeconds: TimeInterval,
        interactiveSession: UInt64?,
        priority: TaskPriority
    ) async -> CGImage? {
        await withCheckedContinuation { continuation in
            let resumed = OSAllocatedUnfairLock<Bool>(initialState: false)
            let captureTaskBox = OSAllocatedUnfairLock<Task<Void, Never>?>(initialState: nil)
            func finish(_ image: CGImage?) {
                let shouldResume = resumed.withLock { done -> Bool in
                    if done { return false }
                    done = true
                    return true
                }
                if shouldResume {
                    if image == nil {
                        captureTaskBox.withLock { $0?.cancel() }
                    }
                    continuation.resume(returning: image)
                }
            }
            let worker = Task.detached(priority: priority) { [self] in
                guard !Task.isCancelled, self.isInteractiveSessionValid(interactiveSession) else {
                    finish(nil)
                    return
                }
                let img = await self.captureWithScreenCaptureKit(windowID: windowID, maxDimension: maxDimension)
                finish(self.isInteractiveSessionValid(interactiveSession) ? img : nil)
            }
            captureTaskBox.withLock { $0 = worker }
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
