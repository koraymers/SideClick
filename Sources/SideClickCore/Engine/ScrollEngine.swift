import CoreGraphics
import Foundation

/// Harici fare tekerleği kaydırma olayını işleme sonucu.
public enum ScrollInterceptResult: Sendable, Equatable {
    /// Olayı olduğu gibi sisteme geçir (örn. Trackpad veya politika kapalı).
    case passThrough
    /// Orijinal olayı tüket (ScrollEngine sentetik olay üretti veya yatay engellendi).
    case consume
}

/// Tek bir ham kaydırma tekerleği olayının test edilebilir girdi temsili.
public struct ScrollTickInput: Equatable, Sendable {
    public let rawLineY: Double
    public let rawLineX: Double
    public let isContinuous: Bool
    public let scrollPhase: Int64
    public let momentumPhase: Int64
    public let modifiers: ModifierFlags

    public init(
        rawLineY: Double,
        rawLineX: Double = 0,
        isContinuous: Bool = false,
        scrollPhase: Int64 = 0,
        momentumPhase: Int64 = 0,
        modifiers: ModifierFlags = []
    ) {
        self.rawLineY = rawLineY
        self.rawLineX = rawLineX
        self.isContinuous = isContinuous
        self.scrollPhase = scrollPhase
        self.momentumPhase = momentumPhase
        self.modifiers = modifiers
    }
}

/// Ham kaydırma girdisinin politika ve Mos kısayollarına göre dönüştürülmüş sonucu.
public enum ScrollTransformDecision: Equatable, Sendable {
    case passThrough
    case swallowSilently
    case emitDirectLine(deltaY: Int32, deltaX: Int32, isDashActive: Bool, isHorizontalToggled: Bool)
    case enqueueSmooth(deltaY: Double, deltaX: Double, dashFactor: Double, isDashActive: Bool, isHorizontalToggled: Bool)
}

/// Mos'tan ilham alan, Trackpad'e dokunmadan harici fare tekerleğine
/// ters kaydırma, yatay dönüşüm (Toggle), hızlı kaydırma (Dash) ve yumuşak eylemsizlik (Smooth Scroll) ekleyen motor.
public final class ScrollEngine: @unchecked Sendable {
    private let lock = NSLock()
    private let timerQueue = DispatchQueue(label: "com.sideclick.scrollengine", qos: .userInteractive)
    private var timer: DispatchSourceTimer?

    // Kalan hedef kaydırma mesafesi (piksel cinsinden)
    private var pendingDeltaY: Double = 0.0
    private var pendingDeltaX: Double = 0.0
    private var activeDuration: Double = 2.2
    private var lastTickTimestamp: TimeInterval = 0.0
    private var rapidScrollStreak: Double = 1.0
    private var lastDashActive: Bool = false
    private var lastHorizontalToggled: Bool = false

    // Monitör grafiği için geri çağırma
    public var onMonitorSample: (@Sendable (ScrollMonitorSample) -> Void)?

    public init() {}

    deinit {
        stop()
    }

    /// Tüm bekleyen kaydırma eylemsizliğini sıfırlar ve zamanlayıcıyı durdurur.
    public func stop() {
        lock.lock()
        pendingDeltaY = 0.0
        pendingDeltaX = 0.0
        let existingTimer = timer
        timer = nil
        lock.unlock()

        existingTimer?.cancel()
    }

    /// Saf ve deterministik kaydırma dönüşüm mantığı (Trackpad ayrımı, Reverse, Block, Toggle, Dash, Smooth kararları).
    public static func transformTick(
        _ input: ScrollTickInput,
        scrollConfig: ScrollConfig,
        policy: EffectiveAppPolicy
    ) -> ScrollTransformDecision {
        // Trackpad ve Magic Mouse sürekli (continuous) / momentum olayları üretir; onlara dokunma!
        if input.isContinuous || input.scrollPhase != 0 || input.momentumPhase != 0 {
            return .passThrough
        }

        // Aktif uygulamada hiçbir kaydırma özelliği açık değilse dokunma.
        let isHorizontalToggled = scrollConfig.horizontalToggleKey.isActive(in: input.modifiers)
        let isDashActive = scrollConfig.dashKey.isActive(in: input.modifiers)
        let isSmoothBlockedByKey = scrollConfig.blockSmoothKey.isActive(in: input.modifiers)

        let anyPolicyEnabled =
            policy.smoothScrollEnabled ||
            policy.reverseScrollEnabled ||
            policy.reverseHorizontalEnabled ||
            policy.blockHorizontalEnabled

        // Whitelist dışında veya duraklatılmışsa (tüm politika bayrakları kapalıysa) modifier tuşları da devreye girmez.
        guard anyPolicyEnabled else {
            return .passThrough
        }

        if input.rawLineY == 0 && input.rawLineX == 0 {
            return .passThrough
        }

        var deltaY = input.rawLineY
        var deltaX = input.rawLineX

        if isHorizontalToggled {
            // Dikey tekerlek hareketini yataya aktar.
            deltaX = deltaY
            deltaY = 0
        }

        if policy.reverseScrollEnabled {
            deltaY = -deltaY
        }

        if policy.reverseHorizontalEnabled {
            deltaX = -deltaX
        }

        if policy.blockHorizontalEnabled && !isHorizontalToggled {
            deltaX = 0
            if deltaY == 0 {
                return .swallowSilently
            }
        }

        let dashFactor = isDashActive
            ? Self.clampFinite(scrollConfig.dashMultiplier, to: 1.0...10.0, default: 1.0)
            : 1.0
        let useSmooth = policy.smoothScrollEnabled && !isSmoothBlockedByKey

        if !useSmooth {
            let finalY = Self.safeInt32(deltaY * dashFactor)
            let finalX = Self.safeInt32(deltaX * dashFactor)
            return .emitDirectLine(
                deltaY: finalY,
                deltaX: finalX,
                isDashActive: isDashActive,
                isHorizontalToggled: isHorizontalToggled
            )
        }

        return .enqueueSmooth(
            deltaY: deltaY,
            deltaX: deltaX,
            dashFactor: dashFactor,
            isDashActive: isDashActive,
            isHorizontalToggled: isHorizontalToggled
        )
    }

    public static func clampFinite(_ value: Double, to range: ClosedRange<Double>, default fallback: Double) -> Double {
        guard value.isFinite else { return fallback }
        return min(max(value, range.lowerBound), range.upperBound)
    }

    public static func safeInt32(_ value: Double, limit: Int32 = 10_000) -> Int32 {
        guard value.isFinite else { return 0 }
        let rounded = value.rounded()
        let bound = Double(abs(limit))
        let clamped = min(max(rounded, -bound), bound)
        return Int32(clamped)
    }

    /// 120 Hz üstel sönümleme adımını hesaplar (emit edilecek piksel ve yeni kalan mesafe).
    public static func computeSmoothingStep(
        remaining: Double,
        duration: Double
    ) -> (emit: Double, nextRemaining: Double) {
        guard remaining.isFinite else {
            return (0.0, 0.0)
        }
        if abs(remaining) < 0.35 {
            return (0.0, 0.0)
        }
        if abs(remaining) < 1.0 {
            return (remaining, 0.0)
        }
        let clampedDuration = Self.clampFinite(duration, to: 0.5...5.0, default: 2.2)
        let smoothingFactor = max(0.04, min(0.38, 0.24 / clampedDuration))
        let step = remaining * smoothingFactor
        return (step, remaining - step)
    }

    /// Yalnızca kesikli harici fare tekerleği olaylarını işler; Trackpad/Magic Mouse olaylarını pas geçer.
    public func handleScrollEvent(
        _ event: CGEvent,
        modifiers: ModifierFlags,
        scrollConfig: ScrollConfig,
        policy: EffectiveAppPolicy
    ) -> ScrollInterceptResult {
        let input = ScrollTickInput(
            rawLineY: Double(event.getIntegerValueField(.scrollWheelEventDeltaAxis1)),
            rawLineX: Double(event.getIntegerValueField(.scrollWheelEventDeltaAxis2)),
            isContinuous: event.getIntegerValueField(.scrollWheelEventIsContinuous) != 0,
            scrollPhase: event.getIntegerValueField(.scrollWheelEventScrollPhase),
            momentumPhase: event.getIntegerValueField(.scrollWheelEventMomentumPhase),
            modifiers: modifiers
        )

        let decision = ScrollEngine.transformTick(input, scrollConfig: scrollConfig, policy: policy)

        switch decision {
        case .passThrough:
            return .passThrough

        case .swallowSilently:
            return .consume

        case .emitDirectLine(let finalY, let finalX, let isDashActive, let isHorizontalToggled):
            postScrollEvent(deltaY: finalY, deltaX: finalX, units: .line)
            emitSample(
                rawY: input.rawLineY,
                rawX: input.rawLineX,
                smoothY: Double(finalY) * 12.0,
                smoothX: Double(finalX) * 12.0,
                isDash: isDashActive,
                isHorizontal: isHorizontalToggled
            )
            return .consume

        case .enqueueSmooth(let deltaY, let deltaX, let dashFactor, let isDashActive, let isHorizontalToggled):
            let now = CFAbsoluteTimeGetCurrent()
            lock.lock()
            let elapsed = now - lastTickTimestamp
            lastTickTimestamp = now

            let clampedSpeed = Self.clampFinite(policy.speed, to: 1.0...10.0, default: ScrollPreset.iphoneWeighted.speed)
            if elapsed > 0 && elapsed < 0.14 {
                rapidScrollStreak = min(clampedSpeed, rapidScrollStreak + (0.28 * clampedSpeed / 3.0))
            } else if elapsed > 0.25 {
                rapidScrollStreak = 1.0
            }

            // Yön değiştiyse ters yöndeki eski eylemsizliği anında sıfırla (keskin tepki).
            if deltaY != 0 && pendingDeltaY != 0 && (deltaY > 0) != (pendingDeltaY > 0) {
                pendingDeltaY = 0
            }
            if deltaX != 0 && pendingDeltaX != 0 && (deltaX > 0) != (pendingDeltaX > 0) {
                pendingDeltaX = 0
            }

            let clampedStep = Self.clampFinite(policy.step, to: 10.0...100.0, default: ScrollPreset.iphoneWeighted.step)
            let safeDash = Self.clampFinite(dashFactor, to: 1.0...10.0, default: 1.0)
            let pixelScale = clampedStep * rapidScrollStreak * safeDash
            pendingDeltaY = Self.clampFinite(pendingDeltaY + (deltaY * pixelScale), to: -50_000.0...50_000.0, default: 0.0)
            pendingDeltaX = Self.clampFinite(pendingDeltaX + (deltaX * pixelScale), to: -50_000.0...50_000.0, default: 0.0)
            activeDuration = Self.clampFinite(policy.duration, to: 0.5...5.0, default: ScrollPreset.iphoneWeighted.duration)
            lastDashActive = isDashActive
            lastHorizontalToggled = isHorizontalToggled

            let shouldStartTimer = (timer == nil)
            lock.unlock()

            emitSample(
                rawY: input.rawLineY * 14.0,
                rawX: input.rawLineX * 14.0,
                smoothY: 0,
                smoothX: 0,
                isDash: isDashActive,
                isHorizontal: isHorizontalToggled
            )

            if shouldStartTimer {
                startSmoothingTimer()
            }

            return .consume
        }
    }

    private func startSmoothingTimer() {
        lock.lock()
        guard timer == nil else {
            lock.unlock()
            return
        }

        let source = DispatchSource.makeTimerSource(flags: .strict, queue: timerQueue)
        // 120 Hz (~8.33ms) yüksek akıcılıklı interpolasyon döngüsü
        source.schedule(deadline: .now(), repeating: .microseconds(8333), leeway: .microseconds(500))
        source.setEventHandler { [weak self] in
            self?.stepSmoothingFrame()
        }
        timer = source
        lock.unlock()

        source.resume()
    }

    private func stepSmoothingFrame() {
        lock.lock()
        let remY = pendingDeltaY
        let remX = pendingDeltaX
        let duration = activeDuration
        let dash = lastDashActive
        let horiz = lastHorizontalToggled

        let nextY = ScrollEngine.computeSmoothingStep(remaining: remY, duration: duration)
        let nextX = ScrollEngine.computeSmoothingStep(remaining: remX, duration: duration)

        pendingDeltaY = nextY.nextRemaining
        pendingDeltaX = nextX.nextRemaining

        if nextY.emit == 0 && nextX.emit == 0 {
            let finishedTimer = timer
            timer = nil
            lock.unlock()
            finishedTimer?.cancel()
            return
        }
        lock.unlock()

        let intY = Self.safeInt32(nextY.emit)
        let intX = Self.safeInt32(nextX.emit)

        if intY != 0 || intX != 0 {
            postScrollEvent(deltaY: intY, deltaX: intX, units: .pixel)
            emitSample(
                rawY: 0,
                rawX: 0,
                smoothY: Double(intY),
                smoothX: Double(intX),
                isDash: dash,
                isHorizontal: horiz
            )
        }
    }

    private func postScrollEvent(deltaY: Int32, deltaX: Int32, units: CGScrollEventUnit) {
        guard let source = CGEventSource(stateID: .hidSystemState) else { return }
        guard let scrollEvent = CGEvent(
            scrollWheelEvent2Source: source,
            units: units,
            wheelCount: 2,
            wheel1: deltaY,
            wheel2: deltaX,
            wheel3: 0
        ) else {
            return
        }

        scrollEvent.setIntegerValueField(.eventSourceUserData, value: SideClickConstants.syntheticEventTag)
        scrollEvent.post(tap: .cghidEventTap)
    }

    private func emitSample(
        rawY: Double,
        rawX: Double,
        smoothY: Double,
        smoothX: Double,
        isDash: Bool,
        isHorizontal: Bool
    ) {
        guard let callback = onMonitorSample else { return }
        let sample = ScrollMonitorSample(
            rawDeltaY: rawY,
            rawDeltaX: rawX,
            smoothDeltaY: smoothY,
            smoothDeltaX: smoothX,
            isDashActive: isDash,
            isHorizontalToggled: isHorizontal
        )
        DispatchQueue.main.async {
            callback(sample)
        }
    }
}
