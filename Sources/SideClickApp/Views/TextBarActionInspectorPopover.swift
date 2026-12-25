import SideClickCore
import SwiftUI

/// Sheet for creating or editing Option 1 safe custom actions (5 types, strictly zero shell).
/// Includes optional AI Action Builder & live Run Test.
struct TextBarCustomActionSheet: View {
    @Binding var config: TextBarConfig
    let tokens: SideClickTokens
    let existingAction: TextBarCustomAction?
    let onDismiss: () -> Void

    @State private var name: String = ""
    @State private var icon: String = "wand.and.stars"
    @State private var kind: TextBarCustomActionKind = .aiPrompt
    @State private var previousKind: TextBarCustomActionKind = .aiPrompt
    @State private var payload: String = ""
    @State private var shortcutCombo: KeyCombo? = nil
    @State private var askEachTime: Bool = false
    @State private var showAsCorrections: Bool = false
    @State private var selectedProviderID: String?
    @State private var builderGoal: String = ""
    @State private var testOutput: String?
    @State private var isTesting: Bool = false

    private static let safeSymbols = [
        "wand.and.stars", "sparkles", "link", "curlybraces",
        "command", "text.quote", "checkmark.seal", "bolt", "globe", "square.stack.3d.up"
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(TextBarStrings.text(.customActionTitle))
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(tokens.textPrimary)
                Spacer()
                Button(TextBarStrings.text(.cancelAction), action: onDismiss)
                    .buttonStyle(.plain)
                    .foregroundStyle(tokens.textSecondary)
            }

            // Type picker (exact 5 Option-1 safe types)
            Picker("", selection: $kind) {
                ForEach(TextBarCustomActionKind.allCases) { item in
                    Label(item.localizedTitle(), systemImage: item.iconName).tag(item)
                }
            }
            .labelsHidden()

            HStack(spacing: 10) {
                TextField(TextBarStrings.text(.actionNameLabel), text: $name)
                    .textFieldStyle(.roundedBorder)

                Menu {
                    ForEach(Self.safeSymbols, id: \.self) { sym in
                        Button { icon = sym } label: {
                            Label(sym, systemImage: sym)
                        }
                    }
                } label: {
                    Image(systemName: icon)
                        .frame(width: 28, height: 24)
                }
                .frame(width: 48)
            }

            if kind == .aiPrompt {
                HStack(spacing: 8) {
                    TextField(TextBarStrings.text(.aiBuilderPlaceholder), text: $builderGoal)
                        .textFieldStyle(.roundedBorder)
                    Button(TextBarStrings.text(.aiBuilderGenerate)) {
                        payload = "Perform this task on the selected text and return only the final result:\n\(builderGoal)\n\n{{selected_text}}"
                    }
                    .disabled(builderGoal.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }

            if kind == .pressShortcut {
                VStack(alignment: .leading, spacing: 6) {
                    Text(TextBarStrings.text(.customKindPressShortcut))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(tokens.textSecondary)
                    ShortcutRecorderView(keyCombo: $shortcutCombo)
                }
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    Text(TextBarStrings.text(.actionPayloadLabel))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(tokens.textSecondary)

                    TextEditor(text: $payload)
                        .font(.system(size: 12, design: kind == .javaScript ? .monospaced : .default))
                        .frame(height: 110)
                        .padding(4)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(tokens.surfaceCard)
                        )
                        .overlay {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(tokens.borderSubtle, lineWidth: 1)
                        }
                }
            }

            HStack(spacing: 18) {
                Toggle(TextBarStrings.text(.askEachTimeLabel), isOn: $askEachTime)
                    .toggleStyle(.checkbox)
                Toggle(TextBarStrings.text(.showAsCorrectionsLabel), isOn: $showAsCorrections)
                    .toggleStyle(.checkbox)
            }
            .font(.system(size: 12))

            if let testOutput {
                Text(testOutput)
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(tokens.textSecondary)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(tokens.surfaceControl)
                    )
                    .lineLimit(4)
            }

            Spacer(minLength: 4)

            HStack {
                Button {
                    runQuickTest()
                } label: {
                    Text(isTesting ? TextBarStrings.text(.resultWorking) : TextBarStrings.text(.runTestButton))
                }
                .disabled(
                    isTesting || (kind == .pressShortcut ? shortcutCombo == nil : payload.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                )

                Spacer()

                Button(TextBarStrings.text(.cancelAction), action: onDismiss)
                Button(TextBarStrings.text(.saveActionButton)) {
                    saveAction()
                    onDismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(
                    name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || (kind == .pressShortcut && shortcutCombo == nil)
                )
            }
        }
        .padding(20)
        .frame(width: 480, height: 420)
        .background(tokens.surfaceCanvas)
        .onAppear {
            if let existing = existingAction {
                name = existing.name
                icon = existing.icon
                kind = existing.kind
                previousKind = existing.kind
                payload = existing.payload
                shortcutCombo = existing.shortcutCombo
                askEachTime = existing.askEachTime
                showAsCorrections = existing.showAsCorrections
                selectedProviderID = existing.providerID
            } else {
                previousKind = kind
                payload = defaultPayload(for: kind)
            }
        }
        .onChange(of: kind) { newKind in
            let isEmpty = payload.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            let isPreviousDefault = (payload == defaultPayload(for: previousKind))
            if existingAction == nil && (isEmpty || isPreviousDefault) {
                payload = defaultPayload(for: newKind)
            }
            previousKind = newKind
        }
    }

    private func defaultPayload(for kind: TextBarCustomActionKind) -> String {
        switch kind {
        case .aiPrompt: return "Rewrite clearly and concisely:\n\n{{selected_text}}"
        case .openURL: return "https://www.google.com/search?q={{url_encoded__selected_text}}"
        case .javaScript: return "function run(selected_text) {\n  return selected_text.trim().toUpperCase();\n}"
        case .pressShortcut: return ""
        case .appleShortcut: return "Summarize Text"
        }
    }

    private func runQuickTest() {
        let sample = "hello sideclick text bar"
        switch kind {
        case .javaScript:
            isTesting = true
            let script = payload
            Task {
                let result = await Task.detached(priority: .userInitiated) {
                    TextTransformService.evaluateSandboxedJS(script: script, selectedText: sample, timeoutSeconds: 1.5)
                }.value
                isTesting = false
                switch result {
                case .success(let out): testOutput = out
                case .failure(let err): testOutput = err.localizedDescription
                }
            }
        case .openURL:
            if let url = TextTransformService.resolveURLTemplate(payload, selectedText: sample) {
                testOutput = url.absoluteString
            } else {
                testOutput = "Invalid URL template (use https://)"
            }
        case .aiPrompt:
            testOutput = "Saved prompt preview ready (\(payload.count) chars)."
        case .pressShortcut:
            testOutput = "Shortcut ready."
        case .appleShortcut:
            testOutput = "shortcuts://run-shortcut?name=\(payload)"
        }
    }

    private func saveAction() {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if let existing = existingAction,
           let idx = config.customActions.firstIndex(where: { $0.id == existing.id }) {
            config.customActions[idx].name = cleanName
            config.customActions[idx].icon = icon
            config.customActions[idx].kind = kind
            config.customActions[idx].payload = payload
            config.customActions[idx].shortcutCombo = (kind == .pressShortcut) ? shortcutCombo : nil
            config.customActions[idx].askEachTime = askEachTime
            config.customActions[idx].showAsCorrections = showAsCorrections
            config.customActions[idx].providerID = selectedProviderID
        } else {
            let newAction = TextBarCustomAction(
                name: cleanName,
                icon: icon,
                kind: kind,
                payload: payload,
                askEachTime: askEachTime,
                showAsCorrections: showAsCorrections,
                providerID: selectedProviderID,
                shortcutCombo: (kind == .pressShortcut) ? shortcutCombo : nil
            )
            config.customActions.append(newAction)
            config.order.insert(.action(id: newAction.id), at: 0)
        }
    }
}

/// Keychain-backed BYOK AI Provider manager sheet.
/// API keys are stored strictly in macOS Keychain (`TextBarKeychainStore`) — never in `config.json`.
struct TextBarAIProvidersSheet: View {
    @Binding var config: TextBarConfig
    let tokens: SideClickTokens
    let onDismiss: () -> Void

    @State private var draftKeys: [String: String] = [:]
    @State private var savedFlags: [String: Bool] = [:]
    @State private var newProviderKind: TextBarAIProviderKind = .openAI

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(TextBarStrings.text(.aiProvidersTitle))
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(tokens.textPrimary)
                    Text(TextBarStrings.text(.aiPrivacyFooter))
                        .font(.system(size: 11.5))
                        .foregroundStyle(tokens.textMuted)
                }
                Spacer()
                Button(TextBarStrings.text(.cancelAction), action: onDismiss)
                    .buttonStyle(.plain)
                    .foregroundStyle(tokens.textSecondary)
            }

            ScrollView {
                VStack(spacing: 10) {
                    ForEach($config.aiProviders) { $provider in
                        providerCard(provider: $provider)
                    }
                }
                .padding(.vertical, 4)
            }

            Rectangle().fill(tokens.borderSubtle).frame(height: 1)

            HStack {
                Picker("", selection: $newProviderKind) {
                    ForEach(TextBarAIProviderKind.allCases) { kind in
                        Text(kind.localizedTitle()).tag(kind)
                    }
                }
                .labelsHidden()
                .frame(maxWidth: 200)

                Button(TextBarStrings.text(.addNewAction)) {
                    let added = TextBarAIProviderConfig(kind: newProviderKind, isEnabled: true)
                    config.aiProviders.append(added)
                    if config.defaultAIProviderID == nil {
                        config.defaultAIProviderID = added.id
                    }
                }

                Spacer()
                Button(TextBarStrings.text(.saveActionButton), action: onDismiss)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 520, height: 460)
        .background(tokens.surfaceCanvas)
        .onAppear(perform: refreshKeychainFlags)
    }

    private func providerCard(provider: Binding<TextBarAIProviderConfig>) -> some View {
        let p = provider.wrappedValue
        let isKeySaved = savedFlags[p.id] ?? TextBarKeychainStore.hasKey(providerID: p.id)

        return SCSectionCard(tokens: tokens, padding: 12) {
            HStack(spacing: 8) {
                Toggle("", isOn: provider.isEnabled)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)

                Text(p.kind.localizedTitle())
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(tokens.textPrimary)

                if p.kind.isLocal {
                    SCStatusPill(
                        title: TextBarStrings.text(.localOnlyBadge),
                        color: tokens.statusPositive,
                        textColor: tokens.statusPositiveText,
                        tokens: tokens
                    )
                } else if isKeySaved {
                    SCStatusPill(
                        title: TextBarStrings.text(.aiKeySavedBadge),
                        color: tokens.accent,
                        textColor: tokens.accentText,
                        tokens: tokens
                    )
                }

                Spacer()

                if config.defaultAIProviderID == p.id {
                    Text(TextBarStrings.defaultOptionLabel())
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(tokens.accentText)
                } else {
                    Button(TextBarStrings.defaultOptionLabel()) {
                        config.defaultAIProviderID = p.id
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11))
                    .foregroundStyle(tokens.textSecondary)
                }
            }

            HStack(spacing: 8) {
                TextField(TextBarStrings.text(.aiModelLabel), text: provider.model)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 12))
                if p.kind == .customOpenAI || p.kind == .ollamaLocal {
                    TextField(TextBarStrings.text(.aiBaseURLLabel), text: provider.customBaseURL)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 12))
                }
            }

            if p.kind.requiresAPIKey {
                HStack(spacing: 8) {
                    SecureField(
                        TextBarStrings.text(.aiKeyLabel),
                        text: Binding(
                            get: { draftKeys[p.id] ?? "" },
                            set: { draftKeys[p.id] = $0 }
                        )
                    )
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 12))

                    Button(TextBarStrings.text(.aiSaveKeyButton)) {
                        let value = draftKeys[p.id] ?? ""
                        if TextBarKeychainStore.saveKey(value, providerID: p.id) {
                            draftKeys[p.id] = ""
                            refreshKeychainFlags()
                        }
                    }
                    .disabled((draftKeys[p.id] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    if isKeySaved {
                        Button(TextBarStrings.text(.aiRemoveKeyButton)) {
                            _ = TextBarKeychainStore.deleteKey(providerID: p.id)
                            refreshKeychainFlags()
                        }
                    }
                }
            }
        }
    }

    private func refreshKeychainFlags() {
        var map: [String: Bool] = [:]
        for p in config.aiProviders {
            map[p.id] = TextBarKeychainStore.hasKey(providerID: p.id)
        }
        savedFlags = map
    }
}
