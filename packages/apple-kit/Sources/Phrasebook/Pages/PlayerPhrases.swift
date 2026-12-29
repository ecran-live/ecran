/// A play: the loading screen, what it waits on, what went wrong, the
/// bar and its offers.
public protocol PlayerPhrases: Sendable {
    // From the press to the picture.
    var findingTheBestVersion: String { get }
    var gettingItFromTheServer: String { get }
    var loading: String { get }
    /// While the TV set switches to the file's frame rate and is dark
    /// for a moment: said just before, and still there when the
    /// picture is back. "Matching the TV to this film…".
    func matchingTheTV(episode: Bool) -> String
    var starting: String { get }
    /// "Starting in about 20 seconds": `estimate` is one of the three
    /// below.
    func startingIn(_ estimate: String) -> String
    func about(seconds: Int) -> String
    var aboutAMinute: String { get }
    func about(minutes: Int) -> String
    /// After a sentence, where somebody paused before the picture came:
    /// "Loading… It will stay paused."
    func stayingPaused(_ sentence: String) -> String
    var takingLonger: String { get }
    var pictureFroze: String { get }

    // What it waits on, as a person would say it.
    var checkingTheConnection: String { get }
    var waitingForTheServer: String { get }
    var connectionDropped: String { get }
    var serverStillFetching: String { get }
    var connectionVerySlow: String { get }
    var serverNotSending: String { get }
    /// The server says it does not have this version's bytes yet.
    var versionNotThereYet: String { get }
    /// The server lets a device have so many plays at once, and they flow.
    var tooManyPlays: String { get }
    /// With the downloader's own word for it, where none of the above
    /// fits.
    func waitingOn(_ what: String) -> String

    // A version that does not start.
    var notStarting: String { get }
    var tryingAnother: String { get }
    var nothingToPlayYet: String { get }
    var serverHasNoVersion: String { get }
    var thisIsNotStarting: String { get }
    var theOneVersionDidNotStart: String { get }
    /// "3 versions were tried and none of them started. …"
    func noneStarted(of tried: Int) -> String
    var serverNotAsked: String { get }
    var otherVersions: String { get }
    var goBack: String { get }

    // Why a play could not go on, in a sentence that says what to do.
    var versionExpired: String { get }
    var serverNoLongerHasIt: String { get }
    var serverRefused: String { get }
    /// The server will not give this version to this device.
    var versionRefused: String { get }
    /// The file's address was over, and the server could not be asked for
    /// its new one.
    var fileNotListedAgain: String { get }
    var noRoom: String { get }
    var stopsBeforeItsEnd: String { get }
    var versionNotPlayed: String { get }
    var couldNotBePlayed: String { get }
    var menuGoesBackToOtherVersions: String { get }

    // The bar.
    var paused: String { get }
    var play: String { get }
    var pause: String { get }
    var skipIntro: String { get }
    var skipRecap: String { get }
    /// In the corner for a moment, after an intro was gone past with
    /// no press, for a profile that asked for that.
    var introSkipped: String { get }
    var nextEpisode: String { get }
    var subtitles: String { get }
    var audio: String { get }
    /// Read aloud for the bar's line.
    var lineHint: String { get }
    /// The two buttons beside play and pause, where the bar is a
    /// finger's: each goes as far as an arrow's press does.
    var tenSecondsBack: String { get }
    var tenSecondsForward: String { get }
    /// The button that has the film cover the screen, losing its edges,
    /// and the one that shows it whole again.
    var fillTheScreen: String { get }
    var showTheWholePicture: String { get }
    /// What closes the list of the sound and the subtitles, where it is
    /// a sheet over the picture.
    var done: String { get }
    /// The sound's level, on a device whose app has one: the slider's
    /// name, and the button beside it that silences and ends a silence.
    var volume: String { get }
    var mute: String { get }
    var unmute: String { get }
    /// "under a minute left", "19 min left", "2 h left", "1 h 40 min left".
    var underAMinuteLeft: String { get }
    func left(hours: Int, minutes: Int) -> String

    // The next episode.
    /// "Next episode in 5 s".
    func nextEpisode(in seconds: Int) -> String
    /// "Starts in 5 s".
    func starts(in seconds: Int) -> String
    var playStartsItMenuStops: String { get }
    var menuKeepsWatching: String { get }
    var menuWatchesTheCredits: String { get }

    // The next film of a collection, suggested at a film's end.
    /// In the corner while the credits play, and over the card at the
    /// end where the collection has no name: "Next film".
    var nextFilm: String { get }
    /// Over the card: "Next in The Avengers Collection".
    func next(in collection: String) -> String
    /// The card's two buttons: the film now, or out of the player.
    var playTheNextFilm: String { get }
    var backFromTheNextFilm: String { get }

    // After a long sitting, at an episode's end.
    /// "Are you still watching?"
    var stillWatching: String { get }
    /// Its two buttons: the next episode, and back out of the player.
    var goOnWatching: String { get }
    var stopWatching: String { get }
}
