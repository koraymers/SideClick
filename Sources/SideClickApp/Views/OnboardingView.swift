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
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 16)
            .background(.ultraThinMaterial)
        }
        .sheet(isPresented: $showPermissionPopup) {
            PermissionSetupPopup(isPresented: $showPermissionPopup)
                .environmentObject(appState)
        }
        .onAppear {
            appState.refreshPermissions()
        }
    }

    private func greenKeywordCard(icon: String, text: String, emphasized: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(emphasized ? .title3 : .callout)
                .foregroundStyle(.green)
                .frame(width: 24)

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
                .stroke(Color.green.opacity(emphasized ? 0.45 : 0.25), lineWidth: emphasized ? 1.5 : 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: 11))
    }
}

/// Kullanıcı 'İleri'ye bastığında açılan, minimum izinleri adım adım anlatan ve sonunda havai fişekle kutlayan popup.
private struct PermissionSetupPopup: View {
    @EnvironmentObject private var appState: AppState
    @Binding var isPresented: Bool
    @State private var step: PermissionPopupStep = .accessibility

    var body: some View {
        VStack(spacing: 0) {
            popupHeader

            Divider()

            ZStack {
                if step == .celebration {
                    FireworksView()
                }

                Group {
                    switch step {
                    case .accessibility:
                        accessibilityStepView
                    case .inputMonitoring:
                        inputMonitoringStepView
                    case .celebration:
                        celebrationStepView
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            if step != .celebration {
                Divider()
                popupFooter
            }
        }
        .frame(width: 640, height: 530)
        .onAppear {
            appState.refreshPermissions()
            if appState.permissionStatus.allGranted {
                step = .celebration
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

                // macOS 27 ekranında adım adım basılacak butonlar rehberi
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
                        PermissionManager.promptForMinimumAccessibility()
                        PermissionManager.openAccessibilitySettings()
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
                        PermissionManager.promptForInputMonitoring()
                        PermissionManager.openInputMonitoringSettings()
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

    // MARK: - Popup Adım 3: Kutlama + Havai Fişek + CTA

    private var celebrationStepView: some View {
        VStack(spacing: 18) {
            Spacer(minLength: 10)

            ZStack {
                Circle()
                    .fill(Color.green.opacity(0.16))
                    .frame(width: 96, height: 96)
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 52))
                    .foregroundStyle(.green)
            }

            VStack(spacing: 8) {
                Text(L10n.text(.onboardingCelebrationTitle))
                    .font(.largeTitle.weight(.bold))
                Text(L10n.text(.onboardingCelebrationSubtitle))
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 460)
            }

            HStack(spacing: 10) {
                celebrationPill(L10n.text(.onboardingPillLocal))
                celebrationPill(L10n.text(.onboardingPillAccessibility))
                celebrationPill(L10n.text(.onboardingPillReady))
            }

            Button {
                isPresented = false
                appState.completeOnboarding()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "sparkles")
                    Text(L10n.text(.onboardingStartUsingCTA))
                        .fontWeight(.semibold)
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.top, 8)

            Spacer(minLength: 10)
        }
        .padding(.horizontal, 28)
    }

    // MARK: - Yardımcılar

    private func greenWhyHighlight(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "checkmark.shield.fill")
                .font(.title3)
                .foregroundStyle(.green)
                .padding(.top, 2)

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
                .stroke(Color.green.opacity(0.42), lineWidth: 1.5)
        }
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func statusPill(granted: Bool) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(granted ? Color.green : Color.orange)
                .frame(width: 8, height: 8)
            Text(L10n.text(granted ? .onboardingStatusGranted : .onboardingStatusWaiting))
                .font(.caption.weight(.semibold))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background((granted ? Color.green : Color.orange).opacity(0.14))
        .foregroundStyle(granted ? .green : .orange)
        .clipShape(Capsule())
    }

    private func celebrationPill(_ text: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
            Text(text)
                .font(.caption.weight(.medium))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Color.green.opacity(0.12))
        .clipShape(Capsule())
    }

    private var popupFooter: some View {
        HStack {
            if step == .inputMonitoring {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        step = .accessibility
                    }
                } label: {
                    Label(L10n.text(.back), systemImage: "arrow.left")
                }
            } else {
                Button(role: .destructive) {
                    appState.shutdownAndQuit()
                } label: {
                    Label(L10n.text(.quitApp), systemImage: "power")
                }
            }

            Spacer()

            switch step {
            case .accessibility:
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        step = .inputMonitoring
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
                    withAnimation(.easeInOut(duration: 0.25)) {
                        step = .celebration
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
                EmptyView()
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 12)
        .background(.bar)
    }
}
