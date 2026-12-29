/// The search: its keys, what it found, and what it says with nothing
/// to show.
public protocol SearchPhrases: Sendable {
    /// What can be looked for, over the keys and in the system's field.
    var seriesAndFilms: String { get }
    /// The headings of what was found.
    var series: String { get }
    var films: String { get }

    var searching: String { get }
    var searchForATitle: String { get }
    /// "Type at least 2 letters of its name."
    func typeAtLeast(_ letters: Int) -> String
    /// The same where names are offered to pick.
    func pickOrType(_ letters: Int) -> String
    var didNotWork: String { get }
    /// "Nothing found for “frends”".
    func nothingFound(for query: String) -> String
    var catalogueListsByName: String { get }

    /// On the app's own keys: the long key and the one that empties
    /// the line.
    var space: String { get }
    var clear: String { get }
    /// Read aloud for the key that takes the last letter away.
    var delete: String { get }
    /// Read aloud for the line of what was typed.
    var typed: String { get }
}
