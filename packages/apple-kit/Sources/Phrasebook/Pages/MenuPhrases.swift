/// The menu bar, on a device that has one: the menus of the app's own,
/// and their items that no page's button names. A menu's item is
/// written as that language writes one: in English each word begins
/// large ("Skip Intro"), where a page's button says "Skip intro".
///
/// What a menu shares with a page is that page's: the sections' names,
/// "Play", "Pause", "Subtitles", "Audio", "My List".
public protocol MenuPhrases: Sendable {
    /// Back to the page under the one that is open.
    var goBack: String { get }
    /// The menu of what a play can do.
    var playback: String { get }
    /// "Back 10 Seconds", "Forward 10 Seconds".
    func back(seconds: Int) -> String
    func forward(seconds: Int) -> String
    var skipIntro: String { get }
    var skipRecap: String { get }
    var nextEpisode: String { get }
    /// While the next episode counts down in the credits: let them play.
    var watchTheCredits: String { get }
    /// The other versions of what plays, which a page of their own lists.
    var versions: String { get }
    /// The film covering the screen, losing its edges, and whole again:
    /// the bar's own button, as a menu's item.
    var fillTheScreen: String { get }
    var showTheWholePicture: String { get }
    /// The play left, for the page it was opened from.
    var leaveThePlay: String { get }
    /// The way to the settings, where they are no menu's of the
    /// system's own.
    var settings: String { get }
    /// The sound's level, a step up and a step down.
    var volumeUp: String { get }
    var volumeDown: String { get }
    /// What the app contains that others wrote, and under which
    /// licences: the item of the app's own menu, and its window's name.
    var acknowledgements: String { get }
    /// The way to the server's own pages, which its owner manages it by.
    var manageThisServer: String { get }
    /// The item of the app's own menu that opens the settings' part of a
    /// newer version, and asks whether one is out.
    var checkForUpdates: String { get }
}
