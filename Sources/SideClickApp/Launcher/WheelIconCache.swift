import AppKit
import Foundation

/// Uygulama, klasör ve dosya ikonlarını 64×64 ön boyutlandırmayla bellekte önbellekleyen hafif yönetici.
/// Her SwiftUI çiziminde veya slider hareketinde IconServices/LaunchServices IPC çağrısını sıfıra indirir.
@MainActor
public final class WheelIconCache {
    public static let shared = WheelIconCache()

    private var cache: [String: NSImage] = [:]
    private let maxEntries = 96

    public private(set) lazy var finderIcon: NSImage = {
        icon(forPath: "/System/Library/CoreServices/Finder.app")
    }()

    private init() {}

    public func icon(forPath path: String) -> NSImage {
        if let cached = cache[path] {
            return cached
        }
        if cache.count >= maxEntries {
            cache.removeAll(keepingCapacity: true)
        }
        let raw = NSWorkspace.shared.icon(forFile: path)
        // 1024×1024 dev .icns bitmap yerine doğrudan 64×64 makul boyut kullan.
        let sized = (raw.copy() as? NSImage) ?? raw
        sized.size = NSSize(width: 64, height: 64)
        cache[path] = sized
        return sized
    }

    public func icon(for url: URL) -> NSImage {
        icon(forPath: url.path)
    }
}
