import CoreGraphics
import Foundation

/// Reference to an optional background browser tab returned by `CmdTabBrowserTabsService`.
public struct CmdTabBrowserTabRef: Codable, Equatable, Hashable, Sendable {
    public let pid: pid_t
    public let bundleIdentifier: String
    public let windowID: Int
    public let tabIndex: Int
    public let url: String
    public let host: String

    public init(
        pid: pid_t,
        bundleIdentifier: String,
        windowID: Int,
        tabIndex: Int,
        url: String,
        host: String
    ) {
        self.pid = pid
        self.bundleIdentifier = bundleIdentifier
        self.windowID = windowID
        self.tabIndex = tabIndex
        self.url = url
        self.host = host
    }
}

/// Pure, sendable snapshot of a single window, windowless running app, or background browser tab for Cmd+Tab.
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
    public let bundlePath: String?
    public let dockBadge: String?
    public let browserTab: CmdTabBrowserTabRef?

    public var isBrowserTab: Bool { browserTab != nil }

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
        creationOrder: Int = 0,
        bundlePath: String? = nil,
        dockBadge: String? = nil,
        browserTab: CmdTabBrowserTabRef? = nil
    ) {
        if let id {
            self.id = id
        } else if let browserTab {
            self.id = "tab:\(browserTab.pid):\(browserTab.windowID):\(browserTab.tabIndex)"
        } else {
            self.id = isWindowlessApp ? "app:\(ownerPID):\(bundleIdentifier)" : "win:\(ownerPID):\(windowID)"
        }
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
        self.bundlePath = bundlePath
        self.dockBadge = dockBadge
        self.browserTab = browserTab
    }

    public func withDockBadge(_ badge: String?) -> CmdTabWindowItem {
        CmdTabWindowItem(
            id: id,
            windowID: windowID,
            ownerPID: ownerPID,
            bundleIdentifier: bundleIdentifier,
            appName: appName,
            title: title,
            bounds: bounds,
            spaceNumber: spaceNumber,
            spaceID: spaceID,
            screenID: screenID,
            isMinimized: isMinimized,
            isHidden: isHidden,
            isFullscreen: isFullscreen,
            isWindowlessApp: isWindowlessApp,
            lastFocusedRank: lastFocusedRank,
            creationOrder: creationOrder,
            bundlePath: bundlePath,
            dockBadge: badge,
            browserTab: browserTab
        )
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

        // Initials match (e.g. "vsc" matches "Visual Studio Code")
        let combined = "\(appHay) \(titleHay)"
        let appInitials = wordInitials(appHay)
        if !appInitials.isEmpty && appInitials.hasPrefix(needle) {
            return (true, 720 - appInitials.count)
        }
        let allInitials = wordInitials(combined)
        if !allInitials.isEmpty && allInitials.contains(needle) {
            return (true, 620)
        }

        // Multi-word token match (every whitespace-separated token must match app name or title)
        let tokens = needle.split(whereSeparator: \.isWhitespace).map(String.init)
        if tokens.count > 1 && tokens.allSatisfy({ tok in combined.contains(tok) }) {
            return (true, 640 - tokens.count * 5)
        }

        // Pinyin / CJK transliteration matching (e.g. "wx" / "weixin" -> "微信", "xmgl" -> "项目管理")
        if isLatinSearchQuery(needle) {
            let appPinyin = latinTransliteration(for: item.appName)
            let titlePinyin = latinTransliteration(for: item.title)

            if let appPinyin {
                let compact = appPinyin.replacingOccurrences(of: " ", with: "")
                let initials = wordInitials(appPinyin)
                if compact.hasPrefix(needle) || appPinyin.hasPrefix(needle) {
                    return (true, 745 - compact.count)
                }
                if initials.hasPrefix(needle) {
                    return (true, 715 - initials.count)
                }
                if compact.contains(needle) || appPinyin.contains(needle) {
                    return (true, 695 - compact.count)
                }
            }
            if let titlePinyin {
                let compact = titlePinyin.replacingOccurrences(of: " ", with: "")
                let initials = wordInitials(titlePinyin)
                if compact.hasPrefix(needle) || titlePinyin.hasPrefix(needle) {
                    return (true, 685 - compact.count)
                }
                if initials.hasPrefix(needle) {
                    return (true, 655 - initials.count)
                }
                if compact.contains(needle) || titlePinyin.contains(needle) {
                    return (true, 635 - compact.count)
                }
            }
            if appPinyin != nil || titlePinyin != nil {
                let pinyinCombined = "\(appPinyin ?? appHay) \(titlePinyin ?? titleHay)"
                let pinyinInitials = wordInitials(pinyinCombined)
                if !pinyinInitials.isEmpty && pinyinInitials.contains(needle) {
                    return (true, 610)
                }
                if tokens.count > 1 && tokens.allSatisfy({ tok in pinyinCombined.contains(tok) || pinyinCombined.replacingOccurrences(of: " ", with: "").contains(tok) }) {
                    return (true, 625 - tokens.count * 5)
                }
            }
        }

        // Ordered subsequence fuzzy match across combined label
        if let gapPenalty = subsequencePenalty(needle: needle, haystack: combined) {
            return (true, max(100, 500 - gapPenalty))
        }
        return (false, 0)
    }

    /// Pure filter deciding whether an Accessibility window should be excluded as an auxiliary
    /// overlay bar or child dialog (e.g. Chrome's Find-in-Page `⌘F` bar).
    public static func shouldExcludeAuxiliaryWindow(
        subrole: String?,
        bounds: CGRect,
        hasParentWindow: Bool,
        hasMinimizeButton: Bool,
        parentWindowFrames: [CGRect],
        isMinimized: Bool
    ) -> Bool {
        if isMinimized { return false }
        if bounds.width < 100 || bounds.height < 80 {
            return true
        }
        if subrole == "AXDialog" {
            if hasParentWindow { return true }
            if bounds.width < 200 || bounds.height < 120 { return true }
            if !hasMinimizeButton {
                let dialogArea = bounds.width * bounds.height
                if dialogArea > 0 {
                    for parent in parentWindowFrames {
                        let parentArea = parent.width * parent.height
                        guard parentArea > 0 else { continue }
                        let inter = bounds.intersection(parent)
                        guard !inter.isNull, !inter.isEmpty else { continue }
                        let interArea = inter.width * inter.height
                        if interArea >= 0.80 * dialogArea && dialogArea < 0.70 * parentArea {
                            return true
                        }
                    }
                }
            }
        }
        return false
    }

    private static func wordInitials(_ text: String) -> String {
        String(
            text.split(whereSeparator: { !$0.isLetter && !$0.isNumber })
                .compactMap(\.first)
        )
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

    private static func isLatinSearchQuery(_ query: String) -> Bool {
        query.unicodeScalars.contains { $0.isASCII && CharacterSet.letters.contains($0) }
    }

    private static func containsCJK(_ text: String) -> Bool {
        text.unicodeScalars.contains { scalar in
            let v = scalar.value
            return (v >= 0x4E00 && v <= 0x9FFF)
                || (v >= 0x3400 && v <= 0x4DBF)
                || (v >= 0xF900 && v <= 0xFAFF)
                || (v >= 0x3040 && v <= 0x30FF)
                || (v >= 0xAC00 && v <= 0xD7AF)
        }
    }

    private static func latinTransliteration(for text: String) -> String? {
        guard containsCJK(text) else { return nil }
        let mutable = NSMutableString(string: text)
        guard CFStringTransform(mutable, nil, kCFStringTransformToLatin, false) else {
            return nil
        }
        CFStringTransform(mutable, nil, kCFStringTransformStripDiacritics, false)
        let collapsed = (mutable as String)
            .lowercased()
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .joined(separator: " ")
        return collapsed.isEmpty ? nil : collapsed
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

    public mutating func appendSupplementalItems(_ extra: [CmdTabWindowItem]) {
        guard !extra.isEmpty else { return }
        let existingIDs = Set(allItems.map(\.id))
        let fresh = extra.filter { !existingIDs.contains($0.id) }
        guard !fresh.isEmpty else { return }
        let previouslySelectedID = selectedItem?.id
        allItems.append(contentsOf: fresh)
        if isSearching {
            updateSearch(searchQuery)
            if let prev = previouslySelectedID,
               let match = filteredItems.firstIndex(where: { $0.id == prev }) {
                selectedIndex = match
            }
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

    /// Scopes thumbnail captures by layout:
    /// - `.list`: selected window plus `listNeighborRadius` immediate neighbors (wrapped modulo count).
    /// - `.titles` / `.appIcons`: none (no thumbnails displayed).
    /// - `.thumbnails` / `.stage`: full prioritized capture list.
    public static func scopedWindowIDs(
        items: [CmdTabWindowItem],
        selectedIndex: Int,
        style: CmdTabAppearanceStyle,
        cachedWindowIDs: Set<CGWindowID> = [],
        listNeighborRadius: Int = 2
    ) -> [CGWindowID] {
        guard !items.isEmpty else { return [] }
        switch style {
        case .titles, .appIcons:
            return []
        case .thumbnails, .stage:
            return prioritizedWindowIDs(items: items, selectedIndex: selectedIndex, cachedWindowIDs: cachedWindowIDs)
        case .list:
            let count = items.count
            let base = ((selectedIndex % count) + count) % count
            var indices: [Int] = [base]
            let radius = max(0, listNeighborRadius)
            if radius > 0 {
                for step in 1...radius {
                    indices.append((base + step) % count)
                    indices.append(((base - step) % count + count) % count)
                }
            }
            var seen = Set<CGWindowID>()
            var result: [CGWindowID] = []
            for idx in indices {
                let item = items[idx]
                guard !item.isWindowlessApp,
                      !item.isBrowserTab,
                      item.windowID != 0,
                      !cachedWindowIDs.contains(item.windowID),
                      seen.insert(item.windowID).inserted else {
                    continue
                }
                result.append(item.windowID)
            }
            return result
        }
    }
}

/// Pure balanced-row Deck layout result with 2D keyboard navigation across uneven rows.
public struct CmdTabDeckLayout: Equatable, Sendable {
    public let frames: [CGRect]
    public let rows: [Range<Int>]
    public let contentSize: CGSize
    public let viewportHeight: CGFloat
    public let thumbnailHeight: CGFloat
    public let iconSize: CGFloat
    public let titleSize: CGFloat

    public init(
        frames: [CGRect],
        rows: [Range<Int>],
        contentSize: CGSize,
        viewportHeight: CGFloat,
        thumbnailHeight: CGFloat,
        iconSize: CGFloat,
        titleSize: CGFloat
    ) {
        self.frames = frames
        self.rows = rows
        self.contentSize = contentSize
        self.viewportHeight = viewportHeight
        self.thumbnailHeight = thumbnailHeight
        self.iconSize = iconSize
        self.titleSize = titleSize
    }

    public func targetIndex(from index: Int, dx: Int, dy: Int) -> Int {
        let count = frames.count
        guard count > 0 else { return 0 }
        let safeIndex = min(max(0, index), count - 1)
        if dx != 0 {
            return ((safeIndex + dx) % count + count) % count
        }
        guard dy != 0, let rowIdx = rows.firstIndex(where: { $0.contains(safeIndex) }), rows.count > 1 else {
            return ((safeIndex + dy) % count + count) % count
        }
        let targetRowIdx = ((rowIdx + dy) % rows.count + rows.count) % rows.count
        let targetX = frames[safeIndex].midX
        return rows[targetRowIdx].min(by: { abs(frames[$0].midX - targetX) < abs(frames[$1].midX - targetX) }) ?? safeIndex
    }
}

/// Pure layout and animation policy engine for Cmd+Tab Deck cards and transitions.
public enum CmdTabDeckLayoutEngine: Sendable {
    public static let cellInset: CGFloat = 10
    public static let headerGap: CGFloat = 6
    public static let interCellSpacing: CGFloat = 6
    public static let singleRowLimit: Int = 4

    public static func resolveAnimationPolicy(
        settingEnabled: Bool,
        reduceMotion: Bool
    ) -> (motion: Bool, fades: Bool) {
        (settingEnabled && !reduceMotion, settingEnabled)
    }

    /// Splits widths into the fewest rows fitting `maxWidth` while minimizing the widest row (earlier rows absorb ties).
    public static func balancedRows(
        widths: [CGFloat],
        maxWidth: CGFloat,
        spacing: CGFloat
    ) -> [Range<Int>] {
        let count = widths.count
        guard count > 0 else { return [] }
        var prefix = [CGFloat](repeating: 0, count: count + 1)
        for (i, w) in widths.enumerated() {
            prefix[i + 1] = prefix[i] + w
        }
        func rowWidth(_ start: Int, _ end: Int) -> CGFloat {
            prefix[end] - prefix[start] + spacing * CGFloat(max(0, end - start - 1))
        }
        let totalEst = prefix[count] + spacing * CGFloat(max(0, count - 1))
        let minRows = min(count, max(1, Int((totalEst / max(maxWidth, 1)).rounded(.up))))
        var fallback: [Range<Int>] = [0..<count]

        for rowCount in minRows...count {
            var best = [[CGFloat]](repeating: [CGFloat](repeating: .infinity, count: count + 1), count: rowCount + 1)
            var split = [[Int]](repeating: [Int](repeating: 0, count: count + 1), count: rowCount + 1)
            best[0][0] = 0

            for m in 1...rowCount {
                for j in m...count {
                    for i in (m - 1)..<j where best[m - 1][i] < .infinity {
                        let candidate = max(best[m - 1][i], rowWidth(i, j))
                        if candidate <= best[m][j] {
                            best[m][j] = candidate
                            split[m][j] = i
                        }
                    }
                }
            }

            var built: [Range<Int>] = []
            var end = count
            for m in stride(from: rowCount, through: 1, by: -1) {
                let start = split[m][end]
                built.insert(start..<end, at: 0)
                end = start
            }
            if best[rowCount][count] <= maxWidth + 0.5 {
                return built
            }
            fallback = built
        }
        return fallback
    }

    public static func computeDeck(
        aspects: [CGFloat],
        size: CmdTabAppearanceSize,
        available: CGSize
    ) -> CmdTabDeckLayout {
        guard !aspects.isEmpty else {
            let h = headerMetrics(for: size)
            return CmdTabDeckLayout(
                frames: [],
                rows: [],
                contentSize: .zero,
                viewportHeight: 0,
                thumbnailHeight: 0,
                iconSize: h.icon,
                titleSize: h.title
            )
        }

        let safeAvail = CGSize(width: max(220, available.width), height: max(120, available.height))
        let baseHeader = headerMetrics(for: size)
        let baseRowsOnScreen = targetRowsOnScreen(for: size)

        var layout = buildDeck(
            aspects: aspects,
            header: baseHeader,
            rowsOnScreen: baseRowsOnScreen,
            available: safeAvail
        )

        if size == .auto, let cellH = layout.frames.first?.height {
            let impliedRows = (safeAvail.height + interCellSpacing) / (cellH + interCellSpacing)
            let resolvedSize: CmdTabAppearanceSize = impliedRows > 3.6 ? .small : (impliedRows > 2.8 ? .medium : .large)
            if resolvedSize != .large {
                layout = buildDeck(
                    aspects: aspects,
                    header: headerMetrics(for: resolvedSize),
                    rowsOnScreen: baseRowsOnScreen,
                    available: safeAvail
                )
            }
        }
        return layout
    }

    private static func targetRowsOnScreen(for size: CmdTabAppearanceSize) -> CGFloat {
        switch size {
        case .small: return 4.0
        case .medium: return 3.0
        case .large, .auto: return 2.4
        }
    }

    private static func headerMetrics(for size: CmdTabAppearanceSize) -> (icon: CGFloat, title: CGFloat) {
        switch size {
        case .small: return (20, 12.5)
        case .medium: return (24, 13.5)
        case .large, .auto: return (28, 15)
        }
    }

    private static func buildDeck(
        aspects: [CGFloat],
        header: (icon: CGFloat, title: CGFloat),
        rowsOnScreen: CGFloat,
        available: CGSize
    ) -> CmdTabDeckLayout {
        let fixedChrome = 2 * cellInset + header.icon + headerGap
        let minCellH = fixedChrome + 56

        func cellHeight(forRows rows: CGFloat) -> CGFloat {
            let raw = (available.height - interCellSpacing * max(0, rows.rounded(.up) - 1)) / max(1, rows)
            return max(raw.rounded(.down), minCellH)
        }

        func widths(forCellHeight h: CGFloat) -> [CGFloat] {
            let thumbH = max(48, h - fixedChrome)
            let maxThumbW = max(120, ((available.width - 2 * interCellSpacing) / 3 - 2 * cellInset).rounded(.down))
            let minCellW = (thumbH * 0.90 + 2 * cellInset).rounded()
            return aspects.map { aspect in
                let clamped = min(max(aspect > 0 ? aspect : 1.6, 0.55), 2.2)
                return max(min(maxThumbW, thumbH * clamped) + 2 * cellInset, minCellW).rounded()
            }
        }

        func totalWidth(of row: Range<Int>, _ ws: [CGFloat]) -> CGFloat {
            row.reduce(CGFloat(0)) { $0 + ws[$1] } + interCellSpacing * CGFloat(max(0, row.count - 1))
        }

        var h = cellHeight(forRows: rowsOnScreen)
        var ws = widths(forCellHeight: h)
        var rowRanges: [Range<Int>]

        if aspects.count <= singleRowLimit {
            let all = 0..<aspects.count
            while totalWidth(of: all, ws) > available.width, h > minCellH {
                h = max((h * 0.95).rounded(.down), minCellH)
                ws = widths(forCellHeight: h)
            }
            if totalWidth(of: all, ws) > available.width {
                let gaps = interCellSpacing * CGFloat(max(0, aspects.count - 1))
                let rawSum = max(1, totalWidth(of: all, ws) - gaps)
                let squeeze = max(0.35, (available.width - gaps) / rawSum)
                ws = ws.map { max(($0 * squeeze).rounded(.down), 84) }
            }
            rowRanges = [all]
        } else {
            var rows = rowsOnScreen
            while true {
                rowRanges = balancedRows(widths: ws, maxWidth: available.width, spacing: interCellSpacing)
                let totalH = CGFloat(rowRanges.count) * (h + interCellSpacing) - interCellSpacing
                if totalH <= available.height || rows >= 7 || h <= minCellH {
                    break
                }
                rows += 1
                h = cellHeight(forRows: rows)
                ws = widths(forCellHeight: h)
            }
        }

        let contentW = rowRanges.map { totalWidth(of: $0, ws) }.max() ?? 0
        let contentH = CGFloat(rowRanges.count) * (h + interCellSpacing) - interCellSpacing
        var frames = [CGRect](repeating: .zero, count: ws.count)
        for (rowIdx, row) in rowRanges.enumerated() {
            var x = ((contentW - totalWidth(of: row, ws)) / 2).rounded()
            let y = CGFloat(rowIdx) * (h + interCellSpacing)
            for idx in row {
                frames[idx] = CGRect(x: x, y: y, width: ws[idx], height: h)
                x += ws[idx] + interCellSpacing
            }
        }

        var viewportH = contentH
        if contentH > available.height {
            let visibleRows = max(1, Int((available.height + interCellSpacing) / (h + interCellSpacing)))
            viewportH = CGFloat(visibleRows) * (h + interCellSpacing) - interCellSpacing
        }

        return CmdTabDeckLayout(
            frames: frames,
            rows: rowRanges,
            contentSize: CGSize(width: contentW, height: contentH),
            viewportHeight: viewportH,
            thumbnailHeight: max(48, h - fixedChrome),
            iconSize: header.icon,
            titleSize: header.title
        )
    }
}
