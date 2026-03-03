import Foundation

enum TransportMode: Equatable {
    case stopped
    case playing
}

struct AppState: Equatable {
    var projectName: String
    var transportMode: TransportMode
    var samplePosition: UInt64

    static let initial = AppState(projectName: "Untitled", transportMode: .stopped, samplePosition: 0)
}
