import CoreGraphics
import Foundation

// MARK: - Supporting Pure Data Types

public struct DockLyricLine: Equatable, Identifiable, Sendable {
    public let id: String
    public let timeSeconds: Double
    public let text: String

    public init(timeSeconds: Double, text: String, id: String? = nil) {
        self.timeSeconds = timeSeconds
        self.text = text
        self.id = id ?? "\(timeSeconds):\(text)"
    }
}

public struct DockFolderItem: Equatable, Identifiable, Sendable {
    public let id: String
    public let url: URL
    public let name: String
    public let isDirectory: Bool
    public let fileSize: Int64
    public let modifiedAt: Date
    public let kind: String

    public init(
        url: URL,
        name: String,
        isDirectory: Bool,
        fileSize: Int64,
        modifiedAt: Date,
        kind: String
    ) {
        self.id = url.path
        self.url = url
        self.name = name
        self.isDirectory = isDirectory
        self.fileSize = fileSize
        self.modifiedAt = modifiedAt
        self.kind = kind
    }
}

public enum WindowSnapZone: String, CaseIterable, Identifiable, Sendable {
    case leftHalf
    case rightHalf
    case topHalf
    case bottomHalf
    case topLeftQuarter
    case topRightQuarter
    case bottomLeftQuarter
    case bottomRightQuarter
    case leftThird
    case centerThird
    case rightThird
    case leftTwoThirds
    case rightTwoThirds
    case maximize

    public var id: String { rawValue }
}

// MARK: - Pure Dock Preview, Safe Corridor, Snap, LRC & Filter Engine

public enum DockPreviewGeometryEngine: Sendable {
    public static let screenMarginPt: CGFloat = 12.0

    // MARK: Dock Popover Anchoring (AppKit bottom-left coordinates)

    public static func popoverFrame(
        anchorRect: CGRect,
        popoverSize: CGSize,
        dockEdge: DockEdge,
        visibleScreenFrame: CGRect,
        gap: CGFloat = 10.0
    ) -> CGRect {
        let w = min(popoverSize.width, max(120, visibleScreenFrame.width - screenMarginPt * 2))
        let h = min(popoverSize.height, max(80, visibleScreenFrame.height - screenMarginPt * 2))

        var x: CGFloat
        var y: CGFloat

        switch dockEdge {
        case .bottom:
            x = anchorRect.midX - w / 2
            y = anchorRect.maxY + gap
        case .left:
            x = anchorRect.maxX + gap
            y = anchorRect.midY - h / 2
        case .right:
            x = anchorRect.minX - gap - w
            y = anchorRect.midY - h / 2
        }

        x = min(max(x, visibleScreenFrame.minX + screenMarginPt), visibleScreenFrame.maxX - screenMarginPt - w)
        y = min(max(y, visibleScreenFrame.minY + screenMarginPt), visibleScreenFrame.maxY - screenMarginPt - h)

        return CGRect(x: x.rounded(), y: y.rounded(), width: w.rounded(), height: h.rounded())
    }

    // MARK: Native Cmd+Tab Enhancement Strip Anchoring

    public static func enhancementStripFrame(
        switcherFrame: CGRect,
        stripSize: CGSize,
        position: CmdTabStripPosition,
        visibleScreenFrame: CGRect,
        gap: CGFloat = 12.0
    ) -> CGRect {
        let w = min(stripSize.width, max(160, visibleScreenFrame.width - screenMarginPt * 2))
        let h = min(stripSize.height, max(80, visibleScreenFrame.height - screenMarginPt * 2))

        let resolvedAbove: Bool
        switch position {
        case .above:
            resolvedAbove = true
        case .below:
            resolvedAbove = false
        case .auto:
            let spaceAbove = visibleScreenFrame.maxY - switcherFrame.maxY - gap - screenMarginPt
            let spaceBelow = switcherFrame.minY - visibleScreenFrame.minY - gap - screenMarginPt
            resolvedAbove = spaceAbove >= h || spaceAbove >= spaceBelow
        }

        var x = switcherFrame.midX - w / 2
        var y = resolvedAbove
            ? (switcherFrame.maxY + gap)
            : (switcherFrame.minY - gap - h)

        x = min(max(x, visibleScreenFrame.minX + screenMarginPt), visibleScreenFrame.maxX - screenMarginPt - w)
        y = min(max(y, visibleScreenFrame.minY + screenMarginPt), visibleScreenFrame.maxY - screenMarginPt - h)

        return CGRect(x: x.rounded(), y: y.rounded(), width: w.rounded(), height: h.rounded())
    }

    // MARK: Safe-Corridor Triangle Hit Test (2D cross-product barycentric check)

    public static func isPointInSafeCorridor(
        point: CGPoint,
        cursorOrigin: CGPoint,
        popoverFrame: CGRect,
        dockEdge: DockEdge,
        slop: CGFloat = 12.0
    ) -> Bool {
        let pA: CGPoint
        let pB: CGPoint
        switch dockEdge {
        case .bottom:
            pA = CGPoint(x: popoverFrame.minX - slop, y: popoverFrame.minY)
            pB = CGPoint(x: popoverFrame.maxX + slop, y: popoverFrame.minY)
        case .left:
            pA = CGPoint(x: popoverFrame.minX, y: popoverFrame.minY - slop)
            pB = CGPoint(x: popoverFrame.minX, y: popoverFrame.maxY + slop)
        case .right:
            pA = CGPoint(x: popoverFrame.maxX, y: popoverFrame.minY - slop)
            pB = CGPoint(x: popoverFrame.maxX, y: popoverFrame.maxY + slop)
        }
        return pointInTriangle(point, a: cursorOrigin, b: pA, c: pB)
    }

    private static func cross(_ p1: CGPoint, _ p2: CGPoint, _ p3: CGPoint) -> CGFloat {
        (p1.x - p3.x) * (p2.y - p3.y) - (p2.x - p3.x) * (p1.y - p3.y)
    }

    private static func pointInTriangle(_ p: CGPoint, a: CGPoint, b: CGPoint, c: CGPoint) -> Bool {
        let d1 = cross(p, a, b)
        let d2 = cross(p, b, c)
        let d3 = cross(p, c, a)
        let hasNeg = (d1 < 0) || (d2 < 0) || (d3 < 0)
        let hasPos = (d1 > 0) || (d2 > 0) || (d3 > 0)
        return !(hasNeg && hasPos)
    }

    // MARK: Auto-Compact Resolvers

    public static func resolvedDisplayMode(
        configMode: DockPreviewDisplayMode,
        windowCount: Int,
        threshold: Int
    ) -> DockPreviewDisplayMode {
        switch configMode {
        case .cards:
            return .cards
        case .compactList:
            return .compactList
        case .auto:
            return windowCount >= max(1, threshold) ? .compactList : .cards
        }
    }

    public static func shouldUseCompactCmdTab(
        style: CmdTabAppearanceStyle,
        windowCount: Int,
        autoCompactThreshold: Int?
    ) -> Bool {
        guard style == .thumbnails, let threshold = autoCompactThreshold, threshold >= 3 else {
            return false
        }
        return windowCount >= threshold
    }

    // MARK: Active App Dock Indicator Geometry (magnification-safe resting edge)

    public static func activeIndicatorFrame(
        iconFrame: CGRect,
        restingEdgeCoord: CGFloat,
        dockEdge: DockEdge,
        style: DockIndicatorStyle,
        thickness: CGFloat,
        length: CGFloat,
        edgeInset: CGFloat = 2.0
    ) -> CGRect {
        let t = max(2.0, thickness)
        let span: CGFloat
        let crossSize: CGFloat

        switch style {
        case .dot:
            let d = max(4.0, min(10.0, t + 2.0))
            span = d
            crossSize = d
        case .pill:
            span = max(8.0, length)
            crossSize = t
        case .bar:
            span = max(14.0, length * 1.25)
            crossSize = max(2.0, t * 0.75)
        }

        switch dockEdge {
        case .bottom:
            return CGRect(
                x: (iconFrame.midX - span / 2).rounded(),
                y: (restingEdgeCoord + edgeInset).rounded(),
                width: span.rounded(),
                height: crossSize.rounded()
            )
        case .left:
            return CGRect(
                x: (restingEdgeCoord + edgeInset).rounded(),
                y: (iconFrame.midY - span / 2).rounded(),
                width: crossSize.rounded(),
                height: span.rounded()
            )
        case .right:
            return CGRect(
                x: (restingEdgeCoord - edgeInset - crossSize).rounded(),
                y: (iconFrame.midY - span / 2).rounded(),
                width: crossSize.rounded(),
                height: span.rounded()
            )
        }
    }

    // MARK: Window Snap Zone Hit-Testing & Rect Math (AppKit bottom-left coordinates)

    public static func snapZone(
        forCursor cursor: CGPoint,
        in visibleFrame: CGRect,
        preset: WindowSnapGridPreset,
        edgeThreshold: CGFloat = 28.0
    ) -> WindowSnapZone? {
        guard visibleFrame.width > 100, visibleFrame.height > 100 else { return nil }
        guard visibleFrame.insetBy(dx: -edgeThreshold, dy: -edgeThreshold).contains(cursor) else {
            return nil
        }

        let nearLeft = cursor.x <= visibleFrame.minX + edgeThreshold
        let nearRight = cursor.x >= visibleFrame.maxX - edgeThreshold
        let nearTop = cursor.y >= visibleFrame.maxY - edgeThreshold
        let nearBottom = cursor.y <= visibleFrame.minY + edgeThreshold

        let rx = (cursor.x - visibleFrame.minX) / visibleFrame.width
        let ry = (cursor.y - visibleFrame.minY) / visibleFrame.height

        // Corners always take precedence when enabled
        if preset != .thirds {
            if nearLeft && (nearTop || ry > 0.72) { return .topLeftQuarter }
            if nearLeft && (nearBottom || ry < 0.28) { return .bottomLeftQuarter }
            if nearRight && (nearTop || ry > 0.72) { return .topRightQuarter }
            if nearRight && (nearBottom || ry < 0.28) { return .bottomRightQuarter }
        }

        if nearTop {
            switch preset {
            case .halvesAndQuarters:
                return .maximize
            case .thirds:
                if rx < 0.33 { return .leftThird }
                if rx > 0.67 { return .rightThird }
                return .centerThird
            case .fullGrid:
                if rx < 0.25 { return .leftTwoThirds }
                if rx > 0.75 { return .rightTwoThirds }
                return .maximize
            }
        }

        if nearBottom {
            switch preset {
            case .halvesAndQuarters:
                return .bottomHalf
            case .thirds:
                if rx < 0.33 { return .leftThird }
                if rx > 0.67 { return .rightThird }
                return .centerThird
            case .fullGrid:
                if rx < 0.33 { return .leftThird }
                if rx > 0.67 { return .rightThird }
                return .bottomHalf
            }
        }

        if nearLeft {
            return (preset == .thirds) ? .leftThird : .leftHalf
        }

        if nearRight {
            return (preset == .thirds) ? .rightThird : .rightHalf
        }

        return nil
    }

    public static func snapRect(
        for zone: WindowSnapZone,
        in visibleFrame: CGRect,
        gap: CGFloat = 8.0
    ) -> CGRect {
        let g = max(0, min(gap, 24))
        let f = visibleFrame.insetBy(dx: g, dy: g)
        let midW = (f.width - g) / 2.0
        let midH = (f.height - g) / 2.0
        let thirdW = (f.width - g * 2.0) / 3.0

        switch zone {
        case .maximize:
            return f.integral
        case .leftHalf:
            return CGRect(x: f.minX, y: f.minY, width: midW, height: f.height).integral
        case .rightHalf:
            return CGRect(x: f.minX + midW + g, y: f.minY, width: midW, height: f.height).integral
        case .topHalf:
            return CGRect(x: f.minX, y: f.minY + midH + g, width: f.width, height: midH).integral
        case .bottomHalf:
            return CGRect(x: f.minX, y: f.minY, width: f.width, height: midH).integral
        case .topLeftQuarter:
            return CGRect(x: f.minX, y: f.minY + midH + g, width: midW, height: midH).integral
        case .topRightQuarter:
            return CGRect(x: f.minX + midW + g, y: f.minY + midH + g, width: midW, height: midH).integral
        case .bottomLeftQuarter:
            return CGRect(x: f.minX, y: f.minY, width: midW, height: midH).integral
        case .bottomRightQuarter:
            return CGRect(x: f.minX + midW + g, y: f.minY, width: midW, height: midH).integral
        case .leftThird:
            return CGRect(x: f.minX, y: f.minY, width: thirdW, height: f.height).integral
        case .centerThird:
            return CGRect(x: f.minX + thirdW + g, y: f.minY, width: thirdW, height: f.height).integral
        case .rightThird:
            return CGRect(x: f.minX + (thirdW + g) * 2.0, y: f.minY, width: thirdW, height: f.height).integral
        case .leftTwoThirds:
            return CGRect(x: f.minX, y: f.minY, width: thirdW * 2.0 + g, height: f.height).integral
        case .rightTwoThirds:
            let w = thirdW * 2.0 + g
            return CGRect(x: f.maxX - w, y: f.minY, width: w, height: f.height).integral
        }
    }

    // MARK: LRC Synced Lyrics Parser

    public static func parseLRC(_ raw: String) -> [DockLyricLine] {
        guard !raw.isEmpty else { return [] }
        let pattern = #"\[(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?\]"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }

        var lines: [DockLyricLine] = []
        var lineCounter = 0

        for rawLine in raw.components(separatedBy: .newlines) {
            let trimmedLine = rawLine.trimmingCharacters(in: .whitespaces)
            guard !trimmedLine.isEmpty else { continue }
            let nsLine = trimmedLine as NSString
            let fullRange = NSRange(location: 0, length: nsLine.length)
            let matches = regex.matches(in: trimmedLine, range: fullRange)
            guard !matches.isEmpty else { continue }

            // Lyrics text follows the last timestamp tag on the line
            guard let lastMatch = matches.last else { continue }
            let textStart = lastMatch.range.location + lastMatch.range.length
            let lyricText = nsLine.substring(from: textStart).trimmingCharacters(in: .whitespaces)
            guard !lyricText.isEmpty else { continue }

            for match in matches {
                guard let mins = Double(nsLine.substring(with: match.range(at: 1))),
                      let secs = Double(nsLine.substring(with: match.range(at: 2))) else { continue }
                var frac: Double = 0
                if match.range(at: 3).location != NSNotFound {
                    let fracStr = nsLine.substring(with: match.range(at: 3))
                    if let fracVal = Double(fracStr) {
                        switch fracStr.count {
                        case 1: frac = fracVal / 10.0
                        case 2: frac = fracVal / 100.0
                        default: frac = fracVal / 1000.0
                        }
                    }
                }
                let time = mins * 60.0 + secs + frac
                lineCounter += 1
                lines.append(DockLyricLine(timeSeconds: time, text: lyricText, id: "\(lineCounter)"))
            }
        }

        return lines.sorted { $0.timeSeconds < $1.timeSeconds }
    }

    public static func activeLineIndex(in lines: [DockLyricLine], at elapsedSeconds: Double) -> Int? {
        guard !lines.isEmpty, elapsedSeconds.isFinite else { return nil }
        var result: Int?
        for (idx, line) in lines.enumerated() {
            if line.timeSeconds <= elapsedSeconds + 0.05 {
                result = idx
            } else {
                break
            }
        }
        return result
    }

    // MARK: Folder Pop Sorting

    public static func sortFolderItems(
        _ items: [DockFolderItem],
        by sort: DockFolderSortBy,
        ascending: Bool
    ) -> [DockFolderItem] {
        items.sorted { lhs, rhs in
            let comparison: ComparisonResult
            switch sort {
            case .name:
                comparison = lhs.name.localizedCaseInsensitiveCompare(rhs.name)
            case .modified:
                if lhs.modifiedAt == rhs.modifiedAt {
                    comparison = lhs.name.localizedCaseInsensitiveCompare(rhs.name)
                } else {
                    comparison = lhs.modifiedAt < rhs.modifiedAt ? .orderedAscending : .orderedDescending
                }
            case .size:
                if lhs.fileSize == rhs.fileSize {
                    comparison = lhs.name.localizedCaseInsensitiveCompare(rhs.name)
                } else {
                    comparison = lhs.fileSize < rhs.fileSize ? .orderedAscending : .orderedDescending
                }
            case .kind:
                if lhs.isDirectory != rhs.isDirectory {
                    comparison = lhs.isDirectory ? .orderedAscending : .orderedDescending
                } else {
                    let kindCmp = lhs.kind.localizedCaseInsensitiveCompare(rhs.kind)
                    comparison = (kindCmp == .orderedSame) ? lhs.name.localizedCaseInsensitiveCompare(rhs.name) : kindCmp
                }
            }
            if comparison == .orderedSame { return false }
            return ascending ? (comparison == .orderedAscending) : (comparison == .orderedDescending)
        }
    }

    // MARK: Curated Meeting URL Allowlist Extractor (HTTPS only)

    public static let allowedMeetingHostSuffixes: [String] = [
        "meet.google.com",
        "zoom.us",
        "teams.microsoft.com",
        "teams.live.com",
        "webex.com",
        "facetime.apple.com",
        "whereby.com",
        "discord.gg",
        "meet.jit.si",
        "around.co",
        "cal.com",
        "tuple.app",
        "pop.com",
        "gather.town"
    ]

    public static func isAllowedMeetingURL(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased(), scheme == "https",
              url.user == nil, url.password == nil,
              (url.port == nil || url.port == 443),
              let host = url.host?.lowercased(), !host.isEmpty else {
            return false
        }
        return allowedMeetingHostSuffixes.contains { allowed in
            host == allowed || host.hasSuffix(".\(allowed)")
        }
    }

    public static func extractAllowedMeetingURL(from texts: [String]) -> URL? {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else {
            return nil
        }
        for raw in texts where !raw.isEmpty {
            let range = NSRange(location: 0, length: (raw as NSString).length)
            for match in detector.matches(in: raw, range: range) {
                if let url = match.url, isAllowedMeetingURL(url) {
                    return url
                }
            }
        }
        return nil
    }

    // MARK: Dock Window Filter

    public static func filterDockWindows(
        _ items: [CmdTabWindowItem],
        bundleID: String,
        config: DockPreviewConfig,
        activeSpaceNumber: Int? = nil,
        hoveredScreenFrame: CGRect? = nil
    ) -> [CmdTabWindowItem] {
        let lowerBundle = bundleID.lowercased()
        if config.filters.excludedBundleIds.contains(where: { $0.lowercased() == lowerBundle }) {
            return []
        }

        let titleFilters = config.filters.excludedTitleSubstrings
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            .filter { !$0.isEmpty }

        let hoverCfg = config.hover
        var filtered = items.filter { item in
            guard item.bundleIdentifier.lowercased() == lowerBundle else { return false }
            if item.isWindowlessApp && !hoverCfg.showWindowlessApps { return false }
            if item.isMinimized && !hoverCfg.showMinimizedWindows { return false }
            if item.isHidden && !hoverCfg.showHiddenWindows { return false }
            if !item.isWindowlessApp && !hoverCfg.showSmallWindowsUnder100px {
                if item.bounds.width > 0 && item.bounds.height > 0 && (item.bounds.width < 100 || item.bounds.height < 100) {
                    return false
                }
            }
            if hoverCfg.showCurrentSpaceOnly, let activeSpaceNumber, let itemSpace = item.spaceNumber, itemSpace != activeSpaceNumber {
                return false
            }
            if hoverCfg.showCurrentMonitorOnly, let hoveredScreenFrame, !item.isWindowlessApp, item.bounds.width > 0, item.bounds.height > 0 {
                let itemBoundsAppKit = DockCoordinateSpace.quartzToAppKit(rect: item.bounds)
                if !hoveredScreenFrame.intersects(itemBoundsAppKit) {
                    return false
                }
            }
            if !titleFilters.isEmpty {
                let lowerTitle = item.title.lowercased()
                if titleFilters.contains(where: { lowerTitle.contains($0) }) {
                    return false
                }
            }
            return true
        }

        let realWindowCount = filtered.filter { !$0.isWindowlessApp }.count
        if hoverCfg.ignoreSingleWindowApps && realWindowCount == 1 {
            return []
        }

        switch hoverCfg.windowSortOrder {
        case .recentlyUsed:
            break
        case .title:
            filtered.sort {
                $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending
            }
        case .creationOrder:
            filtered.sort { $0.windowID < $1.windowID }
        }
        return filtered
    }
}
