import PermissionFlow
import PermissionFlowStatusStore
import SideClickCore
import SwiftUI

struct PermissionsView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var permissionStatusStore: PermissionFlowStatusStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.text(.permissionsHeaderTitle))
                        .font(.title2.weight(.semibold))
                    Text(L10n.text(.permissionsHeaderSubtitle))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                permissionCard(
                    title: L10n.text(.permissionsAccessibilityCardTitle),
                    description: L10n.text(.permissionsAccessibilityCardDesc),
                    granted: appState.permissionStatus.minimumGranted || permissionStatusStore.state(for: .accessibility) == .granted,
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
                    granted: appState.permissionStatus.inputMonitoringGranted || appState.permissionStatus.canCreateEventTap || permissionStatusStore.state(for: .inputMonitoring) == .granted,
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

                HStack(spacing: 10) {
                    if appState.permissionStatus.minimumGranted {
                        Label(L10n.text(.permissionsMinimumWorkingBanner), systemImage: "checkmark.seal.fill")
                            .foregroundStyle(.green)
                            .font(.callout.weight(.medium))
                    } else {
                        Label(L10n.text(.permissionsWaitingAutoRefresh), systemImage: "clock")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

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
                .padding(.top, 4)

                if !PermissionManager.isRunningFromApplications {
                    GroupBox {
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "folder.badge.questionmark")
                                .foregroundStyle(.orange)
                            Text(L10n.text(.permissionsNotInApplicationsTip))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }

                GroupBox {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L10n.text(.permissionsRebuildTipTitle))
                            .font(.caption.weight(.semibold))
                        Text(L10n.text(.permissionsRebuildTipBody))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(20)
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

    private func justInTimePermissionCard(kind: JustInTimePermissionKind) -> some View {
        let state = appState.permissionCoordinator.states[kind] ?? .notRequested
        return GroupBox {
            HStack(alignment: .center, spacing: 14) {
                Image(systemName: state == .granted ? "checkmark.circle.fill" : (state == .denied ? "exclamationmark.triangle.fill" : "clock.badge.questionmark"))
                    .font(.title2)
                    .foregroundStyle(state == .granted ? .green : (state == .denied ? .orange : .secondary))

                VStack(alignment: .leading, spacing: 4) {
                    Text(kind.localizedTitle())
                        .font(.headline)
                    Text(kind.localizedDescription())
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Text(state.localizedBadge())
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background((state == .granted ? Color.green : (state == .denied ? Color.orange : Color.secondary)).opacity(0.15))
                    .foregroundStyle(state == .granted ? .green : (state == .denied ? .orange : .secondary))
                    .clipShape(Capsule())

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
            .padding(6)
        }
    }

    private var fnConflictCard: some View {
        let status = appState.permissionCoordinator.fnConflictStatus
        return GroupBox {
            HStack(alignment: .center, spacing: 14) {
                Image(systemName: status.isConflict ? "exclamationmark.triangle.fill" : "globe")
                    .font(.title2)
                    .foregroundStyle(status.isConflict ? .orange : .green)

                VStack(alignment: .leading, spacing: 4) {
                    Text(status.localizedTitle())
                        .font(.headline)
                    Text(status.localizedMessage())
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if status.isConflict {
                    Button(PlatformStrings.text(.fnKeyConflictOpenKeyboardSettings)) {
                        FnKeyConflictStatus.openKeyboardSettings()
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }
            }
            .padding(6)
        }
    }

    private func permissionCard(
        title: String,
        description: String,
        granted: Bool,
        requestAction: @escaping () -> Void,
        openSettingsAction: @escaping () -> Void
    ) -> some View {
        GroupBox {
            HStack(alignment: .center, spacing: 14) {
                Image(systemName: granted ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(granted ? .green : .orange)

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.headline)
                    Text(description)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if granted {
                    Text(L10n.text(.onboardingStatusGranted))
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.green.opacity(0.15))
                        .foregroundStyle(.green)
                        .clipShape(Capsule())
                } else {
                    HStack(spacing: 8) {
                        Button(L10n.text(.permissionsRequestButton), action: requestAction)
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                        Button(L10n.text(.permissionsOpenSettingsButton), action: openSettingsAction)
                            .controlSize(.small)
                    }
                }
            }
            .padding(6)
        }
    }
}
