import AppKit
import Foundation

/// Smooth 60fps cubic ease-out window frame animator, automatically respecting Reduce Motion.
/// Ensures every request completes exactly once (including cancellation/retarget), reads the real
/// window frame on retarget, cancels if the window enters fullscreen, and stops after repeated AX failures.
@MainActor
public final class WindowFrameAnimator {
    public static let defaultDuration: TimeInterval = 0.16
    public static let frameStepInterval: TimeInterval = 1.0 / 60.0
    public static let minimumDeltaThreshold: CGFloat = 2.0
    public static let maxConsecutiveWriteFailures: Int = 3

    nonisolated(unsafe) private var timer: Timer?
    private var generation: UInt64 = 0
    nonisolated(unsafe) private var activeCompletion: (@MainActor @Sendable (CGRect?, Bool) -> Void)?
    private var isAnimating: Bool = false

    public init() {}

    deinit {
        timer?.invalidate()
        if let pending = activeCompletion {
            activeCompletion = nil
            Task { @MainActor in pending(nil, false) }
        }
    }

    public func cancel() {
        generation &+= 1
        timer?.invalidate()
        timer = nil
        isAnimating = false
        if let pending = activeCompletion {
            activeCompletion = nil
            pending(nil, false)
        }
    }

    public func animate(
        window: WMWindowRef,
        from start: CGRect,
        to target: CGRect,
        duration: TimeInterval = WindowFrameAnimator.defaultDuration,
        enabled: Bool,
        completion: (@MainActor @Sendable (CGRect?, Bool) -> Void)? = nil
    ) {
        let wasRetargeting = isAnimating
        cancel()

        // Cancel gracefully if the window entered fullscreen.
        if WindowAXBridge.isFullScreen(window.element) {
            completion?(WindowAXBridge.frameAppKit(of: window.element), false)
            return
        }

        // On retarget, read the actual current window frame once instead of assuming an estimated rect.
        let effectiveStart = wasRetargeting ? (WindowAXBridge.frameAppKit(of: window.element) ?? start) : start

        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        guard enabled, !reduceMotion, duration > 0.02,
              hypot(target.minX - effectiveStart.minX, target.minY - effectiveStart.minY) > Self.minimumDeltaThreshold ||
              hypot(target.width - effectiveStart.width, target.height - effectiveStart.height) > Self.minimumDeltaThreshold else {
            let res = WindowAXBridge.setFrameAppKit(target, on: window)
            completion?(res.actual, res.hitMinimumSize)
            return
        }

        let currentGen = generation
        let startTime = CFAbsoluteTimeGetCurrent()
        var consecutiveFailures = 0
        activeCompletion = completion
        isAnimating = true

        let tick = Timer(timeInterval: Self.frameStepInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.generation == currentGen else {
                    return
                }
                if WindowAXBridge.isFullScreen(window.element) {
                    self.cancel()
                    return
                }
                let elapsed = CFAbsoluteTimeGetCurrent() - startTime
                let raw = min(1.0, max(0.0, elapsed / duration))
                // Cubic ease-out
                let p = 1.0 - pow(1.0 - raw, 3.0)
                let frame = CGRect(
                    x: effectiveStart.minX + (target.minX - effectiveStart.minX) * p,
                    y: effectiveStart.minY + (target.minY - effectiveStart.minY) * p,
                    width: effectiveStart.width + (target.width - effectiveStart.width) * p,
                    height: effectiveStart.height + (target.height - effectiveStart.height) * p
                )
                if raw >= 1.0 {
                    self.timer?.invalidate()
                    self.timer = nil
                    self.isAnimating = false
                    let res = WindowAXBridge.setFrameAppKit(target, on: window)
                    let cb = self.activeCompletion
                    self.activeCompletion = nil
                    cb?(res.actual, res.hitMinimumSize)
                } else {
                    let res = WindowAXBridge.setFrameAppKit(frame, on: window)
                    if res.writeSucceeded {
                        consecutiveFailures = 0
                    } else {
                        consecutiveFailures += 1
                        if consecutiveFailures >= Self.maxConsecutiveWriteFailures {
                            self.cancel()
                        }
                    }
                }
            }
        }
        timer = tick
        RunLoop.main.add(tick, forMode: .common)
    }
}
