import AppKit
import Carbon.HIToolbox
import Foundation

/// Tekerlek üzerinde gösterilmek üzere canlı çalışma durumu çözümlenmiş öğe.
public struct RadialResolvedEntry: Identifiable, Equatable, Sendable {
    public var id: UUID { item.id }
    public let item: RadialWheelItem
    public let isRunning: Bool
    public let isHidden: Bool
    public let isFrontmost: Bool
    public let isInstalled: Bool
    public let resolvedURL: URL?
    public let clipboardEntry: ClipboardHistoryEntry?
    public let downloadEntry: RecentDownloadEntry?

    public init(
        item: RadialWheelItem,
        isRunning: Bool,
        isHidden: Bool,
        isFrontmost: Bool,
        isInstalled: Bool,
        resolvedURL: URL?,
        clipboardEntry: ClipboardHistoryEntry? = nil,
        downloadEntry: RecentDownloadEntry? = nil
    ) {
        self.item = item
        self.isRunning = isRunning
        self.isHidden = isHidden
        self.isFrontmost = isFrontmost
        self.isInstalled = isInstalled
        self.resolvedURL = resolvedURL
        self.clipboardEntry = clipboardEntry
        self.downloadEntry = downloadEntry
    }
}

/// Uygulama, klasör ve dosyaları güvenli şekilde çözümleyen ve açan servis.
/// Yalnızca native `NSWorkspace` ve `NSRunningApplication` API'lerini kullanır; hiçbir shell komutu çalıştırmaz.
public enum AppLauncherService {

    /// Bir `RadialWheelItem` için disk üzerindeki geçerli dosya/uygulama URL'sini güvenli biçimde çözer.
    public static func resolveURL(for item: RadialWheelItem) -> URL? {
        let fm = FileManager.default
        switch item.kind {
        case .application:
            if let bid = item.bundleIdentifier?.trimmingCharacters(in: .whitespacesAndNewlines),
               !bid.isEmpty,
               let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bid) {
                return url
            }
            if let path = item.path?.trimmingCharacters(in: .whitespacesAndNewlines),
               !path.isEmpty,
               path.lowercased().hasSuffix(".app"),
               fm.fileExists(atPath: path) {
                return URL(fileURLWithPath: path)
            }
            return nil

        case .folder:
            guard let path = item.path?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !path.isEmpty else {
                return nil
            }
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: path, isDirectory: &isDir), isDir.boolValue else {
                return nil
            }
            return URL(fileURLWithPath: path, isDirectory: true)

        case .file:
            guard let path = item.path?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !path.isEmpty,
                  fm.fileExists(atPath: path) else {
                return nil
            }
            return URL(fileURLWithPath: path)
        }
    }

    /// Kullanıcının seçtiği veya sürükleyip bıraktığı dosya/klasör/uygulama URL'sinden `RadialWheelItem` üretir.
    public static func makeItem(from url: URL) -> RadialWheelItem? {
        guard url.isFileURL else { return nil }
        let standardized = url.standardizedFileURL
        let path = standardized.path
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: path, isDirectory: &isDir) else {
            return nil
        }

        if standardized.pathExtension.lowercased() == "app" {
            let bundle = Bundle(url: standardized)
            let bundleID = bundle?.bundleIdentifier
            let displayName = (bundle?.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
                ?? (bundle?.object(forInfoDictionaryKey: "CFBundleName") as? String)
                ?? standardized.deletingPathExtension().lastPathComponent
            let cleanName = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
            return RadialWheelItem(
                kind: .application,
                displayName: cleanName.isEmpty ? standardized.deletingPathExtension().lastPathComponent : cleanName,
                bundleIdentifier: bundleID,
                path: path
            )
        }

        if isDir.boolValue {
            let name = standardized.lastPathComponent
            return RadialWheelItem(
                kind: .folder,
                displayName: name.isEmpty ? path : name,
                bundleIdentifier: nil,
                path: path
            )
        }

        let name = standardized.lastPathComponent
        return RadialWheelItem(
            kind: .file,
            displayName: name.isEmpty ? path : name,
            bundleIdentifier: nil,
            path: path
        )
    }

    /// Tekerleğin aktif kaynağına (`customItems`, `runningApps`, `clipboard`, `downloads`) göre çözümlenmiş öğe listesini üretir.
    public static func resolveEntries(
        for config: RadialLauncherConfig,
        sourceModeOverride: RadialWheelSourceMode? = nil,
        clipboardEntries: [ClipboardHistoryEntry] = [],
        downloadEntries: [RecentDownloadEntry] = [],
        excludingBundleID: String? = Bundle.main.bundleIdentifier
    ) -> [RadialResolvedEntry] {
        let runningApps = NSWorkspace.shared.runningApplications.filter { !$0.isTerminated }
        var runningByBundleID: [String: NSRunningApplication] = [:]
        var runningByURL: [URL: NSRunningApplication] = [:]
        for app in runningApps {
            if let bid = app.bundleIdentifier?.lowercased() {
                if runningByBundleID[bid] == nil || app.activationPolicy == .regular {
                    runningByBundleID[bid] = app
                }
            }
            if let url = app.bundleURL?.standardizedFileURL {
                if runningByURL[url] == nil || app.activationPolicy == .regular {
                    runningByURL[url] = app
                }
            }
        }

        let effectiveSource = sourceModeOverride ?? config.sourceMode
        switch effectiveSource {
        case .customItems:
            return config.items.prefix(RadialLauncherConfig.maxItemsCount).map { item in
                let matchedApp: NSRunningApplication?
                if item.kind == .application {
                    if let bid = item.bundleIdentifier?.lowercased(), let app = runningByBundleID[bid] {
                        matchedApp = app
                    } else if let url = resolveURL(for: item)?.standardizedFileURL, let app = runningByURL[url] {
                        matchedApp = app
                    } else {
                        matchedApp = nil
                    }
                } else {
                    matchedApp = nil
                }

                let resolvedURL = matchedApp?.bundleURL ?? resolveURL(for: item)
                return RadialResolvedEntry(
                    item: item,
                    isRunning: matchedApp != nil,
                    isHidden: matchedApp?.isHidden ?? false,
                    isFrontmost: matchedApp?.isActive ?? false,
                    isInstalled: resolvedURL != nil,
                    resolvedURL: resolvedURL
                )
            }

        case .runningApps:
            let excludedLower = excludingBundleID?.lowercased()
            let userExcludedBundleIDs = Set(
                config.items
                    .filter(\.excludeFromRunningApps)
                    .compactMap { $0.bundleIdentifier?.lowercased() }
            )
            let regularApps = runningApps.filter { app in
                guard app.activationPolicy == .regular else { return false }
                if let bid = app.bundleIdentifier?.lowercased() {
                    if let excludedLower, bid == excludedLower {
                        return false
                    }
                    if userExcludedBundleIDs.contains(bid) {
                        return false
                    }
                }
                return true
            }

            let sorted = regularApps.sorted { lhs, rhs in
                if lhs.isHidden != rhs.isHidden {
                    return !lhs.isHidden
                }
                let lhsName = lhs.localizedName ?? ""
                let rhsName = rhs.localizedName ?? ""
                return lhsName.localizedCaseInsensitiveCompare(rhsName) == .orderedAscending
            }

            return sorted.prefix(RadialLauncherConfig.maxItemsCount).map { app in
                let fallbackName = app.bundleURL?.deletingPathExtension().lastPathComponent ?? L10n.wheelItemKind(.application)
                let name = app.localizedName ?? fallbackName
                let item = RadialWheelItem(
                    kind: .application,
                    displayName: name,
                    bundleIdentifier: app.bundleIdentifier,
                    path: app.bundleURL?.path,
                    hideOthersOnLaunch: false,
                    toggleHideIfFrontmost: true,
                    activateAllWindows: true
                )
                return RadialResolvedEntry(
                    item: item,
                    isRunning: true,
                    isHidden: app.isHidden,
                    isFrontmost: app.isActive,
                    isInstalled: true,
                    resolvedURL: app.bundleURL
                )
            }

        case .clipboard:
            return clipboardEntries.prefix(RadialLauncherConfig.maxItemsCount).map { clip in
                let item = RadialWheelItem(
                    id: clip.id,
                    kind: .file,
                    displayName: clip.shortTitle,
                    bundleIdentifier: nil,
                    path: nil
                )
                return RadialResolvedEntry(
                    item: item,
                    isRunning: false,
                    isHidden: false,
                    isFrontmost: false,
                    isInstalled: true,
                    resolvedURL: nil,
                    clipboardEntry: clip
                )
            }

        case .downloads:
            return downloadEntries.prefix(RadialLauncherConfig.maxItemsCount).map { dl in
                let item = RadialWheelItem(
                    id: dl.id,
                    kind: dl.isDirectory ? .folder : .file,
                    displayName: dl.displayName,
                    bundleIdentifier: nil,
                    path: dl.url.path
                )
                return RadialResolvedEntry(
                    item: item,
                    isRunning: false,
                    isHidden: false,
                    isFrontmost: false,
                    isInstalled: FileManager.default.fileExists(atPath: dl.url.path),
                    resolvedURL: dl.url,
                    downloadEntry: dl
                )
            }
        }
    }

    /// Seçilen dosyayı veya klasörü Finder içinde seçili olarak gösterir (`⌥ + Tık`).
    @MainActor
    public static func revealInFinder(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    /// Aktif uygulamaya sentetik `⌘V` (Yapıştır) kısayolu gönderir.
    public static func postCommandVPaste() {
        let pasteCombo = KeyCombo(keyCode: UInt16(kVK_ANSI_V), modifiers: [.command])
        DispatchQueue.global(qos: .userInteractive).async {
            ActionDispatcher.dispatch(.keyCombo(pasteCombo)) { _ in }
        }
    }

    /// Seçilen uygulama, klasör veya dosyayı başlatır / öne getirir / davranış kurallarına göre gizler.
    @MainActor
    public static func activate(_ entry: RadialResolvedEntry, hideAllOtherApps: Bool = false) {
        let shouldHideOthers = hideAllOtherApps || entry.item.hideOthersOnLaunch
        switch entry.item.kind {
        case .folder, .file:
            guard let url = entry.resolvedURL else { return }
            NSWorkspace.shared.open(url)

        case .application:
            let runningApp = findRunningApplication(for: entry)
            if let runningApp {
                if entry.item.toggleHideIfFrontmost && runningApp.isActive && !runningApp.isHidden {
                    runningApp.hide()
                    return
                }

                if runningApp.isHidden {
                    runningApp.unhide()
                }

                if shouldHideOthers {
                    hideOtherApplications(exceptPID: runningApp.processIdentifier)
                }

                var options: NSApplication.ActivationOptions = [.activateIgnoringOtherApps]
                if entry.item.activateAllWindows {
                    options.insert(.activateAllWindows)
                }
                runningApp.activate(options: options)

                // Dock ikonuna tıklamak gibi küçültülmüş/kapalı pencereyi de geri açmak için bundle URL'yi reopened olarak aç.
                if let url = runningApp.bundleURL ?? entry.resolvedURL {
                    let openConfig = NSWorkspace.OpenConfiguration()
                    openConfig.activates = true
                    openConfig.hidesOthers = shouldHideOthers
                    NSWorkspace.shared.openApplication(at: url, configuration: openConfig) { _, _ in }
                }
                return
            }

            guard let url = entry.resolvedURL else { return }
            let openConfig = NSWorkspace.OpenConfiguration()
            openConfig.activates = true
            openConfig.hidesOthers = shouldHideOthers
            NSWorkspace.shared.openApplication(at: url, configuration: openConfig) { _, _ in }
        }
    }

    /// Tekerlek açıkken `H` tuşuyla seçili çalışan uygulamayı hızlıca gizler veya geri gösterir.
    @discardableResult
    @MainActor
    public static func toggleHide(for entry: RadialResolvedEntry) -> Bool {
        guard entry.item.kind == .application,
              let runningApp = findRunningApplication(for: entry) else {
            return false
        }
        if runningApp.isHidden {
            runningApp.unhide()
            runningApp.activate(options: [.activateIgnoringOtherApps])
            return false
        } else {
            runningApp.hide()
            return true
        }
    }

    private static func findRunningApplication(for entry: RadialResolvedEntry) -> NSRunningApplication? {
        let apps = NSWorkspace.shared.runningApplications.filter { !$0.isTerminated }
        if let bid = entry.item.bundleIdentifier?.lowercased() {
            if let match = apps.first(where: { $0.bundleIdentifier?.lowercased() == bid }) {
                return match
            }
        }
        if let url = entry.resolvedURL?.standardizedFileURL {
            return apps.first(where: { $0.bundleURL?.standardizedFileURL == url })
        }
        return nil
    }

    private static func hideOtherApplications(exceptPID pid: pid_t) {
        let selfPID = ProcessInfo.processInfo.processIdentifier
        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular {
            guard app.processIdentifier != pid && app.processIdentifier != selfPID && !app.isTerminated else {
                continue
            }
            app.hide()
        }
    }
}
