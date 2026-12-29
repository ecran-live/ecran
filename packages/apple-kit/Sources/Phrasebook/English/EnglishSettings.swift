import Domain

struct EnglishSettings: SettingsPhrases {
    let device: EnglishDevice

    func version(_ number: String) -> String { "Version \(number)" }
    let usesTMDB = "This application uses TMDB and the TMDB APIs but is not endorsed, certified, or otherwise approved by TMDB."
    let tvPicture = "The TV's picture"
    let tvDoesNotFollow = "This Apple TV is set not to match the TV to what plays, so movement in a film may stutter slightly. To change it: the Apple TV's Settings, Video and Audio, Match Content."

    let server = "Server"
    let notConnected = "Not connected"
    let useAnotherServer = "Use another server"
    let forgetThisServer = "Forget this server"
    let forgetThisServerQuestion = "Forget this server?"
    let forget = "Forget"
    var serverIsForgotten: String { "\(device.thisFirst) forgets the server. It will have to be connected to it again." }
    let manageThisServer = "Manage this server…"
    let managedFromOtherDevices = "This server is managed from Ecran on a Mac, an iPhone or an iPad."
    let pagesAreEncrypted = "Encrypted, held to this server's key"
    let serverDoesNotAnswer = "The server does not answer."
    let reloadThePage = "Reload"
    let doneWithThePages = "Done"

    let subtitles = "Subtitles"
    func subtitles(for viewer: String) -> String { "Subtitles, for \(viewer)" }
    let languageSizeAndBackground = "Language, size and background"
    let subtitleLanguage = "Language"
    let onByItselfUnlessChosen = "On by itself where the file has it, unless something else was chosen for that film or series."
    let subtitlesOffUnlessChosen = "Off unless chosen while playing"
    func subtitleLanguage(_ name: String) -> String { "Language: \(name)" }
    let sizeAndBackground = "Size and background"
    var inEverythingThatPlays: String { "In everything that plays on \(device.this)." }
    func inEverythingThatPlays(for viewer: String) -> String { "For \(viewer), in everything that plays on \(device.this)." }
    let sampleLines = ["This is how the subtitles will look.", "Choose what reads well from the sofa."]
    var samePanelWhilePlaying: String {
        switch device.kind {
        case .mac: return "While something plays, the same choices are under Subtitles: in the player's bar, and in the Playback menu."
        case .iPhone, .iPad: return "While something plays, the same choices are under Subtitles, in the player's bar."
        case .appleTV: return "While something plays, press the centre and choose Subtitles for the same choices."
        }
    }

    let intros = "Intros"
    func intros(for viewer: String) -> String { "Intros, for \(viewer)" }
    func intros(skippedByThemselves: Bool) -> String {
        skippedByThemselves ? "Skipped by themselves, where the file or the server knows where the intro is. A recap still waits for \(device.aPress)."
            : "\(device.aPressOfFirst) Skip intro goes past one. Nothing is skipped by itself."
    }

    func changeIntros(skippedByThemselves: Bool) -> String {
        skippedByThemselves ? "Stop skipping intros by themselves" : "Skip intros by themselves"
    }

    var language: String { "Language, on \(device.this)" }
    var languageOfTheDevice: String { "\(device.itsFirst) own language, until one is chosen here." }
    let languageChosen = "Everything the app says itself. Titles and their stories stay as the catalogue has them."
    let waitsForThePlay = "It can be changed once what plays is over."

    let searchKeyboard = "Search keyboard, on this Apple TV"
    func summary(of keyboard: SearchKeyboard) -> String {
        switch keyboard {
        case .qwerty: return "QWERTY, laid out as a computer's keyboard."
        case .system: return "The Apple TV's own, from A to Z. A name can also be dictated to it, or typed on an iPhone."
        }
    }

    func change(from keyboard: SearchKeyboard) -> String {
        switch keyboard {
        case .qwerty: return "Use the Apple TV's keyboard"
        case .system: return "Use the QWERTY keyboard"
        }
    }

    let tvMatching = "The TV's frame rate, on this Apple TV"
    func tvMatching(matched: Bool) -> String {
        matched ? "Matched to each film: movement is even. The TV goes dark for about three seconds when a film starts and when you leave the app."
            : "Not matched: no dark screen when a film starts. Movement in a film may stutter slightly."
    }

    func changeTVMatching(matched: Bool) -> String {
        matched ? "Do not match the TV" : "Match the TV to each film"
    }

    var stillWatching: String { "Long sittings, on \(device.this)" }
    func stillWatching(asks: Bool) -> String {
        asks ? "After three episodes and an hour and a half with nobody touching \(device.hands), the next episode waits and the screen asks whether anybody is still watching."
            : "Nobody is asked: episodes follow one another until somebody stops them."
    }

    func changeStillWatching(asks: Bool) -> String {
        asks ? "Do not ask" : "Ask whether anybody is still watching"
    }

    var mobileData: String { "Mobile data, on \(device.this)" }
    func mobileData(plays: Bool) -> String {
        plays ? "Films play over mobile data, and over another phone's hotspot, without a question."
            : "Asked before each film that would play over mobile data, or over another phone's hotspot."
    }

    let playOverMobileData = "Play over mobile data"
    let playOverMobileDataQuestion = "Play over mobile data?"
    var notOnWiFi: String { "\(device.thisFirst) is not on Wi-Fi. A film can be several gigabytes." }
    let notNow = "Not now"
    let playSo = "Play"

    let sharing = "History on other devices, through Trakt"
    func sharing(for viewer: String) -> String { "History on other devices, through Trakt, for \(viewer)" }
    let sharingNotSetUp = "This build was given no Trakt app of its own, so there is nothing to sign in with."
    let sharingSignedOut = "Not signed in. Once signed in, Trakt is told what plays here, and what was finished or left on other devices shows here."
    func sharingSignedIn(as name: String) -> String {
        (name.isEmpty ? "Signed in." : "Signed in as \(name).")
            + " Trakt is told what plays here, and what was finished or left on other devices shows here."
    }

    let sharingSignIn = "Sign in to Trakt"
    let sharingSignOut = "Sign out of Trakt"
    let sharingRefused = "The sign-in was refused on the other device."
    let sharingCodeRanOut = "The code ran out before it was entered. Sign in again for a new one."
    let sharingAskingForACode = "Asking Trakt for a code…"
    let sharingOpen = "On a phone or a computer, open"
    let sharingEnterThisCode = "and enter this code"
    let sharingOrPointACamera = "Or point a phone's camera at this"
    let sharingWaitingForTheCode = "Waiting for the code to be entered…"
    let usesTrakt = "Ecran uses Trakt but is not endorsed or certified by Trakt."

    var connectionDetails: String { "Connection details, on \(device.this)" }
    func connectionDetails(shown: Bool) -> String {
        shown ? "Shown while something loads and with the player's bar: the speed, what is ahead, what it waits on."
            : "Hidden. The screen still says what it waits on, in words."
    }

    func changeConnectionDetails(shown: Bool) -> String {
        shown ? "Hide connection details" : "Show connection details"
    }

    var onThisDevice: String { "On \(device.this)" }
    func onThisDevice(for viewer: String) -> String { "For \(viewer), on \(device.this)" }
    let whatIsRemembered = "What was watched, where each play stopped, and the sound and subtitles chosen."
    let nothingIsRemembered = "Nothing is remembered now."
    let clearWhatWasWatched = "Clear what was watched"
    let clearWhatWasWatchedQuestion = "Clear what was watched?"
    let clear = "Clear"
    let whatClearingDoes = "Continue watching empties, every film and episode starts from its beginning again, and each plays with its own sound and subtitles."
    let clearingEmptiesTheHistory = "The history of what was played is emptied too, on every device."
}
