import SideClickCore
import SwiftUI

/// Crisp vector glyph representing a `WindowManagerAction` inside a miniature display outline.
struct WindowActionMiniGlyph: View {
    let action: WindowManagerAction
    var accent: Color
    var size: CGSize = CGSize(width: 24, height: 16)

    var body: some View {
        let nr = action.previewNormalizedRect
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(Color.primary.opacity(0.06))
                    .overlay(
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .stroke(Color.primary.opacity(0.28), lineWidth: 1)
                    )

                if action == .tileAll || action == .tileActiveApp || action == .tileRows || action == .tileColumns {
                    let cols = action == .tileRows ? 1 : 2
                    let rows = action == .tileColumns ? 1 : 2
                    let cw = (geo.size.width - 4 - CGFloat(cols - 1) * 1.5) / CGFloat(cols)
                    let ch = (geo.size.height - 4 - CGFloat(rows - 1) * 1.5) / CGFloat(rows)
                    ForEach(0..<rows, id: \.self) { r in
                        ForEach(0..<cols, id: \.self) { c in
                            RoundedRectangle(cornerRadius: 1.2, style: .continuous)
                                .fill(accent.opacity(0.85))
                                .frame(width: max(2, cw), height: max(2, ch))
                                .offset(x: 2 + CGFloat(c) * (cw + 1.5), y: 2 + CGFloat(r) * (ch + 1.5))
                        }
                    }
                } else if action == .cascadeAll || action == .cascadeActiveApp {
                    ForEach(0..<3, id: \.self) { i in
                        RoundedRectangle(cornerRadius: 1.2, style: .continuous)
                            .fill(accent.opacity(0.45 + Double(i) * 0.25))
                            .frame(width: geo.size.width * 0.48, height: geo.size.height * 0.48)
                            .offset(x: 2 + CGFloat(i) * 3, y: 2 + CGFloat(i) * 2)
                    }
                } else {
                    RoundedRectangle(cornerRadius: 1.4, style: .continuous)
                        .fill(accent.opacity(0.9))
                        .frame(
                            width: max(3, (geo.size.width - 3) * nr.width),
                            height: max(3, (geo.size.height - 3) * nr.height)
                        )
                        .offset(
                            x: 1.5 + (geo.size.width - 3) * nr.minX,
                            y: 1.5 + (geo.size.height - 3) * nr.minY
                        )
                }
            }
        }
        .frame(width: size.width, height: size.height)
        .accessibilityHidden(true)
    }
}

/// Miniature macOS desktop backdrop with menu bar, subtle wallpaper gradient, and dock dots.
struct MacDesktopMiniFrame<Content: View>: View {
    let tokens: SideClickTokens
    var isPortrait: Bool = false
    @ViewBuilder let content: (CGSize) -> Content

    var body: some View {
        ZStack {
            LinearGradient(
                colors: tokens.isDark
                    ? [Color(red: 0.14, green: 0.18, blue: 0.28), Color(red: 0.11, green: 0.21, blue: 0.23)]
                    : [Color(red: 0.84, green: 0.89, blue: 0.96), Color(red: 0.80, green: 0.90, blue: 0.88)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            VStack(spacing: 0) {
                // Mini Menu Bar
                HStack(spacing: 4) {
                    Circle().fill(Color.primary.opacity(0.45)).frame(width: 4, height: 4)
                    Capsule().fill(Color.primary.opacity(0.32)).frame(width: 14, height: 2.5)
                    Capsule().fill(Color.primary.opacity(0.20)).frame(width: 10, height: 2.5)
                    Spacer()
                    Capsule().fill(Color.primary.opacity(0.22)).frame(width: 8, height: 2.5)
                    Capsule().fill(Color.primary.opacity(0.22)).frame(width: 12, height: 2.5)
                }
                .padding(.horizontal, 8)
                .frame(height: 12)
                .background(Color.primary.opacity(0.08))

                // Usable desktop area
                GeometryReader { geo in
                    content(geo.size)
                }

                // Mini Dock
                HStack(spacing: 4) {
                    ForEach(0..<(isPortrait ? 4 : 6), id: \.self) { _ in
                        RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                            .fill(Color.primary.opacity(0.32))
                            .frame(width: 9, height: 9)
                    }
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(Color.primary.opacity(0.14))
                        .overlay(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .stroke(Color.primary.opacity(0.16), lineWidth: 0.5)
                        )
                )
                .padding(.bottom, 5)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(tokens.borderStrong, lineWidth: 1)
        )
    }
}

/// Live preview stage showing the exact target geometry, gaps, split ratios, Todo lane, and repeat cycling.
struct LiveActionPreviewStage: View {
    let action: WindowManagerAction
    let config: WindowManagerConfig
    let tokens: SideClickTokens
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var cycleIndex: Int = 0

    private var previewRectTopDown: CGRect {
        let virtualBounds = CGRect(x: 0, y: 0, width: 1000, height: 600)
        let todoReserved: CGFloat? = config.todoModeEnabled ? WindowGeometryEngine.todoSidebarWidth(in: virtualBounds, config: config) : nil
        let ctx = WindowPlacementContext(
            currentFrame: CGRect(x: 200, y: 120, width: 600, height: 360),
            visibleFrame: virtualBounds,
            lastAction: cycleIndex > 0 ? action : nil,
            repeatIndex: max(0, cycleIndex - 1)
        )
        let appKit = WindowGeometryEngine.calculate(
            action: action,
            context: ctx,
            config: config,
            todoReservedWidth: todoReserved,
            applyRepeatCycle: cycleIndex > 0
        )?.targetFrame ?? CGRect(x: 0, y: 0, width: 500, height: 600)

        // Normalize to top-left origin 0...1
        return CGRect(
            x: appKit.minX / virtualBounds.width,
            y: (virtualBounds.maxY - appKit.maxY) / virtualBounds.height,
            width: appKit.width / virtualBounds.width,
            height: appKit.height / virtualBounds.height
        )
    }

    var body: some View {
        HStack(spacing: 16) {
            MacDesktopMiniFrame(tokens: tokens) { size in
                let nr = previewRectTopDown
                ZStack(alignment: .topLeading) {
                    if config.todoModeEnabled {
                        let tw = size.width * (config.todoWidthUnit == .percent ? CGFloat(config.todoWidth) / 100.0 : min(0.4, CGFloat(config.todoWidth) / 1000.0))
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(tokens.statusWarning.opacity(0.22))
                            .overlay(
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .stroke(tokens.statusWarning.opacity(0.55), lineWidth: 1)
                            )
                            .frame(width: max(18, tw - 4), height: max(16, size.height - 6))
                            .offset(x: config.todoSide == .left ? 3 : size.width - max(18, tw - 4) - 3, y: 3)
                    }

                    // Simulated Footprint Window
                    footprintBox(
                        width: max(16, size.width * nr.width),
                        height: max(14, size.height * nr.height)
                    )
                    .offset(x: size.width * nr.minX, y: size.height * nr.minY)
                    .animation(
                        reduceMotion ? nil : .timingCurve(1.0 / 3.0, 1.0, 2.0 / 3.0, 1.0, duration: 0.24),
                        value: previewRectTopDown
                    )
                }
            }
            .frame(width: 248, height: 152)

            VStack(alignment: .leading, spacing: 8) {
                Text(WindowManagerStrings.text(.livePreviewStageTitle))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(tokens.textPrimary)

                HStack(spacing: 8) {
                    WindowActionMiniGlyph(action: action, accent: tokens.accent)
                    Text(WindowManagerStrings.actionTitle(action))
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(tokens.accentText)
                }

                Text(WindowManagerStrings.text(.livePreviewStageHint))
                    .font(.system(size: 12))
                    .foregroundStyle(tokens.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                if action.isRepeatablePlacement && config.repeatMode.resizes {
                    Button {
                        let count = max(2, config.cycleFractions.count)
                        cycleIndex = (cycleIndex + 1) % count
                    } label: {
                        Label(WindowManagerStrings.text(.replayCycleButton), systemImage: "arrow.triangle.2.circlepath")
                    }
                    .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
                    .onChange(of: action) { _ in cycleIndex = 0 }
                }
            }
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder
    private func footprintBox(width: CGFloat, height: CGFloat) -> some View {
        let opacity = max(0.18, min(0.85, config.footprintOpacity))
        RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(
                config.footprintStyle == .solid
                    ? tokens.accent.opacity(opacity)
                    : (tokens.isDark ? Color.white.opacity(opacity * 0.45) : tokens.accent.opacity(opacity * 0.55))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(tokens.accent, lineWidth: max(1, CGFloat(config.footprintBorderWidth)))
            )
            .frame(width: width, height: height)
    }
}

/// Interactive drag-to-snap simulator inside the Snap Areas subtab.
struct InteractiveDragSnapSimulator: View {
    let config: WindowManagerConfig
    let tokens: SideClickTokens
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var windowCenter: CGPoint = CGPoint(x: 0.5, y: 0.46)
    @State private var matchedSnap: SnapEdgeMatch?
    @State private var previewRectTopDown: CGRect?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(WindowManagerStrings.text(.dragSimulatorTitle))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(tokens.textPrimary)
                    Text(WindowManagerStrings.text(.dragSimulatorHint))
                        .font(.system(size: 11))
                        .foregroundStyle(tokens.textSecondary)
                }
                Spacer()
                if let matchedSnap {
                    SCStatusPill(
                        title: WindowManagerStrings.actionTitle(matchedSnap.action),
                        color: tokens.accent,
                        textColor: tokens.accentText,
                        tokens: tokens
                    )
                }
                Button(WindowManagerStrings.text(.dragSimulatorReset)) {
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) {
                        windowCenter = CGPoint(x: 0.5, y: 0.46)
                        matchedSnap = nil
                        previewRectTopDown = nil
                    }
                }
                .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
            }

            MacDesktopMiniFrame(tokens: tokens) { size in
                ZStack(alignment: .topLeading) {
                    if let pr = previewRectTopDown {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(tokens.accent.opacity(config.footprintStyle == .solid ? 0.34 : 0.22))
                            .overlay(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .stroke(tokens.accent, lineWidth: max(1, CGFloat(config.footprintBorderWidth)))
                            )
                            .frame(
                                width: max(14, size.width * pr.width),
                                height: max(14, size.height * pr.height)
                            )
                            .offset(x: size.width * pr.minX, y: size.height * pr.minY)
                            .animation(
                                reduceMotion ? nil : .timingCurve(1.0 / 3.0, 1.0, 2.0 / 3.0, 1.0, duration: 0.18),
                                value: pr
                            )
                    }

                    // Draggable miniature window card
                    let winW: CGFloat = 92
                    let winH: CGFloat = 62
                    VStack(spacing: 0) {
                        HStack(spacing: 3) {
                            Circle().fill(Color.red.opacity(0.75)).frame(width: 5, height: 5)
                            Circle().fill(Color.yellow.opacity(0.75)).frame(width: 5, height: 5)
                            Circle().fill(Color.green.opacity(0.75)).frame(width: 5, height: 5)
                            Spacer()
                        }
                        .padding(.horizontal, 6)
                        .frame(height: 14)
                        .background(Color.primary.opacity(0.06))
                        Spacer()
                        Image(systemName: "arrow.up.and.down.and.arrow.left.and.right")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(tokens.textSecondary)
                        Spacer()
                    }
                    .frame(width: winW, height: winH)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(tokens.surfaceCardElevated)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .stroke(tokens.borderStrong, lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.18), radius: 6, y: 2)
                    .position(
                        x: min(max(winW * 0.5, windowCenter.x * size.width), size.width - winW * 0.5),
                        y: min(max(winH * 0.5, windowCenter.y * size.height), size.height - winH * 0.5)
                    )
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                let nx = min(1, max(0, value.location.x / max(1, size.width)))
                                let ny = min(1, max(0, value.location.y / max(1, size.height)))
                                windowCenter = CGPoint(x: nx, y: ny)
                                evaluateSnap(normTopDown: CGPoint(x: nx, y: ny))
                            }
                            .onEnded { _ in
                                if let pr = previewRectTopDown {
                                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                                        windowCenter = CGPoint(x: pr.midX, y: pr.midY)
                                    }
                                }
                            }
                    )
                }
            }
            .frame(height: 178)
        }
    }

    private func evaluateSnap(normTopDown pt: CGPoint) {
        let virt = CGRect(x: 0, y: 0, width: 1000, height: 600)
        // Convert top-down normalized to AppKit virtual coordinate
        let appKitPt = CGPoint(x: pt.x * virt.width, y: (1.0 - pt.y) * virt.height)
        var simCfg = config
        simCfg.snapEdgeMarginPx = max(48, config.snapEdgeMarginPx * 3)
        if let match = SnapEdgeDetector.resolveAction(cursor: appKitPt, in: virt, config: simCfg, priorAction: matchedSnap?.action) {
            matchedSnap = match
            if let res = WindowGeometryEngine.calculate(
                action: match.action,
                context: WindowPlacementContext(currentFrame: virt, visibleFrame: virt),
                config: config,
                applyRepeatCycle: false
            ) {
                let f = res.targetFrame
                previewRectTopDown = CGRect(
                    x: f.minX / virt.width,
                    y: (virt.maxY - f.maxY) / virt.height,
                    width: f.width / virt.width,
                    height: f.height / virt.height
                )
            }
        } else {
            matchedSnap = nil
            previewRectTopDown = nil
        }
    }
}

/// Compact macOS display diagram rendered in the center of the 3x3 snap area grid.
struct MacDesktopMiniGraphic: View {
    let isPortrait: Bool
    let tokens: SideClickTokens

    var body: some View {
        MacDesktopMiniFrame(tokens: tokens, isPortrait: isPortrait) { _ in
            Color.clear
        }
        .frame(width: isPortrait ? 66 : 112, height: isPortrait ? 112 : 68)
        .accessibilityHidden(true)
    }
}

/// Illustrated two-pane diagram demonstrating Layout Helper neighbor selection.
struct LayoutHelperAnimatedDiagram: View {
    let tokens: SideClickTokens
    @State private var selectedIndex: Int = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                mockWindow(title: "Notes", accent: tokens.accent)
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(tokens.surfaceCardElevated)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(tokens.borderSubtle, lineWidth: 1)
                        )
                    VStack(spacing: 8) {
                        Button {
                            selectedIndex = 0
                        } label: {
                            mockWindow(title: "Browser", accent: selectedIndex == 0 ? tokens.accent : tokens.textMuted)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .stroke(selectedIndex == 0 ? tokens.accent : .clear, lineWidth: 1.5)
                                )
                        }
                        .buttonStyle(.plain)

                        Button {
                            selectedIndex = 1
                        } label: {
                            mockWindow(title: "Mail", accent: selectedIndex == 1 ? tokens.accent : tokens.textMuted)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .stroke(selectedIndex == 1 ? tokens.accent : .clear, lineWidth: 1.5)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(10)
                }
            }
            .frame(height: 128)
            Text(WindowManagerStrings.text(.layoutHelperDemoCaption))
                .font(.system(size: 11))
                .foregroundStyle(tokens.textSecondary)
        }
    }

    private func mockWindow(title: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                Circle().fill(Color.secondary.opacity(0.45)).frame(width: 4, height: 4)
                Text(title).font(.system(size: 10, weight: .medium)).foregroundStyle(tokens.textPrimary)
                Spacer()
            }
            .padding(.horizontal, 6)
            .frame(height: 16)
            .background(Color.primary.opacity(0.05))

            VStack(alignment: .leading, spacing: 4) {
                Capsule().fill(accent.opacity(0.65)).frame(width: 46, height: 4)
                Capsule().fill(Color.secondary.opacity(0.20)).frame(height: 3)
            }
            .padding(7)
            Spacer(minLength: 0)
        }
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(tokens.surfaceControl)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(tokens.borderSubtle, lineWidth: 1)
        )
    }
}
