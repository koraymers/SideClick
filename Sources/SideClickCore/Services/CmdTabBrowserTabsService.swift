import AppKit
import CoreServices
import Foundation
import os

/// Opt-in, local-only background tab search service for Safari and Chromium-family browsers.
/// Never prompts macOS Automation dialogs while switching (`ask: false` during search).
public enum CmdTabBrowserTabsService: Sendable {
    public enum BrowserFamily: Sendable {
        case safari
        case chromium
    }

    public enum AutomationConsent: Equatable, Sendable {
        case allowed
        case denied
        case notAsked
    }

    public static let maxCustomBrowsers = 20

    public static let supportedBrowsers: [String: BrowserFamily] = [
        "com.apple.Safari": .safari,
        "com.apple.SafariTechnologyPreview": .safari,
        "com.google.Chrome": .chromium,
        "com.google.Chrome.beta": .chromium,
        "com.google.Chrome.canary": .chromium,
        "com.brave.Browser": .chromium,
        "com.microsoft.edgemac": .chromium,
        "com.vivaldi.Vivaldi": .chromium,
        "company.thebrowser.Browser": .chromium,
        "company.thebrowser.dia": .chromium,
        "net.imput.helium": .chromium,
        "com.operasoftware.Opera": .chromium
    ]

    /// Strict reverse-DNS allowlist (`^[A-Za-z0-9._-]{3,128}$`) preventing AppleScript injection.
    public static func isValidBundleIdentifier(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 3, trimmed.count <= 128 else { return false }
        guard trimmed.contains("."), !trimmed.hasPrefix("."), !trimmed.hasSuffix("."), !trimmed.contains("..") else {
            return false
        }
        return trimmed.unicodeScalars.allSatisfy { scalar in
            let v = scalar.value
            return (v >= 0x30 && v <= 0x39) // 0-9
                || (v >= 0x41 && v <= 0x5A) // A-Z
                || (v >= 0x61 && v <= 0x7A) // a-z
                || v == 0x2E || v == 0x5F || v == 0x2D // . _ -
        }
    }

    public static func sanitizeCustomBundleIDs(_ raw: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for entry in raw {
            let trimmed = entry.trimmingCharacters(in: .whitespacesAndNewlines)
            guard isValidBundleIdentifier(trimmed) else { continue }
            let key = trimmed.lowercased()
            if seen.insert(key).inserted {
                result.append(trimmed)
                if result.count >= maxCustomBrowsers { break }
            }
        }
        return result
    }

    public static func parseCustomBundleIDsCSV(_ input: String) -> [String] {
        let parts = input
            .components(separatedBy: CharacterSet(charactersIn: ",;\n\r"))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        return sanitizeCustomBundleIDs(parts)
    }

    public static func mergedSupportedBrowsers(customChromiumBundleIDs: [String]) -> [String: BrowserFamily] {
        var merged = supportedBrowsers
        for bundleID in sanitizeCustomBundleIDs(customChromiumBundleIDs) {
            if merged[bundleID] == nil {
                merged[bundleID] = .chromium
            }
        }
        return merged
    }

    private static let fieldSeparator = Character(UnicodeScalar(31))
    private static let rowSeparator = Character(UnicodeScalar(30))

    /// Parses tab listing output (`windowID<US>tabIndex<US>title<US>url<RS>`).
    public static func parseTabsOutput(
        _ output: String,
        pid: pid_t,
        bundleID: String,
        appName: String
    ) -> [CmdTabWindowItem] {
        guard !output.isEmpty else { return [] }
        var items: [CmdTabWindowItem] = []

        for rawRow in output.split(separator: rowSeparator) {
            let fields = rawRow.split(separator: fieldSeparator, maxSplits: 3, omittingEmptySubsequences: false)
            guard fields.count == 4 else { continue }
            guard let windowID = Int(fields[0].trimmingCharacters(in: .whitespacesAndNewlines)),
                  let tabIndex = Int(fields[1].trimmingCharacters(in: .whitespacesAndNewlines)),
                  windowID > 0, tabIndex > 0 else {
                continue
            }

            let rawTitle = fields[2].trimmingCharacters(in: .whitespacesAndNewlines)
            let rawURL = fields[3].trimmingCharacters(in: .whitespacesAndNewlines)
            guard !rawTitle.isEmpty || !rawURL.isEmpty else { continue }

            let host = URL(string: rawURL)?.host ?? rawURL
            let displayTitle = rawTitle.isEmpty ? rawURL : rawTitle
            let ref = CmdTabBrowserTabRef(
                pid: pid,
                bundleIdentifier: bundleID,
                windowID: windowID,
                tabIndex: tabIndex,
                url: rawURL,
                host: host
            )
            items.append(
                CmdTabWindowItem(
                    windowID: 0,
                    ownerPID: pid,
                    bundleIdentifier: bundleID,
                    appName: appName,
                    title: displayTitle,
                    bounds: .zero,
                    spaceNumber: nil,
                    spaceID: nil,
                    screenID: nil,
                    isMinimized: false,
                    isHidden: false,
                    isFullscreen: false,
                    isWindowlessApp: false,
                    lastFocusedRank: 900,
                    creationOrder: 20_000 + tabIndex,
                    browserTab: ref
                )
            )
        }

        return items
    }

    public static func fetchBackgroundTabs(customChromiumBundleIDs: [String] = []) async -> [CmdTabWindowItem] {
        let allowedBrowsers = mergedSupportedBrowsers(customChromiumBundleIDs: customChromiumBundleIDs)
        let running = runningSupportedBrowsers(allowedBrowsers: allowedBrowsers)
        guard !running.isEmpty else { return [] }

        return await withTaskGroup(of: [CmdTabWindowItem].self) { group in
            for browser in running {
                group.addTask {
                    guard automationConsent(bundleID: browser.bundleID, allowedBrowsers: allowedBrowsers, ask: false) == .allowed,
                          let script = listScript(bundleID: browser.bundleID, family: browser.family, allowedBrowsers: allowedBrowsers),
                          let output = runOSAScript(script, timeoutSeconds: 2.0) else {
                        return []
                    }
                    return parseTabsOutput(
                        output,
                        pid: browser.pid,
                        bundleID: browser.bundleID,
                        appName: browser.name
                    )
                }
            }
            var collected: [CmdTabWindowItem] = []
            for await batch in group {
                collected.append(contentsOf: batch)
            }
            return collected
        }
    }

    /// Prompts Automation access ONLY from Settings when the user enables browser tab search.
    /// Returns display names of browsers whose Automation permission is denied.
    public static func requestAutomationForRunningBrowsers(customChromiumBundleIDs: [String] = []) async -> [String] {
        let allowedBrowsers = mergedSupportedBrowsers(customChromiumBundleIDs: customChromiumBundleIDs)
        let running = runningSupportedBrowsers(allowedBrowsers: allowedBrowsers)
        guard !running.isEmpty else { return [] }

        return await Task.detached(priority: .userInitiated) {
            var deniedNames: [String] = []
            for browser in running {
                var status = automationConsent(bundleID: browser.bundleID, allowedBrowsers: allowedBrowsers, ask: false)
                if status == .notAsked {
                    status = automationConsent(bundleID: browser.bundleID, allowedBrowsers: allowedBrowsers, ask: true)
                }
                if status == .denied {
                    deniedNames.append(browser.name)
                }
            }
            return deniedNames
        }.value
    }

    public static func activateTab(_ ref: CmdTabBrowserTabRef, customChromiumBundleIDs: [String] = []) {
        let allowedBrowsers = mergedSupportedBrowsers(customChromiumBundleIDs: customChromiumBundleIDs)
        guard let family = allowedBrowsers[ref.bundleIdentifier],
              ref.windowID > 0,
              ref.tabIndex > 0,
              let script = selectScript(bundleID: ref.bundleIdentifier, family: family, windowID: ref.windowID, tabIndex: ref.tabIndex, allowedBrowsers: allowedBrowsers) else {
            return
        }
        Task.detached(priority: .userInitiated) {
            _ = runOSAScript(script, timeoutSeconds: 2.0)
        }
    }

    private static func runningSupportedBrowsers(allowedBrowsers: [String: BrowserFamily]) -> [(pid: pid_t, bundleID: String, name: String, family: BrowserFamily)] {
        NSWorkspace.shared.runningApplications.compactMap { app in
            guard !app.isTerminated,
                  let bundleID = app.bundleIdentifier,
                  let family = allowedBrowsers[bundleID] else {
                return nil
            }
            return (app.processIdentifier, bundleID, app.localizedName ?? bundleID, family)
        }
    }

    private static func automationConsent(bundleID: String, allowedBrowsers: [String: BrowserFamily], ask: Bool) -> AutomationConsent? {
        guard allowedBrowsers[bundleID] != nil, isValidBundleIdentifier(bundleID) else { return nil }
        let descriptor = NSAppleEventDescriptor(bundleIdentifier: bundleID)
        guard let aeDesc = descriptor.aeDesc else { return nil }
        switch AEDeterminePermissionToAutomateTarget(aeDesc, typeWildCard, typeWildCard, ask) {
        case noErr:
            return .allowed
        case OSStatus(errAEEventNotPermitted):
            return .denied
        case OSStatus(errAEEventWouldRequireUserConsent):
            return .notAsked
        default:
            return nil
        }
    }

    private static func listScript(bundleID: String, family: BrowserFamily, allowedBrowsers: [String: BrowserFamily]) -> String? {
        guard allowedBrowsers[bundleID] == family, isValidBundleIdentifier(bundleID) else { return nil }
        let currentExpr = (family == .safari) ? "index of current tab of w" : "active tab index of w"
        let titlesExpr = (family == .safari) ? "name of tabs of w" : "title of tabs of w"
        return """
        if application id "\(bundleID)" is running then
            tell application id "\(bundleID)"
                set out to ""
                set fs to character id 31
                set rs to character id 30
                repeat with w in windows
                    try
                        set wid to id of w
                        set shown to \(currentExpr)
                        set ts to \(titlesExpr)
                        set us to URL of tabs of w
                        repeat with i from 1 to count of ts
                            if i is not shown then
                                try
                                    set t to item i of ts
                                    set u to item i of us
                                    if t is missing value then set t to ""
                                    if u is missing value then set u to ""
                                    set out to out & wid & fs & i & fs & t & fs & u & rs
                                end try
                            end if
                        end repeat
                    end try
                end repeat
                return out
            end tell
        end if
        """
    }

    private static func selectScript(
        bundleID: String,
        family: BrowserFamily,
        windowID: Int,
        tabIndex: Int,
        allowedBrowsers: [String: BrowserFamily]
    ) -> String? {
        guard allowedBrowsers[bundleID] == family, isValidBundleIdentifier(bundleID), windowID > 0, tabIndex > 0 else { return nil }
        let idLiteral = (family == .safari) ? "\(windowID)" : "\"\(windowID)\""
        let winRef = "(first window whose id is \(idLiteral))"
        let activateLine = (family == .safari)
            ? "set current tab of \(winRef) to tab \(tabIndex) of \(winRef)"
            : "set active tab index of \(winRef) to \(tabIndex)"
        return """
        if application id "\(bundleID)" is running then
            tell application id "\(bundleID)"
                \(activateLine)
                set index of \(winRef) to 1
                activate
            end tell
        end if
        """
    }

    private static func runOSAScript(_ script: String, timeoutSeconds: TimeInterval) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", script]
        let outPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = FileHandle.nullDevice

        let finished = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in finished.signal() }

        do {
            try process.run()
        } catch {
            return nil
        }

        let outputBox = OSAllocatedUnfairLock<Data>(initialState: Data())
        let readDone = DispatchSemaphore(value: 0)
        DispatchQueue.global(qos: .userInitiated).async {
            let data = outPipe.fileHandleForReading.readDataToEndOfFile()
            outputBox.withLock { $0 = data }
            readDone.signal()
        }

        guard finished.wait(timeout: .now() + timeoutSeconds) == .success else {
            process.terminate()
            return nil
        }
        guard readDone.wait(timeout: .now() + 0.5) == .success,
              process.terminationStatus == 0 else {
            return nil
        }
        let outputData = outputBox.withLock { $0 }
        return String(data: outputData, encoding: .utf8)
    }
}
