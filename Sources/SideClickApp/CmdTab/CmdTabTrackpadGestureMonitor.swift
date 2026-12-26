import AppKit
import Foundation
import SideClickCore

/// Opt-in 3- or 4-finger horizontal trackpad swipe monitor for summoning and cycling Cmd+Tab.
/// Installed ONLY when `cmdTab.isEnabled && !isPaused && cmdTab.trackpadGesture != .disabled`.
@MainActor
public final class CmdTabTrackpadGestureMonitor {
    nonisolated(unsafe) private var globalMonitor: Any?
    nonisolated(unsafe) private var localMonitor: Any?
    private var requiredFingerCount: Int = 0
    private var hapticsEnabled: Bool = true
    private var initialTouchX: [ObjectIdentifier: CGFloat] = [:]
    private var lastAnchorX: CGFloat?
    private var isSwipeActive: Bool = false

    public var onSwipeBegan: ((_ isReverse: Bool) -> Void)?
    public var onSwipeStep: ((_ delta: Int) -> Void)?
    public var onSwipeEnded: (() -> Void)?

    private let activationThreshold: CGFloat = 0.08
    private let stepThreshold: CGFloat = 0.11

    public init() {}

    deinit {
        if let globalMonitor {
            NSEvent.removeMonitor(globalMonitor)
        }
        if let localMonitor {
            NSEvent.removeMonitor(localMonitor)
        }
    }

    public func sync(gesture: CmdTabTrackpadGesture, hapticsEnabled: Bool, isActive: Bool) {
        self.hapticsEnabled = hapticsEnabled
        let targetFingers: Int
        switch (isActive, gesture) {
        case (true, .threeFingerHorizontal): targetFingers = 3
        case (true, .fourFingerHorizontal): targetFingers = 4
        default: targetFingers = 0
        }

        if targetFingers == requiredFingerCount && (targetFingers == 0 || globalMonitor != nil) {
            return
        }
        stop()
        requiredFingerCount = targetFingers
        guard targetFingers > 0 else { return }

        let mask: NSEvent.EventTypeMask = [.gesture]
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] event in
            Task { @MainActor [weak self] in
                self?.handleGestureEvent(event)
            }
        }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
            Task { @MainActor [weak self] in
                self?.handleGestureEvent(event)
            }
            return event
        }
    }

    public func stop() {
        stopSync()
    }

    private func stopSync() {
        if let globalMonitor {
            NSEvent.removeMonitor(globalMonitor)
            self.globalMonitor = nil
        }
        if let localMonitor {
            NSEvent.removeMonitor(localMonitor)
            self.localMonitor = nil
        }
        requiredFingerCount = 0
        resetTracking()
    }

    private func resetTracking() {
        initialTouchX.removeAll()
        lastAnchorX = nil
        isSwipeActive = false
    }

    private func handleGestureEvent(_ event: NSEvent) {
        guard requiredFingerCount > 0 else { return }
        let touches = event.touches(matching: [.touching], in: nil)

        if touches.count != requiredFingerCount {
            if isSwipeActive && touches.count < requiredFingerCount {
                isSwipeActive = false
                resetTracking()
                onSwipeEnded?()
            }
            return
        }

        let avgX = touches.reduce(CGFloat(0)) { $0 + $1.normalizedPosition.x } / CGFloat(touches.count)
        guard let anchor = lastAnchorX else {
            lastAnchorX = avgX
            return
        }

        let dx = avgX - anchor
        if !isSwipeActive {
            guard abs(dx) >= activationThreshold else { return }
            isSwipeActive = true
            lastAnchorX = avgX
            performHaptic()
            onSwipeBegan?(dx < 0)
        } else if abs(dx) >= stepThreshold {
            let step = dx > 0 ? 1 : -1
            lastAnchorX = avgX
            performHaptic()
            onSwipeStep?(step)
        }
    }

    private func performHaptic() {
        guard hapticsEnabled else { return }
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
    }
}
