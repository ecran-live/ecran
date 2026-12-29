import Domain

/// One card of a page of rows (a browse page, the search's results):
/// which row it is in, and which title (a row has a title once). The
/// page names its cards so that it can say which one has the focus, and
/// give it to another.
public struct BrowseCard: Hashable, Sendable {
    public enum Row: Hashable, Sendable {
        /// "Here now": what somebody waited for, and came.
        case arrived
        /// "Continue watching".
        case continuing
        /// The streaming services' tiles: a card is a service's, named
        /// by the service (`Chart.rawValue`) where the others name a title.
        case services
        /// "My List".
        case list
        case shelf(ShelfQuery)
        /// What the search found of one kind.
        case found(Title.Kind)
    }

    public let row: Row
    public let titleID: String

    public init(row: Row, titleID: String) {
        self.row = row
        self.titleID = titleID
    }
}
