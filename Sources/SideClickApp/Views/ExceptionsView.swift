import AppKit
import SideClickCore
import SwiftUI

struct ExceptionsView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    @State private var editingException: AppException?
    @State private var exceptionPendingDelete: AppException?

    private var exceptions: ExceptionConfig {
        appState.config.exceptions
    }

    private var tokens: SideClickTokens {
        SideClickTokens.resolve(
            theme: appState.config.theme,
            colorScheme: colorScheme,
            contrast: contrast
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            modeHeaderBar

            Divider()

            if exceptions.apps.isEmpty {
                emptyStateView
            } else {
                List {
                    ForEach(exceptions.apps) { app in
                        exceptionRow(app)
                            .padding(.vertical, 4)
                    }
                }
                .listStyle(.inset)
                .scrollContentBackground(.hidden)
            }

            Divider()

            footerBar
        }
        .sheet(item: $editingException) { app in
            ExceptionDetailSheet(exception: app)
                .environmentObject(appState)
        }
        .confirmationDialog(
            exceptionPendingDelete.map { "\(L10n.text(.delete)) \($0.appName)" } ?? L10n.text(.delete),
            isPresented: Binding(
                get: { exceptionPendingDelete != nil },
                set: { if !$0 { exceptionPendingDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button(L10n.text(.delete), role: .destructive) {
                if let app = exceptionPendingDelete {
                    appState.deleteException(id: app.id)
                }
                exceptionPendingDelete = nil
            }
            Button(L10n.text(.cancel), role: .cancel) {
                exceptionPendingDelete = nil
            }
        }
    }

    private var modeHeaderBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(L10n.text(.exceptionsModeLabel))
                    .font(.headline)
                Spacer()
                Picker(L10n.text(.exceptionsModeLabel), selection: Binding(
                    get: { exceptions.mode },
                    set: { appState.setExceptionMode($0) }
                )) {
                    ForEach(ExceptionListMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(maxWidth: 360)
                .accessibilityLabel(L10n.text(.exceptionsModeLabel))
            }

            Text(exceptions.mode.description)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
    }

    private var emptyStateView: some View {
        VStack(spacing: 12) {
            Image(systemName: "app.badge.checkmark")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)
            Text(L10n.text(.exceptionsEmptyTitle))
                .font(.title3.weight(.semibold))
            Text(L10n.text(.exceptionsEmptySubtitle))
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
            Button {
                appState.pickApplicationExceptionWithPanel()
            } label: {
                Label(L10n.text(.exceptionsPickApp), systemImage: "plus")
            }
            .buttonStyle(.borderedProminent)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }

    private func exceptionRow(_ app: AppException) -> some View {
        let togglesGroup = HStack(spacing: 12) {
            miniToggle(appName: app.appName, title: L10n.text(.exceptionsMiniSmooth), isOn: app.smoothScrollEnabled) { newValue in
                var updated = app
                updated.smoothScrollEnabled = newValue
                appState.upsertException(updated)
            }

            miniToggle(appName: app.appName, title: L10n.text(.exceptionsMiniReverse), isOn: app.reverseScrollEnabled) { newValue in
                var updated = app
                updated.reverseScrollEnabled = newValue
                appState.upsertException(updated)
            }

            miniToggle(appName: app.appName, title: L10n.text(.exceptionsMiniButtons), isOn: app.buttonRemappingEnabled) { newValue in
                var updated = app
                updated.buttonRemappingEnabled = newValue
                appState.upsertException(updated)
            }

            miniToggle(appName: app.appName, title: L10n.text(.exceptionsMiniAutoFocus), isOn: app.hoverToFocusEnabled) { newValue in
                var updated = app
                updated.hoverToFocusEnabled = newValue
                appState.upsertException(updated)
            }
        }

        let actionsGroup = HStack(spacing: 6) {
            Button {
                editingException = app
            } label: {
                Image(systemName: "slider.horizontal.3")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .help(L10n.text(.exceptionsDetailTooltip))
            .accessibilityLabel("\(L10n.text(.edit)) \(app.appName)")

            Button(role: .destructive) {
                exceptionPendingDelete = app
            } label: {
                Label(L10n.text(.delete), systemImage: "trash")
            }
            .buttonStyle(.bordered)
            .tint(tokens.statusDanger)
            .controlSize(.small)
            .help(L10n.text(.delete))
            .accessibilityLabel("\(L10n.text(.delete)) \(app.appName)")
        }

        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                appIdentityHeader(app)
                Spacer(minLength: 8)
                togglesGroup
                actionsGroup
            }
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 12) {
                    appIdentityHeader(app)
                    Spacer()
                    actionsGroup
                }
                togglesGroup
            }
        }
        .contextMenu {
            Button {
                editingException = app
            } label: {
                Label(L10n.text(.edit), systemImage: "slider.horizontal.3")
            }
            Divider()
            Button(role: .destructive) {
                exceptionPendingDelete = app
            } label: {
                Label(L10n.text(.delete), systemImage: "trash")
            }
        }
    }

    private func appIdentityHeader(_ app: AppException) -> some View {
        HStack(spacing: 10) {
            appIcon(for: app)
                .frame(width: 28, height: 28)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(app.appName)
                        .font(.body.weight(.medium))
                        .lineLimit(1)
                        .help(app.appName)
                    if app.customStep != nil || app.customSpeed != nil || app.customDuration != nil {
                        Text(L10n.text(.exceptionsCustomSpeedBadge))
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(tokens.accentSoft)
                            .foregroundStyle(tokens.accent)
                            .clipShape(Capsule())
                    }
                }
                Text(app.bundleIdentifier)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(app.bundleIdentifier)
            }
        }
    }

    private func miniToggle(appName: String, title: String, isOn: Bool, onChange: @escaping @MainActor (Bool) -> Void) -> some View {
        VStack(spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Toggle("\(appName), \(title)", isOn: Binding(get: { isOn }, set: { newValue in
                Task { @MainActor in
                    onChange(newValue)
                }
            }))
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.mini)
            .accessibilityLabel("\(appName), \(title)")
        }
    }

    private func appIcon(for app: AppException) -> some View {
        Group {
            if let path = app.appPath, FileManager.default.fileExists(atPath: path) {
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

    private var footerBar: some View {
        HStack(spacing: 10) {
            Button {
                appState.pickApplicationExceptionWithPanel()
            } label: {
                Label(L10n.text(.exceptionsPickApp), systemImage: "plus")
            }
            .buttonStyle(.borderedProminent)

            Menu {
                let running = appState.runningUserApplications()
                if running.isEmpty {
                    Text(L10n.text(.exceptionsNoRunningApps))
                } else {
                    ForEach(running, id: \.bundleIdentifier) { info in
                        Button(info.appName) {
                            guard let bid = info.bundleIdentifier else { return }
                            let defaultSmooth = (exceptions.mode == .whitelist)
                            appState.upsertException(
                                AppException(
                                    bundleIdentifier: bid,
                                    appName: info.appName,
                                    appPath: info.bundlePath,
                                    smoothScrollEnabled: defaultSmooth,
                                    reverseScrollEnabled: true,
                                    buttonRemappingEnabled: true
                                )
                            )
                        }
                    }
                }
            } label: {
                Label(L10n.text(.exceptionsAddFromRunning), systemImage: "macwindow")
            }

            Spacer()

            Text(L10n.appsCount(exceptions.apps.count))
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial)
    }
}

private struct ExceptionDetailSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var exception: AppException
    @State private var useCustomScrollPhysics: Bool
    @State private var step: Double
    @State private var speed: Double
    @State private var duration: Double

    init(exception: AppException) {
        _exception = State(initialValue: exception)
        let hasCustom = (exception.customStep != nil || exception.customSpeed != nil || exception.customDuration != nil)
        _useCustomScrollPhysics = State(initialValue: hasCustom)
        _step = State(initialValue: ConfigStore.clampFinite(exception.customStep ?? 35.0, to: 10.0...100.0, default: 35.0))
        _speed = State(initialValue: ConfigStore.clampFinite(exception.customSpeed ?? 3.0, to: 1.0...10.0, default: 3.0))
        _duration = State(initialValue: ConfigStore.clampFinite(exception.customDuration ?? 2.2, to: 0.5...5.0, default: 2.2))
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(exception.appName)
                        .font(.title3.weight(.semibold))
                    Text(exception.bundleIdentifier)
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)

            Divider()

            Form {
                Section(L10n.text(.exceptionsEnabledFeatures)) {
                    Toggle(L10n.text(.scrollSmoothToggle), isOn: $exception.smoothScrollEnabled)
                    Toggle(L10n.text(.scrollReverseToggle), isOn: $exception.reverseScrollEnabled)
                    Toggle(L10n.text(.tabMappings), isOn: $exception.buttonRemappingEnabled)
                    Toggle(L10n.text(.exceptionsDisableAutoFocusToggle), isOn: $exception.hoverToFocusEnabled)
                }

                Section(L10n.text(.exceptionsCustomPhysicsSection)) {
                    Toggle(L10n.text(.exceptionsUseCustomPhysics), isOn: $useCustomScrollPhysics)

                    if useCustomScrollPhysics {
                        let safeStep = ConfigStore.clampFinite(step, to: 10.0...100.0, default: 35.0)
                        LabeledContent {
                            Slider(value: $step, in: 10...100, step: 1)
                                .accessibilityLabel(L10n.text(.scrollStep))
                                .accessibilityValue("\(Int(safeStep.rounded())) px")
                        } label: {
                            Text("\(L10n.text(.scrollStep)): \(Int(safeStep.rounded())) px")
                                .monospacedDigit()
                        }
                        LabeledContent {
                            Slider(value: $speed, in: 1.0...10.0, step: 0.2)
                                .accessibilityLabel(L10n.text(.scrollSpeed))
                                .accessibilityValue(speed.formatted(.number.precision(.fractionLength(1))) + "×")
                        } label: {
                            Text("\(L10n.text(.scrollSpeed)): \(speed.formatted(.number.precision(.fractionLength(1))))×")
                                .monospacedDigit()
                        }
                        LabeledContent {
                            Slider(value: $duration, in: 0.5...5.0, step: 0.1)
                                .accessibilityLabel(L10n.text(.scrollDuration))
                                .accessibilityValue(duration.formatted(.number.precision(.fractionLength(1))))
                        } label: {
                            Text("\(L10n.text(.scrollDuration)): \(duration.formatted(.number.precision(.fractionLength(1))))")
                                .monospacedDigit()
                        }
                    }
                }
            }
            .formStyle(.grouped)

            Divider()

            HStack {
                Button(L10n.text(.cancel)) {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Spacer()

                Button(L10n.text(.save)) {
                    var updated = exception
                    if useCustomScrollPhysics {
                        updated.customStep = step
                        updated.customSpeed = speed
                        updated.customDuration = duration
                    } else {
                        updated.customStep = nil
                        updated.customSpeed = nil
                        updated.customDuration = nil
                    }
                    appState.upsertException(updated)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .frame(minWidth: 480, idealWidth: 520, minHeight: 400)
    }
}
