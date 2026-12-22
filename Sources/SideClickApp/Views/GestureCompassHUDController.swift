import AppKit
import SideClickCore
import SwiftUI

/// Borderless, non-activating overlay panel that never steals key or main window focus.
@MainActor
private final class CompassHUDPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Observable bridge so `GestureCompassHUDController` can push high-frequency updates
/// into the hosted SwiftUI compass view without recreating the `NSPanel` or blur view.
@MainActor
private final class CompassHUDViewModel: ObservableObject {
    @Published var state: CompassHUDState = CompassHUDState()
    @Published var theme: ThemeConfig = ThemeConfig()
}

/// Manages the non-activating frosted-glass Gesture Compass HUD overlay (`US-4.2`).
///
/// Reuses a single transparent `NSPanel` configured to pass all pointer events through,
/// stay above regular windows across spaces/full-screen apps, and respect macOS Reduce Motion.
@MainActor
public final class GestureCompassHUDController {
    public static let defaultPanelSize = CGSize(width: 280, height: 280)
    public static let defaultScreenMargin: CGFloat = 12

    private let panelSize: CGSize
    private let screenMargin: CGFloat
    private let viewModel = CompassHUDViewModel()

    private var panel: CompassHUDPanel?
    private var animationGeneration: UInt64 = 0
    public private(set) var isShowing: Bool = false

    public init(
        panelSize: CGSize = GestureCompassHUDController.defaultPanelSize,
        screenMargin: CGFloat = GestureCompassHUDController.defaultScreenMargin
    ) {
        self.panelSize = panelSize
        self.screenMargin = screenMargin
    }

    /// Presents (or refreshes) the Gesture Compass overlay at `state.anchorPoint`.
    public func show(state: CompassHUDState, theme: ThemeConfig = ThemeConfig()) {
        animationGeneration &+= 1

        var visibleState = state
        visibleState.isVisible = true
        viewModel.theme = theme
        viewModel.state = visibleState

        let activePanel = ensurePanel()
        positionPanel(activePanel, anchorPoint: visibleState.anchorPoint)

        let wasShowing = isShowing
        let previousSlotId = viewModel.state.activeSlotId
        isShowing = true

        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if reduceMotion || wasShowing {
            activePanel.alphaValue = 1.0
            activePanel.orderFrontRegardless()
        } else {
            activePanel.alphaValue = 0.0
            activePanel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { context in
                context.duration = SideClickTokens.Motion.wheelOpenDuration
                context.timingFunction = CAMediaTimingFunction(controlPoints: 0.23, 1.0, 0.32, 1.0)
                activePanel.animator().alphaValue = 1.0
            }
        }

        if !wasShowing || visibleState.activeSlotId != previousSlotId {
            postAccessibilityAnnouncement(for: visibleState, theme: theme)
        }
    }

    /// Updates the live compass selection, pointer vector, and optional motion trail.
    public func update(state: CompassHUDState) {
        guard state.isVisible else {
            dismiss(animated: true)
            return
        }

        let previousAnchor = viewModel.state.anchorPoint
        let previousSlotId = viewModel.state.activeSlotId
        viewModel.state = state

        if let activePanel = panel {
            if previousAnchor != state.anchorPoint {
                positionPanel(activePanel, anchorPoint: state.anchorPoint)
            }
            if !isShowing {
                show(state: state, theme: viewModel.theme)
            } else if state.activeSlotId != previousSlotId, state.resolvedActiveTitle != nil {
                postAccessibilityAnnouncement(for: state, theme: viewModel.theme)
            }
        } else {
            show(state: state, theme: viewModel.theme)
        }
    }

    private func postAccessibilityAnnouncement(for state: CompassHUDState, theme: ThemeConfig) {
        let language = theme.languageOverride ?? AppLanguage.current
        let text = CompassHUDStrings.accessibilitySelectionValue(
            activeActionTitle: state.resolvedActiveTitle,
            language: language
        )
        NSAccessibility.post(
            element: NSApp as Any,
            notification: .announcementRequested,
            userInfo: [
                .announcement: text,
                .priority: NSAccessibilityPriorityLevel.high.rawValue
            ]
        )
    }

    /// Hides the Gesture Compass overlay without activating or shifting focus to any app.
    public func dismiss(animated: Bool = true) {
        animationGeneration &+= 1
        let token = animationGeneration
        isShowing = false
        viewModel.state.isVisible = false

        guard let activePanel = panel else { return }

        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if !animated || reduceMotion {
            activePanel.orderOut(nil)
            activePanel.alphaValue = 1.0
            return
        }

        NSAnimationContext.runAnimationGroup({ context in
            context.duration = SideClickTokens.Motion.osdExitDuration
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.23, 1.0, 0.32, 1.0)
            activePanel.animator().alphaValue = 0.0
        }, completionHandler: { [weak self, weak activePanel] in
            Task { @MainActor in
                guard let self, self.animationGeneration == token else { return }
                activePanel?.orderOut(nil)
                activePanel?.alphaValue = 1.0
            }
        })
    }

    private func ensurePanel() -> CompassHUDPanel {
        if let existing = panel {
            return existing
        }

        let created = CompassHUDPanel(
            contentRect: NSRect(origin: .zero, size: panelSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        created.isFloatingPanel = true
        created.level = .statusBar
        created.isOpaque = false
        created.backgroundColor = .clear
        created.hasShadow = false
        created.ignoresMouseEvents = true
        created.hidesOnDeactivate = false
        created.collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .ignoresCycle
        ]

        let hosted = CompassHUDHostedView(viewModel: viewModel)
        let hostingView = NSHostingView(rootView: hosted)
        hostingView.frame = NSRect(origin: .zero, size: panelSize)
        hostingView.autoresizingMask = [.width, .height]
        created.contentView = hostingView

        self.panel = created
        return created
    }

    private func positionPanel(_ panel: NSPanel, anchorPoint: CGPoint) {
        let targetScreen = NSScreen.screens.first(where: { NSMouseInRect(anchorPoint, $0.frame, false) })
            ?? NSScreen.screens.first(where: { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) })
            ?? NSScreen.main
            ?? NSScreen.screens.first

        guard let screen = targetScreen else { return }

        let frame = clampedOverlayFrame(
            anchor: anchorPoint,
            panelSize: panelSize,
            visibleFrame: screen.visibleFrame,
            margin: screenMargin
        )
        panel.setFrame(frame, display: true)
    }
}

private struct CompassHUDHostedView: View {
    @ObservedObject var viewModel: CompassHUDViewModel

    var body: some View {
        CompassHUDOverlayView(
            state: viewModel.state,
            theme: viewModel.theme
        )
    }
}

/// Sleek, HIG-compliant frosted-glass Gesture Compass SwiftUI view (`US-4.2`).
///
/// Can be hosted inside `GestureCompassHUDController`'s non-activating `NSPanel`
/// or embedded standalone inside Settings as a live compass preview.
public struct CompassHUDOverlayView: View {
    public let state: CompassHUDState
    public let theme: ThemeConfig
    public let language: AppLanguage?

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let outerRadius: CGFloat = 108
    private let deadzoneRadius: CGFloat = 39
    private let slotLabelRadius: CGFloat = 74

    public init(
        state: CompassHUDState,
        theme: ThemeConfig = ThemeConfig(),
        language: AppLanguage? = nil
    ) {
        self.state = state
        self.theme = theme
        self.language = language
    }

    private var effectiveLanguage: AppLanguage {
        language ?? theme.languageOverride ?? AppLanguage.current
    }

    private var isHighContrast: Bool {
        colorSchemeContrast == .increased
    }

    private var tokens: SideClickTokens {
        SideClickTokens.resolve(
            theme: theme,
            colorScheme: colorScheme,
            contrast: colorSchemeContrast
        )
    }

    private var accentColor: Color {
        tokens.accent
    }

    private var activeSlot: CompassDirectionSlot? {
        state.resolvedActiveSlot
    }

    private var activeTitle: String? {
        state.resolvedActiveTitle
    }

    private var blurAppearanceName: NSAppearance.Name? {
        switch theme.surfaceStyle {
        case .frostedGlass, .classicSystem:
            return nil
        case .frostedDark:
            return .darkAqua
        case .frostedLight:
            return .aqua
        }
    }

    private var discDiameter: CGFloat {
        outerRadius * 2
    }

    public var body: some View {
        let animation: Animation? = reduceMotion ? nil : .easeOut(duration: 0.12)

        ZStack {
            compassBackdrop
            directionalSlicesLayer
                .animation(animation, value: activeSlot?.id)
            if state.showMotionTrail {
                motionTrailLayer
            }
            pointerIndicatorLayer
            slotsContentLayer
                .animation(animation, value: activeSlot?.id)
            centerDeadzoneView
                .animation(animation, value: activeSlot?.id)
        }
        .frame(width: discDiameter, height: discDiameter)
        .shadow(
            color: Color.black.opacity(colorScheme == .dark ? 0.36 : 0.18),
            radius: isHighContrast ? 8 : 16,
            x: 0,
            y: 6
        )
        .padding(24)
        .preferredColorScheme(theme.preferredColorScheme)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            CompassHUDStrings.text(.overlayAccessibilityLabel, language: effectiveLanguage)
        )
        .accessibilityValue(
            CompassHUDStrings.accessibilitySelectionValue(
                activeActionTitle: activeTitle,
                language: effectiveLanguage
            )
        )
    }

    @ViewBuilder
    private var compassBackdrop: some View {
        ZStack {
            if theme.surfaceStyle.usesFrostedBlur {
                VisualEffectBlurView(
                    material: .hudWindow,
                    blendingMode: .behindWindow,
                    isActive: true,
                    appearanceName: blurAppearanceName
                )
                Circle()
                    .fill(
                        colorScheme == .dark
                            ? Color.black.opacity(isHighContrast ? 0.42 : 0.22)
                            : Color.white.opacity(isHighContrast ? 0.65 : 0.34)
                    )
            } else {
                Circle()
                    .fill(Color(nsColor: .windowBackgroundColor))
            }
        }
        .clipShape(Circle())
        .overlay {
            Circle()
                .stroke(
                    isHighContrast
                        ? Color.primary.opacity(0.65)
                        : Color(nsColor: .separatorColor).opacity(colorScheme == .dark ? 0.55 : 0.45),
                    lineWidth: isHighContrast ? 2.0 : 1.0
                )
        }
    }

    @ViewBuilder
    private var directionalSlicesLayer: some View {
        let count = max(1, state.slots.count)
        let spanDegrees = 360.0 / Double(count)

        ZStack {
            ForEach(state.slots) { slot in
                let isSelected = isSlotActive(slot)
                CompassSliceShape(
                    centerAngleDegrees: slot.angleDegrees,
                    spanDegrees: spanDegrees,
                    innerRadius: deadzoneRadius + 2,
                    outerRadius: outerRadius - 3
                )
                .fill(sliceFillColor(isSelected: isSelected))
                .overlay {
                    if isSelected {
                        CompassSliceShape(
                            centerAngleDegrees: slot.angleDegrees,
                            spanDegrees: spanDegrees,
                            innerRadius: deadzoneRadius + 2,
                            outerRadius: outerRadius - 3
                        )
                        .stroke(
                            accentColor.opacity(isHighContrast ? 0.95 : 0.72),
                            lineWidth: isHighContrast ? 2.2 : 1.4
                        )
                    }
                }
            }

            if state.slots.count > 1 {
                ForEach(state.slots) { slot in
                    let boundaryDegrees = slot.angleDegrees - (spanDegrees / 2.0)
                    CompassDividerRay(
                        angleDegrees: boundaryDegrees,
                        innerRadius: deadzoneRadius + 2,
                        outerRadius: outerRadius - 4
                    )
                    .stroke(
                        Color(nsColor: .separatorColor).opacity(isHighContrast ? 0.65 : 0.30),
                        lineWidth: isHighContrast ? 1.2 : 0.75
                    )
                }
            }
        }
    }

    @ViewBuilder
    private var motionTrailLayer: some View {
        let clampedPoints = mappedTrailPoints()
        if clampedPoints.count >= 2 {
            let startPoint = clampedPoints.first ?? CGPoint(x: outerRadius, y: outerRadius)
            let endPoint = clampedPoints.last ?? startPoint

            Path { path in
                path.move(to: startPoint)
                for point in clampedPoints.dropFirst() {
                    path.addLine(to: point)
                }
            }
            .stroke(
                LinearGradient(
                    colors: [
                        accentColor.opacity(isHighContrast ? 0.32 : 0.14),
                        accentColor.opacity(isHighContrast ? 0.95 : 0.78)
                    ],
                    startPoint: UnitPoint(
                        x: startPoint.x / discDiameter,
                        y: startPoint.y / discDiameter
                    ),
                    endPoint: UnitPoint(
                        x: endPoint.x / discDiameter,
                        y: endPoint.y / discDiameter
                    )
                ),
                style: StrokeStyle(
                    lineWidth: isHighContrast ? 3.5 : 2.6,
                    lineCap: .round,
                    lineJoin: .round
                )
            )
            .allowsHitTesting(false)
        }
    }

    @ViewBuilder
    private var pointerIndicatorLayer: some View {
        let center = CGPoint(x: outerRadius, y: outerRadius)
        let pointer = mappedLocalPoint(state.currentPoint, maxRadius: outerRadius - 8)
        let dx = pointer.x - center.x
        let dy = pointer.y - center.y
        let distance = hypot(dx, dy)

        if distance > 4 {
            ZStack {
                Path { path in
                    path.move(to: center)
                    path.addLine(to: pointer)
                }
                .stroke(
                    (activeSlot != nil ? accentColor : Color.secondary)
                        .opacity(isHighContrast ? 0.85 : 0.45),
                    style: StrokeStyle(lineWidth: isHighContrast ? 2.2 : 1.6, lineCap: .round)
                )

                Circle()
                    .fill(activeSlot != nil ? accentColor : Color.primary.opacity(0.75))
                    .frame(width: 9, height: 9)
                    .overlay {
                        Circle()
                            .stroke(Color(nsColor: .windowBackgroundColor), lineWidth: 1.5)
                    }
                    .position(pointer)
            }
            .allowsHitTesting(false)
        }
    }

    @ViewBuilder
    private var slotsContentLayer: some View {
        let isDense = state.slots.count > 6
        ForEach(state.slots) { slot in
            let isSelected = isSlotActive(slot)
            let offset = compassOffset(angleDegrees: slot.angleDegrees, radius: slotLabelRadius)

            VStack(spacing: isDense ? 2 : 3) {
                Image(systemName: slot.symbolName)
                    .font(.system(size: isDense ? 13 : 15, weight: isSelected ? .bold : .semibold))
                    .foregroundStyle(isSelected ? accentColor : Color.primary)
                    .symbolRenderingMode(.hierarchical)
                    .accessibilityHidden(true)

                Text(slot.label)
                    .font(.system(size: 11, weight: isSelected ? .semibold : .medium, design: .rounded))
                    .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .truncationMode(.tail)
                    .frame(maxWidth: isDense ? 60 : 72)
            }
            .scaleEffect(isSelected && !reduceMotion ? 1.07 : 1.0)
            .offset(x: offset.width, y: offset.height)
        }
    }

    private var centerDeadzoneView: some View {
        let hasSelection = (activeTitle != nil)
        return ZStack {
            Circle()
                .fill(.regularMaterial)
                .overlay {
                    Circle()
                        .fill(
                            hasSelection
                                ? accentColor.opacity(isHighContrast ? 0.24 : 0.14)
                                : Color.clear
                        )
                }
                .overlay {
                    Circle()
                        .stroke(
                            hasSelection
                                ? accentColor.opacity(isHighContrast ? 0.95 : 0.72)
                                : Color(nsColor: .separatorColor).opacity(isHighContrast ? 0.75 : 0.45),
                            lineWidth: isHighContrast ? 2.0 : 1.2
                        )
                }

            VStack(spacing: 2) {
                if let activeTitle {
                    if let symbol = activeSlot?.symbolName, !symbol.isEmpty {
                        Image(systemName: symbol)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(accentColor)
                            .accessibilityHidden(true)
                    }
                    Text(activeTitle)
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                        .truncationMode(.tail)
                    Text(CompassHUDStrings.text(.releaseToTrigger, language: effectiveLanguage))
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                } else {
                    Image(systemName: "dot.scope")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    Text(CompassHUDStrings.text(.moveFurtherToChoose, language: effectiveLanguage))
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                }
            }
            .padding(.horizontal, 6)
        }
        .frame(width: deadzoneRadius * 2, height: deadzoneRadius * 2)
    }

    private func isSlotActive(_ slot: CompassDirectionSlot) -> Bool {
        if let activeSlotId = state.activeSlotId {
            return slot.id == activeSlotId
        }
        return slot.isActive
    }

    private func sliceFillColor(isSelected: Bool) -> Color {
        if isSelected {
            if isHighContrast {
                return accentColor.opacity(colorScheme == .dark ? 0.36 : 0.28)
            }
            return accentColor.opacity(colorScheme == .dark ? 0.24 : 0.16)
        }
        return Color.clear
    }

    /// Converts clockwise compass degrees (`0°` = Up) to SwiftUI `(width, height)` offset.
    private func compassOffset(angleDegrees: Double, radius: CGFloat) -> CGSize {
        let radians = (angleDegrees - 90.0) * .pi / 180.0
        return CGSize(
            width: CGFloat(cos(radians)) * radius,
            height: CGFloat(sin(radians)) * radius
        )
    }

    /// Maps an AppKit screen-space point relative to `state.anchorPoint` into local disc coordinates
    /// (top-left origin, Y downward), clamped within `maxRadius` of the compass center.
    private func mappedLocalPoint(_ screenPoint: CGPoint, maxRadius: CGFloat) -> CGPoint {
        let center = CGPoint(x: outerRadius, y: outerRadius)
        let rawDX = screenPoint.x - state.anchorPoint.x
        let rawDY = -(screenPoint.y - state.anchorPoint.y)

        guard rawDX.isFinite, rawDY.isFinite else { return center }

        let distance = hypot(rawDX, rawDY)
        if distance <= maxRadius || distance == 0 {
            return CGPoint(x: center.x + rawDX, y: center.y + rawDY)
        }
        let scale = maxRadius / distance
        return CGPoint(x: center.x + rawDX * scale, y: center.y + rawDY * scale)
    }

    private func mappedTrailPoints() -> [CGPoint] {
        state.trailPoints.map { mappedLocalPoint($0, maxRadius: outerRadius - 6) }
    }
}

private struct CompassSliceShape: Shape {
    let centerAngleDegrees: Double
    let spanDegrees: Double
    let innerRadius: CGFloat
    let outerRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let halfSpan = max(1.0, spanDegrees / 2.0)
        // Convert clockwise compass bearing (0° = Up) to SwiftUI angle (0° = Right).
        let start = Angle.degrees(centerAngleDegrees - 90.0 - halfSpan)
        let end = Angle.degrees(centerAngleDegrees - 90.0 + halfSpan)

        var path = Path()
        path.addArc(
            center: center,
            radius: outerRadius,
            startAngle: start,
            endAngle: end,
            clockwise: false
        )
        path.addArc(
            center: center,
            radius: innerRadius,
            startAngle: end,
            endAngle: start,
            clockwise: true
        )
        path.closeSubpath()
        return path
    }
}

private struct CompassDividerRay: Shape {
    let angleDegrees: Double
    let innerRadius: CGFloat
    let outerRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radians = (angleDegrees - 90.0) * .pi / 180.0
        let cosA = CGFloat(cos(radians))
        let sinA = CGFloat(sin(radians))

        var path = Path()
        path.move(to: CGPoint(x: center.x + cosA * innerRadius, y: center.y + sinA * innerRadius))
        path.addLine(to: CGPoint(x: center.x + cosA * outerRadius, y: center.y + sinA * outerRadius))
        return path
    }
}
