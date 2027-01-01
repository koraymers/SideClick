import PermissionFlow
import SideClickCore
import SwiftUI

/// SideClick v2.0 Studio Onboarding (Screen 09 — 1:1 with `code.js`).
/// Calm centered modal card with progress dots, sculpted mouse hero preview,
/// live Accessibility & Input Monitoring status rows, and single primary CTA.
struct OnboardingView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    private var tokens: SideClickTokens {
        SideClickTokens.resolve(theme: appState.config.theme, colorScheme: colorScheme, contrast: contrast)
    }

    private var permissionsReady: Bool {
        appState.permissionStatus.minimumGranted
    }

    var body: some View {
        ZStack {
            tokens.surfaceCanvas.ignoresSafeArea()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                // Progress pills
                HStack(spacing: 6) {
                    Capsule()
                        .fill(tokens.accent)
                        .frame(width: 24, height: 6)
                    Circle()
                        .fill(permissionsReady ? tokens.accent : tokens.borderStrong)
                        .frame(width: 6, height: 6)
                    Circle()
                        .fill(tokens.borderStrong)
                        .frame(width: 6, height: 6)
                    Spacer()
                    Button(L10n.text(.quitApp)) {
                        appState.shutdownAndQuit()
                    }
                    .buttonStyle(SCSecondaryButtonStyle(tokens: tokens, isGhost: true))
                }

                // Title & calm subtitle
                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.text(.onboardingWelcomeTitle))
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundStyle(tokens.textPrimary)
                    Text(L10n.text(.onboardingWelcomeSubtitle))
                        .font(.system(size: 13))
                        .foregroundStyle(tokens.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                // Framed sculpted mouse hero box
                ZStack {
                    RoundedRectangle(cornerRadius: SideClickTokens.Radius.lg, style: .continuous)
                        .fill(tokens.surfaceCanvas)
                    RoundedRectangle(cornerRadius: SideClickTokens.Radius.lg, style: .continuous)
                        .stroke(tokens.borderSubtle, lineWidth: 1)
                    StudioMouseHeroCanvas(isDark: tokens.isDark, width: 132, height: 196)
                }
                .frame(height: 204)

                // Clean permission rows
                VStack(spacing: 10) {
                    permissionRow(
                        title: L10n.text(.onboardingStepAccessibility),
                        subtitle: L10n.text(.permissionsAccessibilityCardDesc),
                        granted: appState.permissionStatus.accessibilityGranted,
                        action: {
                            SideClickPermissionFlowBridge.shared.requestAccessibility()
                        }
                    )

                    permissionRow(
                        title: L10n.text(.onboardingStepInputMonitoring),
                        subtitle: L10n.text(.permissionsInputCardDesc),
                        granted: appState.permissionStatus.inputMonitoringGranted,
                        action: {
                            SideClickPermissionFlowBridge.shared.requestInputMonitoring()
                        }
                    )

                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "checkmark.shield.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(tokens.statusPositiveText)
                            .padding(.top, 1)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(OnboardingStrings.text(.protectionOverrideNoticeTitle))
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(tokens.textPrimary)
                            Text(OnboardingStrings.text(.protectionOverrideNoticeBody))
                                .font(.system(size: 11))
                                .foregroundStyle(tokens.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(
                        RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous)
                            .fill(tokens.accentSoft.opacity(0.65))
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous)
                            .stroke(tokens.borderSubtle, lineWidth: 1)
                    }
                }

                Spacer(minLength: 0)

                HStack(spacing: SideClickTokens.Space.xs) {
                    HStack(spacing: 5) {
                        Image(systemName: "lock.shield")
                            .font(.system(size: 11))
                            .foregroundStyle(tokens.textMuted)
                            .accessibilityHidden(true)
                        Text(StudioV2Strings.text(.localOnlyBadge))
                            .font(.system(size: 11))
                            .foregroundStyle(tokens.textMuted)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                    .layoutPriority(0)

                    Spacer(minLength: SideClickTokens.Space.xs)

                    if !permissionsReady {
                        Button {
                            appState.completeOnboarding()
                        } label: {
                            Text(StudioV2Strings.text(.skipForNow))
                                .foregroundStyle(tokens.textSecondary)
                                .lineLimit(1)
                        }
                        .buttonStyle(SCSecondaryButtonStyle(tokens: tokens, isGhost: true))
                        .fixedSize(horizontal: true, vertical: false)
                        .layoutPriority(1)
                        .accessibilityHint(L10n.text(.mappingsPermissionBanner))
                    }

                    Button {
                        if permissionsReady {
                            appState.completeOnboarding()
                        } else {
                            appState.refreshPermissions()
                            if appState.permissionStatus.minimumGranted {
                                appState.completeOnboarding()
                            } else {
                                SideClickPermissionFlowBridge.shared.requestAccessibility()
                            }
                        }
                    } label: {
                        Text(permissionsReady ? L10n.text(.onboardingStartUsingCTA) : L10n.text(.onboardingStartSetup))
                            .lineLimit(1)
                    }
                    .buttonStyle(SCPrimaryButtonStyle(tokens: tokens))
                    .fixedSize(horizontal: true, vertical: false)
                    .layoutPriority(2)
                }
                .frame(minHeight: 32)
            }
            .padding(28)
            .frame(width: 500)
            .frame(minHeight: 616)
            .background(
                RoundedRectangle(cornerRadius: SideClickTokens.Radius.xl, style: .continuous)
                    .fill(tokens.surfaceCardElevated)
            )
            .overlay {
                RoundedRectangle(cornerRadius: SideClickTokens.Radius.xl, style: .continuous)
                    .stroke(tokens.borderStrong, lineWidth: 1)
            }
            .shadow(
                color: Color.black.opacity(tokens.isDark ? 0.45 : 0.12),
                radius: 36,
                x: 0,
                y: 16
            )
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity)
            }
        }
        .onAppear {
            appState.refreshPermissions()
        }
    }

    private func permissionRow(title: String, subtitle: String, granted: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(tokens.textPrimary)
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(tokens.textMuted)
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                SCStatusPill(
                    title: granted ? L10n.text(.onboardingStatusGranted) : StudioV2Strings.text(.setupNeeded),
                    color: granted ? tokens.statusPositive : tokens.statusWarning,
                    textColor: granted ? tokens.statusPositiveText : tokens.statusWarningText,
                    tokens: tokens
                )
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: SideClickTokens.Radius.md, style: .continuous)
                    .fill(tokens.surfaceControl)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
