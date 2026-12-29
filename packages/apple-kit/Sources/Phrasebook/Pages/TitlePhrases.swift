/// A title's page, its episodes, and its trailer over the whole screen.
public protocol TitlePhrases: Sendable {
    /// The page's first button: "Play", "Resume", "Play S1 · E1",
    /// "Resume S10 · E2".
    func play(resuming: Bool, place: String?) -> String
    /// Under it, once every episode was watched.
    var watchedItAll: String { get }
    var fromTheBeginning: String { get }
    var myList: String { get }
    var addToMyList: String { get }
    var removeFromMyList: String { get }
    var trailer: String { get }
    var versions: String { get }

    /// A title with nothing to play yet: the button in Play's place,
    /// the same once it was pressed, and what a press of that does,
    /// read aloud.
    var tellMeWhenItIsHere: String { get }
    var youWillBeTold: String { get }
    var stopWaitingForIt: String { get }
    /// Under the buttons of such a title; and once it is waited for.
    var notHereYet: String { get }
    var notHereYetYouWillBeTold: String { get }

    /// The rows under the buttons: the heading of the titles like it,
    /// and of a collection its keeper gave no name.
    var moreLikeThis: String { get }
    var collection: String { get }
    /// Across the foot of a poster of the collection: the film whose
    /// page this is, one that was watched, and the one that follows
    /// the film finished last.
    var thisFilm: String { get }
    var watched: String { get }
    var nextFilm: String { get }

    /// A film's facts, each under its heading; one director or several.
    func directors(_ count: Int) -> String
    func writers(_ count: Int) -> String
    var cast: String { get }
    var released: String { get }
    var madeIn: String { get }
    var awards: String { get }
    /// A series' one line: "With David Schwimmer, Jennifer Aniston",
    /// "By David Crane".
    func with(_ names: String) -> String
    func by(_ names: String) -> String

    /// "Season 3"; the season the catalogue numbers 0.
    func season(_ number: Int) -> String
    var specials: String { get }
    /// An episode the catalogue has no name for: "Episode 4".
    func episode(_ number: Int) -> String
    /// One still to come: "Airs 6 May 2027".
    func airs(_ day: String) -> String
    /// What holding an episode offers.
    var chooseAVersion: String { get }
    /// Read aloud: "Episode 4, The One With the Cake".
    func episode(_ number: Int, named name: String) -> String

    var lookingUpTheEpisodes: String { get }
    var episodesNotListed: String { get }
    var catalogueListsNoEpisodes: String { get }

    /// The trailer's page.
    var gettingTheTrailer: String { get }
    var trailerNotPlayed: String { get }
    /// "The server could not get the trailer of Blade Runner."
    func trailerNotGot(of name: String) -> String
    /// Under the title's name in the player's bar: "Trailer · 1080p".
    func trailer(quality: String) -> String
    /// Read aloud after that: ", English subtitles".
    func withSubtitles(_ language: String) -> String
}
