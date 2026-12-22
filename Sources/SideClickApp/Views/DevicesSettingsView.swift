import SideClickCore
import SwiftUI

struct DevicesSettingsView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    @State private var showResetConfirm: Bool = false
    @State private var showLogitechResetConfirm: Bool = false

    private var devicesConfig: DeviceProfilesConfig {
        appState.config.deviceProfiles
    }

    private var tokens: SideClickTokens {
        SideClickTokens.resolve(
            theme: appState.config.theme,
            colorScheme: colorScheme,
            contrast: contrast
        )
    }

    private var systemRows: [DeviceProfile] {
        DeviceProfilesConfig.defaultSystemDeviceRows()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SideClickTokens.Space.lg) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(DevicesStrings.text(.devicesHeaderTitle))
                            .font(.title2.weight(.semibold))
                        Text(DevicesStrings.text(.devicesHeaderSubtitle))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        showResetConfirm = true
                    } label: {
                        Label(DevicesStrings.text(.resetToDefaults), systemImage: "arrow.counterclockwise")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .accessibilityHint(DevicesStrings.text(.resetToDefaultsAccessibilityHint))
                }

                SCSectionCard(tokens: tokens, highlighted: devicesConfig.isEnabled) {
                    VStack(alignment: .leading, spacing: 8) {
                        Toggle(DevicesStrings.text(.devicesEnableToggle), isOn: Binding(
                            get: { devicesConfig.isEnabled },
                            set: { val in appState.updateDeviceProfiles { $0.isEnabled = val } }
                        ))
                        .font(.headline)
                        Text(DevicesStrings.text(.precedenceExplanation))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                SCSectionCard(tokens: tokens) {
                    Text(DevicesStrings.text(.connectedDevicesTitle))
                        .font(.headline)
                } content: {
                    VStack(alignment: .leading, spacing: 10) {
                        if appState.watchedDevices.isEmpty {
                            Text(DevicesStrings.text(.noAdditionalDevicesConnected))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(appState.watchedDevices) { device in
                                HStack {
                                    Image(systemName: device.category == .trackpad ? "rectangle.and.hand.point.up.left" : "computermouse")
                                        .foregroundStyle(tokens.accent)
                                        .accessibilityHidden(true)
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(spacing: 6) {
                                            Text(device.productName)
                                                .font(.callout.weight(.medium))
                                                .lineLimit(1)
                                                .help(device.productName)
                                            if LogitechDeviceDetector.isLogitechDevice(device) {
                                                LogitechBrandBadge(compact: true)
                                            }
                                        }
                                        Text(categoryTitle(device.category))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if !devicesConfig.profiles.contains(where: { $0.deviceKey.caseInsensitiveCompare(device.id) == .orderedSame }) {
                                        Button(DevicesStrings.text(.addDeviceProfile)) {
                                            appState.updateDeviceProfiles { cfg in
                                                cfg.isEnabled = true
                                                cfg.profiles.append(DeviceProfile(
                                                    deviceKey: device.id,
                                                    displayName: device.productName,
                                                    category: device.category
                                                ))
                                            }
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.small)
                                    } else if !isBuiltInSystemDeviceKey(device.id) {
                                        Button(role: .destructive) {
                                            removeDeviceProfile(deviceKey: device.id)
                                        } label: {
                                            Label(DevicesStrings.text(.removeDeviceProfile), systemImage: "trash")
                                        }
                                        .buttonStyle(.bordered)
                                        .tint(tokens.statusDanger)
                                        .controlSize(.small)
                                        .help(DevicesStrings.text(.removeDeviceProfile))
                                        .accessibilityLabel("\(DevicesStrings.text(.removeDeviceProfile)) \(device.productName)")
                                    }
                                }
                                .padding(.vertical, 2)
                            }
                        }
                    }
                }

                // US-8.2: Per-device scroll direction toggles (including Built-in Trackpad & Apple Magic Mouse)
                SCSectionCard(tokens: tokens) {
                    Text(DevicesStrings.text(.scrollDirectionSectionTitle))
                        .font(.headline)
                } content: {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(effectiveScrollRows) { row in
                            deviceScrollRow(row)
                        }
                    }
                }

                // Phase 5 (US-11.1–11.4): Isolated Optional Logitech Hardware Support (default OFF)
                logitechOptionalSection
            }
            .padding(SideClickTokens.Space.lg)
        }
        .confirmationDialog(
            DevicesStrings.text(.resetToDefaults),
            isPresented: $showResetConfirm,
            titleVisibility: .visible
        ) {
            Button(DevicesStrings.text(.resetToDefaults), role: .destructive) {
                appState.resetDeviceProfilesToDefaults()
            }
            Button(L10n.text(.cancel), role: .cancel) {}
        }
        .confirmationDialog(
            LogitechStrings.text(.resetToDefaults),
            isPresented: $showLogitechResetConfirm,
            titleVisibility: .visible
        ) {
            Button(LogitechStrings.text(.resetToDefaults), role: .destructive) {
                appState.resetLogitechOptionalToDefaults()
            }
            Button(L10n.text(.cancel), role: .cancel) {}
        }
    }

    @ViewBuilder
    private func deviceScrollRow(_ row: DeviceProfile) -> some View {
        let isRemovableCustomProfile = !isBuiltInSystemDeviceKey(row.deviceKey)
        let verticalToggle = Toggle(DevicesStrings.text(.reverseVerticalScrolling), isOn: Binding(
            get: { row.reverseVerticalScroll ?? appState.config.scroll.reverseScrollEnabled },
            set: { val in upsertDeviceScroll(row: row, vertical: val, horizontal: row.reverseHorizontalScroll) }
        ))
        .toggleStyle(.switch)
        .controlSize(.small)
        .accessibilityLabel("\(row.displayName), \(DevicesStrings.text(.reverseVerticalScrolling))")

        let horizontalToggle = Toggle(DevicesStrings.text(.reverseHorizontalScrolling), isOn: Binding(
            get: { row.reverseHorizontalScroll ?? appState.config.scroll.reverseHorizontalEnabled },
            set: { val in upsertDeviceScroll(row: row, vertical: row.reverseVerticalScroll, horizontal: val) }
        ))
        .toggleStyle(.switch)
        .controlSize(.small)
        .accessibilityLabel("\(row.displayName), \(DevicesStrings.text(.reverseHorizontalScrolling))")

        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                Text(row.displayName)
                    .font(.callout.weight(.medium))
                    .lineLimit(1)
                    .help(row.displayName)
                Spacer(minLength: 8)
                verticalToggle
                horizontalToggle
                if isRemovableCustomProfile {
                    removeDeviceButton(row)
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(row.displayName)
                        .font(.callout.weight(.medium))
                    Spacer()
                    if isRemovableCustomProfile {
                        removeDeviceButton(row)
                    }
                }
                verticalToggle
                horizontalToggle
            }
        }
        .padding(.vertical, 4)
        .contextMenu {
            if isRemovableCustomProfile {
                Button(role: .destructive) {
                    removeDeviceProfile(deviceKey: row.deviceKey)
                } label: {
                    Label(DevicesStrings.text(.removeDeviceProfile), systemImage: "trash")
                }
            }
        }
    }

    private func removeDeviceButton(_ row: DeviceProfile) -> some View {
        Button(role: .destructive) {
            removeDeviceProfile(deviceKey: row.deviceKey)
        } label: {
            Label(DevicesStrings.text(.removeDeviceProfile), systemImage: "trash")
                .labelStyle(.iconOnly)
        }
        .buttonStyle(.bordered)
        .tint(tokens.statusDanger)
        .controlSize(.small)
        .help(DevicesStrings.text(.removeDeviceProfile))
        .accessibilityLabel("\(DevicesStrings.text(.removeDeviceProfile)) \(row.displayName)")
    }

    @ViewBuilder
    private var logitechOptionalSection: some View {
        let logi = appState.config.logitechOptional
        let banner = LogitechDeviceDetector.evaluateBanner(
            devices: appState.watchedDevices,
            config: logi
        )

        if banner.shouldShowBanner {
            SCSectionCard(tokens: tokens, highlighted: true) {
                HStack(spacing: 12) {
                    LogitechBrandBadge()
                    VStack(alignment: .leading, spacing: 2) {
                        Text(LogitechStrings.text(.bannerTitle))
                            .font(.headline)
                        Text(LogitechStrings.text(.bannerMessage))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button(LogitechStrings.text(.enableEnhancedControls)) {
                        appState.updateLogitechOptional { $0.isEnabled = true }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(tokens.accent)
                    .controlSize(.small)
                    Button(LogitechStrings.text(.dismissBanner)) {
                        appState.updateLogitechOptional { $0.bannerDismissed = true }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
        }

        SCSectionCard(tokens: tokens, highlighted: logi.isEnabled) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        Text(LogitechStrings.text(.sectionTitle))
                            .font(.headline)
                        if appState.watchedDevices.contains(where: { LogitechDeviceDetector.isLogitechDevice($0) }) || appState.detectedPrimaryMouse?.isLogitech == true {
                            LogitechBrandBadge(compact: true)
                        }
                    }
                    Text(LogitechStrings.text(.sectionSubtitle))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button(LogitechStrings.text(.resetToDefaults)) {
                    showLogitechResetConfirm = true
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        } content: {
            VStack(alignment: .leading, spacing: 10) {
                Toggle(LogitechStrings.text(.enableEnhancedControls), isOn: Binding(
                    get: { logi.isEnabled },
                    set: { val in appState.updateLogitechOptional { $0.isEnabled = val } }
                ))

                if logi.isEnabled {
                    Toggle(LogitechStrings.text(.thumbWheelEnableToggle), isOn: Binding(
                        get: { logi.thumbWheelEnabled },
                        set: { val in appState.updateLogitechOptional { $0.thumbWheelEnabled = val } }
                    ))
                    Toggle(LogitechStrings.text(.gestureButtonEnableToggle), isOn: Binding(
                        get: { logi.gestureButtonEnabled },
                        set: { val in appState.updateLogitechOptional { $0.gestureButtonEnabled = val } }
                    ))
                    Toggle(LogitechStrings.text(.restoreAfterWakeToggle), isOn: Binding(
                        get: { logi.restoreAfterWakeEnabled },
                        set: { val in appState.updateLogitechOptional { $0.restoreAfterWakeEnabled = val } }
                    ))
                    Toggle(LogitechStrings.text(.bluetoothMultiDeviceCompatToggle), isOn: Binding(
                        get: { logi.bleKeyboardCompatEnabled },
                        set: { val in appState.updateLogitechOptional { $0.bleKeyboardCompatEnabled = val } }
                    ))
                    Text(LogitechStrings.text(.bluetoothMultiDeviceCompatDesc))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var effectiveScrollRows: [DeviceProfile] {
        var rows = devicesConfig.profiles
        for sys in systemRows where !rows.contains(where: { $0.deviceKey == sys.deviceKey }) {
            rows.append(sys)
        }
        return rows
    }

    private func isBuiltInSystemDeviceKey(_ deviceKey: String) -> Bool {
        deviceKey.caseInsensitiveCompare(DeviceIdentity.builtInTrackpadKey) == .orderedSame
            || deviceKey.caseInsensitiveCompare(DeviceIdentity.appleMagicMouseKey) == .orderedSame
    }

    private func removeDeviceProfile(deviceKey: String) {
        appState.updateDeviceProfiles { cfg in
            cfg.profiles.removeAll {
                $0.deviceKey.caseInsensitiveCompare(deviceKey) == .orderedSame
            }
        }
    }

    private func upsertDeviceScroll(row: DeviceProfile, vertical: Bool?, horizontal: Bool?) {
        appState.updateDeviceProfiles { cfg in
            cfg.isEnabled = true
            if let idx = cfg.profiles.firstIndex(where: { $0.deviceKey == row.deviceKey }) {
                cfg.profiles[idx].reverseVerticalScroll = vertical
                cfg.profiles[idx].reverseHorizontalScroll = horizontal
            } else {
                var created = row
                created.reverseVerticalScroll = vertical
                created.reverseHorizontalScroll = horizontal
                cfg.profiles.append(created)
            }
        }
    }

    private func categoryTitle(_ cat: InputDeviceCategory) -> String {
        switch cat {
        case .externalMouse: return DevicesStrings.text(.categoryExternalMouse)
        case .trackpad: return DevicesStrings.text(.categoryTrackpad)
        case .magicMouse: return DevicesStrings.text(.categoryMagicMouse)
        }
    }
}
