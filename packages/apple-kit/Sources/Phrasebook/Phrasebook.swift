import Domain
import Foundation

/// Everything the app says, in one language: the phrasebook.
///
/// **One page per screen** (`Pages/`): a protocol that lists what that
/// screen says, as a property for a fixed sentence and a function for
/// one that holds a name or a number. **One file per page and
/// language** (`English/`, `Romanian/`): a language that lacks a
/// sentence does not compile, and a number is put into its sentence by
/// that language's own rules ("20 de secunde").
///
/// Who says what, and when, is not here: a screen model decides that
/// and takes the words from the page it is given. Three things are
/// never from here: what the catalogue says (a title's name, its
/// story), what a file says (a track's own name), and the log, which
/// is English for whoever reads it (the exact words).
///
/// **One page is not the app's own**: `server`, what the server the
/// app is connected to has words for (`ServerPhrases`: the name of a
/// way it delivers a row by, one of its refusals). The ways to that
/// server bring it; without one the app's own words stand.
///
/// A new language is a case of `AppLanguage`, a folder of pages, and a
/// line in `of(_:on:)`. **A page that names the device the app runs on
/// is told which** (`Device`): "this Apple TV", "this Mac", "this iPhone".
public struct Phrasebook: Sendable {
    public let language: AppLanguage
    /// How this language writes a date and a number, and names other
    /// languages.
    public let locale: Locale

    public let common: any CommonPhrases
    public let sections: any SectionPhrases
    public let browse: any BrowsePhrases
    public let search: any SearchPhrases
    public let myList: any MyListPhrases
    public let history: any HistoryPhrases
    public let title: any TitlePhrases
    public let versions: any VersionPhrases
    public let player: any PlayerPhrases
    public let tracks: any TrackPhrases
    public let connection: any ConnectionPhrases
    public let settings: any SettingsPhrases
    public let profiles: any ProfilePhrases
    public let setup: any SetupPhrases
    public let failures: any FailurePhrases
    /// The menu bar's, on a device that has one.
    public let menus: any MenuPhrases
    /// A newer version of the app itself, on a device whose app installs
    /// its own.
    public let updates: any UpdatePhrases
    /// The server's own page; nil where it brings none.
    public var server: (any ServerPhrases)?

    /// The same phrasebook with a server's page in it.
    public func with(server: (any ServerPhrases)?) -> Phrasebook {
        var book = self
        book.server = server
        return book
    }

    /// The phrasebook of a language, as the app on `device` says it:
    /// a page that names the device ("Pair this Mac") is made for it.
    public static func of(_ language: AppLanguage, on device: Device = .appleTV) -> Phrasebook {
        switch (language, device) {
        case (.english, .appleTV): return english
        case (.romanian, .appleTV): return romanian
        case (.english, .mac): return englishOnAMac
        case (.romanian, .mac): return romanianOnAMac
        case (.english, .iPhone): return englishOnAnIPhone
        case (.romanian, .iPhone): return romanianOnAnIPhone
        case (.english, .iPad): return englishOnAnIPad
        case (.romanian, .iPad): return romanianOnAnIPad
        }
    }

    /// English as the Apple TV's app says it: what a model is given
    /// where nobody says otherwise.
    public static let english = english(on: .appleTV)
    public static let romanian = romanian(on: .appleTV)
    private static let englishOnAMac = english(on: .mac)
    private static let romanianOnAMac = romanian(on: .mac)
    private static let englishOnAnIPhone = english(on: .iPhone)
    private static let romanianOnAnIPhone = romanian(on: .iPhone)
    private static let englishOnAnIPad = english(on: .iPad)
    private static let romanianOnAnIPad = romanian(on: .iPad)

    private static func english(on device: Device) -> Phrasebook {
        let device = EnglishDevice(device)
        return Phrasebook(
            language: .english, locale: Locale(identifier: "en_GB"),
            common: EnglishCommon(), sections: EnglishSections(), browse: EnglishBrowse(device: device), search: EnglishSearch(),
            myList: EnglishMyList(device: device), history: EnglishHistory(device: device), title: EnglishTitle(), versions: EnglishVersions(), player: EnglishPlayer(device: device),
            tracks: EnglishTracks(), connection: EnglishConnection(device: device), settings: EnglishSettings(device: device),
            profiles: EnglishProfiles(device: device), setup: EnglishSetup(device: device), failures: EnglishFailures(device: device),
            menus: EnglishMenus(), updates: EnglishUpdates())
    }

    private static func romanian(on device: Device) -> Phrasebook {
        let device = RomanianDevice(device)
        return Phrasebook(
            language: .romanian, locale: Locale(identifier: "ro_RO"),
            common: RomanianCommon(), sections: RomanianSections(), browse: RomanianBrowse(device: device), search: RomanianSearch(),
            myList: RomanianMyList(device: device), history: RomanianHistory(device: device), title: RomanianTitle(), versions: RomanianVersions(), player: RomanianPlayer(device: device),
            tracks: RomanianTracks(), connection: RomanianConnection(device: device), settings: RomanianSettings(device: device),
            profiles: RomanianProfiles(device: device), setup: RomanianSetup(device: device), failures: RomanianFailures(device: device),
            menus: RomanianMenus(), updates: RomanianUpdates())
    }
}

/// Where a screen model gets the phrasebook from, each time it says
/// something: the language may change while the model lives.
public typealias Phrases = @MainActor @Sendable () -> Phrasebook
