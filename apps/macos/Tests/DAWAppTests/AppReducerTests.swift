import XCTest
@testable import DAWApp

final class AppReducerTests: XCTestCase {
    func testPlayAndStopTransitions() {
        var state = AppState.initial

        AppReducer.reduce(state: &state, action: .play)
        XCTAssertEqual(state.transportMode, .playing)

        AppReducer.reduce(state: &state, action: .stop)
        XCTAssertEqual(state.transportMode, .stopped)
    }

    func testTransportTickUpdatesSamplePosition() {
        var state = AppState.initial
        AppReducer.reduce(state: &state, action: .transportTick(2048))
        XCTAssertEqual(state.samplePosition, 2048)
    }

    func testTransportSyncedUpdatesPositionAndMode() {
        var state = AppState.initial
        AppReducer.reduce(state: &state, action: .transportSynced(samplePosition: 4096, playing: true))
        XCTAssertEqual(state.samplePosition, 4096)
        XCTAssertEqual(state.transportMode, .playing)
    }
}
