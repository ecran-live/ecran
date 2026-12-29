struct RomanianVersions: VersionPhrases {
    let versions = "Versiuni"
    let thisTitle = "Acest titlu"
    let firstIsPlays = "Prima este cea pe care o folosește Redă. Fișierele mai mari arată mai bine și cer o conexiune mai rapidă."

    let playsNow = "Se redă acum"

    let askingTheServer = "Se întreabă serverul ce are…"
    let firstSearchTakesAMinute = "Prima căutare poate dura până la un minut."
    let serverNotAsked = "Serverul nu a putut fi întrebat"
    let nothingForThisYet = "Serverul nu are încă nimic pentru asta"
    let tryingAgainCanHelp = "Răspunde cu nimic și atunci când propria lui căutare eșuează, așa că o nouă încercare poate ajuta."

    let standard = "Standard"
    func gigabytes(_ amount: String) -> String { "\(amount) GB" }
    func megabytes(_ amount: String) -> String { "\(amount) MB" }
    let fromTheServer = "De pe server"
    func fromTheServer(sources: Int) -> String {
        "De pe server · \(RomanianCount.of(sources, one: "sursă", many: "surse"))"
    }
}
