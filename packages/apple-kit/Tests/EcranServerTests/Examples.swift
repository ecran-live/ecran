import Foundation

/// The contract's example answers, read where they are in the repository:
/// the server's tests are held to the same files.
enum Examples {
    private static let folder = (0..<5).reduce(URL(fileURLWithPath: #filePath)) { path, _ in path.deletingLastPathComponent() }
        .appendingPathComponent("packages/contract/examples")

    /// Every example of a kind, by its file's name.
    static func all(_ kind: String, _ side: String) throws -> [(name: String, data: Data)] {
        let files = try FileManager.default.contentsOfDirectory(at: folder.appendingPathComponent("\(kind)/\(side)"), includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }
        return try files.map { ($0.deletingPathExtension().lastPathComponent, try Data(contentsOf: $0)) }
    }

    static func good(_ kind: String, _ name: String) throws -> Data {
        try Data(contentsOf: folder.appendingPathComponent("\(kind)/good/\(name).json"))
    }
}
