struct RomanianPlayer: PlayerPhrases {
    let device: RomanianDevice

    let findingTheBestVersion = "Se caută cea mai bună versiune…"
    let gettingItFromTheServer = "Se aduce de pe server…"
    let loading = "Se încarcă…"
    func matchingTheTV(episode: Bool) -> String { "Se potrivește televizorul cu acest \(episode ? "episod" : "film")…" }
    let starting = "Începe…"
    func startingIn(_ estimate: String) -> String { "Începe în \(estimate)" }
    func about(seconds: Int) -> String { "aproximativ \(RomanianCount.of(seconds, one: "secundă", many: "secunde"))" }
    let aboutAMinute = "aproximativ un minut"
    func about(minutes: Int) -> String { "aproximativ \(RomanianCount.of(minutes, one: "minut", many: "minute"))" }
    func stayingPaused(_ sentence: String) -> String { "\(sentence) Va rămâne pe pauză." }
    let takingLonger = "Durează mai mult decât de obicei."
    let pictureFroze = "Imaginea a înghețat, deși nu lipsesc date."

    let checkingTheConnection = "Se verifică conexiunea…"
    let waitingForTheServer = "Se așteaptă răspunsul serverului."
    let connectionDropped = "Conexiunea s-a întrerupt. Se așteaptă să revină."
    let serverStillFetching = "Serverul încă aduce acest fișier de la sursele lui."
    let connectionVerySlow = "Conexiunea este foarte lentă acum."
    let serverNotSending = "Serverul nu trimite acest fișier acum. Se încearcă din nou."
    let versionNotThereYet = "Serverul încă aduce această versiune."
    var tooManyPlays: String { "\(device.acestFirst) are deja două redări deschise. Se așteaptă să se termine una." }
    func waitingOn(_ what: String) -> String { "Se așteaptă: \(what)." }

    /// Where a screen is touched the way back is a button on the page,
    /// and the sentence names no key.
    var notStarting: String {
        device.kind.isTouched ? "Această versiune nu pornește. Întoarce-te și alege alta."
            : "Această versiune nu pornește. Apasă \(device.back) ca să te întorci și să alegi alta."
    }
    let tryingAnother = "Acea versiune nu a pornit. Se încearcă alta."
    let nothingToPlayYet = "Încă nu este nimic de redat"
    let serverHasNoVersion = "Serverul nu are nicio versiune pentru asta în acest moment."
    let thisIsNotStarting = "Nu pornește"
    let theOneVersionDidNotStart = "Singura versiune pe care o are serverul nu a pornit."
    func noneStarted(of tried: Int) -> String {
        "Au fost încercate \(RomanianCount.of(tried, one: "versiune", many: "versiuni")) și niciuna nu a pornit. "
            + "Se poate ca serverul să nu ajungă acum la sursele lui."
    }

    let serverNotAsked = "Serverul nu a putut fi întrebat"
    let otherVersions = "Alte versiuni"
    let goBack = "Înapoi"

    let versionExpired = "Această versiune a expirat. Întoarce-te și alege-o din nou."
    let serverNoLongerHasIt = "Serverul nu mai are această versiune. Încearcă alta."
    var serverRefused: String { "Serverul a refuzat \(device.acest). Poate trebuie conectat din nou la server." }
    var versionRefused: String { "Serverul nu dă această versiune \(device.acestui). Încearcă alta." }
    let fileNotListedAgain = "Serverul nu a putut fi întrebat cum continuă acest fișier. Întoarce-te și pornește-l din nou."
    var noRoom: String { "\(device.acestFirst) nu are loc să păstreze fișierul." }
    let stopsBeforeItsEnd = "Această versiune se oprește înainte de final. Încearcă alta."
    let versionNotPlayed = "Această versiune nu a putut fi redată. Încearcă alta."
    let couldNotBePlayed = "Nu a putut fi redat."
    var menuGoesBackToOtherVersions: String {
        device.kind.isTouched ? "Întoarce-te: pagina titlului arată celelalte versiuni."
            : "Apasă \(device.back) ca să te întorci. Pagina titlului arată celelalte versiuni."
    }

    let paused = "Pauză"
    let play = "Redă"
    let pause = "Pauză"
    let skipIntro = "Sari peste intro"
    let skipRecap = "Sari peste rezumat"
    let introSkipped = "Am sărit peste intro"
    let nextEpisode = "Episodul următor"
    let subtitles = "Subtitrare"
    let audio = "Audio"
    let volume = "Volum"
    let mute = "Fără sunet"
    let unmute = "Cu sunet"
    var lineHint: String {
        device.kind.isTouched ? "Trage de-a lungul liniei ca să ajungi în alt loc"
            : "Stânga și dreapta: 10 secunde înapoi și înainte; ținut apăsat, mai departe"
    }
    let tenSecondsBack = "10 secunde înapoi"
    let tenSecondsForward = "10 secunde înainte"
    let fillTheScreen = "Umple ecranul"
    let showTheWholePicture = "Arată imaginea întreagă"
    let done = "Gata"
    let underAMinuteLeft = "mai puțin de un minut"
    func left(hours: Int, minutes: Int) -> String {
        if hours == 0 { return "încă \(minutes) min" }
        return minutes == 0 ? "încă \(hours) h" : "încă \(hours) h \(minutes) min"
    }

    func nextEpisode(in seconds: Int) -> String { "Episodul următor în \(seconds) s" }
    func starts(in seconds: Int) -> String { "Începe în \(seconds) s" }
    var playStartsItMenuStops: String {
        device.kind.isTouched ? "Pornește-l acum sau întoarce-te ca să te oprești aici."
            : "Apasă \(device.play) ca să înceapă acum sau \(device.back) ca să te oprești aici."
    }

    /// Under a finger each is a button's own words: no key is named.
    var menuKeepsWatching: String { device.kind.isTouched ? "Continuă vizionarea" : "\(device.back): continuă vizionarea" }
    var menuWatchesTheCredits: String { device.kind.isTouched ? "Vezi genericul" : "\(device.back): vezi genericul" }
    let nextFilm = "Filmul următor"
    func next(in collection: String) -> String { "Următorul din \(collection)" }
    let playTheNextFilm = "Redă"
    let backFromTheNextFilm = "Înapoi"
    let stillWatching = "Te mai uiți?"
    let goOnWatching = "Continuă"
    let stopWatching = "Oprește"
}
