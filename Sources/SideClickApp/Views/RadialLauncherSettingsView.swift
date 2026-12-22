import AppKit
import Carbon.HIToolbox
import SideClickCore
import SwiftUI
import UniformTypeIdentifiers

/// Sol kenar çubuğundaki "App Wheel" sekmesinin tam özellikli Launchy-esinli ayar, canlı önizleme,
/// sürükle-bırak palet ve JSON içe/dışa aktarma ekranı.
struct RadialLauncherSettingsView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    @State private var isDropTargeted: Bool = false
    @State private var hotkeyValidationError: Bool = false
    @State private var customComboDraft: KeyCombo? = KeyCombo(keyCode: UInt16(kVK_Space), modifiers: .option)
    @State private var behaviorPopoverItemID: UUID?
    @State private var showResetAllConfirm: Bool = false
    @State private var showResetDefaultsConfirm: Bool = false
    @State private var showClearClipboardConfirm: Bool = false
    @State private var itemPendingDelete: RadialWheelItem?
    @State private var cachedPreviewEntries: [RadialResolvedEntry] = []
    @State private var cachedItemURLs: [UUID: URL] = [:]

    private var config: RadialLauncherConfig {
        appState.config.radialLauncher
    }

    private var tokens: SideClickTokens {
        SideClickTokens.resolve(theme: appState.config.theme, colorScheme: colorScheme, contrast: contrast)
    }

    private enum TriggerSelectionTag: String, Hashable {
        case fnKey
        case custom
        case disabled
    }

    private var triggerTag: TriggerSelectionTag {
        switch config.trigger {
        case .fnKey: return .fnKey
        case .keyCombo: return .custom
        case .disabled: return .disabled
        }
    }

    private var activeSizePreset: RadialWheelSizePreset? {
        RadialWheelSizePreset.allCases.first { $0.matches(config) }
    }

    private var finderPreviewIcon: NSImage {
        WheelIconCache.shared.finderIcon
    }

    private func refreshPreviewCache() {
        cachedPreviewEntries = AppLauncherService.resolveEntries(
            for: config,
            clipboardEntries: appState.clipboardEntries,
            downloadEntries: appState.recentDownloads
        )
        var urls: [UUID: URL] = [:]
        urls.reserveCapacity(cachedPreviewEntries.count)
        for entry in cachedPreviewEntries {
            if let url = entry.resolvedURL {
                urls[entry.id] = url
                _ = WheelIconCache.shared.icon(for: url)
            }
        }
        for item in config.items {
            if let url = AppLauncherService.resolveURL(for: item) {
                urls[item.id] = url
                _ = WheelIconCache.shared.icon(for: url)
            }
        }
        cachedItemURLs = urls
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SideClickTokens.Space.lg) {
                wheelPreviewAndPaletteCard
                wheel2EnhancementsCard
                dynamicRingsCard
                triggerAndSwitchingCard
                menuAppearanceCard
                otherPreferencesCard
                resetAllButton
            }
            .padding(SideClickTokens.Space.lg)
        }
        .onAppear {
            if case .keyCombo(let combo) = config.trigger {
                customComboDraft = combo
            }
            refreshPreviewCache()
        }
        .onChange(of: config.items) { _ in
            refreshPreviewCache()
        }
        .onChange(of: config.sourceMode) { _ in
            refreshPreviewCache()
        }
        .onChange(of: appState.clipboardEntries) { _ in
            refreshPreviewCache()
        }
        .onChange(of: appState.recentDownloads) { _ in
            refreshPreviewCache()
        }
        .confirmationDialog(
            L10n.text(.wheelResetAllConfirmTitle),
            isPresented: $showResetAllConfirm,
            titleVisibility: .visible
        ) {
            Button(L10n.text(.wheelResetAllButton), role: .destructive) {
                appState.resetRadialAllSettings()
            }
            Button(L10n.text(.cancel), role: .cancel) {}
        }
        .confirmationDialog(
            L10n.text(.wheelResetDefaultApps),
            isPresented: $showResetDefaultsConfirm,
            titleVisibility: .visible
        ) {
            Button(L10n.text(.wheelResetDefaultApps), role: .destructive) {
                appState.resetRadialDefaults()
            }
            Button(L10n.text(.cancel), role: .cancel) {}
        }
        .confirmationDialog(
            L10n.text(.wheelClipboardClearButton),
            isPresented: $showClearClipboardConfirm,
            titleVisibility: .visible
        ) {
            Button(L10n.text(.wheelClipboardClearButton), role: .destructive) {
                appState.clearClipboardHistory()
            }
            Button(L10n.text(.cancel), role: .cancel) {}
        }
        .confirmationDialog(
            itemPendingDelete.map { "\(L10n.text(.delete)) \($0.displayName)" } ?? L10n.text(.delete),
            isPresented: Binding(
                get: { itemPendingDelete != nil },
                set: { if !$0 { itemPendingDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button(L10n.text(.delete), role: .destructive) {
                if let item = itemPendingDelete {
                    appState.removeRadialItem(id: item.id)
                }
                itemPendingDelete = nil
            }
            Button(L10n.text(.cancel), role: .cancel) {
                itemPendingDelete = nil
            }
        }
    }

    // MARK: - 1. Canlı Noktalı Izgara Tekerlek Önizlemesi & Palet Yönetimi

    private var wheel2EnhancementsCard: some View {
        SCSectionCard(tokens: tokens) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(Wheel2Strings.text(.wheel2Title))
                        .font(.headline)
                    Text(Wheel2Strings.text(.wheel2Subtitle))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Toggle(Wheel2Strings.text(.wheel2Title), isOn: Binding(
                    get: { appState.config.appWheel2.isEnabled },
                    set: { val in appState.updateAppWheel2 { $0.isEnabled = val } }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .accessibilityLabel(Wheel2Strings.text(.wheel2Title))
            }
        } content: {
            Text(Wheel2Strings.text(.maxTwoLevelsDeepNotice))
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var wheelPreviewAndPaletteCard: some View {
        SCSectionCard(tokens: tokens, highlighted: config.isEnabled) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(L10n.text(.wheelHeaderTitle))
                            .font(.headline)
                        SCKbdCap(
                            text: config.trigger.displayTitle(),
                            tokens: tokens,
                            isActive: config.isEnabled
                        )
                    }
                    Text(L10n.text(.wheelHeaderSubtitle))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                Spacer(minLength: 8)

                // Launchy JSON / Palet İçe & Dışa Aktar ikon butonları
                Button {
                    appState.importRadialPaletteWithPanel()
                } label: {
                    Image(systemName: "square.and.arrow.down")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help(L10n.text(.wheelImportPaletteTooltip))
                .accessibilityLabel(L10n.text(.wheelImportPaletteTooltip))

                Button {
                    appState.exportRadialPaletteWithPanel()
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help(L10n.text(.wheelExportPaletteTooltip))
                .accessibilityLabel(L10n.text(.wheelExportPaletteTooltip))

                Button {
                    appState.testOpenAppWheel()
                } label: {
                    Label(L10n.text(.wheelTestButton), systemImage: "play.circle.fill")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(!config.isEnabled)

                Toggle(L10n.text(.wheelEnableToggle), isOn: Binding(
                    get: { config.isEnabled },
                    set: { enabled in
                        appState.updateRadialLauncher { $0.isEnabled = enabled }
                    }
                ))
                .toggleStyle(.switch)
                .labelsHidden()
                .accessibilityLabel(L10n.text(.wheelEnableToggle))
            }
        } content: {
            VStack(alignment: .leading, spacing: 14) {
                // Görünüm Modu (Display mode) seçici — canlı önizlemenin hemen üstünde
                HStack {
                    Text(L10n.text(.wheelDisplayModeLabel))
                        .font(.subheadline.weight(.medium))
                    Spacer()
                    Picker(L10n.text(.wheelDisplayModeLabel), selection: Binding(
                        get: { config.sourceMode },
                        set: { source in
                            appState.updateRadialLauncher { $0.sourceMode = source }
                        }
                    )) {
                        ForEach(RadialWheelSourceMode.enabledModes(dynamicConfig: appState.config.appWheelDynamicModes)) { source in
                            Text(source.title).tag(source)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .frame(minWidth: 160, idealWidth: 210, maxWidth: 260)
                    .accessibilityLabel(L10n.text(.wheelDisplayModeLabel))
                }

                // Launchy tarzı noktalı ızgara üzerinde canlı ölçekli tekerlek önizlemesi
                dottedGridLiveWheelPreview

                // Tam genişlik "+ Yeni öğe ekle" & hızlı ekleme araç çubuğu
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        addNewWheelItemButton
                        addFileOrFolderWheelButton
                        addRunningAppWheelMenu
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        addNewWheelItemButton
                        HStack(spacing: 8) {
                            addFileOrFolderWheelButton
                            addRunningAppWheelMenu
                        }
                    }
                }

                // Sürükle-bırak alanı (uygulama, klasör veya dosya)
                HStack(spacing: 10) {
                    Image(systemName: isDropTargeted ? "arrow.down.circle.fill" : "plus.circle.dashed")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(isDropTargeted ? tokens.accent : .secondary)

                    Text(L10n.text(.wheelDropZoneHint))
                        .font(.caption)
                        .foregroundStyle(isDropTargeted ? .primary : .secondary)

                    Spacer()

                    Text("\(config.items.count)/\(RadialLauncherConfig.maxItemsCount)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)

                    Button {
                        showResetDefaultsConfirm = true
                    } label: {
                        Label(L10n.text(.wheelResetDefaultApps), systemImage: "arrow.counterclockwise")
                    }
                    .buttonStyle(.borderless)
                    .font(.caption)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(
                    RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous)
                        .fill(isDropTargeted ? tokens.accentSoft : tokens.surfaceControl)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous)
                        .strokeBorder(
                            isDropTargeted ? tokens.accent : tokens.borderSubtle,
                            style: StrokeStyle(lineWidth: isDropTargeted ? 1.5 : 1, dash: [5, 4])
                        )
                }
                .onDrop(of: [UTType.fileURL], isTargeted: $isDropTargeted) { providers in
                    handleFileDrop(providers: providers)
                }

                // Palet öğe listesi
                if config.items.isEmpty {
                    Text(L10n.text(.wheelEmptyRunningApps))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 12)
                } else {
                    VStack(spacing: 6) {
                        ForEach(Array(config.items.enumerated()), id: \.element.id) { idx, item in
                            paletteRow(item: item, index: idx)
                        }
                    }
                }
            }
        }
    }

    private var dottedGridLiveWheelPreview: some View {
        let entries = cachedPreviewEntries
        let previewScale: CGFloat = min(1.0, 224.0 / CGFloat(max(220.0, config.diameter)))
        let scaledDiameter: CGFloat = CGFloat(config.diameter) * previewScale
        let outerR: CGFloat = scaledDiameter / 2.0
        let innerR: CGFloat = max(28.0, outerR - (CGFloat(config.ringThickness) * previewScale))
        let midR: CGFloat = (outerR + innerR) / 2.0
        let scaledIcon: CGFloat = max(20.0, min(42.0, CGFloat(config.iconSize) * previewScale))

        return SCDottedGridStage(tokens: tokens, minHeight: 254) {
            // Canlı oranlı Donut halkası
            ZStack {
                DonutShape(innerRadius: innerR, outerRadius: outerR)
                    .fill(
                        colorScheme == .dark
                            ? Color.black.opacity(0.68)
                            : Color.white.opacity(0.78),
                        style: FillStyle(eoFill: true)
                    )
                    .frame(width: scaledDiameter, height: scaledDiameter)
                    .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.45 : 0.16), radius: 14, y: 6)

                if entries.count > 1 {
                    SliceDividersShape(count: entries.count, innerRadius: innerR + 1, outerRadius: outerR - 1)
                        .stroke(Color.white.opacity(colorScheme == .dark ? 0.08 : 0.25), lineWidth: 1)
                        .frame(width: scaledDiameter, height: scaledDiameter)
                }

                Circle()
                    .stroke(Color.white.opacity(colorScheme == .dark ? 0.18 : 0.65), lineWidth: 1.1)
                    .frame(width: scaledDiameter, height: scaledDiameter)

                Circle()
                    .stroke(Color.white.opacity(colorScheme == .dark ? 0.12 : 0.40), lineWidth: 1)
                    .frame(width: innerR * 2, height: innerR * 2)

                ForEach(Array(entries.enumerated()), id: \.element.id) { idx, entry in
                    let pt = RadialWheelMath.itemOffset(
                        index: idx,
                        total: max(1, entries.count),
                        ringMidRadius: Double(midR)
                    )
                    VStack(spacing: 2) {
                        Group {
                            if let url = entry.resolvedURL {
                                Image(nsImage: WheelIconCache.shared.icon(for: url))
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                            } else {
                                Image(systemName: symbolForKind(entry.item.kind))
                                    .font(.system(size: scaledIcon * 0.55))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .frame(width: scaledIcon, height: scaledIcon)

                        if config.showAppNames {
                            Text(entry.item.displayName)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .frame(maxWidth: 64)
                                .help(entry.item.displayName)
                        }

                        if config.showRunningDots && entry.isRunning {
                            if entry.isHidden {
                                Circle()
                                    .strokeBorder(tokens.statusWarning, lineWidth: 1.5)
                                    .frame(width: 5, height: 5)
                                    .accessibilityHidden(true)
                            } else {
                                Circle()
                                    .fill(tokens.statusPositive)
                                    .frame(width: 5, height: 5)
                                    .accessibilityHidden(true)
                            }
                        }
                    }
                    .offset(x: pt.x, y: pt.y)
                }
            }
            .padding(.vertical, 14)
        }
    }

    private var addNewWheelItemButton: some View {
        Button {
            appState.addRadialAppWithPanel()
        } label: {
            Label(L10n.text(.wheelAddNewItemButton), systemImage: "plus.circle.fill")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .tint(tokens.accent)
        .controlSize(.regular)
        .disabled(config.items.count >= RadialLauncherConfig.maxItemsCount)
    }

    private var addFileOrFolderWheelButton: some View {
        Button {
            appState.addRadialFileOrFolderWithPanel()
        } label: {
            Label(L10n.text(.wheelAddFileOrFolderButton), systemImage: "folder.badge.plus")
        }
        .controlSize(.regular)
        .disabled(config.items.count >= RadialLauncherConfig.maxItemsCount)
    }

    private var addRunningAppWheelMenu: some View {
        Menu {
            let running = appState.runningUserApplications()
            if running.isEmpty {
                Text(L10n.text(.wheelEmptyRunningApps))
            } else {
                ForEach(running, id: \.appName) { app in
                    Button(app.appName) {
                        appState.addRunningAppToWheel(app)
                    }
                }
            }
        } label: {
            Label(L10n.text(.wheelAddRunningMenu), systemImage: "macwindow.badge.plus")
        }
        .menuStyle(.borderedButton)
        .controlSize(.regular)
        .fixedSize()
        .disabled(config.items.count >= RadialLauncherConfig.maxItemsCount)
    }

    // MARK: - 2. Tetikleyici Kısayol, Çift Basış & Uygulama Geçiş Davranışı

    private var triggerAndSwitchingCard: some View {
        SCSectionCard(tokens: tokens) {
            HStack {
                Label(L10n.text(.wheelTriggerSectionTitle), systemImage: "command.circle.fill")
                    .font(.headline)
                Spacer()
                Button {
                    hotkeyValidationError = false
                    appState.updateRadialLauncher {
                        $0.trigger = .fnKey
                        $0.doublePressToTrigger = false
                    }
                } label: {
                    Label(L10n.text(.wheelResetTriggerButton), systemImage: "arrow.counterclockwise")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        } content: {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center) {
                    Text(L10n.text(.wheelTriggerKeyLabel))
                        .font(.subheadline.weight(.medium))
                    Spacer()
                    Picker(L10n.text(.wheelTriggerKeyLabel), selection: Binding(
                        get: { triggerTag },
                        set: { newTag in
                            hotkeyValidationError = false
                            switch newTag {
                            case .fnKey:
                                _ = appState.setRadialTrigger(.fnKey)
                            case .custom:
                                let fallback = customComboDraft ?? KeyCombo(keyCode: UInt16(kVK_Space), modifiers: .option)
                                customComboDraft = fallback
                                _ = appState.setRadialTrigger(.keyCombo(fallback))
                            case .disabled:
                                _ = appState.setRadialTrigger(.disabled)
                            }
                        }
                    )) {
                        Text(L10n.text(.wheelTriggerFnOption)).tag(TriggerSelectionTag.fnKey)
                        Text(L10n.text(.wheelTriggerCustomOption)).tag(TriggerSelectionTag.custom)
                        Text(L10n.text(.wheelTriggerDisabledOption)).tag(TriggerSelectionTag.disabled)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(maxWidth: 360)
                    .accessibilityLabel(L10n.text(.wheelTriggerKeyLabel))
                }

                if triggerTag == .custom {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Spacer()
                            ShortcutRecorderView(
                                keyCombo: Binding(
                                    get: { config.trigger.customKeyCombo ?? customComboDraft },
                                    set: { newCombo in
                                        if let combo = newCombo {
                                            if GlobalHotkeyManager.isValidGlobalHotkey(combo) {
                                                hotkeyValidationError = false
                                                customComboDraft = combo
                                                _ = appState.setRadialTrigger(.keyCombo(combo))
                                            } else {
                                                hotkeyValidationError = true
                                            }
                                        } else {
                                            hotkeyValidationError = false
                                            _ = appState.setRadialTrigger(.disabled)
                                        }
                                    }
                                )
                            )
                        }

                        if hotkeyValidationError {
                            Label(L10n.text(.pauseHotkeyRequiresModifier), systemImage: "exclamationmark.triangle.fill")
                                .font(.caption)
                                .foregroundStyle(tokens.statusWarning)
                        }
                    }
                } else if triggerTag == .fnKey {
                    // Çift Basış (Double-press and hold) anahtarı
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L10n.text(.wheelDoublePressToggle))
                                .font(.subheadline.weight(.medium))
                            Text(L10n.text(.wheelDoublePressDesc))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Toggle(L10n.text(.wheelDoublePressToggle), isOn: Binding(
                            get: { config.doublePressToTrigger },
                            set: { val in appState.updateRadialLauncher { $0.doublePressToTrigger = val } }
                        ))
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .accessibilityLabel(L10n.text(.wheelDoublePressToggle))
                    }

                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "globe")
                            .foregroundStyle(tokens.accent)
                            .padding(.top, 1)
                            .accessibilityHidden(true)
                        Text(L10n.text(.wheelFnGlobeTip))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous)
                            .fill(tokens.accentSoft.opacity(0.45))
                    )
                }

                Divider()

                // Çalışma Modu (Basılı Tut & Bırak / Bas-Aç)
                HStack {
                    Text(L10n.text(.wheelActivationModeLabel))
                        .font(.subheadline.weight(.medium))
                    Spacer()
                    Picker(L10n.text(.wheelActivationModeLabel), selection: Binding(
                        get: { config.activationMode },
                        set: { mode in
                            appState.updateRadialLauncher { $0.activationMode = mode }
                        }
                    )) {
                        ForEach(RadialActivationMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(maxWidth: 360)
                    .accessibilityLabel(L10n.text(.wheelActivationModeLabel))
                }

                Divider()

                // Hazır Fare Orta Tık (M3) ile App Wheel Aç switch'i
                HStack(alignment: .center, spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(L10n.text(.wheelMiddleClickToggle))
                                .font(.subheadline.weight(.medium))
                            SCKbdCap(
                                text: "M3",
                                tokens: tokens,
                                isActive: config.middleClickOpensWheel
                            )
                        }
                        Text(L10n.text(.wheelMiddleClickDesc))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle(L10n.text(.wheelMiddleClickToggle), isOn: Binding(
                        get: { config.middleClickOpensWheel },
                        set: { val in appState.updateRadialLauncher { $0.middleClickOpensWheel = val } }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .accessibilityLabel(L10n.text(.wheelMiddleClickToggle))
                }

                Divider()

                // Global "Diğer tüm uygulamaları gizle" ayarı
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.text(.wheelHideOtherAppsGlobal))
                            .font(.subheadline.weight(.medium))
                        Text(L10n.text(.wheelHideOtherAppsGlobalDesc))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle(L10n.text(.wheelHideOtherAppsGlobal), isOn: Binding(
                        get: { config.hideOtherAppsOnSwitch },
                        set: { val in appState.updateRadialLauncher { $0.hideOtherAppsOnSwitch = val } }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .accessibilityLabel(L10n.text(.wheelHideOtherAppsGlobal))
                }
            }
        }
    }

    // MARK: - 3. Menü Görünümü (Tiny → XLarge, Konum, Boyut, Kalınlık, İkon Önizleme)

    private var menuAppearanceCard: some View {
        SCSectionCard(tokens: tokens) {
            Label(L10n.text(.wheelAppearanceSectionTitle), systemImage: "paintbrush.pointed.fill")
                .font(.headline)
        } content: {
            VStack(alignment: .leading, spacing: 14) {
                // 5 kademeli boyut önayarı: Tiny | Small | Medium | Large | XLarge
                HStack(spacing: 4) {
                    ForEach(RadialWheelSizePreset.allCases) { preset in
                        let isSelected = (activeSizePreset == preset)
                        Button {
                            appState.applyRadialSizePreset(preset)
                        } label: {
                            Text(preset.title)
                                .font(.caption.weight(isSelected ? .semibold : .medium))
                                .foregroundStyle(isSelected ? Color.white : .primary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 7)
                                .background(
                                    RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous)
                                        .fill(isSelected ? tokens.accent : tokens.surfaceControl)
                                )
                                .overlay {
                                    RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous)
                                        .stroke(isSelected ? tokens.accent : tokens.borderSubtle, lineWidth: 1)
                                }
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }

                // Konum: İmleç altında / Ekran ortasında
                HStack {
                    Text(L10n.text(.wheelPositionModeLabel))
                        .font(.subheadline.weight(.medium))
                    Spacer()
                    Picker(L10n.text(.wheelPositionModeLabel), selection: Binding(
                        get: { config.positionMode },
                        set: { pos in
                            appState.updateRadialLauncher { $0.positionMode = pos }
                        }
                    )) {
                        ForEach(RadialPositionMode.allCases) { pos in
                            Text(pos.title).tag(pos)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(maxWidth: 320)
                    .accessibilityLabel(L10n.text(.wheelPositionModeLabel))
                }

                Divider()

                // Menü boyutu (220–420 pt)
                sliderRow(
                    title: L10n.text(.wheelDiameterLabel),
                    value: Binding(
                        get: { config.diameter },
                        set: { val in appState.updateRadialLauncher(debounceSave: true) { $0.diameter = val } }
                    ),
                    range: 220...420,
                    unit: "pt"
                )

                // Halka kalınlığı (56–120 pt)
                sliderRow(
                    title: L10n.text(.wheelThicknessLabel),
                    value: Binding(
                        get: { config.ringThickness },
                        set: { val in appState.updateRadialLauncher(debounceSave: true) { $0.ringThickness = val } }
                    ),
                    range: 56...120,
                    unit: "pt"
                )

                Divider()

                // Uygulama adlarını göster / Merkez adı / Çalışan uygulama göstergesi
                toggleRow(
                    title: L10n.text(.wheelShowAppNamesToggle),
                    isOn: Binding(
                        get: { config.showAppNames },
                        set: { val in appState.updateRadialLauncher { $0.showAppNames = val } }
                    )
                )

                toggleRow(
                    title: L10n.text(.wheelShowCenterLabelToggle),
                    isOn: Binding(
                        get: { config.showCenterLabel },
                        set: { val in appState.updateRadialLauncher { $0.showCenterLabel = val } }
                    )
                )

                toggleRow(
                    title: L10n.text(.wheelShowRunningDotsToggle),
                    isOn: Binding(
                        get: { config.showRunningDots },
                        set: { val in appState.updateRadialLauncher { $0.showRunningDots = val } }
                    )
                )

                Divider()

                // Canlı büyüyen/küçülen Finder ikonu ile Uygulama İkon Boyutu
                HStack(alignment: .center, spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(L10n.text(.wheelIconSizeLabel))
                                .font(.subheadline)
                            Spacer()
                            Text(RadialWheelSizePreset.iconTier(for: config.iconSize).title)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(tokens.accent)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(tokens.accentSoft))
                        }

                        Slider(
                            value: Binding(
                                get: { config.iconSize },
                                set: { val in appState.updateRadialLauncher(debounceSave: true) { $0.iconSize = val } }
                            ),
                            in: 32...64,
                            step: 2
                        )
                        .tint(tokens.accent)
                        .accessibilityLabel(L10n.text(.wheelIconSizeLabel))
                        .accessibilityValue(RadialWheelSizePreset.iconTier(for: config.iconSize).title)
                    }

                    Image(nsImage: finderPreviewIcon)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: CGFloat(config.iconSize), height: CGFloat(config.iconSize))
                        .frame(width: 68, height: 68)
                        .accessibilityHidden(true)
                }
            }
        }
    }

    // MARK: - 4. Diğer Tercihler (Animasyonlar, Açık Kalma, Klavye, Haptic, Seçim Toleransı)

    private var otherPreferencesCard: some View {
        SCSectionCard(tokens: tokens) {
            Label(L10n.text(.wheelOtherPreferencesTitle), systemImage: "slider.horizontal.3")
                .font(.headline)
        } content: {
            VStack(alignment: .leading, spacing: 12) {
                toggleRow(
                    title: L10n.text(.wheelShowWithAnimationToggle),
                    isOn: Binding(
                        get: { config.showLauncherWithAnimation },
                        set: { val in appState.updateRadialLauncher { $0.showLauncherWithAnimation = val } }
                    )
                )

                // Yalnızca "Başlatıcıyı animasyonla göster" açıkken Fade-in hız seçeneğini göster
                if config.showLauncherWithAnimation {
                    HStack {
                        Text(L10n.text(.wheelAnimationSpeedLabel))
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Picker(L10n.text(.wheelAnimationSpeedLabel), selection: Binding(
                            get: { config.animationSpeed },
                            set: { speed in appState.updateRadialLauncher { $0.animationSpeed = speed } }
                        )) {
                            ForEach(RadialAnimationSpeed.allCases) { speed in
                                Text(speed.title).tag(speed)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(minWidth: 180, idealWidth: 240, maxWidth: 280)
                        .accessibilityLabel(L10n.text(.wheelAnimationSpeedLabel))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous)
                            .fill(tokens.surfaceControl.opacity(0.65))
                    )
                }

                toggleRow(
                    title: L10n.text(.wheelAnimateSelectionToggle),
                    isOn: Binding(
                        get: { config.animateSelectionChanges },
                        set: { val in appState.updateRadialLauncher { $0.animateSelectionChanges = val } }
                    )
                )

                toggleRow(
                    title: L10n.text(.wheelKeepVisibleAfterSwitchToggle),
                    isOn: Binding(
                        get: { config.keepMenuVisibleAfterActivation },
                        set: { val in appState.updateRadialLauncher { $0.keepMenuVisibleAfterActivation = val } }
                    )
                )

                Divider()

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.text(.wheelAllowKeyboardSelectionToggle))
                            .font(.subheadline)
                        Text(L10n.text(.wheelAllowKeyboardSelectionDesc))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle(L10n.text(.wheelAllowKeyboardSelectionToggle), isOn: Binding(
                        get: { config.allowKeyboardSelection },
                        set: { val in appState.updateRadialLauncher { $0.allowKeyboardSelection = val } }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .accessibilityLabel(L10n.text(.wheelAllowKeyboardSelectionToggle))
                }

                toggleRow(
                    title: L10n.text(.wheelEnableHapticToggle),
                    isOn: Binding(
                        get: { config.enableHapticFeedback },
                        set: { val in
                            appState.updateRadialLauncher { $0.enableHapticFeedback = val }
                            if val {
                                RadialLauncherPanelController.performHaptic(
                                    intensity: config.hapticIntensity,
                                    enabled: true
                                )
                            }
                        }
                    )
                )

                // Titreşim Yoğunluğu: Az / Orta / Çok hazır seçenekleri + hassas yoğunluk kaydırıcısı
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Text(L10n.text(.wheelHapticIntensityLabel))
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)

                        Spacer()

                        Text("\(Int((config.hapticIntensity * 100).rounded()))%")
                            .font(.caption.monospacedDigit().weight(.semibold))
                            .foregroundStyle(tokens.accent)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(tokens.surfaceControl))

                        Button {
                            RadialLauncherPanelController.performHaptic(
                                intensity: config.hapticIntensity,
                                enabled: true
                            )
                        } label: {
                            Label(L10n.text(.wheelHapticTestButton), systemImage: "hand.tap.fill")
                                .font(.caption.weight(.semibold))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                    }

                    HStack(spacing: 6) {
                        ForEach(RadialHapticPreset.allCases) { preset in
                            let isSelected = preset.matches(config.hapticIntensity)
                            Button {
                                appState.updateRadialLauncher { $0.hapticIntensity = preset.intensity }
                                RadialLauncherPanelController.performHaptic(
                                    intensity: preset.intensity,
                                    enabled: true
                                )
                            } label: {
                                Text(preset.title)
                                    .font(.caption.weight(isSelected ? .semibold : .medium))
                                    .foregroundStyle(isSelected ? Color.white : .primary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 5)
                                    .background(
                                        RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous)
                                            .fill(isSelected ? tokens.accent : tokens.surfaceControl)
                                    )
                                    .overlay {
                                        RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous)
                                            .stroke(isSelected ? tokens.accent : tokens.borderSubtle, lineWidth: 1)
                                    }
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(isSelected ? .isSelected : [])
                        }
                    }

                    Slider(
                        value: Binding(
                            get: { config.hapticIntensity },
                            set: { val in appState.updateRadialLauncher(debounceSave: true) { $0.hapticIntensity = val } }
                        ),
                        in: 0.05...1.0,
                        step: 0.05
                    ) { editing in
                        if !editing {
                            RadialLauncherPanelController.performHaptic(
                                intensity: config.hapticIntensity,
                                enabled: true
                            )
                        }
                    }
                    .tint(tokens.accent)
                    .accessibilityLabel(L10n.text(.wheelHapticIntensityLabel))
                    .accessibilityValue("\(Int((config.hapticIntensity * 100).rounded()))%")
                }
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous)
                        .fill(tokens.surfaceControl.opacity(0.65))
                )
                .disabled(!config.enableHapticFeedback)
                .opacity(config.enableHapticFeedback ? 1.0 : 0.45)

                Divider()

                toggleRow(
                    title: L10n.text(.wheelSelectionToleranceToggle),
                    isOn: Binding(
                        get: { config.selectionToleranceEnabled },
                        set: { val in appState.updateRadialLauncher { $0.selectionToleranceEnabled = val } }
                    )
                )

                sliderRow(
                    title: L10n.text(.wheelSelectionDistanceLabel),
                    value: Binding(
                        get: { config.selectionTolerance },
                        set: { val in appState.updateRadialLauncher(debounceSave: true) { $0.selectionTolerance = val } }
                    ),
                    range: 0...360,
                    unit: "pt"
                )
                .disabled(!config.selectionToleranceEnabled)
                .opacity(config.selectionToleranceEnabled ? 1.0 : 0.45)
            }
        }
    }

    // MARK: - 5. Tümünü Sıfırla Butonu

    private var resetAllButton: some View {
        Button(role: .destructive) {
            showResetAllConfirm = true
        } label: {
            Label(L10n.text(.wheelResetAllButton), systemImage: "exclamationmark.triangle.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(tokens.statusDanger)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
        }
        .buttonStyle(.bordered)
        .tint(tokens.statusDanger)
    }

    // MARK: - Palet Satırı & Yardımcılar

    @ViewBuilder
    private func paletteRow(item: RadialWheelItem, index: Int) -> some View {
        let resolvedURL = cachedItemURLs[item.id]
        let isInstalled = (resolvedURL != nil)

        HStack(spacing: 10) {
            Text("\(index + 1)")
                .font(.caption.monospacedDigit().weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(width: 18)

            Group {
                if let url = resolvedURL {
                    Image(nsImage: WheelIconCache.shared.icon(for: url))
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                } else {
                    Image(systemName: symbolForKind(item.kind))
                        .font(.system(size: 16))
                        .foregroundStyle(tokens.statusWarning)
                        .accessibilityHidden(true)
                }
            }
            .frame(width: 26, height: 26)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(item.displayName)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .help(item.displayName)

                    Text(L10n.wheelItemKind(item.kind))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(tokens.surfaceControl))

                    if !isInstalled {
                        Text(L10n.text(.wheelStatusInstalledMissing))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(tokens.statusWarning)
                    }
                }

                if let subtitle = item.bundleIdentifier ?? item.path {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .help(subtitle)
                }
            }

            Spacer(minLength: 6)

            // Öğe başına başlatma davranışı popover'ı (yalnızca uygulamalar için)
            if item.kind == .application {
                Button {
                    behaviorPopoverItemID = (behaviorPopoverItemID == item.id) ? nil : item.id
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle((item.hideOthersOnLaunch || item.excludeFromRunningApps) ? tokens.accent : .secondary)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help(L10n.text(.edit) + " " + item.displayName)
                .accessibilityLabel(L10n.text(.edit) + " " + item.displayName)
                .popover(isPresented: Binding(
                    get: { behaviorPopoverItemID == item.id },
                    set: { open in
                        if !open && behaviorPopoverItemID == item.id {
                            behaviorPopoverItemID = nil
                        }
                    }
                )) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(item.displayName)
                            .font(.headline)

                        Toggle(L10n.text(.wheelHideOthersOption), isOn: Binding(
                            get: { item.hideOthersOnLaunch },
                            set: { val in
                                var copy = item
                                copy.hideOthersOnLaunch = val
                                appState.updateRadialItem(copy)
                            }
                        ))

                        Toggle(L10n.text(.wheelToggleHideOption), isOn: Binding(
                            get: { item.toggleHideIfFrontmost },
                            set: { val in
                                var copy = item
                                copy.toggleHideIfFrontmost = val
                                appState.updateRadialItem(copy)
                            }
                        ))

                        Toggle(L10n.text(.wheelActivateAllWindowsOption), isOn: Binding(
                            get: { item.activateAllWindows },
                            set: { val in
                                var copy = item
                                copy.activateAllWindows = val
                                appState.updateRadialItem(copy)
                            }
                        ))

                        Toggle(L10n.text(.wheelExcludeFromRunningOption), isOn: Binding(
                            get: { item.excludeFromRunningApps },
                            set: { val in
                                var copy = item
                                copy.excludeFromRunningApps = val
                                appState.updateRadialItem(copy)
                            }
                        ))
                    }
                    .padding(14)
                    .frame(minWidth: 260, idealWidth: 290, maxWidth: 340)
                }
            }

            HStack(spacing: 3) {
                Button {
                    appState.moveRadialItem(id: item.id, offset: -1)
                } label: {
                    Image(systemName: "chevron.up")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(index == 0)
                .help(item.displayName)
                .accessibilityLabel("↑ \(item.displayName)")

                Button {
                    appState.moveRadialItem(id: item.id, offset: 1)
                } label: {
                    Image(systemName: "chevron.down")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(index == config.items.count - 1)
                .help(item.displayName)
                .accessibilityLabel("↓ \(item.displayName)")
            }

            Button(role: .destructive) {
                itemPendingDelete = item
            } label: {
                Image(systemName: "trash")
                    .foregroundStyle(tokens.statusDanger)
            }
            .buttonStyle(.bordered)
            .tint(tokens.statusDanger)
            .controlSize(.small)
            .help("\(L10n.text(.delete)) \(item.displayName)")
            .accessibilityLabel("\(L10n.text(.delete)) \(item.displayName)")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous)
                .fill(tokens.surfaceControl)
        )
        .overlay {
            RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous)
                .stroke(tokens.borderSubtle, lineWidth: 1)
        }
    }

    private func toggleRow(title: String, isOn: Binding<Bool>) -> some View {
        HStack {
            Text(title)
                .font(.subheadline)
            Spacer()
            Toggle(title, isOn: isOn)
                .toggleStyle(.switch)
                .labelsHidden()
                .accessibilityLabel(title)
        }
    }

    private func sliderRow(
        title: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        unit: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                    .font(.subheadline)
                Spacer()
                Text("\(Int(value.wrappedValue.rounded())) \(unit)")
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .foregroundStyle(tokens.accent)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(tokens.surfaceControl))
            }
            Slider(value: value, in: range, step: 2)
                .tint(tokens.accent)
                .accessibilityLabel(title)
                .accessibilityValue("\(Int(value.wrappedValue.rounded())) \(unit)")
        }
    }

    private func symbolForKind(_ kind: RadialWheelItemKind) -> String {
        switch kind {
        case .application: return "app.dashed"
        case .folder: return "folder.fill"
        case .file: return "doc.fill"
        }
    }

    private func handleFileDrop(providers: [NSItemProvider]) -> Bool {
        var accepted = false
        for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            accepted = true
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                let url: URL?
                if let data = item as? Data {
                    url = URL(dataRepresentation: data, relativeTo: nil)
                } else if let directURL = item as? URL {
                    url = directURL
                } else {
                    url = nil
                }
                guard let fileURL = url else { return }
                Task { @MainActor in
                    appState.addRadialItemFromURL(fileURL)
                }
            }
        }
        return accepted
    }

    // MARK: - Dinamik Halkalar (Pano Geçmişi & Son İndirilenler)

    private var dynamicRingsCard: some View {
        let dyn = appState.config.appWheelDynamicModes
        let cta = DownloadsPermissionCTA.resolve(accessStatus: appState.downloadsAccessStatus)

        return SCSectionCard(tokens: tokens, highlighted: false) {
            HStack {
                Image(systemName: "sparkles.rectangle.stack.fill")
                    .foregroundStyle(tokens.accent)
                    .accessibilityHidden(true)
                Text(L10n.text(.wheelDynamicSectionTitle))
                    .font(.headline)
                Spacer()
            }
        } content: {
            VStack(alignment: .leading, spacing: 14) {
                // 1. Pano Geçmişi Halkası
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(L10n.text(.wheelClipboardRingToggle))
                                .font(.callout.weight(.medium))
                            Text("\(appState.clipboardEntries.count)/\(dyn.clipboardMaxItems)")
                                .font(.caption.monospacedDigit().weight(.semibold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1)
                                .background(Capsule().fill(tokens.surfaceControl))
                        }
                        Text(L10n.text(.wheelClipboardRingDesc))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Toggle(L10n.text(.wheelClipboardRingToggle), isOn: Binding(
                        get: { dyn.clipboardRingEnabled },
                        set: { enabled in
                            appState.updateDynamicWheelModes { $0.clipboardRingEnabled = enabled }
                        }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .accessibilityLabel(L10n.text(.wheelClipboardRingToggle))
                }

                if dyn.clipboardRingEnabled {
                    HStack {
                        Toggle(L10n.text(.wheelClipboardAutoPasteToggle), isOn: Binding(
                            get: { dyn.clipboardAutoPaste },
                            set: { val in
                                appState.updateDynamicWheelModes { $0.clipboardAutoPaste = val }
                            }
                        ))
                        .font(.caption)

                        Spacer()

                        Button(role: .destructive) {
                            showClearClipboardConfirm = true
                        } label: {
                            Label(L10n.text(.wheelClipboardClearButton), systemImage: "trash")
                        }
                        .buttonStyle(.bordered)
                        .tint(tokens.statusDanger)
                        .controlSize(.small)
                        .disabled(appState.clipboardEntries.isEmpty)
                    }
                }

                Divider()

                // 2. Son İndirilenler Halkası (Varsayılan Kapalı — Açıldığında ~/Downloads İzni İstenir)
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(L10n.text(.wheelDownloadsRingToggle))
                                .font(.callout.weight(.medium))
                            if dyn.downloadsRingEnabled {
                                Text("\(appState.recentDownloads.count)/\(dyn.downloadsMaxItems)")
                                    .font(.caption.monospacedDigit().weight(.semibold))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 1)
                                    .background(Capsule().fill(tokens.surfaceControl))
                            }
                        }
                        Text(L10n.text(.wheelDownloadsRingDesc))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Toggle(L10n.text(.wheelDownloadsRingToggle), isOn: Binding(
                        get: { dyn.downloadsRingEnabled },
                        set: { enabled in
                            appState.updateDynamicWheelModes { $0.downloadsRingEnabled = enabled }
                        }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .accessibilityLabel(L10n.text(.wheelDownloadsRingToggle))
                }

                if cta.shouldShowGrantButton || appState.downloadsAccessStatus == .permissionDenied {
                    HStack(alignment: .center, spacing: 10) {
                        Image(systemName: appState.downloadsAccessStatus == .permissionDenied ? "exclamationmark.triangle.fill" : "folder.badge.questionmark")
                            .foregroundStyle(tokens.statusWarning)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(cta.title)
                                .font(.callout.weight(.medium))
                                .foregroundStyle(.primary)
                            Text(cta.message)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if cta.shouldShowGrantButton {
                            Button(cta.buttonTitle ?? Wheel2Strings.text(.grantPermissionButton)) {
                                appState.grantDownloadsPermissionInline()
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        } else {
                            Button(L10n.text(.permissionsOpenSettingsButton)) {
                                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_FilesAndFolders") {
                                    NSWorkspace.shared.open(url)
                                }
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                    }
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous)
                            .fill(tokens.statusWarning.opacity(0.12))
                    )
                }
            }
        }
    }
}
