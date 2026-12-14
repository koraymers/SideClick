import Darwin
import Foundation

/// Son İndirilenler (Downloads) klasörü erişim durumu.
public enum DownloadsAccessStatus: Equatable, Sendable {
    case inactive
    case active
    case permissionDenied
    case directoryMissing
}

/// `~/Downloads` içindeki tek bir son indirilen dosya/klasör öğesi.
public struct RecentDownloadEntry: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let url: URL
    public let displayName: String
    public let isDirectory: Bool
    public let modifiedAt: Date
    public let fileSizeBytes: Int64

    public init(
        id: UUID = UUID(),
        url: URL,
        displayName: String,
        isDirectory: Bool,
        modifiedAt: Date,
        fileSizeBytes: Int64 = 0
    ) {
        self.id = id
        self.url = url
        self.displayName = displayName
        self.isDirectory = isDirectory
        self.modifiedAt = modifiedAt
        self.fileSizeBytes = fileSizeBytes
    }
}

/// `~/Downloads` klasöründeki son N dosyayı `DispatchSourceFileSystemObject` ile düşük kaynak tüketimiyle izleyen servis.
/// Yalnızca kullanıcı özelliği açtığında (`startWatching()`) devreye girer; kapalıyken klasöre hiç dokunmaz.
public final class DownloadsWatcher: @unchecked Sendable {
    /// Tamamlanmamış geçici tarayıcı indirme uzantıları.
    public static let ignoredExtensions: Set<String> = [
        "crdownload",
        "download",
        "part",
        "tmp"
    ]

    private let lock = NSLock()
    private let directoryURL: URL
    private var maxItemsStorage: Int
    private var entriesStorage: [RecentDownloadEntry] = []
    private var statusStorage: DownloadsAccessStatus = .inactive
    private var directoryFD: Int32 = -1
    private var fsSource: DispatchSourceFileSystemObject?
    private var debounceWorkItem: DispatchWorkItem?
    private let watchQueue = DispatchQueue(label: "com.sideclick.downloads-watcher", qos: .utility)

    public var onUpdate: (@Sendable ([RecentDownloadEntry], DownloadsAccessStatus) -> Void)?

    public init(
        directoryURL: URL? = nil,
        maxItems: Int = AppWheelDynamicModesConfig.defaultMaxItems
    ) {
        if let directoryURL {
            self.directoryURL = directoryURL
        } else {
            self.directoryURL = FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Downloads", isDirectory: true)
        }
        self.maxItemsStorage = min(max(maxItems, AppWheelDynamicModesConfig.minItems), AppWheelDynamicModesConfig.maxItems)
    }

    deinit {
        stopWatching()
    }

    public var entries: [RecentDownloadEntry] {
        lock.lock()
        let copy = entriesStorage
        lock.unlock()
        return copy
    }

    public var status: DownloadsAccessStatus {
        lock.lock()
        let current = statusStorage
        lock.unlock()
        return current
    }

    public var maxItems: Int {
        get {
            lock.lock()
            let val = maxItemsStorage
            lock.unlock()
            return val
        }
        set {
            let clamped = min(max(newValue, AppWheelDynamicModesConfig.minItems), AppWheelDynamicModesConfig.maxItems)
            lock.lock()
            let wasActive = (statusStorage == .active)
            maxItemsStorage = clamped
            lock.unlock()
            if wasActive {
                _ = refreshNow()
            }
        }
    }

    /// Klasörü izlemeye başlar ve ilk taramayı gerçekleştirir. İzin reddedilirse `.permissionDenied` döner.
    @discardableResult
    public func startWatching() -> DownloadsAccessStatus {
        let scanResult = refreshNow()
        guard scanResult == .active else {
            stopFileDescriptorOnly()
            return scanResult
        }

        lock.lock()
        if fsSource != nil {
            lock.unlock()
            return .active
        }
        let fd = Darwin.open(directoryURL.path, O_EVTONLY)
        guard fd >= 0 else {
            let err = errno
            let denied = (err == EACCES || err == EPERM)
            let newStatus: DownloadsAccessStatus = denied ? .permissionDenied : .directoryMissing
            statusStorage = newStatus
            entriesStorage = []
            lock.unlock()
            notify([], newStatus)
            return newStatus
        }

        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .rename, .delete, .extend],
            queue: watchQueue
        )
        source.setEventHandler { [weak self] in
            self?.scheduleDebouncedRefresh()
        }
        source.setCancelHandler {
            Darwin.close(fd)
        }
        directoryFD = fd
        fsSource = source
        lock.unlock()

        source.resume()
        return .active
    }

    public func stopWatching() {
        stopFileDescriptorOnly()
        lock.lock()
        entriesStorage = []
        statusStorage = .inactive
        lock.unlock()
    }

    /// Klasörü anında yeniden tarar ve en yeni `maxItems` öğeyi tarih sırasına göre günceller.
    @discardableResult
    public func refreshNow() -> DownloadsAccessStatus {
        lock.lock()
        let limit = maxItemsStorage
        lock.unlock()

        let (scannedEntries, newStatus) = Self.scanDirectory(directoryURL, maxItems: limit)
        lock.lock()
        entriesStorage = scannedEntries
        statusStorage = newStatus
        lock.unlock()

        notify(scannedEntries, newStatus)
        return newStatus
    }

    /// Saf dizin tarayıcı (birim testlerinde doğrudan da çağrılabilir).
    public static func scanDirectory(
        _ directoryURL: URL,
        maxItems: Int
    ) -> ([RecentDownloadEntry], DownloadsAccessStatus) {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: directoryURL.path, isDirectory: &isDir), isDir.boolValue else {
            return ([], .directoryMissing)
        }

        let keys: [URLResourceKey] = [
            .isDirectoryKey,
            .isRegularFileKey,
            .isPackageKey,
            .isHiddenKey,
            .addedToDirectoryDateKey,
            .contentModificationDateKey,
            .fileSizeKey
        ]

        let urls: [URL]
        do {
            urls = try fm.contentsOfDirectory(
                at: directoryURL,
                includingPropertiesForKeys: keys,
                options: [.skipsHiddenFiles]
            )
        } catch let error as NSError {
            if error.domain == NSCocoaErrorDomain &&
                (error.code == NSFileReadNoPermissionError || error.code == NSFileLockingError) {
                return ([], .permissionDenied)
            }
            if error.domain == NSPOSIXErrorDomain &&
                (error.code == Int(EACCES) || error.code == Int(EPERM)) {
                return ([], .permissionDenied)
            }
            return ([], .permissionDenied)
        }

        var items: [(url: URL, name: String, isDir: Bool, sortDate: Date, size: Int64)] = []
        items.reserveCapacity(urls.count)

        for url in urls {
            let fileName = url.lastPathComponent
            if fileName.hasPrefix(".") || fileName == ".localized" {
                continue
            }
            let ext = url.pathExtension.lowercased()
            if ignoredExtensions.contains(ext) {
                continue
            }
            guard let values = try? url.resourceValues(forKeys: Set(keys)) else {
                continue
            }
            if values.isHidden == true {
                continue
            }
            let isPackage = values.isPackage ?? false
            let isDirectory = (values.isDirectory ?? false) && !isPackage
            let isRegular = (values.isRegularFile ?? false) || isPackage
            guard isDirectory || isRegular else {
                continue
            }

            let date = values.addedToDirectoryDate ?? values.contentModificationDate ?? .distantPast
            let size = Int64(values.fileSize ?? 0)
            items.append((url: url, name: fileName, isDir: isDirectory, sortDate: date, size: size))
        }

        items.sort { lhs, rhs in
            if lhs.sortDate != rhs.sortDate {
                return lhs.sortDate > rhs.sortDate
            }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }

        let clampedLimit = max(1, maxItems)
        let selected = items.prefix(clampedLimit).map { item in
            RecentDownloadEntry(
                url: item.url,
                displayName: item.name,
                isDirectory: item.isDir,
                modifiedAt: item.sortDate,
                fileSizeBytes: item.size
            )
        }
        return (selected, .active)
    }

    private func scheduleDebouncedRefresh() {
        lock.lock()
        debounceWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            _ = self?.refreshNow()
        }
        debounceWorkItem = work
        lock.unlock()
        watchQueue.asyncAfter(deadline: .now() + .milliseconds(200), execute: work)
    }

    private func stopFileDescriptorOnly() {
        lock.lock()
        debounceWorkItem?.cancel()
        debounceWorkItem = nil
        let source = fsSource
        fsSource = nil
        directoryFD = -1
        lock.unlock()
        source?.cancel()
    }

    private func notify(_ entries: [RecentDownloadEntry], _ status: DownloadsAccessStatus) {
        if let callback = onUpdate {
            DispatchQueue.main.async {
                callback(entries, status)
            }
        }
    }
}
