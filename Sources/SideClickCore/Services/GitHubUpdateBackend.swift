import Foundation

@MainActor
package final class GitHubUpdateBackend: UpdateBackend {
    private let version: String
    private let session: URLSession?
    private var task: Task<Void, Never>?

    package init(version: String, session: URLSession? = nil) {
        self.version = version
        self.session = session
    }

    package func check(_ trigger: UpdateTrigger, completion: @escaping @MainActor (UpdateNotice?) -> Void) {
        task = Task { [version, session] in
            let result = await UpdateChecker.checkLatestRelease(currentVersion: version, session: session)
            guard !Task.isCancelled else { return }
            switch result {
            case .updateAvailable(let info): completion(.available(info))
            case .upToDate: completion(.current)
            case .failed(let message): completion(.failed(message))
            }
        }
    }

    package func detach() {
        task?.cancel()
        task = nil
    }
}
