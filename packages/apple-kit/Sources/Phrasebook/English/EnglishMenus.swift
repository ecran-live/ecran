struct EnglishMenus: MenuPhrases {
    let goBack = "Back"
    let playback = "Playback"
    func back(seconds: Int) -> String { "Back \(seconds) Seconds" }
    func forward(seconds: Int) -> String { "Forward \(seconds) Seconds" }
    let skipIntro = "Skip Intro"
    let skipRecap = "Skip Recap"
    let nextEpisode = "Next Episode"
    let watchTheCredits = "Watch the Credits"
    let versions = "Versions…"
    let fillTheScreen = "Fill the Screen"
    let showTheWholePicture = "Show the Whole Picture"
    let leaveThePlay = "Leave"
    let settings = "Settings…"
    let volumeUp = "Volume Up"
    let volumeDown = "Volume Down"
    let acknowledgements = "Acknowledgements"
    let manageThisServer = "Manage This Server…"
    let checkForUpdates = "Check for Updates…"
}
