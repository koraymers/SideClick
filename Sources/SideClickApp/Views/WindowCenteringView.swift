import AppKit
import SwiftUI

/// SwiftUI penceresi ilk açıldığında pencereyi ekranın tam ortasına konumlandırır,
/// öne getirir ve buzlu cam görünümü için şeffaf pencere arka planını yapılandırır.
struct WindowCenteringView: NSViewRepresentable {
    var usesFrostedGlass: Bool = true

    func makeNSView(context: Context) -> CenteringNSView {
        let view = CenteringNSView()
        view.usesFrostedGlass = usesFrostedGlass
        return view
    }

    func updateNSView(_ nsView: CenteringNSView, context: Context) {
        nsView.usesFrostedGlass = usesFrostedGlass
        nsView.applyWindowGlassStyle()
    }
}

final class CenteringNSView: NSView {
    private var hasCentered = false
    var usesFrostedGlass: Bool = true

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window != nil else { return }

        let shouldCenter = !hasCentered
        hasCentered = true

        Task { @MainActor [weak self] in
            guard let self, let window = self.window else { return }
            self.applyWindowGlassStyle()
            if shouldCenter {
                window.center()
                window.makeKeyAndOrderFront(nil)
                NSApp.activate(ignoringOtherApps: true)
            }
        }
    }

    @MainActor
    func applyWindowGlassStyle() {
        guard let window else { return }
        if usesFrostedGlass {
            window.isOpaque = false
            window.backgroundColor = .clear
            window.titlebarAppearsTransparent = true
        } else {
            window.isOpaque = true
            window.backgroundColor = .windowBackgroundColor
            window.titlebarAppearsTransparent = false
        }
    }
}
