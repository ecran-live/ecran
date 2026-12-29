import Domain

/// The pages that can be pushed over the tabs.
enum Route: Hashable {
    case title(Title)
    /// Every version the server has of a film, or of one episode.
    case versions(title: Title, episode: Episode?)
    /// A film or an episode, playing: the player takes the whole screen.
    case play(PlayIntent)
    /// A title's trailer, asked for on its page: the whole screen, with its sound.
    case trailer(Trailer, name: String)
    /// Everything on "My List".
    case myList
    /// One streaming service's own page, opened from its tile.
    case service(Chart)
    /// What whoever is watching has finished, opened from its tile.
    case watched
    /// The plays of whoever is watching, as the server keeps them, opened
    /// from its tile.
    case history
    /// How the subtitles look, chosen away from a play.
    case subtitles
}
