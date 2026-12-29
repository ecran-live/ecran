import Domain

/// A row of a browse page, by what is in it: its heading is the
/// phrasebook's to word.
public enum ShelfHeading: Hashable, Sendable {
    public enum Kind: Hashable, Sendable {
        case series
        case films
    }

    /// On the home page, which mixes the two kinds: "Popular series".
    case popular(Kind)
    case new(Kind)
    case topRated(Kind)
    /// "Comedy series", "Films for the family". The genre in the
    /// catalogue's spelling.
    case genre(String, Kind)
    /// On a page of one kind: "Popular", "New this year", "Top rated",
    /// and a genre alone: "Comedy".
    case popularHere
    case newThisYear
    case topRatedHere
    case genreHere(String)
    /// On the anime page: "Popular anime series", "Action anime".
    case popularAnime(Kind)
    case topRatedAnime(Kind)
    case animeGenre(String)
    /// What people looked at this week, as a server's catalogue ranks
    /// it: "Trending series this week".
    case trendingThisWeek(Kind)
    /// What is watched now on one streaming service, under the
    /// service's own name, which no language changes: "Netflix". On
    /// Series and on Films, where the page says the kind.
    case service(Chart)
    /// On a service's own page, one row for each kind: "Trending
    /// series on Netflix".
    case trending(Kind, on: Chart)
    /// The titles like one that was watched, by that one's name:
    /// "Because you watched Friends".
    case becauseYouWatched(String)
}

/// The home page and the pages of one kind: their rows and their cards.
public protocol BrowsePhrases: Sendable {
    var continueWatching: String { get }
    /// With more than one profile: "Continue watching for Ana".
    func continueWatching(for viewer: String) -> String
    var myList: String { get }
    /// "Ana’s List".
    func list(of viewer: String) -> String
    /// The files whoever runs the server has in its own folders.
    var myCollection: String { get }
    /// The row the home page leads with: what somebody asked to be
    /// told of, and came.
    var hereNow: String { get }
    /// With more than one profile: "Here now for Ana".
    func hereNow(for viewer: String) -> String
    /// On a poster that has nothing to play yet, and in the preview.
    var notHereYet: String { get }
    /// The last card of a row that is longer than it shows.
    var seeAll: String { get }
    func heading(_ shelf: ShelfHeading) -> String
    /// Over the home page's row of the streaming services' tiles.
    var services: String { get }
    /// A streaming service by its own name, the same in every language.
    func service(_ chart: Chart) -> String
    /// Under a service's name in the large preview, while the focus is
    /// on its tile: what its page holds.
    var trendingNow: String { get }
    /// Read aloud for a service's tile: "Netflix, what is trending there".
    func serviceTile(_ name: String) -> String
    /// The tile after the services', and the heading of the page it
    /// opens: what whoever is watching has finished. "Watched", or
    /// "Watched by Ana" where the Apple TV has more than one profile.
    var watchedTitles: String { get }
    func watched(by viewer: String) -> String
    /// Under that name in the large preview, while the focus is on the
    /// tile; and the tile read aloud.
    var finishedOnThisDevice: String { get }
    var watchedTile: String { get }
    /// The page while it has nothing, and what it will hold.
    var nothingFinishedYet: String { get }
    var whatIsKeptAsWatched: String { get }
    /// A genre in the line under a title's name ("Action, Drama,
    /// Sci-Fi"), from the catalogue's spelling of it. One this language
    /// has no word for is shown as the catalogue has it.
    func genre(_ name: String) -> String

    /// "Next: S10 · E2".
    func next(_ place: String) -> String
    /// On a card and on a poster: the series has an episode that was
    /// first shown since whoever is watching caught up with it.
    var newEpisode: String { get }
    /// "New episode · S6 · E13".
    func newEpisode(_ place: String) -> String
    /// Read aloud for such a card: "Continue Friends, S10 · E2 · 19 min left".
    func continueCard(_ name: String, _ caption: String) -> String
    /// Read aloud: "The picture of Ana".
    func picture(of viewer: String) -> String

    /// What holding a card offers.
    var goToItsPage: String { get }
    var removeFromThisRow: String { get }
    var addToMyList: String { get }
    var removeFromMyList: String { get }
    /// Read aloud for a poster with a tick.
    var onMyList: String { get }

    /// The page has nothing at all to show.
    var catalogueNotReached: String { get }
    var catalogueHasNothing: String { get }
}
