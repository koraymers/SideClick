import AppKit
import SideClickCore
import SwiftUI

/// Native macOS Sistem Ayarları (System Settings) görünümünde iki bölmeli ana pencere:
/// Sol kenar çubuğu (ana kategoriler + en altta İletişim, Ayarlar ikonu ve Buy Me a Coffee) | Sağ detay alanı.
struct MainSettingsView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.openWindow) private var openWindow
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast

    private let primaryTabs: [SettingsTab] = [
        .mappings,
        .gestures,
        .macros,
        .appWheel,
        .scroll,
        .pointer,
        .devices,
        .hoverToFocus,
        .exceptions,
        .protectionIndicator,
        .monitor,
        .permissions,
        .general
    ]

    @State private var hoveredTab: SettingsTab?

    private var theme: ThemeConfig {
        appState.config.theme
    }

    private var tokens: SideClickTokens {
        SideClickTokens.resolve(theme: theme, colorScheme: colorScheme, contrast: colorSchemeContrast)
    }

    private var accentColor: Color {
        tokens.accent
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebarPane
                .frame(minWidth: 236, idealWidth: 250, maxWidth: 280)

            Divider()

            detailPane
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onAppear {
            appState.refreshPermissions()
        }
        .onChange(of: appState.monitorOpenRequestCount) { _ in
            DockVisibilityController.showInDock()
            openWindow(id: SideClickWindowID.monitor)
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    // MARK: - Sol Bölüm (Native macOS Kenar Çubuğu)

    private var appVersionLabel: String {
        SideClickTokens.formattedAppVersion
    }

    private var sidebarPane: some View {
        VStack(spacing: 0) {
            // Üst marka, canlı durum başlığı ve genel Açık/Duraklatıldı anahtarı
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous)
                        .fill(accentColor.opacity(colorSchemeContrast == .increased ? 0.30 : 0.22))
                        .frame(width: 32, height: 32)
                    if colorSchemeContrast == .increased {
                        RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous)
                            .strokeBorder(accentColor.opacity(0.75), lineWidth: 1)
                            .frame(width: 32, height: 32)
                    }
                    Image(systemName: "computermouse.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(accentColor)
                }
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.text(.appName))
                        .font(.headline)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    HStack(spacing: 5) {
                        Circle()
                            .fill(statusColor)
                            .frame(width: 7, height: 7)
                            .overlay {
                                if colorSchemeContrast == .increased {
                                    Circle()
                                        .strokeBorder(Color.primary.opacity(0.45), lineWidth: 0.75)
                                }
                            }
                            .accessibilityHidden(true)
                        Text(appState.statusTitle)
                            .font(.caption)
                            .foregroundStyle(colorSchemeContrast == .increased ? .primary : .secondary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                }

                Spacer(minLength: 8)

                Toggle(isOn: Binding(
                    get: { !appState.config.isPaused },
                    set: { enabled in
                        if appState.config.isPaused == enabled {
                            appState.togglePaused()
                        }
                    }
                )) {
                    Text(appState.config.isPaused ? L10n.text(.paused) : L10n.text(.active))
                }
                .toggleStyle(.switch)
                .labelsHidden()
                .controlSize(.small)
                .fixedSize()
                .disabled(!appState.permissionStatus.minimumGranted)
                .help(appState.config.isPaused ? L10n.text(.paused) : L10n.text(.active))
                .accessibilityLabel("\(L10n.text(.appName)) — \(appState.config.isPaused ? L10n.text(.menuResume) : L10n.text(.menuPause))")
                .accessibilityValue(appState.config.isPaused ? L10n.text(.paused) : L10n.text(.active))
            }
            .padding(.horizontal, 14)
            .padding(.top, 14)
            .padding(.bottom, 12)

            Divider()
                .padding(.horizontal, 12)

            // Ana menü öğeleri (macOS Sistem Ayarları tarzı renkli yuvarlak kare ikonlarla)
            ScrollView {
                VStack(spacing: 3) {
                    ForEach(primaryTabs) { tab in
                        sidebarRow(for: tab)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 10)
            }

            Spacer(minLength: 0)

            Divider()
                .padding(.horizontal, 12)

            // Sol alt sabit alan: [Buy Me a Coffee ikonu] ... [v1.0.3 (6)]
            HStack(spacing: 10) {
                buyMeACoffeeButton

                VStack(alignment: .leading, spacing: 1) {
                    Text(L10n.text(.appName))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(appVersionLabel)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
        }
        .background(sidebarBackground)
    }

    private var sidebarBackground: some View {
        Group {
            if theme.surfaceStyle.usesFrostedBlur {
                (colorScheme == .dark ? Color.black.opacity(0.22) : Color.white.opacity(0.26))
            } else {
                Color(nsColor: .underPageBackgroundColor).opacity(0.6)
            }
        }
    }

    private func sidebarRow(for tab: SettingsTab) -> some View {
        let isSelected = (appState.selectedTab == tab)
        let isHovered = (hoveredTab == tab)
        let needsPermission = (tab == .permissions && !appState.permissionStatus.minimumGranted)

        return Button {
            appState.selectedTab = tab
        } label: {
            HStack(spacing: 10) {
                macOSSettingsIconBadge(for: tab)
                    .accessibilityHidden(true)

                Text(tab.title)
                    .font(.callout.weight(isSelected ? .semibold : .regular))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .help(tab.title)

                Spacer(minLength: 0)

                if needsPermission {
                    Image(systemName: "exclamationmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(tokens.statusWarning)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous)
                    .fill(
                        isSelected
                            ? accentColor.opacity(colorScheme == .dark ? 0.28 : 0.20)
                            : (isHovered ? tokens.surfaceControl : Color.clear)
                    )
            )
            .overlay {
                if isSelected {
                    RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous)
                        .strokeBorder(accentColor.opacity(0.45), lineWidth: 1)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: SideClickTokens.Radius.sm, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            hoveredTab = hovering ? tab : (hoveredTab == tab ? nil : hoveredTab)
        }
        .accessibilityValue(needsPermission ? L10n.text(.onboardingStatusWaiting) : "")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var buyMeACoffeeButton: some View {
        Button {
            if let url = DeveloperContact.buyMeACoffeeURL {
                NSWorkspace.shared.open(url)
            }
        } label: {
            Image(systemName: "cup.and.saucer.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color(red: 0.10, green: 0.08, blue: 0.02))
                .frame(width: 38, height: 34)
                .background(
                    RoundedRectangle(cornerRadius: 9)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(red: 1.0, green: 0.87, blue: 0.12),
                                    Color(red: 0.98, green: 0.76, blue: 0.06)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 9)
                        .stroke(Color.white.opacity(0.35), lineWidth: 1)
                }
        }
        .buttonStyle(.plain)
        .help(L10n.text(.buyMeACoffeeTooltip))
        .accessibilityLabel(L10n.text(.buyMeACoffeeTooltip))
    }

    private func macOSSettingsIconBadge(for tab: SettingsTab) -> some View {
        let badgeColor = iconBadgeColor(for: tab)
        let symbolName: String
        switch tab {
        case .permissions: symbolName = "hand.raised.fill"
        case .general: symbolName = "gearshape.fill"
        default: symbolName = tab.iconName
        }

        return ZStack {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [badgeColor.opacity(0.95), badgeColor.opacity(0.75)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 24, height: 24)

            Image(systemName: symbolName)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
        }
        .accessibilityHidden(true)
    }

    private func iconBadgeColor(for tab: SettingsTab) -> Color {
        switch tab {
        case .mappings: return accentColor
        case .gestures: return Color(red: 0.90, green: 0.48, blue: 0.16)
        case .macros: return Color(red: 0.72, green: 0.32, blue: 0.92)
        case .appWheel: return Color(red: 0.36, green: 0.44, blue: 0.98)
        case .scroll: return Color(red: 0.06, green: 0.65, blue: 0.88)
        case .pointer: return Color(red: 0.86, green: 0.28, blue: 0.56)
        case .devices: return Color(red: 0.22, green: 0.58, blue: 0.86)
        case .hoverToFocus: return Color(red: 0.10, green: 0.68, blue: 0.62)
        case .exceptions: return Color(red: 0.55, green: 0.36, blue: 0.96)
        case .protectionIndicator: return Color(red: 0.30, green: 0.42, blue: 0.88)
        case .monitor: return Color(red: 0.08, green: 0.72, blue: 0.48)
        case .permissions: return appState.permissionStatus.minimumGranted
            ? Color(red: 0.16, green: 0.52, blue: 0.98)
            : Color.orange
        case .general: return Color(red: 0.48, green: 0.52, blue: 0.58)
        }
    }

    // MARK: - Sağ Bölüm (Detay İçerik Alanı)

    private var detailPane: some View {
        VStack(spacing: 0) {
            detailHeaderBar

            Divider()

            Group {
                switch appState.selectedTab {
                case .mappings:
                    MappingsListView()
                case .gestures:
                    GesturesSettingsView()
                case .macros:
                    MacrosSettingsView()
                case .appWheel:
                    RadialLauncherSettingsView()
                case .scroll:
                    ScrollSettingsView()
                case .pointer:
                    PointerSettingsView()
                case .devices:
                    DevicesSettingsView()
                case .hoverToFocus:
                    HoverToFocusSettingsView()
                case .exceptions:
                    ExceptionsView()
                case .protectionIndicator:
                    ProtectionIndicatorView()
                case .monitor:
                    MonitorView(isStandaloneWindow: false)
                case .permissions:
                    PermissionsView()
                case .general:
                    GeneralSettingsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var detailHeaderBar: some View {
        HStack(spacing: 12) {
            macOSSettingsIconBadge(for: appState.selectedTab)

            Text(appState.selectedTab.title)
                .font(.title3.weight(.bold))
                .accessibilityAddTraits(.isHeader)

            Spacer()

            if appState.selectedTab == .general {
                Button {
                    DockVisibilityController.showInDock()
                    openWindow(id: SideClickWindowID.monitor)
                    NSApp.activate(ignoringOtherApps: true)
                } label: {
                    Label(L10n.text(.monitorDetachedButton), systemImage: "macwindow.badge.plus")
                }
                .controlSize(.small)
                .help(L10n.text(.monitorDetachedHelp))
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
    }

    private var statusColor: Color {
        if !appState.permissionStatus.minimumGranted {
            return tokens.statusWarning
        }
        if appState.config.isPaused {
            return .gray
        }
        return appState.tapState == .running ? tokens.statusPositive : tokens.statusDanger
    }
}
