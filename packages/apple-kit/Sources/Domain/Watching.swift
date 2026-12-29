import Foundation

/// What this Apple TV remembers of one film or episode having been
/// played: where it stopped, and enough of what it is to show it again
/// without asking anybody.
public struct WatchEntry: Hashable, Sendable {
    public let playable: Playable
    /// The film, or the episode's series. Nil for a file played by its
    /// address, which no screen lists.
    public let title: Title?
    public let episode: Episode?
    /// Where it stopped, in seconds; 0 once `watched`.
    public var position: Double
    public var duration: Double
    /// Played to its credits.
    public var watched: Bool
    public var at: Date
    /// The release it played from. The next episode prefers the same one.
    public var release: String?

    public init(playable: Playable, title: Title? = nil, episode: Episode? = nil, position: Double, duration: Double,
                watched: Bool = false, at: Date, release: String? = nil) {
        self.playable = playable
        self.title = title
        self.episode = episode
        self.position = position
        self.duration = duration
        self.watched = watched
        self.at = at
        self.release = release
    }

    /// Where a new play of it begins; nil for the start.
    public var resumePosition: Double? {
        !watched && position > 0 ? position : nil
    }

    /// How much of it has played, 0 to 1.
    public var fraction: Double {
        if watched { return 1 }
        return duration > 0 ? min(1, max(0, position / duration)) : 0
    }

    public var secondsLeft: Double? {
        duration > 0 && !watched ? max(0, duration - position) : nil
    }
}
