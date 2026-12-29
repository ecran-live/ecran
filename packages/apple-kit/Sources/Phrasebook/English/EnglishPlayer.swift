struct EnglishPlayer: PlayerPhrases {
    let device: EnglishDevice

    let findingTheBestVersion = "Finding the best version…"
    let gettingItFromTheServer = "Getting it from the server…"
    let loading = "Loading…"
    func matchingTheTV(episode: Bool) -> String { "Matching the TV to this \(episode ? "episode" : "film")…" }
    let starting = "Starting…"
    func startingIn(_ estimate: String) -> String { "Starting in \(estimate)" }
    func about(seconds: Int) -> String { "about \(seconds) seconds" }
    let aboutAMinute = "about a minute"
    func about(minutes: Int) -> String { "about \(minutes) minutes" }
    func stayingPaused(_ sentence: String) -> String { "\(sentence) It will stay paused." }
    let takingLonger = "This is taking longer than usual."
    let pictureFroze = "The picture froze, though no data is missing."

    let checkingTheConnection = "Checking the connection…"
    let waitingForTheServer = "Waiting for the server to answer."
    let connectionDropped = "The connection dropped. Waiting for it to come back."
    let serverStillFetching = "The server is still fetching this from its sources."
    let connectionVerySlow = "The connection is very slow right now."
    let serverNotSending = "The server is not sending this file right now. Trying again."
    let versionNotThereYet = "The server is still fetching this version."
    var tooManyPlays: String { "\(device.thisFirst) already has two plays open. Waiting for one to end." }
    func waitingOn(_ what: String) -> String { "Waiting on \(what)." }

    /// Where a screen is touched the way back is a button on the page,
    /// and the sentence names no key.
    var notStarting: String {
        device.kind.isTouched ? "This version is not starting. Go back and choose another."
            : "This version is not starting. Press \(device.back) to go back and choose another."
    }
    let tryingAnother = "That version did not start. Trying another one."
    let nothingToPlayYet = "Nothing to play yet"
    let serverHasNoVersion = "The server has no version of this at the moment."
    let thisIsNotStarting = "This is not starting"
    let theOneVersionDidNotStart = "The one version the server has did not start."
    func noneStarted(of tried: Int) -> String {
        "\(tried) versions were tried and none of them started. The server may not be reaching its sources right now."
    }

    let serverNotAsked = "The server could not be asked"
    let otherVersions = "Other versions"
    let goBack = "Go back"

    let versionExpired = "This version has expired. Go back and choose it again."
    let serverNoLongerHasIt = "The server no longer has this version. Try another one."
    var serverRefused: String { "The server refused \(device.this). It may have to be connected to the server again." }
    var versionRefused: String { "The server does not give this version to \(device.this). Try another one." }
    let fileNotListedAgain = "The server could not be asked to go on with this file. Go back and play it again."
    var noRoom: String { "\(device.thisFirst) has no room to keep the file." }
    let stopsBeforeItsEnd = "This version stops before its end. Try another one."
    let versionNotPlayed = "This version could not be played. Try another one."
    let couldNotBePlayed = "This could not be played."
    var menuGoesBackToOtherVersions: String {
        device.kind.isTouched ? "Go back: the title's page lists the other versions."
            : "Press \(device.back) to go back. The title's page lists the other versions."
    }

    let paused = "Paused"
    let play = "Play"
    let pause = "Pause"
    let skipIntro = "Skip intro"
    let skipRecap = "Skip recap"
    let introSkipped = "Intro skipped"
    let nextEpisode = "Next episode"
    let subtitles = "Subtitles"
    let audio = "Audio"
    let volume = "Volume"
    let mute = "Mute"
    let unmute = "Unmute"
    var lineHint: String {
        device.kind.isTouched ? "Drag along the line to go to another place"
            : "Left and right: 10 seconds back and forward; held down, further"
    }
    let tenSecondsBack = "10 seconds back"
    let tenSecondsForward = "10 seconds forward"
    let fillTheScreen = "Fill the screen"
    let showTheWholePicture = "Show the whole picture"
    let done = "Done"
    let underAMinuteLeft = "under a minute left"
    func left(hours: Int, minutes: Int) -> String {
        if hours == 0 { return "\(minutes) min left" }
        return minutes == 0 ? "\(hours) h left" : "\(hours) h \(minutes) min left"
    }

    func nextEpisode(in seconds: Int) -> String { "Next episode in \(seconds) s" }
    func starts(in seconds: Int) -> String { "Starts in \(seconds) s" }
    var playStartsItMenuStops: String {
        device.kind.isTouched ? "Start it now, or go back to stop here."
            : "Press \(device.play) to start it now, or \(device.back) to stop here."
    }

    /// Under a finger each is a button's own words: no key is named.
    var menuKeepsWatching: String { device.kind.isTouched ? "Keep watching" : "\(device.back): keep watching" }
    var menuWatchesTheCredits: String { device.kind.isTouched ? "Watch the credits" : "\(device.back): watch the credits" }
    let nextFilm = "Next film"
    func next(in collection: String) -> String { "Next in \(collection)" }
    let playTheNextFilm = "Play"
    let backFromTheNextFilm = "Back"
    let stillWatching = "Are you still watching?"
    let goOnWatching = "Continue"
    let stopWatching = "Stop"
}
