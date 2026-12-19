import AppKit
import SideClickCore
import SwiftUI

/// Logitech marka rozeti: paket içindeki şeffaf `logitech-logo.png` görselini
/// Logitech'in ikonik camgöbeği (`#00EACF`) arka planlı zarif bir rozet içinde gösterir;
/// geliştirme/paket dışı çalıştırmada net tipografik yedek sunar.
struct LogitechBrandBadge: View {
    var compact: Bool = false

    private static let brandCyan = Color(red: 0.0, green: 234.0 / 255.0, blue: 207.0 / 255.0)
    private static let brandInk = Color(red: 24.0 / 255.0, green: 32.0 / 255.0, blue: 36.0 / 255.0)

    private static let cachedLogoImage: NSImage? = {
        if let url = Bundle.main.url(forResource: "logitech-logo", withExtension: "png"),
           let img = NSImage(contentsOf: url) {
            return img
        }
        // SwiftPM geliştirme çalıştırmasında kaynak klasörü yedeği
        let fallbackPaths = [
            "Resources/logitech-logo.png",
            "/Users/koray/.gemini/antigravity/scratch/SideClick/Resources/logitech-logo.png"
        ]
        for path in fallbackPaths {
            if FileManager.default.fileExists(atPath: path),
               let img = NSImage(contentsOfFile: path) {
                return img
            }
        }
        return nil
    }()

    var body: some View {
        Group {
            if let nsImage = Self.cachedLogoImage {
                Image(nsImage: nsImage)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .frame(height: compact ? 13 : 16)
            } else {
                Text("logitech")
                    .font(.system(size: compact ? 11 : 13, weight: .bold, design: .rounded))
                    .tracking(-0.3)
                    .foregroundStyle(Self.brandInk)
            }
        }
        .padding(.horizontal, compact ? 8 : 10)
        .padding(.vertical, compact ? 3 : 4)
        .background(
            Capsule(style: .continuous)
                .fill(Self.brandCyan)
        )
        .overlay {
            Capsule(style: .continuous)
                .stroke(Color.black.opacity(0.10), lineWidth: 0.8)
        }
        .accessibilityLabel(MouseHardwareUIStrings.text(.logitechDetectedAccessibilityLabel))
    }
}
