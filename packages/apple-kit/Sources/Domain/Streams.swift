import Foundation

/// The thing a row plays: a film, or one episode.
public enum Playable: Hashable, Sendable {
    case film(titleID: String)
    case episode(seriesID: String, season: Int, number: Int)

    /// The film's id, or the episode's series': what is kept per title
    /// (which tracks to play) is kept under it.
    public var titleID: String {
        switch self {
        case .film(let titleID): return titleID
        case .episode(let seriesID, _, _): return seriesID
        }
    }
}

/// One row of the server's answer for a playable: a release, and a way
/// the server delivers it.
public struct StreamRow: Identifiable, Hashable, Sendable {
    public enum Delivery: Hashable, Sendable {
        /// The file itself, from the server's own copy of it.
        case ownFile
        /// The file from somewhere else, which the server finds out
        /// when the row is asked for.
        case elsewhere
        /// The same release as a playlist.
        case hls
        /// A URL of a kind this app does not know.
        case other
        /// No URL: the server has no way to deliver it.
        case none
    }

    /// The row's place in the server's order, which is the ranking.
    public let id: Int
    public let delivery: Delivery
    /// The server's label for where the release comes from and how.
    public let source: String
    public let resolution: String?
    public let release: String
    /// The server's remaining lines: counts, sizes, flags.
    public let facts: [String]
    /// May hold what opens the server: never shown, never logged.
    public let url: URL?
    /// The key who answers at that address has to show, as a certificate
    /// carries it; nil where the system's own look at the certificate is
    /// what holds.
    public let heldTo: [UInt8]?
    /// The file the server picked in the release, when it knows: its
    /// name and its size in bytes.
    public let fileName: String?
    public let fileBytes: Int64?
    /// How many the server counted that have it, where it says.
    public let sourceCount: Int?
    /// The server says the release's sound is not the original's. Only
    /// the server's word makes it so: a dubbed release's name is like
    /// any other's.
    public let dubbed: Bool

    public init(id: Int, delivery: Delivery, source: String, resolution: String? = nil,
                release: String, facts: [String] = [], url: URL? = nil, heldTo: [UInt8]? = nil,
                fileName: String? = nil, fileBytes: Int64? = nil, sourceCount: Int? = nil, dubbed: Bool = false) {
        self.id = id
        self.delivery = delivery
        self.source = source
        self.resolution = resolution
        self.release = release
        self.facts = facts
        self.url = url
        self.heldTo = heldTo
        self.fileName = fileName
        self.fileBytes = fileBytes
        self.sourceCount = sourceCount
        self.dubbed = dubbed
    }

    /// The app plays the file itself. An HLS row is a
    /// second delivery of a release that is already listed, and a row
    /// without a URL cannot be fetched.
    public var isOffered: Bool {
        switch delivery {
        case .ownFile, .elsewhere, .other: return true
        case .hls, .none: return false
        }
    }
}
