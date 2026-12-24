import SideClickCore
import SwiftUI

/// Compact 340pt Studio v2.0 popover opened when left-clicking SideClick's Menu Bar icon.
struct MenuBarConsolePopoverView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let onOpenSystemTools: () -> Void
    let onOpenSettings: () -> Void
    let onShowClassicMenu: () -> Void
    let onClosePopover: () -> Void

    private var tokens: SideClickTokens {
        SideClickTokens.resolve(theme: appState.config.theme, colorScheme: colorScheme, contrast: contrast)
    }

    var body: some View {
        MenuBarConsolePopoverContent(
            runtime: appState.macConsoleRuntime,
            keepAwake: appState.macConsoleRuntime.keepAwake,
            mirror: appState.mirrorCameraController,
            flashlight: appState.flashlightController,
            tokens: tokens,
            reduceMotion: reduceMotion,
            onOpenSystemTools: onOpenSystemTools,
            onOpenSettings: onOpenSettings,
            onShowClassicMenu: onShowClassicMenu,
            onClosePopover: onClosePopover
        )
        .preferredColorScheme(appState.config.theme.preferredColorScheme)
    }
}

private struct MenuBarConsolePopoverContent: View {
    @EnvironmentObject private var appState: AppState
    @ObservedObject var runtime: MacConsoleRuntime
    @ObservedObject var keepAwake: MacConsoleKeepAwakeService
    @ObservedObject var mirror: MirrorCameraController
    @ObservedObject var flashlight: FlashlightOverlayController
    let tokens: SideClickTokens
    let reduceMotion: Bool
    let onOpenSystemTools: () -> Void
    let onOpenSettings: () -> Void
    let onShowClassicMenu: () -> Void
    let onClosePopover: () -> Void

    var body: some View {
        let anim = SideClickTokens.Motion.resolve(
            SideClickTokens.Motion.gentle,
            reduceMotion: reduceMotion,
            opacityFallback: 0.14
        )

        VStack(alignment: .leading, spacing: 12) {
            headerBar
            metricPulseStrip

            if mirror.permissionDenied {
                HStack(spacing: 8) {
                    Image(systemName: "camera.badge.ellipsis")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(tokens.statusWarningText)
                    Text(MacConsoleStrings.text(.mirrorCameraDeniedTitle))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(tokens.textPrimary)
                    Spacer()
                    Button(MacConsoleStrings.text(.mirrorOpenSettings)) {
                        mirror.openCameraPrivacySettings()
                    }
                    .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
                    .controlSize(.small)
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(tokens.statusWarning.opacity(tokens.isDark ? 0.14 : 0.08)))
                .transition(.opacity)
            } else if let error = mirror.errorMessage {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 11.5))
                        .foregroundStyle(tokens.statusWarningText)
                    Text(error)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(tokens.textPrimary)
                        .lineLimit(2)
                    Spacer()
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(tokens.statusWarning.opacity(tokens.isDark ? 0.14 : 0.08)))
                .transition(.opacity)
            } else if mirror.isActive {
                ZStack(alignment: .topTrailing) {
                    MirrorPreviewNSView(session: mirror.session)
                        .frame(height: 164)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    Button {
                        mirror.stop(from: .popover)
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 22, height: 22)
                            .background(Circle().fill(Color.black.opacity(0.6)))
                    }
                    .buttonStyle(.plain)
                    .padding(8)
                    .accessibilityLabel(MacConsoleStrings.text(.mirrorClose))
                }
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.97)))
            }

            quickGrid

            SCHairlineDivider(tokens: tokens)

            footerBar
        }
        .padding(14)
        .frame(width: 340)
        .background(tokens.surfaceCanvas)
        .animation(anim, value: mirror.isActive)
        .animation(anim, value: mirror.permissionDenied)
    }

    private var headerBar: some View {
        HStack(spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(tokens.accent)
                    .frame(width: 24, height: 24)
                Image(systemName: "computermouse.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(tokens.onAccent)
            }
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 0) {
                Text(L10n.text(.appName))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(tokens.textPrimary)
                Text(appState.statusTitle)
                    .font(.system(size: 10.5))
                    .foregroundStyle(tokens.textMuted)
            }

            Spacer()

            Button {
                appState.togglePaused()
            } label: {
                Image(systemName: appState.config.isPaused ? "play.fill" : "pause.fill")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(tokens.textPrimary)
                    .frame(width: 26, height: 24)
                    .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(tokens.surfaceControl))
            }
            .buttonStyle(.plain)
            .disabled(!appState.permissionStatus.minimumGranted)
            .accessibilityLabel(appState.config.isPaused ? L10n.text(.menuResume) : L10n.text(.menuPause))

            Button(action: onOpenSettings) {
                Image(systemName: "gearshape")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(tokens.textSecondary)
                    .frame(width: 26, height: 24)
                    .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(tokens.surfaceControl))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.text(.menuOpenPreferences))

            Menu {
                Toggle(MacConsoleStrings.text(.popoverSmoothScroll), isOn: Binding(
                    get: { appState.config.scroll.smoothScrollEnabled },
                    set: { _ in appState.toggleSmoothScroll() }
                ))
                Toggle(MacConsoleStrings.text(.popoverReverseScroll), isOn: Binding(
                    get: { appState.config.scroll.reverseScrollEnabled },
                    set: { _ in appState.toggleReverseScroll() }
                ))
                Divider()
                Button(MacConsoleStrings.text(.popoverClassicMenu), action: onShowClassicMenu)
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(tokens.textSecondary)
                    .frame(width: 26, height: 24)
                    .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(tokens.surfaceControl))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .accessibilityLabel(MacConsoleStrings.text(.popoverMoreActions))
        }
    }

    private var metricPulseStrip: some View {
        HStack(spacing: 8) {
            miniMetric(
                label: MacConsoleStrings.text(.metricMemory),
                value: runtime.memoryUsed > 0 ? MacConsoleBytesFormatter.format(runtime.memoryUsed, unit: .memory) : "—"
            )
            miniMetric(
                label: MacConsoleStrings.text(.metricCPU),
                value: runtime.cpuLoad.map { "\(Int(($0 * 100).rounded()))%" } ?? "—"
            )
            miniMetric(
                label: MacConsoleStrings.text(.metricDiskFree),
                value: runtime.freeDiskBytes.map { MacConsoleBytesFormatter.format($0, unit: .file) } ?? "—"
            )
        }
    }

    private func miniMetric(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label.uppercased())
                .font(.system(size: 9.5, weight: .semibold))
                .tracking(0.5)
                .foregroundStyle(tokens.textMuted)
                .lineLimit(1)
            Text(value)
                .font(.system(size: 13.5, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(tokens.textPrimary)
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(tokens.surfaceCard))
        .overlay { RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(tokens.borderSubtle, lineWidth: 1) }
    }

    private var quickGrid: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                popoverTile(icon: "cup.and.saucer.fill", title: MacConsoleStrings.text(.keepAwakeTitle), isOn: keepAwake.isActive) {
                    keepAwake.toggle()
                }
                popoverTile(icon: "dock.rectangle", title: MacConsoleStrings.text(.hideDockTitle), isOn: runtime.isDockHidden) {
                    runtime.setDockHidden(!runtime.isDockHidden)
                }
            }
            HStack(spacing: 8) {
                popoverTile(icon: "menubar.rectangle", title: MacConsoleStrings.text(.hideMenuBarTitle), isOn: runtime.isMenuBarHidden) {
                    onClosePopover()
                    runtime.setMenuBarHidden(!runtime.isMenuBarHidden)
                }
                popoverTile(icon: "macwindow.on.rectangle", title: MacConsoleStrings.text(.hideDesktopTitle), isOn: runtime.isDesktopHidden) {
                    runtime.setDesktopHidden(!runtime.isDesktopHidden)
                }
            }
            HStack(spacing: 8) {
                popoverTile(icon: "camera.fill", title: MacConsoleStrings.text(.mirrorTitle), isOn: mirror.isActive) {
                    mirror.toggle(from: .popover)
                }
                popoverTile(icon: "flashlight.on.fill", title: MacConsoleStrings.text(.flashlightTitle), isOn: flashlight.isOn) {
                    onClosePopover()
                    flashlight.toggle()
                }
            }
        }
    }

    private func popoverTile(icon: String, title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(isOn ? tokens.onAccent : tokens.textSecondary)
                    .frame(width: 24, height: 24)
                    .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(isOn ? tokens.accent : tokens.surfaceControl))
                    .accessibilityHidden(true)

                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(tokens.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Spacer(minLength: 0)
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(isOn ? tokens.accentSoft : tokens.surfaceCard))
            .overlay { RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(isOn ? tokens.accentBorder : tokens.borderSubtle, lineWidth: 1) }
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private var footerBar: some View {
        HStack {
            Button(MacConsoleStrings.text(.popoverOpenSystemTools), action: onOpenSystemTools)
                .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
                .controlSize(.small)
            Spacer()
            Button(L10n.text(.quitApp)) {
                onClosePopover()
                appState.shutdownAndQuit()
            }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(tokens.textMuted)
        }
    }
}
