import Foundation

/// Merged user-facing application metadata combining running apps and installed macOS bundles.
public struct DiscoveredAppInfo: Equatable, Hashable, Identifiable, Sendable {
    public let bundleIdentifier: String
    public let appName: String
    public let bundlePath: String?
    public let isRunning: Bool

    public var id: String { bundleIdentifier }

    public init(
        bundleIdentifier: String,
        appName: String,
        bundlePath: String? = nil,
        isRunning: Bool = false
    ) {
        self.bundleIdentifier = bundleIdentifier
        self.appName = appName
        self.bundlePath = bundlePath
        self.isRunning = isRunning
    }
}

/// Permission-free scanner that discovers installed `.app` bundles from standard macOS application
/// folders and merges them with currently running user applications.
public enum InstalledApplicationScanner: Sendable {
    public static func defaultSearchDirectories(
        homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> [URL] {
        [
            URL(fileURLWithPath: "/Applications", isDirectory: true),
            URL(fileURLWithPath: "/System/Applications", isDirectory: true),
            URL(fileURLWithPath: "/System/Applications/Utilities", isDirectory: true),
            homeDirectory.appendingPathComponent("Applications", isDirectory: true)
        ]
    }

    /// Scans direct children and one nested subfolder level (e.g. `/Applications/Utilities`,
    /// `/Applications/Setapp`) without recursing inside `.app` packages or following symlinks
    /// outside the search root.
    public static func scanInstalledApplications(
        in directories: [URL] = defaultSearchDirectories(),
        excludingBundleIdentifier: String? = Bundle.main.bundleIdentifier ?? "com.sideclick.app"
    ) -> [FrontmostAppInfo] {
        let fm = FileManager.default
        let resourceKeys: Set<URLResourceKey> = [.isDirectoryKey, .isPackageKey, .isSymbolicLinkKey]
        let excludedLower = normalizedBundleIdentifier(excludingBundleIdentifier)?.lowercased()
        var seen: [String: FrontmostAppInfo] = [:]

        for directory in directories {
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: directory.path, isDirectory: &isDir), isDir.boolValue else {
                continue
            }
            let canonicalRoot = directory.resolvingSymlinksInPath().standardizedFileURL.path
            scanDirectory(
                directory,
                canonicalRootPath: canonicalRoot,
                depthRemaining: 1,
                fileManager: fm,
                resourceKeys: resourceKeys,
                excludedBundleIdentifierLower: excludedLower,
                results: &seen
            )
        }

        return seen.values.sorted {
            $0.appName.localizedCaseInsensitiveCompare($1.appName) == .orderedAscending
        }
    }

    /// Merges currently running regular apps with installed bundles, deduplicating by
    /// case-insensitive `bundleIdentifier` and marking running apps with `isRunning == true`.
    public static func merge(
        running: [FrontmostAppInfo],
        installed: [FrontmostAppInfo],
        excludingBundleIdentifier: String? = Bundle.main.bundleIdentifier ?? "com.sideclick.app"
    ) -> [DiscoveredAppInfo] {
        let excludedLower = normalizedBundleIdentifier(excludingBundleIdentifier)?.lowercased()
        var merged: [String: DiscoveredAppInfo] = [:]

        for app in installed {
            guard let bid = normalizedBundleIdentifier(app.bundleIdentifier),
                  bid.lowercased() != excludedLower else {
                continue
            }
            let key = bid.lowercased()
            merged[key] = DiscoveredAppInfo(
                bundleIdentifier: bid,
                appName: normalizedDisplayName(app.appName, fallback: bid),
                bundlePath: app.bundlePath,
                isRunning: false
            )
        }

        for app in running {
            guard let bid = normalizedBundleIdentifier(app.bundleIdentifier),
                  bid.lowercased() != excludedLower else {
                continue
            }
            let key = bid.lowercased()
            let existing = merged[key]
            let resolvedName = normalizedDisplayName(app.appName, fallback: existing?.appName ?? bid)
            let resolvedPath = app.bundlePath ?? existing?.bundlePath
            merged[key] = DiscoveredAppInfo(
                bundleIdentifier: existing?.bundleIdentifier ?? bid,
                appName: resolvedName,
                bundlePath: resolvedPath,
                isRunning: true
            )
        }

        return merged.values.sorted {
            $0.appName.localizedCaseInsensitiveCompare($1.appName) == .orderedAscending
        }
    }

    private static func scanDirectory(
        _ directory: URL,
        canonicalRootPath: String,
        depthRemaining: Int,
        fileManager: FileManager,
        resourceKeys: Set<URLResourceKey>,
        excludedBundleIdentifierLower: String?,
        results: inout [String: FrontmostAppInfo]
    ) {
        guard let children = try? fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: Array(resourceKeys),
            options: [.skipsHiddenFiles]
        ) else {
            return
        }

        for child in children {
            let values = try? child.resourceValues(forKeys: resourceKeys)
            let isDirectory = values?.isDirectory ?? false
            let isPackage = values?.isPackage ?? false
            let isSymlink = values?.isSymbolicLink ?? false

            if child.pathExtension.lowercased() == "app" {
                let targetURL = isSymlink ? child.resolvingSymlinksInPath() : child
                guard let info = appInfo(from: targetURL, excludedBundleIdentifierLower: excludedBundleIdentifierLower),
                      let bid = info.bundleIdentifier else {
                    continue
                }
                let key = bid.lowercased()
                if results[key] == nil {
                    results[key] = info
                }
                continue
            }

            // Never recurse into packages or symlinked directories (and only 1 subfolder level deep).
            guard depthRemaining > 0, isDirectory, !isPackage, !isSymlink else {
                continue
            }
            let canonicalChild = child.resolvingSymlinksInPath().standardizedFileURL.path
            guard canonicalChild == canonicalRootPath || canonicalChild.hasPrefix(canonicalRootPath + "/") else {
                continue
            }
            scanDirectory(
                child,
                canonicalRootPath: canonicalRootPath,
                depthRemaining: depthRemaining - 1,
                fileManager: fileManager,
                resourceKeys: resourceKeys,
                excludedBundleIdentifierLower: excludedBundleIdentifierLower,
                results: &results
            )
        }
    }

    private static func appInfo(
        from bundleURL: URL,
        excludedBundleIdentifierLower: String?
    ) -> FrontmostAppInfo? {
        guard let bundle = Bundle(url: bundleURL),
              let bid = normalizedBundleIdentifier(bundle.bundleIdentifier),
              bid.lowercased() != excludedBundleIdentifierLower else {
            return nil
        }

        let fallbackName = bundleURL.deletingPathExtension().lastPathComponent
        let rawName = (bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
            ?? (bundle.object(forInfoDictionaryKey: "CFBundleName") as? String)
            ?? fallbackName
        let displayName = normalizedDisplayName(rawName, fallback: fallbackName)

        return FrontmostAppInfo(
            bundleIdentifier: bid,
            appName: displayName,
            bundlePath: bundleURL.path
        )
    }

    private static func normalizedBundleIdentifier(_ raw: String?) -> String? {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }

    private static func normalizedDisplayName(_ raw: String, fallback: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? fallback : trimmed
    }
}
