import AppKit
import SideClickCore
import SwiftUI

/// Radyal Uygulama Tekerleği (App Wheel) için canlı durum modeli.
@MainActor
public final class RadialWheelViewModel: ObservableObject {
    @Published public var entries: [RadialResolvedEntry] = []
    @Published public var selectedIndex: Int?
    @Published public var activeSourceMode: RadialWheelSourceMode = .customItems
    @Published public var config: RadialLauncherConfig = RadialLauncherConfig()
    @Published public var dynamicModesConfig: AppWheelDynamicModesConfig = AppWheelDynamicModesConfig()
    @Published public var downloadsAccessStatus: DownloadsAccessStatus = .inactive
    @Published public var theme: ThemeConfig = ThemeConfig()
    @Published public var icons: [UUID: NSImage] = [:]

    public var onSelectEntry: ((Int) -> Void)?
    public var onCancel: (() -> Void)?
    public var onToggleSourceMode: (() -> Void)?

    public init() {}

    public func refreshIcons() {
        var loaded: [UUID: NSImage] = [:]
        loaded.reserveCapacity(entries.count)
        let cache = WheelIconCache.shared
        for entry in entries {
            if let url = entry.resolvedURL {
                loaded[entry.id] = cache.icon(for: url)
            }
        }
        self.icons = loaded
    }
}

/// Launchy esinli buzlu cam dairesel halka (Donut) görünümü.
public struct RadialWheelView: View {
    @ObservedObject var viewModel: RadialWheelViewModel
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public static let canvasPadding: CGFloat = 38.0

    public init(viewModel: RadialWheelViewModel) {
        self.viewModel = viewModel
    }

    private var diameter: CGFloat {
        CGFloat(viewModel.config.diameter)
    }

    private var outerRadius: CGFloat {
        diameter / 2.0
    }

    private var innerRadius: CGFloat {
        max(34.0, outerRadius - CGFloat(viewModel.config.ringThickness))
    }

    private var ringMidRadius: CGFloat {
        (outerRadius + innerRadius) / 2.0
    }

    private var canvasSize: CGFloat {
        diameter + (Self.canvasPadding * 2.0)
    }

    private var tokens: SideClickTokens {
        SideClickTokens.resolve(
            theme: viewModel.theme,
            colorScheme: colorScheme,
            contrast: contrast
        )
    }

    private var accentColor: Color {
        tokens.accent
    }

    private var selectedEntry: RadialResolvedEntry? {
        guard let idx = viewModel.selectedIndex,
              idx >= 0,
              idx < viewModel.entries.count else {
            return nil
        }
        return viewModel.entries[idx]
    }

    public var body: some View {
        ZStack {
            // 1. Statik buzlu cam Donut gövdesi (Equatable: hover değişimlerinde NSVisualEffectView yeniden çizilmez)
            ZStack {
                RadialWheelStaticBackdrop(
                    diameter: diameter,
                    innerRadius: innerRadius,
                    outerRadius: outerRadius,
                    sliceCount: viewModel.entries.count,
                    isDark: colorScheme == .dark
                )
                .equatable()

                // Seçili dilim vurgusu (accent parlaması)
                if let idx = viewModel.selectedIndex, !viewModel.entries.isEmpty {
                    selectedSliceHighlight(index: idx, total: viewModel.entries.count)
                        .animation(
                            viewModel.config.animateSelectionChanges
                                ? SideClickTokens.Motion.resolve(SideClickTokens.Motion.wheelSliceHover, reduceMotion: reduceMotion)
                                : nil,
                            value: viewModel.selectedIndex
                        )
                }
            }

            // 2. Dilim ikonları ve çalışan uygulama durum noktaları
            if viewModel.entries.isEmpty {
                emptyCenterBadge
            } else {
                ForEach(Array(viewModel.entries.enumerated()), id: \.element.id) { idx, entry in
                    let offset = RadialWheelMath.itemOffset(
                        index: idx,
                        total: viewModel.entries.count,
                        ringMidRadius: Double(ringMidRadius)
                    )
                    let isSelected = (viewModel.selectedIndex == idx)

                    sliceIconView(entry: entry, index: idx, isSelected: isSelected)
                        .offset(x: offset.x, y: offset.y)
                        .contentShape(Circle())
                        .onTapGesture {
                            // Downloads modunda tıklama/⌥+tık/sürükle NSEvent üzerinden yönetilir; diğer modlarda doğrudan seç.
                            if viewModel.activeSourceMode != .downloads {
                                viewModel.onSelectEntry?(idx)
                            }
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel(entry.item.displayName)
                        .accessibilityValue(statusBadgeText(for: entry))
                        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
                        .accessibilityAction {
                            viewModel.onSelectEntry?(idx)
                        }
                }

                // 3. Merkez delik etiketi (Seçili öğe adı veya İptal / Mod göstergesi)
                if viewModel.config.showCenterLabel {
                    centerHoleView
                        .frame(width: (innerRadius * 2.0) - 10, height: (innerRadius * 2.0) - 10)
                        .contentShape(Circle())
                        .onTapGesture {
                            viewModel.onCancel?()
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel(selectedEntry?.item.displayName ?? L10n.text(.wheelCenterCancelHint))
                        .accessibilityAddTraits(.isButton)
                        .accessibilityAction {
                            viewModel.onCancel?()
                        }
                }
            }

            // 4. Alt kısayol & mod göstergesi hapı
            VStack {
                Spacer()
                bottomModePill
            }
            .frame(width: canvasSize, height: canvasSize - 4)
        }
        .frame(width: canvasSize, height: canvasSize)
        .preferredColorScheme(viewModel.theme.preferredColorScheme)
    }

    @ViewBuilder
    private func selectedSliceHighlight(index: Int, total: Int) -> some View {
        let centerAngle = RadialWheelMath.sliceCenterAngle(index: index, total: total)
        let step = (2.0 * Double.pi) / Double(max(1, total))
        let halfStep = step / 2.0
        let angularInset = total > 1 ? 0.018 : 0.0

        AnnularWedgeShape(
            startAngle: Angle(radians: centerAngle - halfStep + angularInset),
            endAngle: Angle(radians: centerAngle + halfStep - angularInset),
            innerRadius: innerRadius + 2.5,
            outerRadius: outerRadius - 2.5
        )
        .fill(
            LinearGradient(
                colors: [
                    accentColor.opacity(colorScheme == .dark ? 0.36 : 0.30),
                    accentColor.opacity(colorScheme == .dark ? 0.20 : 0.16)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .overlay {
            AnnularWedgeShape(
                startAngle: Angle(radians: centerAngle - halfStep + angularInset),
                endAngle: Angle(radians: centerAngle + halfStep - angularInset),
                innerRadius: innerRadius + 2.5,
                outerRadius: outerRadius - 2.5
            )
            .stroke(accentColor.opacity(0.78), lineWidth: 1.5)
        }
        .frame(width: diameter, height: diameter)
    }

    @ViewBuilder
    private func sliceIconView(entry: RadialResolvedEntry, index: Int, isSelected: Bool) -> some View {
        let iconDim = CGFloat(viewModel.config.iconSize)
        let scale: CGFloat = (!reduceMotion && isSelected) ? 1.15 : 1.0
        let opacity: Double = !entry.isInstalled ? 0.42 : (entry.isHidden ? 0.58 : 1.0)

        VStack(spacing: 3) {
            ZStack(alignment: .bottomTrailing) {
                if let clip = entry.clipboardEntry {
                    clipboardSliceCard(clip: clip, index: index, iconDim: iconDim, isSelected: isSelected)
                } else if let nsImage = viewModel.icons[entry.id] {
                    Image(nsImage: nsImage)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: iconDim, height: iconDim)
                        .shadow(color: Color.black.opacity(tokens.isDark ? 0.35 : 0.16), radius: 3, x: 0, y: 1)
                } else {
                    Image(systemName: fallbackSymbol(for: entry.item.kind))
                        .font(.system(size: iconDim * 0.62, weight: .semibold))
                        .foregroundStyle(isSelected ? accentColor : .primary)
                        .frame(width: iconDim, height: iconDim)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Color.primary.opacity(0.10))
                        )
                        .accessibilityHidden(true)
                }

                if !entry.isInstalled {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(tokens.statusWarning)
                        .padding(2)
                        .background(Circle().fill(Color.black.opacity(0.75)))
                        .accessibilityHidden(true)
                }
            }
            .opacity(opacity)
            .scaleEffect(scale)

            // Pano/İndirilenler modunda veya kullanıcı açık bıraktıysa kısa etiket göster
            if viewModel.config.showAppNames || viewModel.activeSourceMode == .clipboard || viewModel.activeSourceMode == .downloads {
                Text(entry.item.displayName)
                    .font(.system(size: 11, weight: isSelected ? .bold : .medium, design: .rounded))
                    .foregroundStyle(isSelected ? .primary : .secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(maxWidth: max(64, iconDim + 24))
                    .padding(.horizontal, 4)
                    .padding(.vertical, 1)
                    .background(
                        Capsule()
                            .fill(colorScheme == .dark ? Color.black.opacity(0.55) : Color.white.opacity(0.78))
                    )
            }

            // Çalışan (dolu daire) / gizli (boş halkalı daire) durum noktası
            if viewModel.config.showRunningDots && viewModel.activeSourceMode != .clipboard && viewModel.activeSourceMode != .downloads {
                if entry.isRunning {
                    if entry.isHidden {
                        Circle()
                            .strokeBorder(tokens.statusWarning, lineWidth: 1.5)
                            .frame(width: 6, height: 6)
                            .accessibilityHidden(true)
                    } else {
                        Circle()
                            .fill(tokens.statusPositive)
                            .frame(width: 6, height: 6)
                            .accessibilityHidden(true)
                    }
                } else {
                    Color.clear.frame(width: 6, height: 6)
                }
            }
        }
        .animation(
            (!reduceMotion && viewModel.config.animateSelectionChanges) ? .easeOut(duration: 0.10) : nil,
            value: isSelected
        )
    }

    @ViewBuilder
    private func clipboardSliceCard(clip: ClipboardHistoryEntry, index: Int, iconDim: CGFloat, isSelected: Bool) -> some View {
        ZStack(alignment: .topTrailing) {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(isSelected ? accentColor.opacity(0.24) : Color.primary.opacity(0.10))
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(isSelected ? accentColor : Color.white.opacity(0.18), lineWidth: 1)
                )

            Image(systemName: "doc.on.clipboard.fill")
                .font(.system(size: iconDim * 0.44, weight: .semibold))
                .foregroundStyle(isSelected ? accentColor : .primary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityHidden(true)

            Text("\(index + 1)")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
                .padding(.horizontal, 5)
                .padding(.vertical, 1)
                .background(Capsule().fill(accentColor.opacity(0.92)))
                .offset(x: 4, y: -4)
        }
        .frame(width: iconDim * 0.92, height: iconDim * 0.92)
    }

    @ViewBuilder
    private var centerHoleView: some View {
        VStack(spacing: 3) {
            if let entry = selectedEntry {
                if let clip = entry.clipboardEntry {
                    Text(clip.previewText)
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(.primary)
                        .lineLimit(4)
                        .multilineTextAlignment(.center)
                        .minimumScaleFactor(0.9)

                    Text(viewModel.dynamicModesConfig.clipboardAutoPaste
                         ? L10n.text(.wheelClipboardCenterBadge)
                         : L10n.text(.wheelClipboardCopyOnlyBadge))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(accentColor)
                        .lineLimit(1)
                } else {
                    Text(entry.item.displayName)
                        .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                        .minimumScaleFactor(0.88)

                    Text(statusBadgeText(for: entry))
                        .font(.system(size: 11, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(statusBadgeColor(for: entry))
                        .lineLimit(1)
                }
            } else {
                Image(systemName: viewModel.activeSourceMode.sfSymbolName)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(accentColor)
                    .accessibilityHidden(true)

                Text(L10n.text(.wheelCenterCancelHint))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background {
            Circle()
                .fill(
                    colorScheme == .dark
                        ? Color.black.opacity(0.44)
                        : Color.white.opacity(0.68)
                )
        }
    }

    private var emptyCenterBadge: some View {
        VStack(spacing: 5) {
            Image(systemName: viewModel.activeSourceMode.sfSymbolName)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(emptyStateText)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 210)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(colorScheme == .dark ? Color.black.opacity(0.62) : Color.white.opacity(0.82))
        )
    }

    private var emptyStateText: String {
        switch viewModel.activeSourceMode {
        case .customItems, .runningApps:
            return L10n.text(.wheelEmptyRunningApps)
        case .clipboard:
            return L10n.text(.wheelEmptyClipboard)
        case .downloads:
            if viewModel.downloadsAccessStatus == .permissionDenied {
                return L10n.text(.wheelDownloadsPermissionDenied)
            }
            return L10n.text(.wheelEmptyDownloads)
        }
    }

    private var bottomModePill: some View {
        HStack(spacing: 6) {
            Button {
                viewModel.onToggleSourceMode?()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: viewModel.activeSourceMode.sfSymbolName)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(accentColor)
                        .accessibilityHidden(true)
                    Text(viewModel.activeSourceMode.title)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.primary)
                }
            }
            .buttonStyle(.plain)

            Text("•")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)

            Text(viewModel.activeSourceMode == .downloads
                 ? L10n.text(.wheelDownloadsDragHint)
                 : L10n.text(.wheelKeyboardLegend))
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background {
            Capsule()
                .fill(
                    colorScheme == .dark
                        ? Color.black.opacity(0.58)
                        : Color.white.opacity(0.76)
                )
        }
        .overlay {
            Capsule()
                .stroke(Color.white.opacity(colorScheme == .dark ? 0.16 : 0.45), lineWidth: 0.8)
        }
    }

    private func fallbackSymbol(for kind: RadialWheelItemKind) -> String {
        switch kind {
        case .application: return "app.dashed"
        case .folder: return "folder.fill"
        case .file: return "doc.fill"
        }
    }

    private func statusBadgeText(for entry: RadialResolvedEntry) -> String {
        if let dl = entry.downloadEntry, !dl.isDirectory, dl.fileSizeBytes > 0 {
            return ByteCountFormatter.string(fromByteCount: dl.fileSizeBytes, countStyle: .file)
        }
        if !entry.isInstalled {
            return L10n.text(.wheelStatusInstalledMissing)
        }
        switch entry.item.kind {
        case .folder, .file:
            return L10n.wheelItemKind(entry.item.kind)
        case .application:
            if entry.isHidden { return L10n.text(.wheelCenterHiddenBadge) }
            if entry.isRunning { return L10n.text(.wheelCenterRunningBadge) }
            return L10n.wheelItemKind(.application)
        }
    }

    private func statusBadgeColor(for entry: RadialResolvedEntry) -> Color {
        if !entry.isInstalled { return tokens.statusWarning }
        if entry.isHidden { return tokens.statusWarning }
        if entry.isRunning { return tokens.statusPositive }
        return .secondary
    }
}

/// Dış daireden iç daireyi çıkaran Even-Odd Donut şekli.
public struct DonutShape: Shape {
    public let innerRadius: CGFloat
    public let outerRadius: CGFloat

    public init(innerRadius: CGFloat, outerRadius: CGFloat) {
        self.innerRadius = innerRadius
        self.outerRadius = outerRadius
    }

    public func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        var path = Path()
        path.addEllipse(in: CGRect(
            x: center.x - outerRadius,
            y: center.y - outerRadius,
            width: outerRadius * 2,
            height: outerRadius * 2
        ))
        path.addEllipse(in: CGRect(
            x: center.x - innerRadius,
            y: center.y - innerRadius,
            width: innerRadius * 2,
            height: innerRadius * 2
        ))
        return path
    }
}

/// Halka üzerinde tek bir seçili dilimi çizen yay şekli.
public struct AnnularWedgeShape: Shape {
    public let startAngle: Angle
    public let endAngle: Angle
    public let innerRadius: CGFloat
    public let outerRadius: CGFloat

    public init(startAngle: Angle, endAngle: Angle, innerRadius: CGFloat, outerRadius: CGFloat) {
        self.startAngle = startAngle
        self.endAngle = endAngle
        self.innerRadius = innerRadius
        self.outerRadius = outerRadius
    }

    public func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        var path = Path()
        let span = abs(endAngle.radians - startAngle.radians)
        if span >= (2.0 * Double.pi) - 0.001 {
            path.addArc(center: center, radius: outerRadius, startAngle: .zero, endAngle: .radians(2.0 * .pi), clockwise: false)
            path.addArc(center: center, radius: innerRadius, startAngle: .radians(2.0 * .pi), endAngle: .zero, clockwise: true)
            path.closeSubpath()
            return path
        }
        path.addArc(center: center, radius: outerRadius, startAngle: startAngle, endAngle: endAngle, clockwise: false)
        path.addArc(center: center, radius: innerRadius, startAngle: endAngle, endAngle: startAngle, clockwise: true)
        path.closeSubpath()
        return path
    }
}

/// Dilimler arasındaki ince cam çizgileri.
public struct SliceDividersShape: Shape {
    public let count: Int
    public let innerRadius: CGFloat
    public let outerRadius: CGFloat

    public init(count: Int, innerRadius: CGFloat, outerRadius: CGFloat) {
        self.count = count
        self.innerRadius = innerRadius
        self.outerRadius = outerRadius
    }

    public func path(in rect: CGRect) -> Path {
        var path = Path()
        guard count > 1 else { return path }
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let step = (2.0 * Double.pi) / Double(count)
        let startBase = (-Double.pi / 2.0) - (step / 2.0)
        for i in 0..<count {
            let angle = startBase + (Double(i) * step)
            let p1 = CGPoint(
                x: center.x + CGFloat(cos(angle)) * innerRadius,
                y: center.y + CGFloat(sin(angle)) * innerRadius
            )
            let p2 = CGPoint(
                x: center.x + CGFloat(cos(angle)) * outerRadius,
                y: center.y + CGFloat(sin(angle)) * outerRadius
            )
            path.move(to: p1)
            path.addLine(to: p2)
        }
        return path
    }
}

private struct RadialWheelStaticBackdrop: View, Equatable {
    let diameter: CGFloat
    let innerRadius: CGFloat
    let outerRadius: CGFloat
    let sliceCount: Int
    let isDark: Bool

    var body: some View {
        ZStack {
            RadialVisualEffectBlur()
                .frame(width: diameter, height: diameter)
                .clipShape(
                    DonutShape(innerRadius: innerRadius, outerRadius: outerRadius),
                    style: FillStyle(eoFill: true)
                )

            DonutShape(innerRadius: innerRadius, outerRadius: outerRadius)
                .fill(
                    isDark ? Color.black.opacity(0.28) : Color.white.opacity(0.36),
                    style: FillStyle(eoFill: true)
                )
                .frame(width: diameter, height: diameter)

            if sliceCount > 1 {
                SliceDividersShape(
                    count: sliceCount,
                    innerRadius: innerRadius + 2,
                    outerRadius: outerRadius - 2
                )
                .stroke(
                    Color.white.opacity(isDark ? 0.08 : 0.25),
                    lineWidth: 1
                )
                .frame(width: diameter, height: diameter)
            }

            Circle()
                .stroke(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(isDark ? 0.28 : 0.72),
                            Color.white.opacity(isDark ? 0.09 : 0.28)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.25
                )
                .frame(width: diameter, height: diameter)

            Circle()
                .stroke(
                    Color.white.opacity(isDark ? 0.16 : 0.45),
                    lineWidth: 1.0
                )
                .frame(width: innerRadius * 2.0, height: innerRadius * 2.0)
        }
        .shadow(color: Color.black.opacity(isDark ? 0.36 : 0.18), radius: 14, x: 0, y: 6)
    }
}

private struct RadialVisualEffectBlur: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        // Değişmeyen statik özellikler için her karede yeniden atama yapma.
    }
}
