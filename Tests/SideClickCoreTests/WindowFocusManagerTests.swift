import CoreGraphics
import Foundation
import SideClickCore
import Testing

@Suite("WindowFocusManager")
struct WindowFocusManagerTests {
    @Test("AppKit and CoreGraphics point conversion round-trips cleanly")
    func coordinateRoundTrip() {
        let mainHeight: CGFloat = 900
        let appKitPt = CGPoint(x: 320, y: 740)
        let cgPt = WindowFocusManager.appKitToCoreGraphicsPoint(appKitPt, mainDisplayHeight: mainHeight)
        #expect(cgPt.x == 320)
        #expect(cgPt.y == 160)
        let back = WindowFocusManager.coreGraphicsToAppKitPoint(cgPt, mainDisplayHeight: mainHeight)
        #expect(back == appKitPt)
    }

    @Test("selectTargetWindow skips system windows and excluded bundle IDs")
    func skipsSystemAndExcludedWindows() {
        var cfg = AppConfig()
        cfg.hoverToFocus.enabled = true
        cfg.hoverToFocus.excludedBundleIds = ["com.excluded.app"]

        let dock = WindowCandidateInfo(
            windowID: 1,
            ownerPID: 10,
            ownerName: "Dock",
            bundleIdentifier: "com.apple.dock",
            bounds: CGRect(x: 0, y: 820, width: 1440, height: 80),
            layer: 20
        )
        let excluded = WindowCandidateInfo(
            windowID: 2,
            ownerPID: 20,
            ownerName: "Excluded",
            bundleIdentifier: "com.excluded.app",
            bounds: CGRect(x: 950, y: 100, width: 400, height: 400),
            layer: 0
        )
        let editor = WindowCandidateInfo(
            windowID: 3,
            ownerPID: 30,
            ownerName: "Editor",
            bundleIdentifier: "com.example.editor",
            bounds: CGRect(x: 100, y: 100, width: 800, height: 600),
            layer: 0
        )

        let picked = WindowFocusManager.selectTargetWindow(
            at: CGPoint(x: 300, y: 300),
            windowsFrontToBack: [dock, excluded, editor],
            frontmostPID: 99,
            frontmostTopWindowID: nil,
            screenBounds: [CGRect(x: 0, y: 0, width: 1440, height: 900)],
            config: cfg
        )
        #expect(picked?.windowID == 3)

        let overDock = WindowFocusManager.selectTargetWindow(
            at: CGPoint(x: 300, y: 860),
            windowsFrontToBack: [dock, excluded, editor],
            frontmostPID: 99,
            frontmostTopWindowID: nil,
            screenBounds: [CGRect(x: 0, y: 0, width: 1440, height: 900)],
            config: cfg
        )
        #expect(overDock == nil)

        let overExcluded = WindowFocusManager.selectTargetWindow(
            at: CGPoint(x: 1100, y: 250),
            windowsFrontToBack: [dock, excluded, editor],
            frontmostPID: 99,
            frontmostTopWindowID: nil,
            screenBounds: [CGRect(x: 0, y: 0, width: 1440, height: 900)],
            config: cfg
        )
        #expect(overExcluded == nil)

        let popup = WindowCandidateInfo(
            windowID: 4,
            ownerPID: 30,
            ownerName: "Editor",
            bundleIdentifier: "com.example.editor",
            bounds: CGRect(x: 150, y: 150, width: 180, height: 220),
            layer: 101
        )
        #expect(WindowFocusManager.hasVisiblePopupMenuWindow(in: [popup]) == true)
        #expect(WindowFocusManager.isFullscreenWindow(CGRect(x: 0, y: 0, width: 1440, height: 900), screenBounds: [CGRect(x: 0, y: 0, width: 1440, height: 900)]) == true)
        #expect(WindowFocusManager.shouldAllowAutoFocus(targetBundleID: "com.excluded.app", config: cfg) == false)
        #expect(WindowFocusManager.shouldAllowAutoFocus(targetBundleID: "com.example.editor", config: cfg) == true)
    }
}
