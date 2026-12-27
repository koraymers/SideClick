import AppKit
import Foundation

/// Smooth 60fps cubic ease-out window frame animator, automatically respecting Reduce Motion.
@MainActor
public final class WindowFrameAnimator {
    private var timer: Timer?
    private var generation: UInt64 = 0

    public init() {}

    deinit {
        MainActor.assumeIsolated {
            cancel()
        }
    }

    public func cancel() {
        generation &+= 1
        timer?.invalidate()
        timer = nil
    }

    public func animate(
        window: WMWindowRef,
        from start: CGRect,
        to target: CGRect,
        duration: TimeInterval = 0.16,
        enabled: Bool,
        completion: (@MainActor @Sendable (CGRect?, Bool) -> Void)? = nil
    ) {
        cancel()
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        guard enabled, !reduceMotion, duration > 0.02,
              hypot(target.minX - start.minX, target.minY - start.minY) > 2 ||
              hypot(target.width - start.width, target.height - start.height) > 2 else {
            let res = WindowAXBridge.setFrameAppKit(target, on: window)
            completion?(res.actual, res.hitMinimumSize)
            return
        }

        let currentGen = generation
        let startTime = CFAbsoluteTimeGetCurrent()
        let tick = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.generation == currentGen else {
                    return
                }
                let elapsed = CFAbsoluteTimeGetCurrent() - startTime
                let raw = min(1.0, max(0.0, elapsed / duration))
                // Cubic ease-out
                let p = 1.0 - pow(1.0 - raw, 3.0)
                let frame = CGRect(
                    x: start.minX + (target.minX - start.minX) * p,
                    y: start.minY + (target.minY - start.minY) * p,
                    width: start.width + (target.width - start.width) * p,
                    height: start.height + (target.height - start.height) * p
                )
                if raw >= 1.0 {
                    self.timer?.invalidate()
                    self.timer = nil
                    let res = WindowAXBridge.setFrameAppKit(target, on: window)
                    completion?(res.actual, res.hitMinimumSize)
                } else {
                    _ = WindowAXBridge.setFrameAppKit(frame, on: window)
                }
            }
        }
        timer = tick
        RunLoop.main.add(tick, forMode: .common)
    }
}
