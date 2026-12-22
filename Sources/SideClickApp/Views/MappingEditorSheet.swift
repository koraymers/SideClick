import Carbon.HIToolbox
import SideClickCore
import SwiftUI

private enum ActionKind: String, CaseIterable, Identifiable {
    case systemAction
    case keyCombo
    case disabled

    var id: String { rawValue }

    var title: String {
        switch self {
        case .systemAction: return L10n.text(.editorKindPredefined)
        case .keyCombo: return L10n.text(.editorKindKeyCombo)
        case .disabled: return L10n.text(.editorKindDisable)
        }
    }
}

struct MappingEditorSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dismiss) private var dismiss

    private var tokens: SideClickTokens {
        SideClickTokens.resolve(theme: appState.config.theme, colorScheme: colorScheme, contrast: contrast)
    }

    let existingMapping: ButtonMapping?

    @State private var buttonNumber: Int
    @State private var actionKind: ActionKind
    @State private var keyCombo: KeyCombo?
    @State private var systemAction: SystemAction
    @State private var note: String
    @State private var isEnabled: Bool
    @State private var showConflictReplaceConfirm: Bool = false
    @State private var mediaKeyCaptureNotice: String?

    init(existingMapping: ButtonMapping?, initialButtonNumber: Int = 3) {
        self.existingMapping = existingMapping

        if let mapping = existingMapping {
            _buttonNumber = State(initialValue: mapping.trigger.buttonNumber)
            _note = State(initialValue: mapping.note)
            _isEnabled = State(initialValue: mapping.isEnabled)

            switch mapping.action {
            case .keyCombo(let combo):
                _actionKind = State(initialValue: .keyCombo)
                _keyCombo = State(initialValue: combo)
                _systemAction = State(initialValue: .navigateBack)
            case .systemAction(let sys):
                _actionKind = State(initialValue: .systemAction)
                _keyCombo = State(initialValue: nil)
                _systemAction = State(initialValue: sys)
            case .disabled:
                _actionKind = State(initialValue: .disabled)
                _keyCombo = State(initialValue: nil)
                _systemAction = State(initialValue: .navigateBack)
            }
        } else {
            let safeButton = MouseButtonLabel.isRemappable(initialButtonNumber) ? initialButtonNumber : 3
            _buttonNumber = State(initialValue: safeButton)
            _actionKind = State(initialValue: .systemAction)
            _keyCombo = State(initialValue: KeyCombo(keyCode: UInt16(kVK_ANSI_C), modifiers: [.command]))
            _systemAction = State(initialValue: .navigateBack)
            _note = State(initialValue: "")
            _isEnabled = State(initialValue: true)
        }
    }

    /// Editörde yardımcı tuş seçimi sunulmaz; mevcut bir kuralı düzenlerken (ör. hazır şablondaki ⌘+Orta Tık)
    /// kuralın orijinal yardımcı tuşları korunur, yeni kurallar yardımcı tuşsuz oluşturulur.
    private var currentTrigger: MouseTrigger {
        let preservedModifiers = (existingMapping?.trigger.buttonNumber == buttonNumber)
            ? (existingMapping?.trigger.modifiers ?? [])
            : []
        return MouseTrigger(buttonNumber: buttonNumber, modifiers: preservedModifiers)
    }

    private var conflictingActionTitle: String? {
        guard isEnabled else { return nil }
        return appState.conflictingActionTitle(for: currentTrigger, excluding: existingMapping?.id)
    }

    private var hasConflict: Bool {
        conflictingActionTitle != nil
    }

    private var canSave: Bool {
        guard MouseButtonLabel.isRemappable(buttonNumber) else { return false }
        if actionKind == .keyCombo && keyCombo == nil {
            return false
        }
        return true
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(existingMapping == nil ? L10n.text(.editorTitleNew) : L10n.text(.editorTitleEdit))
                    .font(.title3.weight(.semibold))
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)

            Divider()

            Form {
                Section(L10n.text(.editorSectionTrigger)) {
                    HStack(spacing: 12) {
                        Picker(L10n.text(.editorMouseButton), selection: $buttonNumber) {
                            let detected = (appState.combinedDetectedButtons ?? [])
                                .union(appState.sessionDiscoveredButtons)
                                .filter { MouseButtonLabel.isRemappable($0) }
                                .sorted()
                            if !detected.isEmpty {
                                Section(L10n.text(.editorDetectedButtonsSection)) {
                                    ForEach(detected, id: \.self) { num in
                                        Text("\(MouseButtonLabel.title(for: num)) [\(MouseButtonLabel.shortBadge(for: num))]")
                                            .tag(num)
                                    }
                                }
                                let others = (2...31).filter { !detected.contains($0) }
                                if !others.isEmpty {
                                    Section(L10n.text(.editorOtherButtonsSection)) {
                                        ForEach(others, id: \.self) { num in
                                            Text("\(MouseButtonLabel.title(for: num)) [\(MouseButtonLabel.shortBadge(for: num))]")
                                                .tag(num)
                                        }
                                    }
                                }
                            } else {
                                ForEach(2...31, id: \.self) { num in
                                    Text("\(MouseButtonLabel.title(for: num)) [\(MouseButtonLabel.shortBadge(for: num))]")
                                        .tag(num)
                                }
                            }
                        }

                        Button {
                            if appState.isCapturingButton {
                                appState.stopButtonCapture()
                            } else {
                                appState.startButtonCapture()
                            }
                        } label: {
                            if appState.isCapturingButton {
                                Label(L10n.text(.editorListeningPressButton), systemImage: "dot.radiowaves.left.and.right")
                            } else {
                                Label(L10n.text(.editorDetectButton), systemImage: "computermouse")
                            }
                        }
                        .disabled(!appState.permissionStatus.minimumGranted)
                    }

                    if appState.isCapturingButton {
                        Text(L10n.text(.editorDetectHint))
                            .font(.caption)
                            .foregroundStyle(tokens.accent)
                    }

                    if let conflictTitle = conflictingActionTitle {
                        Label("\(L10n.text(.editorConflictWarning)) (\(conflictTitle))", systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(tokens.statusWarning)
                    }
                }

                Section(L10n.text(.editorSectionAction)) {
                    Picker(L10n.text(.editorActionKind), selection: $actionKind) {
                        ForEach(ActionKind.allCases) { kind in
                            Text(kind.title).tag(kind)
                        }
                    }
                    .pickerStyle(.segmented)

                    switch actionKind {
                    case .keyCombo:
                        LabeledContent(L10n.text(.editorKeyboardShortcut)) {
                            ShortcutRecorderView(keyCombo: $keyCombo) { capturedSystemAction in
                                systemAction = capturedSystemAction
                                actionKind = .systemAction
                                mediaKeyCaptureNotice = L10n.mediaKeyCaptured(capturedSystemAction.title)
                            }
                        }
                        Text(L10n.text(.editorMediaKeyHint))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    case .systemAction:
                        Picker(L10n.text(.editorPredefinedFunction), selection: $systemAction) {
                            ForEach(SystemAction.groupedByCategory, id: \.category) { group in
                                Section(group.category) {
                                    ForEach(group.actions) { action in
                                        Text(action.title).tag(action)
                                    }
                                }
                            }
                        }
                        if let notice = mediaKeyCaptureNotice {
                            Label(notice, systemImage: "checkmark.circle.fill")
                                .font(.caption)
                                .foregroundStyle(tokens.statusPositive)
                        }
                    case .disabled:
                        Text(L10n.text(.editorDisableDescription))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Section(L10n.text(.editorSectionDetails)) {
                    TextField(L10n.text(.editorNotePlaceholder), text: $note)
                    Toggle(L10n.text(.editorMappingEnabled), isOn: $isEnabled)
                }
            }
            .formStyle(.grouped)

            Divider()

            HStack {
                Button(L10n.text(.cancel)) {
                    appState.stopButtonCapture()
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Spacer()

                Button(existingMapping == nil ? L10n.text(.add) : L10n.text(.save)) {
                    if hasConflict {
                        showConflictReplaceConfirm = true
                    } else {
                        saveAndDismiss(replaceConflicts: false)
                    }
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(!canSave)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .frame(minWidth: 520, idealWidth: 560, minHeight: 460, idealHeight: 500)
        .confirmationDialog(
            L10n.text(.editorConflictWarning),
            isPresented: $showConflictReplaceConfirm,
            titleVisibility: .visible
        ) {
            Button(L10n.text(.editorReplaceConflictingShortcut), role: .destructive) {
                saveAndDismiss(replaceConflicts: true)
            }
            Button(L10n.text(.cancel), role: .cancel) {}
        } message: {
            if let conflictTitle = conflictingActionTitle {
                Text("\(currentTrigger.displayTitle): \(conflictTitle) — \(L10n.text(.editorReplaceConflictingShortcut))?")
            }
        }
        .onChange(of: appState.capturedTrigger) { newTrigger in
            guard let trigger = newTrigger else { return }
            buttonNumber = trigger.buttonNumber
        }
        .onDisappear {
            appState.stopButtonCapture()
        }
    }

    private func saveAndDismiss(replaceConflicts: Bool) {
        let action: ShortcutAction
        switch actionKind {
        case .keyCombo:
            guard let keyCombo else { return }
            action = .keyCombo(keyCombo)
        case .systemAction:
            action = .systemAction(systemAction)
        case .disabled:
            action = .disabled
        }

        let mapping = ButtonMapping(
            id: existingMapping?.id ?? UUID(),
            trigger: currentTrigger,
            action: action,
            isEnabled: isEnabled,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines)
        )

        appState.upsertMapping(mapping, replaceConflicts: replaceConflicts)
        appState.stopButtonCapture()
        dismiss()
    }
}
