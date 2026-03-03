import Foundation

enum AppReducer {
    static func reduce(state: inout AppState, action: AppAction) {
        switch action {
        case .play:
            state.transportMode = .playing
        case .stop:
            state.transportMode = .stopped
        case let .setProjectName(name):
            state.projectName = name
        case let .transportTick(position):
            state.samplePosition = position
        case let .transportSynced(samplePosition, playing):
            state.samplePosition = samplePosition
            state.transportMode = playing ? .playing : .stopped
        }
    }
}
