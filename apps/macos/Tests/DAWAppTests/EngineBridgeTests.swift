import XCTest
@testable import DAWApp

final class EngineBridgeTests: XCTestCase {
    func testBridgeLoadsOrFallsBackDeterministically() {
        let bridge = EngineBridge()
        XCTAssertTrue(bridge.send(.stop))
    }

    func testPlayTickProducesTransportUpdateJSON() {
        let bridge = EngineBridge()
        XCTAssertTrue(bridge.send(.play))
        bridge.processControl()
        bridge.tick(samples: 128)

        let event = bridge.popEvent()
        XCTAssertNotNil(event)
        switch event! {
        case let .transportUpdate(samplePosition, playing):
            XCTAssertEqual(samplePosition, 128)
            XCTAssertTrue(playing)
        default:
            XCTFail("Unexpected event")
        }
    }

    func testReloadKeepsBridgeOperational() {
        let bridge = EngineBridge()
        XCTAssertTrue(bridge.reload())
        XCTAssertTrue(bridge.send(.play))
        bridge.processControl()
        bridge.tick(samples: 64)
        let event = bridge.popEvent()
        XCTAssertNotNil(event)
    }

    func testSetTempoCommandCanBeSent() {
        let bridge = EngineBridge()
        XCTAssertTrue(bridge.send(.setTempo(128.0)))
    }

    func testProjectImportExportRoundtrip() {
        let bridge = EngineBridge()
        let json = """
        {
          "format_version": 1,
          "name": "Swift Bridge Project",
          "sample_rate": 48000,
          "tempo_bpm": 120.0,
          "tracks": [],
          "buses": [],
          "routes": []
        }
        """
        XCTAssertTrue(bridge.importProject(json: json))
        let exported = bridge.exportProjectJSON()
        XCTAssertNotNil(exported)
        XCTAssertTrue(exported!.contains("Swift Bridge Project"))
    }

    func testTrackAndClipMutationCommandsCanBeSent() {
        let bridge = EngineBridge()
        XCTAssertTrue(bridge.importProject(json: """
        {
          "format_version": 1,
          "name": "Arrange",
          "sample_rate": 48000,
          "tempo_bpm": 120.0,
          "tracks": [],
          "buses": [],
          "routes": []
        }
        """))

        XCTAssertTrue(bridge.send(.createTrack(trackID: "track-1", name: "Audio 1", kind: .audio)))
        XCTAssertTrue(bridge.send(.insertClip(
            trackID: "track-1",
            clip: EngineClipPayload(
                id: "clip-1",
                kind: .audio,
                startSamples: 0,
                durationSamples: 48_000,
                source: "media/a.wav"
            )
        )))
    }
}
