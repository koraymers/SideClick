import CoreFoundation
import CryptoKit
import Foundation

/// GitHub Releases üzerinden yeni sürüm bilgisini temsil eder.
public struct GitHubReleaseInfo: Equatable, Sendable {
    public let tagName: String
    public let version: String
    public let name: String?
    public let releaseNotes: String?
    public let releaseURL: URL

    public init(
        tagName: String,
        version: String,
        name: String? = nil,
        releaseNotes: String? = nil,
        releaseURL: URL
    ) {
        self.tagName = tagName
        self.version = version
        self.name = name
        self.releaseNotes = releaseNotes
        self.releaseURL = releaseURL
    }
}

/// Güncelleme denetimi sonucu.
public enum UpdateCheckResult: Equatable, Sendable {
    case updateAvailable(GitHubReleaseInfo)
    case upToDate(currentVersion: String, latestVersion: String)
    case failed(String)
}

/// SideClick'in nasıl kurulduğunu belirtir (doğrudan indirme veya Homebrew Cask).
public enum UpdateDistributionChannel: String, Equatable, Sendable {
    case direct
    case homebrew

    public func localizedLabel(language: AppLanguage = .current) -> String {
        switch self {
        case .direct:
            return PlatformStrings.text(.updateChannelDirectLabel, language: language)
        case .homebrew:
            return PlatformStrings.text(.updateChannelHomebrewLabel, language: language)
        }
    }
}

/// Ağ isteği yapılmadan önce verilen güncelleme denetimi kararı.
public enum UpdateCheckDecision: Equatable, Sendable {
    case performNetworkCheck
    case skippedAutoCheckDisabled
    case managedByHomebrew(title: String, message: String, command: String)
}

/// Politika denetimi dahil tam güncelleme değerlendirme sonucu.
public enum UpdateEvaluationOutcome: Equatable, Sendable {
    case result(UpdateCheckResult)
    case skippedAutoCheckDisabled
    case homebrewManaged(title: String, message: String, command: String)
}

/// Gizlilik dostu, yalnızca açık istek (buton veya açılış ayarı) üzerine GitHub Releases'tan
/// son sürümü sorgulayan güncelleme denetleyicisi. Telemetri veya izleme içermez.
public enum UpdateChecker {
    public static let repoOwner = "koraymers"
    public static let repoName = "SideClick"
    public static let latestReleaseAPIURL = URL(string: "https://api.github.com/repos/koraymers/SideClick/releases/latest")!
    public static let fallbackReleasesPageURL = URL(string: "https://github.com/koraymers/SideClick/releases/latest")!
    public static let maxResponseBytes = 512 * 1024

    package static let approvedFeedURL = "https://github.com/koraymers/SideClick/releases/latest/download/appcast.xml"

    /// Only offer installation for the signed, confirmation-only release configuration.
    package static func supportsInAppUpdates(info: [String: Any]) -> Bool {
        // NSNumber(0/1) also bridges to Bool. Require actual property-list booleans.
        func flag(_ name: String, equals expected: Bool) -> Bool {
            guard let value = info[name] as? NSNumber,
                  CFGetTypeID(value) == CFBooleanGetTypeID() else { return false }
            return value.boolValue == expected
        }

        guard info["SUFeedURL"] as? String == approvedFeedURL,
              flag("SURequireSignedFeed", equals: true),
              flag("SUVerifyUpdateBeforeExtraction", equals: true),
              flag("SURequireFeedBundleIdentifier", equals: true),
              flag("SUEnableAutomaticChecks", equals: false),
              flag("SUAllowsAutomaticUpdates", equals: false),
              flag("SUAllowsPackageUpdates", equals: false),
              let key = info["SUPublicEDKey"] as? String,
              let bytes = Data(base64Encoded: key), bytes.count == 32,
              bytes.base64EncodedString() == key, bytes.contains(where: { $0 != 0 }),
              (try? Curve25519.Signing.PublicKey(rawRepresentation: bytes)) != nil else { return false }
        return true
    }

    public static let homebrewAppleSiliconCaskroomPath = "/opt/homebrew/Caskroom/sideclick"
    public static let homebrewIntelCaskroomPath = "/usr/local/Caskroom/sideclick"
    public static let defaultHomebrewCaskroomRoots: [String] = [
        homebrewAppleSiliconCaskroomPath,
        homebrewIntelCaskroomPath
    ]
    public static let homebrewUpgradeCommand = "brew upgrade --cask sideclick"

    /// Uygulamanın Homebrew Cask üzerinden kurulup kurulmadığını denetler.
    /// Hem Apple Silicon (`/opt/homebrew/Caskroom/sideclick`) hem Intel (`/usr/local/Caskroom/sideclick`)
    /// yollarını, sembolik bağ (symlink) kökenini ve `/Applications/SideClick.app` + Caskroom varlığını kontrol eder.
    public static func isInstalledViaHomebrew(
        bundlePath: String = Bundle.main.bundlePath,
        caskroomRoots: [String] = defaultHomebrewCaskroomRoots,
        fileManager: FileManager = .default
    ) -> Bool {
        let trimmed = bundlePath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }

        let standardizedBundle = URL(fileURLWithPath: trimmed).standardizedFileURL.path
        let resolvedBundle = URL(fileURLWithPath: standardizedBundle).resolvingSymlinksInPath().path

        var candidatePaths: [String] = [standardizedBundle, resolvedBundle]
        if let symlinkDestination = try? fileManager.destinationOfSymbolicLink(atPath: standardizedBundle) {
            let expandedTarget: String
            if symlinkDestination.hasPrefix("/") {
                expandedTarget = URL(fileURLWithPath: symlinkDestination).standardizedFileURL.path
            } else {
                expandedTarget = URL(fileURLWithPath: standardizedBundle)
                    .deletingLastPathComponent()
                    .appendingPathComponent(symlinkDestination)
                    .standardizedFileURL.path
            }
            candidatePaths.append(expandedTarget)
        }

        let normalizedRoots = caskroomRoots.flatMap { root -> [String] in
            let std = URL(fileURLWithPath: root).standardizedFileURL.path
            let resolved = URL(fileURLWithPath: std).resolvingSymlinksInPath().path
            return std == resolved ? [std] : [std, resolved]
        }

        for candidate in candidatePaths {
            for root in normalizedRoots where path(candidate, isInsideRoot: root) {
                return true
            }
        }

        // Modern Homebrew Cask installs move SideClick.app into /Applications (or ~/Applications)
        // while keeping Caskroom metadata under /opt/homebrew/Caskroom/sideclick or /usr/local/Caskroom/sideclick.
        if isStandardApplicationsBundlePath(standardizedBundle, fileManager: fileManager) {
            for root in caskroomRoots {
                var isDir: ObjCBool = false
                if fileManager.fileExists(atPath: root, isDirectory: &isDir), isDir.boolValue {
                    return true
                }
            }
        }

        return false
    }

    /// Uygulamanın dağıtım kanalını (`.homebrew` veya `.direct`) döndürür.
    public static func distributionChannel(
        bundlePath: String = Bundle.main.bundlePath,
        caskroomRoots: [String] = defaultHomebrewCaskroomRoots,
        fileManager: FileManager = .default
    ) -> UpdateDistributionChannel {
        isInstalledViaHomebrew(
            bundlePath: bundlePath,
            caskroomRoots: caskroomRoots,
            fileManager: fileManager
        ) ? .homebrew : .direct
    }

    /// Homebrew kullanıcıları için yerelleştirilmiş güncelleme bildirimini döndürür.
    public static func homebrewUpdateNotice(
        language: AppLanguage = .current
    ) -> (title: String, message: String, command: String) {
        (
            title: PlatformStrings.text(.updateViaHomebrewTitle, language: language),
            message: PlatformStrings.text(.updateViaHomebrewMessage, language: language),
            command: homebrewUpgradeCommand
        )
    }

    /// Ağ çağrısı yapmadan önce güncelleme politikasını değerlendirir.
    /// Otomatik denetim kapalıyken (ve kullanıcı tetiklemediyse) sıfır ağ isteği garanti eder.
    public static func evaluateCheckPolicy(
        userInitiated: Bool,
        autoCheckEnabled: Bool,
        channel: UpdateDistributionChannel = distributionChannel(),
        language: AppLanguage = .current
    ) -> UpdateCheckDecision {
        if !userInitiated && !autoCheckEnabled {
            return .skippedAutoCheckDisabled
        }
        if channel == .homebrew {
            let notice = homebrewUpdateNotice(language: language)
            return .managedByHomebrew(title: notice.title, message: notice.message, command: notice.command)
        }
        return .performNetworkCheck
    }

    /// Dağıtım kanalı ve otomatik denetim ayarını dikkate alarak güncelleme kontrolü yapar.
    /// Otomatik denetim kapalıysa veya Homebrew kurulumu algılanırsa hiçbir ağ isteği gönderilmez.
    public static func checkForUpdates(
        currentVersion: String,
        userInitiated: Bool,
        autoCheckEnabled: Bool,
        bundlePath: String = Bundle.main.bundlePath,
        caskroomRoots: [String] = defaultHomebrewCaskroomRoots,
        session: URLSession? = nil,
        language: AppLanguage = .current
    ) async -> UpdateEvaluationOutcome {
        let channel = distributionChannel(
            bundlePath: bundlePath,
            caskroomRoots: caskroomRoots
        )
        switch evaluateCheckPolicy(
            userInitiated: userInitiated,
            autoCheckEnabled: autoCheckEnabled,
            channel: channel,
            language: language
        ) {
        case .skippedAutoCheckDisabled:
            return .skippedAutoCheckDisabled
        case .managedByHomebrew(let title, let message, let command):
            return .homebrewManaged(title: title, message: message, command: command)
        case .performNetworkCheck:
            let res = await checkLatestRelease(currentVersion: currentVersion, session: session)
            return .result(res)
        }
    }

    private static func path(_ candidate: String, isInsideRoot root: String) -> Bool {
        let trimmedRoot = root.hasSuffix("/") && root.count > 1 ? String(root.dropLast()) : root
        let lowerCandidate = candidate.lowercased()
        let lowerRoot = trimmedRoot.lowercased()
        return lowerCandidate == lowerRoot || lowerCandidate.hasPrefix(lowerRoot + "/")
    }

    private static func isStandardApplicationsBundlePath(_ standardizedPath: String, fileManager: FileManager) -> Bool {
        let lower = standardizedPath.lowercased()
        if lower == "/applications/sideclick.app" {
            return true
        }
        let userApps = fileManager.homeDirectoryForCurrentUser
            .appendingPathComponent("Applications/SideClick.app")
            .standardizedFileURL.path
            .lowercased()
        return lower == userApps
    }

    private struct RawGitHubRelease: Decodable {
        let tag_name: String
        let name: String?
        let body: String?
        let html_url: String?
        let draft: Bool?
        let prerelease: Bool?
    }

    /// Sürüm dizesini normalize eder (ör. `"v1.0.4"` -> `"1.0.4"`).
    public static func normalizeVersion(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let withoutPrefix: String
        if trimmed.hasPrefix("v") || trimmed.hasPrefix("V") {
            withoutPrefix = String(trimmed.dropFirst())
        } else {
            withoutPrefix = trimmed
        }
        // "-beta.1" veya "+12" gibi son ekleri ayır
        let core = withoutPrefix.split(whereSeparator: { $0 == "-" || $0 == "+" }).first.map(String.init) ?? withoutPrefix
        return core.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Semantik sürüm bileşenlerini sayısal diziye dönüştürür. Geçersizse `nil` döner.
    public static func parseVersionComponents(_ raw: String) -> [Int]? {
        let normalized = normalizeVersion(raw)
        guard !normalized.isEmpty else { return nil }
        let parts = normalized.split(separator: ".", omittingEmptySubsequences: false)
        guard !parts.isEmpty else { return nil }
        var nums: [Int] = []
        nums.reserveCapacity(parts.count)
        for part in parts {
            guard !part.isEmpty, let value = Int(part), value >= 0 else {
                return nil
            }
            nums.append(value)
        }
        return nums
    }

    /// `candidate` sürümünün `current` sürümünden daha yeni olup olmadığını karşılaştırır.
    public static func isVersion(_ candidate: String, newerThan current: String) -> Bool {
        guard let cand = parseVersionComponents(candidate),
              let curr = parseVersionComponents(current) else {
            return false
        }
        let maxCount = max(cand.count, curr.count)
        for idx in 0..<maxCount {
            let c = idx < cand.count ? cand[idx] : 0
            let cur = idx < curr.count ? curr[idx] : 0
            if c != cur {
                return c > cur
            }
        }
        return false
    }

    /// Yalnızca `https://github.com/koraymers/SideClick/...` adreslerini kabul eder.
    public static func validatedReleaseURL(from rawURL: String?) -> URL {
        guard let rawURL,
              let url = URL(string: rawURL),
              url.scheme?.lowercased() == "https",
              url.host?.lowercased() == "github.com",
              url.path.lowercased().hasPrefix("/\(repoOwner.lowercased())/\(repoName.lowercased())/") else {
            return fallbackReleasesPageURL
        }
        return url
    }

    /// GitHub Releases JSON yanıtını ayrıştırır ve güncel sürümle karşılaştırır.
    public static func evaluateReleaseData(_ data: Data, currentVersion: String) -> UpdateCheckResult {
        guard data.count <= maxResponseBytes else {
            return .failed(L10n.text(.updateErrorNetwork))
        }
        guard let decoded = try? JSONDecoder().decode(RawGitHubRelease.self, from: data) else {
            return .failed(L10n.text(.updateErrorNetwork))
        }
        if decoded.draft == true || decoded.prerelease == true {
            let normalizedCurrent = normalizeVersion(currentVersion)
            return .upToDate(currentVersion: normalizedCurrent, latestVersion: normalizedCurrent)
        }
        let latestVersion = normalizeVersion(decoded.tag_name)
        let normalizedCurrent = normalizeVersion(currentVersion)
        guard parseVersionComponents(latestVersion) != nil else {
            return .failed(L10n.text(.updateErrorNetwork))
        }

        if isVersion(latestVersion, newerThan: normalizedCurrent) {
            let releaseURL = validatedReleaseURL(from: decoded.html_url)
            let notes = decoded.body?.trimmingCharacters(in: .whitespacesAndNewlines)
            let info = GitHubReleaseInfo(
                tagName: decoded.tag_name,
                version: latestVersion,
                name: decoded.name,
                releaseNotes: (notes?.isEmpty == false) ? notes : nil,
                releaseURL: releaseURL
            )
            return .updateAvailable(info)
        } else {
            return .upToDate(currentVersion: normalizedCurrent, latestVersion: latestVersion)
        }
    }

    private final class NoRedirectDelegate: NSObject, URLSessionTaskDelegate, Sendable {
        func urlSession(
            _ session: URLSession,
            task: URLSessionTask,
            willPerformHTTPRedirection response: HTTPURLResponse,
            newRequest request: URLRequest,
            completionHandler: @escaping (URLRequest?) -> Void
        ) {
            completionHandler(nil)
        }
    }

    private static let defaultSession: URLSession = {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 10
        cfg.timeoutIntervalForResource = 15
        cfg.httpShouldSetCookies = false
        cfg.urlCache = nil
        return URLSession(configuration: cfg, delegate: NoRedirectDelegate(), delegateQueue: nil)
    }()

    /// GitHub Releases API'sini sorgulayarak güncelleme durumunu döndürür.
    public static func checkLatestRelease(
        currentVersion: String,
        session: URLSession? = nil
    ) async -> UpdateCheckResult {
        let activeSession = session ?? defaultSession
        var request = URLRequest(url: latestReleaseAPIURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        request.httpMethod = "GET"
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        request.setValue("SideClick/\(normalizeVersion(currentVersion))", forHTTPHeaderField: "User-Agent")

        do {
            let (bytes, response) = try await activeSession.bytes(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return .failed(L10n.text(.updateErrorNetwork))
            }
            if let expected = http.expectedContentLength as Int64?, expected > Int64(maxResponseBytes) {
                return .failed(L10n.text(.updateErrorNetwork))
            }
            var data = Data()
            data.reserveCapacity(min(Int(max(0, http.expectedContentLength)), maxResponseBytes))
            for try await byte in bytes {
                if data.count >= maxResponseBytes {
                    return .failed(L10n.text(.updateErrorNetwork))
                }
                data.append(byte)
            }
            return evaluateReleaseData(data, currentVersion: currentVersion)
        } catch {
            return .failed(L10n.text(.updateErrorNetwork))
        }
    }
}
