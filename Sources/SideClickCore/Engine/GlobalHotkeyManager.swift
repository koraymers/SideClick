import Carbon.HIToolbox
import Foundation

/// Carbon `RegisterEventHotKey` API'si ile SideClick'in global kısayollarını (Duraklatma ve App Wheel) yönetir.
/// Kalıcı klavye CGEventTap'i açmadığı için başka hiçbir tuş vuruşunu dinlemez (gizlilik & Secure Event Input uyumlu).
public final class GlobalHotkeyManager: @unchecked Sendable {
    private static let hotKeySignature: OSType = 0x5343_484B // "SCHK"
    private static let pauseHotKeyID: UInt32 = 1
    private static let appWheelHotKeyID: UInt32 = 2
    private static let textBarShowHotKeyID: UInt32 = 3
    private static let textBarSearchHotKeyID: UInt32 = 4
    private static let textBarReopenHotKeyID: UInt32 = 5
    private static let textBarActionBaseID: UInt32 = 100
    private static let cmdTabForwardBaseID: UInt32 = 500
    private static let cmdTabReverseBaseID: UInt32 = 600

    private var eventHandlerRef: EventHandlerRef?
    private var pauseHotKeyRef: EventHotKeyRef?
    private var appWheelHotKeyRef: EventHotKeyRef?
    private var textBarShowHotKeyRef: EventHotKeyRef?
    private var textBarSearchHotKeyRef: EventHotKeyRef?
    private var textBarReopenHotKeyRef: EventHotKeyRef?
    private var textBarActionHotKeys: [UInt32: (ref: EventHotKeyRef, actionID: String, combo: KeyCombo)] = [:]
    private var cmdTabHotKeys: [UInt32: (ref: EventHotKeyRef, slotID: UUID, isReverse: Bool, combo: KeyCombo)] = [:]
    private var requestedCmdTabSlots: [(id: UUID, combo: KeyCombo)] = []

    public private(set) var registeredCombo: KeyCombo?
    public private(set) var registeredAppWheelCombo: KeyCombo?
    public private(set) var registeredTextBarShowCombo: KeyCombo?
    public private(set) var registeredTextBarSearchCombo: KeyCombo?
    public private(set) var registeredTextBarReopenCombo: KeyCombo?
    public private(set) var registeredTextBarActionCombos: [String: KeyCombo] = [:]
    private var requestedTextBarActionCombos: [String: KeyCombo] = [:]

    /// Global duraklatma kısayolu basıldığında tetiklenir.
    public var onTriggered: (@Sendable () -> Void)?
    /// App Wheel özel klavye kısayolu basıldığında tetiklenir.
    public var onAppWheelPressed: (@Sendable () -> Void)?
    /// App Wheel özel klavye kısayolu bırakıldığında tetiklenir (Hold & Release modu için).
    public var onAppWheelReleased: (@Sendable () -> Void)?
    /// Text Bar gösterme kısayolu basıldığında tetiklenir.
    public var onTextBarShow: (@Sendable () -> Void)?
    /// Text Bar arama kısayolu (⌃⌥K) basıldığında tetiklenir.
    public var onTextBarSearch: (@Sendable () -> Void)?
    /// Text Bar son sonucu yeniden açma kısayolu basıldığında tetiklenir.
    public var onTextBarReopen: (@Sendable () -> Void)?
    /// Text Bar tekil aksiyon kısayolu basıldığında aksiyon ID'si ile tetiklenir.
    public var onTextBarIndividualAction: (@Sendable (String) -> Void)?
    /// Cmd+Tab kısayol slotu tetiklendiğinde `(slotID, isReverse)` ile çağrılır.
    public var onCmdTabSlotTriggered: (@Sendable (UUID, Bool) -> Void)?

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

    /// Text Bar kısayollarını (göster, ara, son sonucu aç ve tekil aksiyon kısayolları) günceller.
    public func registerTextBarHotkeys(
        show: KeyCombo?,
        search: KeyCombo?,
        reopen: KeyCombo?,
        individualActions: [String: KeyCombo]
    ) {
        let singlesChanged =
            (registeredTextBarShowCombo != show) ||
            (registeredTextBarSearchCombo != search) ||
            (registeredTextBarReopenCombo != reopen)
        let actionsChanged = (requestedTextBarActionCombos != individualActions)

        if singlesChanged || actionsChanged {
            // Unregister individual hotkeys first so newly assigned single hotkeys never collide with stale ones.
            unregisterTextBarActionHotkeysOnly()
        }

        registerSingleTextBarHotkey(
            combo: show,
            id: Self.textBarShowHotKeyID,
            currentCombo: &registeredTextBarShowCombo,
            currentRef: &textBarShowHotKeyRef
        )
        registerSingleTextBarHotkey(
            combo: search,
            id: Self.textBarSearchHotKeyID,
            currentCombo: &registeredTextBarSearchCombo,
            currentRef: &textBarSearchHotKeyRef
        )
        registerSingleTextBarHotkey(
            combo: reopen,
            id: Self.textBarReopenHotKeyID,
            currentCombo: &registeredTextBarReopenCombo,
            currentRef: &textBarReopenHotKeyRef
        )

        if !singlesChanged && !actionsChanged {
            return
        }
        requestedTextBarActionCombos = individualActions
        var nextID = Self.textBarActionBaseID
        var usedCombos = Set<KeyCombo>()
        if let registeredCombo { usedCombos.insert(registeredCombo) }
        if let registeredAppWheelCombo { usedCombos.insert(registeredAppWheelCombo) }
        if let registeredTextBarShowCombo { usedCombos.insert(registeredTextBarShowCombo) }
        if let registeredTextBarSearchCombo { usedCombos.insert(registeredTextBarSearchCombo) }
        if let registeredTextBarReopenCombo { usedCombos.insert(registeredTextBarReopenCombo) }

        for (actionID, combo) in individualActions.sorted(by: { $0.key < $1.key }) {
            guard Self.isValidGlobalHotkey(combo), !usedCombos.contains(combo) else { continue }
            guard ensureEventHandlerInstalled() else { break }
            let hotKeyID = EventHotKeyID(signature: Self.hotKeySignature, id: nextID)
            let carbonModifiers = Self.carbonModifierMask(from: combo.modifiers)
            var ref: EventHotKeyRef?
            let status = RegisterEventHotKey(
                UInt32(combo.keyCode),
                carbonModifiers,
                hotKeyID,
                GetApplicationEventTarget(),
                0,
                &ref
            )
            if status == noErr, let ref {
                textBarActionHotKeys[nextID] = (ref, actionID, combo)
                registeredTextBarActionCombos[actionID] = combo
                usedCombos.insert(combo)
                nextID += 1
            }
        }
        cleanupHandlerIfIdle()
    }

    private func registerSingleTextBarHotkey(
        combo: KeyCombo?,
        id: UInt32,
        currentCombo: inout KeyCombo?,
        currentRef: inout EventHotKeyRef?
    ) {
        if currentCombo == combo && (combo == nil || currentRef != nil) {
            return
        }
        if let existing = currentRef {
            UnregisterEventHotKey(existing)
            currentRef = nil
        }
        currentCombo = nil

        guard let combo else {
            cleanupHandlerIfIdle()
            return
        }
        guard Self.isValidGlobalHotkey(combo), ensureEventHandlerInstalled() else {
            cleanupHandlerIfIdle()
            return
        }
        let hotKeyID = EventHotKeyID(signature: Self.hotKeySignature, id: id)
        let carbonModifiers = Self.carbonModifierMask(from: combo.modifiers)
        var newRef: EventHotKeyRef?
        let status = RegisterEventHotKey(
            UInt32(combo.keyCode),
            carbonModifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &newRef
        )
        if status == noErr, let newRef {
            currentRef = newRef
            currentCombo = combo
        } else {
            cleanupHandlerIfIdle()
        }
    }

    /// Cmd+Tab slot kısayollarını (ileri ve Shift'li geri kombinasyonlarıyla) Carbon `RegisterEventHotKey` üzerinden kaydeder.
    public func registerCmdTabHotkeys(_ slots: [(id: UUID, combo: KeyCombo)]) {
        if requestedCmdTabSlots.count == slots.count &&
            zip(requestedCmdTabSlots, slots).allSatisfy({ $0.id == $1.id && $0.combo == $1.combo }) {
            return
        }
        unregisterCmdTabHotkeysOnly()
        requestedCmdTabSlots = slots

        guard !slots.isEmpty else {
            cleanupHandlerIfIdle()
            return
        }

        var usedCombos = Set<KeyCombo>()
        if let registeredCombo { usedCombos.insert(registeredCombo) }
        if let registeredAppWheelCombo { usedCombos.insert(registeredAppWheelCombo) }
        if let registeredTextBarShowCombo { usedCombos.insert(registeredTextBarShowCombo) }
        if let registeredTextBarSearchCombo { usedCombos.insert(registeredTextBarSearchCombo) }
        if let registeredTextBarReopenCombo { usedCombos.insert(registeredTextBarReopenCombo) }
        for (_, entry) in textBarActionHotKeys { usedCombos.insert(entry.combo) }

        var nextForwardID = Self.cmdTabForwardBaseID
        var nextReverseID = Self.cmdTabReverseBaseID

        for slot in slots.prefix(10) {
            guard Self.isValidGlobalHotkey(slot.combo), !usedCombos.contains(slot.combo) else { continue }
            guard ensureEventHandlerInstalled() else { break }

            let fwdID = EventHotKeyID(signature: Self.hotKeySignature, id: nextForwardID)
            let fwdMods = Self.carbonModifierMask(from: slot.combo.modifiers)
            var fwdRef: EventHotKeyRef?
            if RegisterEventHotKey(UInt32(slot.combo.keyCode), fwdMods, fwdID, GetApplicationEventTarget(), 0, &fwdRef) == noErr,
               let fwdRef {
                cmdTabHotKeys[nextForwardID] = (fwdRef, slot.id, false, slot.combo)
                usedCombos.insert(slot.combo)
                nextForwardID += 1
            }

            if !slot.combo.modifiers.contains(.shift) {
                var revModsSet = slot.combo.modifiers
                revModsSet.insert(.shift)
                let revCombo = KeyCombo(keyCode: slot.combo.keyCode, modifiers: revModsSet)
                if Self.isValidGlobalHotkey(revCombo), !usedCombos.contains(revCombo) {
                    let revID = EventHotKeyID(signature: Self.hotKeySignature, id: nextReverseID)
                    let revMods = Self.carbonModifierMask(from: revCombo.modifiers)
                    var revRef: EventHotKeyRef?
                    if RegisterEventHotKey(UInt32(revCombo.keyCode), revMods, revID, GetApplicationEventTarget(), 0, &revRef) == noErr,
                       let revRef {
                        cmdTabHotKeys[nextReverseID] = (revRef, slot.id, true, revCombo)
                        usedCombos.insert(revCombo)
                        nextReverseID += 1
                    }
                }
            }
        }
        cleanupHandlerIfIdle()
    }

    /// Kayıtlı tüm Carbon kısayollarını ve olay dinleyicisini temizler.
    public func unregisterAll() {
        unregisterPauseHotkeyOnly()
        unregisterAppWheelHotkeyOnly()
        unregisterTextBarHotkeysOnly()
        unregisterCmdTabHotkeysOnly()
        cleanupHandlerIfIdle()
    }

    private func unregisterCmdTabHotkeysOnly() {
        for (_, entry) in cmdTabHotKeys {
            UnregisterEventHotKey(entry.ref)
        }
        cmdTabHotKeys.removeAll()
        requestedCmdTabSlots.removeAll()
    }

    private func unregisterTextBarHotkeysOnly() {
        if let textBarShowHotKeyRef {
            UnregisterEventHotKey(textBarShowHotKeyRef)
            self.textBarShowHotKeyRef = nil
        }
        if let textBarSearchHotKeyRef {
            UnregisterEventHotKey(textBarSearchHotKeyRef)
            self.textBarSearchHotKeyRef = nil
        }
        if let textBarReopenHotKeyRef {
            UnregisterEventHotKey(textBarReopenHotKeyRef)
            self.textBarReopenHotKeyRef = nil
        }
        registeredTextBarShowCombo = nil
        registeredTextBarSearchCombo = nil
        registeredTextBarReopenCombo = nil
        unregisterTextBarActionHotkeysOnly()
    }

    private func unregisterTextBarActionHotkeysOnly() {
        for (_, entry) in textBarActionHotKeys {
            UnregisterEventHotKey(entry.ref)
        }
        textBarActionHotKeys.removeAll()
        registeredTextBarActionCombos.removeAll()
        requestedTextBarActionCombos.removeAll()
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
        guard pauseHotKeyRef == nil,
              appWheelHotKeyRef == nil,
              textBarShowHotKeyRef == nil,
              textBarSearchHotKeyRef == nil,
              textBarReopenHotKeyRef == nil,
              textBarActionHotKeys.isEmpty,
              cmdTabHotKeys.isEmpty else { return }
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

        case GlobalHotkeyManager.textBarShowHotKeyID:
            if eventKind == UInt32(kEventHotKeyPressed), let callback = manager.onTextBarShow {
                DispatchQueue.main.async {
                    callback()
                }
            }
            return noErr

        case GlobalHotkeyManager.textBarSearchHotKeyID:
            if eventKind == UInt32(kEventHotKeyPressed), let callback = manager.onTextBarSearch {
                DispatchQueue.main.async {
                    callback()
                }
            }
            return noErr

        case GlobalHotkeyManager.textBarReopenHotKeyID:
            if eventKind == UInt32(kEventHotKeyPressed), let callback = manager.onTextBarReopen {
                DispatchQueue.main.async {
                    callback()
                }
            }
            return noErr

        default:
            if eventKind == UInt32(kEventHotKeyPressed),
               let entry = manager.cmdTabHotKeys[hotKeyID.id],
               let callback = manager.onCmdTabSlotTriggered {
                let slotID = entry.slotID
                let isReverse = entry.isReverse
                DispatchQueue.main.async {
                    callback(slotID, isReverse)
                }
                return noErr
            }
            if eventKind == UInt32(kEventHotKeyPressed),
               let entry = manager.textBarActionHotKeys[hotKeyID.id],
               let callback = manager.onTextBarIndividualAction {
                let actionID = entry.actionID
                DispatchQueue.main.async {
                    callback(actionID)
                }
                return noErr
            }
            return OSStatus(eventNotHandledErr)
        }
    }
}
