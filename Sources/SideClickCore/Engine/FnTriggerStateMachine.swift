import Foundation

/// Fn (Globe) tuşu basılı tutma / çift basılı tutma / bırakma ve çakışma iptali durum makinesi çıktısı.
public enum FnTriggerAction: Equatable, Sendable {
    case none
    case openWheel
    case commitAndCloseWheel
    case cancelWheel
    case toggleWheel
}

/// Fn (Globe) tuşunun `CGEventType.flagsChanged` olaylarını güvenli şekilde yorumlayan saf durum makinesi.
/// - Tek basış (varsayılan): Hold & Release modunda Fn basılınca açar, bırakınca seçimi onaylayıp kapatır; Tap to Toggle modunda temiz bırakışta aç/kapa yapar.
/// - Çift basış (`doublePressToTrigger == true`): İki hızlı Fn basışı (380ms içinde ikinci basışta basılı tutma) ile menüyü açar; yanlışlıkla tek Fn basışlarını yok sayar.
public struct FnTriggerStateMachine: Equatable, Sendable {
    public static let defaultDoublePressWindow: TimeInterval = 0.38

    public private(set) var isFnDown: Bool = false
    public private(set) var isWheelActiveFromFn: Bool = false
    public private(set) var wasCancelledByChord: Bool = false
    private var lastCleanFnReleaseTime: TimeInterval?
    private var isSecondTapActive: Bool = false

    public init() {}

    public mutating func reset() {
        isFnDown = false
        isWheelActiveFromFn = false
        wasCancelledByChord = false
        lastCleanFnReleaseTime = nil
        isSecondTapActive = false
    }

    /// Başka bir normal tuş veya fare kısayolu Fn basılıyken devreye girdiyse tetikleyiciyi iptal et.
    public mutating func cancelActiveChord() -> FnTriggerAction {
        guard isFnDown else { return .none }
        wasCancelledByChord = true
        lastCleanFnReleaseTime = nil
        isSecondTapActive = false
        if isWheelActiveFromFn {
            isWheelActiveFromFn = false
            return .cancelWheel
        }
        return .none
    }

    /// `flagsChanged` olayından gelen güncel `fnPressed` ve diğer yardımcı tuş durumlarını işler.
    public mutating func handleFlagsChanged(
        isFnPressed: Bool,
        hasOtherModifiers: Bool,
        mode: RadialActivationMode,
        isEnabled: Bool,
        doublePressToTrigger: Bool = false,
        timestamp: TimeInterval = 0,
        doublePressWindow: TimeInterval = FnTriggerStateMachine.defaultDoublePressWindow
    ) -> FnTriggerAction {
        guard isEnabled else {
            let shouldCancel = isWheelActiveFromFn
            reset()
            return shouldCancel ? .cancelWheel : .none
        }

        // 1. Fn yeni basıldı
        if isFnPressed && !isFnDown {
            isFnDown = true
            if hasOtherModifiers {
                wasCancelledByChord = true
                lastCleanFnReleaseTime = nil
                isSecondTapActive = false
                return .none
            }
            wasCancelledByChord = false

            if doublePressToTrigger {
                let withinWindow: Bool
                if let lastRelease = lastCleanFnReleaseTime {
                    let delta = timestamp - lastRelease
                    withinWindow = delta >= 0 && delta <= doublePressWindow
                } else {
                    withinWindow = false
                }

                if withinWindow {
                    lastCleanFnReleaseTime = nil
                    isSecondTapActive = true
                    switch mode {
                    case .holdAndRelease:
                        isWheelActiveFromFn = true
                        return .openWheel
                    case .tapToToggle:
                        return .none
                    }
                } else {
                    isSecondTapActive = false
                    return .none
                }
            }

            switch mode {
            case .holdAndRelease:
                isWheelActiveFromFn = true
                return .openWheel
            case .tapToToggle:
                return .none
            }
        }

        // 2. Fn basılı tutulurken başka bir modifier (⌘/⌥/⌃/⇧) eklendi -> sistem kombinasyonu, iptal et
        if isFnPressed && isFnDown && hasOtherModifiers {
            return cancelActiveChord()
        }

        // 3. Fn bırakıldı
        if !isFnPressed && isFnDown {
            isFnDown = false
            let cancelled = wasCancelledByChord
            let wasSecondTap = isSecondTapActive
            wasCancelledByChord = false
            isSecondTapActive = false

            if doublePressToTrigger {
                if cancelled {
                    lastCleanFnReleaseTime = nil
                    if isWheelActiveFromFn {
                        isWheelActiveFromFn = false
                        return .cancelWheel
                    }
                    return .none
                }

                if wasSecondTap {
                    switch mode {
                    case .holdAndRelease:
                        if isWheelActiveFromFn {
                            isWheelActiveFromFn = false
                            return .commitAndCloseWheel
                        }
                        return .none
                    case .tapToToggle:
                        return .toggleWheel
                    }
                } else {
                    // İlk temiz basış bitti; ikinci basış için zaman damgasını sakla.
                    lastCleanFnReleaseTime = timestamp
                    return .none
                }
            }

            switch mode {
            case .holdAndRelease:
                if isWheelActiveFromFn {
                    isWheelActiveFromFn = false
                    return cancelled ? .cancelWheel : .commitAndCloseWheel
                }
                return .none
            case .tapToToggle:
                return cancelled ? .none : .toggleWheel
            }
        }

        return .none
    }
}
