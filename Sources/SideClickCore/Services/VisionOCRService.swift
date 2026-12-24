import AppKit
import Foundation
import Vision

/// On-device Apple Vision OCR service. Captures an interactive region via `/usr/sbin/screencapture -i`
/// into a unique temporary file deleted immediately after reading (zero Screen Recording plist key).
public enum VisionOCRService: Sendable {
    public static func recognizeText(in cgImage: CGImage) async -> String {
        await withCheckedContinuation { continuation in
            final class OnceResume: @unchecked Sendable {
                private let lock = NSLock()
                private var didResume = false
                private let continuation: CheckedContinuation<String, Never>
                init(_ c: CheckedContinuation<String, Never>) { self.continuation = c }
                func resume(_ value: String) {
                    lock.lock()
                    guard !didResume else { lock.unlock(); return }
                    didResume = true
                    lock.unlock()
                    continuation.resume(returning: value)
                }
            }
            let once = OnceResume(continuation)
            let request = VNRecognizeTextRequest { req, _ in
                let lines = (req.results as? [VNRecognizedTextObservation])?
                    .compactMap { $0.topCandidates(1).first?.string } ?? []
                once.resume(lines.joined(separator: "\n"))
            }
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            do {
                try handler.perform([request])
            } catch {
                once.resume("")
            }
        }
    }

    public static func captureInteractiveRegionAndRecognize() async -> String? {
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("sideclick-ocr-\(UUID().uuidString).png")
        defer {
            try? FileManager.default.removeItem(at: tempURL)
        }

        final class ProcessBox: @unchecked Sendable {
            private let lock = NSLock()
            private var process: Process?
            private var isCancelled = false

            /// Atomically stores `p` only if cancellation has not already occurred.
            func attach(_ p: Process) -> Bool {
                lock.lock()
                defer { lock.unlock() }
                guard !isCancelled else { return false }
                process = p
                return true
            }

            func clear() {
                lock.lock()
                process = nil
                lock.unlock()
            }

            func cancel() {
                lock.lock()
                isCancelled = true
                let p = process
                lock.unlock()
                if let p, p.isRunning { p.terminate() }
            }

            func checkCancelledAfterRun() -> Bool {
                lock.lock()
                let cancelled = isCancelled
                let p = process
                lock.unlock()
                if cancelled, let p, p.isRunning {
                    p.terminate()
                }
                return cancelled
            }

            var cancelled: Bool {
                lock.lock()
                defer { lock.unlock() }
                return isCancelled
            }
        }
        let box = ProcessBox()

        let captured = await withTaskCancellationHandler {
            await Task.detached(priority: .userInitiated) { () -> Bool in
                let proc = Process()
                proc.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
                proc.arguments = ["-i", "-x", tempURL.path]
                guard box.attach(proc) else {
                    return false
                }
                do {
                    try proc.run()
                    if box.checkCancelledAfterRun() {
                        proc.waitUntilExit()
                        box.clear()
                        return false
                    }
                    proc.waitUntilExit()
                    let wasCancelled = box.cancelled
                    box.clear()
                    return !wasCancelled && proc.terminationStatus == 0
                } catch {
                    box.clear()
                    return false
                }
            }.value
        } onCancel: {
            box.cancel()
        }

        guard captured,
              !box.cancelled,
              !Task.isCancelled,
              let values = try? tempURL.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey]),
              values.isRegularFile == true,
              values.isSymbolicLink != true,
              let image = NSImage(contentsOf: tempURL),
              let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return nil
        }

        let text = await recognizeText(in: cgImage)
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
