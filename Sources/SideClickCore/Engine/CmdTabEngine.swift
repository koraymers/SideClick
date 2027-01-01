import CoreGraphics
import Foundation

/// Pure, sendable snapshot of a single window or windowless running app for the Cmd+Tab switcher.
public struct CmdTabWindowItem: Identifiable, Equatable, Sendable {
    public let id: String
    public let windowID: CGWindowID
    public let ownerPID: pid_t
    public let bundleIdentifier: String
    public let appName: String
    public let title: String
    public let bounds: CGRect
    public let spaceNumber: Int?
    public let spaceID: UInt64?
    public let screenID: CGDirectDisplayID?
    public let isMinimized: Bool
    public let isHidden: Bool
    public let isFullscreen: Bool
    public let isWindowlessApp: Bool
    public let lastFocusedRank: Int
    public let creationOrder: Int

    public init(
        id: String? = nil,
        windowID: CGWindowID,
        ownerPID: pid_t,
        bundleIdentifier: String,
        appName: String,
        title: String,
        bounds: CGRect = .zero,
        spaceNumber: Int? = nil,
        spaceID: UInt64? = nil,
        screenID: CGDirectDisplayID? = nil,
        isMinimized: Bool = false,
        isHidden: Bool = false,
        isFullscreen: Bool = false,
        isWindowlessApp: Bool = false,
        lastFocusedRank: Int = 0,
        creationOrder: Int = 0
    ) {
        self.id = id ?? (isWindowlessApp ? "app:\(ownerPID):\(bundleIdentifier)" : "win:\(ownerPID):\(windowID)")
        self.windowID = windowID
        self.ownerPID = ownerPID
        self.bundleIdentifier = bundleIdentifier
        self.appName = appName
        self.title = title
        self.bounds = bounds
        self.spaceNumber = spaceNumber
        self.spaceID = spaceID
        self.screenID = screenID
        self.isMinimized = isMinimized
        self.isHidden = isHidden
        self.isFullscreen = isFullscreen
        self.isWindowlessApp = isWindowlessApp
        self.lastFocusedRank = lastFocusedRank
        self.creationOrder = creationOrder
    }

    public func formattedTitle(mode: CmdTabTitleDisplay) -> String {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedApp = appName.trimmingCharacters(in: .whitespacesAndNewlines)
        switch mode {
        case .windowTitle:
            return trimmedTitle.isEmpty ? trimmedApp : trimmedTitle
        case .appName:
            return trimmedApp.isEmpty ? trimmedTitle : trimmedApp
        case .appAndWindowTitle:
            if trimmedTitle.isEmpty || trimmedTitle.caseInsensitiveCompare(trimmedApp) == .orderedSame {
                return trimmedApp
            }
            if trimmedApp.isEmpty {
                return trimmedTitle
            }
            return "\(trimmedApp) — \(trimmedTitle)"
        }
    }
}

/// Pure, deterministic filtering, grouping, sorting, and search engine for Cmd+Tab.
public enum CmdTabWindowFilterEngine: Sendable {
    public static func shouldIgnoreTrigger(
        frontmostBundleID: String?,
        isFrontmostFullscreen: Bool,
        exceptions: [CmdTabAppException]
    ) -> Bool {
        guard let bundle = frontmostBundleID?.trimmingCharacters(in: .whitespacesAndNewlines),
              !bundle.isEmpty else {
            return false
        }
        guard let match = exceptions.first(where: {
            $0.bundleIdentifier.caseInsensitiveCompare(bundle) == .orderedSame
        }) else {
            return false
        }
        switch match.ignoreShortcutPolicy {
        case .never:
            return false
        case .always:
            return true
        case .whenFullscreen:
            return isFrontmostFullscreen
        }
    }

    public static func matchesSearch(item: CmdTabWindowItem, query: String) -> (matched: Bool, score: Int) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return (true, 0)
        }
        let needle = foldForSearch(trimmed)
        let appHay = foldForSearch(item.appName)
        let titleHay = foldForSearch(item.title)

        // Exact prefix or substring matches rank highest
        if appHay.hasPrefix(needle) {
            return (true, 1000 - appHay.count)
        }
        if titleHay.hasPrefix(needle) {
            return (true, 900 - titleHay.count)
        }
        if appHay.contains(needle) {
            return (true, 800 - appHay.count)
        }
        if titleHay.contains(needle) {
            return (true, 700 - titleHay.count)
        }

        // Turkish-safe localizedStandardContains fallback
        if item.appName.localizedStandardContains(trimmed) {
            return (true, 760)
        }
        if item.title.localizedStandardContains(trimmed) {
            return (true, 660)
        }

        // Ordered subsequence fuzzy match across combined label
        let combined = "\(appHay) \(titleHay)"
        if let gapPenalty = subsequencePenalty(needle: needle, haystack: combined) {
            return (true, max(100, 500 - gapPenalty))
        }
        return (false, 0)
    }

    public static func filterAndSort(
        windows: [CmdTabWindowItem],
        slot: CmdTabShortcutSlot,
        activeBundleID: String?,
        activeSpaceID: UInt64?,
        activeScreenID: CGDirectDisplayID?,
        exceptions: [CmdTabAppException],
        searchQuery: String = ""
    ) -> [CmdTabWindowItem] {
        // Build exception lookup by lowercased bundle ID
        var exceptionMap: [String: CmdTabAppException] = [:]
        exceptionMap.reserveCapacity(exceptions.count)
        for ex in exceptions {
            exceptionMap[ex.bundleIdentifier.lowercased()] = ex
        }

        // Determine which apps have at least one non-windowless window
        var appsWithOpenWindows = Set<String>()
        for item in windows where !item.isWindowlessApp {
            appsWithOpenWindows.insert(item.bundleIdentifier.lowercased())
        }

        var regularBucket: [CmdTabWindowItem] = []
        var endBucket: [CmdTabWindowItem] = []

        for item in windows {
            let bundleKey = item.bundleIdentifier.lowercased()

            // 1. Per-app hide exception
            if let ex = exceptionMap[bundleKey] {
                switch ex.hidePolicy {
                case .always:
                    continue
                case .whenNoOpenWindow:
                    if item.isWindowlessApp || !appsWithOpenWindows.contains(bundleKey) {
                        continue
                    }
                case .never:
                    break
                }
            }

            // 2. Apps filter
            switch slot.appsToShow {
            case .all:
                break
            case .active:
                guard let active = activeBundleID,
                      bundleKey == active.lowercased() else { continue }
            case .nonActive:
                if let active = activeBundleID,
                   bundleKey == active.lowercased() { continue }
            }

            // 3. Spaces filter (windowless apps have no space; keep them if showWindowless allows)
            if slot.spacesToShow == .active, let activeSpaceID, !item.isWindowlessApp {
                if let itemSpace = item.spaceID, itemSpace != activeSpaceID {
                    continue
                }
            }

            // 4. Screens filter
            if slot.screensToShow == .active, let activeScreenID, !item.isWindowlessApp {
                if let itemScreen = item.screenID, itemScreen != activeScreenID {
                    continue
                }
            }

            // 5. State visibility rules (hide / show / showAtEnd)
            var sendToEnd = false
            if item.isWindowlessApp {
                switch slot.showWindowlessApps {
                case .hide: continue
                case .showAtEnd: sendToEnd = true
                case .show: break
                }
            }
            if item.isMinimized {
                switch slot.showMinimized {
                case .hide: continue
                case .showAtEnd: sendToEnd = true
                case .show: break
                }
            }
            if item.isHidden {
                switch slot.showHidden {
                case .hide: continue
                case .showAtEnd: sendToEnd = true
                case .show: break
                }
            }
            if item.isFullscreen {
                switch slot.showFullscreen {
                case .hide: continue
                case .showAtEnd: sendToEnd = true
                case .show: break
                }
            }

            if sendToEnd {
                endBucket.append(item)
            } else {
                regularBucket.append(item)
            }
        }

        // 6. Sort both buckets independently according to slot.windowOrder
        sortBucket(&regularBucket, by: slot.windowOrder)
        sortBucket(&endBucket, by: slot.windowOrder)

        var combined = regularBucket + endBucket

        // 7. Grouping: one entry per app (preserving highest-priority window)
        if slot.groupByApp == .onePerApp {
            var seenApps = Set<String>()
            combined = combined.filter { item in
                seenApps.insert(item.bundleIdentifier.lowercased()).inserted
            }
        }

        // 8. Live search ranking
        let trimmedQuery = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedQuery.isEmpty {
            var scored: [(item: CmdTabWindowItem, score: Int, originalIndex: Int)] = []
            scored.reserveCapacity(combined.count)
            for (idx, item) in combined.enumerated() {
                let result = matchesSearch(item: item, query: trimmedQuery)
                if result.matched {
                    scored.append((item, result.score, idx))
                }
            }
            scored.sort { lhs, rhs in
                if lhs.score != rhs.score { return lhs.score > rhs.score }
                return lhs.originalIndex < rhs.originalIndex
            }
            combined = scored.map(\.item)
        }

        return combined
    }

    private static func sortBucket(_ items: inout [CmdTabWindowItem], by order: CmdTabWindowOrder) {
        switch order {
        case .recentlyFocused:
            items.sort { lhs, rhs in
                if lhs.lastFocusedRank != rhs.lastFocusedRank {
                    return lhs.lastFocusedRank < rhs.lastFocusedRank
                }
                return lhs.creationOrder < rhs.creationOrder
            }
        case .alphabetical:
            items.sort { lhs, rhs in
                let appCmp = lhs.appName.localizedStandardCompare(rhs.appName)
                if appCmp != .orderedSame { return appCmp == .orderedAscending }
                let titleCmp = lhs.title.localizedStandardCompare(rhs.title)
                if titleCmp != .orderedSame { return titleCmp == .orderedAscending }
                return lhs.windowID < rhs.windowID
            }
        case .creation:
            items.sort { lhs, rhs in
                if lhs.creationOrder != rhs.creationOrder {
                    return lhs.creationOrder < rhs.creationOrder
                }
                return lhs.windowID < rhs.windowID
            }
        case .space:
            items.sort { lhs, rhs in
                let ls = lhs.spaceNumber ?? Int.max
                let rs = rhs.spaceNumber ?? Int.max
                if ls != rs { return ls < rs }
                if lhs.lastFocusedRank != rhs.lastFocusedRank {
                    return lhs.lastFocusedRank < rhs.lastFocusedRank
                }
                return lhs.windowID < rhs.windowID
            }
        }
    }

    private static func foldForSearch(_ input: String) -> String {
        input
            .replacingOccurrences(of: "İ", with: "i")
            .replacingOccurrences(of: "I", with: "i")
            .replacingOccurrences(of: "ı", with: "i")
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .lowercased()
    }

    private static func subsequencePenalty(needle: String, haystack: String) -> Int? {
        guard !needle.isEmpty else { return 0 }
        var searchStart = haystack.startIndex
        var totalGap = 0
        var lastMatchPos = haystack.startIndex
        var first = true

        for ch in needle {
            guard let found = haystack[searchStart...].firstIndex(of: ch) else {
                return nil
            }
            if !first {
                totalGap += haystack.distance(from: lastMatchPos, to: found)
            }
            first = false
            lastMatchPos = found
            searchStart = haystack.index(after: found)
        }
        return totalGap
    }
}

/// Pure session state machine controlling active Cmd+Tab cycling, grid navigation, search, and dismissal.
public struct CmdTabSessionStateMachine: Equatable, Sendable {
    public private(set) var isActive: Bool = false
    public private(set) var isVisible: Bool = false
    public private(set) var activeSlot: CmdTabShortcutSlot?
    public private(set) var allItems: [CmdTabWindowItem] = []
    public private(set) var filteredItems: [CmdTabWindowItem] = []
    public private(set) var selectedIndex: Int = 0
    public private(set) var isSearching: Bool = false
    public private(set) var searchQuery: String = ""

    public init() {}

    public var selectedItem: CmdTabWindowItem? {
        guard !filteredItems.isEmpty, filteredItems.indices.contains(selectedIndex) else {
            return nil
        }
        return filteredItems[selectedIndex]
    }

    public mutating func begin(
        slot: CmdTabShortcutSlot,
        items: [CmdTabWindowItem],
        initialReverse: Bool = false
    ) {
        self.isActive = true
        self.isVisible = false
        self.activeSlot = slot
        self.allItems = items
        self.filteredItems = items
        self.isSearching = false
        self.searchQuery = ""

        if items.isEmpty {
            self.selectedIndex = 0
        } else if initialReverse {
            self.selectedIndex = items.count - 1
        } else if items.count > 1 {
            self.selectedIndex = 1
        } else {
            self.selectedIndex = 0
        }
    }

    public mutating func markVisible() {
        if isActive {
            isVisible = true
        }
    }

    public mutating func cycle(delta: Int) {
        guard !filteredItems.isEmpty else {
            selectedIndex = 0
            return
        }
        let count = filteredItems.count
        selectedIndex = ((selectedIndex + delta) % count + count) % count
    }

    public mutating func moveGrid(dx: Int, dy: Int, columns: Int) {
        guard !filteredItems.isEmpty else {
            selectedIndex = 0
            return
        }
        let cols = max(1, columns)
        if dy == 0 {
            cycle(delta: dx)
            return
        }
        let row = selectedIndex / cols
        let col = selectedIndex % cols
        let totalRows = (filteredItems.count + cols - 1) / cols
        let targetRow = ((row + dy) % totalRows + totalRows) % totalRows
        let candidate = targetRow * cols + col
        if candidate < filteredItems.count {
            selectedIndex = candidate
        } else {
            selectedIndex = filteredItems.count - 1
        }
    }

    public mutating func select(index: Int) {
        guard !filteredItems.isEmpty else {
            selectedIndex = 0
            return
        }
        selectedIndex = min(max(0, index), filteredItems.count - 1)
    }

    public mutating func setSearching(_ searching: Bool) {
        isSearching = searching
        if !searching && !searchQuery.isEmpty {
            searchQuery = ""
            filteredItems = allItems
            selectedIndex = filteredItems.isEmpty ? 0 : min(selectedIndex, filteredItems.count - 1)
        }
    }

    public mutating func updateSearch(_ query: String) {
        searchQuery = query
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            filteredItems = allItems
        } else {
            var scored: [(item: CmdTabWindowItem, score: Int, idx: Int)] = []
            for (idx, item) in allItems.enumerated() {
                let res = CmdTabWindowFilterEngine.matchesSearch(item: item, query: trimmed)
                if res.matched {
                    scored.append((item, res.score, idx))
                }
            }
            scored.sort {
                if $0.score != $1.score { return $0.score > $1.score }
                return $0.idx < $1.idx
            }
            filteredItems = scored.map(\.item)
        }
        selectedIndex = 0
    }

    public mutating func removeItem(id: String) {
        allItems.removeAll { $0.id == id }
        filteredItems.removeAll { $0.id == id }
        if filteredItems.isEmpty {
            selectedIndex = 0
        } else if selectedIndex >= filteredItems.count {
            selectedIndex = filteredItems.count - 1
        }
    }

    public mutating func updateItem(_ updated: CmdTabWindowItem) {
        if let idx = allItems.firstIndex(where: { $0.id == updated.id }) {
            allItems[idx] = updated
        }
        if let idx = filteredItems.firstIndex(where: { $0.id == updated.id }) {
            filteredItems[idx] = updated
        }
    }

    public mutating func confirmSelection() -> CmdTabWindowItem? {
        let picked = selectedItem
        cancel()
        return picked
    }

    public mutating func cancel() {
        isActive = false
        isVisible = false
        activeSlot = nil
        allItems.removeAll()
        filteredItems.removeAll()
        selectedIndex = 0
        isSearching = false
        searchQuery = ""
    }
}

/// Pure prioritization helper that orders thumbnail captures so the selected and visible windows
/// appear first while windowless, zero-ID, duplicate, and already-cached entries are skipped.
public enum CmdTabThumbnailCapturePlanner: Sendable {
    public static func prioritizedWindowIDs(
        items: [CmdTabWindowItem],
        selectedIndex: Int,
        cachedWindowIDs: Set<CGWindowID> = []
    ) -> [CGWindowID] {
        var seen = Set<CGWindowID>()
        var prioritized: [CGWindowID] = []
        prioritized.reserveCapacity(items.count)

        func appendIfEligible(_ item: CmdTabWindowItem) {
            guard !item.isWindowlessApp,
                  item.windowID != 0,
                  !cachedWindowIDs.contains(item.windowID),
                  seen.insert(item.windowID).inserted else {
                return
            }
            prioritized.append(item.windowID)
        }

        if items.indices.contains(selectedIndex) {
            appendIfEligible(items[selectedIndex])
        }
        for item in items where !item.isMinimized && !item.isHidden {
            appendIfEligible(item)
        }
        for item in items where item.isMinimized || item.isHidden {
            appendIfEligible(item)
        }
        return prioritized
    }
}
