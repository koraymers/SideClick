import SideClickCore
import SwiftUI

struct DevicesSettingsView: View {
    @EnvironmentObject private var appState: AppState

    private var devicesConfig: DeviceProfilesConfig {
        appState.config.deviceProfiles
    }

    private var systemRows: [DeviceProfile] {
        DeviceProfilesConfig.defaultSystemDeviceRows()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(DevicesStrings.text(.devicesHeaderTitle))
                            .font(.title2.weight(.semibold))
                        Text(DevicesStrings.text(.devicesHeaderSubtitle))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        appState.resetDeviceProfilesToDefaults()
                    } label: {
                        Label(DevicesStrings.text(.resetToDefaults), systemImage: "arrow.counterclockwise")
                    }
                    .controlSize(.small)
                }

                GroupBox {
                    VStack(alignment: .leading, spacing: 8) {
                        Toggle(DevicesStrings.text(.devicesEnableToggle), isOn: Binding(
                            get: { devicesConfig.isEnabled },
                            set: { val in appState.updateDeviceProfiles { $0.isEnabled = val } }
                        ))
                        Text(DevicesStrings.text(.precedenceExplanation))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(6)
                }

                GroupBox {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(DevicesStrings.text(.connectedDevicesTitle))
                            .font(.headline)

                        if appState.watchedDevices.isEmpty {
                            Text(DevicesStrings.text(.noAdditionalDevicesConnected))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(appState.watchedDevices) { device in
                                HStack {
                                    Image(systemName: device.category == .trackpad ? "rectangle.and.hand.point.up.left" : "computermouse")
                                        .foregroundStyle(Color.accentColor)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(device.productName)
                                            .font(.callout.weight(.medium))
                                        Text(categoryTitle(device.category))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if !devicesConfig.profiles.contains(where: { $0.deviceKey == device.id }) {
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
                                        .controlSize(.small)
                                    }
                                }
                                .padding(.vertical, 2)
                            }
                        }
                    }
                    .padding(6)
                }

                // US-8.2: Per-device scroll direction toggles (including Built-in Trackpad & Apple Magic Mouse)
                GroupBox {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(DevicesStrings.text(.scrollDirectionSectionTitle))
                            .font(.headline)

                        ForEach(effectiveScrollRows) { row in
                            HStack(spacing: 12) {
                                Text(row.displayName)
                                    .font(.callout.weight(.medium))
                                Spacer()
                                Toggle(DevicesStrings.text(.reverseVerticalScrolling), isOn: Binding(
                                    get: { row.reverseVerticalScroll ?? appState.config.scroll.reverseScrollEnabled },
                                    set: { val in upsertDeviceScroll(row: row, vertical: val, horizontal: row.reverseHorizontalScroll) }
                                ))
                                .toggleStyle(.switch)
                                .controlSize(.small)

                                Toggle(DevicesStrings.text(.reverseHorizontalScrolling), isOn: Binding(
                                    get: { row.reverseHorizontalScroll ?? appState.config.scroll.reverseHorizontalEnabled },
                                    set: { val in upsertDeviceScroll(row: row, vertical: row.reverseVerticalScroll, horizontal: val) }
                                ))
                                .toggleStyle(.switch)
                                .controlSize(.small)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                    .padding(6)
                }
            }
            .padding(20)
        }
    }

    private var effectiveScrollRows: [DeviceProfile] {
        var rows = devicesConfig.profiles
        for sys in systemRows where !rows.contains(where: { $0.deviceKey == sys.deviceKey }) {
            rows.append(sys)
        }
        return rows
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
