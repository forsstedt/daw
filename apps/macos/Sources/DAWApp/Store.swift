import Foundation

@MainActor
final class Store: ObservableObject {
    @Published private(set) var state: AppState

    init(initial: AppState = .initial) {
        self.state = initial
    }

    func send(_ action: AppAction) {
        AppReducer.reduce(state: &state, action: action)
    }
}
