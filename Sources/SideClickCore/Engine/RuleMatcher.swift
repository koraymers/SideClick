import Foundation

/// Gelen bir fare tıklamasını yapılandırılmış kurallarla deterministik olarak eşleştirir.
public enum RuleMatcher {
    /// Verilen fare butonu ve basılı modifier'lar için en uygun aktif kuralı bulur.
    ///
    /// Güvenlik ve Öncelik Kuralları:
    /// 1. Sistem duraklatılmışsa (`config.isPaused`) hiçbir kural eşleşmez.
    /// 2. Sol (0) ve sağ (1) tık güvenlik nedeniyle asla eşleşmez.
    /// 3. Sadece `isEnabled == true` olan kurallar değerlendirilir.
    /// 4. Tam modifier eşleşmesi önceliklidir; birden fazla aday varsa en yüksek
    ///    modifier özgüllüğüne sahip kural seçilir.
    public static func match(
        buttonNumber: Int,
        modifiers: ModifierFlags,
        in config: AppConfig
    ) -> ButtonMapping? {
        guard !config.isPaused else { return nil }
        guard MouseButtonLabel.isRemappable(buttonNumber) else { return nil }

        let relevantModifiers = modifiers.intersection(.allSupported)

        let exactMatches = config.mappings.filter { mapping in
            mapping.isEnabled
                && mapping.trigger.buttonNumber == buttonNumber
                && mapping.trigger.modifiers.intersection(.allSupported) == relevantModifiers
        }

        if let bestExact = exactMatches.max(by: { $0.trigger.modifiers.specificityCount < $1.trigger.modifiers.specificityCount }) {
            return bestExact
        }

        return nil
    }
}
