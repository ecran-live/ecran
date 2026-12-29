import Foundation

/// A title's trailer, as something a player can be handed: where the
/// server keeps its file. Printing it never prints that address, which
/// may hold what opens the server.
public struct Trailer: Hashable, Sendable {
    /// The title it is the trailer of.
    public let titleID: String
    public let file: URL

    public init(titleID: String, file: URL) {
        self.titleID = titleID
        self.file = file
    }
}

extension Trailer: CustomStringConvertible, CustomDebugStringConvertible {
    public var description: String { "trailer of \(titleID)" }
    public var debugDescription: String { description }
}
