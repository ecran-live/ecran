import Foundation

/// One card on the Apple TV's own home screen, over the app's icon.
/// Everything it says was said by the app, in the language of whoever
/// watched: what draws it asks nobody and writes nothing of its own.
public struct TopShelfCard: Hashable, Sendable {
    /// What a press on it opens the app at: its play, or its title's page.
    public let opens: AppLink
    /// What stands under it while the focus is on it: "Friends · S10 ·
    /// E12 · 20 min left", "JoJo's Bizarre Adventure · New episode · S6
    /// · E13", or a title's name.
    public let line: String
    public let picture: URL?
    /// How much of it has played, 0 to 1, drawn as a line across the
    /// card; nil: no line.
    public let fraction: Double?

    public init(opens: AppLink, line: String, picture: URL? = nil, fraction: Double? = nil) {
        self.opens = opens
        self.line = line
        self.picture = picture
        self.fraction = fraction
    }
}

/// What stands over the app's icon on the Apple TV's home screen: one
/// row, as the app's home page last had it.
public struct TopShelf: Hashable, Sendable {
    public enum Shape: String, Hashable, Sendable {
        /// Wide cards, an episode's own picture: what is being watched.
        case wide
        /// Upright posters: titles nobody began.
        case posters
    }

    /// The row's name, as the app's page says it: "Continue watching".
    public let heading: String
    public let shape: Shape
    public let cards: [TopShelfCard]

    public init(heading: String, shape: Shape, cards: [TopShelfCard]) {
        self.heading = heading
        self.shape = shape
        self.cards = cards
    }

    /// Nothing for the home screen: it shows the app's plain picture.
    public static let nothing = TopShelf(heading: "", shape: .wide, cards: [])

    /// The most cards of each shape: two wide ones fill the screen and
    /// the rest is reached by moving right; five posters do.
    public static let mostWide = 8
    public static let mostPosters = 10
}

/// Where the app leaves the row for the home screen, and where the home
/// screen's extension, which runs apart from the app, reads it.
public protocol TopShelfStore: Sendable {
    /// Nil: nothing was ever left there, or it cannot be read.
    func shelf() -> TopShelf?
    /// Leaves the row; false when it is what was there already, or when
    /// there is nowhere to leave it.
    @discardableResult
    func leave(_ shelf: TopShelf) -> Bool
}
