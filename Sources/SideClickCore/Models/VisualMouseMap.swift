import Foundation

/// İnteraktif Fare Şeması üzerindeki bir butonun çözümlenmiş özet bilgisi.
public struct MouseMapButtonState: Identifiable, Equatable, Sendable {
    public let buttonNumber: Int
    public let shortBadge: String
    public let primaryMapping: ButtonMapping?
    public let totalBindingsCount: Int
    public let activeBindingsCount: Int

    public var id: Int { buttonNumber }

    public var isAssigned: Bool {
        primaryMapping != nil
    }

    public var isActive: Bool {
        activeBindingsCount > 0
    }

    public var additionalVariantsCount: Int {
        max(0, totalBindingsCount - 1)
    }

    public init(
        buttonNumber: Int,
        shortBadge: String,
        primaryMapping: ButtonMapping?,
        totalBindingsCount: Int,
        activeBindingsCount: Int
    ) {
        self.buttonNumber = buttonNumber
        self.shortBadge = shortBadge
        self.primaryMapping = primaryMapping
        self.totalBindingsCount = totalBindingsCount
        self.activeBindingsCount = activeBindingsCount
    }
}

/// Fare şemasındaki standart tuşları (Orta/Tekerlek M3, Yan Geri M4, Yan İleri M5) ve ekstra fare tuşlarını (`5...31`),
/// bağlı fiziksel farenin IOKit HID donanım tuş kümesine göre dinamik olarak çözümler.
public struct VisualMouseMapModel: Equatable, Sendable {
    public let middleButton: MouseMapButtonState      // buttonNumber: 2 (M3)
    public let sideBackButton: MouseMapButtonState    // buttonNumber: 3 (M4)
    public let sideForwardButton: MouseMapButtonState // buttonNumber: 4 (M5)
    public let extraButtons: [MouseMapButtonState]    // buttonNumber: 5...31

    /// Bağlı farenin fiziksel tuş sayısına (veya mevcut atamaya) göre ilgili tuşun şemada gösterilip gösterilmeyeceği.
    public let showsMiddleButton: Bool
    public let showsSideBackButton: Bool
    public let showsSideForwardButton: Bool

    public var hasAnySideButton: Bool {
        showsSideBackButton || showsSideForwardButton
    }

    /// "+ Kısayol Ekle" tıklandığında bağlı farenin gerçekten sahip olduğu ilk uygun tuşu seçer.
    public var preferredDefaultButtonNumber: Int {
        let candidates: [MouseMapButtonState] = [
            showsSideBackButton ? sideBackButton : nil,
            showsSideForwardButton ? sideForwardButton : nil,
            showsMiddleButton ? middleButton : nil
        ].compactMap { $0 } + extraButtons

        if let firstUnassigned = candidates.first(where: { !$0.isAssigned }) {
            return firstUnassigned.buttonNumber
        }
        return candidates.first?.buttonNumber ?? 2
    }

    public init(
        middleButton: MouseMapButtonState,
        sideBackButton: MouseMapButtonState,
        sideForwardButton: MouseMapButtonState,
        extraButtons: [MouseMapButtonState],
        showsMiddleButton: Bool = true,
        showsSideBackButton: Bool = true,
        showsSideForwardButton: Bool = true
    ) {
        self.middleButton = middleButton
        self.sideBackButton = sideBackButton
        self.sideForwardButton = sideForwardButton
        self.extraButtons = extraButtons
        self.showsMiddleButton = showsMiddleButton
        self.showsSideBackButton = showsSideBackButton
        self.showsSideForwardButton = showsSideForwardButton
    }

    /// Mevcut eşlemeleri, algılanan donanım tuşlarını (`detectedHardwareButtons`) ve canlı basılan tuşları şema modeline dönüştürür.
    /// `detectedHardwareButtons == nil` ise şu an harici fare algılanmamıştır (varsayılan M3/M4/M5 görünümü korunur).
    public static func build(
        from mappings: [ButtonMapping],
        livePressedButtons: Set<Int> = [],
        detectedHardwareButtons: Set<Int>? = nil,
        discoveredButtons: Set<Int> = []
    ) -> VisualMouseMapModel {
        let grouped = Dictionary(grouping: mappings.filter { MouseButtonLabel.isRemappable($0.trigger.buttonNumber) }) {
            $0.trigger.buttonNumber
        }

        func makeState(for buttonNumber: Int) -> MouseMapButtonState {
            let entries = grouped[buttonNumber] ?? []
            let primary = entries.first(where: { $0.isEnabled && $0.trigger.modifiers.isEmpty })
                ?? entries.first(where: { $0.isEnabled })
                ?? entries.first
            return MouseMapButtonState(
                buttonNumber: buttonNumber,
                shortBadge: MouseButtonLabel.shortBadge(for: buttonNumber),
                primaryMapping: primary,
                totalBindingsCount: entries.count,
                activeBindingsCount: entries.filter(\.isEnabled).count
            )
        }

        let middle = makeState(for: 2)
        let sideBack = makeState(for: 3)
        let sideForward = makeState(for: 4)

        func shouldShowPrimarySlot(_ num: Int, state: MouseMapButtonState) -> Bool {
            if state.isAssigned || livePressedButtons.contains(num) || discoveredButtons.contains(num) {
                return true
            }
            guard let hw = detectedHardwareButtons else {
                return true
            }
            return hw.contains(num)
        }

        let hwExtras = (detectedHardwareButtons ?? []).filter { $0 >= 5 && MouseButtonLabel.isRemappable($0) }
        let discoveredExtras = discoveredButtons.filter { $0 >= 5 && MouseButtonLabel.isRemappable($0) }
        let liveExtras = livePressedButtons.filter { $0 >= 5 && MouseButtonLabel.isRemappable($0) }

        let extraNumbers = Set(grouped.keys.filter { $0 >= 5 })
            .union(hwExtras)
            .union(discoveredExtras)
            .union(liveExtras)
            .sorted()

        return VisualMouseMapModel(
            middleButton: middle,
            sideBackButton: sideBack,
            sideForwardButton: sideForward,
            extraButtons: extraNumbers.map { makeState(for: $0) },
            showsMiddleButton: shouldShowPrimarySlot(2, state: middle),
            showsSideBackButton: shouldShowPrimarySlot(3, state: sideBack),
            showsSideForwardButton: shouldShowPrimarySlot(4, state: sideForward)
        )
    }
}
