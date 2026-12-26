import CoreGraphics
import Foundation

public enum CmdTabScreenRecordingStatus: String, Equatable, Sendable {
    case granted
    case notGranted
    case skipped
}

/// Silent, read-only Screen Recording status detection for Cmd+Tab thumbnails and full titles.
/// Never triggers the macOS permission prompt passively.
public enum CmdTabScreenRecordingPermission: Sendable {
    public static func currentStatus(skippedByUser: Bool) -> CmdTabScreenRecordingStatus {
        if hasLiveGrant() {
            return .granted
        }
        return skippedByUser ? .skipped : .notGranted
    }

    /// Detects both launch-time grants and mid-session grants (macOS 15–27) without relaunching.
    public static func hasLiveGrant() -> Bool {
        if otherAppsWindowTitlesVisible() {
            return true
        }
        return CGPreflightScreenCaptureAccess()
    }

    private static func otherAppsWindowTitlesVisible() -> Bool {
        let ownPID = ProcessInfo.processInfo.processIdentifier
        guard let info = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] else {
            return false
        }
        for entry in info {
            guard let ownerPID = entry[kCGWindowOwnerPID as String] as? pid_t,
                  ownerPID != ownPID else { continue }
            guard let layer = entry[kCGWindowLayer as String] as? Int, layer == 0 else { continue }
            if let name = entry[kCGWindowName as String] as? String,
               !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return true
            }
        }
        return false
    }
}
