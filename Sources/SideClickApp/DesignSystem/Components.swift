import SideClickCore
import SwiftUI

/// SideClick v2.0 Studio section card — quiet layering, concentric corners, whisper-quiet hairline.
struct SCSectionCard<Header: View, Content: View>: View {
    let tokens: SideClickTokens
    var highlighted: Bool = false
    var padding: CGFloat = SideClickTokens.Space.lg
    private let hasHeader: Bool
    @ViewBuilder let header: () -> Header
    @ViewBuilder let content: () -> Content

    init(
        tokens: SideClickTokens,
        highlighted: Bool = false,
        padding: CGFloat = SideClickTokens.Space.lg,
        @ViewBuilder header: @escaping () -> Header,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.tokens = tokens
        self.highlighted = highlighted
        self.padding = padding
        self.hasHeader = true
        self.header = header
        self.content = content
    }

    init(
        tokens: SideClickTokens,
        highlighted: Bool = false,
        padding: CGFloat = SideClickTokens.Space.lg,
        @ViewBuilder content: @escaping () -> Content
    ) where Header == EmptyView {
        self.tokens = tokens
        self.highlighted = highlighted
        self.padding = padding
        self.hasHeader = false
        self.header = { EmptyView() }
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: SideClickTokens.Space.sm) {
            if hasHeader {
                header()
            }
            content()
        }
        .padding(padding)
        .background(
            RoundedRectangle(cornerRadius: SideClickTokens.Radius.lg, style: .continuous)
                .fill(highlighted ? tokens.surfaceCardElevated : tokens.surfaceCard)
        )
        .overlay {
            RoundedRectangle(cornerRadius: SideClickTokens.Radius.lg, style: .continuous)
                .stroke(
                    highlighted ? tokens.accentBorder : tokens.borderSubtle,
                    lineWidth: highlighted ? 1.25 : 1
                )
        }
        .shadow(
            color: tokens.isDark ? .clear : Color.black.opacity(0.04),
            radius: tokens.isDark ? 0 : 4,
            x: 0,
            y: tokens.isDark ? 0 : 1
        )
    }
}

/// Calm Studio workspace header (replaces heavy material top bars).
struct SCWorkspaceHeader<Trailing: View>: View {
    let title: String
    var subtitle: String? = nil
    let tokens: SideClickTokens
    @ViewBuilder let trailing: () -> Trailing

    init(
        title: String,
        subtitle: String? = nil,
        tokens: SideClickTokens,
        @ViewBuilder trailing: @escaping () -> Trailing
    ) {
        self.title = title
        self.subtitle = subtitle
        self.tokens = tokens
        self.trailing = trailing
    }

    init(
        title: String,
        subtitle: String? = nil,
        tokens: SideClickTokens
    ) where Trailing == EmptyView {
        self.title = title
        self.subtitle = subtitle
        self.tokens = tokens
        self.trailing = { EmptyView() }
    }

    var body: some View {
        HStack(alignment: .center, spacing: SideClickTokens.Space.md) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(tokens.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(tokens.textMuted)
                }
            }
            Spacer(minLength: SideClickTokens.Space.sm)
            trailing()
        }
    }
}

/// Tactile macOS keycap badge (`Fn`, `M4`, `⌘⇧P`).
struct SCKbdCap: View {
    let text: String
    let tokens: SideClickTokens
    var isActive: Bool = false
    var isGlowing: Bool = false

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold, design: .monospaced))
            .monospacedDigit()
            .foregroundStyle(isGlowing ? tokens.onAccent : (isActive ? tokens.accentText : tokens.textPrimary))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background {
                RoundedRectangle(cornerRadius: SideClickTokens.Radius.xs, style: .continuous)
                    .fill(isGlowing ? tokens.accent : (isActive ? tokens.accentSoft : tokens.surfaceControl))
            }
            .overlay {
                RoundedRectangle(cornerRadius: SideClickTokens.Radius.xs, style: .continuous)
                    .stroke(isGlowing ? tokens.accent : (isActive ? tokens.accentBorder : tokens.borderStrong), lineWidth: 1)
            }
    }
}

/// Semantic live status pill pairing dot + plain text label (WCAG AA on all surfaces).
struct SCStatusPill: View {
    let title: String
    let color: Color
    var textColor: Color? = nil
    let tokens: SideClickTokens

    var body: some View {
        let fg = textColor ?? color
        HStack(spacing: 5) {
            Circle()
                .fill(fg)
                .frame(width: 6, height: 6)
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(fg)
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(
            Capsule()
                .fill(color.opacity(tokens.isDark ? 0.14 : 0.08))
        )
        .overlay {
            Capsule()
                .stroke(color.opacity(tokens.isDark ? 0.28 : 0.18), lineWidth: 1)
        }
    }
}

/// Critically damped segmented pill switch with `matchedGeometryEffect` indicator.
struct SCSegmentedPillSwitch<Option: Hashable & Identifiable>: View {
    let options: [Option]
    @Binding var selection: Option
    let tokens: SideClickTokens
    let titleProvider: (Option) -> String

    @Namespace private var pillNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options) { option in
                let isSelected = (selection == option)
                Button {
                    let anim = SideClickTokens.Motion.resolve(SideClickTokens.Motion.tabIndicator, reduceMotion: reduceMotion)
                    if let anim {
                        withAnimation(anim) { selection = option }
                    } else {
                        selection = option
                    }
                } label: {
                    Text(titleProvider(option))
                        .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? tokens.textPrimary : tokens.textSecondary)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(tokens.surfaceCard)
                                    .shadow(
                                        color: tokens.isDark ? .clear : Color.black.opacity(0.06),
                                        radius: tokens.isDark ? 0 : 2,
                                        x: 0,
                                        y: 1
                                    )
                                    .matchedGeometryEffect(id: "sc-pill-indicator", in: pillNamespace)
                            }
                        }
                        .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(3)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(tokens.surfaceControl)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(tokens.borderSubtle, lineWidth: 1)
        }
    }
}

/// Studio thin slider row with `.monospacedDigit()` trailing readout.
struct SCThinSliderRow: View {
    let title: String
    let valueText: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step: Double? = nil
    let tokens: SideClickTokens

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(tokens.textPrimary)
                Spacer()
                Text(valueText)
                    .font(.system(size: 12, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(tokens.textSecondary)
            }
            Slider(
                value: Binding(
                    get: { value },
                    set: { newVal in
                        if let step, step > 0 {
                            let snapped = range.lowerBound + ((newVal - range.lowerBound) / step).rounded() * step
                            value = min(max(snapped, range.lowerBound), range.upperBound)
                        } else {
                            value = min(max(newVal, range.lowerBound), range.upperBound)
                        }
                    }
                ),
                in: range
            )
                .tint(tokens.accent)
                .accessibilityLabel(title)
                .accessibilityValue(valueText)
        }
    }
}

/// Calm Studio setting row (minimum 40pt height, optional helper text, trailing native control).
struct SCSettingRow<Control: View>: View {
    let title: String
    var subtitle: String? = nil
    let tokens: SideClickTokens
    @ViewBuilder let control: () -> Control

    var body: some View {
        HStack(alignment: .center, spacing: SideClickTokens.Space.md) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(tokens.textPrimary)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(tokens.textMuted)
                }
            }
            Spacer(minLength: SideClickTokens.Space.xs)
            control()
        }
        .frame(minHeight: 40)
    }
}

/// Primary accent button style (press scale 0.96, disabled never scales, WCAG `onAccent` text).
struct SCPrimaryButtonStyle: ButtonStyle {
    let tokens: SideClickTokens
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(isEnabled ? tokens.onAccent : tokens.textMuted)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous)
                    .fill(isEnabled ? tokens.accent.opacity(configuration.isPressed ? 0.88 : 1.0) : tokens.surfaceControl)
            )
            .overlay {
                if !isEnabled {
                    RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous)
                        .stroke(tokens.borderSubtle, lineWidth: 1)
                }
            }
            .scaleEffect((configuration.isPressed && isEnabled && !reduceMotion) ? 0.96 : 1.0)
            .animation(
                SideClickTokens.Motion.resolve(SideClickTokens.Motion.snappy, reduceMotion: reduceMotion),
                value: configuration.isPressed
            )
            .opacity(isEnabled ? 1.0 : 0.72)
    }
}

/// Secondary neutral/ghost button style.
struct SCSecondaryButtonStyle: ButtonStyle {
    let tokens: SideClickTokens
    var isGhost: Bool = false
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(tokens.textPrimary)
            .padding(.horizontal, isGhost ? 10 : 12)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous)
                    .fill(isGhost ? (configuration.isPressed ? tokens.surfaceControl : .clear) : tokens.surfaceControl.opacity(configuration.isPressed ? 0.8 : 1.0))
            )
            .overlay {
                if !isGhost {
                    RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous)
                        .stroke(tokens.borderSubtle, lineWidth: 1)
                }
            }
            .scaleEffect((configuration.isPressed && isEnabled && !reduceMotion) ? 0.96 : 1.0)
            .animation(
                SideClickTokens.Motion.resolve(SideClickTokens.Motion.snappy, reduceMotion: reduceMotion),
                value: configuration.isPressed
            )
            .opacity(isEnabled ? 1.0 : 0.55)
    }
}

/// 8-swatch accent color picker (default Studio Violet, zero transition animation during color switch).
struct SCAccentSwatchPicker: View {
    @Binding var selection: AppAccentColor
    let tokens: SideClickTokens

    var body: some View {
        HStack(spacing: 10) {
            ForEach(AppAccentColor.allCases) { option in
                let isSelected = (selection == option)
                let color = option.swiftUIColor(isDark: tokens.isDark)
                Button {
                    selection = option
                } label: {
                    ZStack {
                        if isSelected {
                            Circle()
                                .stroke(color, lineWidth: 2)
                                .frame(width: 28, height: 28)
                        }
                        Circle()
                            .fill(color)
                            .frame(width: 20, height: 20)
                            .overlay {
                                Circle()
                                    .stroke(tokens.borderSubtle, lineWidth: 1)
                            }
                    }
                    .frame(width: 28, height: 28)
                    .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help(option.title)
                .accessibilityLabel(option.title)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }
}

// MARK: - Studio v2.0 Primitives (1:1 with code.js)

/// Shared AppKit `NSVisualEffectView` wrapper replacing 6 duplicate copies across runtimes.
struct SCVisualEffectView: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .hudWindow
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow
    var state: NSVisualEffectView.State = .active
    var appearanceName: NSAppearance.Name? = nil
    var isEmphasized: Bool = false

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = state
        view.isEmphasized = isEmphasized
        view.appearance = appearanceName.flatMap { NSAppearance(named: $0) }
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.state = state
        nsView.isEmphasized = isEmphasized
        nsView.appearance = appearanceName.flatMap { NSAppearance(named: $0) }
    }
}

/// Shared searchable installed-app picker sheet backed by `AppState` cache.
struct SCAppPickerSheet: View {
    let title: String
    let searchPlaceholder: String
    let apps: [FrontmostAppInfo]
    let isLoading: Bool
    let excludedBundleIDs: Set<String>
    let tokens: SideClickTokens
    let onSelect: (FrontmostAppInfo) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var query: String = ""

    private var filteredApps: [FrontmostAppInfo] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return apps.filter { app in
            guard let bid = app.bundleIdentifier, !bid.isEmpty else { return false }
            if excludedBundleIDs.contains(bid.lowercased()) { return false }
            if needle.isEmpty { return true }
            return app.appName.lowercased().contains(needle) || bid.lowercased().contains(needle)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(tokens.textPrimary)
                Spacer()
                Button(L10n.text(.close)) { dismiss() }
                    .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
            }

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12))
                    .foregroundStyle(tokens.textMuted)
                TextField(searchPlaceholder, text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(tokens.textMuted)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(tokens.surfaceControl)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(tokens.borderSubtle, lineWidth: 1)
            }

            if isLoading && apps.isEmpty {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 220)
            } else {
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(filteredApps, id: \.bundleIdentifier) { app in
                            Button {
                                onSelect(app)
                                dismiss()
                            } label: {
                                HStack(spacing: 10) {
                                    SCAppIconBadge(
                                        displayName: app.appName,
                                        bundleIdentifier: app.bundleIdentifier,
                                        filePath: app.bundlePath,
                                        size: 24
                                    )
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(app.appName)
                                            .font(.system(size: 13, weight: .medium))
                                            .foregroundStyle(tokens.textPrimary)
                                            .lineLimit(1)
                                        if let bid = app.bundleIdentifier {
                                            Text(bid)
                                                .font(.system(size: 11))
                                                .foregroundStyle(tokens.textMuted)
                                                .lineLimit(1)
                                        }
                                    }
                                    Spacer()
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .frame(minHeight: 260, maxHeight: 360)
            }
        }
        .padding(18)
        .frame(width: 460)
        .background(tokens.surfaceCardElevated)
    }
}

/// Thread-safe bounded icon cache avoiding repeated synchronous LaunchServices lookups in SwiftUI lists.
@MainActor
private enum SCAppIconCache {
    static let cache: NSCache<NSString, NSImage> = {
        let c = NSCache<NSString, NSImage>()
        c.countLimit = 256
        return c
    }()

    static func icon(bundleIdentifier: String?, filePath: String?) -> NSImage? {
        let keyString = (filePath?.isEmpty == false ? filePath : nil) ?? bundleIdentifier ?? ""
        guard !keyString.isEmpty else { return nil }
        let key = keyString as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }
        let resolved: NSImage?
        if let filePath, FileManager.default.fileExists(atPath: filePath) {
            resolved = NSWorkspace.shared.icon(forFile: filePath)
        } else if let bundleIdentifier, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) {
            resolved = NSWorkspace.shared.icon(forFile: url.path)
        } else {
            resolved = nil
        }
        if let resolved {
            cache.setObject(resolved, forKey: key)
        }
        return resolved
    }
}

/// 11pt semibold uppercase section kicker (`POINTING`, `SCROLLING`, `APPEARANCE`, etc.).
struct SCSectionOverline: View {
    let title: String
    let tokens: SideClickTokens

    var body: some View {
        Text(title.uppercased())
            .font(.system(size: 11, weight: .semibold))
            .tracking(0.6)
            .foregroundStyle(tokens.textMuted)
    }
}

/// 1pt hairline divider separating rows inside a Studio card.
struct SCHairlineDivider: View {
    let tokens: SideClickTokens

    var body: some View {
        Rectangle()
            .fill(tokens.borderSubtle)
            .frame(height: 1)
    }
}

/// Inline accent dropdown label matching Logi Options+ & `code.js` (`Balanced`, `Light`).
/// macOS `Menu` supplies the single native trailing chevron automatically.
struct SCInlineDropdownLabel: View {
    let value: String
    let tokens: SideClickTokens

    var body: some View {
        Text(value)
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(tokens.accentText)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
    }
}

/// Collapsible `Advanced` disclosure card matching Screen 04 of `code.js`.
struct SCAdvancedDisclosure<Content: View>: View {
    let title: String
    var summary: String? = nil
    var badgeText: String? = nil
    let tokens: SideClickTokens
    @Binding var isExpanded: Bool
    @ViewBuilder let content: () -> Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                let anim = SideClickTokens.Motion.resolve(SideClickTokens.Motion.gentle, reduceMotion: reduceMotion)
                if let anim {
                    withAnimation(anim) { isExpanded.toggle() }
                } else {
                    isExpanded.toggle()
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(tokens.textSecondary)
                        .frame(width: 14)

                    Text(title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(tokens.textPrimary)

                    if let summary, !summary.isEmpty {
                        Text(summary)
                            .font(.system(size: 12))
                            .foregroundStyle(tokens.textMuted)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }

                    Spacer(minLength: 8)

                    if let badgeText, !badgeText.isEmpty {
                        SCStatusPill(
                            title: badgeText,
                            color: tokens.textSecondary,
                            textColor: tokens.textSecondary,
                            tokens: tokens
                        )
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 13)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isExpanded {
                SCHairlineDivider(tokens: tokens)
                    .padding(.horizontal, 18)

                VStack(alignment: .leading, spacing: 14) {
                    content()
                }
                .padding(18)
                .transition(.opacity)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: SideClickTokens.Radius.lg - 2, style: .continuous)
                .fill(tokens.surfaceCard)
        )
        .overlay {
            RoundedRectangle(cornerRadius: SideClickTokens.Radius.lg - 2, style: .continuous)
                .stroke(tokens.borderSubtle, lineWidth: 1)
        }
    }
}

/// Real macOS app icon badge with AA-verified monogram fallback.
struct SCAppIconBadge: View {
    let displayName: String
    var bundleIdentifier: String? = nil
    var filePath: String? = nil
    var size: CGFloat = 24

    private var appIcon: NSImage? {
        SCAppIconCache.icon(bundleIdentifier: bundleIdentifier, filePath: filePath)
    }

    private var fallbackColor: Color {
        let palette: [Color] = [
            Color(red: 0x1D / 255.0, green: 0x5F / 255.0, blue: 0xD6 / 255.0),
            Color(red: 0x6D / 255.0, green: 0x4A / 255.0, blue: 0xFF / 255.0),
            Color(red: 0x05 / 255.0, green: 0x6F / 255.0, blue: 0x8C / 255.0),
            Color(red: 0x15 / 255.0, green: 0x7A / 255.0, blue: 0x46 / 255.0),
            Color(red: 0x9A / 255.0, green: 0x5B / 255.0, blue: 0x00 / 255.0),
            Color(red: 0xBE / 255.0, green: 0x1E / 255.0, blue: 0x63 / 255.0)
        ]
        let hash = abs(displayName.unicodeScalars.reduce(0) { $0 &+ Int($1.value) })
        return palette[hash % palette.count]
    }

    private var monogram: String {
        let trimmed = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        return String(trimmed.prefix(2)).capitalized
    }

    var body: some View {
        if let icon = appIcon {
            Image(nsImage: icon)
                .resizable()
                .interpolation(.high)
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                    .fill(fallbackColor)
                Text(monogram.isEmpty ? "Ap" : monogram)
                    .font(.system(size: max(10, size * 0.42), weight: .semibold))
                    .foregroundStyle(.white)
            }
            .frame(width: size, height: size)
        }
    }
}

/// Full-width capsule control button for the sidebar 3-tier device status card.
/// macOS 13+ compatible, zero bounce, strictly suppresses hover/press feedback when disabled.
struct SCDeviceControlButtonStyle: ButtonStyle {
    let tokens: SideClickTokens
    let isPaused: Bool
    let isHovered: Bool
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let activeFill: Color = {
            if !isEnabled {
                return tokens.surfaceControl.opacity(tokens.isDark ? 0.50 : 0.60)
            }
            if isPaused {
                return configuration.isPressed
                    ? tokens.accentSoft.opacity(0.78)
                    : (isHovered ? tokens.accentSoft.opacity(0.92) : tokens.accentSoft)
            }
            return tokens.surfaceControl.opacity(
                configuration.isPressed ? 0.78 : (isHovered ? 0.92 : 1.0)
            )
        }()

        let activeBorder: Color = {
            if !isEnabled {
                return tokens.borderSubtle.opacity(0.60)
            }
            if isPaused {
                return tokens.accentBorder
            }
            return isHovered ? tokens.borderStrong : tokens.borderSubtle
        }()

        let activeForeground: Color = {
            if !isEnabled { return tokens.textMuted }
            return isPaused ? tokens.accentText : tokens.textPrimary
        }()

        configuration.label
            .foregroundStyle(activeForeground)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: 28)
            .background(Capsule().fill(activeFill))
            .overlay {
                Capsule().stroke(activeBorder, lineWidth: 1)
            }
            .scaleEffect((configuration.isPressed && isEnabled && !reduceMotion) ? 0.96 : 1.0)
            .animation(
                SideClickTokens.Motion.resolve(SideClickTokens.Motion.snappy, reduceMotion: reduceMotion),
                value: configuration.isPressed
            )
            .opacity(isEnabled ? 1.0 : 0.72)
            .contentShape(Capsule())
    }
}

