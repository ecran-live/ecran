import Foundation

/// Where the server's records and its lines are on a Mac: under the home of
/// whoever opened the app, where an app's own files belong.
public struct Places: Equatable, Sendable {
    /// What the app is called in a folder's name.
    public static let name = "Ecran Server"

    /// The folder the server keeps its records in (`ECRAN_DATA_DIR`).
    public let records: URL
    /// What the server wrote since it was last started, for its owner.
    public let log: URL
    /// Where the server keeps the image of a newer version that it fetched:
    /// a folder of its records', which the server makes.
    public let updates: URL

    public init(home: URL) {
        records = home.appendingPathComponent("Library/Application Support/\(Self.name)/records", isDirectory: true)
        updates = records.appendingPathComponent("updates", isDirectory: true)
        log = home.appendingPathComponent("Library/Logs/\(Self.name)/server.log", isDirectory: false)
    }

    /// Makes the two folders, each for its owner alone. The server never
    /// makes its records' folder itself: it starts only on one that is there.
    public func make() throws {
        let own: [FileAttributeKey: Any] = [.posixPermissions: 0o700]
        for folder in [records, log.deletingLastPathComponent()] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: own)
        }
    }
}
