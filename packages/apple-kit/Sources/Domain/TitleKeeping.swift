import Foundation

/// A picture of a title's that a server's catalogue has.
public enum TitlePicture: String, Sendable {
    case poster
    /// The wide picture behind a title's page.
    case wide
    /// The title's name as artwork.
    case logo
}

/// What a server's catalogue says: of a title, and where its pictures
/// are; which rows a page has, and the titles of each; and what it finds
/// for what somebody typed. The server asked its own source and keeps a
/// copy, and the app asks its server and nobody else.
///
/// A picture is an address of the server's own, which is no address a
/// system's image view may be handed: it is asked for with the device's
/// credential, as everything of the server's is (`bytes(at:)`).
public protocol TitleKeeping: Sendable {
    /// Everything the catalogue says of a title, in the language these
    /// ways were made for. It throws `NoCatalogue` where the server has
    /// none to ask, and a `Failure` for anything else.
    func detail(of title: Title) async throws -> TitleDetail
    /// The rows of a page, top to bottom, each with what the server says
    /// it is and the server's own word for it (`ShelfQuery.named`). A row
    /// the app has no words for is left out. It throws `NoCatalogue` and
    /// `Failure` as `detail(of:)` does.
    func shelves(of page: ShelfPage) async throws -> [ShelfQuery]
    /// A row's titles, in its order, by the server's word for the row.
    func titles(onShelf id: String) async throws -> [Title]
    /// The series and the films the catalogue finds for what was typed,
    /// the likeliest first. What was typed goes to the server in a
    /// request's body, and is in no address.
    func search(_ words: String) async throws -> SearchResults
    /// Where a picture of a title is asked for; nil for an id that is
    /// none of the catalogue's.
    func picture(_ which: TitlePicture, of id: String) -> URL?
    /// Whether an address is one of this server's pictures.
    func isOwn(_ address: URL) -> Bool
    /// A picture's bytes, asked as the server is asked; nil where the
    /// server has none, or cannot be asked now.
    func bytes(at address: URL) async -> Data?
}

/// The server has no catalogue to ask: its owner gave it no key, or
/// switched it off. A page then says so in one sentence, and a title is
/// drawn by the name and the year the app has, without pictures.
public struct NoCatalogue: Error, Equatable {
    public init() {}
}
