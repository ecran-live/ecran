/// The page of the whole list. Its heading is the browse page's row's
/// (`BrowsePhrases.myList`, `list(of:)`).
public protocol MyListPhrases: Sendable {
    var nothingOnTheList: String { get }
    var howToAdd: String { get }
    var removeFromMyList: String { get }

    /// The line of choices over the posters.
    var newestFirst: String { get }
    var aToZ: String { get }
    var all: String { get }
    var series: String { get }
    var films: String { get }
    /// Read aloud: "Order: A to Z", "Show: Films".
    func order(_ label: String) -> String
    func show(_ label: String) -> String

    /// Under the heading: "Nothing is on it yet.", "8 series",
    /// "1 film", "12 titles: 8 series, 4 films".
    var nothingYet: String { get }
    func series(_ count: Int) -> String
    func films(_ count: Int) -> String
    func titles(_ count: Int, _ parts: [String]) -> String
}
