import AppKit
import SideClickCore
import SwiftUI

/// Disbar — Protection Override Live Activity & Menu Bar Icon controller tab.
/// Built for macOS 13+ compatibility (`ObservableObject`, semantic colors, Light/Dark,
/// High Contrast, Reduce Motion, and VoiceOver).
struct ProtectionIndicatorView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        ProtectionIndicatorContentView(runtime: appState.protectionIndicatorRuntime)
            .environmentObject(appState)
    }
}

private struct ProtectionIndicatorContentView: View {
    @EnvironmentObject private var appState: AppState
    @ObservedObject var runtime: ProtectionOverrideRuntime
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast

    private var cfg: ProtectionIndicatorConfig {
        appState.config.protectionIndicator
    }

    private var accentColor: Color {
        appState.config.theme.accentColor.swiftUIColor
    }

    private var hasFullAccess: Bool {
        runtime.controlCenterAccess && runtime.preferencesAccess
    }

    private var controlsDisabled: Bool {
        !runtime.isSystemAPIAvailable || !hasFullAccess
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                headerBar
                statusCard
                indicatorPickerCard
                accessSectionCard
                if cfg.indicator != .none && cfg.audience == .untrustedApps {
                    trustedAppsCard
                }
            }
            .padding(20)
        }
        .onAppear {
            runtime.refreshStatus(config: cfg)
        }
    }

    // MARK: - Header

    private var headerBar: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(ProtectionIndicatorStrings.text(.headerTitle))
                    .font(.title2.weight(.semibold))
                Text(ProtectionIndicatorStrings.text(.headerSubtitle))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            VStack(alignment: .trailing, spacing: 8) {
                HStack(spacing: 8) {
                    Text(ProtectionIndicatorStrings.text(.enableToggleTitle))
                        .font(.callout.weight(.medium))
                    Toggle("", isOn: Binding(
                        get: { cfg.isEnabled },
                        set: { enabled in
                            let update = {
                                appState.updateProtectionIndicator { $0.isEnabled = enabled }
                            }
                            if reduceMotion {
                                update()
                            } else {
                                withAnimation(.easeInOut(duration: 0.18)) {
                                    update()
                                }
                            }
                        }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .accessibilityLabel(ProtectionIndicatorStrings.text(.enableToggleTitle))
                }

                if cfg.isEnabled {
                    Button {
                        appState.restoreProtectionIndicatorDefaults()
                    } label: {
                        Label(ProtectionIndicatorStrings.text(.restoreMacOSDefaults), systemImage: "arrow.counterclockwise")
                    }
                    .controlSize(.small)
                    .accessibilityLabel(ProtectionIndicatorStrings.text(.restoreMacOSDefaults))
                    .transition(reduceMotion ? .identity : .opacity.combined(with: .move(edge: .top)))
                }
            }
        }
    }

    // MARK: - Status Card

    private var statusCard: some View {
        GroupBox {
            HStack(spacing: 12) {
                statusIconView

                VStack(alignment: .leading, spacing: 2) {
                    Text(statusHeadline)
                        .font(.headline)
                    Text(statusDetail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer()

                if runtime.isSystemAPIAvailable && (!hasFullAccess || runtime.statusErrorKind == .accessUnavailable) {
                    Button(ProtectionIndicatorStrings.text(.allowAccessButton)) {
                        runtime.requestMissingAccess(config: cfg)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                } else if shouldShowRetryButton {
                    Button(ProtectionIndicatorStrings.text(.statusErrorRetry)) {
                        runtime.retryIconChange(config: cfg)
                    }
                    .controlSize(.small)
                }
            }
            .padding(6)
        }
    }

    private var isActivelyHidingIcon: Bool {
        cfg.isEnabled && cfg.hidesMenuBarIcon && (runtime.isHidingIcon || (runtime.iconCurrentlyVisible && !runtime.hasGivenUpOnIcon))
    }

    private var shouldShowRetryButton: Bool {
        guard runtime.isSystemAPIAvailable, hasFullAccess, cfg.isEnabled else { return false }
        if runtime.statusError != nil && runtime.statusErrorKind != .accessUnavailable {
            return true
        }
        return runtime.hasGivenUpOnIcon || isActivelyHidingIcon
    }

    @ViewBuilder
    private var statusIconView: some View {
        if runtime.isApplying || isActivelyHidingIcon {
            ProgressView()
                .controlSize(.small)
                .frame(width: 24, height: 24)
        } else if !runtime.isSystemAPIAvailable {
            Image(systemName: "info.circle.fill")
                .font(.title2)
                .foregroundStyle(.secondary)
        } else if !cfg.isEnabled {
            Image(systemName: "eye.circle")
                .font(.title2)
                .foregroundStyle(.secondary)
        } else if !hasFullAccess || runtime.statusError != nil || runtime.hasGivenUpOnIcon {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.title2)
                .foregroundStyle(.orange)
        } else {
            Image(systemName: "checkmark.shield.fill")
                .font(.title2)
                .foregroundStyle(.green)
        }
    }

    private var statusHeadline: String {
        if !runtime.isSystemAPIAvailable {
            return ProtectionIndicatorStrings.text(.statusUnsupportedMacOS)
        }
        if runtime.isApplying {
            return ProtectionIndicatorStrings.text(.statusApplying)
        }
        if isActivelyHidingIcon {
            return ProtectionIndicatorStrings.text(.statusHidingIcon)
        }
        if !cfg.isEnabled {
            return ProtectionIndicatorStrings.text(.statusDisabled)
        }
        if !hasFullAccess {
            return ProtectionIndicatorStrings.text(.statusNeedsAccess)
        }
        return ProtectionIndicatorStrings.text(.statusEnabled)
    }

    private var statusDetail: String {
        if !runtime.isSystemAPIAvailable {
            return ProtectionIndicatorStrings.text(.statusUnsupportedDetail)
        }
        if let err = runtime.statusError {
            return err
        }
        if !cfg.isEnabled {
            return ProtectionIndicatorStrings.text(.enableToggleSubtitle)
        }
        if !hasFullAccess {
            return ProtectionIndicatorStrings.text(.accessNoFullDiskNote)
        }
        return ProtectionIndicatorStrings.text(.indicatorSectionFooter)
    }

    // MARK: - Visual Indicator Picker Card (Disbar-inspired)

    private var indicatorPickerCard: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 14) {
                Text(ProtectionIndicatorStrings.text(.indicatorSectionTitle))
                    .font(.headline)

                HStack(alignment: .top, spacing: 12) {
                    ForEach(ProtectionIndicatorChoice.allCases) { choice in
                        let selected = (cfg.indicator == choice)
                        Button {
                            let update = {
                                appState.updateProtectionIndicator { $0.indicator = choice }
                            }
                            if reduceMotion {
                                update()
                            } else {
                                withAnimation(.easeInOut(duration: 0.18)) {
                                    update()
                                }
                            }
                        } label: {
                            ProtectionIndicatorChoiceTile(
                                choice: choice,
                                selected: selected,
                                accentColor: accentColor,
                                increasedContrast: contrast == .increased
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(choice.localizedTitle())
                        .accessibilityAddTraits(selected ? [.isSelected] : [])
                    }
                }
                .padding(.vertical, 4)

                if cfg.indicator != .none {
                    Divider()

                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(ProtectionIndicatorStrings.text(.showForLabel))
                                .font(.callout.weight(.medium))
                            if cfg.audience == .untrustedApps {
                                Text(ProtectionIndicatorStrings.text(.audienceUntrustedSubtitle))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        Picker("", selection: Binding(
                            get: { cfg.audience },
                            set: { newAudience in
                                appState.updateProtectionIndicator { $0.audience = newAudience }
                            }
                        )) {
                            ForEach(ProtectionIndicatorAudience.allCases) { option in
                                Text(option.localizedTitle()).tag(option)
                            }
                        }
                        .labelsHidden()
                        .frame(maxWidth: 220)
                    }

                    Toggle(isOn: Binding(
                        get: { cfg.trustNewAppsAutomatically },
                        set: { value in
                            appState.updateProtectionIndicator { $0.trustNewAppsAutomatically = value }
                        }
                    )) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(ProtectionIndicatorStrings.text(.trustNewAppsTitle))
                                .font(.callout.weight(.medium))
                            Text(ProtectionIndicatorStrings.text(.trustNewAppsSubtitle))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .toggleStyle(.switch)
                }

                Text(ProtectionIndicatorStrings.text(.indicatorSectionFooter))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(6)
        }
        .opacity(runtime.isSystemAPIAvailable ? 1.0 : 0.72)
    }

    // MARK: - Per-File Access Card

    private var accessSectionCard: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(ProtectionIndicatorStrings.text(.accessSectionTitle))
                        .font(.headline)
                    Spacer()
                    if runtime.isSystemAPIAvailable && !hasFullAccess {
                        Button(ProtectionIndicatorStrings.text(.allowAccessButton)) {
                            runtime.requestMissingAccess(config: cfg)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                }

                accessRow(
                    title: ProtectionIndicatorStrings.text(.accessMenuBarSettings),
                    subtitle: ProtectionIndicatorStrings.text(.accessMenuBarSettingsDesc),
                    granted: runtime.controlCenterAccess
                )

                Divider()

                accessRow(
                    title: ProtectionIndicatorStrings.text(.accessLiveActivitySettings),
                    subtitle: ProtectionIndicatorStrings.text(.accessLiveActivitySettingsDesc),
                    granted: runtime.preferencesAccess
                )

                Text(ProtectionIndicatorStrings.text(.accessNoFullDiskNote))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(6)
        }
    }

    private func accessRow(title: String, subtitle: String, granted: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: granted ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .font(.title3)
                .foregroundStyle(granted ? .green : .orange)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.callout.weight(.medium))
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(granted
                 ? ProtectionIndicatorStrings.text(.accessGranted)
                 : ProtectionIndicatorStrings.text(.accessNeeded))
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background((granted ? Color.green : Color.orange).opacity(0.15))
                .foregroundStyle(granted ? .green : .orange)
                .clipShape(Capsule())
        }
    }

    // MARK: - Trusted Apps Card

    private var listedClients: [ProtectionIndicatorClient] {
        var byID: [String: ProtectionIndicatorClient] = [:]
        for client in runtime.detectedClients {
            byID[client.id] = client
        }
        for id in cfg.trustedClientIDs where byID[id] == nil {
            let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
            let name = appURL.flatMap { FileManager.default.displayName(atPath: $0.path) }
                ?? id.split(separator: ".").last.map(String.init)
                ?? id
            byID[id] = ProtectionIndicatorClient(
                id: id,
                displayName: name,
                isLiveActivityHidden: true,
                bundlePath: appURL?.path,
                lastUsed: nil
            )
        }
        return byID.values.sorted {
            $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending
        }
    }

    private var trustedAppsCard: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(ProtectionIndicatorStrings.text(.trustedAppsHeader))
                            .font(.headline)
                        Text(ProtectionIndicatorStrings.text(.trustedAppsFooter))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        appState.addTrustedProtectionAppWithPanel()
                    } label: {
                        Label(ProtectionIndicatorStrings.text(.addAppButton), systemImage: "plus")
                    }
                    .controlSize(.small)
                }

                if listedClients.isEmpty {
                    Text(ProtectionIndicatorStrings.text(.trustedAppsEmpty))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 14)
                } else {
                    VStack(spacing: 8) {
                        ForEach(listedClients) { client in
                            trustedAppRow(client)
                        }
                    }
                }
            }
            .padding(6)
        }
        .opacity(controlsDisabled ? 0.78 : 1.0)
    }

    private func trustedAppRow(_ client: ProtectionIndicatorClient) -> some View {
        let isTrusted = cfg.trustedClientIDs.contains(client.id)
        let isUsingNow = runtime.untrustedInControlIDs.contains(client.id)
        return HStack(spacing: 10) {
            appIcon(for: client)
                .frame(width: 24, height: 24)

            VStack(alignment: .leading, spacing: 1) {
                Text(client.displayName)
                    .font(.callout.weight(.medium))
                if isUsingNow {
                    Text(ProtectionIndicatorStrings.text(.usingNowStatus))
                        .font(.caption2)
                        .foregroundStyle(.orange)
                } else if client.lastUsed != nil {
                    Text(ProtectionIndicatorStrings.text(.lastUsedRecently))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Toggle("", isOn: Binding(
                get: { isTrusted },
                set: { value in appState.setTrustedProtectionApp(value, id: client.id) }
            ))
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.small)
            .accessibilityLabel(client.displayName)

            Button(role: .destructive) {
                appState.removeTrustedProtectionApp(id: client.id)
            } label: {
                Label(L10n.text(.delete), systemImage: "trash")
                    .font(.caption)
            }
            .buttonStyle(.bordered)
            .tint(.red)
            .controlSize(.small)
            .accessibilityLabel("\(ProtectionIndicatorStrings.text(.removeFromList)) \(client.displayName)")
        }
        .padding(.vertical, 4)
        .contextMenu {
            Button(role: .destructive) {
                appState.removeTrustedProtectionApp(id: client.id)
            } label: {
                Label(ProtectionIndicatorStrings.text(.removeFromList), systemImage: "trash")
            }
        }
    }

    private func appIcon(for client: ProtectionIndicatorClient) -> some View {
        Group {
            if let path = client.bundlePath, FileManager.default.fileExists(atPath: path) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: path))
                    .resizable()
                    .scaledToFit()
            } else {
                Image(systemName: "app.fill")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Visual Indicator Thumbnail & Tile (Disbar-inspired)

private struct ProtectionIndicatorChoiceTile: View {
    let choice: ProtectionIndicatorChoice
    let selected: Bool
    let accentColor: Color
    let increasedContrast: Bool

    var body: some View {
        VStack(spacing: 6) {
            ProtectionIndicatorThumbnail(choice: choice)
                .padding(3)
                .overlay {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(
                            selected ? accentColor : (increasedContrast ? Color.secondary.opacity(0.4) : Color.clear),
                            lineWidth: selected ? 2 : 1
                        )
                }
            Text(choice.localizedTitle())
                .font(.subheadline.weight(selected ? .semibold : .regular))
                .foregroundStyle(selected ? .primary : .secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }
}

private struct ProtectionIndicatorThumbnail: View {
    let choice: ProtectionIndicatorChoice
    @Environment(\.colorScheme) private var colorScheme

    private var isDark: Bool { colorScheme == .dark }
    private var itemColor: Color { isDark ? .white : .black }

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 8) {
                Spacer(minLength: 0)
                if choice == .liveActivity {
                    HStack(alignment: .center, spacing: 3) {
                        ProtectionMenuBarGlyph()
                            .frame(width: 11, height: 11)
                        Text("1")
                            .font(.system(size: 10, weight: .semibold))
                            .monospacedDigit()
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6)
                    .frame(height: 17)
                    .background(Color.black, in: Capsule())
                }
                if choice == .menuBarIcon {
                    ProtectionMenuBarGlyph()
                        .frame(width: 13, height: 13)
                        .foregroundStyle(itemColor)
                }
                TimelineView(.everyMinute) { context in
                    Text(context.date, format: .dateTime.hour().minute())
                        .font(.system(size: 10, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(itemColor)
                }
            }
            .padding(.horizontal, 7)
            .frame(maxWidth: .infinity, minHeight: 22, maxHeight: 22)
            .background(isDark ? Color.black.opacity(0.32) : Color.white.opacity(0.58))
            Spacer(minLength: 0)
        }
        .frame(height: 48)
        .frame(maxWidth: .infinity)
        .background {
            LinearGradient(
                colors: isDark
                    ? [Color(red: 0.17, green: 0.30, blue: 0.49), Color(red: 0.29, green: 0.18, blue: 0.42)]
                    : [Color(red: 0.66, green: 0.78, blue: 0.94), Color(red: 0.89, green: 0.79, blue: 0.93)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .accessibilityHidden(true)
    }
}

private struct ProtectionMenuBarGlyph: View {
    private static let cachedGlyph: NSImage? = {
        let agentPath = "/System/Library/PrivateFrameworks/UniversalAccess.framework/Versions/A/Resources/AXVisualSupportAgent.app"
        guard let image = Bundle(path: agentPath)?.image(forResource: "autonomous-control") else {
            return nil
        }
        image.isTemplate = true
        return image
    }()

    var body: some View {
        if let image = Self.cachedGlyph {
            Image(nsImage: image)
                .resizable()
                .scaledToFit()
        } else {
            Image(systemName: "eye.slash")
                .resizable()
                .scaledToFit()
        }
    }
}
