struct RomanianMenus: MenuPhrases {
    let goBack = "Înapoi"
    let playback = "Redare"
    func back(seconds: Int) -> String { "Înapoi \(RomanianCount.of(seconds, one: "secundă", many: "secunde"))" }
    func forward(seconds: Int) -> String { "Înainte \(RomanianCount.of(seconds, one: "secundă", many: "secunde"))" }
    let skipIntro = "Sari peste intro"
    let skipRecap = "Sari peste rezumat"
    let nextEpisode = "Episodul următor"
    let watchTheCredits = "Vezi genericul"
    let versions = "Versiuni…"
    let fillTheScreen = "Umple ecranul"
    let showTheWholePicture = "Arată imaginea întreagă"
    let leaveThePlay = "Ieși"
    let settings = "Setări…"
    let volumeUp = "Volum mai tare"
    let volumeDown = "Volum mai încet"
    let acknowledgements = "Mențiuni"
    let manageThisServer = "Administrează acest server…"
    let checkForUpdates = "Caută actualizări…"
}
