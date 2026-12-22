import PermissionFlow
import PermissionFlowStatusStore
import SideClickCore
import SwiftUI

private enum PermissionPopupStep: Int, CaseIterable, Identifiable {
    case accessibility = 0
    case inputMonitoring = 1
    case celebration = 2

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .accessibility: return L10n.text(.onboardingStepAccessibility)
        case .inputMonitoring: return L10n.text(.onboardingStepInputMonitoring)
        case .celebration: return L10n.text(.onboardingStepReady)
        }
    }
}

/// İlk açılış ekranı: önce vurucu one-shot anahtar kelimelerle yerel gizlilik bilgisi verir;
/// 'İleri' butonuna basıldığında izinleri adım adım isteyen özel popup açılır;
/// yanındaki 'Çıkış Yap' butonu uygulamayı Activity Monitor'de kalmayacak şekilde tamamen kapatır.
struct OnboardingView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var permissionStatusStore: PermissionFlowStatusStore
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var showPermissionPopup: Bool = false

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 22) {
                Spacer(minLength: 10)

                ZStack {
                    RoundedRectangle(cornerRadius: 24)
                        .fill(
                            LinearGradient(
                                colors: [Color.accentColor.opacity(0.24), Color.green.opacity(0.16)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 88, height: 88)

                    Image(systemName: "computermouse.fill")
                        .font(.system(size: 40))
                        .foregroundStyle(Color.accentColor)
                        .accessibilityHidden(true)
                }

                VStack(spacing: 8) {
                    Text(L10n.text(.onboardingWelcomeTitle))
                        .font(.largeTitle.weight(.bold))
                    Text(L10n.text(.onboardingWelcomeSubtitle))
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 500)
                }

                // Vurucu, yeşil vurgulu one-shot gizlilik anahtar kelimeleri
                VStack(spacing: 10) {
                    greenKeywordCard(
                        icon: "lock.shield.fill",
                        text: L10n.text(.onboardingHeroKeywordLocal),
                        emphasized: true
                    )
                    greenKeywordCard(
                        icon: "wifi.slash",
                        text: L10n.text(.onboardingHeroKeywordNoCloud),
                        emphasized: false
                    )
                    greenKeywordCard(
                        icon: "hand.raised.fill",
                        text: L10n.text(.onboardingHeroKeywordNoDataAccess),
                        emphasized: false
                    )
                }
                .frame(maxWidth: 560)

                Spacer(minLength: 10)
            }
            .padding(.horizontal, 36)

            Divider()

            HStack {
                Button(role: .destructive) {
                    appState.shutdownAndQuit()
                } label: {
                    Label(L10n.text(.quitApp), systemImage: "power")
                }
                .controlSize(.large)

                Spacer()

                Button {
                    appState.beginInteractiveOnboarding()
                    appState.refreshPermissions()
                    showPermissionPopup = true
                } label: {
                    HStack(spacing: 8) {
                        Text(L10n.text(.onboardingStartSetup))
                            .fontWeight(.semibold)
                        Image(systemName: "arrow.right")
                    }
                    .padding(.horizontal, 8)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 16)
            .background(.ultraThinMaterial)
        }
        .sheet(isPresented: $showPermissionPopup) {
            PermissionSetupPopup(isPresented: $showPermissionPopup)
                .environmentObject(appState)
                .environmentObject(permissionStatusStore)
        }
        .onAppear {
            appState.refreshPermissions()
            permissionStatusStore.refresh()
        }
    }

    private func greenKeywordCard(icon: String, text: String, emphasized: Bool) -> some View {
        let strokeOpacity = contrast == .increased
            ? (emphasized ? 0.78 : 0.55)
            : (emphasized ? 0.45 : 0.25)

        return HStack(spacing: 12) {
            Image(systemName: icon)
                .font(emphasized ? .title3 : .callout)
                .foregroundStyle(.green)
                .frame(width: 24)
                .accessibilityHidden(true)

            Text(text)
                .font(emphasized ? .headline : .callout.weight(.medium))
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, emphasized ? 14 : 11)
        .background(Color.green.opacity(emphasized ? 0.16 : 0.09))
        .overlay {
            RoundedRectangle(cornerRadius: 11)
                .stroke(Color.green.opacity(strokeOpacity), lineWidth: emphasized ? 1.5 : 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: 11))
        .accessibilityElement(children: .combine)
    }
}

/// Kullanıcı 'İleri'ye bastığında açılan, minimum izinleri adım adım anlatan
/// ve sonunda "How should it feel?" preset seçimi + canlı Fare Testi sunan kurulum penceresi.
private struct PermissionSetupPopup: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var permissionStatusStore: PermissionFlowStatusStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    @Binding var isPresented: Bool
    @State private var step: PermissionPopupStep = .accessibility
    @State private var selectedFeelPreset: OnboardingFeelPreset = .setUpLater
    @State private var initialScrollSnapshot: ScrollConfig?
    @State private var initialMappingsSnapshot: [ButtonMapping]?

    var body: some View {
        VStack(spacing: 0) {
            popupHeader

            Divider()

            ZStack {
                if step == .celebration && !reduceMotion {
                    FireworksView()
                        .opacity(0.42)
                }

                Group {
                    switch step {
                    case .accessibility:
                        accessibilityStepView
                    case .inputMonitoring:
                        inputMonitoringStepView
                    case .celebration:
                        celebrationAndFeelStepView
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            Divider()
            popupFooter
        }
        .frame(width: 680, height: 600)
        .onAppear {
            appState.refreshPermissions()
            permissionStatusStore.refresh()
            captureInitialSnapshotIfNeeded()
            if appState.permissionStatus.allGranted {
                step = .celebration
            }
        }
    }

    private func captureInitialSnapshotIfNeeded() {
        if initialScrollSnapshot == nil {
            initialScrollSnapshot = appState.config.scroll
        }
        if initialMappingsSnapshot == nil {
            initialMappingsSnapshot = appState.config.mappings
        }
    }

    private func selectFeelPreset(_ preset: OnboardingFeelPreset) {
        captureInitialSnapshotIfNeeded()
        if reduceMotion {
            selectedFeelPreset = preset
        } else {
            withAnimation(.easeInOut(duration: 0.18)) {
                selectedFeelPreset = preset
            }
        }

        switch preset {
        case .setUpLater:
            if let snapshotMappings = initialMappingsSnapshot, let snapshotScroll = initialScrollSnapshot {
                appState.config.mappings = snapshotMappings
                appState.updateScrollConfig { $0 = snapshotScroll }
            }
        case .likeMac, .likeWindows:
            var updatedScroll = appState.config.scroll
            var updatedMappings = appState.config.mappings
            preset.apply(to: &updatedScroll, mappings: &updatedMappings)
            appState.config.mappings = updatedMappings
            appState.updateScrollConfig { $0 = updatedScroll }
            appState.startEngineIfPermitted()
        }
    }

    private func resetFeelToDefaults() {
        appState.resetToDefaults()
        initialScrollSnapshot = appState.config.scroll
        initialMappingsSnapshot = appState.config.mappings
        if reduceMotion {
            selectedFeelPreset = .setUpLater
        } else {
            withAnimation(.easeInOut(duration: 0.18)) {
                selectedFeelPreset = .setUpLater
            }
        }
    }

    private var popupHeader: some View {
        VStack(spacing: 10) {
            HStack {
                Text(L10n.text(.onboardingPermissionPopupTitle))
                    .font(.headline)
                Spacer()
                if step != .celebration {
                    Button {
                        isPresented = false
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L10n.text(.close))
                }
            }

            HStack(spacing: 0) {
                ForEach(PermissionPopupStep.allCases) { item in
                    HStack(spacing: 6) {
                        stepCircle(item)
                        Text(item.title)
                            .font(.caption.weight(item == step ? .semibold : .regular))
                            .foregroundStyle(item.rawValue <= step.rawValue ? .primary : .secondary)
                    }
                    if item != .celebration {
                        Rectangle()
                            .fill(item.rawValue < step.rawValue ? Color.green : Color.secondary.opacity(0.25))
                            .frame(height: 2)
                            .frame(maxWidth: .infinity)
                            .padding(.horizontal, 10)
                    }
                }
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 14)
        .background(.bar)
    }

    private func stepCircle(_ item: PermissionPopupStep) -> some View {
        let done = item.rawValue < step.rawValue
        return ZStack {
            Circle()
                .fill(done ? Color.green : (item == step ? Color.accentColor : Color.secondary.opacity(0.2)))
                .frame(width: 22, height: 22)
            if done {
                Image(systemName: "checkmark")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.white)
            } else {
                Text("\(item.rawValue + 1)")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(item == step ? .white : .secondary)
            }
        }
        .accessibilityHidden(true)
    }

    // MARK: - Popup Adım 1: Minimum Erişilebilirlik İzni

    private var accessibilityStepView: some View {
        let granted = appState.permissionStatus.minimumGranted

        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(L10n.text(.onboardingAccessibilityTitle))
                        .font(.title3.weight(.bold))
                    Spacer()
                    statusPill(granted: granted)
                }

                // Yeşil vurgulu "Neden istiyoruz?" bloğu
                greenWhyHighlight(L10n.text(.onboardingAccessibilityWhyHighlight))

                GroupBox {
                    VStack(alignment: .leading, spacing: 8) {
                        Label(L10n.text(.onboardingStepByStepTitle), systemImage: "list.number")
                            .font(.subheadline.weight(.semibold))

                        Text(L10n.text(.onboardingAccessibilityMinOptionTitle))
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.green)

                        VStack(alignment: .leading, spacing: 5) {
                            Text(L10n.text(.onboardingAccessibilityMinStep1))
                            Text(L10n.text(.onboardingAccessibilityMinStep2))
                                .fontWeight(.semibold)
                            Text(L10n.text(.onboardingAccessibilityMinStep3))
                        }
                        .font(.callout)
                        .fixedSize(horizontal: false, vertical: true)

                        Divider()

                        Text(L10n.text(.onboardingAccessibilityGlobalNote))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(4)
                }

                HStack(spacing: 10) {
                    Button {
                        SideClickPermissionFlowBridge.shared.requestAccessibility()
                    } label: {
                        Label(L10n.text(.onboardingOpenAccessibilitySettings), systemImage: "gearshape.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)

                    Button {
                        PermissionManager.revealAppInFinder()
                    } label: {
                        Label(L10n.text(.onboardingRevealAppInFinder), systemImage: "folder")
                    }
                    .controlSize(.large)

                    Button {
                        appState.refreshPermissions()
                        permissionStatusStore.refresh()
                    } label: {
                        Label(L10n.text(.refreshStatus), systemImage: "arrow.clockwise")
                    }
                    .controlSize(.large)
                }

                if granted {
                    Label(L10n.text(.onboardingReadyToProceed), systemImage: "checkmark.circle.fill")
                        .font(.callout.weight(.medium))
                        .foregroundStyle(.green)
                }
            }
            .padding(22)
        }
    }

    // MARK: - Popup Adım 2: Giriş İzleme İzni

    private var inputMonitoringStepView: some View {
        let inputGranted = appState.permissionStatus.inputMonitoringGranted
        let engineWorks = appState.permissionStatus.canCreateEventTap

        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(L10n.text(.onboardingInputMonitoringTitle))
                        .font(.title3.weight(.bold))
                    Spacer()
                    if inputGranted {
                        statusPill(granted: true)
                    } else if engineWorks {
                        Label(L10n.text(.onboardingStatusAlreadyWorking), systemImage: "checkmark.circle.fill")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.green.opacity(0.15))
                            .foregroundStyle(.green)
                            .clipShape(Capsule())
                    } else {
                        statusPill(granted: false)
                    }
                }

                greenWhyHighlight(L10n.text(.onboardingInputMonitoringWhyHighlight))

                GroupBox {
                    VStack(alignment: .leading, spacing: 7) {
                        Label(L10n.text(.onboardingStepByStepTitle), systemImage: "list.number")
                            .font(.subheadline.weight(.semibold))

                        VStack(alignment: .leading, spacing: 5) {
                            Text(L10n.text(.onboardingInputMonitoringStep1))
                            Text(L10n.text(.onboardingInputMonitoringStep2))
                            Text(L10n.text(.onboardingInputMonitoringStep3))
                        }
                        .font(.callout)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(4)
                }

                HStack(spacing: 10) {
                    Button {
                        SideClickPermissionFlowBridge.shared.requestInputMonitoring()
                    } label: {
                        Label(L10n.text(.onboardingOpenInputMonitoringSettings), systemImage: "gearshape.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)

                    Button {
                        PermissionManager.revealAppInFinder()
                    } label: {
                        Label(L10n.text(.onboardingRevealAppInFinder), systemImage: "folder")
                    }
                    .controlSize(.large)

                    Button {
                        appState.refreshPermissions()
                        permissionStatusStore.refresh()
                    } label: {
                        Label(L10n.text(.refreshStatus), systemImage: "arrow.clockwise")
                    }
                    .controlSize(.large)
                }

                if inputGranted {
                    Label(L10n.text(.onboardingReadyToProceed), systemImage: "checkmark.circle.fill")
                        .font(.callout.weight(.medium))
                        .foregroundStyle(.green)
                } else if engineWorks {
                    Text(L10n.text(.onboardingOptionalInputNote))
                        .font(.caption)
                        .foregroundStyle(.green)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(22)
        }
    }

    // MARK: - Popup Adım 3: Ready + "How should it feel?" + Live Mouse Test

    private var celebrationAndFeelStepView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // Header: Ready badge + "How should it feel?"
                HStack(alignment: .top, spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(Color.green.opacity(0.16))
                            .frame(width: 46, height: 46)
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 24))
                            .foregroundStyle(.green)
                            .accessibilityHidden(true)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            Text(OnboardingStrings.text(.feelStepTitle))
                                .font(.title2.weight(.bold))

                            celebrationPill(L10n.text(.onboardingPillReady))
                        }

                        Text(OnboardingStrings.text(.feelStepSubtitle))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                // 3-card feel preset picker
                HStack(alignment: .top, spacing: 10) {
                    ForEach(OnboardingFeelPreset.allCases) { preset in
                        feelPresetCard(preset)
                    }
                }

                // Embedded interactive Mouse Test area
                OnboardingMouseTestView()
                    .environmentObject(appState)
            }
            .padding(20)
        }
        .onAppear {
            captureInitialSnapshotIfNeeded()
            appState.startEngineIfPermitted()
        }
    }

    private func feelPresetCard(_ preset: OnboardingFeelPreset) -> some View {
        let isSelected = (selectedFeelPreset == preset)
        let cardFill: Color = isSelected
            ? Color.accentColor.opacity(colorScheme == .dark ? 0.22 : 0.12)
            : Color(nsColor: .controlBackgroundColor).opacity(colorScheme == .dark ? 0.55 : 0.85)
        let borderColor: Color = isSelected
            ? Color.accentColor
            : Color(nsColor: .separatorColor).opacity(contrast == .increased ? 0.9 : 0.6)
        let borderWidth: CGFloat = isSelected
            ? (contrast == .increased ? 2.5 : 1.75)
            : (contrast == .increased ? 1.25 : 1.0)

        return Button {
            selectFeelPreset(preset)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: preset.sfSymbolName)
                        .font(.title3)
                        .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                        .accessibilityHidden(true)

                    Spacer()

                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.callout)
                        .foregroundStyle(isSelected ? Color.accentColor : Color.secondary.opacity(0.5))
                        .accessibilityHidden(true)
                }

                Text(preset.title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Text(preset.badge)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(
                        (isSelected ? Color.accentColor : Color.secondary)
                            .opacity(colorScheme == .dark ? 0.20 : 0.12)
                    )
                    .clipShape(Capsule())

                Text(preset.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)

                Spacer(minLength: 0)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 138, alignment: .topLeading)
            .background(cardFill)
            .overlay {
                RoundedRectangle(cornerRadius: 12)
                    .stroke(borderColor, lineWidth: borderWidth)
            }
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(preset.title). \(preset.subtitle)")
        .accessibilityValue(isSelected ? OnboardingStrings.text(.presetSelectedAccessibilityValue) : "")
        .accessibilityHint(OnboardingStrings.text(.presetCardAccessibilityHint))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
    }

    // MARK: - Yardımcılar

    private func greenWhyHighlight(_ message: String) -> some View {
        let strokeOpacity = contrast == .increased ? 0.72 : 0.42
        return HStack(alignment: .top, spacing: 12) {
            Image(systemName: "checkmark.shield.fill")
                .font(.title3)
                .foregroundStyle(.green)
                .padding(.top, 2)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(L10n.text(.onboardingWhyWeNeedThis))
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.green)
                Text(message)
                    .font(.callout.weight(.medium))
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.green.opacity(0.14))
        .overlay {
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.green.opacity(strokeOpacity), lineWidth: 1.5)
        }
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .accessibilityElement(children: .combine)
    }

    private func statusPill(granted: Bool) -> some View {
        HStack(spacing: 6) {
            Image(systemName: granted ? "checkmark.circle.fill" : "clock.fill")
                .font(.caption2)
                .accessibilityHidden(true)
            Text(L10n.text(granted ? .onboardingStatusGranted : .onboardingStatusWaiting))
                .font(.caption.weight(.semibold))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background((granted ? Color.green : Color.orange).opacity(0.14))
        .foregroundStyle(granted ? .green : .orange)
        .clipShape(Capsule())
        .accessibilityElement(children: .combine)
    }

    private func celebrationPill(_ text: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
                .accessibilityHidden(true)
            Text(text)
                .font(.caption.weight(.medium))
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(Color.green.opacity(0.12))
        .clipShape(Capsule())
        .accessibilityElement(children: .combine)
    }

    private var popupFooter: some View {
        HStack {
            switch step {
            case .accessibility:
                Button(role: .destructive) {
                    appState.shutdownAndQuit()
                } label: {
                    Label(L10n.text(.quitApp), systemImage: "power")
                }

            case .inputMonitoring:
                Button {
                    if reduceMotion {
                        step = .accessibility
                    } else {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            step = .accessibility
                        }
                    }
                } label: {
                    Label(L10n.text(.back), systemImage: "arrow.left")
                }

            case .celebration:
                Button {
                    resetFeelToDefaults()
                } label: {
                    Label(OnboardingStrings.text(.resetToDefaultsTitle), systemImage: "arrow.counterclockwise")
                }
                .accessibilityLabel(OnboardingStrings.text(.resetToDefaultsAccessibilityLabel))
            }

            Spacer()

            switch step {
            case .accessibility:
                Button {
                    if reduceMotion {
                        step = .inputMonitoring
                    } else {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            step = .inputMonitoring
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Text(L10n.text(.next))
                        Image(systemName: "arrow.right")
                    }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(!appState.permissionStatus.minimumGranted)

            case .inputMonitoring:
                Button {
                    appState.startEngineIfPermitted()
                    if reduceMotion {
                        step = .celebration
                    } else {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            step = .celebration
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Text(appState.permissionStatus.inputMonitoringGranted
                             ? L10n.text(.next)
                             : L10n.text(.onboardingSkipOptionalInput))
                        Image(systemName: "arrow.right")
                    }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(!appState.permissionStatus.allGranted)

            case .celebration:
                Button {
                    isPresented = false
                    appState.completeOnboarding()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark")
                        Text(OnboardingStrings.text(.doneButtonTitle))
                            .fontWeight(.semibold)
                    }
                    .padding(.horizontal, 12)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
                .accessibilityLabel(OnboardingStrings.text(.doneButtonAccessibilityLabel))
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 12)
        .background(.bar)
    }
}

/// Embedded live Mouse Test playground inside the onboarding Ready/Feel step.
/// Lets users immediately roll their scroll wheel and click side buttons to feel their selected preset.
private struct OnboardingMouseTestView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    @State private var lastScrollDirectionUp: Bool?
    @State private var lastObservedButton: Int?
    @State private var scrollActivityPulse: Bool = false
    @State private var pulseResetTask: Task<Void, Never>?

    private let previewButtons: [Int] = [3, 4, 2]

    private var smoothEnabled: Bool {
        appState.config.scroll.smoothScrollEnabled
    }

    private var activeButtonSummary: String? {
        if let triggered = appState.lastTriggeredSummary {
            return triggered
        }
        if let button = lastObservedButton {
            return MouseButtonLabel.title(for: button)
        }
        return nil
    }

    var body: some View {
        let cardSurface = Color(nsColor: .controlBackgroundColor)
            .opacity(colorScheme == .dark ? 0.52 : 0.86)
        let borderOpacity = contrast == .increased ? 0.85 : 0.45

        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Label(OnboardingStrings.text(.mouseTestTitle), systemImage: "computermouse")
                    .font(.subheadline.weight(.semibold))

                Spacer()

                HStack(spacing: 5) {
                    Image(systemName: smoothEnabled ? "waveform.path" : "dial.low")
                        .font(.caption2)
                        .accessibilityHidden(true)
                    Text(
                        smoothEnabled
                            ? OnboardingStrings.text(.mouseTestSmoothActive)
                            : OnboardingStrings.text(.mouseTestClassicActive)
                    )
                    .font(.caption.weight(.semibold))
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background((smoothEnabled ? Color.accentColor : Color.secondary).opacity(0.15))
                .foregroundStyle(smoothEnabled ? Color.accentColor : Color.secondary)
                .clipShape(Capsule())
            }

            Text(OnboardingStrings.text(.mouseTestPrompt))
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(alignment: .top, spacing: 12) {
                // Interactive scroll preview surface
                scrollPlaygroundBox

                // Live button & scroll feedback status panel
                liveFeedbackPanel
            }
        }
        .padding(14)
        .background(cardSurface)
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color(nsColor: .separatorColor).opacity(borderOpacity), lineWidth: contrast == .increased ? 1.5 : 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(OnboardingStrings.text(.mouseTestAreaAccessibilityLabel))
        .onAppear {
            appState.registerMonitorObserver()
        }
        .onDisappear {
            pulseResetTask?.cancel()
            pulseResetTask = nil
            appState.unregisterMonitorObserver()
        }
        .onChange(of: appState.livePressedButtons) { pressed in
            if let latest = pressed.sorted().last {
                lastObservedButton = latest
            }
        }
        .onChange(of: appState.scrollSamples.count) { _ in
            guard let latest = appState.scrollSamples.last else { return }
            let primaryMovement = abs(latest.smoothDeltaY) > 0.001 ? latest.smoothDeltaY : latest.rawDeltaY
            if abs(primaryMovement) > 0.001 {
                lastScrollDirectionUp = primaryMovement > 0
                triggerScrollPulse()
            }
        }
    }

    private var scrollPlaygroundBox: some View {
        let insetFill = Color.secondary.opacity(colorScheme == .dark ? 0.14 : 0.07)

        return ScrollView(.vertical, showsIndicators: true) {
            LazyVStack(spacing: 5) {
                ForEach(1...14, id: \.self) { index in
                    HStack(spacing: 8) {
                        Circle()
                            .fill(index % 2 == 0 ? Color.accentColor.opacity(0.7) : Color.secondary.opacity(0.45))
                            .frame(width: 6, height: 6)
                            .accessibilityHidden(true)

                        Text(OnboardingStrings.sampleRowTitle(index: index))
                            .font(.caption)
                            .foregroundStyle(.primary)

                        Spacer()

                        Text(String(format: "%02d", index))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 6)
                            .fill(index % 2 == 0 ? Color.accentColor.opacity(0.06) : Color.clear)
                    )
                }
            }
            .padding(8)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 118)
        .background(insetFill)
        .overlay {
            RoundedRectangle(cornerRadius: 9)
                .stroke(
                    scrollActivityPulse ? Color.accentColor.opacity(0.75) : Color(nsColor: .separatorColor).opacity(0.45),
                    lineWidth: scrollActivityPulse ? 1.5 : 1
                )
        }
        .clipShape(RoundedRectangle(cornerRadius: 9))
        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: scrollActivityPulse)
    }

    private var liveFeedbackPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Live mouse side/middle button pills
            VStack(alignment: .leading, spacing: 5) {
                ForEach(previewButtons, id: \.self) { buttonNumber in
                    buttonActivityPill(buttonNumber: buttonNumber)
                }
            }

            Divider()

            // Live scroll/click status readout
            HStack(spacing: 6) {
                if let up = lastScrollDirectionUp, scrollActivityPulse {
                    Image(systemName: up ? "arrow.up.circle.fill" : "arrow.down.circle.fill")
                        .foregroundStyle(Color.accentColor)
                        .accessibilityHidden(true)
                    Text(
                        up
                            ? OnboardingStrings.text(.mouseTestScrollDetectedUp)
                            : OnboardingStrings.text(.mouseTestScrollDetectedDown)
                    )
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                } else if let summary = activeButtonSummary {
                    Image(systemName: "hand.tap.fill")
                        .foregroundStyle(.green)
                        .accessibilityHidden(true)
                    Text("\(OnboardingStrings.text(.mouseTestLastButtonLabel)): \(summary)")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                } else {
                    Image(systemName: "cursorarrow.click.2")
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    Text(OnboardingStrings.text(.mouseTestWaitingInput))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(width: 235, alignment: .topLeading)
    }

    private func buttonActivityPill(buttonNumber: Int) -> some View {
        let isPressed = appState.livePressedButtons.contains(buttonNumber)
        let title = MouseButtonLabel.title(for: buttonNumber)

        return HStack(spacing: 6) {
            Image(systemName: isPressed ? "record.circle.fill" : "circle")
                .font(.caption2)
                .foregroundStyle(isPressed ? Color.accentColor : Color.secondary)
                .accessibilityHidden(true)

            Text(title)
                .font(.caption.weight(isPressed ? .semibold : .regular))
                .foregroundStyle(isPressed ? .primary : .secondary)
                .lineLimit(1)

            Spacer()

            Text(MouseButtonLabel.shortBadge(for: buttonNumber))
                .font(.caption2.monospacedDigit().weight(.medium))
                .foregroundStyle(isPressed ? Color.accentColor : Color.secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(isPressed ? Color.accentColor.opacity(0.16) : Color.secondary.opacity(0.08))
        )
        .overlay {
            RoundedRectangle(cornerRadius: 6)
                .stroke(isPressed ? Color.accentColor.opacity(0.7) : Color.clear, lineWidth: 1)
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: isPressed)
        .accessibilityElement(children: .combine)
    }

    private func triggerScrollPulse() {
        scrollActivityPulse = true
        pulseResetTask?.cancel()
        pulseResetTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            guard !Task.isCancelled else { return }
            scrollActivityPulse = false
        }
    }
}
