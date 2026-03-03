import Foundation
import XCTest
@testable import DAWApp

final class ProjectFileStoreTests: XCTestCase {
    private func makeTempDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("daw-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    func testSaveCreatesPackageDirectoriesAndProjectJSON() throws {
        let base = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: base) }

        let store = ProjectFileStore(baseDirectory: base)
        let packageURL = store.projectPackageURL(projectName: "My Song")
        let json = "{\"format_version\":1,\"name\":\"My Song\",\"sample_rate\":48000,\"tempo_bpm\":120.0,\"tracks\":[],\"buses\":[],\"routes\":[]}"

        try store.saveProjectJSON(json, to: packageURL)

        XCTAssertTrue(FileManager.default.fileExists(atPath: packageURL.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: packageURL.appendingPathComponent("project.json").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: packageURL.appendingPathComponent("media").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: packageURL.appendingPathComponent("plugins").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: packageURL.appendingPathComponent("cache").path))
    }

    func testLoadReturnsSavedProjectJSON() throws {
        let base = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: base) }

        let store = ProjectFileStore(baseDirectory: base)
        let packageURL = store.projectPackageURL(projectName: "Roundtrip")
        let json = "{\"format_version\":1,\"name\":\"Roundtrip\",\"sample_rate\":48000,\"tempo_bpm\":120.0,\"tracks\":[],\"buses\":[],\"routes\":[]}"

        try store.saveProjectJSON(json, to: packageURL)
        let loaded = try store.loadProjectJSON(from: packageURL)
        XCTAssertEqual(loaded, json)
    }

    func testSaveRejectsNonDawprojExtension() throws {
        let base = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: base) }

        let store = ProjectFileStore(baseDirectory: base)
        let invalidURL = base.appendingPathComponent("InvalidPackage")
        let json = "{}"

        XCTAssertThrowsError(try store.saveProjectJSON(json, to: invalidURL))
    }

    func testMostRecentProjectPackageLookup() throws {
        let base = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: base) }

        let store = ProjectFileStore(baseDirectory: base)
        let first = store.projectPackageURL(projectName: "First")
        let second = store.projectPackageURL(projectName: "Second")

        let jsonA = "{\"format_version\":1,\"name\":\"First\",\"sample_rate\":48000,\"tempo_bpm\":120.0,\"tracks\":[],\"buses\":[],\"routes\":[]}"
        let jsonB = "{\"format_version\":1,\"name\":\"Second\",\"sample_rate\":48000,\"tempo_bpm\":120.0,\"tracks\":[],\"buses\":[],\"routes\":[]}"

        try store.saveProjectJSON(jsonA, to: first)
        Thread.sleep(forTimeInterval: 0.02)
        try store.saveProjectJSON(jsonB, to: second)

        let latest = store.mostRecentProjectPackageURL()
        XCTAssertEqual(latest?.lastPathComponent, second.lastPathComponent)
    }
}
