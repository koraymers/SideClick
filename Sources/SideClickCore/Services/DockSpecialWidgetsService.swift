import AppKit
import Darwin
import EventKit
import Foundation

// MARK: - 1. Folder Pop Scanner (iCloud Dataless Protection + Symlink Bounds)

public enum DockFolderScanner: Sendable {
    public static func scanWithSummary(
        url: URL,
        rootBoundaryURL: URL,
        config: DockFolderPopConfig
    ) -> (items: [DockFolderItem], totalBytes: Int64) {
        let boundary = rootBoundaryURL.resolvingSymlinksInPath().standardizedFileURL
        let canonical = url.resolvingSymlinksInPath().standardizedFileURL
        guard canonical.isFileURL, boundary.isFileURL else { return ([], 0) }
        let boundaryPrefix = boundary.path.hasSuffix("/") ? boundary.path : boundary.path + "/"
        guard canonical.path == boundary.path || canonical.path.hasPrefix(boundaryPrefix) else {
            return ([], 0)
        }

        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: canonical.path, isDirectory: &isDir),
              isDir.boolValue else {
            return ([], 0)
        }

        // Prevent iCloud Drive dataless files from materializing on hover
        let prevPolicy = getiopolicy_np(IOPOL_TYPE_VFS_MATERIALIZE_DATALESS_FILES, IOPOL_SCOPE_THREAD)
        _ = setiopolicy_np(IOPOL_TYPE_VFS_MATERIALIZE_DATALESS_FILES, IOPOL_SCOPE_THREAD, IOPOL_MATERIALIZE_DATALESS_FILES_OFF)
        defer {
            let restore = prevPolicy >= 0 ? prevPolicy : IOPOL_MATERIALIZE_DATALESS_FILES_DEFAULT
            _ = setiopolicy_np(IOPOL_TYPE_VFS_MATERIALIZE_DATALESS_FILES, IOPOL_SCOPE_THREAD, restore)
        }

        let keys: [URLResourceKey] = [
            .nameKey,
            .isDirectoryKey,
            .fileSizeKey,
            .contentModificationDateKey,
            .localizedTypeDescriptionKey,
            .isHiddenKey
        ]
        let options: FileManager.DirectoryEnumerationOptions = config.showHiddenFiles ? [] : [.skipsHiddenFiles]

        guard let entries = try? FileManager.default.contentsOfDirectory(
            at: canonical,
            includingPropertiesForKeys: keys,
            options: options
        ) else {
            return ([], 0)
        }

        let rootPrefix = canonical.path.hasSuffix("/") ? canonical.path : canonical.path + "/"
        var items: [DockFolderItem] = []
        items.reserveCapacity(min(entries.count, config.maxItems))
        var inspected = 0
        var totalBytes: Int64 = 0
        let maxInspected = 2000

        for entry in entries {
            inspected += 1
            if inspected > maxInspected { break }
            // Resolve symlinks to prevent escaping the hovered Dock folder or root boundary
            let resolvedEntry = entry.resolvingSymlinksInPath().standardizedFileURL
            guard resolvedEntry.path.hasPrefix(rootPrefix),
                  resolvedEntry.path.hasPrefix(boundaryPrefix) else { continue }
            guard let vals = try? resolvedEntry.resourceValues(forKeys: Set(keys)) else { continue }
            if !config.showHiddenFiles && vals.isHidden == true { continue }

            let name = vals.name ?? resolvedEntry.lastPathComponent
            let entryIsDir = vals.isDirectory ?? false
            let size = Int64(max(0, vals.fileSize ?? 0))
            if !entryIsDir {
                totalBytes = totalBytes.addingReportingOverflow(size).partialValue
            }
            let modified = vals.contentModificationDate ?? .distantPast
            let kind = vals.localizedTypeDescription ?? (entryIsDir ? "Folder" : resolvedEntry.pathExtension.uppercased())

            items.append(
                DockFolderItem(
                    url: resolvedEntry,
                    name: name,
                    isDirectory: entryIsDir,
                    fileSize: size,
                    modifiedAt: modified,
                    kind: kind
                )
            )
        }

        let sorted = DockPreviewGeometryEngine.sortFolderItems(
            items,
            by: config.defaultSort,
            ascending: config.sortAscending
        )
        return (Array(sorted.prefix(max(1, min(config.maxItems, DockFolderPopConfig.maxItemsAllowed)))), max(0, totalBytes))
    }

    public static func open(url: URL) {
        guard url.isFileURL else { return }
        NSWorkspace.shared.open(url)
    }

    public static func revealInFinder(url: URL) {
        guard url.isFileURL else { return }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }
}

// MARK: - 2. Media Controls & Opt-In Synced Lyrics (Music / Spotify + lrclib.net HTTPS)

public enum DockMediaPlayerApp: String, Sendable {
    case appleMusic = "com.apple.Music"
    case spotify = "com.spotify.client"

    var scriptAppName: String {
        switch self {
        case .appleMusic: return "Music"
        case .spotify: return "Spotify"
        }
    }
}

public struct DockMediaTrackState: Equatable, Sendable {
    public let player: DockMediaPlayerApp
    public let title: String
    public let artist: String
    public let album: String
    public let durationSeconds: Double
    public let positionSeconds: Double
    public let isPlaying: Bool
    public let capturedAt: Date

    public init(
        player: DockMediaPlayerApp,
        title: String,
        artist: String,
        album: String,
        durationSeconds: Double,
        positionSeconds: Double,
        isPlaying: Bool,
        capturedAt: Date = Date()
    ) {
        self.player = player
        self.title = title
        self.artist = artist
        self.album = album
        self.durationSeconds = durationSeconds
        self.positionSeconds = positionSeconds
        self.isPlaying = isPlaying
        self.capturedAt = capturedAt
    }

    public static func == (lhs: DockMediaTrackState, rhs: DockMediaTrackState) -> Bool {
        lhs.player == rhs.player &&
            lhs.title == rhs.title &&
            lhs.artist == rhs.artist &&
            lhs.album == rhs.album &&
            lhs.durationSeconds == rhs.durationSeconds &&
            lhs.positionSeconds == rhs.positionSeconds &&
            lhs.isPlaying == rhs.isPlaying
    }

    public var cacheKey: String {
        "\(player.rawValue)|\(title.lowercased())|\(artist.lowercased())|\(Int(durationSeconds))"
    }
}

private final class LrcLibRedirectGuard: NSObject, URLSessionTaskDelegate, Sendable {
    static func isAllowedURL(_ url: URL?) -> Bool {
        guard let url,
              url.scheme?.lowercased() == "https",
              url.user == nil,
              url.password == nil,
              (url.port == nil || url.port == 443),
              url.host?.lowercased() == "lrclib.net" else {
            return false
        }
        return true
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        guard Self.isAllowedURL(request.url) else {
            completionHandler(nil)
            return
        }
        completionHandler(request)
    }
}

@MainActor
public final class DockMediaService: ObservableObject {
    @Published public private(set) var currentTrack: DockMediaTrackState?
    @Published public private(set) var currentArtwork: NSImage?
    @Published public private(set) var artworkAverageColor: (r: Double, g: Double, b: Double)?
    @Published public private(set) var lyrics: [DockLyricLine] = []
    @Published public private(set) var isLoadingLyrics: Bool = false
    private var lastArtworkCacheKey: String?

    nonisolated(unsafe) private var musicObserver: NSObjectProtocol?
    nonisolated(unsafe) private var spotifyObserver: NSObjectProtocol?
    nonisolated(unsafe) private var livePollTimer: Timer?
    private var pollingPlayer: DockMediaPlayerApp?
    private var isRefreshingTrack: Bool = false
    private var pendingRefreshPlayer: DockMediaPlayerApp?
    nonisolated(unsafe) private var sleepObserver: NSObjectProtocol?
    nonisolated(unsafe) private var lockObserver: NSObjectProtocol?
    private static let scriptDelimiter = "〈♫SC♫〉"
    private var isMonitoring: Bool = false
    private var allowMusic: Bool = true
    private var allowSpotify: Bool = true
    private var allowOnlineLyrics: Bool = false

    private var lyricsCache: [String: [DockLyricLine]] = [:]
    private var lyricsCacheOrder: [String] = []
    private let maxLyricsBytes = 256 * 1024
    private let redirectGuard = LrcLibRedirectGuard()
    private lazy var ephemeralSession: URLSession = {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 8
        cfg.timeoutIntervalForResource = 10
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: cfg, delegate: redirectGuard, delegateQueue: nil)
    }()

    public init() {
        sleepObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.screensDidSleepNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.wipeRAMState() }
        }
        lockObserver = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.apple.screenIsLocked"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.wipeRAMState() }
        }
    }

    deinit {
        if let sleepObserver { NSWorkspace.shared.notificationCenter.removeObserver(sleepObserver) }
        if let lockObserver { DistributedNotificationCenter.default().removeObserver(lockObserver) }
        if let musicObserver { DistributedNotificationCenter.default().removeObserver(musicObserver) }
        if let spotifyObserver { DistributedNotificationCenter.default().removeObserver(spotifyObserver) }
        livePollTimer?.invalidate()
        livePollTimer = nil
    }

    private func wipeRAMState() {
        stopLivePolling()
        lyrics = []
        lyricsCache.removeAll()
        lyricsCacheOrder.removeAll()
        currentTrack = nil
        currentArtwork = nil
        artworkAverageColor = nil
        lastArtworkCacheKey = nil
    }

    public func sync(config: DockMediaWidgetConfig, parentEnabled: Bool) {
        self.allowMusic = config.showAppleMusic
        self.allowSpotify = config.showSpotify
        self.allowOnlineLyrics = config.allowOnlineLyrics

        let active = parentEnabled && config.isEnabled && (config.showAppleMusic || config.showSpotify)
        if !config.allowOnlineLyrics || !active {
            lyrics = []
            lyricsCache.removeAll()
            lyricsCacheOrder.removeAll()
        }
        if active {
            startMonitoringIfNeeded()
        } else {
            stopMonitoring()
            currentTrack = nil
        }
    }

    public func stopMonitoring() {
        stopLivePolling()
        guard isMonitoring else { return }
        if let musicObserver {
            DistributedNotificationCenter.default().removeObserver(musicObserver)
            self.musicObserver = nil
        }
        if let spotifyObserver {
            DistributedNotificationCenter.default().removeObserver(spotifyObserver)
            self.spotifyObserver = nil
        }
        isMonitoring = false
    }

    /// Polls the currently hovered player once per second ONLY while the media popover is visible.
    public func startLivePolling(player: DockMediaPlayerApp) {
        if pollingPlayer == player, livePollTimer != nil {
            refreshTrackState(player: player)
            return
        }
        stopLivePolling()
        pollingPlayer = player
        refreshTrackState(player: player)
        livePollTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, let active = self.pollingPlayer else { return }
                self.refreshTrackState(player: active)
            }
        }
    }

    public func stopLivePolling() {
        livePollTimer?.invalidate()
        livePollTimer = nil
        pollingPlayer = nil
    }

    private func isPlayerRunning(_ player: DockMediaPlayerApp) -> Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: player.rawValue).isEmpty
    }

    public func playPause(player: DockMediaPlayerApp) {
        guard isPlayerRunning(player) else { return }
        if let t = currentTrack, t.player == player {
            currentTrack = DockMediaTrackState(
                player: t.player,
                title: t.title,
                artist: t.artist,
                album: t.album,
                durationSeconds: t.durationSeconds,
                positionSeconds: t.positionSeconds,
                isPlaying: !t.isPlaying
            )
        }
        runStaticScript("tell application \"\(player.scriptAppName)\" to playpause", thenRefresh: player)
    }

    public func nextTrack(player: DockMediaPlayerApp) {
        guard isPlayerRunning(player) else { return }
        if let t = currentTrack, t.player == player {
            currentTrack = DockMediaTrackState(
                player: t.player,
                title: t.title,
                artist: t.artist,
                album: t.album,
                durationSeconds: t.durationSeconds,
                positionSeconds: 0,
                isPlaying: t.isPlaying
            )
        }
        runStaticScript("tell application \"\(player.scriptAppName)\" to next track", thenRefresh: player)
    }

    public func previousTrack(player: DockMediaPlayerApp) {
        guard isPlayerRunning(player) else { return }
        if let t = currentTrack, t.player == player {
            currentTrack = DockMediaTrackState(
                player: t.player,
                title: t.title,
                artist: t.artist,
                album: t.album,
                durationSeconds: t.durationSeconds,
                positionSeconds: 0,
                isPlaying: t.isPlaying
            )
        }
        runStaticScript("tell application \"\(player.scriptAppName)\" to previous track", thenRefresh: player)
    }

    /// Reads live track state directly via `/usr/bin/osascript` (zero shell) with locale-safe number parsing.
    public func refreshTrackState(player: DockMediaPlayerApp) {
        guard isPlayerRunning(player) else {
            if currentTrack?.player == player {
                applyParsedTrackState(nil)
            }
            return
        }
        let delim = Self.scriptDelimiter
        let source: String
        if player == .spotify {
            source = """
            tell application "Spotify"
                if it is running then
                    try
                        set trackName to name of current track
                        set artistName to artist of current track
                        set albumName to album of current track
                        set playerState to player state as string
                        set currentPos to player position
                        set trackDuration to duration of current track
                        return trackName & "\(delim)" & artistName & "\(delim)" & albumName & "\(delim)" & playerState & "\(delim)" & currentPos & "\(delim)" & trackDuration
                    on error
                        return "error"
                    end try
                else
                    return "not_running"
                end if
            end tell
            """
        } else {
            source = """
            tell application "Music"
                if it is running then
                    try
                        set trackName to name of current track
                        set artistName to artist of current track
                        set albumName to album of current track
                        set playerState to player state as string
                        set currentPos to player position
                        set trackDuration to duration of current track
                        return trackName & "\(delim)" & artistName & "\(delim)" & albumName & "\(delim)" & playerState & "\(delim)" & currentPos & "\(delim)" & trackDuration
                    on error
                        return "error"
                    end try
                else
                    return "not_running"
                end if
            end tell
            """
        }
        guard !isRefreshingTrack else {
            pendingRefreshPlayer = player
            return
        }
        isRefreshingTrack = true
        Task { @MainActor [weak self] in
            defer {
                if let self {
                    self.isRefreshingTrack = false
                    if let queued = self.pendingRefreshPlayer {
                        self.pendingRefreshPlayer = nil
                        self.refreshTrackState(player: queued)
                    }
                }
            }
            guard let output = await Self.runOSAScript(source), let self else { return }
            if output == "not_running" {
                if self.currentTrack?.player == player { self.applyParsedTrackState(nil) }
                return
            }
            if output == "error" || output.isEmpty { return }
            let parts = output.components(separatedBy: delim)
            guard parts.count >= 6 else { return }
            let title = parts[0]
            let artist = parts[1]
            let album = parts[2]
            guard !title.isEmpty || !artist.isEmpty else { return }
            let state = parts[3].lowercased()
            let pos = Self.parseLocaleNumber(parts[4])
            let rawDuration = Self.parseLocaleNumber(parts[5])
            let durationSeconds = (player == .spotify) ? rawDuration / 1000.0 : rawDuration
            let next = DockMediaTrackState(
                player: player,
                title: title,
                artist: artist,
                album: album,
                durationSeconds: max(0, durationSeconds),
                positionSeconds: max(0, pos),
                isPlaying: state.contains("play")
            )
            self.applyParsedTrackState(next)
        }
    }

    nonisolated private static func parseLocaleNumber(_ raw: String) -> Double {
        let normalized = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        let val = Double(normalized) ?? 0
        return val.isFinite ? val : 0
    }

    public func seek(player: DockMediaPlayerApp, toSeconds seconds: Double) {
        guard isPlayerRunning(player), seconds.isFinite else { return }
        let clamped = max(0, min(seconds, 86_400))
        let formatted = String(format: "%.1f", clamped)
        runStaticScript("tell application \"\(player.scriptAppName)\" to set player position to \(formatted)")
        if let t = currentTrack, t.player == player {
            currentTrack = DockMediaTrackState(
                player: t.player,
                title: t.title,
                artist: t.artist,
                album: t.album,
                durationSeconds: t.durationSeconds,
                positionSeconds: clamped,
                isPlaying: t.isPlaying
            )
        }
    }

    public func refreshArtwork(player: DockMediaPlayerApp) {
        guard let trackKey = currentTrack?.cacheKey, trackKey != lastArtworkCacheKey else { return }
        if player == .appleMusic {
            let source = "tell application \"Music\" to if running and (count of artworks of current track) > 0 then return raw data of artwork 1 of current track"
            Task.detached(priority: .userInitiated) { [weak self] in
                var error: NSDictionary?
                guard let descriptor = NSAppleScript(source: source)?.executeAndReturnError(&error) else { return }
                let data = descriptor.data
                guard !data.isEmpty, data.count <= 8 * 1024 * 1024, let img = NSImage(data: data) else { return }
                let avg = Self.computeAverageRGB(for: img)
                await MainActor.run { [weak self] in
                    guard let self, self.currentTrack?.cacheKey == trackKey else { return }
                    self.lastArtworkCacheKey = trackKey
                    self.currentArtwork = img
                    self.artworkAverageColor = avg
                }
            }
        }
    }

    nonisolated private static func computeAverageRGB(for image: NSImage) -> (r: Double, g: Double, b: Double)? {
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        var pixel: [UInt8] = [0, 0, 0, 0]
        guard let cs = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(
                  data: &pixel,
                  width: 1,
                  height: 1,
                  bitsPerComponent: 8,
                  bytesPerRow: 4,
                  space: cs,
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else { return nil }
        ctx.interpolationQuality = .low
        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return (Double(pixel[0]) / 255.0, Double(pixel[1]) / 255.0, Double(pixel[2]) / 255.0)
    }

    /// Strictly opt-in HTTPS lookup against `lrclib.net/api/get` with redirect guard & RAM cache.
    public func fetchLyricsIfAllowed() async {
        guard allowOnlineLyrics, let track = currentTrack, !track.title.isEmpty else {
            lyrics = []
            return
        }
        let key = track.cacheKey
        if let cached = lyricsCache[key] {
            lyrics = cached
            return
        }
        isLoadingLyrics = true
        defer { isLoadingLyrics = false }

        var comps = URLComponents()
        comps.scheme = "https"
        comps.host = "lrclib.net"
        comps.path = "/api/get"
        var queryItems = [
            URLQueryItem(name: "track_name", value: track.title),
            URLQueryItem(name: "artist_name", value: track.artist)
        ]
        if !track.album.isEmpty {
            queryItems.append(URLQueryItem(name: "album_name", value: track.album))
        }
        if track.durationSeconds > 1 {
            queryItems.append(URLQueryItem(name: "duration", value: String(Int(track.durationSeconds.rounded()))))
        }
        comps.queryItems = queryItems
        guard let url = comps.url else { return }

        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8)
        req.setValue("SideClick/2.2.0 (https://github.com/koraymers/SideClick)", forHTTPHeaderField: "User-Agent")

        do {
            let (bytes, response) = try await ephemeralSession.bytes(for: req)
            guard let http = response as? HTTPURLResponse,
                  (200...299).contains(http.statusCode),
                  LrcLibRedirectGuard.isAllowedURL(http.url),
                  http.expectedContentLength <= Int64(maxLyricsBytes) else {
                lyrics = []
                return
            }
            var data = Data()
            data.reserveCapacity(min(maxLyricsBytes, max(0, Int(http.expectedContentLength))))
            for try await byte in bytes {
                data.append(byte)
                if data.count > maxLyricsBytes {
                    lyrics = []
                    return
                }
            }
            // Re-verify opt-in consent after async network suspension
            guard allowOnlineLyrics else {
                lyrics = []
                return
            }
            struct LrcResponse: Decodable {
                let syncedLyrics: String?
            }
            let decoded = try JSONDecoder().decode(LrcResponse.self, from: data)
            let parsed = DockPreviewGeometryEngine.parseLRC(decoded.syncedLyrics ?? "")
            storeCache(parsed, for: key)
            if currentTrack?.cacheKey == key {
                lyrics = parsed
            }
        } catch {
            lyrics = []
        }
    }

    private func storeCache(_ lines: [DockLyricLine], for key: String) {
        lyricsCache[key] = lines
        lyricsCacheOrder.removeAll { $0 == key }
        lyricsCacheOrder.append(key)
        while lyricsCacheOrder.count > 16 {
            let oldest = lyricsCacheOrder.removeFirst()
            lyricsCache.removeValue(forKey: oldest)
        }
    }

    private func startMonitoringIfNeeded() {
        guard !isMonitoring else { return }
        isMonitoring = true
        let dnc = DistributedNotificationCenter.default()
        musicObserver = dnc.addObserver(
            forName: Notification.Name("com.apple.Music.playerInfo"),
            object: nil,
            queue: .main
        ) { [weak self] note in
            let parsed = Self.extractTrackState(from: note.userInfo, player: .appleMusic)
            Task { @MainActor [weak self] in
                guard let self, self.allowMusic else { return }
                self.applyParsedTrackState(parsed)
            }
        }
        spotifyObserver = dnc.addObserver(
            forName: Notification.Name("com.spotify.client.PlaybackStateChanged"),
            object: nil,
            queue: .main
        ) { [weak self] note in
            let parsed = Self.extractTrackState(from: note.userInfo, player: .spotify)
            Task { @MainActor [weak self] in
                guard let self, self.allowSpotify else { return }
                self.applyParsedTrackState(parsed)
            }
        }
    }

    nonisolated private static func extractTrackState(from info: [AnyHashable: Any]?, player: DockMediaPlayerApp) -> DockMediaTrackState? {
        guard let info else { return nil }
        let state = (info["Player State"] as? String)?.lowercased() ?? ""
        let isPlaying = (state == "playing")
        let title = (info["Name"] as? String) ?? ""
        let artist = (info["Artist"] as? String) ?? ""
        let album = (info["Album"] as? String) ?? ""
        let rawDuration = (info["Total Time"] as? NSNumber)?.doubleValue
            ?? (info["Duration"] as? NSNumber)?.doubleValue
            ?? 0
        // Music reports ms; Spotify reports seconds or ms
        let durationSeconds = rawDuration > 3600 ? (rawDuration / 1000.0) : rawDuration
        let rawPos = (info["Playback Position"] as? NSNumber)?.doubleValue ?? 0

        if title.isEmpty && artist.isEmpty {
            return nil
        }
        return DockMediaTrackState(
            player: player,
            title: title,
            artist: artist,
            album: album,
            durationSeconds: max(0, durationSeconds),
            positionSeconds: max(0, rawPos),
            isPlaying: isPlaying
        )
    }

    private func applyParsedTrackState(_ next: DockMediaTrackState?) {
        guard let next else {
            currentTrack = nil
            currentArtwork = nil
            artworkAverageColor = nil
            lastArtworkCacheKey = nil
            lyrics = []
            return
        }
        let changedTrack = (currentTrack?.cacheKey != next.cacheKey)
        currentTrack = next
        if changedTrack {
            lyrics = []
            currentArtwork = nil
            artworkAverageColor = nil
            lastArtworkCacheKey = nil
            refreshArtwork(player: next.player)
        }
    }

    private func runStaticScript(_ source: String, thenRefresh player: DockMediaPlayerApp? = nil) {
        Task { @MainActor [weak self] in
            _ = await Self.runOSAScript(source)
            guard let player else { return }
            try? await Task.sleep(for: .milliseconds(250))
            self?.refreshTrackState(player: player)
        }
    }

    private final class DataBox: @unchecked Sendable {
        private let lock = NSLock()
        private var data = Data()
        func set(_ value: Data) { lock.lock(); data = value; lock.unlock() }
        func get() -> Data { lock.lock(); let d = data; lock.unlock(); return d }
    }

    nonisolated private static func runOSAScript(_ source: String) async -> String? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
                let inputPipe = Pipe()
                let outputPipe = Pipe()
                process.standardInput = inputPipe
                process.standardOutput = outputPipe
                process.standardError = FileHandle.nullDevice

                let sem = DispatchSemaphore(value: 0)
                process.terminationHandler = { _ in sem.signal() }
                do {
                    try process.run()
                    if let data = source.data(using: .utf8) {
                        inputPipe.fileHandleForWriting.write(data)
                    }
                    inputPipe.fileHandleForWriting.closeFile()

                    let outBox = DataBox()
                    let readGroup = DispatchGroup()
                    readGroup.enter()
                    DispatchQueue.global(qos: .utility).async {
                        outBox.set(outputPipe.fileHandleForReading.readDataToEndOfFile())
                        readGroup.leave()
                    }

                    if sem.wait(timeout: .now() + 3.0) == .timedOut {
                        process.terminate()
                        _ = readGroup.wait(timeout: .now() + 0.5)
                        continuation.resume(returning: nil)
                        return
                    }
                    _ = readGroup.wait(timeout: .now() + 1.0)
                    let text = String(data: outBox.get(), encoding: .utf8)?
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    continuation.resume(returning: text)
                } catch {
                    continuation.resume(returning: nil)
                }
            }
        }
    }
}

// MARK: - 3. Calendar Agenda Service (Lazy EventKit — macOS 13 & 14+)

public enum DockCalendarAuthStatus: Equatable, Sendable {
    case notDetermined
    case authorized
    case denied
}

public struct DockCalendarAgendaEvent: Equatable, Identifiable, Sendable {
    public let id: String
    public let title: String
    public let startDate: Date
    public let endDate: Date
    public let isAllDay: Bool
    public let calendarHex: String
    public let location: String?
    public let meetingURL: URL?

    public init(
        id: String,
        title: String,
        startDate: Date,
        endDate: Date,
        isAllDay: Bool,
        calendarHex: String,
        location: String? = nil,
        meetingURL: URL?
    ) {
        self.id = id
        self.title = title
        self.startDate = startDate
        self.endDate = endDate
        self.isAllDay = isAllDay
        self.calendarHex = calendarHex
        self.location = location
        self.meetingURL = meetingURL
    }
}

@MainActor
public final class DockCalendarService: ObservableObject {
    @Published public private(set) var authStatus: DockCalendarAuthStatus = .notDetermined
    @Published public private(set) var todayEvents: [DockCalendarAgendaEvent] = []

    // Lazily created only when user opts in or requests access
    private var eventStore: EKEventStore?
    nonisolated(unsafe) private var sleepObserver: NSObjectProtocol?
    nonisolated(unsafe) private var lockObserver: NSObjectProtocol?

    public init() {
        refreshAuthStatus()
        sleepObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.screensDidSleepNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.clearCachedEvents() }
        }
        lockObserver = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.apple.screenIsLocked"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.clearCachedEvents() }
        }
    }

    deinit {
        if let sleepObserver { NSWorkspace.shared.notificationCenter.removeObserver(sleepObserver) }
        if let lockObserver { DistributedNotificationCenter.default().removeObserver(lockObserver) }
    }

    public func clearCachedEvents() {
        todayEvents = []
    }

    public func refreshAuthStatus() {
        let status = EKEventStore.authorizationStatus(for: .event)
        if #available(macOS 14.0, *) {
            switch status {
            case .fullAccess, .writeOnly:
                authStatus = (status == .fullAccess) ? .authorized : .denied
            case .notDetermined:
                authStatus = .notDetermined
            case .denied, .restricted:
                authStatus = .denied
            @unknown default:
                authStatus = .denied
            }
        } else {
            switch status {
            case .authorized:
                authStatus = .authorized
            case .notDetermined:
                authStatus = .notDetermined
            case .denied, .restricted:
                authStatus = .denied
            default:
                authStatus = .denied
            }
        }
    }

    public func requestAccess() async -> Bool {
        let store = ensureStore()
        let granted: Bool
        if #available(macOS 14.0, *) {
            granted = (try? await store.requestFullAccessToEvents()) ?? false
        } else {
            granted = await withCheckedContinuation { continuation in
                store.requestAccess(to: .event) { ok, _ in
                    continuation.resume(returning: ok)
                }
            }
        }
        refreshAuthStatus()
        return granted
    }

    public func fetchTodayEvents(config: DockCalendarWidgetConfig) {
        refreshAuthStatus()
        guard config.isEnabled, authStatus == .authorized else {
            todayEvents = []
            return
        }
        let store = ensureStore()
        let now = Date()
        let calendar = Calendar.current
        guard let endOfDay = calendar.date(bySettingHour: 23, minute: 59, second: 59, of: now) else {
            todayEvents = []
            return
        }
        let start = config.showAllDayEvents ? calendar.startOfDay(for: now) : now
        let predicate = store.predicateForEvents(withStart: start, end: endOfDay, calendars: nil)
        let raw = store.events(matching: predicate)

        let filtered = raw.filter { ev in
            if ev.isAllDay { return config.showAllDayEvents }
            return ev.endDate >= now
        }
        .sorted { lhs, rhs in
            if lhs.isAllDay != rhs.isAllDay { return lhs.isAllDay }
            return lhs.startDate < rhs.startDate
        }
        .prefix(max(1, min(config.maxEvents, DockCalendarWidgetConfig.maxEventsAllowed)))

        todayEvents = filtered.map { ev in
            let texts = [ev.location ?? "", ev.notes ?? "", ev.url?.absoluteString ?? ""]
            let meetingURL = config.showJoinMeetingButton
                ? DockPreviewGeometryEngine.extractAllowedMeetingURL(from: texts)
                : nil
            let trimmedLocation = ev.location?.trimmingCharacters(in: .whitespacesAndNewlines)
            return DockCalendarAgendaEvent(
                id: ev.eventIdentifier ?? UUID().uuidString,
                title: ev.title ?? "",
                startDate: ev.startDate,
                endDate: ev.endDate,
                isAllDay: ev.isAllDay,
                calendarHex: Self.hexString(from: ev.calendar.cgColor),
                location: (trimmedLocation?.isEmpty == false) ? trimmedLocation : nil,
                meetingURL: meetingURL
            )
        }
    }

    private func ensureStore() -> EKEventStore {
        if let eventStore { return eventStore }
        let store = EKEventStore()
        self.eventStore = store
        return store
    }

    private static func hexString(from cgColor: CGColor?) -> String {
        guard let cgColor,
              let rgb = cgColor.converted(to: CGColorSpace(name: CGColorSpace.sRGB)!, intent: .defaultIntent, options: nil),
              let comps = rgb.components, comps.count >= 3 else {
            return "#7C5CFF"
        }
        let r = Int((min(max(comps[0], 0), 1) * 255).rounded())
        let g = Int((min(max(comps[1], 0), 1) * 255).rounded())
        let b = Int((min(max(comps[2], 0), 1) * 255).rounded())
        return String(format: "#%02X%02X%02X", r, g, b)
    }
}
