import AppKit
import ApplicationServices
import Carbon.HIToolbox
import Foundation

/// Passive, non-consuming cursor text-selection detector.
/// Strictly NEVER registers `keyDown`/`keyUp` in `CGEventTap` or global `NSEvent` monitors (`AGENTS.md` #5).
/// Cancels the 75ms debounce on `leftMouseDown`, `rightMouseDown`, `scrollWheel`, or app switch.
@MainActor
public final class TextSelectionMonitor {
    public var onSelectionDetected: ((TextBarSelectionContext) -> Void)?
    public var onDismissRequested: (() -> Void)?

    private nonisolated(unsafe) var globalMouseMonitor: Any?
    private nonisolated(unsafe) var appSwitchObserver: NSObjectProtocol?
    private nonisolated(unsafe) var debounceTask: Task<Void, Never>?
    private var mouseDownPoint: CGPoint?
    private var isDragging = false
    private var lastClickCount = 0
    private var isEnabled = false
    private var excludedBundleIDs: Set<String> = []
    private var allowMouseAuto = true

    public init() {}

    deinit {
        if let monitor = globalMouseMonitor {
            NSEvent.removeMonitor(monitor)
        }
        if let obs = appSwitchObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(obs)
        }
        debounceTask?.cancel()
    }

    public func configure(enabled: Bool, mouseAuto: Bool, excludedBundleIDs: [String]) {
        self.allowMouseAuto = mouseAuto
        self.excludedBundleIDs = Set(excludedBundleIDs.map { $0.lowercased() })
        let shouldRun = enabled && mouseAuto
        if shouldRun == isEnabled { return }
        isEnabled = shouldRun
        if shouldRun {
            start()
        } else {
            stop()
        }
    }

    public func stop() {
        debounceTask?.cancel()
        debounceTask = nil
        if let monitor = globalMouseMonitor {
            NSEvent.removeMonitor(monitor)
            globalMouseMonitor = nil
        }
        if let obs = appSwitchObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(obs)
            appSwitchObserver = nil
        }
        isEnabled = false
    }

    /// Reads the currently selected text and selection bounding rect via Accessibility (`AXUIElement`).
    /// Honors `IsSecureEventInputEnabled()` and never reads password fields.
    public static func readCurrentSelectionContext() -> TextBarSelectionContext? {
        guard !IsSecureEventInputEnabled() else { return nil }
        guard AXIsProcessTrusted() else { return nil }

        let system = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(system, 0.15)
        var focusedRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(system, kAXFocusedUIElementAttribute as CFString, &focusedRef) == .success,
              let focusedElement = focusedRef,
              CFGetTypeID(focusedElement) == AXUIElementGetTypeID() else {
            return nil
        }
        let element = unsafeDowncast(focusedElement, to: AXUIElement.self)
        AXUIElementSetMessagingTimeout(element, 0.15)

        // Skip secure text fields explicitly
        var subroleRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(element, kAXSubroleAttribute as CFString, &subroleRef) == .success,
           let subrole = subroleRef as? String,
           subrole == kAXSecureTextFieldSubrole {
            return nil
        }

        var selectedRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXSelectedTextAttribute as CFString, &selectedRef) == .success,
              let selectedText = selectedRef as? String else {
            return nil
        }
        let trimmed = selectedText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        var bounds: CGRect?
        var rangeRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &rangeRef) == .success,
           let rangeVal = rangeRef {
            var rectRef: CFTypeRef?
            if AXUIElementCopyParameterizedAttributeValue(
                element,
                kAXBoundsForRangeParameterizedAttribute as CFString,
                rangeVal,
                &rectRef
            ) == .success,
               let rectAX = rectRef,
               CFGetTypeID(rectAX) == AXValueGetTypeID() {
                var rect = CGRect.zero
                if AXValueGetValue(unsafeDowncast(rectAX, to: AXValue.self), .cgRect, &rect), rect.width > 0 || rect.height > 0 {
                    // Convert AX top-left origin to AppKit bottom-left screen coordinates
                    if let primaryHeight = NSScreen.screens.first?.frame.height {
                        bounds = CGRect(
                            x: rect.origin.x,
                            y: primaryHeight - rect.origin.y - rect.height,
                            width: rect.width,
                            height: rect.height
                        )
                    } else {
                        bounds = rect
                    }
                }
            }
        }

        let frontApp = NSWorkspace.shared.frontmostApplication
        return TextBarSelectionContext(
            selectedText: selectedText,
            selectionRect: bounds,
            mouseLocation: NSEvent.mouseLocation,
            sourceAppName: frontApp?.localizedName,
            sourceBundleID: frontApp?.bundleIdentifier,
            sourcePID: frontApp?.processIdentifier,
            sourceWindowID: nil
        )
    }

    private func start() {
        let mask: NSEvent.EventTypeMask = [.leftMouseDown, .leftMouseDragged, .leftMouseUp, .rightMouseDown, .scrollWheel]
        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] event in
            Task { @MainActor [weak self] in
                self?.handleEvent(event)
            }
        }
        appSwitchObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.cancelDebounce()
                self?.onDismissRequested?()
            }
        }
    }

    private func handleEvent(_ event: NSEvent) {
        switch event.type {
        case .leftMouseDown:
            cancelDebounce()
            mouseDownPoint = NSEvent.mouseLocation
            isDragging = false
            lastClickCount = event.clickCount
        case .leftMouseDragged:
            if let start = mouseDownPoint {
                let now = NSEvent.mouseLocation
                let dx = now.x - start.x
                let dy = now.y - start.y
                if (dx * dx + dy * dy) > 25 {
                    isDragging = true
                }
            }
        case .leftMouseUp:
            let shouldCheck = isDragging || lastClickCount >= 2
            mouseDownPoint = nil
            isDragging = false
            lastClickCount = 0
            guard shouldCheck, allowMouseAuto else { return }
            scheduleSelectionCheck()
        case .rightMouseDown, .scrollWheel:
            cancelDebounce()
        default:
            break
        }
    }

    private func scheduleSelectionCheck() {
        cancelDebounce()
        debounceTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 75_000_000) // 75ms debounce
            guard !Task.isCancelled, let self else { return }
            if let frontBid = NSWorkspace.shared.frontmostApplication?.bundleIdentifier {
                if frontBid == Bundle.main.bundleIdentifier { return }
                if self.excludedBundleIDs.contains(frontBid.lowercased()) { return }
            }
            if let ctx = Self.readCurrentSelectionContext() {
                self.onSelectionDetected?(ctx)
            }
        }
    }

    private func cancelDebounce() {
        debounceTask?.cancel()
        debounceTask = nil
    }
}
