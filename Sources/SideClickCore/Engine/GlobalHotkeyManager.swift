import Carbon.HIToolbox
import Foundation

/// Carbon `RegisterEventHotKey` API'si ile yalnızca tek bir global duraklatma kısayolu kaydeder.
/// Kalıcı klavye CGEventTap'i açmadığı için başka hiçbir tuş vuruşunu dinlemez (gizlilik & Secure Event Input uyumlu).
public final class GlobalHotkeyManager: @unchecked Sendable {
    private static let hotKeySignature: OSType = 0x5343_484B // "SCHK"
    private static let pauseHotKeyID: UInt32 = 1

    private var eventHandlerRef: EventHandlerRef?
    private var hotKeyRef: EventHotKeyRef?
    public private(set) var registeredCombo: KeyCombo?

    public var onTriggered: (@Sendable () -> Void)?

    public init() {}

    deinit {
        unregister()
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

    @discardableResult
    public func register(_ combo: KeyCombo?) -> Bool {
        unregister()

        guard let combo else {
            return true
        }
        guard Self.isValidGlobalHotkey(combo) else {
            return false
        }

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let userData = Unmanaged.passUnretained(self).toOpaque()
        var handlerRef: EventHandlerRef?
        let installStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            GlobalHotkeyManager.carbonHandler,
            1,
            &eventType,
            userData,
            &handlerRef
        )
        guard installStatus == noErr, let handlerRef else {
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
            RemoveEventHandler(handlerRef)
            return false
        }

        self.eventHandlerRef = handlerRef
        self.hotKeyRef = newHotKeyRef
        self.registeredCombo = combo
        return true
    }

    public func unregister() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }
        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
            self.eventHandlerRef = nil
        }
        self.registeredCombo = nil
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
              hotKeyID.signature == GlobalHotkeyManager.hotKeySignature,
              hotKeyID.id == GlobalHotkeyManager.pauseHotKeyID else {
            return OSStatus(eventNotHandledErr)
        }

        let manager = Unmanaged<GlobalHotkeyManager>.fromOpaque(userData).takeUnretainedValue()
        if let callback = manager.onTriggered {
            DispatchQueue.main.async {
                callback()
            }
        }
        return noErr
    }
}
