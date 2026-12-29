struct EnglishVersions: VersionPhrases {
    let versions = "Versions"
    let thisTitle = "This title"
    let firstIsPlays = "The first is the one Play uses. Bigger files look better and need a faster connection."

    let playsNow = "Playing now"

    let askingTheServer = "Asking the server what it has…"
    let firstSearchTakesAMinute = "A first search can take up to a minute."
    let serverNotAsked = "The server could not be asked"
    let nothingForThisYet = "The server has nothing for this yet"
    let tryingAgainCanHelp = "It also answers with nothing when its own search fails, so trying again can help."

    let standard = "Standard"
    func gigabytes(_ amount: String) -> String { "\(amount) GB" }
    func megabytes(_ amount: String) -> String { "\(amount) MB" }
    let fromTheServer = "From the server"
    func fromTheServer(sources: Int) -> String { "From the server · \(sources) \(sources == 1 ? "source" : "sources")" }
}
