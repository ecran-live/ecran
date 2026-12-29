import Foundation

/// What somebody chose to hear and to read for a film or a series, and
/// when.
public struct KeptTrackChoice: Equatable, Sendable {
    /// The film's id, or the series' for its episodes.
    public let titleID: String
    public let choice: TrackChoice
    /// When it was chosen, by this device's clock.
    public let at: Date

    public init(titleID: String, choice: TrackChoice, at: Date) {
        self.titleID = titleID
        self.choice = choice
        self.at = at
    }
}

/// What a profile chose once and means on every device of theirs, as a
/// server keeps it and as a device says it: which subtitles are on by
/// themselves, how they are drawn, whether intros are gone past by
/// themselves, and the tracks chosen a title. Each of the first three is
/// there where there is something to say, with a moment of its own: a
/// size chosen on one device does not undo a language chosen on another.
public struct Choices: Equatable, Sendable {
    /// Something that was chosen, and when, by this device's clock.
    public struct Chosen<Value: Equatable & Sendable>: Equatable, Sendable {
        public let value: Value
        public let at: Date

        public init(_ value: Value, at: Date) {
            self.value = value
            self.at = at
        }
    }

    public var subtitles: Chosen<SubtitleLanguage>?
    public var look: Chosen<SubtitleLook>?
    public var skipsIntros: Chosen<Bool>?
    /// When its people cleared what they chose for their titles: every
    /// track chosen up to then is gone, on every device. It names no
    /// title.
    public var cleared: Date?
    public var tracks: [KeptTrackChoice]

    public init(subtitles: Chosen<SubtitleLanguage>? = nil, look: Chosen<SubtitleLook>? = nil, skipsIntros: Chosen<Bool>? = nil,
                cleared: Date? = nil, tracks: [KeptTrackChoice] = []) {
        self.subtitles = subtitles
        self.look = look
        self.skipsIntros = skipsIntros
        self.cleared = cleared
        self.tracks = tracks
    }

    /// Nothing is said.
    public var isEmpty: Bool {
        subtitles == nil && look == nil && skipsIntros == nil && cleared == nil && tracks.isEmpty
    }
}

/// What a server says changed of a profile's choices since a mark.
public struct ChoicesChanged: Equatable, Sendable {
    /// What changed; everything there is where `whole`.
    public let choices: Choices
    /// The server's own word for where this device now stands: said back
    /// as it came, and read by nobody here.
    public let mark: String
    /// The mark that was said was none the server knows, or none was
    /// said: this is everything it has, and it is to be told what this
    /// device has that is later.
    public let whole: Bool

    public init(choices: Choices, mark: String, whole: Bool) {
        self.choices = choices
        self.mark = mark
        self.whole = whole
    }
}

/// What a profile chose, as a server keeps it: the same on every device
/// of the home, or of the guest, this device is of. `StandingRefusal`
/// where a device has something to do about a refusal.
public protocol ChoiceKeeping: Sendable {
    /// What tells this server from another, and opens nothing
    /// (`ProfileKeeping.server`).
    var server: String { get }
    /// The tracks of how many titles are told at once.
    var tracksAtOnce: Int { get }
    /// Whether the server keeps these tracks at all: it knows a title by
    /// an id of the catalogue's, and a track by words within the
    /// contract's bounds.
    func keeps(_ tracks: KeptTrackChoice) -> Bool
    /// Whether the server keeps this language of the subtitles that are
    /// on by themselves.
    func keeps(_ language: SubtitleLanguage) -> Bool
    /// Choices said, of the profile with this id: each is kept unless the
    /// server has of the same as late or later.
    func tell(_ choices: Choices, of profile: String) async throws
    /// What changed since a mark; everything with none.
    func changed(since mark: String?, of profile: String) async throws -> ChoicesChanged
}

/// What a device keeps of telling a server what a profile chose.
public struct ChoiceTelling: Equatable, Sendable {
    /// When something was chosen as this device has it, and whether the
    /// server heard of it.
    public struct Moment: Equatable, Sendable {
        public var at: Date
        public var told: Bool

        public init(at: Date, told: Bool) {
            self.at = at
            self.told = told
        }
    }

    /// The server the rest is about (`ChoiceKeeping.server`); nil: none
    /// was told yet.
    public var server: String?
    /// The mark that server handed over with its last answer.
    public var mark: String?
    /// When each was chosen; nil: nobody chose here, and no server said.
    public var subtitles: Moment?
    public var look: Moment?
    public var intros: Moment?
    /// When what was chosen for the titles was last cleared.
    public var cleared: Moment?
    /// Every track chosen on this device up to this moment was told.
    public var tracksToldUpTo: Date?

    public init(server: String? = nil, mark: String? = nil, subtitles: Moment? = nil, look: Moment? = nil, intros: Moment? = nil,
                cleared: Moment? = nil, tracksToldUpTo: Date? = nil) {
        self.server = server
        self.mark = mark
        self.subtitles = subtitles
        self.look = look
        self.intros = intros
        self.cleared = cleared
        self.tracksToldUpTo = tracksToldUpTo
    }
}

public protocol ChoiceTellingStore: Sendable {
    func load() -> ChoiceTelling
    func save(_ telling: ChoiceTelling)
    func forget()
}
