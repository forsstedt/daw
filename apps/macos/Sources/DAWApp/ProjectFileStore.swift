import Foundation

enum ProjectFileStoreError: Error, LocalizedError {
    case unsupportedProjectURL(URL)
    case missingProjectJSON(URL)

    var errorDescription: String? {
        switch self {
        case let .unsupportedProjectURL(url):
            return "Expected .dawproj package URL, got: \(url.path)"
        case let .missingProjectJSON(url):
            return "Missing project.json in package: \(url.path)"
        }
    }
}

struct ProjectFileStore {
    private let fileManager: FileManager
    private let baseDirectory: URL

    init(fileManager: FileManager = .default, baseDirectory: URL? = nil) {
        self.fileManager = fileManager
        if let baseDirectory {
            self.baseDirectory = baseDirectory
        } else {
            let docs = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Documents")
            self.baseDirectory = docs.appendingPathComponent("DAWProjects", isDirectory: true)
        }
    }

    func projectPackageURL(projectName: String) -> URL {
        let safeName = sanitizeProjectName(projectName)
        return baseDirectory
            .appendingPathComponent(safeName, isDirectory: true)
            .appendingPathExtension("dawproj")
    }

    func existingProjectPackageURL(projectName: String) -> URL? {
        let candidate = projectPackageURL(projectName: projectName)
        return fileManager.fileExists(atPath: candidate.path) ? candidate : nil
    }

    func mostRecentProjectPackageURL() -> URL? {
        guard let entries = try? fileManager.contentsOfDirectory(
            at: baseDirectory,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            return nil
        }

        let projects = entries.filter { $0.pathExtension == "dawproj" }
        return projects.max { lhs, rhs in
            let lhsDate = (try? lhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            let rhsDate = (try? rhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return lhsDate < rhsDate
        }
    }

    func saveProjectJSON(_ json: String, to packageURL: URL) throws {
        try validateProjectPackageURL(packageURL)
        try ensureProjectPackageDirectories(at: packageURL)

        let projectFile = packageURL.appendingPathComponent("project.json")
        let data = Data(json.utf8)
        try data.write(to: projectFile, options: [.atomic])
    }

    func loadProjectJSON(from packageURL: URL) throws -> String {
        try validateProjectPackageURL(packageURL)
        let projectFile = packageURL.appendingPathComponent("project.json")
        guard fileManager.fileExists(atPath: projectFile.path) else {
            throw ProjectFileStoreError.missingProjectJSON(packageURL)
        }

        let data = try Data(contentsOf: projectFile)
        return String(decoding: data, as: UTF8.self)
    }

    private func validateProjectPackageURL(_ url: URL) throws {
        guard url.pathExtension == "dawproj" else {
            throw ProjectFileStoreError.unsupportedProjectURL(url)
        }
    }

    private func ensureProjectPackageDirectories(at packageURL: URL) throws {
        try fileManager.createDirectory(at: baseDirectory, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: packageURL, withIntermediateDirectories: true)

        try fileManager.createDirectory(
            at: packageURL.appendingPathComponent("media", isDirectory: true),
            withIntermediateDirectories: true
        )
        try fileManager.createDirectory(
            at: packageURL.appendingPathComponent("plugins", isDirectory: true),
            withIntermediateDirectories: true
        )
        try fileManager.createDirectory(
            at: packageURL.appendingPathComponent("cache", isDirectory: true),
            withIntermediateDirectories: true
        )
    }

    private func sanitizeProjectName(_ name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let fallback = trimmed.isEmpty ? "Untitled" : trimmed

        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_ "))
        let unicodeScalars = fallback.unicodeScalars.map { scalar -> Character in
            allowed.contains(scalar) ? Character(scalar) : "_"
        }
        let sanitized = String(unicodeScalars)
            .replacingOccurrences(of: "  ", with: " ")
            .trimmingCharacters(in: .whitespaces)

        return sanitized.isEmpty ? "Untitled" : sanitized
    }
}
