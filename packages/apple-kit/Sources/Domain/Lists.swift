import Foundation

/// A title on somebody's list ("My List"), and when it was put on: the
/// one put on last is the first of the list, on every device.
public struct ListEntry: Equatable, Sendable {
    public let title: Title
    /// When it was put on, by this device's clock.
    public let at: Date

    public init(title: Title, at: Date) {
        self.title = title
        self.at = at
    }
}

/// One title of a profile's list, as a server keeps it for every device
/// of the same home, or of the same guest: that it is on the list, or was
/// taken off it. It is what the contract calls a line of a list.
///
/// It carries an id and no name of anything: a device that is told one
/// asks the catalogue what the title is.
public struct ListLine: Equatable, Sendable {
    public enum State: Equatable, Sendable {
        /// The title is on the list.
        case on
        /// Somebody took it off: a device that still has it takes it off.
        case off
    }

    public let titleID: String
    public let kind: Title.Kind
    public let state: State
    /// When it was so, by this device's clock. A server is told how long
    /// ago that was and tells how long ago, never a moment.
    public let at: Date

    public init(titleID: String, kind: Title.Kind, state: State, at: Date) {
        self.titleID = titleID
        self.kind = kind
        self.state = state
        self.at = at
    }

    /// A title that is on a list, as a server is told it.
    public init(_ entry: ListEntry) {
        self.init(titleID: entry.title.id, kind: entry.title.kind, state: .on, at: entry.at)
    }
}

/// What a server says changed of a profile's list since a mark.
public struct ListChanged: Equatable, Sendable {
    /// The lines that changed; all there are where `whole`.
    public let lines: [ListLine]
    /// The server's own word for where this device now stands: said back
    /// as it came, and read by nobody here.
    public let mark: String
    /// The mark that was said was none the server knows, or none was
    /// said: these are all the lines it has, and it is to be told what
    /// this device has that is later.
    public let whole: Bool

    public init(lines: [ListLine], mark: String, whole: Bool) {
        self.lines = lines
        self.mark = mark
        self.whole = whole
    }
}

/// A profile's list, as a server keeps it: the same on every device of
/// the home, or of the guest, this device is of. A title put on the list
/// on one is on the list on another. `StandingRefusal` where a device
/// has something to do about a refusal.
public protocol ListKeeping: Sendable {
    /// What tells this server from another, and opens nothing
    /// (`ProfileKeeping.server`).
    var server: String { get }
    /// How many lines are told at once.
    var atOnce: Int { get }
    /// Whether the server keeps a line of this title at all: it knows a
    /// title by an id of the catalogue's and by nothing else.
    func keeps(_ titleID: String) -> Bool
    /// Lines said, of the profile with this id: each is kept unless the
    /// server has of the same title as late or later.
    func tell(_ lines: [ListLine], of profile: String) async throws
    /// What changed since a mark; everything with none.
    func changed(since mark: String?, of profile: String) async throws -> ListChanged
}

/// What a device keeps of telling a server a profile's list.
public struct ListTelling: Equatable, Sendable {
    /// A title taken off here that the server has not heard of.
    public struct TakenOff: Equatable, Sendable {
        public let titleID: String
        public let kind: Title.Kind
        public let at: Date

        public init(titleID: String, kind: Title.Kind, at: Date) {
            self.titleID = titleID
            self.kind = kind
            self.at = at
        }
    }

    /// The server the rest is about (`ListKeeping.server`); nil: none
    /// was told yet.
    public var server: String?
    /// The mark that server handed over with its last answer.
    public var mark: String?
    /// Every title put on this device's list up to this moment was told.
    public var toldUpTo: Date?
    public var takenOff: [TakenOff]

    public init(server: String? = nil, mark: String? = nil, toldUpTo: Date? = nil, takenOff: [TakenOff] = []) {
        self.server = server
        self.mark = mark
        self.toldUpTo = toldUpTo
        self.takenOff = takenOff
    }
}

public protocol ListTellingStore: Sendable {
    func load() -> ListTelling
    func save(_ telling: ListTelling)
    func forget()
}
