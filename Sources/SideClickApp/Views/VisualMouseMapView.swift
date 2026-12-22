import SideClickCore
import SwiftUI

/// İnteraktif 2B Fare Şeması (Visual Mouse Map):
/// - Atanmış fare tuşlarını görsel fare gövdesi üzerinde çağrı kartlarıyla gösterir.
/// - Farenizdeki bir tuşa bastığınızda ilgili bölge ve rozet anlık olarak parlar.
/// - Herhangi bir tuşa tıklayarak doğrudan o tuş için kısayol düzenleme/ekleme ekranını açar.
struct VisualMouseMapView: View {
    let model: VisualMouseMapModel
    let detectedMouse: DetectedMouseHardware?
    let activePressedButtons: Set<Int>
    let activeShortcutsCount: Int
    let isHighlighted: Bool
    let theme: ThemeConfig
    let onSelectButton: (Int) -> Void
    let onSelectPreset: (MappingPreset) -> Void
    let onAddShortcut: () -> Void
    var onRescanMouse: () -> Void = {}

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hoveredButton: Int?

    private var tokens: SideClickTokens {
        SideClickTokens.resolve(theme: theme, colorScheme: colorScheme)
    }

    private var livePressedText: String? {
        guard let first = activePressedButtons.sorted().first else { return nil }
        return "\(L10n.text(.mouseMapLivePressedBadge)): \(MouseButtonLabel.shortBadge(for: first))"
    }

    var body: some View {
        SCSectionCard(tokens: tokens, highlighted: isHighlighted) {
            // Üst Başlık & Canlı Basım Göstergesi (App Wheel başlık kartıyla birebir uyumlu)
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(L10n.text(.mouseMapTitle))
                            .font(.headline)
                        Text("\(activeShortcutsCount)")
                            .font(.caption.weight(.bold).monospacedDigit())
                            .foregroundStyle(isHighlighted ? tokens.accent : .secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(isHighlighted ? tokens.accentSoft : tokens.surfaceControl))
                            .overlay {
                                Capsule().strokeBorder(isHighlighted ? tokens.accentBorder : tokens.borderSubtle, lineWidth: 1)
                            }
                    }
                    Text(L10n.text(.mouseMapSubtitle))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .help(L10n.text(.mouseMapSubtitle))
                }

                Spacer(minLength: 8)

                if let liveText = livePressedText {
                    SCStatusPill(
                        title: liveText,
                        color: tokens.accent,
                        textColor: tokens.accentText,
                        tokens: tokens,
                        pulse: true
                    )
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.96).combined(with: .opacity))
                } else {
                    SCStatusPill(
                        title: L10n.text(.mouseMapPressToTestHint),
                        color: tokens.textSecondary,
                        textColor: tokens.textSecondary,
                        tokens: tokens
                    )
                }
            }
            .animation(
                SideClickTokens.Motion.resolve(SideClickTokens.Motion.snappy, reduceMotion: reduceMotion, opacityFallback: 0.12),
                value: activePressedButtons
            )
        } content: {
            VStack(spacing: 14) {
                // Algılanan fare donanımı & Hazır Şablonlar üst kontrol şeridi
                HStack(spacing: 10) {
                    if let mouse = detectedMouse {
                        HStack(spacing: 8) {
                            if mouse.isLogitech {
                                LogitechBrandBadge(compact: true)
                            } else {
                                Image(systemName: "computermouse.fill")
                                    .font(.caption)
                                    .foregroundStyle(tokens.accent)
                                    .accessibilityHidden(true)
                            }
                            Text(mouse.productName)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                                .help(mouse.productName)
                            Text("•")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .accessibilityHidden(true)
                            Text(MouseHardwareUIStrings.extraButtonsSummary(extraCount: mouse.extraButtonCount))
                                .font(.caption.weight(.medium).monospacedDigit())
                                .foregroundStyle(tokens.accent)
                                .lineLimit(1)
                                .help(MouseHardwareUIStrings.extraButtonsSummary(extraCount: mouse.extraButtonCount))
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(
                            Capsule().fill(tokens.surfaceControl)
                        )
                        .overlay {
                            Capsule().strokeBorder(tokens.borderSubtle, lineWidth: 1)
                        }

                        Button {
                            onRescanMouse()
                        } label: {
                            Image(systemName: "arrow.clockwise")
                                .font(.caption)
                        }
                        .buttonStyle(.borderless)
                        .help(MouseHardwareUIStrings.text(.rescanMouseButton))
                        .accessibilityLabel(MouseHardwareUIStrings.text(.rescanMouseButton))
                    } else {
                        HStack(spacing: 6) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.caption)
                                .foregroundStyle(tokens.statusWarning)
                                .accessibilityHidden(true)
                            Text(MouseHardwareUIStrings.text(.noMouseDetectedTitle))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .help(MouseHardwareUIStrings.text(.noMouseDetectedTitle))
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(
                            Capsule().fill(tokens.statusWarning.opacity(0.12))
                        )
                        .overlay {
                            Capsule().stroke(tokens.statusWarning.opacity(0.35), lineWidth: 1)
                        }
                    }

                    Spacer()
                    Menu {
                        ForEach(MappingPreset.allCases) { preset in
                            Button("\(preset.title) — \(preset.subtitle)") {
                                onSelectPreset(preset)
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Text(L10n.text(.mappingsPresets))
                                .font(.callout.weight(.medium))
                                .foregroundStyle(tokens.accent)
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(tokens.accent)
                                .accessibilityHidden(true)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous)
                                .fill(tokens.accentSoft.opacity(0.65))
                        )
                        .overlay {
                            RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous)
                                .stroke(tokens.accentBorder.opacity(0.55), lineWidth: 1)
                        }
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                }

                // App Wheel ile birebir aynı 254pt noktalı ızgara demo sahnesi — fare algılandıysa canlı etkileşimli şema,
                // algılanmadıysa fare önizlemeli "Harici Fare Algılanmadı" ekranı gösterilir.
                SCDottedGridStage(
                    tokens: tokens,
                    isHighlighted: detectedMouse != nil && !activePressedButtons.isEmpty,
                    minHeight: 254
                ) {
                    if detectedMouse != nil {
                        // Dinamik Etkileşimli Şema: Bağlı farenin gerçek tuş sayısına göre yan/orta çağrı kartları
                        HStack(alignment: .center, spacing: 18) {
                            // Sol Sütun: Yalnızca bağlı farede mevcut (veya atanmış) yan tuşlar (M5/M4)
                            if model.hasAnySideButton {
                                VStack(spacing: 12) {
                                    if model.showsSideForwardButton {
                                        calloutCard(for: model.sideForwardButton, alignment: .trailing)
                                    }
                                    if model.showsSideBackButton {
                                        calloutCard(for: model.sideBackButton, alignment: .trailing)
                                    }
                                }
                                .frame(maxWidth: .infinity)
                            }

                            // Merkez: Şekillendirilmiş Ergonomik 2B Fare Şeması
                            mouseSilhouette
                                .frame(width: 146, height: 196)

                            // Sağ Sütun: Orta Tuş / Tekerlek (M3 — varsa) + Korumalı Sol/Sağ Bilgisi
                            VStack(spacing: 12) {
                                if model.showsMiddleButton {
                                    calloutCard(for: model.middleButton, alignment: .leading)
                                }

                                HStack(spacing: 6) {
                                    Image(systemName: "lock.shield.fill")
                                        .font(.caption2)
                                        .foregroundStyle(tokens.statusPositive)
                                    Text(L10n.text(.mouseMapProtectedHint))
                                        .font(.caption2.weight(.medium))
                                        .foregroundStyle(.secondary)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(
                                    RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous)
                                        .fill(tokens.surfaceControl)
                                )
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .padding(.horizontal, 18)
                        .padding(.vertical, 16)
                    } else {
                        disconnectedMousePreview
                    }
                }

                // App Wheel'deki tam genişlik "+ Add new item" barıyla birebir aynı "+ Yeni Kısayol" barı
                Button {
                    onAddShortcut()
                } label: {
                    Label(L10n.text(.mappingsAddNew), systemImage: "plus.circle.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(tokens.accent)
                .controlSize(.regular)

                // Ekstra Fare Tuşları (Button 5...31) — bağlı farede 5'ten fazla tuş varsa veya canlı basılıyorsa gösterilir
                if detectedMouse != nil && !model.extraButtons.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(L10n.text(.mouseMapExtraButtonsTitle))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)

                        LazyVGrid(
                            columns: [GridItem(.adaptive(minimum: 110), spacing: 8)],
                            alignment: .leading,
                            spacing: 8
                        ) {
                            ForEach(model.extraButtons) { extra in
                                extraButtonChip(extra)
                            }
                        }
                    }
                    .padding(.top, 2)
                }
            }
        }
    }

    // MARK: - Fare Algılanmadı Önizleme Sahnesi

    private var disconnectedMousePreview: some View {
        HStack(alignment: .center, spacing: 26) {
            // Soluk/kesikli fare gövdesi önizlemesi
            ZStack {
                RoundedRectangle(cornerRadius: 48, style: .continuous)
                    .fill(tokens.surfaceControl.opacity(0.45))
                    .frame(width: 96, height: 158)
                    .overlay {
                        RoundedRectangle(cornerRadius: 48, style: .continuous)
                            .stroke(
                                tokens.borderStrong.opacity(0.65),
                                style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])
                            )
                    }

                VStack(spacing: 0) {
                    Rectangle()
                        .fill(tokens.borderSubtle.opacity(0.6))
                        .frame(width: 1, height: 56)
                        .padding(.top, 10)
                    Rectangle()
                        .fill(tokens.borderSubtle.opacity(0.6))
                        .frame(width: 88, height: 1)
                    Spacer()
                }
                .frame(width: 96, height: 158)

                Capsule()
                    .fill(tokens.borderStrong.opacity(0.4))
                    .frame(width: 14, height: 30)
                    .offset(y: -38)

                Image(systemName: "antenna.radiowaves.left.and.right.slash")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(tokens.statusWarning)
                    .padding(10)
                    .background(Circle().fill(tokens.surfaceCardElevated))
                    .overlay {
                        Circle().stroke(tokens.statusWarning.opacity(0.45), lineWidth: 1)
                    }
                    .offset(y: 26)
            }
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 8) {
                Text(MouseHardwareUIStrings.text(.noMouseDetectedTitle))
                    .font(.headline)
                    .foregroundStyle(.primary)

                Text(MouseHardwareUIStrings.text(.noMouseDetectedSubtitle))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 340, alignment: .leading)

                Button {
                    onRescanMouse()
                } label: {
                    Label(MouseHardwareUIStrings.text(.rescanMouseButton), systemImage: "arrow.clockwise")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .padding(.top, 4)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 20)
    }

    // MARK: - Merkez Fare Gövdesi

    private var mouseSilhouette: some View {
        let isM3Pressed = activePressedButtons.contains(2)
        let isM4Pressed = activePressedButtons.contains(3)
        let isM5Pressed = activePressedButtons.contains(4)

        return ZStack {
            // Dış yumuşak gölge & fare gövdesi
            RoundedRectangle(cornerRadius: 56, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: tokens.isDark
                            ? [Color.white.opacity(0.14), Color.white.opacity(0.05)]
                            : [Color.white.opacity(0.95), Color.black.opacity(0.06)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 112, height: 184)
                .overlay {
                    RoundedRectangle(cornerRadius: 56, style: .continuous)
                        .stroke(tokens.borderStrong, lineWidth: 1.4)
                }
                .shadow(color: Color.black.opacity(tokens.isDark ? 0.35 : 0.12), radius: 12, x: 0, y: 6)

            // Sol / Sağ tık ayrım çizgileri (korumalı alanlar)
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    Text("L")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(.secondary)
                        .frame(width: 44, height: 64, alignment: .center)
                    Rectangle()
                        .fill(tokens.borderSubtle)
                        .frame(width: 1, height: 74)
                    Text("R")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(.secondary)
                        .frame(width: 44, height: 64, alignment: .center)
                }
                .padding(.top, 8)

                Rectangle()
                    .fill(tokens.borderSubtle)
                    .frame(width: 106, height: 1)

                Spacer()

                // Alt gövde: Logitech fare algılandıysa resmi marka rozeti, aksi halde ince çizgi
                if detectedMouse?.isLogitech == true {
                    LogitechBrandBadge(compact: true)
                        .padding(.bottom, 14)
                } else {
                    Capsule()
                        .fill(tokens.borderSubtle)
                        .frame(width: 24, height: 3)
                        .padding(.bottom, 16)
                }
            }
            .frame(width: 112, height: 184)
            .allowsHitTesting(false)
            .accessibilityHidden(true)

            // Orta Tekerlek / M3 Hotspot (button 2 — bağlı farede varsa)
            if model.showsMiddleButton {
                hotspotButton(
                    buttonNumber: 2,
                    state: model.middleButton,
                    isPressed: isM3Pressed
                ) {
                    Capsule()
                        .fill(hotspotFill(state: model.middleButton, isPressed: isM3Pressed, isHovered: hoveredButton == 2))
                        .frame(width: 18, height: 38)
                        .overlay {
                            Capsule()
                                .stroke(
                                    isM3Pressed || hoveredButton == 2 ? tokens.accent : tokens.borderStrong,
                                    lineWidth: isM3Pressed ? 2.2 : 1.2
                                )
                        }
                        .overlay {
                            VStack(spacing: 3) {
                                ForEach(0..<3, id: \.self) { _ in
                                    Capsule()
                                        .fill(Color.white.opacity(isM3Pressed ? 0.9 : 0.35))
                                        .frame(width: 7, height: 1.5)
                                }
                            }
                        }
                        .shadow(color: isM3Pressed ? tokens.accentGlow : .clear, radius: isM3Pressed ? 12 : 0)
                        .scaleEffect(isM3Pressed ? 1.14 : (hoveredButton == 2 ? 1.06 : 1.0))
                }
                .offset(x: 0, y: -48)
            }

            // Yan İleri / M5 Hotspot (button 4 — bağlı farede varsa)
            if model.showsSideForwardButton {
                hotspotButton(
                    buttonNumber: 4,
                    state: model.sideForwardButton,
                    isPressed: isM5Pressed
                ) {
                    Capsule()
                        .fill(hotspotFill(state: model.sideForwardButton, isPressed: isM5Pressed, isHovered: hoveredButton == 4))
                        .frame(width: 12, height: 32)
                        .overlay {
                            Capsule()
                                .stroke(
                                    isM5Pressed || hoveredButton == 4 ? tokens.accent : tokens.borderStrong,
                                    lineWidth: isM5Pressed ? 2.2 : 1.2
                                )
                        }
                        .shadow(color: isM5Pressed ? tokens.accentGlow : .clear, radius: isM5Pressed ? 12 : 0)
                        .scaleEffect(isM5Pressed ? 1.18 : (hoveredButton == 4 ? 1.08 : 1.0))
                }
                .offset(x: -57, y: -18)
            }

            // Yan Geri / M4 Hotspot (button 3 — bağlı farede varsa)
            if model.showsSideBackButton {
                hotspotButton(
                    buttonNumber: 3,
                    state: model.sideBackButton,
                    isPressed: isM4Pressed
                ) {
                    Capsule()
                        .fill(hotspotFill(state: model.sideBackButton, isPressed: isM4Pressed, isHovered: hoveredButton == 3))
                        .frame(width: 12, height: 32)
                        .overlay {
                            Capsule()
                                .stroke(
                                    isM4Pressed || hoveredButton == 3 ? tokens.accent : tokens.borderStrong,
                                    lineWidth: isM4Pressed ? 2.2 : 1.2
                                )
                        }
                        .shadow(color: isM4Pressed ? tokens.accentGlow : .clear, radius: isM4Pressed ? 12 : 0)
                        .scaleEffect(isM4Pressed ? 1.18 : (hoveredButton == 3 ? 1.08 : 1.0))
                }
                .offset(x: -57, y: 20)
            }
        }
        .animation(reduceMotion ? nil : .spring(response: 0.18, dampingFraction: 1.0), value: activePressedButtons)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: hoveredButton)
    }

    private func hotspotFill(state: MouseMapButtonState, isPressed: Bool, isHovered: Bool) -> Color {
        if isPressed {
            return tokens.accent
        }
        if isHovered {
            return tokens.accent.opacity(0.68)
        }
        if state.isActive {
            return tokens.accent.opacity(0.42)
        }
        return tokens.isDark ? Color.white.opacity(0.18) : Color.black.opacity(0.14)
    }

    private func hotspotButton<Visual: View>(
        buttonNumber: Int,
        state: MouseMapButtonState,
        isPressed: Bool,
        @ViewBuilder visual: () -> Visual
    ) -> some View {
        Button {
            onSelectButton(buttonNumber)
        } label: {
            visual()
                .padding(4)
                .frame(minWidth: 24, minHeight: 36)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            hoveredButton = hovering ? buttonNumber : (hoveredButton == buttonNumber ? nil : hoveredButton)
        }
        .help("\(MouseButtonLabel.title(for: buttonNumber)) — \(state.primaryMapping?.action.displayTitle ?? L10n.text(.mouseMapClickToBind))")
        .accessibilityLabel(MouseButtonLabel.title(for: buttonNumber))
        .accessibilityValue(state.primaryMapping?.action.displayTitle ?? L10n.text(.mouseMapUnassigned))
        .accessibilityHint(L10n.text(.mouseMapClickToBind))
    }

    // MARK: - Çağrı Kartları (Callout Pills)

    private func calloutCard(for state: MouseMapButtonState, alignment: HorizontalAlignment) -> some View {
        let isPressed = activePressedButtons.contains(state.buttonNumber)
        let isHovered = (hoveredButton == state.buttonNumber)

        return Button {
            onSelectButton(state.buttonNumber)
        } label: {
            VStack(alignment: alignment, spacing: 5) {
                HStack(spacing: 6) {
                    if alignment == .trailing { Spacer(minLength: 0) }

                    SCKbdCap(
                        text: state.shortBadge,
                        tokens: tokens,
                        isActive: state.isActive,
                        isGlowing: isPressed
                    )

                    Text(shortButtonName(for: state.buttonNumber))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .help(shortButtonName(for: state.buttonNumber))

                    if state.additionalVariantsCount > 0 {
                        Text("+\(state.additionalVariantsCount)")
                            .font(.system(size: 11, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(tokens.accent)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(tokens.accentSoft))
                    }

                    if alignment == .leading { Spacer(minLength: 0) }
                }

                HStack(spacing: 6) {
                    if alignment == .trailing { Spacer(minLength: 0) }

                    if let mapping = state.primaryMapping {
                        Image(systemName: mapping.action.sfSymbolName)
                            .font(.caption)
                            .foregroundStyle(isPressed ? tokens.accent : (mapping.isEnabled ? tokens.accent : .secondary))
                            .accessibilityHidden(true)
                        Text(mapping.action.displayTitle)
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(mapping.isEnabled ? .primary : .secondary)
                            .lineLimit(1)
                            .help(mapping.action.displayTitle)
                    } else {
                        Image(systemName: "plus.circle.dashed")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                        Text(L10n.text(.mouseMapClickToBind))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .help(L10n.text(.mouseMapClickToBind))
                    }

                    if alignment == .leading { Spacer(minLength: 0) }
                }

                if let note = state.primaryMapping?.note, !note.isEmpty {
                    Text(note)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .help(note)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background {
                RoundedRectangle(cornerRadius: SideClickTokens.Radius.lg, style: .continuous)
                    .fill(
                        isPressed
                            ? tokens.accent.opacity(tokens.isDark ? 0.30 : 0.22)
                            : (isHovered ? tokens.surfaceCardElevated : tokens.surfaceControl)
                    )
            }
            .overlay {
                RoundedRectangle(cornerRadius: SideClickTokens.Radius.lg, style: .continuous)
                    .strokeBorder(
                        isPressed
                            ? tokens.accent
                            : (isHovered ? tokens.accentBorder : tokens.borderSubtle),
                        lineWidth: isPressed ? 1.8 : 1
                    )
            }
            .shadow(color: isPressed ? tokens.accentGlow : .clear, radius: isPressed ? 10 : 0)
            .scaleEffect(isPressed ? 1.02 : 1.0)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: isPressed)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: isHovered)
            .contentShape(RoundedRectangle(cornerRadius: SideClickTokens.Radius.lg, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            hoveredButton = hovering ? state.buttonNumber : (hoveredButton == state.buttonNumber ? nil : hoveredButton)
        }
        .accessibilityLabel(MouseButtonLabel.title(for: state.buttonNumber))
        .accessibilityValue(state.primaryMapping?.action.displayTitle ?? L10n.text(.mouseMapUnassigned))
        .accessibilityHint(L10n.text(.mouseMapClickToBind))
    }

    private func extraButtonChip(_ state: MouseMapButtonState) -> some View {
        let isPressed = activePressedButtons.contains(state.buttonNumber)
        return Button {
            onSelectButton(state.buttonNumber)
        } label: {
            HStack(spacing: 6) {
                SCKbdCap(text: state.shortBadge, tokens: tokens, isActive: state.isActive, isGlowing: isPressed)
                Text(state.primaryMapping?.action.displayTitle ?? L10n.text(.mouseMapClickToBind))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(state.isActive ? .primary : .secondary)
                    .lineLimit(1)
                    .help(state.primaryMapping?.action.displayTitle ?? L10n.text(.mouseMapClickToBind))
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: SideClickTokens.Radius.lg, style: .continuous)
                    .fill(isPressed ? tokens.accentSoft : tokens.surfaceControl)
            )
            .overlay {
                RoundedRectangle(cornerRadius: SideClickTokens.Radius.lg, style: .continuous)
                    .strokeBorder(isPressed ? tokens.accent : tokens.borderSubtle, lineWidth: isPressed ? 1.5 : 1)
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: isPressed)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(MouseButtonLabel.title(for: state.buttonNumber))
        .accessibilityValue(state.primaryMapping?.action.displayTitle ?? L10n.text(.mouseMapUnassigned))
        .accessibilityHint(L10n.text(.mouseMapClickToBind))
    }

    private func shortButtonName(for buttonNumber: Int) -> String {
        switch buttonNumber {
        case 2: return L10n.text(.mouseButtonMiddle)
        case 3: return L10n.text(.mouseButtonSide1)
        case 4: return L10n.text(.mouseButtonSide2)
        default: return MouseButtonLabel.title(for: buttonNumber)
        }
    }
}
