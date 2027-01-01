import Combine
import Foundation

package enum UpdateMode: Equatable, Sendable {
    case homebrew, notifyOnly, inApp
}

package enum UpdateTrigger: Sendable {
    case launch, manual
}

package enum UpdateNotice: Equatable, Sendable {
    case homebrew
    case available(GitHubReleaseInfo)
    case current
    case failed(String)
}

/// A check includes any interactive session. A nil notice means the backend handled its own UI.
@MainActor
package protocol UpdateBackend: AnyObject {
    func check(_ trigger: UpdateTrigger, completion: @escaping @MainActor (UpdateNotice?) -> Void)
    func detach()
}

/// One coordinator for the lifetime of the app, independent of SwiftUI window recreation.
@MainActor
package final class UpdateCoordinator: ObservableObject {
    package typealias Factory = @MainActor () -> any UpdateBackend
    private static let consentKey = "SideClick.inAppUpdatesEnabled"

    @Published package private(set) var mode: UpdateMode
    @Published package private(set) var isChecking = false
    package var onNotice: ((UpdateNotice) -> Void)?
    package var supportsInApp: Bool { mode != .homebrew && makeInApp != nil }

    private let defaults: UserDefaults
    private let makeNotification: Factory
    private let makeInApp: Factory?
    private var backend: (any UpdateBackend)?
    private var launchTask: Task<Void, Never>?
    private var requestID: UUID?
    private var started = false
    private var terminated = false

    package init(
        channel: UpdateDistributionChannel,
        defaults: UserDefaults,
        makeNotification: @escaping Factory,
        makeInApp: Factory?
    ) {
        self.defaults = defaults
        self.makeNotification = makeNotification
        self.makeInApp = makeInApp
        if channel == .homebrew {
            mode = .homebrew
        } else {
            mode = makeInApp != nil && defaults.bool(forKey: Self.consentKey) ? .inApp : .notifyOnly
        }
    }

    package func start(checkOnLaunch: Bool, after delay: Duration = .milliseconds(1500)) {
        guard !started, !terminated else { return }
        started = true
        guard mode != .homebrew, checkOnLaunch else { return }
        launchTask = Task { [weak self] in
            do { try await Task.sleep(for: delay) } catch { return }
            self?.launchDue()
        }
    }

    func launchDue() {
        guard launchTask != nil else { return }
        cancelPendingLaunch()
        check(.launch)
    }

    package func cancelPendingLaunch() {
        launchTask?.cancel()
        launchTask = nil
    }

    package func checkManually() {
        cancelPendingLaunch()
        check(.manual)
    }

    package func setInAppEnabled(_ enabled: Bool) {
        guard started, !terminated, !isChecking, supportsInApp else { return }
        defaults.set(enabled, forKey: Self.consentKey)
        selectMode(enabled ? .inApp : .notifyOnly)
    }

    package func resetConsent() {
        guard started, !terminated else { return }
        defaults.removeObject(forKey: Self.consentKey)
        // Let an interactive session finish before changing backend.
        if !isChecking && mode == .inApp { selectMode(.notifyOnly) }
    }

    private func selectMode(_ next: UpdateMode) {
        guard mode != next else { return }
        backend?.detach()
        backend = nil
        mode = next
    }

    private func check(_ trigger: UpdateTrigger) {
        guard started, !terminated, requestID == nil else { return }
        let factory: Factory
        switch mode {
        case .homebrew:
            if trigger == .manual { onNotice?(.homebrew) }
            return
        case .notifyOnly:
            factory = makeNotification
        case .inApp:
            guard let makeInApp else { return }
            factory = makeInApp
        }

        let id = UUID()
        requestID = id
        isChecking = true
        let service = backend ?? factory()
        backend = service
        service.check(trigger) { [weak self] notice in
            guard let self, self.requestID == id else { return }
            self.requestID = nil
            self.isChecking = false
            if self.mode == .inApp && !self.defaults.bool(forKey: Self.consentKey) {
                self.selectMode(.notifyOnly)
            }
            guard let notice else { return }
            if trigger == .launch {
                guard case .available = notice else { return }
            }
            self.onNotice?(notice)
        }
    }

    /// Called only for confirmed AppKit termination, including updater-requested quits.
    package func prepareForTermination(cleanup: () -> Void) {
        guard !terminated else { return }
        terminated = true
        requestID = nil
        cancelPendingLaunch()
        onNotice = nil
        backend?.detach()
        isChecking = false
        cleanup()
    }
}
