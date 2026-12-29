import Domain

/// The versions the server has of a film, or of one episode: what is
/// asked for when somebody wants to choose among them.
public struct VersionsOf: Identifiable, Hashable, Sendable {
    /// The film, or the episode's series.
    public let title: Title
    /// Nil for a film.
    public let episode: Episode?

    public init(title: Title, episode: Episode?) {
        self.title = title
        self.episode = episode
    }

    public var playable: Playable { episode?.playable ?? .film(titleID: title.id) }
    public var id: Playable { playable }
}
