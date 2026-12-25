import Foundation
import SideClickCore
import Testing

@Suite("InstalledApplicationScanner & Studio v2.0 UX Polish")
struct InstalledApplicationScannerTests {
    private func makeMockApp(at url: URL, bundleId: String, displayName: String? = nil, name: String? = nil) throws {
        let contentsDir = url.appendingPathComponent("Contents", isDirectory: true)
        try FileManager.default.createDirectory(at: contentsDir, withIntermediateDirectories: true)
        var plist: [String: Any] = ["CFBundleIdentifier": bundleId]
        if let displayName { plist["CFBundleDisplayName"] = displayName }
        if let name { plist["CFBundleName"] = name }
        let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        try data.write(to: contentsDir.appendingPathComponent("Info.plist"))
    }

    @Test("Scans top-level and 1-level nested .app bundles, excludes self, and sorts alphabetically")
    func scansAndExcludesSelf() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("SideClickScannerTest-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let utilities = root.appendingPathComponent("Utilities", isDirectory: true)
        try FileManager.default.createDirectory(at: utilities, withIntermediateDirectories: true)

        try makeMockApp(at: root.appendingPathComponent("Zebra.app"), bundleId: "com.test.zebra", displayName: "Zebra App")
        try makeMockApp(at: root.appendingPathComponent("Alpha.app"), bundleId: "com.test.alpha", name: "Alpha Editor")
        try makeMockApp(at: root.appendingPathComponent("Fallback.app"), bundleId: "com.test.fallback")
        try makeMockApp(at: root.appendingPathComponent("SideClick.app"), bundleId: "com.sideclick.app", displayName: "SideClick")
        try makeMockApp(at: utilities.appendingPathComponent("ConsoleTool.app"), bundleId: "com.test.console", displayName: "Console Tool")

        // Depth > 2 must not be scanned
        let deep = utilities.appendingPathComponent("Deep", isDirectory: true)
        try FileManager.default.createDirectory(at: deep, withIntermediateDirectories: true)
        try makeMockApp(at: deep.appendingPathComponent("HiddenDeep.app"), bundleId: "com.test.deep", displayName: "Deep App")

        let scanned = InstalledApplicationScanner.scanInstalledApplications(
            in: [root],
            excludingBundleIdentifier: "com.sideclick.app"
        )

        #expect(scanned.map(\.bundleIdentifier) == [
            "com.test.alpha",
            "com.test.console",
            "com.test.fallback",
            "com.test.zebra"
        ])
        #expect(scanned.map(\.appName) == [
            "Alpha Editor",
            "Console Tool",
            "Fallback",
            "Zebra App"
        ])
    }

    @Test("Merges running and installed apps without duplicates and flags running status")
    func mergesRunningAndInstalled() {
        let installed = [
            FrontmostAppInfo(bundleIdentifier: "com.google.Chrome", appName: "Google Chrome", bundlePath: "/Applications/Google Chrome.app"),
            FrontmostAppInfo(bundleIdentifier: "com.figma.Desktop", appName: "Figma", bundlePath: "/Applications/Figma.app"),
            FrontmostAppInfo(bundleIdentifier: "com.sideclick.app", appName: "SideClick", bundlePath: "/Applications/SideClick.app")
        ]
        let running = [
            FrontmostAppInfo(bundleIdentifier: "COM.FIGMA.DESKTOP", appName: "Figma", bundlePath: nil),
            FrontmostAppInfo(bundleIdentifier: "com.apple.Finder", appName: "Finder", bundlePath: "/System/Library/CoreServices/Finder.app"),
            FrontmostAppInfo(bundleIdentifier: "com.sideclick.app", appName: "SideClick", bundlePath: "/Applications/SideClick.app")
        ]

        let merged = InstalledApplicationScanner.merge(
            running: running,
            installed: installed,
            excludingBundleIdentifier: "com.sideclick.app"
        )

        #expect(merged.count == 3)
        let byId = Dictionary(uniqueKeysWithValues: merged.map { ($0.bundleIdentifier, $0) })
        #expect(byId["com.google.Chrome"]?.isRunning == false)
        #expect(byId["com.figma.Desktop"]?.isRunning == true)
        #expect(byId["com.figma.Desktop"]?.bundlePath == "/Applications/Figma.app")
        #expect(byId["com.apple.Finder"]?.isRunning == true)
        #expect(byId["com.sideclick.app"] == nil)
    }

    @Test("New Studio v2.0 localization keys and count formatter exist across all 8 languages")
    func allLanguagesCovered() {
        let keys: [StudioV2StringKey] = [
            .runningAppsHeader,
            .installedAppsHeader,
            .appProfileAlreadyAdded,
            .scanningInstalledApps,
            .noAppsFoundTitle,
            .noAppsFoundHint,
            .clearSearch,
            .missingAppHint,
            .skipForNow
        ]
        for lang in AppLanguage.allCases {
            for key in keys {
                let value = StudioV2Strings.text(key, language: lang)
                #expect(!value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                #expect(!value.contains("Bundle"))
                #expect(!value.contains("TCC"))
            }
            #expect(!StudioV2Strings.selectedAppsCount(1, language: lang).isEmpty)
            #expect(!StudioV2Strings.selectedAppsCount(3, language: lang).isEmpty)
        }
    }
}
