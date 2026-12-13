import AppKit
import Carbon.HIToolbox
import CoreGraphics
import Foundation

/// Kısayol kaydedici tarafından yakalanan normal klavye kısayolu veya donanım medya/ses/parlaklık tuşu.
public enum CapturedShortcut: Equatable, Sendable {
    case keyCombo(KeyCombo)
    case systemAction(SystemAction)
}

/// Yalnızca kullanıcı kısayol kaydederken (kısa süreliğine) çalışan geçici CGEventTap oturumu.
/// Klavyedeki tüm tuşları, F1–F20 fonksiyon tuşlarını ve Apple üst sıra özel/medya tuşlarını
/// (F1/F2 Parlaklık, F3 Mission Control, F4 Spotlight/Launchpad, F5/F6 Klavye Işığı, F7–F9 Medya, F10–F12 Ses)
/// macOS işlemeden yakalayıp doğrudan SideClick kısayol kaydedicisine aktarır.
public final class ShortcutCaptureSession: @unchecked Sendable {
    private static let nxSystemDefinedRawValue: UInt32 = 14
    public static let defaultTimeoutSeconds: TimeInterval = 30.0

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var resignActiveObserver: NSObjectProtocol?
    private var timeoutWorkItem: DispatchWorkItem?

    public var onCaptured: (@Sendable (CapturedShortcut) -> Void)?
    public var onCancelled: (@Sendable () -> Void)?

    /// Test edilebilir güvenlik kontrol kancaları (varsayılan: canlı NSApp.isActive ve macOS IsSecureEventInputEnabled()).
    public var isActiveAppCheck: (@Sendable () -> Bool)
    public var isSecureInputCheck: (@Sendable () -> Bool)
    public var timeoutSeconds: TimeInterval

    public init(
        timeoutSeconds: TimeInterval = ShortcutCaptureSession.defaultTimeoutSeconds,
        isActiveAppCheck: @escaping @Sendable () -> Bool = {
            guard Thread.isMainThread else { return false }
            return MainActor.assumeIsolated { NSApp?.isActive ?? true }
        },
        isSecureInputCheck: @escaping @Sendable () -> Bool = {
            IsSecureEventInputEnabled()
        }
    ) {
        self.timeoutSeconds = timeoutSeconds
        self.isActiveAppCheck = isActiveAppCheck
        self.isSecureInputCheck = isSecureInputCheck
    }

    deinit {
        stop()
    }

    /// Yalnızca SideClick aktif ön plan uygulamasıyken ve macOS Secure Event Input (parola alanı) kapalıyken yakalamaya izin verir.
    public static func shouldAcceptCapture(isAppActive: Bool, isSecureInputEnabled: Bool) -> Bool {
        isAppActive && !isSecureInputEnabled
    }

    /// NX_SYSDEFINED (subtype 8) data1 alanından F1/F2/F5/F6/F7-F12 donanım tuşlarını çözümler.
    public static func parseSystemDefinedKey(data1: Int) -> (action: SystemAction, isKeyDown: Bool)? {
        let bits = UInt32(bitPattern: Int32(truncatingIfNeeded: data1))
        let keyCode = Int32((bits & 0xFFFF_0000) >> 16)
        let keyFlags = bits & 0x0000_FFFF
        let keyState = (keyFlags & 0xFF00) >> 8

        let isKeyDown: Bool
        if keyState == 0x0A {
            isKeyDown = true
        } else if keyState == 0x0B {
            isKeyDown = false
        } else {
            return nil
        }

        let action: SystemAction?
        switch keyCode {
        case 0: action = .volumeUp                  // NX_KEYTYPE_SOUND_UP (F12)
        case 1: action = .volumeDown                // NX_KEYTYPE_SOUND_DOWN (F11)
        case 2: action = .brightnessUp              // NX_KEYTYPE_BRIGHTNESS_UP (F2)
        case 3: action = .brightnessDown            // NX_KEYTYPE_BRIGHTNESS_DOWN (F1)
        case 7: action = .volumeMute                // NX_KEYTYPE_MUTE (F10)
        case 16: action = .mediaPlayPause           // NX_KEYTYPE_PLAY (F8)
        case 17, 19: action = .mediaNext            // NX_KEYTYPE_NEXT / FAST (F9)
        case 18, 20: action = .mediaPrevious        // NX_KEYTYPE_PREVIOUS / REWIND (F7)
        case 21: action = .keyboardBrightnessUp     // NX_KEYTYPE_ILLUMINATION_UP (F6)
        case 22: action = .keyboardBrightnessDown   // NX_KEYTYPE_ILLUMINATION_DOWN (F5)
        default: action = nil
        }

        guard let action else { return nil }
        return (action, isKeyDown)
    }

    /// Apple Silicon üst sıra özel keyDown kodlarını (F1–F4 medya modu + harici ses tuşları) uygun SystemAction'a eşler.
    /// Modifier basılıysa veya normal tuşsa nil döndürerek standart KeyCombo olarak kaydedilmesini sağlar.
    public static func mapSpecialVirtualKey(keyCode: UInt16, modifiers: ModifierFlags) -> SystemAction? {
        guard modifiers.isEmpty else { return nil }

        switch Int(keyCode) {
        case 145: return .brightnessDown      // Apple F1 (Brightness Down)
        case 144: return .brightnessUp        // Apple F2 (Brightness Up)
        case 160: return .missionControl      // Apple F3 (Mission Control)
        case 131: return .launchpad           // Apple F4 (Launchpad)
        case 177: return .spotlight           // Apple F4 (Spotlight)
        case kVK_VolumeUp: return .volumeUp   // Harici klavye Ses Artır
        case kVK_VolumeDown: return .volumeDown // Harici klavye Ses Azalt
        case kVK_Mute: return .volumeMute     // Harici klavye Sessiz
        default: return nil
        }
    }

    @discardableResult
    public func start() -> Bool {
        if eventTap != nil {
            return true
        }

        // Güvenlik: SideClick aktif değilse veya parola alanı (Secure Event Input) açıksa global klavye tap'i açma.
        guard Self.shouldAcceptCapture(
            isAppActive: isActiveAppCheck(),
            isSecureInputEnabled: isSecureInputCheck()
        ) else {
            return false
        }

        let mask: CGEventMask =
            (1 << CGEventType.keyDown.rawValue) |
            (1 << Self.nxSystemDefinedRawValue)

        let userInfo = Unmanaged.passUnretained(self).toOpaque()

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: ShortcutCaptureSession.tapCallback,
            userInfo: userInfo
        ) else {
            return false
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        self.eventTap = tap
        self.runLoopSource = source

        // Uygulama odağını kaybederse tap'in arka planda kalmasını önlemek için anında iptal et.
        resignActiveObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.cancelCapture()
        }

        // Unutulan yakalama oturumunun süresiz açık kalmaması için güvenlik zaman aşımı.
        if timeoutSeconds > 0 {
            let workItem = DispatchWorkItem { [weak self] in
                self?.cancelCapture()
            }
            timeoutWorkItem = workItem
            DispatchQueue.main.asyncAfter(deadline: .now() + timeoutSeconds, execute: workItem)
        }

        return true
    }

    public func stop() {
        timeoutWorkItem?.cancel()
        timeoutWorkItem = nil

        if let observer = resignActiveObserver {
            NotificationCenter.default.removeObserver(observer)
            resignActiveObserver = nil
        }

        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
            eventTap = nil
        }
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
            runLoopSource = nil
        }
    }

    private func cancelCapture() {
        guard eventTap != nil else { return }
        let cancelCallback = onCancelled
        stop()
        if let cancelCallback {
            DispatchQueue.main.async {
                cancelCallback()
            }
        }
    }

    private static let tapCallback: CGEventTapCallBack = { _, type, event, userInfo in
        guard let userInfo else {
            return Unmanaged.passUnretained(event)
        }
        let session = Unmanaged<ShortcutCaptureSession>.fromOpaque(userInfo).takeUnretainedValue()
        return session.handleEvent(type: type, event: event)
    }

    private func handleEvent(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        // SideClick arka plana geçtiyse veya macOS Secure Event Input (parola girişi) aktifse tap'i kapat ve olayı yutma.
        guard Self.shouldAcceptCapture(
            isAppActive: isActiveAppCheck(),
            isSecureInputEnabled: isSecureInputCheck()
        ) else {
            cancelCapture()
            return Unmanaged.passUnretained(event)
        }

        if type == .tapDisabledByUserInput {
            cancelCapture()
            return Unmanaged.passUnretained(event)
        }

        if type == .tapDisabledByTimeout {
            if let tap = eventTap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            return Unmanaged.passUnretained(event)
        }

        if event.getIntegerValueField(.eventSourceUserData) == SideClickConstants.syntheticEventTag {
            return Unmanaged.passUnretained(event)
        }

        // 1. Donanım Medya / Ses / Parlaklık / Klavye Işığı Tuşları (NX_SYSDEFINED)
        if type.rawValue == Self.nxSystemDefinedRawValue {
            guard let nsEvent = NSEvent(cgEvent: event),
                  nsEvent.type == .systemDefined,
                  nsEvent.subtype.rawValue == 8,
                  let parsed = Self.parseSystemDefinedKey(data1: nsEvent.data1)
            else {
                return Unmanaged.passUnretained(event)
            }

            if parsed.isKeyDown {
                let action = parsed.action
                let callback = onCaptured
                stop()
                if let callback {
                    DispatchQueue.main.async {
                        callback(.systemAction(action))
                    }
                }
            }
            return nil
        }

        // 2. Klavyedeki tüm normal tuşlar, F1–F20 ve Apple üst sıra özel tuşları (keyDown)
        if type == .keyDown {
            let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
            let modifiers = ModifierFlags(cgEventFlags: event.flags)

            if Int(keyCode) == kVK_Escape && modifiers.isEmpty {
                let cancelCallback = onCancelled
                stop()
                if let cancelCallback {
                    DispatchQueue.main.async {
                        cancelCallback()
                    }
                }
                return nil
            }

            if KeyCodeLookup.isModifierKeyCode(keyCode) {
                return Unmanaged.passUnretained(event)
            }

            let captured: CapturedShortcut
            if let specialAction = Self.mapSpecialVirtualKey(keyCode: keyCode, modifiers: modifiers) {
                captured = .systemAction(specialAction)
            } else {
                captured = .keyCombo(KeyCombo(keyCode: keyCode, modifiers: modifiers))
            }

            let callback = onCaptured
            stop()
            if let callback {
                DispatchQueue.main.async {
                    callback(captured)
                }
            }
            return nil
        }

        return Unmanaged.passUnretained(event)
    }
}
