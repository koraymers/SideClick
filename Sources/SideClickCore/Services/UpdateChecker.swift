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

/// Gizlilik dostu, yalnızca açık istek (buton veya açılış ayarı) üzerine GitHub Releases'tan
/// son sürümü sorgulayan güncelleme denetleyicisi. Telemetri veya izleme içermez.
public enum UpdateChecker {
    public static let repoOwner = "koraymers"
    public static let repoName = "SideClick"
    public static let latestReleaseAPIURL = URL(string: "https://api.github.com/repos/koraymers/SideClick/releases/latest")!
    public static let fallbackReleasesPageURL = URL(string: "https://github.com/koraymers/SideClick/releases/latest")!
    public static let maxResponseBytes = 512 * 1024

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

    /// GitHub Releases API'sini sorgulayarak güncelleme durumunu döndürür.
    public static func checkLatestRelease(
        currentVersion: String,
        session: URLSession = .shared
    ) async -> UpdateCheckResult {
        var request = URLRequest(url: latestReleaseAPIURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        request.httpMethod = "GET"
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        request.setValue("SideClick/\(normalizeVersion(currentVersion))", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return .failed(L10n.text(.updateErrorNetwork))
            }
            return evaluateReleaseData(data, currentVersion: currentVersion)
        } catch {
            return .failed(L10n.text(.updateErrorNetwork))
        }
    }
}
