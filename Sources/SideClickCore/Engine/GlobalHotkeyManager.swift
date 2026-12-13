import Carbon.HIToolbox
import Foundation

/// Carbon `RegisterEventHotKey` API'si ile SideClick'in global kısayollarını (Duraklatma ve App Wheel) yönetir.
/// Kalıcı klavye CGEventTap'i açmadığı için başka hiçbir tuş vuruşunu dinlemez (gizlilik & Secure Event Input uyumlu).
public final class GlobalHotkeyManager: @unchecked Sendable {
    private static let hotKeySignature: OSType = 0x5343_484B // "SCHK"
    private static let pauseHotKeyID: UInt32 = 1
    private static let appWheelHotKeyID: UInt32 = 2

    private var eventHandlerRef: EventHandlerRef?
    private var pauseHotKeyRef: EventHotKeyRef?
    private var appWheelHotKeyRef: EventHotKeyRef?

    public private(set) var registeredCombo: KeyCombo?
    public private(set) var registeredAppWheelCombo: KeyCombo?

    /// Global duraklatma kısayolu basıldığında tetiklenir.
    public var onTriggered: (@Sendable () -> Void)?
    /// App Wheel özel klavye kısayolu basıldığında tetiklenir.
    public var onAppWheelPressed: (@Sendable () -> Void)?
    /// App Wheel özel klavye kısayolu bırakıldığında tetiklenir (Hold & Release modu için).
    public var onAppWheelReleased: (@Sendable () -> Void)?

    public init() {}

    deinit {
        unregisterAll()
    }

    /// Global kısayolun tek bir harfi/tuşu ele geçirmemesi için en az bir yardımcı tuş (⌘/⌥/⌃/⇧) ve normal tuş zorunludur.
    public static func isValidGlobalHotkey(_ combo: KeyCombo) -> Bool {
        let supportedModifiers = combo.modifiers.intersection(.allSupported)
        guard !supportedModifiers.isEmpty else { return false }
        guard !KeyCodeLookup.isModifierKeyCode(combo.keyCode) else { return false }
        return true
    }

    /// SideClick `ModifierFlags` değerini Carbon `RegisterEventHotKey` modifier maskesine dönüştürür.
    public static func carbonModifierMask(from modifiers: ModifierFlags) -> UInt32 {
        var mask: UInt32 = 0
        if modifiers.contains(.command) { mask |= UInt32(cmdKey) }
        if modifiers.contains(.shift) { mask |= UInt32(shiftKey) }
        if modifiers.contains(.option) { mask |= UInt32(optionKey) }
        if modifiers.contains(.control) { mask |= UInt32(controlKey) }
        return mask
    }

    /// Global duraklatma kısayolunu kaydeder veya temizler (`nil`). Değişmediyse gereksiz Carbon IPC yapmaz.
    @discardableResult
    public func register(_ combo: KeyCombo?) -> Bool {
        if registeredCombo == combo && (combo == nil || pauseHotKeyRef != nil) {
            return true
        }
        unregisterPauseHotkeyOnly()

        guard let combo else {
            cleanupHandlerIfIdle()
            return true
        }
        guard Self.isValidGlobalHotkey(combo) else {
            cleanupHandlerIfIdle()
            return false
        }
        guard ensureEventHandlerInstalled() else {
            return false
        }

        let hotKeyID = EventHotKeyID(signature: Self.hotKeySignature, id: Self.pauseHotKeyID)
        let carbonModifiers = Self.carbonModifierMask(from: combo.modifiers)
        var newHotKeyRef: EventHotKeyRef?
        let registerStatus = RegisterEventHotKey(
            UInt32(combo.keyCode),
            carbonModifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &newHotKeyRef
        )

        guard registerStatus == noErr, let newHotKeyRef else {
            cleanupHandlerIfIdle()
            return false
        }

        self.pauseHotKeyRef = newHotKeyRef
        self.registeredCombo = combo
        return true
    }

    /// App Wheel için özel klavye kısayolunu kaydeder veya temizler (`nil`). Değişmediyse gereksiz Carbon IPC yapmaz.
    @discardableResult
    public func registerAppWheelHotkey(_ combo: KeyCombo?) -> Bool {
        if registeredAppWheelCombo == combo && (combo == nil || appWheelHotKeyRef != nil) {
            return true
        }
        unregisterAppWheelHotkeyOnly()

        guard let combo else {
            cleanupHandlerIfIdle()
            return true
        }
        guard Self.isValidGlobalHotkey(combo) else {
            cleanupHandlerIfIdle()
            return false
        }
        guard ensureEventHandlerInstalled() else {
            return false
        }

        let hotKeyID = EventHotKeyID(signature: Self.hotKeySignature, id: Self.appWheelHotKeyID)
        let carbonModifiers = Self.carbonModifierMask(from: combo.modifiers)
        var newHotKeyRef: EventHotKeyRef?
        let registerStatus = RegisterEventHotKey(
            UInt32(combo.keyCode),
            carbonModifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &newHotKeyRef
        )

        guard registerStatus == noErr, let newHotKeyRef else {
            cleanupHandlerIfIdle()
            return false
        }

        self.appWheelHotKeyRef = newHotKeyRef
        self.registeredAppWheelCombo = combo
        return true
    }

    /// Global duraklatma kısayolunun kaydını kaldırır (geriye dönük API uyumluluğu).
    public func unregister() {
        unregisterPauseHotkeyOnly()
        cleanupHandlerIfIdle()
    }

    /// App Wheel özel kısayolunun kaydını kaldırır.
    public func unregisterAppWheelHotkey() {
        unregisterAppWheelHotkeyOnly()
        cleanupHandlerIfIdle()
    }

    /// Kayıtlı tüm Carbon kısayollarını ve olay dinleyicisini temizler.
    public func unregisterAll() {
        unregisterPauseHotkeyOnly()
        unregisterAppWheelHotkeyOnly()
        cleanupHandlerIfIdle()
    }

    private func unregisterPauseHotkeyOnly() {
        if let pauseHotKeyRef {
            UnregisterEventHotKey(pauseHotKeyRef)
            self.pauseHotKeyRef = nil
        }
        self.registeredCombo = nil
    }

    private func unregisterAppWheelHotkeyOnly() {
        if let appWheelHotKeyRef {
            UnregisterEventHotKey(appWheelHotKeyRef)
            self.appWheelHotKeyRef = nil
        }
        self.registeredAppWheelCombo = nil
    }

    private func ensureEventHandlerInstalled() -> Bool {
        if eventHandlerRef != nil {
            return true
        }

        var eventTypes = [
            EventTypeSpec(
                eventClass: OSType(kEventClassKeyboard),
                eventKind: UInt32(kEventHotKeyPressed)
            ),
            EventTypeSpec(
                eventClass: OSType(kEventClassKeyboard),
                eventKind: UInt32(kEventHotKeyReleased)
            )
        ]

        let userData = Unmanaged.passUnretained(self).toOpaque()
        var handlerRef: EventHandlerRef?
        let installStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            GlobalHotkeyManager.carbonHandler,
            eventTypes.count,
            &eventTypes,
            userData,
            &handlerRef
        )
        guard installStatus == noErr, let handlerRef else {
            return false
        }

        self.eventHandlerRef = handlerRef
        return true
    }

    private func cleanupHandlerIfIdle() {
        guard pauseHotKeyRef == nil && appWheelHotKeyRef == nil else { return }
        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
            self.eventHandlerRef = nil
        }
    }

    private static let carbonHandler: EventHandlerUPP = { _, event, userData in
        guard let event, let userData else {
            return OSStatus(eventNotHandledErr)
        }

        var hotKeyID = EventHotKeyID()
        let status = GetEventParameter(
            event,
            EventParamName(kEventParamDirectObject),
            EventParamType(typeEventHotKeyID),
            nil,
            MemoryLayout<EventHotKeyID>.size,
            nil,
            &hotKeyID
        )
        guard status == noErr,
              hotKeyID.signature == GlobalHotkeyManager.hotKeySignature else {
            return OSStatus(eventNotHandledErr)
        }

        let eventKind = GetEventKind(event)
        let manager = Unmanaged<GlobalHotkeyManager>.fromOpaque(userData).takeUnretainedValue()

        switch hotKeyID.id {
        case GlobalHotkeyManager.pauseHotKeyID:
            if eventKind == UInt32(kEventHotKeyPressed), let callback = manager.onTriggered {
                DispatchQueue.main.async {
                    callback()
                }
            }
            return noErr

        case GlobalHotkeyManager.appWheelHotKeyID:
            if eventKind == UInt32(kEventHotKeyPressed), let callback = manager.onAppWheelPressed {
                DispatchQueue.main.async {
                    callback()
                }
            } else if eventKind == UInt32(kEventHotKeyReleased), let callback = manager.onAppWheelReleased {
                DispatchQueue.main.async {
                    callback()
                }
            }
            return noErr

        default:
            return OSStatus(eventNotHandledErr)
        }
    }
}
