import Foundation

/// One line of what a server says a profile has to go on with: a film or
/// an episode, with what the catalogue has to draw it by, and why it is
/// there. The sentence under it is the app's own.
public struct ContinuingLine: Equatable, Sendable {
    public enum Why: Equatable, Sendable {
        /// It was left at a second of its length, and goes on from there.
        case left(position: Double, duration: Double)
        /// It follows the episode that was played to its credits last.
        case next
        /// The same, first shown after the day that one was finished.
        case new
    }

    /// The film, or the episode's series: its name is empty, and it has
    /// no picture, where the catalogue says nothing of it.
    public let title: Title
    /// Nil for a film.
    public let episode: Episode?
    public let why: Why

    public init(title: Title, episode: Episode? = nil, why: Why) {
        self.title = title
        self.episode = episode
        self.why = why
    }
}

/// What a title's Play means for a profile, or what follows an episode,
/// as a server says it: numbers, and one word of why.
public struct NextPlay: Equatable, Sendable {
    public enum Why: Equatable, Sendable {
        /// It was left at a second of its length, and goes on from there.
        case left(position: Double, duration: Double)
        /// The episode after the one played to its credits last, or after
        /// the one asked of.
        case next
        /// Nothing of the title was played: from its beginning.
        case first
        /// It was watched to its end: the film, or the first episode, again.
        case again
    }

    public let why: Why
    /// The episode that plays, by its season and its number; nil for a film.
    public let episode: (season: Int, number: Int)?

    public init(why: Why, episode: (season: Int, number: Int)? = nil) {
        self.why = why
        self.episode = episode
    }

    public static func == (a: NextPlay, b: NextPlay) -> Bool {
        a.why == b.why && a.episode?.season == b.episode?.season && a.episode?.number == b.episode?.number
    }
}

/// What a press does, as a server says it for the profiles of the home,
/// or of the guest, this device is of: what one has to go on with, what
/// a title's Play means for it, what follows an episode, and what it has
/// finished. The server reads it from where the profile's films stand
/// and from its catalogue; an app draws the answer and words it, and
/// works none of it out.
///
/// Each throws `NoCatalogue` where the server has no catalogue to read
/// an order of episodes from, `StandingRefusal` where a device has
/// something to do about it, and a `Failure` for anything else.
public protocol NextKeeping: Sendable {
    /// The lines to go on with, in the order they are drawn in.
    func continuing(of profile: String) async throws -> [ContinuingLine]
    /// What the title's Play means; with `after`, what follows that
    /// episode of it. Nil where nothing plays.
    func next(of title: Title, after episode: Episode?, for profile: String) async throws -> NextPlay?
    /// The films and the series that were finished, the one finished
    /// last first. A film the catalogue says nothing of has no name.
    func watched(of profile: String) async throws -> [Title]
}
