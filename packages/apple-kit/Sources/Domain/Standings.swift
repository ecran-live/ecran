import Foundation

/// How a film or an episode stands for a profile, as a server keeps it
/// for every device of the same home, or of the same guest: left at a
/// second of its length, watched, or forgotten. It is what the contract
/// calls a place; here a place is where a file was read (`FilePlaces`),
/// so this has another word.
///
/// It carries an id and numbers, and no name of anything: a device that
/// is told one asks the catalogue what the title is.
public struct Standing: Equatable, Sendable {
    public enum State: Equatable, Sendable {
        /// It stands at a second of its length, to go on from.
        case left(position: Double, duration: Double)
        /// It was played to its credits; `duration` where the device
        /// that said so knew how long it is.
        case watched(duration: Double?)
        /// Its people took it out: there is nothing to go on from.
        case forgotten
    }

    public let playable: Playable
    public let state: State
    /// When it was so, by this device's clock. A server is told how long
    /// ago that was and tells how long ago, never a moment: a clock that
    /// is wrong puts no place before another's.
    public let at: Date
    /// This device plays it itself: its own play left it so. A server
    /// makes a line of the profile's history of that, which names this
    /// device. Never said of what this device knew before, or was told
    /// from elsewhere, and never by a server.
    public let here: Bool

    public init(playable: Playable, state: State, at: Date, here: Bool = false) {
        self.playable = playable
        self.state = state
        self.at = at
        self.here = here
    }

    /// What an entry of this device's history says to a server; nil for
    /// one that says nothing a server keeps: a position with no length to
    /// hold it to, as the positions kept before there was a history are.
    /// `here`: the entry is this device's own play's.
    public init?(_ entry: WatchEntry, here: Bool = false) {
        if entry.watched {
            self.init(playable: entry.playable, state: .watched(duration: entry.duration > 0 ? entry.duration : nil), at: entry.at, here: here)
        } else if entry.position > 0, entry.duration > 0, entry.position <= entry.duration {
            self.init(playable: entry.playable, state: .left(position: entry.position, duration: entry.duration), at: entry.at, here: here)
        } else {
            return nil
        }
    }
}

/// What a server says changed of a profile's standings since a mark.
public struct StandingsChanged: Equatable, Sendable {
    /// Those that changed; all there are where `whole`.
    public let standings: [Standing]
    /// The server's own word for where this device now stands: said back
    /// as it came, and read by nobody here.
    public let mark: String
    /// The mark that was said was none the server knows, or none was
    /// said: these are all the standings it has, and it is to be told
    /// what this device has that is later.
    public let whole: Bool

    public init(standings: [Standing], mark: String, whole: Bool) {
        self.standings = standings
        self.mark = mark
        self.whole = whole
    }
}

/// Where the films and episodes of a profile stand, as a server keeps
/// it: the same on every device of the home, or of the guest, this
/// device is of. What was left on one goes on at its minute on another.
public protocol StandingKeeping: Sendable {
    /// What tells this server from another, and opens nothing
    /// (`ProfileKeeping.server`).
    var server: String { get }
    /// How many standings are told at once.
    var atOnce: Int { get }
    /// Whether the server keeps a standing of this at all: it knows a
    /// title by an id of the catalogue's and by nothing else.
    func keeps(_ playable: Playable) -> Bool
    /// Standings said, of the profile with this id: each is kept unless
    /// the server has of the same film or episode as late or later.
    /// `StandingRefusal` where a device has something to do about it.
    func tell(_ standings: [Standing], of profile: String) async throws
    /// What changed since a mark; everything with none.
    func changed(since mark: String?, of profile: String) async throws -> StandingsChanged
}

/// Why a server did not take, or give, what it keeps of a profile (its
/// standings, its list, what it chose), where the device goes on by
/// itself.
public enum StandingRefusal: Error, Equatable, Sendable {
    /// A guest told more than a guest may: it is told later.
    case busy
    /// The server has no such profile for this device: who watches is
    /// asked again.
    case noSuchProfile
}

/// What a device keeps of telling a server where a profile's films
/// stand.
public struct StandingTelling: Equatable, Sendable {
    /// A film or an episode taken out here that the server has not heard
    /// of.
    public struct Forgotten: Equatable, Sendable {
        public let playable: Playable
        public let at: Date

        public init(playable: Playable, at: Date) {
            self.playable = playable
            self.at = at
        }
    }

    /// The server the rest is about (`StandingKeeping.server`); nil: none
    /// was told yet.
    public var server: String?
    /// The mark that server handed over with its last answer.
    public var mark: String?
    /// Everything in this device's history up to this moment was told.
    public var toldUpTo: Date?
    public var forgotten: [Forgotten]
    /// What this device's own play left of a film or an episode that the
    /// server has not heard of, by when it was so: told, it says that it
    /// played here, and the server's history has its line. It is kept so
    /// that a play whose last word could not be told is still a play when
    /// the app is opened again.
    public var played: [Playable: Date]

    public init(server: String? = nil, mark: String? = nil, toldUpTo: Date? = nil, forgotten: [Forgotten] = [], played: [Playable: Date] = [:]) {
        self.server = server
        self.mark = mark
        self.toldUpTo = toldUpTo
        self.forgotten = forgotten
        self.played = played
    }
}

public protocol StandingTellingStore: Sendable {
    func load() -> StandingTelling
    func save(_ telling: StandingTelling)
    func forget()
}

/// A play's moments told to several at once: the service the history is
/// shared with, and the server that keeps where its people's films stand.
public struct PlayTellings: PlayTelling {
    private let all: [any PlayTelling]

    public init(_ all: [(any PlayTelling)?]) {
        self.all = all.compactMap { $0 }
    }

    public func tell(_ moment: SharedMoment, of play: SharedPlay, at: Date) {
        for one in all { one.tell(moment, of: play, at: at) }
    }
}
