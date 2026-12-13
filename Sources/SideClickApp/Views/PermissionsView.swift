import SideClickCore
import SwiftUI

struct PermissionsView: View {
    @EnvironmentObject private var appState: AppState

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
                    granted: appState.permissionStatus.minimumGranted,
                    requestAction: {
                        PermissionManager.promptForMinimumAccessibility()
                        PermissionManager.openAccessibilitySettings()
                    },
                    openSettingsAction: {
                        PermissionManager.openAccessibilitySettings()
                    }
                )

                permissionCard(
                    title: L10n.text(.permissionsInputCardTitle),
                    description: L10n.text(.permissionsInputCardDesc),
                    granted: appState.permissionStatus.inputMonitoringGranted || appState.permissionStatus.canCreateEventTap,
                    requestAction: {
                        PermissionManager.promptForInputMonitoring()
                        PermissionManager.openInputMonitoringSettings()
                    },
                    openSettingsAction: {
                        PermissionManager.openInputMonitoringSettings()
                    }
                )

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
