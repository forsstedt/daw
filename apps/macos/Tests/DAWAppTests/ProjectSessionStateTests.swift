import Foundation
import XCTest
@testable import DAWApp

final class ProjectSessionStateTests: XCTestCase {
    func testMarkDirtySetsUnsaved() {
        var state = ProjectSessionState.initial
        state.markDirty()
        XCTAssertTrue(state.isDirty)
        XCTAssertEqual(state.saveStatusText, "Unsaved changes")
    }

    func testMarkSavedStoresURLAndTimestamp() {
        var state = ProjectSessionState.initial
        let url = URL(fileURLWithPath: "/tmp/Test.dawproj")
        let now = Date(timeIntervalSince1970: 1_700_000_000)

        state.markSaved(to: url, at: now)

        XCTAssertFalse(state.isDirty)
        XCTAssertEqual(state.activeProjectURL, url)
        XCTAssertEqual(state.lastSavedAt, now)
    }

    func testMarkLoadedClearsDirty() {
        var state = ProjectSessionState(activeProjectURL: nil, isDirty: true, lastSavedAt: nil)
        let url = URL(fileURLWithPath: "/tmp/Loaded.dawproj")
        state.markLoaded(from: url)

        XCTAssertEqual(state.activeProjectURL, url)
        XCTAssertFalse(state.isDirty)
    }
}
