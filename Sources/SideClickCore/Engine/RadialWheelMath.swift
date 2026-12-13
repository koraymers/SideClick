import CoreGraphics
import Foundation

/// Radyal Uygulama Tekerleği (Donut) için saf, deterministik kutupsal geometri, dilim seçimi ve klavye gezinme matematiği.
public enum RadialWheelMath {
    /// Verilen dilim indeksinin merkez açısını radyan cinsinden döndürür (saat 12 = -π/2'den başlayıp saat yönünde ilerler).
    public static func sliceCenterAngle(index: Int, total: Int) -> Double {
        guard total > 0 else { return -.pi / 2.0 }
        let step = (2.0 * Double.pi) / Double(total)
        return (-.pi / 2.0) + (Double(index) * step)
    }

    /// Dilim merkezinin panelin merkezine göre (dx, dy) ofsetini döndürür (SwiftUI ekran koordinatları: +Y aşağı).
    public static func itemOffset(index: Int, total: Int, ringMidRadius: Double) -> CGPoint {
        let angle = sliceCenterAngle(index: index, total: total)
        let x = cos(angle) * ringMidRadius
        let y = sin(angle) * ringMidRadius
        return CGPoint(x: x, y: y)
    }

    /// Fare imlecinin tekerlek merkezine göre ofsetinden (dx, dy — +Y aşağı) seçili dilim indeksini hesaplar.
    /// İmleç merkez iptal deliğindeyse veya maksimum tolerans dışındaysa `nil` döner.
    public static func sliceIndex(
        dx: Double,
        dy: Double,
        itemCount: Int,
        innerDeadZoneRadius: Double,
        outerMaxRadius: Double? = nil
    ) -> Int? {
        guard itemCount > 0, dx.isFinite, dy.isFinite else { return nil }
        let distance = hypot(dx, dy)
        let safeDeadZone = max(0.0, innerDeadZoneRadius.isFinite ? innerDeadZoneRadius : 0.0)
        guard distance >= safeDeadZone else {
            return nil
        }
        if let maxR = outerMaxRadius, maxR.isFinite, distance > maxR {
            return nil
        }

        // Saat 12 yönünü (-π/2) 0 radyan yapıp saat yönünde [0, 2π) aralığına normalize et.
        let rawAngle = atan2(dy, dx)
        var clockwiseFromTop = rawAngle + (Double.pi / 2.0)
        while clockwiseFromTop < 0 {
            clockwiseFromTop += 2.0 * Double.pi
        }
        clockwiseFromTop = clockwiseFromTop.truncatingRemainder(dividingBy: 2.0 * Double.pi)

        let step = (2.0 * Double.pi) / Double(itemCount)
        // Her dilim kendi merkezinin ±step/2 aralığını kapsar.
        let shifted = (clockwiseFromTop + (step / 2.0)).truncatingRemainder(dividingBy: 2.0 * Double.pi)
        let index = Int(floor(shifted / step))
        return max(0, min(itemCount - 1, index))
    }

    /// Tekerlek panelinin imleç altında (veya ekran ortasında) açılırken ekran sınırlarından taşmamasını sağlar.
    /// AppKit koordinat sisteminde (`origin` sol-alt köşe) panelin sol-alt başlangıç noktasını döndürür.
    public static func clampedPanelOrigin(
        anchorCenter: CGPoint,
        panelSize: CGSize,
        visibleFrame: CGRect,
        margin: CGFloat = 12.0
    ) -> CGPoint {
        let desiredX = anchorCenter.x - (panelSize.width / 2.0)
        let desiredY = anchorCenter.y - (panelSize.height / 2.0)

        let minX = visibleFrame.minX + margin
        let maxX = max(minX, visibleFrame.maxX - panelSize.width - margin)
        let minY = visibleFrame.minY + margin
        let maxY = max(minY, visibleFrame.maxY - panelSize.height - margin)

        return CGPoint(
            x: min(max(desiredX, minX), maxX).rounded(),
            y: min(max(desiredY, minY), maxY).rounded()
        )
    }

    /// Ok tuşlarıyla dairesel sonraki/önceki indeks hesaplama.
    public static func steppedIndex(current: Int?, delta: Int, count: Int) -> Int? {
        guard count > 0 else { return nil }
        guard let current else {
            return delta >= 0 ? 0 : (count - 1)
        }
        let next = (current + delta) % count
        return next >= 0 ? next : (next + count)
    }

    /// A–Z baş harf araması: seçili öğeden sonraki eşleşen ilk öğeyi bulur (aynı harfle başlayan birden fazla uygulamada döner).
    public static func matchingIndex(
        forCharacter character: String,
        in names: [String],
        after currentIndex: Int? = nil
    ) -> Int? {
        let needle = character
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
        guard !needle.isEmpty, !names.isEmpty else { return nil }

        let start = ((currentIndex ?? -1) + 1) % names.count
        for offset in 0..<names.count {
            let idx = (start + offset) % names.count
            let folded = names[idx].folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            if folded.hasPrefix(needle) {
                return idx
            }
        }
        return nil
    }
}
