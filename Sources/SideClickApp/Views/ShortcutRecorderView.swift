import AppKit
import Carbon.HIToolbox
import SideClickCore
import SwiftUI

/// Kullanıcıdan etkileşimli olarak klavyedeki tüm tuşları, F1–F20 fonksiyon tuşlarını ve
/// Mac üst sıra medya/ses/parlaklık tuşlarını (F1–F12) yakalayan + hızlı F1–F12 seçici sunan bileşen.
struct ShortcutRecorderView: View {
    @Binding var keyCombo: KeyCombo?
    var onSystemActionCaptured: ((SystemAction) -> Void)?

    @State private var isRecording = false

    var body: some View {
        HStack(spacing: 8) {
            ShortcutKeyCaptureRepresentable(
                isRecording: $isRecording,
                onCapture: { captured in
                    isRecording = false
                    switch captured {
                    case .keyCombo(let combo):
                        keyCombo = combo
                    case .systemAction(let systemAction):
                        onSystemActionCaptured?(systemAction)
                    }
                }
            )
            .frame(width: 210, height: 32)
            .overlay {
                RoundedRectangle(cornerRadius: 7)
                    .stroke(isRecording ? Color.accentColor : Color.secondary.opacity(0.35), lineWidth: isRecording ? 2 : 1)
            }
            .overlay {
                HStack(spacing: 6) {
                    if isRecording {
                        Circle()
                            .fill(Color.red)
                            .frame(width: 7, height: 7)
                        Text(L10n.text(.recorderPressKeyHint))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else if let combo = keyCombo {
                        Text(combo.displayTitle)
                            .font(.system(.body, design: .rounded).weight(.semibold))
                    } else {
                        Text(L10n.text(.recorderClickToRecord))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                }
                .allowsHitTesting(false)
            }

            // Hızlı F1–F12 ve özel tuş seçici (tek başına Esc veya Fn'siz doğrudan F1–F12 atamak için)
            Menu {
                Section(L10n.text(.recorderQuickFunctionKeys)) {
                    ForEach(KeyCodeLookup.functionKeysF1ToF12, id: \.keyCode) { item in
                        Button(item.label) {
                            isRecording = false
                            let existingMods = keyCombo?.modifiers ?? []
                            keyCombo = KeyCombo(keyCode: item.keyCode, modifiers: existingMods)
                        }
                    }
                }

                Section(L10n.text(.recorderQuickSpecialKeys)) {
                    ForEach(KeyCodeLookup.specialQuickKeys, id: \.keyCode) { item in
                        Button(item.label) {
                            isRecording = false
                            let existingMods = keyCombo?.modifiers ?? []
                            keyCombo = KeyCombo(keyCode: item.keyCode, modifiers: existingMods)
                        }
                    }
                }
            } label: {
                Text(L10n.text(.recorderQuickKeysMenu))
                    .font(.caption.weight(.medium))
            }
            .menuStyle(.borderedButton)
            .fixedSize()

            if keyCombo != nil {
                Button {
                    keyCombo = nil
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help(L10n.text(.recorderClearTooltip))
            }
        }
    }
}

private struct ShortcutKeyCaptureRepresentable: NSViewRepresentable {
    @Binding var isRecording: Bool
    let onCapture: (CapturedShortcut) -> Void

    func makeNSView(context: Context) -> KeyCaptureNSView {
        let view = KeyCaptureNSView()
        view.onRecordingChanged = { active in
            DispatchQueue.main.async {
                isRecording = active
            }
        }
        view.onShortcutCaptured = { captured in
            DispatchQueue.main.async {
                onCapture(captured)
            }
        }
        return view
    }

    func updateNSView(_ nsView: KeyCaptureNSView, context: Context) {
        if !isRecording && nsView.isRecording {
            nsView.stopRecording()
        }
    }
}

private final class KeyCaptureNSView: NSView {
    var onRecordingChanged: ((Bool) -> Void)?
    var onShortcutCaptured: ((CapturedShortcut) -> Void)?
    private(set) var isRecording = false

    private let captureSession = ShortcutCaptureSession()
    nonisolated(unsafe) private var focusObservers: [NSObjectProtocol] = []

    override var acceptsFirstResponder: Bool { true }

    deinit {
        for observer in focusObservers {
            NotificationCenter.default.removeObserver(observer)
        }
        captureSession.stop()
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        if newWindow == nil {
            stopRecording()
        }
        super.viewWillMove(toWindow: newWindow)
    }

    override func mouseDown(with event: NSEvent) {
        if isRecording {
            stopRecording()
        } else {
            startRecording()
        }
    }

    private func installFocusObservers() {
        removeFocusObservers()
        let center = NotificationCenter.default

        let appObserver = center.addObserver(
            forName: NSApplication.didResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.stopRecording()
            }
        }
        focusObservers.append(appObserver)

        if let targetWindow = window {
            for name in [
                NSWindow.didResignKeyNotification,
                NSWindow.willCloseNotification,
                NSWindow.willMiniaturizeNotification
            ] {
                let observer = center.addObserver(
                    forName: name,
                    object: targetWindow,
                    queue: .main
                ) { [weak self] _ in
                    Task { @MainActor [weak self] in
                        self?.stopRecording()
                    }
                }
                focusObservers.append(observer)
            }
        }
    }

    private func removeFocusObservers() {
        let center = NotificationCenter.default
        for observer in focusObservers {
            center.removeObserver(observer)
        }
        focusObservers.removeAll()
    }

    func startRecording() {
        isRecording = true
        window?.makeFirstResponder(self)
        onRecordingChanged?(true)
        installFocusObservers()

        captureSession.onCaptured = { [weak self] captured in
            Task { @MainActor [weak self] in
                guard let self, self.isRecording else { return }
                self.removeFocusObservers()
                self.isRecording = false
                self.onRecordingChanged?(false)
                self.onShortcutCaptured?(captured)
            }
        }

        captureSession.onCancelled = { [weak self] in
            Task { @MainActor [weak self] in
                self?.stopRecording()
            }
        }

        _ = captureSession.start()
    }

    func stopRecording() {
        removeFocusObservers()
        captureSession.stop()
        if isRecording {
            isRecording = false
            onRecordingChanged?(false)
        }
    }

    override func resignFirstResponder() -> Bool {
        if isRecording {
            stopRecording()
        }
        return super.resignFirstResponder()
    }

    override func keyDown(with event: NSEvent) {
        guard isRecording else {
            super.keyDown(with: event)
            return
        }

        let keyCode = event.keyCode
        let modifiers = ModifierFlags(nsEventFlags: event.modifierFlags)

        if Int(keyCode) == kVK_Escape && modifiers.isEmpty {
            stopRecording()
            return
        }

        if KeyCodeLookup.isModifierKeyCode(keyCode) {
            return
        }

        captureSession.stop()
        isRecording = false
        onRecordingChanged?(false)

        if let special = ShortcutCaptureSession.mapSpecialVirtualKey(keyCode: keyCode, modifiers: modifiers) {
            onShortcutCaptured?(.systemAction(special))
        } else {
            onShortcutCaptured?(.keyCombo(KeyCombo(keyCode: keyCode, modifiers: modifiers)))
        }
    }
}
