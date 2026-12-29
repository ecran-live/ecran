import Foundation

// Playback, in the app's own words. The engine behind the
// `PlaybackEngine` port reports facts; what they mean (the start gate, a
// stall, what the screen says) is decided by the player's screen model.

/// What somebody chose to watch, before the app knows from which
/// release: a film, or one episode of a series.
public struct PlayIntent: Hashable, Sendable {
    public let playable: Playable
    /// The film, or the episode's series.
    public let title: Title
    public let episode: Episode?
    /// A version chosen already; nil: the app picks one when it plays.
    public let row: StreamRow?
    /// From the beginning, whatever was kept of an earlier play.
    public let fromStart: Bool
    /// Who chose `row`: false, somebody by hand on the Versions page;
    /// true, the app, ahead of time, for the episode that follows the
    /// one playing (the server was asked then, and is not asked again).
    public let rowWasPrepared: Bool

    public init(title: Title, episode: Episode? = nil, row: StreamRow? = nil, fromStart: Bool = false) {
        self.title = title
        self.episode = episode
        self.row = row
        self.fromStart = fromStart
        rowWasPrepared = false
        playable = episode?.playable ?? .film(titleID: title.id)
    }

    /// The same film or episode on a version the app took for it ahead
    /// of its play.
    public func prepared(with row: StreamRow) -> PlayIntent {
        PlayIntent(playable: playable, title: title, episode: episode, row: row, fromStart: fromStart, rowWasPrepared: true)
    }

    /// The same film or episode with no version taken: its play asks
    /// the server, as a press of Play does.
    public func unprepared() -> PlayIntent {
        PlayIntent(playable: playable, title: title, episode: episode, row: nil, fromStart: fromStart, rowWasPrepared: false)
    }

    private init(playable: Playable, title: Title, episode: Episode?, row: StreamRow?, fromStart: Bool, rowWasPrepared: Bool) {
        self.playable = playable
        self.title = title
        self.episode = episode
        self.row = row
        self.fromStart = fromStart
        self.rowWasPrepared = rowWasPrepared
    }

    /// A file by its address, as a row nobody listed.
    public init(playable: Playable, title: Title, row: StreamRow, fromStart: Bool = false) {
        self.playable = playable
        self.title = title
        self.row = row
        episode = nil
        self.fromStart = fromStart
        rowWasPrepared = false
    }

    /// What the player and the system call it: "Friends · S10 · E1".
    public var heading: String {
        episode?.heading(in: title) ?? title.name
    }
}

/// What the player is asked to play: one row of one film or episode.
public struct PlaybackRequest: Hashable, Sendable {
    public let playable: Playable
    /// Its URL may hold what opens the server: never shown, never logged.
    public let row: StreamRow
    /// What the screen and the system call it: "Friends · S10 · E1".
    public let heading: String
    /// The film, or the episode's series, when the catalogue knows it:
    /// what the screens that remember a play show it with.
    public let title: Title?
    public let episode: Episode?
    /// From the beginning, whatever was kept of an earlier play.
    public let fromStart: Bool
    /// Which version this is of those tried for one press of Play: 1,
    /// the first; more, the ones before it did not start.
    public let attempt: Int

    public init(playable: Playable, row: StreamRow, heading: String, title: Title? = nil, episode: Episode? = nil,
                fromStart: Bool = false, attempt: Int = 1) {
        self.playable = playable
        self.row = row
        self.heading = heading
        self.title = title
        self.episode = episode
        self.fromStart = fromStart
        self.attempt = attempt
    }

    /// The same play of the same file, as the server listed it again:
    /// its address is new, and nothing else is.
    public func listedAgain(as row: StreamRow) -> PlaybackRequest {
        PlaybackRequest(playable: playable, row: row, heading: heading, title: title, episode: episode, fromStart: fromStart, attempt: attempt)
    }
}

/// What tells one file from another where its address cannot: the
/// server puts a new tag into every row's address each time it lists
/// them, so the same file has another address in the next list.
public struct FileKey: Hashable, Sendable {
    public let playable: Playable
    public let delivery: StreamRow.Delivery
    public let release: String
    /// The file the server picked in the release, where it says.
    public let fileName: String?
    public let fileBytes: Int64?

    public init(playable: Playable, row: StreamRow) {
        self.playable = playable
        delivery = row.delivery
        release = row.release
        fileName = row.fileName
        fileBytes = row.fileBytes
    }
}

extension PlaybackRequest {
    /// Which file this plays, whatever its address is today.
    public var fileKey: FileKey { FileKey(playable: playable, row: row) }
}

/// The engine's once-a-second account of the file and the download.
public struct EngineSample: Equatable, Sendable {
    /// Seconds of video available past the playback position.
    public var ahead: Double?
    public var localBytes: Int64
    public var sizeBytes: Int64?
    public var bytesPerSecond: Double
    /// Seconds of the film that arrive in a second of the clock, by the
    /// file's average bitrate: 9 on a link that delivers nine times what
    /// the film plays. Nil where the file's size or its duration is not
    /// known.
    public var arriving: Double?
    /// What the download is waiting on, in the downloader's words ("the
    /// sources", "the link", …); nil when it waits on nothing.
    public var waitingOn: String?
    /// The whole file is local.
    public var complete: Bool
    /// The file is too large for this device and is here a part at a time;
    /// it is never whole.
    public var inParts: Bool
    /// As much of it is here as may be: nothing is fetched for now.
    public var resting: Bool
    /// The player is in a read that waits for bytes not yet local.
    public var readBlocked: Bool
    public var blockedFor: Double
    public var durationKnown: Bool
    public var connections: Int
    public var hangs: Int
    /// How long the server took to begin its answer to the download's
    /// last finished request, in milliseconds; nil until one has.
    public var answeredInMs: Double?
    /// The file kept ready for the play that follows (the next
    /// episode), while there is one on the device.
    public var kept: Kept?

    /// How much of a kept file is on the device.
    public struct Kept: Equatable, Sendable {
        public var localBytes: Int64
        public var sizeBytes: Int64?
        public var complete: Bool

        public init(localBytes: Int64, sizeBytes: Int64?, complete: Bool) {
            self.localBytes = localBytes
            self.sizeBytes = sizeBytes
            self.complete = complete
        }
    }

    public init(ahead: Double? = nil, localBytes: Int64 = 0, sizeBytes: Int64? = nil, bytesPerSecond: Double = 0,
                arriving: Double? = nil, waitingOn: String? = nil, complete: Bool = false, inParts: Bool = false, resting: Bool = false, readBlocked: Bool = false, blockedFor: Double = 0,
                durationKnown: Bool = false, connections: Int = 0, hangs: Int = 0, answeredInMs: Double? = nil,
                kept: Kept? = nil) {
        self.ahead = ahead
        self.localBytes = localBytes
        self.sizeBytes = sizeBytes
        self.bytesPerSecond = bytesPerSecond
        self.arriving = arriving
        self.waitingOn = waitingOn
        self.complete = complete
        self.inParts = inParts
        self.resting = resting
        self.readBlocked = readBlocked
        self.blockedFor = blockedFor
        self.durationKnown = durationKnown
        self.connections = connections
        self.hangs = hangs
        self.answeredInMs = answeredInMs
        self.kept = kept
    }
}

/// One fact from the engine.
public enum EngineEvent: Equatable, Sendable {
    /// The first frame is on the screen (and held, while the engine is paused).
    case firstFrame
    /// The playback position, in seconds, at every change.
    case position(Double)
    case duration(Double)
    /// The engine's pause switch, whoever moved it.
    case paused(Bool)
    /// The engine paused itself because its own cache ran dry, or resumed.
    case starved(Bool)
    /// The frame at a seek's target is ready.
    case seekLanded
    case endOfFile(Bool)
    /// Ten times a second: is a read waiting for bytes, and on what?
    case pulse(readBlocked: Bool, waitingOn: String?)
    case sample(EngineSample)
    /// The same facts between the seconds, a few times a second, while
    /// the first picture is held for the app's start gate: the gate is
    /// then not looked at up to a second late. No second has
    /// passed with one of these.
    case glance(EngineSample)
    /// The file's audio and subtitle tracks and which of them are on:
    /// once the file is loaded, and again whenever that changes.
    case tracks([MediaTrack])
    /// The file's own chapters, in its order, once the file is loaded.
    /// Empty for a file that has none.
    case chapters([Chapter])
    /// What the file's picture is (its rate, its range), once its first
    /// picture was decoded, and again should that change.
    case video(VideoFormat)
    /// Something worth a line in the log, in words, without a URL.
    case note(String)
    /// The server said why it sends nothing. `nothingHere`: not a byte
    /// of the file has come. After `ended` the engine waits: for the
    /// file's new address (`goOn`), or for the play to be over.
    case said(PlayWord, nothingHere: Bool)
    /// The play cannot go on; the sentence is for the screen.
    case failed(String)
}

/// An engine event and the moment it happened at its source: durations
/// are measured between these, not between their arrivals.
public struct TimedEngineEvent: Equatable, Sendable {
    public let at: Date
    public let event: EngineEvent

    public init(at: Date, _ event: EngineEvent) {
        self.at = at
        self.event = event
    }
}

/// A play or pause the system sent, not a press on the player's screen:
/// the TV set over HDMI-CEC, a phone's remote, the box going to sleep.
public enum SystemCommand: String, Equatable, Sendable {
    case play, pause, toggle
}

/// What the system around the player reports while a video is up.
public enum SystemEvent: Equatable, Sendable {
    case command(SystemCommand)
    /// The app became active, or resigned it (a wait meanwhile is no stall).
    case active(Bool)
    /// The app is in front again (true), or has gone into the
    /// background: the Apple TV's home screen, another app, sleep.
    case inFront(Bool)
    /// A line for the log: an audio route change, a memory warning.
    case note(String)
}
