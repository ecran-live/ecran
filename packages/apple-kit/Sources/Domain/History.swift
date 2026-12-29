import Foundation

/// One play of a film or an episode by a profile, as a server's history
/// of that profile has it: what it was, how far it went, when it began,
/// and which of its people's devices it was on.
///
/// The server makes a line of what the device that plays tells of the
/// play (`Standing.here`). It carries an id and numbers and no name of a
/// title: a device that is told one asks the catalogue what the title is.
public struct HistoryLine: Equatable, Sendable, Identifiable {
    /// How far a play went.
    public enum Reach: Equatable, Sendable {
        /// It was left at a second of the film's or the episode's length.
        case left(position: Double, duration: Double)
        /// It went to its credits; `duration` where the device that
        /// played it knew how long it is.
        case watched(duration: Double?)
    }

    /// The device a play was on, as it is called today.
    public struct Device: Equatable, Sendable {
        public let name: String
        /// The word it gave for what it runs: "tvos", "macos".
        public let platform: String?

        public init(name: String, platform: String? = nil) {
            self.name = name
            self.platform = platform
        }
    }

    /// The server's own word for the line: said back to have it forgotten.
    public let id: String
    public let playable: Playable
    public let reach: Reach
    /// When the play began, by this device's clock: a server says how
    /// long ago, and never a moment.
    public let began: Date
    /// Nil for a device that is no longer paired: the server keeps
    /// nothing of it to say.
    public let device: Device?
    /// It played on this device.
    public let here: Bool

    public init(id: String, playable: Playable, reach: Reach, began: Date, device: Device? = nil, here: Bool = false) {
        self.id = id
        self.playable = playable
        self.reach = reach
        self.began = began
        self.device = device
        self.here = here
    }
}

/// So many lines of a profile's history as a server tells at once, the
/// one that began last first.
public struct HistoryPage: Equatable, Sendable {
    public let lines: [HistoryLine]
    /// The server's own word for the lines before these, said back as it
    /// came; nil where these are the last.
    public let more: String?

    public init(lines: [HistoryLine], more: String? = nil) {
        self.lines = lines
        self.more = more
    }
}

/// The history of a profile's plays, as a server keeps it for the home,
/// or the guest, this device is of. **A device keeps none of it**: it is
/// asked for when its page is opened, so that a line somebody forgot is
/// gone from every device at once.
///
/// Each throws `StandingRefusal` where a device has something to do about
/// it, as for where a film stands.
public protocol HistoryKeeping: Sendable {
    /// The lines from the newest, or the ones before a mark an earlier
    /// page handed over.
    func page(before mark: String?, of profile: String) async throws -> HistoryPage
    /// One play taken out. Where its film stands is another thing, and
    /// stays. One that is not there is no failure.
    func forget(line id: String, of profile: String) async throws
    /// Every play taken out.
    func forgetAll(of profile: String) async throws
}
