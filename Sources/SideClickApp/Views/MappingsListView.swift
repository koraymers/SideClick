import AppKit
import SideClickCore
import SwiftUI

/// SideClick v2.0 Studio Workspace 1: Buttons (Screens 01, 02, 03 — 1:1 with `code.js`).
/// Airy Logi Options+ hardware stage, floating callouts with orthogonal elbow connectors,
/// origin-aware inline radio Action Customizer Popover, and 320pt Slide-In App Picker Drawer.
struct MappingsListView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var selectedHeroButton: Int? = nil
    @State private var isAppDrawerOpen: Bool = false
    @State private var actionSearchText: String = ""
    @State private var appSearchText: String = ""
    @State private var selectedAppBundleIds: Set<String> = []
    @State private var isAllRulesExpanded: Bool = false
    @State private var editorContext: MappingEditorContext?
    @State private var pendingDeleteProfile: AppButtonProfile?
    @State private var hasMountedPermissionBanner: Bool = false
    @State private var showColdLoadingIndicator: Bool = false

    // Preview hook support (used strictly by #if DEBUG snapshot generator)
    var initialSelectedButton: Int? = nil
    var initialAppDrawerOpen: Bool = false

    private var permissionBannerAnimation: Animation? {
        guard hasMountedPermissionBanner else { return nil }
        return SideClickTokens.Motion.resolve(
            SideClickTokens.Motion.gentleExit,
            reduceMotion: reduceMotion,
            opacityFallback: 0.12
        )
    }

    private var theme: ThemeConfig { appState.config.theme }

    private var tokens: SideClickTokens {
        SideClickTokens.resolve(theme: theme, colorScheme: colorScheme, contrast: contrast)
    }

    private var activeProfile: AppButtonProfile? {
        guard let id = appState.selectedProfileBundleId else { return nil }
        return appState.config.appButtonProfiles.first { $0.bundleIdentifier == id }
    }

    private var heroCallouts: [HeroCalloutDef] {
        [
            HeroCalloutDef(buttonNumber: 4, title: StudioV2Strings.text(.btnForwardShort), side: .left, hxRatio: 64, hyRatio: 146, cyOffset: 98),
            HeroCalloutDef(buttonNumber: 3, title: StudioV2Strings.text(.btnBackShort), side: .left, hxRatio: 64, hyRatio: 178, cyOffset: 178),
            HeroCalloutDef(buttonNumber: 5, title: StudioV2Strings.text(.btnThumbShort), side: .left, hxRatio: 42, hyRatio: 220, cyOffset: 258),
            HeroCalloutDef(buttonNumber: 2, title: StudioV2Strings.text(.btnMiddleShort), side: .right, hxRatio: 140, hyRatio: 74, cyOffset: 56),
            HeroCalloutDef(buttonNumber: 6, title: StudioV2Strings.text(.btnTopShort), side: .right, hxRatio: 140, hyRatio: 132, cyOffset: 132),
            HeroCalloutDef(buttonNumber: 7, title: StudioV2Strings.text(.btnThumbWheelShort), side: .right, hxRatio: 96, hyRatio: 174, cyOffset: 210)
        ]
    }

    private var quickActionChoices: [(id: String, title: String, action: ShortcutAction)] {
        [
            ("back", SystemAction.navigateBack.title, .systemAction(.navigateBack)),
            ("forward", SystemAction.navigateForward.title, .systemAction(.navigateForward)),
            ("copy", SystemAction.copy.title, .systemAction(.copy)),
            ("paste", SystemAction.paste.title, .systemAction(.paste)),
            ("undo", SystemAction.undo.title, .systemAction(.undo)),
            ("missionControl", SystemAction.missionControl.title, .systemAction(.missionControl)),
            ("appWheel", SystemAction.openAppWheel.title, .systemAction(.openAppWheel)),
            ("smartZoom", SystemAction.smartZoom.title, .systemAction(.smartZoom)),
            ("volumeDown", SystemAction.volumeDown.title, .systemAction(.volumeDown)),
            ("disabled", L10n.text(.editorKindDisable), .disabled)
        ]
    }

    var body: some View {
        ZStack(alignment: .trailing) {
            VStack(spacing: 0) {
                appProfileStrip
                    .padding(.horizontal, 28)
                    .padding(.top, 20)
                    .padding(.bottom, 10)
                    .background(tokens.surfaceCanvas)
                    .zIndex(2)

                if !appState.permissionStatus.minimumGranted {
                    permissionBanner
                        .padding(.horizontal, 28)
                        .padding(.bottom, 6)
                        .transition(
                            reduceMotion
                                ? .opacity
                                : .asymmetric(
                                    insertion: .opacity,
                                    removal: .offset(y: -8).combined(with: .opacity)
                                )
                        )
                        .zIndex(1)
                }

                ScrollView {
                    VStack(spacing: 18) {
                        heroStage
                            .frame(height: 510)

                        allRulesDisclosure
                            .padding(.horizontal, 28)
                            .padding(.bottom, 24)
                    }
                }
                .zIndex(0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(permissionBannerAnimation, value: appState.permissionStatus.minimumGranted)
            .zIndex(0)

            // Screen 03: Slide-In App Picker Drawer + Dim Scrim
            if isAppDrawerOpen {
                Color.black.opacity(tokens.isDark ? 0.56 : 0.28)
                    .ignoresSafeArea()
                    .onTapGesture {
                        closeAppDrawer()
                    }
                    .transition(.opacity)
                    .zIndex(1)

                appPickerDrawer
                    .frame(width: 320)
                    .frame(maxHeight: .infinity)
                    .transition(reduceMotion ? .opacity : .move(edge: .trailing))
                    .zIndex(2)
            }
        }
        .clipped()
        .onAppear {
            appState.isButtonsWorkspaceVisible = true
        }
        .onDisappear {
            appState.isButtonsWorkspaceVisible = false
        }
        .task(id: isAppDrawerOpen) {
            guard isAppDrawerOpen else {
                showColdLoadingIndicator = false
                return
            }
            if appState.hasLoadedInstalledApplications {
                showColdLoadingIndicator = false
                await appState.refreshInstalledApplications()
                return
            }
            let placeholderTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(150))
                guard !Task.isCancelled, !appState.hasLoadedInstalledApplications else { return }
                showColdLoadingIndicator = true
            }
            await appState.refreshInstalledApplications()
            placeholderTask.cancel()
            guard !Task.isCancelled else { return }
            let revealAnim = SideClickTokens.Motion.resolve(
                SideClickTokens.Motion.snappy,
                reduceMotion: reduceMotion,
                opacityFallback: 0.12
            )
            if showColdLoadingIndicator, let revealAnim {
                withAnimation(revealAnim) { showColdLoadingIndicator = false }
            } else {
                showColdLoadingIndicator = false
            }
        }
        .onAppear {
            if let initBtn = initialSelectedButton {
                selectedHeroButton = initBtn
            }
            if initialAppDrawerOpen {
                isAppDrawerOpen = true
            }
            appState.rescanMouseHardware()
            DispatchQueue.main.async {
                hasMountedPermissionBanner = true
            }
        }
        .onChange(of: appState.capturedTrigger) { trigger in
            guard let trigger else { return }
            let btn = trigger.buttonNumber
            appState.stopButtonCapture()
            openCustomizer(for: btn)
        }
        .sheet(item: $editorContext) { ctx in
            MappingEditorSheet(
                existingMapping: ctx.mapping,
                initialButtonNumber: ctx.initialButtonNumber
            )
            .environmentObject(appState)
            .tint(tokens.accent)
        }
        .confirmationDialog(
            pendingDeleteProfile.map { $0.displayName } ?? "",
            isPresented: Binding(
                get: { pendingDeleteProfile != nil },
                set: { if !$0 { pendingDeleteProfile = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button(L10n.text(.delete), role: .destructive) {
                if let profile = pendingDeleteProfile {
                    appState.removeAppButtonProfile(bundleIdentifier: profile.bundleIdentifier)
                    if appState.selectedProfileBundleId == profile.bundleIdentifier {
                        appState.selectedProfileBundleId = nil
                    }
                }
                pendingDeleteProfile = nil
            }
            Button(L10n.text(.cancel), role: .cancel) { pendingDeleteProfile = nil }
        }
    }

    // MARK: - Top App Profile Strip (1:1 with code.js `appProfileStrip`)

    private var appProfileStrip: some View {
        SCWorkspaceHeader(
            title: StudioV2Strings.text(.wsButtons),
            subtitle: StudioV2Strings.text(.wsButtonsSubtitle),
            tokens: tokens
        ) {
            HStack(spacing: 8) {
                Button {
                    appState.selectedProfileBundleId = nil
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "square.grid.2x2")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(appState.selectedProfileBundleId == nil ? tokens.accentText : tokens.textSecondary)
                        Text(AppRulesStrings.text(.globalProfileTitle))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(appState.selectedProfileBundleId == nil ? tokens.textPrimary : tokens.textSecondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(
                        Capsule()
                            .fill(appState.selectedProfileBundleId == nil ? tokens.accentSoft : tokens.surfaceCard)
                    )
                    .overlay {
                        Capsule()
                            .stroke(appState.selectedProfileBundleId == nil ? tokens.accentBorder : tokens.borderSubtle, lineWidth: 1)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(appState.selectedProfileBundleId == nil ? .isSelected : [])

                ForEach(appState.config.appButtonProfiles) { profile in
                    let isSelected = (appState.selectedProfileBundleId?.lowercased() == profile.bundleIdentifier.lowercased())
                    Button {
                        appState.selectedProfileBundleId = profile.bundleIdentifier
                    } label: {
                        SCAppIconBadge(
                            displayName: profile.displayName,
                            bundleIdentifier: profile.bundleIdentifier,
                            size: 26
                        )
                        .padding(2)
                        .overlay {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(isSelected ? tokens.accent : Color.clear, lineWidth: 1.75)
                        }
                    }
                    .buttonStyle(.plain)
                    .help(profile.displayName)
                    .accessibilityLabel(profile.displayName)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                    .contextMenu {
                        Button(StudioV2Strings.text(.resetDefaults)) {
                            appState.resetAppProfileToGlobal(bundleIdentifier: profile.bundleIdentifier)
                        }
                        Button(L10n.text(.delete), role: .destructive) {
                            pendingDeleteProfile = profile
                        }
                    }
                }

                Button {
                    openAppDrawer()
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(tokens.textPrimary)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(tokens.surfaceCard))
                        .overlay {
                            Circle().stroke(tokens.borderStrong, lineWidth: 1)
                        }
                }
                .buttonStyle(.plain)
                .help(StudioV2Strings.text(.addAppProfileTitle))
                .accessibilityLabel(StudioV2Strings.text(.addAppProfileTitle))
            }
        }
    }

    private var permissionBanner: some View {
        HStack(alignment: .center, spacing: SideClickTokens.Space.sm) {
            Button {
                SideClickPermissionFlowBridge.shared.requestAccessibility()
            } label: {
                SCStatusPill(
                    title: StudioV2Strings.text(.setupNeeded),
                    color: tokens.statusWarning,
                    textColor: tokens.statusWarningText,
                    tokens: tokens
                )
            }
            .buttonStyle(.plain)
            .fixedSize(horizontal: true, vertical: false)
            .help(L10n.text(.mappingsOpenPermissions))
            .accessibilityLabel(StudioV2Strings.text(.setupNeeded))
            .accessibilityHint(L10n.text(.mappingsOpenPermissions))

            Text(L10n.text(.mappingsPermissionBanner))
                .font(.system(size: 12))
                .foregroundStyle(tokens.textSecondary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                SideClickPermissionFlowBridge.shared.requestAccessibility()
            } label: {
                HStack(spacing: 5) {
                    Text(L10n.text(.mappingsOpenPermissions))
                        .lineLimit(1)
                    Image(systemName: "arrow.up.forward")
                        .font(.system(size: 10, weight: .semibold))
                        .accessibilityHidden(true)
                }
                .frame(minHeight: 16)
            }
            .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
            .fixedSize(horizontal: true, vertical: false)
            .layoutPriority(1)
            .accessibilityLabel(L10n.text(.mappingsOpenPermissions))
            .accessibilityHint(L10n.text(.mappingsPermissionBanner))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous)
                .fill(tokens.surfaceCard)
        )
        .overlay {
            RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous)
                .stroke(tokens.statusWarning.opacity(tokens.isDark ? 0.30 : 0.24), lineWidth: 1)
        }
    }

    // MARK: - Center Airy Mouse Hero Stage (Screens 01 & 02)

    private var heroStage: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let hasPopover = (selectedHeroButton != nil && !isAppDrawerOpen)
            let isCompactRightOverlay = hasPopover || isAppDrawerOpen
            let mouseW: CGFloat = 220
            let mouseH: CGFloat = 330
            let centerShift: CGFloat = isCompactRightOverlay ? -105 : 0
            let mouseX = max(195, (w - mouseW) * 0.5 + centerShift)
            let mouseY: CGFloat = 58
            let calloutW: CGFloat = 172

            ZStack(alignment: .topLeading) {
                // Sculpted Ergonomic Mouse Illustration
                StudioMouseHeroCanvas(isDark: tokens.isDark, width: mouseW, height: mouseH)
                    .position(x: mouseX + mouseW * 0.5, y: mouseY + mouseH * 0.5)
                    .animation(
                        SideClickTokens.Motion.resolve(SideClickTokens.Motion.gentle, reduceMotion: reduceMotion),
                        value: isCompactRightOverlay
                    )

                // Elbow Connectors + Hotspot Rings + Floating Callout Cards
                ForEach(heroCallouts) { item in
                    let isRight = (item.side == .right)
                    let shouldHide = isCompactRightOverlay && isRight
                    if !shouldHide {
                        let hx = mouseX + item.hxRatio
                        let hy = mouseY + item.hyRatio
                        let cx = isRight ? (mouseX + mouseW + 30) : max(24, mouseX - calloutW - 26)
                        let cy = mouseY + item.cyOffset
                        let isActive = (selectedHeroButton == item.buttonNumber)
                        let isPressed = appState.livePressedButtons.contains(item.buttonNumber)
                        let actionSummary = summaryForButton(item.buttonNumber)
                        let isOverridden = isButtonOverriddenInActiveProfile(item.buttonNumber)

                        // Orthogonal leader line
                        let edgeX = isRight ? cx : (cx + calloutW)
                        let startX = isRight ? (hx + 11) : (hx - 11)
                        StudioElbowConnector(
                            start: CGPoint(x: startX, y: hy + 10),
                            end: CGPoint(x: edgeX, y: cy + 26)
                        )
                        .stroke(
                            isActive || isPressed ? tokens.accent : tokens.borderStrong,
                            style: StrokeStyle(lineWidth: isActive || isPressed ? 1.8 : 1.1, lineCap: .round, lineJoin: .round)
                        )
                        .allowsHitTesting(false)

                        // Hotspot ring
                        Button {
                            openCustomizer(for: item.buttonNumber)
                        } label: {
                            StudioHotspotRing(
                                tokens: tokens,
                                isActive: isActive,
                                isLivePressed: isPressed
                            )
                            .frame(width: 28, height: 28)
                            .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .position(x: hx, y: hy + 10)
                        .accessibilityLabel(item.title)

                        // Floating Callout Card
                        Button {
                            openCustomizer(for: item.buttonNumber)
                        } label: {
                            StudioFloatingCalloutCard(
                                title: item.title,
                                subtitle: actionSummary,
                                tokens: tokens,
                                isActive: isActive,
                                isOverridden: isOverridden,
                                width: calloutW
                            )
                        }
                        .buttonStyle(.plain)
                        .position(x: cx + calloutW * 0.5, y: cy + 26)
                        .accessibilityLabel("\(item.title): \(actionSummary)")
                    }
                }

                // Bottom quiet hint pill + Capture Button + optional Logitech badge
                if !isCompactRightOverlay {
                    HStack(spacing: 10) {
                        if let mouse = appState.detectedPrimaryMouse, mouse.isLogitech {
                            LogitechBrandBadge(compact: true)
                        }

                        HStack(spacing: 7) {
                            Circle()
                                .fill(appState.detectedPrimaryMouse != nil ? tokens.statusPositive : tokens.statusWarning)
                                .frame(width: 6, height: 6)
                            Text(
                                appState.detectedPrimaryMouse != nil
                                    ? StudioV2Strings.text(.pressSideButtonHint)
                                    : StudioV2Strings.text(.noExternalMouse)
                            )
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(tokens.textSecondary)
                            .lineLimit(1)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(tokens.surfaceCard))
                        .overlay {
                            Capsule().stroke(tokens.borderSubtle, lineWidth: 1)
                        }

                        Button {
                            if appState.isCapturingButton {
                                appState.stopButtonCapture()
                            } else {
                                appState.startButtonCapture()
                            }
                        } label: {
                            Text(appState.isCapturingButton ? L10n.text(.cancel) : StudioV2Strings.text(.captureButton))
                        }
                        .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
                    }
                    .position(x: w * 0.5, y: 454)
                }

                // Screen 02: Origin-Aware Inline Action Customizer Popover
                if let btnNum = selectedHeroButton, !isAppDrawerOpen {
                    actionCustomizerPopover(for: btnNum)
                        .frame(width: 316)
                        .position(x: max(480, w - 186), y: 242)
                        .transition(
                            reduceMotion
                                ? .opacity
                                : .scale(scale: 0.96).combined(with: .opacity)
                        )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    // MARK: - Screen 02: Inline Action Customizer Popover

    private func actionCustomizerPopover(for buttonNumber: Int) -> some View {
        let currentAction = activeActionForButton(buttonNumber)
        let filtered = quickActionChoices.filter { choice in
            actionSearchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                || choice.title.localizedCaseInsensitiveContains(actionSearchText)
        }

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(StudioV2Strings.text(.customizeTitle)) \(MouseButtonLabel.title(for: buttonNumber))")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(tokens.textPrimary)
                    Text(activeProfile.map { "\(StudioV2Strings.text(.applyOnlyInApp)) (\($0.displayName))" } ?? StudioV2Strings.text(.applyAllApps))
                        .font(.system(size: 11))
                        .foregroundStyle(tokens.textMuted)
                }
                Spacer()
                Button {
                    closeCustomizer()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(tokens.textMuted)
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L10n.text(.close))
                .keyboardShortcut(.escape, modifiers: [])
            }

            // Search bar
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12))
                    .foregroundStyle(tokens.textMuted)
                TextField(StudioV2Strings.text(.searchActionsPlaceholder), text: $actionSearchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(tokens.surfaceControl))
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(tokens.borderSubtle, lineWidth: 1)
            }

            // Radio list (Logi Options+ Violet selected row)
            ScrollView {
                VStack(spacing: 4) {
                    ForEach(filtered, id: \.id) { choice in
                        let isSelected = (currentAction == choice.action)
                        Button {
                            assignAction(choice.action, to: buttonNumber)
                        } label: {
                            HStack(spacing: 10) {
                                ZStack {
                                    Circle()
                                        .fill(isSelected ? tokens.onAccent : tokens.surfaceControl)
                                        .frame(width: 16, height: 16)
                                        .overlay {
                                            if !isSelected {
                                                Circle().stroke(tokens.borderStrong, lineWidth: 1)
                                            }
                                        }
                                    if isSelected {
                                        Circle()
                                            .fill(tokens.accent)
                                            .frame(width: 6, height: 6)
                                    }
                                }
                                Text(choice.title)
                                    .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                                    .foregroundStyle(isSelected ? tokens.onAccent : tokens.textPrimary)
                                    .lineLimit(1)
                                Spacer()
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(isSelected ? tokens.accent : Color.clear)
                            )
                            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(maxHeight: 240)

            // More actions link → opens full MappingEditorSheet
            Button {
                let existing = appState.config.mappings.first { $0.trigger.buttonNumber == buttonNumber && $0.trigger.modifiers.isEmpty }
                closeCustomizer()
                editorContext = MappingEditorContext(mapping: existing, initialButtonNumber: buttonNumber)
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                    Text(StudioV2Strings.text(.moreActions))
                        .font(.system(size: 12, weight: .medium))
                }
                .foregroundStyle(tokens.accentText)
            }
            .buttonStyle(.plain)

            SCHairlineDivider(tokens: tokens)

            HStack {
                Button(L10n.text(.reset)) {
                    resetButton(buttonNumber)
                }
                .buttonStyle(SCSecondaryButtonStyle(tokens: tokens, isGhost: true))
                Spacer()
                Button(StudioV2Strings.text(.done)) {
                    closeCustomizer()
                }
                .buttonStyle(SCPrimaryButtonStyle(tokens: tokens))
            }
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: SideClickTokens.Radius.lg, style: .continuous)
                .fill(tokens.surfaceCardElevated)
        )
        .overlay {
            RoundedRectangle(cornerRadius: SideClickTokens.Radius.lg, style: .continuous)
                .stroke(tokens.borderStrong, lineWidth: 1)
        }
        .shadow(
            color: Color.black.opacity(tokens.isDark ? 0.50 : 0.14),
            radius: tokens.isDark ? 24 : 20,
            x: 0,
            y: tokens.isDark ? 12 : 10
        )
    }

    // MARK: - Screen 03: Slide-In App Picker Drawer

    private var appPickerDrawer: some View {
        let allApps = appState.discoveredApplicationsForPicker()
        let query = appSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let matchingApps = allApps.filter { app in
            query.isEmpty || app.appName.localizedCaseInsensitiveContains(query)
        }
        let filteredRunning = matchingApps.filter(\.isRunning)
        let filteredInstalled = matchingApps.filter { !$0.isRunning }
        let existingProfileBundleIds = Set(appState.config.appButtonProfiles.map { $0.bundleIdentifier.lowercased() })
        let validSelection = selectedAppBundleIds.filter { !existingProfileBundleIds.contains($0.lowercased()) }
        let isColdLoading = showColdLoadingIndicator && !appState.hasLoadedInstalledApplications

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(StudioV2Strings.text(.addAppProfileTitle))
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(tokens.textPrimary)
                    Text(StudioV2Strings.text(.addAppProfileSubtitle))
                        .font(.system(size: 11))
                        .foregroundStyle(tokens.textMuted)
                }
                Spacer()
                Button {
                    closeAppDrawer()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(tokens.textMuted)
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L10n.text(.close))
                .keyboardShortcut(.escape, modifiers: [])
            }

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12))
                    .foregroundStyle(tokens.textMuted)
                    .accessibilityHidden(true)
                TextField(StudioV2Strings.text(.searchAppsPlaceholder), text: $appSearchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                if !appSearchText.isEmpty {
                    Button {
                        appSearchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(tokens.textMuted)
                            .frame(width: 24, height: 24)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(StudioV2Strings.text(.clearSearch))
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .frame(minHeight: 32)
            .background(
                RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous)
                    .fill(tokens.surfaceControl)
            )
            .overlay {
                RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous)
                    .stroke(tokens.borderSubtle, lineWidth: 1)
            }

            SCSectionOverline(title: StudioV2Strings.text(.starterTemplatesHeader), tokens: tokens)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(AppStarterTemplateCatalog.allTemplates.prefix(6)) { template in
                        Button {
                            appState.applyStarterTemplate(template)
                            appState.selectedProfileBundleId = template.bundleIdentifiers.first
                            closeAppDrawer()
                        } label: {
                            Text(template.name)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(tokens.textPrimary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(tokens.surfaceControl))
                                .overlay { Capsule().stroke(tokens.borderSubtle, lineWidth: 1) }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.trailing, 18)
            }
            .mask(
                HStack(spacing: 0) {
                    Color.black
                    LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                        .frame(width: 20)
                }
            )

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 3) {
                    if !filteredRunning.isEmpty {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(tokens.statusPositive)
                                .frame(width: 6, height: 6)
                                .accessibilityHidden(true)
                            SCSectionOverline(title: StudioV2Strings.text(.runningAppsHeader), tokens: tokens)
                        }
                        .padding(.top, 2)
                        .padding(.bottom, 3)

                        ForEach(filteredRunning) { app in
                            appPickerRow(
                                app,
                                isAlreadyAdded: existingProfileBundleIds.contains(app.bundleIdentifier.lowercased())
                            )
                        }
                    }

                    if !filteredInstalled.isEmpty || (isColdLoading && filteredInstalled.isEmpty) {
                        SCSectionOverline(title: StudioV2Strings.text(.installedAppsHeader), tokens: tokens)
                            .padding(.top, filteredRunning.isEmpty ? 2 : 12)
                            .padding(.bottom, 3)

                        if isColdLoading && filteredInstalled.isEmpty {
                            HStack(spacing: 8) {
                                ProgressView()
                                    .controlSize(.small)
                                Text(StudioV2Strings.text(.scanningInstalledApps))
                                    .font(.system(size: 12))
                                    .foregroundStyle(tokens.textMuted)
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .transition(.opacity)
                        } else {
                            ForEach(filteredInstalled) { app in
                                appPickerRow(
                                    app,
                                    isAlreadyAdded: existingProfileBundleIds.contains(app.bundleIdentifier.lowercased())
                                )
                            }
                            .transition(.opacity)
                        }
                    }

                    if filteredRunning.isEmpty && filteredInstalled.isEmpty && !isColdLoading {
                        VStack(spacing: 6) {
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 18))
                                .foregroundStyle(tokens.textMuted)
                                .accessibilityHidden(true)
                            Text(StudioV2Strings.text(.noAppsFoundTitle))
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(tokens.textPrimary)
                            Text(StudioV2Strings.text(.noAppsFoundHint))
                                .font(.system(size: 11))
                                .foregroundStyle(tokens.textMuted)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                            if !appSearchText.isEmpty {
                                Button(StudioV2Strings.text(.clearSearch)) {
                                    appSearchText = ""
                                }
                                .buttonStyle(SCSecondaryButtonStyle(tokens: tokens, isGhost: true))
                                .padding(.top, 4)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 28)
                        .padding(.horizontal, 12)
                    }
                }
                .padding(.bottom, 12)
            }
            .mask(
                VStack(spacing: 0) {
                    Color.black
                    LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                        .frame(height: 16)
                }
            )

            Spacer(minLength: 0)

            HStack(alignment: .top, spacing: 7) {
                Image(systemName: "info.circle")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(tokens.textMuted)
                    .padding(.top, 1)
                    .accessibilityHidden(true)
                Text(StudioV2Strings.text(.missingAppHint))
                    .font(.system(size: 11))
                    .foregroundStyle(tokens.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous)
                    .fill(tokens.surfaceControl.opacity(tokens.isDark ? 0.55 : 0.70))
            )

            SCHairlineDivider(tokens: tokens)

            HStack {
                Text(validSelection.isEmpty ? "" : StudioV2Strings.selectedAppsCount(validSelection.count))
                    .font(.system(size: 12))
                    .monospacedDigit()
                    .foregroundStyle(tokens.textMuted)
                    .lineLimit(1)
                Spacer()
                Button(StudioV2Strings.text(.addSelected)) {
                    let chosen = allApps.filter {
                        validSelection.contains($0.bundleIdentifier)
                            && !existingProfileBundleIds.contains($0.bundleIdentifier.lowercased())
                    }
                    for app in chosen {
                        appState.upsertAppButtonProfile(bundleIdentifier: app.bundleIdentifier, displayName: app.appName)
                    }
                    if let first = chosen.first {
                        appState.selectedProfileBundleId = first.bundleIdentifier
                    }
                    closeAppDrawer()
                }
                .buttonStyle(SCPrimaryButtonStyle(tokens: tokens))
                .disabled(validSelection.isEmpty)
            }
        }
        .padding(18)
        .background(
            tokens.isDark
                ? Color(red: 0x1A / 255.0, green: 0x1C / 255.0, blue: 0x24 / 255.0)
                : Color.white
        )
        .overlay(alignment: .leading) {
            Rectangle().fill(tokens.borderStrong).frame(width: 1)
        }
        .shadow(color: Color.black.opacity(tokens.isDark ? 0.45 : 0.14), radius: 22, x: -6, y: 0)
    }

    private func appPickerRow(_ app: DiscoveredAppInfo, isAlreadyAdded: Bool) -> some View {
        let bid = app.bundleIdentifier
        let checked = !isAlreadyAdded && selectedAppBundleIds.contains(bid)

        return Button {
            guard !isAlreadyAdded else { return }
            let isRemoving = selectedAppBundleIds.contains(bid)
            let token = isRemoving ? SideClickTokens.Motion.snappyExit : SideClickTokens.Motion.snappy
            let anim = SideClickTokens.Motion.resolve(token, reduceMotion: reduceMotion, opacityFallback: 0.10)
            if let anim {
                withAnimation(anim) {
                    if isRemoving {
                        selectedAppBundleIds.remove(bid)
                    } else {
                        selectedAppBundleIds.insert(bid)
                    }
                }
            } else {
                if isRemoving {
                    selectedAppBundleIds.remove(bid)
                } else {
                    selectedAppBundleIds.insert(bid)
                }
            }
        } label: {
            HStack(spacing: 10) {
                if isAlreadyAdded {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(tokens.textMuted)
                        .frame(width: 16, height: 16)
                        .accessibilityHidden(true)
                } else {
                    ZStack {
                        RoundedRectangle(cornerRadius: SideClickTokens.Radius.xs, style: .continuous)
                            .fill(checked ? tokens.accent : tokens.surfaceControl)
                            .frame(width: 16, height: 16)
                            .overlay {
                                if !checked {
                                    RoundedRectangle(cornerRadius: SideClickTokens.Radius.xs, style: .continuous)
                                        .stroke(tokens.borderStrong, lineWidth: 1)
                                }
                            }
                        if checked {
                            Image(systemName: "checkmark")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(tokens.onAccent)
                                .transition(reduceMotion ? .opacity : .scale(scale: 0.55).combined(with: .opacity))
                        }
                    }
                    .frame(width: 16, height: 16)
                }

                SCAppIconBadge(
                    displayName: app.appName,
                    bundleIdentifier: app.bundleIdentifier,
                    filePath: app.bundlePath,
                    size: 24
                )

                Text(app.appName)
                    .font(.system(size: 13, weight: checked ? .semibold : .regular))
                    .foregroundStyle(isAlreadyAdded ? tokens.textSecondary : tokens.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)

                Spacer(minLength: 4)

                if isAlreadyAdded {
                    Text(StudioV2Strings.text(.appProfileAlreadyAdded))
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(tokens.textMuted)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(tokens.surfaceControl))
                } else if app.isRunning {
                    Circle()
                        .fill(tokens.statusPositive)
                        .frame(width: 6, height: 6)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(minHeight: 36)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(checked ? tokens.accentSoft : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isAlreadyAdded)
        .accessibilityLabel(app.appName)
        .accessibilityValue(
            isAlreadyAdded
                ? StudioV2Strings.text(.appProfileAlreadyAdded)
                : (app.isRunning ? StudioV2Strings.text(.runningAppsHeader) : StudioV2Strings.text(.installedAppsHeader))
        )
    }

    // MARK: - Quiet Collapsible Rules List Below Hero Stage

    private var allRulesDisclosure: some View {
        SCAdvancedDisclosure(
            title: L10n.text(.tabMappings),
            summary: activeProfile?.displayName ?? AppRulesStrings.text(.globalProfileTitle),
            badgeText: "\(appState.config.mappings.count)",
            tokens: tokens,
            isExpanded: $isAllRulesExpanded
        ) {
            if appState.config.mappings.isEmpty {
                HStack {
                    Text(L10n.text(.mappingsEmptyTitle))
                        .font(.system(size: 13))
                        .foregroundStyle(tokens.textMuted)
                    Spacer()
                    Button(L10n.text(.mappingsAddFirst)) {
                        editorContext = MappingEditorContext(mapping: nil, initialButtonNumber: 3)
                    }
                    .buttonStyle(SCPrimaryButtonStyle(tokens: tokens))
                }
            } else {
                ForEach(Array(appState.config.mappings.enumerated()), id: \.element.id) { idx, mapping in
                    if idx > 0 { SCHairlineDivider(tokens: tokens) }
                    HStack(spacing: 12) {
                        SCKbdCap(
                            text: MouseButtonLabel.shortBadge(for: mapping.trigger.buttonNumber),
                            tokens: tokens,
                            isActive: mapping.isEnabled,
                            isGlowing: appState.livePressedButtons.contains(mapping.trigger.buttonNumber)
                        )
                        VStack(alignment: .leading, spacing: 1) {
                            Text(mapping.trigger.displayTitle)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(tokens.textPrimary)
                            Text(mapping.action.displayTitle)
                                .font(.system(size: 11))
                                .foregroundStyle(tokens.textMuted)
                        }
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { mapping.isEnabled },
                            set: { _ in appState.toggleMapping(id: mapping.id) }
                        ))
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .controlSize(.small)
                        .accessibilityLabel(mapping.trigger.displayTitle)

                        Button {
                            editorContext = MappingEditorContext(mapping: mapping, initialButtonNumber: mapping.trigger.buttonNumber)
                        } label: {
                            Image(systemName: "pencil")
                                .font(.system(size: 12))
                                .foregroundStyle(tokens.textSecondary)
                                .frame(width: 28, height: 28)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(L10n.text(.edit)) \(mapping.trigger.displayTitle)")

                        Button {
                            appState.deleteMapping(id: mapping.id)
                        } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 12))
                                .foregroundStyle(tokens.statusDangerText)
                                .frame(width: 28, height: 28)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(L10n.text(.delete)) \(mapping.trigger.displayTitle)")
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }

    // MARK: - Helpers

    private func openCustomizer(for buttonNumber: Int) {
        actionSearchText = ""
        let anim = SideClickTokens.Motion.resolve(SideClickTokens.Motion.popover, reduceMotion: reduceMotion, opacityFallback: 0.14)
        if let anim {
            withAnimation(anim) { selectedHeroButton = buttonNumber }
        } else {
            selectedHeroButton = buttonNumber
        }
    }

    private func closeCustomizer() {
        let anim = SideClickTokens.Motion.resolve(SideClickTokens.Motion.popoverExit, reduceMotion: reduceMotion, opacityFallback: 0.10)
        if let anim {
            withAnimation(anim) { selectedHeroButton = nil }
        } else {
            selectedHeroButton = nil
        }
    }

    private func openAppDrawer() {
        selectedHeroButton = nil
        selectedAppBundleIds = []
        appSearchText = ""
        let anim = SideClickTokens.Motion.resolve(SideClickTokens.Motion.drawer, reduceMotion: reduceMotion, opacityFallback: 0.16)
        if let anim {
            withAnimation(anim) { isAppDrawerOpen = true }
        } else {
            isAppDrawerOpen = true
        }
    }

    private func closeAppDrawer() {
        let anim = SideClickTokens.Motion.resolve(SideClickTokens.Motion.drawerExit, reduceMotion: reduceMotion, opacityFallback: 0.12)
        if let anim {
            withAnimation(anim) { isAppDrawerOpen = false }
        } else {
            isAppDrawerOpen = false
        }
    }

    private func activeActionForButton(_ buttonNumber: Int) -> ShortcutAction {
        if let profile = activeProfile, let ov = profile.buttonOverrides[buttonNumber] {
            switch ov {
            case .custom(let action): return action
            case .disabled: return .disabled
            case .inheritGlobal: break
            }
        }
        return appState.config.mappings.first {
            $0.trigger.buttonNumber == buttonNumber && $0.trigger.modifiers.isEmpty && $0.isEnabled
        }?.action ?? .disabled
    }

    private func summaryForButton(_ buttonNumber: Int) -> String {
        let action = activeActionForButton(buttonNumber)
        if action == .disabled {
            return L10n.text(.editorKindDisable)
        }
        return action.displayTitle
    }

    private func isButtonOverriddenInActiveProfile(_ buttonNumber: Int) -> Bool {
        guard let ov = activeProfile?.buttonOverrides[buttonNumber] else { return false }
        if case .inheritGlobal = ov { return false }
        return true
    }

    private func assignAction(_ action: ShortcutAction, to buttonNumber: Int) {
        if let profile = activeProfile {
            let ov: AppButtonOverride = (action == .disabled) ? .disabled : .custom(action)
            appState.setAppButtonOverride(bundleIdentifier: profile.bundleIdentifier, buttonNumber: buttonNumber, override: ov)
        } else {
            let existing = appState.config.mappings.first { $0.trigger.buttonNumber == buttonNumber && $0.trigger.modifiers.isEmpty }
            let mapping = ButtonMapping(
                id: existing?.id ?? UUID(),
                trigger: MouseTrigger(buttonNumber: buttonNumber, modifiers: []),
                action: action,
                isEnabled: action != .disabled
            )
            appState.upsertMapping(mapping, replaceConflicts: true)
        }
    }

    private func resetButton(_ buttonNumber: Int) {
        if let profile = activeProfile {
            appState.setAppButtonOverride(bundleIdentifier: profile.bundleIdentifier, buttonNumber: buttonNumber, override: .inheritGlobal)
        } else if let existing = appState.config.mappings.first(where: { $0.trigger.buttonNumber == buttonNumber && $0.trigger.modifiers.isEmpty }) {
            appState.deleteMapping(id: existing.id)
        }
    }
}

private struct MappingEditorContext: Identifiable {
    let id = UUID()
    let mapping: ButtonMapping?
    let initialButtonNumber: Int
}

private struct HeroCalloutDef: Identifiable {
    enum Side { case left, right }
    let buttonNumber: Int
    let title: String
    let side: Side
    let hxRatio: CGFloat
    let hyRatio: CGFloat
    let cyOffset: CGFloat
    var id: Int { buttonNumber }
}
