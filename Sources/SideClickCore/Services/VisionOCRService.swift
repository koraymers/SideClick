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
            let lock = NSLock()
            var process: Process?
            func set(_ p: Process?) { lock.lock(); process = p; lock.unlock() }
            func terminate() {
                lock.lock()
                let p = process
                lock.unlock()
                if let p, p.isRunning { p.terminate() }
            }
        }
        let box = ProcessBox()

        let captured = await withTaskCancellationHandler {
            await Task.detached(priority: .userInitiated) { () -> Bool in
                let proc = Process()
                proc.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
                proc.arguments = ["-i", "-x", tempURL.path]
                box.set(proc)
                if Task.isCancelled {
                    box.set(nil)
                    return false
                }
                do {
                    try proc.run()
                    if Task.isCancelled {
                        box.terminate()
                        proc.waitUntilExit()
                        box.set(nil)
                        return false
                    }
                    proc.waitUntilExit()
                    box.set(nil)
                    return proc.terminationStatus == 0
                } catch {
                    box.set(nil)
                    return false
                }
            }.value
        } onCancel: {
            box.terminate()
        }

        guard captured,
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
