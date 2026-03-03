import Foundation

enum AppAction: Equatable {
    case play
    case stop
    case setProjectName(String)
    case transportTick(UInt64)
    case transportSynced(samplePosition: UInt64, playing: Bool)
}
