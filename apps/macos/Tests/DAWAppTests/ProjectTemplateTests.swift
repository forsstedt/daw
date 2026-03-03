import Foundation
import XCTest
@testable import DAWApp

final class ProjectTemplateTests: XCTestCase {
    func testTemplateProducesValidProjectJSON() throws {
        let template = ProjectTemplate(name: "My Project", sampleRate: 48_000, tempoBpm: 123.5)
        let json = template.makeProjectJSON()

        let data = try XCTUnwrap(json.data(using: .utf8))
        let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any]

        XCTAssertEqual(obj?["format_version"] as? Int, 1)
        XCTAssertEqual(obj?["name"] as? String, "My Project")
        XCTAssertEqual(obj?["sample_rate"] as? Int, 48_000)
        XCTAssertEqual(obj?["tempo_bpm"] as? Double, 123.5)
    }

    func testEmptyNameFallsBackToUntitled() throws {
        let template = ProjectTemplate(name: "", sampleRate: 44_100, tempoBpm: 120)
        let json = template.makeProjectJSON()

        let data = try XCTUnwrap(json.data(using: .utf8))
        let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any]

        XCTAssertEqual(obj?["name"] as? String, "Untitled")
    }
}
