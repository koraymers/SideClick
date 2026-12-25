import CoreGraphics
import Foundation

public enum TextBarRenderedItem: Identifiable, Equatable, Sendable {
    case suggestion(TextBarSuggestionMatch)
    case action(id: String, title: String, iconName: String)
    case group(id: UUID, name: String, iconName: String, memberIDs: [String])
    case divider(id: UUID, style: TextBarDividerStyle)

    public var id: String {
        switch self {
        case .suggestion(let match): return "suggestion:\(match.kind.rawValue)"
        case .action(let id, _, _): return "action:\(id)"
        case .group(let id, _, _, _): return "group:\(id.uuidString)"
        case .divider(let id, _): return "divider:\(id.uuidString)"
        }
    }
}

public struct TextBarLayoutResult: Equatable, Sendable {
    public let leadingSuggestion: TextBarSuggestionMatch?
    public let showDividerAfterSuggestion: Bool
    public let visibleItems: [TextBarRenderedItem]
    public let overflowItems: [TextBarRenderedItem]
    public let countChipText: String?

    public var hasOverflow: Bool { !overflowItems.isEmpty }
}

/// Pure, side-effect-free layout engine shared identically by the live floating Text Bar
/// and the Studio Workspace Widget Preview.
public enum TextBarLayoutEngine: Sendable {
    public static func computeLayout(
        config: TextBarConfig,
        selectedText: String,
        leadingSuggestion: TextBarSuggestionMatch? = nil
    ) -> TextBarLayoutResult {
        let clampedLength = min(max(config.widgetLength, TextBarConfig.minWidgetLength), TextBarConfig.maxWidgetLength)
        let activeSuggestion = config.autoSuggestEnabled ? leadingSuggestion : nil
        let duplicateActionID = activeSuggestion?.actionID

        var primaryPool: [TextBarRenderedItem] = []

        for entry in config.order {
            switch entry {
            case .action(let id):
                guard !config.disabledActionIDs.contains(id) else { continue }
                if let duplicateActionID, id == duplicateActionID {
                    // Never repeat the promoted leading suggestion inside the main strip
                    continue
                }
                guard let def = TextBarBuiltInRegistry.definition(for: id, customActions: config.customActions) else { continue }
                let label = config.actionCustomLabels[id].flatMap { $0.isEmpty ? nil : $0 } ?? def.localizedTitle()
                let icon = config.actionCustomIcons[id].flatMap { $0.isEmpty ? nil : $0 } ?? def.iconName
                primaryPool.append(.action(id: id, title: label, iconName: icon))

            case .group(let groupID):
                guard let group = config.groups.first(where: { $0.id == groupID }) else { continue }
                let enabledMembers = group.memberActionIDs.filter { !config.disabledActionIDs.contains($0) }
                guard !enabledMembers.isEmpty else { continue }
                primaryPool.append(.group(id: group.id, name: group.localizedName(), iconName: group.icon, memberIDs: enabledMembers))

            case .divider(let divID, let style):
                primaryPool.append(.divider(id: divID, style: style))
            }
        }

        // Fill up to `clampedLength` interactive items (dividers don't consume action quota)
        var visible: [TextBarRenderedItem] = []
        var overflow: [TextBarRenderedItem] = []
        var interactiveCount = 0

        for item in primaryPool {
            if case .divider = item {
                if interactiveCount < clampedLength && !visible.isEmpty {
                    visible.append(item)
                }
                continue
            }
            if interactiveCount < clampedLength {
                visible.append(item)
                interactiveCount += 1
            } else {
                overflow.append(item)
            }
        }

        // Trim trailing divider if overflow stripped everything after it
        while case .divider = visible.last {
            visible.removeLast()
        }

        let countText = selectionCountText(for: selectedText, config: config)
        return TextBarLayoutResult(
            leadingSuggestion: activeSuggestion,
            showDividerAfterSuggestion: activeSuggestion != nil && config.dividerAfterSuggestion && !visible.isEmpty,
            visibleItems: visible,
            overflowItems: overflow,
            countChipText: countText
        )
    }

    public static func selectionCountText(for text: String, config: TextBarConfig) -> String? {
        guard config.autoSuggestEnabled else { return nil }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let words = trimmed.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).count
        let chars = text.count
        switch (config.showWordCount, config.showCharacterCount) {
        case (true, true): return "\(words)w•\(chars)c"
        case (true, false): return "\(words)w"
        case (false, true): return "\(chars)c"
        case (false, false): return nil
        }
    }
}

/// Pure 3-stage Escape state machine (honors CJK IME marked text & standalone ⌃⌥K Search).
public enum TextBarEscapeOutcome: Equatable, Sendable {
    case passThroughToIME
    case clearSearchQuery
    case closeSearchKeepStrip
    case closeSearchDismissAll
    case closeSubmenu
    case dismissBar
}

public enum TextBarEscapeDecision: Sendable {
    public static func resolve(
        hasMarkedIMEText: Bool,
        isSearchOpen: Bool,
        searchQuery: String,
        searchOpenedStandalone: Bool,
        hasOpenSubmenu: Bool
    ) -> TextBarEscapeOutcome {
        if hasMarkedIMEText {
            return .passThroughToIME
        }
        if isSearchOpen {
            if !searchQuery.isEmpty {
                return .clearSearchQuery
            }
            return searchOpenedStandalone ? .closeSearchDismissAll : .closeSearchKeepStrip
        }
        if hasOpenSubmenu {
            return .closeSubmenu
        }
        return .dismissBar
    }
}

/// Pure O(1) diagonal aiming triangle safe-corridor test for hover submenus (below & above flip).
public enum TextBarAimingTriangle: Sendable {
    public enum Placement: Equatable, Sendable {
        case below
        case above
    }

    public static func contains(
        cursor: CGPoint,
        anchorPointer: CGPoint,
        submenuFrame: CGRect,
        placement: Placement,
        horizontalPad: CGFloat = 8.0
    ) -> Bool {
        let v1: CGPoint
        let v2: CGPoint
        switch placement {
        case .below:
            v1 = CGPoint(x: submenuFrame.minX - horizontalPad, y: submenuFrame.maxY)
            v2 = CGPoint(x: submenuFrame.maxX + horizontalPad, y: submenuFrame.maxY)
        case .above:
            v1 = CGPoint(x: submenuFrame.minX - horizontalPad, y: submenuFrame.minY)
            v2 = CGPoint(x: submenuFrame.maxX + horizontalPad, y: submenuFrame.minY)
        }
        return pointInTriangle(cursor, anchorPointer, v1, v2)
    }

    private static func pointInTriangle(_ p: CGPoint, _ a: CGPoint, _ b: CGPoint, _ c: CGPoint) -> Bool {
        func sign(_ p1: CGPoint, _ p2: CGPoint, _ p3: CGPoint) -> CGFloat {
            (p1.x - p3.x) * (p2.y - p3.y) - (p2.x - p3.x) * (p1.y - p3.y)
        }
        let d1 = sign(p, a, b)
        let d2 = sign(p, b, c)
        let d3 = sign(p, c, a)
        let hasNeg = (d1 < 0) || (d2 < 0) || (d3 < 0)
        let hasPos = (d1 > 0) || (d2 > 0) || (d3 > 0)
        return !(hasNeg && hasPos)
    }
}
