import Foundation

@MainActor
final class AppSession: ObservableObject {
    struct PendingProject {
        let name: String
        let json: String
        let url: URL?
    }

    @Published private(set) var pendingProject: PendingProject?

    func queueProject(_ project: PendingProject) {
        pendingProject = project
    }

    func consumePendingProject() -> PendingProject? {
        let value = pendingProject
        pendingProject = nil
        return value
    }
}
