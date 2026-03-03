import Foundation

struct ProjectSessionState: Equatable {
    var activeProjectURL: URL?
    var isDirty: Bool
    var lastSavedAt: Date?

    static let initial = ProjectSessionState(activeProjectURL: nil, isDirty: false, lastSavedAt: nil)

    mutating func markDirty() {
        isDirty = true
    }

    mutating func markSaved(to url: URL, at date: Date = Date()) {
        activeProjectURL = url
        isDirty = false
        lastSavedAt = date
    }

    mutating func markLoaded(from url: URL) {
        activeProjectURL = url
        isDirty = false
    }

    var saveStatusText: String {
        if isDirty {
            return "Unsaved changes"
        }
        guard let lastSavedAt else {
            return "Not saved yet"
        }
        return "Saved \(lastSavedAt.formatted(date: .abbreviated, time: .standard))"
    }
}
