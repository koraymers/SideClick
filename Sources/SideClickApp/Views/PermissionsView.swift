import PermissionFlow
import PermissionFlowStatusStore
import SideClickCore
import SwiftUI

struct PermissionsView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var permissionStatusStore: PermissionFlowStatusStore
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    private var tokens: SideClickTokens {
        SideClickTokens.resolve(theme: appState.config.theme, colorScheme: colorScheme, contrast: contrast)
    }

    private var accessibilityGranted: Bool {
        appState.permissionStatus.minimumGranted || permissionStatusStore.state(for: .accessibility) == .granted
    }

    private var inputMonitoringGranted: Bool {
        appState.permissionStatus.inputMonitoringGranted
            || appState.permissionStatus.canCreateEventTap
            || permissionStatusStore.state(for: .inputMonitoring) == .granted
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SideClickTokens.Space.lg) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.text(.permissionsHeaderTitle))
                        .font(.title2.weight(.semibold))
                    Text(L10n.text(.permissionsHeaderSubtitle))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                permissionCard(
                    title: L10n.text(.permissionsAccessibilityCardTitle),
                    description: L10n.text(.permissionsAccessibilityCardDesc),
                    granted: accessibilityGranted,
                    isPrimaryCTA: !accessibilityGranted,
                    requestAction: {
                        SideClickPermissionFlowBridge.shared.requestAccessibility()
                    },
                    openSettingsAction: {
                        SideClickPermissionFlowBridge.shared.openAccessibilitySettings()
                    }
                )

                permissionCard(
                    title: L10n.text(.permissionsInputCardTitle),
                    description: L10n.text(.permissionsInputCardDesc),
                    granted: inputMonitoringGranted,
                    isPrimaryCTA: accessibilityGranted && !inputMonitoringGranted,
                    requestAction: {
                        SideClickPermissionFlowBridge.shared.requestInputMonitoring()
                    },
                    openSettingsAction: {
                        SideClickPermissionFlowBridge.shared.openInputMonitoringSettings()
                    }
                )

                // Just-in-Time Optional Permissions (US-0.2)
                justInTimePermissionCard(kind: .downloads)
                justInTimePermissionCard(kind: .automation)

                // Fn (🌐) Key Conflict Detection (US-0.3)
                fnConflictCard

                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) {
                        statusBanner
                        Spacer(minLength: 10)
                        actionButtons
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        statusBanner
                        HStack(spacing: 8) {
                            Spacer()
                            actionButtons
                        }
                    }
                }
                .padding(.top, 4)

                if !PermissionManager.isRunningFromApplications {
                    SCSectionCard(tokens: tokens) {
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "folder.badge.questionmark")
                                .foregroundStyle(tokens.statusWarning)
                                .accessibilityHidden(true)
                            Text(L10n.text(.permissionsNotInApplicationsTip))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }

                SCSectionCard(tokens: tokens) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L10n.text(.permissionsRebuildTipTitle))
                            .font(.caption.weight(.semibold))
                        Text(L10n.text(.permissionsRebuildTipBody))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(SideClickTokens.Space.lg)
        }
        .onAppear {
            appState.refreshPermissions()
            permissionStatusStore.refresh()
            appState.permissionCoordinator.isPermissionsViewOpen = true
            appState.permissionCoordinator.refreshStatus()
        }
        .onDisappear {
            appState.permissionCoordinator.isPermissionsViewOpen = false
        }
    }

    @ViewBuilder
    private var statusBanner: some View {
        if appState.permissionStatus.minimumGranted {
            Label(L10n.text(.permissionsMinimumWorkingBanner), systemImage: "checkmark.seal.fill")
                .foregroundStyle(tokens.statusPositive)
                .font(.callout.weight(.medium))
        } else {
            Label(L10n.text(.permissionsWaitingAutoRefresh), systemImage: "clock")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var actionButtons: some View {
        HStack(spacing: 8) {
            Button {
                PermissionManager.revealAppInFinder()
            } label: {
                Label(L10n.text(.onboardingRevealAppInFinder), systemImage: "folder")
            }

            Button {
                appState.reopenOnboarding()
            } label: {
                Label(L10n.text(.onboardingReopenButton), systemImage: "sparkles")
            }

            Button {
                appState.refreshPermissions()
                permissionStatusStore.refresh()
            } label: {
                Label(L10n.text(.refreshStatus), systemImage: "arrow.clockwise")
            }
        }
    }

    private func justInTimePermissionCard(kind: JustInTimePermissionKind) -> some View {
        let state = appState.permissionCoordinator.states[kind] ?? .notRequested
        let color: Color = state == .granted ? tokens.statusPositive : (state == .denied ? tokens.statusWarning : .secondary)
        return SCSectionCard(tokens: tokens) {
            HStack(alignment: .center, spacing: 14) {
                Image(systemName: state == .granted ? "checkmark.circle.fill" : (state == .denied ? "exclamationmark.triangle.fill" : "clock.badge.questionmark"))
                    .font(.title2)
                    .foregroundStyle(color)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    Text(kind.localizedTitle())
                        .font(.headline)
                    Text(kind.localizedDescription())
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer()

                SCStatusPill(title: state.localizedBadge(), color: color, tokens: tokens)

                if state != .granted {
                    Button(PlatformStrings.text(.permissionOpenSystemSettings)) {
                        switch kind {
                        case .accessibility:
                            _ = appState.permissionCoordinator.openAccessibilitySettings()
                        case .downloads:
                            _ = appState.permissionCoordinator.openDownloadsSettings()
                        case .automation:
                            _ = appState.permissionCoordinator.openAutomationSettings()
                        }
                    }
                    .controlSize(.small)
                }
            }
        }
    }

    private var fnConflictCard: some View {
        let status = appState.permissionCoordinator.fnConflictStatus
        return SCSectionCard(tokens: tokens) {
            HStack(alignment: .center, spacing: 14) {
                Image(systemName: status.isConflict ? "exclamationmark.triangle.fill" : "globe")
                    .font(.title2)
                    .foregroundStyle(status.isConflict ? tokens.statusWarning : tokens.statusPositive)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    Text(status.localizedTitle())
                        .font(.headline)
                    Text(status.localizedMessage())
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer()

                if status.isConflict {
                    Button(PlatformStrings.text(.fnKeyConflictOpenKeyboardSettings)) {
                        FnKeyConflictStatus.openKeyboardSettings()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
        }
    }

    private func permissionCard(
        title: String,
        description: String,
        granted: Bool,
        isPrimaryCTA: Bool,
        requestAction: @escaping () -> Void,
        openSettingsAction: @escaping () -> Void
    ) -> some View {
        let color: Color = granted ? tokens.statusPositive : tokens.statusWarning
        return SCSectionCard(tokens: tokens) {
            HStack(alignment: .center, spacing: 14) {
                Image(systemName: granted ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(color)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.headline)
                    Text(description)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer()

                if granted {
                    SCStatusPill(title: L10n.text(.onboardingStatusGranted), color: tokens.statusPositive, tokens: tokens)
                } else {
                    HStack(spacing: 8) {
                        if isPrimaryCTA {
                            Button(L10n.text(.permissionsRequestButton), action: requestAction)
                                .buttonStyle(.borderedProminent)
                                .tint(tokens.accent)
                                .controlSize(.small)
                        } else {
                            Button(L10n.text(.permissionsRequestButton), action: requestAction)
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                        }
                        Button(L10n.text(.permissionsOpenSettingsButton), action: openSettingsAction)
                            .controlSize(.small)
                    }
                }
            }
        }
    }
}
