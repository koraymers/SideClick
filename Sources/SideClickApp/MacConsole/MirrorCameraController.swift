import AppKit
@preconcurrency import AVFoundation
import Combine
import SideClickCore
import SwiftUI

/// Local-only live camera preview controller (Mirror).
/// Strictly Just-in-Time permission request on toggle; zero recording, zero audio, zero network.
@MainActor
public final class MirrorCameraController: ObservableObject {
    @Published public private(set) var isActive: Bool = false
    @Published public private(set) var isStarting: Bool = false
    @Published public private(set) var permissionDenied: Bool = false
    @Published public private(set) var errorMessage: String? = nil

    public let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "com.sideclick.mirror-camera", qos: .userInitiated)
    private var configuredInput: AVCaptureDeviceInput?

    public init() {}

    public func toggle() {
        if isActive || isStarting {
            stop()
            return
        }
        errorMessage = nil
        permissionDenied = false

        let status = AVCaptureDevice.authorizationStatus(for: .video)
        switch status {
        case .authorized:
            startSession()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    if granted {
                        self.startSession()
                    } else {
                        self.permissionDenied = true
                    }
                }
            }
        case .denied, .restricted:
            permissionDenied = true
        @unknown default:
            permissionDenied = true
        }
    }

    public func stop() {
        isStarting = false
        isActive = false
        let sess = session
        sessionQueue.async {
            if sess.isRunning {
                sess.stopRunning()
            }
        }
    }

    public func openCameraPrivacySettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") else { return }
        NSWorkspace.shared.open(url)
    }

    private func startSession() {
        isStarting = true
        let sess = session
        sessionQueue.async { [weak self] in
            let camera = AVCaptureDevice.default(for: .video)
            guard let camera else {
                Task { @MainActor [weak self] in
                    self?.isStarting = false
                    self?.isActive = false
                    self?.errorMessage = MacConsoleStrings.text(.mirrorNoCamera)
                }
                return
            }

            sess.beginConfiguration()
            sess.sessionPreset = .medium
            if sess.inputs.isEmpty {
                do {
                    let input = try AVCaptureDeviceInput(device: camera)
                    if sess.canAddInput(input) {
                        sess.addInput(input)
                    }
                } catch {
                    sess.commitConfiguration()
                    Task { @MainActor [weak self] in
                        self?.isStarting = false
                        self?.isActive = false
                        self?.errorMessage = MacConsoleStrings.text(.mirrorNoCamera)
                    }
                    return
                }
            }
            sess.commitConfiguration()
            sess.startRunning()

            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isStarting = false
                self.isActive = sess.isRunning
                if !sess.isRunning {
                    self.errorMessage = MacConsoleStrings.text(.mirrorNoCamera)
                }
            }
        }
    }
}

/// Hosts `AVCaptureVideoPreviewLayer` cleanly inside SwiftUI (macOS 13+).
struct MirrorPreviewNSView: NSViewRepresentable {
    let session: AVCaptureSession

    func makeNSView(context: Context) -> PreviewHostView {
        let view = PreviewHostView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        if let connection = view.previewLayer.connection, connection.isVideoMirroringSupported {
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = true
        }
        return view
    }

    func updateNSView(_ nsView: PreviewHostView, context: Context) {
        if nsView.previewLayer.session !== session {
            nsView.previewLayer.session = session
        }
        if let connection = nsView.previewLayer.connection, connection.isVideoMirroringSupported {
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = true
        }
    }

    final class PreviewHostView: NSView {
        let previewLayer = AVCaptureVideoPreviewLayer()

        override init(frame frameRect: NSRect) {
            super.init(frame: frameRect)
            wantsLayer = true
            layer = previewLayer
        }

        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        override func layout() {
            super.layout()
            previewLayer.frame = bounds
        }
    }
}
