import SideClickCore
import SwiftUI

/// SideClick v2.0 Studio Workspace 7: System Tools (MIT-derived from VisualSystem/Console).
/// 2-column live telemetry metrics, 2-column quick controls (+ inline Mirror stage & Keep Awake timers),
/// and equal-height 2-column bottom cards (Memory by App | Storage & Safe Cleanup).
struct MacConsoleWorkspaceView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var tokens: SideClickTokens {
        SideClickTokens.resolve(theme: appState.config.theme, colorScheme: colorScheme, contrast: contrast)
    }

    var body: some View {
        MacConsoleWorkspaceContent(
            runtime: appState.macConsoleRuntime,
            keepAwake: appState.macConsoleRuntime.keepAwake,
            mirror: appState.mirrorCameraController,
            flashlight: appState.flashlightController,
            tokens: tokens,
            reduceMotion: reduceMotion
        )
    }
}

private struct MacConsoleWorkspaceContent: View {
    @ObservedObject var runtime: MacConsoleRuntime
    @ObservedObject var keepAwake: MacConsoleKeepAwakeService
    @ObservedObject var mirror: MirrorCameraController
    @ObservedObject var flashlight: FlashlightOverlayController
    let tokens: SideClickTokens
    let reduceMotion: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                headerRow

                if let notice = runtime.statusNotice {
                    noticeBanner(notice)
                        .transition(.opacity)
                }

                telemetryGrid
                quickControlsCard
                bottomCardsRow
            }
            .padding(.horizontal, 36)
            .padding(.top, 24)
            .padding(.bottom, 28)
            .frame(maxWidth: 920)
            .frame(maxWidth: .infinity)
        }
        .onAppear {
            runtime.beginObserving()
        }
        .onDisappear {
            mirror.stop(from: .workspace)
            runtime.endObserving()
        }
    }

    // MARK: - Header

    private var headerRow: some View {
        HStack(alignment: .top, spacing: 16) {
            SCWorkspaceHeader(
                title: MacConsoleStrings.text(.workspaceTitle),
                subtitle: MacConsoleStrings.text(.workspaceSubtitle),
                tokens: tokens
            )
            Spacer(minLength: 8)
            Button {
                runtime.refreshAll()
            } label: {
                Label(MacConsoleStrings.text(.refreshAction), systemImage: "arrow.clockwise")
            }
            .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
            .disabled(runtime.isMeasuringStorage)
            .padding(.top, 4)
        }
    }

    private func noticeBanner(_ message: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "info.circle.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(tokens.statusWarningText)
            Text(message)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(tokens.textPrimary)
            Spacer()
            Button {
                runtime.statusNotice = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(tokens.textMuted)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.text(.close))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(tokens.statusWarning.opacity(tokens.isDark ? 0.14 : 0.08))
        )
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(tokens.statusWarning.opacity(tokens.isDark ? 0.34 : 0.24), lineWidth: 1)
        }
    }

    // MARK: - 2-Column Live Telemetry Grid

    private var telemetryGrid: some View {
        let memRatio = runtime.memoryTotal > 0 ? min(max(Double(runtime.memoryUsed) / Double(runtime.memoryTotal), 0), 1) : 0
        let memText = runtime.memoryUsed > 0
            ? MacConsoleBytesFormatter.format(runtime.memoryUsed, unit: .memory)
            : MacConsoleStrings.text(.stateMeasuring)
        let memMeta = runtime.memoryUsed > 0
            ? "\(MacConsoleBytesFormatter.fraction(runtime.memoryUsed, of: runtime.memoryTotal, unit: .memory)) \(MacConsoleStrings.text(.suffixUsed))"
            : MacConsoleStrings.text(.metricMemory)

        let cpuText = runtime.cpuLoad.map { "\(Int(($0 * 100).rounded()))%" } ?? "—"
        let cpuRatio = runtime.cpuLoad ?? 0

        let diskText = runtime.freeDiskBytes.map { MacConsoleBytesFormatter.format($0, unit: .file) } ?? MacConsoleStrings.text(.stateMeasuring)
        let diskMeta = runtime.freeDiskBytes != nil ? MacConsoleStrings.text(.suffixFree) : MacConsoleStrings.text(.stateMeasuring)

        let clearable = runtime.totalClearableBytes
        let junkText: String
        let junkMeta: String
        if runtime.isMeasuringStorage && runtime.storageBuckets.isEmpty {
            junkText = MacConsoleStrings.text(.stateMeasuring)
            junkMeta = MacConsoleStrings.text(.storageSection)
        } else if clearable < 1_000_000 {
            junkText = MacConsoleStrings.text(.stateClean)
            junkMeta = MacConsoleStrings.text(.nothingToClear)
        } else {
            junkText = MacConsoleBytesFormatter.format(clearable, unit: .file)
            junkMeta = MacConsoleStrings.text(.suffixToClean)
        }

        return VStack(spacing: 14) {
            HStack(spacing: 14) {
                metricCard(
                    title: MacConsoleStrings.text(.metricMemory),
                    icon: "memorychip",
                    value: memText,
                    meta: memMeta,
                    progress: runtime.memoryUsed > 0 ? memRatio : nil,
                    barColor: memRatio > 0.85 ? tokens.statusWarning : tokens.accent
                )
                metricCard(
                    title: MacConsoleStrings.text(.metricCPU),
                    icon: "cpu",
                    value: cpuText,
                    meta: MacConsoleStrings.text(.telemetrySection),
                    progress: runtime.cpuLoad != nil ? cpuRatio : nil,
                    barColor: cpuRatio > 0.8 ? tokens.statusWarning : tokens.accent
                )
            }
            HStack(spacing: 14) {
                metricCard(
                    title: MacConsoleStrings.text(.metricDiskFree),
                    icon: "internaldrive",
                    value: diskText,
                    meta: diskMeta,
                    progress: nil,
                    barColor: tokens.statusPositive
                )
                metricCard(
                    title: MacConsoleStrings.text(.metricClearable),
                    icon: "sparkles",
                    value: junkText,
                    meta: junkMeta,
                    progress: nil,
                    barColor: clearable >= 1_000_000 ? tokens.accent : tokens.statusPositive
                )
            }
        }
    }

    private func metricCard(
        title: String,
        icon: String,
        value: String,
        meta: String,
        progress: Double?,
        barColor: Color
    ) -> some View {
        SCSectionCard(tokens: tokens, padding: 18) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: icon)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(tokens.accentText)
                        .accessibilityHidden(true)
                    Text(title.uppercased())
                        .font(.system(size: 10.5, weight: .semibold))
                        .tracking(0.6)
                        .foregroundStyle(tokens.textMuted)
                    Spacer()
                }

                Text(value)
                    .font(.system(size: 24, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(tokens.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                if let progress {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(tokens.surfaceControl)
                            Capsule()
                                .fill(barColor)
                                .frame(width: max(4, geo.size.width * CGFloat(progress)))
                        }
                    }
                    .frame(height: 5)
                    .accessibilityHidden(true)
                }

                Text(meta)
                    .font(.system(size: 11))
                    .foregroundStyle(tokens.textMuted)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - 2-Column Quick Controls Card

    private var quickControlsCard: some View {
        let anim = SideClickTokens.Motion.resolve(
            SideClickTokens.Motion.gentle,
            reduceMotion: reduceMotion,
            opacityFallback: 0.14
        )

        return SCSectionCard(tokens: tokens, padding: 20) {
            VStack(alignment: .leading, spacing: 14) {
                SCSectionOverline(title: MacConsoleStrings.text(.quickControlsSection), tokens: tokens)

                VStack(spacing: 10) {
                    HStack(spacing: 10) {
                        quickTile(
                            icon: "cup.and.saucer.fill",
                            title: MacConsoleStrings.text(.keepAwakeTitle),
                            subtitle: keepAwakeSubtitle,
                            isOn: keepAwake.isActive,
                            isBusy: false
                        ) {
                            keepAwake.toggle()
                        }

                        quickTile(
                            icon: "dock.rectangle",
                            title: MacConsoleStrings.text(.hideDockTitle),
                            subtitle: MacConsoleStrings.text(.hideDockSubtitle),
                            isOn: runtime.isDockHidden,
                            isBusy: runtime.busyToggleIDs.contains("dock")
                        ) {
                            runtime.setDockHidden(!runtime.isDockHidden)
                        }
                    }

                    HStack(spacing: 10) {
                        quickTile(
                            icon: "menubar.rectangle",
                            title: MacConsoleStrings.text(.hideMenuBarTitle),
                            subtitle: MacConsoleStrings.text(.hideMenuBarSubtitle),
                            isOn: runtime.isMenuBarHidden,
                            isBusy: runtime.busyToggleIDs.contains("menubar")
                        ) {
                            runtime.setMenuBarHidden(!runtime.isMenuBarHidden)
                        }

                        quickTile(
                            icon: "macwindow.on.rectangle",
                            title: MacConsoleStrings.text(.hideDesktopTitle),
                            subtitle: MacConsoleStrings.text(.hideDesktopSubtitle),
                            isOn: runtime.isDesktopHidden,
                            isBusy: runtime.busyToggleIDs.contains("desktop")
                        ) {
                            runtime.setDesktopHidden(!runtime.isDesktopHidden)
                        }
                    }

                    HStack(spacing: 10) {
                        quickTile(
                            icon: "camera.fill",
                            title: MacConsoleStrings.text(.mirrorTitle),
                            subtitle: MacConsoleStrings.text(.mirrorSubtitle),
                            isOn: mirror.isActive,
                            isBusy: mirror.isStarting
                        ) {
                            mirror.toggle(from: .workspace)
                        }

                        quickTile(
                            icon: "flashlight.on.fill",
                            title: MacConsoleStrings.text(.flashlightTitle),
                            subtitle: MacConsoleStrings.text(.flashlightSubtitle),
                            isOn: flashlight.isOn,
                            isBusy: false
                        ) {
                            flashlight.toggle()
                        }
                    }
                }

                if keepAwake.isActive {
                    HStack(spacing: 6) {
                        ForEach(MacConsoleKeepAwakeDuration.allCases) { preset in
                            let selected = (keepAwake.duration == preset)
                            Button {
                                keepAwake.setDuration(preset)
                            } label: {
                                Text(preset.localizedShortTitle())
                                    .font(.system(size: 11, weight: selected ? .semibold : .medium))
                                    .foregroundStyle(selected ? tokens.onAccent : tokens.textSecondary)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(
                                        Capsule()
                                            .fill(selected ? tokens.accent : tokens.surfaceControl)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                        Spacer()
                    }
                    .transition(.opacity)
                }

                if mirror.permissionDenied {
                    mirrorPermissionBanner
                        .transition(.opacity)
                } else if let error = mirror.errorMessage {
                    Text(error)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(tokens.statusWarningText)
                        .transition(.opacity)
                } else if mirror.isActive {
                    mirrorPreviewStage
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.98)))
                }
            }
            .animation(anim, value: keepAwake.isActive)
            .animation(anim, value: mirror.isActive)
            .animation(anim, value: mirror.permissionDenied)
        }
    }

    private var keepAwakeSubtitle: String {
        guard keepAwake.isActive else { return MacConsoleStrings.text(.keepAwakeSubtitle) }
        guard let endsAt = keepAwake.endsAt else { return MacConsoleStrings.text(.durationIndefinite) }
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: endsAt)
    }

    private func quickTile(
        icon: String,
        title: String,
        subtitle: String,
        isOn: Bool,
        isBusy: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(isOn ? tokens.accent : tokens.surfaceCard)
                        .frame(width: 34, height: 34)
                    if isBusy {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Image(systemName: icon)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(isOn ? tokens.onAccent : tokens.textSecondary)
                    }
                }
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(tokens.textPrimary)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(tokens.textMuted)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)

                Circle()
                    .fill(isOn ? tokens.accent : tokens.borderStrong)
                    .frame(width: 8, height: 8)
                    .accessibilityHidden(true)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isOn ? tokens.accentSoft : tokens.surfaceControl)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(isOn ? tokens.accentBorder : tokens.borderSubtle, lineWidth: 1)
            }
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(isBusy)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityLabel("\(title), \(subtitle)")
    }

    private var mirrorPreviewStage: some View {
        ZStack(alignment: .topTrailing) {
            MirrorPreviewNSView(session: mirror.session)
                .frame(height: 220)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(tokens.borderSubtle, lineWidth: 1)
                }

            Button {
                mirror.stop(from: .workspace)
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 26, height: 26)
                    .background(Circle().fill(Color.black.opacity(0.6)))
            }
            .buttonStyle(.plain)
            .padding(10)
            .accessibilityLabel(MacConsoleStrings.text(.mirrorClose))
        }
    }

    private var mirrorPermissionBanner: some View {
        HStack(spacing: 12) {
            Image(systemName: "camera.badge.ellipsis")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(tokens.statusWarningText)
            VStack(alignment: .leading, spacing: 2) {
                Text(MacConsoleStrings.text(.mirrorCameraDeniedTitle))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(tokens.textPrimary)
                Text(MacConsoleStrings.text(.mirrorCameraDeniedBody))
                    .font(.system(size: 11))
                    .foregroundStyle(tokens.textSecondary)
            }
            Spacer()
            Button(MacConsoleStrings.text(.mirrorOpenSettings)) {
                mirror.openCameraPrivacySettings()
            }
            .buttonStyle(SCPrimaryButtonStyle(tokens: tokens))
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(tokens.statusWarning.opacity(tokens.isDark ? 0.14 : 0.08))
        )
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(tokens.statusWarning.opacity(tokens.isDark ? 0.34 : 0.24), lineWidth: 1)
        }
    }

    // MARK: - Equal-Height Bottom Cards (Memory by App | Storage & Safe Cleanup)

    private var bottomCardsRow: some View {
        HStack(alignment: .top, spacing: 14) {
            memoryCard
                .frame(maxWidth: .infinity)
            storageCard
                .frame(maxWidth: .infinity)
        }
    }

    private var memoryCard: some View {
        SCSectionCard(tokens: tokens, padding: 20) {
            VStack(alignment: .leading, spacing: 12) {
                SCSectionOverline(title: MacConsoleStrings.text(.memoryByAppSection), tokens: tokens)

                if runtime.topApps.isEmpty {
                    Text(MacConsoleStrings.text(.noAppsFound))
                        .font(.system(size: 12))
                        .foregroundStyle(tokens.textMuted)
                        .padding(.vertical, 8)
                } else {
                    ForEach(Array(runtime.topApps.enumerated()), id: \.element.id) { idx, row in
                        if idx > 0 { SCHairlineDivider(tokens: tokens) }
                        HStack(spacing: 10) {
                            SCAppIconBadge(
                                displayName: row.displayName,
                                bundleIdentifier: row.bundleIdentifier,
                                filePath: row.bundlePath,
                                size: 22
                            )
                            Text(row.displayName)
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(tokens.textPrimary)
                                .lineLimit(1)
                            Spacer(minLength: 4)
                            Text(MacConsoleBytesFormatter.format(row.bytes, unit: .memory))
                                .font(.system(size: 12, weight: .medium))
                                .monospacedDigit()
                                .foregroundStyle(tokens.textSecondary)
                            let quitting = runtime.quittingAppIDs.contains(row.id)
                            Button(quitting ? MacConsoleStrings.text(.quittingAppAction) : MacConsoleStrings.text(.quitAppAction)) {
                                runtime.quitApp(row)
                            }
                            .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
                            .controlSize(.small)
                            .disabled(quitting)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(minHeight: 196, alignment: .top)
        }
    }

    private var storageCard: some View {
        SCSectionCard(tokens: tokens, padding: 20) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    SCSectionOverline(title: MacConsoleStrings.text(.storageSection), tokens: tokens)
                    Spacer()
                    if runtime.isMeasuringStorage {
                        ProgressView().controlSize(.small)
                    }
                }

                if runtime.storageBuckets.isEmpty {
                    Text(runtime.isMeasuringStorage ? MacConsoleStrings.text(.stateMeasuring) : MacConsoleStrings.text(.nothingToClear))
                        .font(.system(size: 12))
                        .foregroundStyle(tokens.textMuted)
                        .padding(.vertical, 8)
                } else {
                    ForEach(Array(runtime.storageBuckets.enumerated()), id: \.element.id) { idx, bucket in
                        if idx > 0 { SCHairlineDivider(tokens: tokens) }
                        let clearing = runtime.clearingKinds.contains(bucket.kind)
                        HStack(spacing: 10) {
                            Image(systemName: bucket.kind.iconName)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(tokens.textSecondary)
                                .frame(width: 20, height: 20)
                                .accessibilityHidden(true)

                            Text(bucket.kind.localizedTitle())
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(tokens.textPrimary)
                                .lineLimit(1)

                            Spacer(minLength: 4)

                            Text(bucket.bytes > 0 ? MacConsoleBytesFormatter.format(bucket.bytes, unit: .file) : MacConsoleStrings.text(.stateClean))
                                .font(.system(size: 12, weight: .medium))
                                .monospacedDigit()
                                .foregroundStyle(tokens.textSecondary)

                            Button(clearing ? MacConsoleStrings.text(.clearingAction) : MacConsoleStrings.text(.clearAction)) {
                                runtime.clearBucket(bucket)
                            }
                            .buttonStyle(SCSecondaryButtonStyle(tokens: tokens))
                            .controlSize(.small)
                            .disabled(clearing || bucket.bytes == 0 || bucket.paths.isEmpty || !bucket.isAvailable)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(minHeight: 196, alignment: .top)
        }
    }
}
