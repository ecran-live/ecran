import Domain

/// The settings, and the page of the subtitles' language and look
/// behind them.
public protocol SettingsPhrases: Sendable {
    /// "Version 0.1".
    func version(_ number: String) -> String
    /// Under the version: whose data a title's collection is. TMDB's
    /// terms ask every app that uses its API to say this sentence.
    var usesTMDB: String { get }
    /// Over the next sentence, where it is shown.
    var tvPicture: String { get }
    /// Shown only where the Apple TV's own setting keeps the app from
    /// asking the TV for the file's rate: what that does, and where it
    /// is changed. The app cannot change it.
    var tvDoesNotFollow: String { get }

    // The server.
    var server: String { get }
    var notConnected: String { get }
    var useAnotherServer: String { get }
    var forgetThisServer: String { get }
    var forgetThisServerQuestion: String { get }
    var forget: String { get }
    var serverIsForgotten: String { get }
    /// The way to the server's own pages, which its owner manages it by,
    /// where the app can show a page: a button's words.
    var manageThisServer: String { get }
    /// In that button's place on a device whose app can show no page:
    /// where the server is managed from. Said by that app alone.
    var managedFromOtherDevices: String { get }
    /// Beside the server's name over its pages: how they came.
    var pagesAreEncrypted: String { get }
    /// In the pages' place when none came.
    var serverDoesNotAnswer: String { get }
    /// The button that asks for the page again.
    var reloadThePage: String { get }
    /// The button that leaves the pages, where they have the screen whole.
    var doneWithThePages: String { get }

    // The subtitles.
    var subtitles: String { get }
    /// With more than one profile: "Subtitles, for Ana".
    func subtitles(for viewer: String) -> String
    /// The button that opens the page.
    var languageSizeAndBackground: String { get }
    /// Over the page's first list: which subtitles are on by themselves.
    var subtitleLanguage: String { get }
    var onByItselfUnlessChosen: String { get }
    /// In the settings' line, for a profile that reads none.
    var subtitlesOffUnlessChosen: String { get }
    /// Read aloud: "Language: Romanian".
    func subtitleLanguage(_ name: String) -> String
    /// Over the page's second list.
    var sizeAndBackground: String { get }
    var inEverythingThatPlays: String { get }
    func inEverythingThatPlays(for viewer: String) -> String
    /// The two lines the page draws as subtitles.
    var sampleLines: [String] { get }
    var samePanelWhilePlaying: String { get }

    // The intros.
    var intros: String { get }
    /// With more than one profile: "Intros, for Ana".
    func intros(for viewer: String) -> String
    /// Under the heading: what happens at an intro now.
    func intros(skippedByThemselves: Bool) -> String
    /// The button that changes to the other way.
    func changeIntros(skippedByThemselves: Bool) -> String

    // The language.
    var language: String { get }
    /// Under the heading while nobody has chosen: the app speaks what
    /// the Apple TV does.
    var languageOfTheDevice: String { get }
    var languageChosen: String { get }
    /// Where the settings stay open beside a play: what would take the
    /// play away (the app's language, the server) is not changed under it.
    var waitsForThePlay: String { get }

    // The search's keyboard.
    var searchKeyboard: String { get }
    func summary(of keyboard: SearchKeyboard) -> String
    /// The button that changes to the other one.
    func change(from keyboard: SearchKeyboard) -> String

    // Whether the TV set follows each file's frame rate.
    var tvMatching: String { get }
    func tvMatching(matched: Bool) -> String
    func changeTVMatching(matched: Bool) -> String
    /// The question after a long sitting: its row's name,
    /// what it does as it stands, and what its button does.
    var stillWatching: String { get }
    func stillWatching(asks: Bool) -> String
    func changeStillWatching(asks: Bool) -> String

    // A play over mobile data, on a device that has any: its row's
    // name, what it does as it stands, and what its switch says.
    var mobileData: String { get }
    func mobileData(plays: Bool) -> String
    var playOverMobileData: String { get }
    /// The question before a film is played so, and what is under it.
    var playOverMobileDataQuestion: String { get }
    var notOnWiFi: String { get }
    /// Its two answers: the one that plays nothing and keeps nothing,
    /// and the one that plays and is kept.
    var notNow: String { get }
    var playSo: String { get }

    // The watch history shared with Trakt, a profile's own.
    var sharing: String { get }
    func sharing(for viewer: String) -> String
    var sharingNotSetUp: String { get }
    var sharingSignedOut: String { get }
    func sharingSignedIn(as name: String) -> String
    var sharingSignIn: String { get }
    var sharingSignOut: String { get }
    var sharingRefused: String { get }
    var sharingCodeRanOut: String { get }
    /// The page with the code: what to do, around the address and the code.
    var sharingAskingForACode: String { get }
    var sharingOpen: String { get }
    var sharingEnterThisCode: String { get }
    var sharingOrPointACamera: String { get }
    var sharingWaitingForTheCode: String { get }
    /// Trakt's terms ask for this sentence where the app can be read.
    var usesTrakt: String { get }

    // The connection's details.
    var connectionDetails: String { get }
    func connectionDetails(shown: Bool) -> String
    func changeConnectionDetails(shown: Bool) -> String

    // What this Apple TV remembers.
    var onThisDevice: String { get }
    func onThisDevice(for viewer: String) -> String
    var whatIsRemembered: String { get }
    var nothingIsRemembered: String { get }
    var clearWhatWasWatched: String { get }
    var clearWhatWasWatchedQuestion: String { get }
    var clear: String { get }
    var whatClearingDoes: String { get }
    /// Said after it where the server keeps the history of the plays.
    var clearingEmptiesTheHistory: String { get }
}
