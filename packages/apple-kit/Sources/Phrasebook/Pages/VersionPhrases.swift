/// The versions the server has of a film or an episode, as somebody
/// chooses among them.
public protocol VersionPhrases: Sendable {
    var versions: String { get }
    /// In place of a title that has no name.
    var thisTitle: String { get }
    var firstIsPlays: String { get }
    /// Of the version that plays, where they are listed over a play.
    var playsNow: String { get }

    var askingTheServer: String { get }
    var firstSearchTakesAMinute: String { get }
    var serverNotAsked: String { get }
    var nothingForThisYet: String { get }
    var tryingAgainCanHelp: String { get }

    /// How sharp, where the server could not tell.
    var standard: String { get }
    /// "1.7 GB", "850 MB": `amount` as this language writes a number.
    func gigabytes(_ amount: String) -> String
    func megabytes(_ amount: String) -> String
    var fromTheServer: String { get }
    /// "From the server · 113 sources".
    func fromTheServer(sources: Int) -> String
}
