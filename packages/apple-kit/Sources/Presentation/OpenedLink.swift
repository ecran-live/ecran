import Domain

/// What an address from outside the app (`AppLink`) opens, once this
/// Apple TV's memory has given the title its name and its pictures: a
/// link names an id and nothing else.
public enum OpenedLink: Hashable, Sendable {
    case play(PlayIntent)
    case title(Title)

    /// The title as the history of whoever is watching has it, else as
    /// their list has it, else its id alone, which its page and its
    /// play ask the catalogue about.
    public init(_ link: AppLink, history: any WatchHistory, list: any MyList) {
        switch link {
        case .title(let id, let isSeries):
            self = .title(Self.title(id, isSeries: isSeries, history: history, list: list))
        case .play(let playable):
            let kept = history.entry(of: playable)
            switch playable {
            case .film(let id):
                self = .play(PlayIntent(title: kept?.title ?? Self.title(id, isSeries: false, history: history, list: list)))
            case .episode(let id, let season, let number):
                let series = kept?.title ?? Self.title(id, isSeries: true, history: history, list: list)
                self = .play(PlayIntent(title: series, episode: kept?.episode ?? Episode(seriesID: id, season: season, number: number)))
            }
        }
    }

    private static func title(_ id: String, isSeries: Bool, history: any WatchHistory, list: any MyList) -> Title {
        history.entries().lazy.compactMap(\.title).first { $0.id == id }
            ?? list.titles().first { $0.id == id }
            ?? Title(id: id, kind: isSeries ? .series : .film, name: "")
    }

    /// For the log: "play tt2359704 S6 · E5", "the page of tt0083658".
    public var logName: String {
        switch self {
        case .play(let intent): return "play \(intent.title.id)" + (intent.episode.map { " \($0.place)" } ?? "")
        case .title(let title): return "the page of \(title.id)"
        }
    }
}
