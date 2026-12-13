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

/// Fare şemasındaki standart 3 ana özelleştirilebilir tuşu (Orta/Tekerlek, Yan İleri, Yan Geri)
/// ve varsa ekstra fare tuşlarını (5...31) saf veri modeli olarak çözümler.
public struct VisualMouseMapModel: Equatable, Sendable {
    public let middleButton: MouseMapButtonState      // buttonNumber: 2 (M3)
    public let sideBackButton: MouseMapButtonState    // buttonNumber: 3 (M4)
    public let sideForwardButton: MouseMapButtonState // buttonNumber: 4 (M5)
    public let extraButtons: [MouseMapButtonState]    // buttonNumber: 5...31 (atanmış veya canlı basılan)

    public init(
        middleButton: MouseMapButtonState,
        sideBackButton: MouseMapButtonState,
        sideForwardButton: MouseMapButtonState,
        extraButtons: [MouseMapButtonState]
    ) {
        self.middleButton = middleButton
        self.sideBackButton = sideBackButton
        self.sideForwardButton = sideForwardButton
        self.extraButtons = extraButtons
    }

    /// Mevcut eşlemeleri ve (varsa) canlı basılan ekstra buton numaralarını şema modeline dönüştürür.
    public static func build(
        from mappings: [ButtonMapping],
        livePressedButtons: Set<Int> = []
    ) -> VisualMouseMapModel {
        let grouped = Dictionary(grouping: mappings.filter { MouseButtonLabel.isRemappable($0.trigger.buttonNumber) }) {
            $0.trigger.buttonNumber
        }

        func makeState(for buttonNumber: Int) -> MouseMapButtonState {
            let entries = grouped[buttonNumber] ?? []
            // Öncelik sırası: etkin + modifiersız kural > etkin herhangi kural > ilk kural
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

        let extraNumbers = Set(grouped.keys.filter { $0 >= 5 })
            .union(livePressedButtons.filter { $0 >= 5 && MouseButtonLabel.isRemappable($0) })
            .sorted()

        return VisualMouseMapModel(
            middleButton: makeState(for: 2),
            sideBackButton: makeState(for: 3),
            sideForwardButton: makeState(for: 4),
            extraButtons: extraNumbers.map { makeState(for: $0) }
        )
    }
}
