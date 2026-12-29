import Domain
import Phrasebook

/// A row of posters on a title's page, under its buttons: the other
/// films of its collection, or titles like it.
public struct TitleRow: Identifiable, Equatable, Sendable {
    public enum Kind: Hashable, Sendable {
        /// The film's collection, the film itself among them.
        case collection
        /// "More like this".
        case similar
    }

    /// What a poster of a row says across its foot.
    public enum Mark: Equatable, Sendable {
        /// The film whose page this is, among its collection's.
        case thisOne
        /// Whoever is watching saw it to its end.
        case watched
        /// The one that follows the film they finished last (`NextFilm`).
        case next
    }

    public let kind: Kind
    public let heading: String
    public let titles: [Title]

    public var id: Kind { kind }

    public init(kind: Kind, heading: String, titles: [Title]) {
        self.kind = kind
        self.heading = heading
        self.titles = titles
    }
}

/// Which rows a title's page has, from what the server said the title
/// leads to: its collection first, under the collection's own name,
/// then one row of titles like it.
/// A row with nothing in it is not a row.
enum TitleRows {
    static func rows(of related: RelatedTitles, in phrases: any TitlePhrases) -> [TitleRow] {
        var rows: [TitleRow] = []
        if let collection = related.collection, !collection.films.isEmpty {
            rows.append(TitleRow(kind: .collection, heading: collection.name.isEmpty ? phrases.collection : collection.name,
                                 titles: collection.films))
        }
        if !related.similar.isEmpty {
            rows.append(TitleRow(kind: .similar, heading: phrases.moreLikeThis, titles: related.similar))
        }
        return rows
    }
}
