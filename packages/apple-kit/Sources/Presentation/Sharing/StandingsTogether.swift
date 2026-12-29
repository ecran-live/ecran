import Domain
import Foundation

/// Keeps where one profile's films and episodes stand on this device
/// together with what a server keeps of it for every device of the same
/// home, or of the same guest: what was left here goes on at its minute
/// there, and the other way.
///
/// **This device's own history is what its screens read, and a play
/// never waits for the server.** What is recorded or taken out through
/// `told` is so here at once and told behind it; what could not be told
/// is told at the next chance, by one rule: everything in the history
/// that is newer than what was told last.
///
/// - **While a film plays the server is told now and again** (`tellEvery`),
///   and at once when the play stands: paused, left, or closed.
/// - **What this device's own play left says so** (`Standing.here`), and
///   the server's history of the profile has a line of it. What this
///   device knew before it met the server, and what it was told by the
///   server or read from elsewhere, does not: it was no play here.
/// - **A look asks what changed since the server's mark** (`every` apart
///   at the least, one at a time), and each standing is judged as a play
///   on another device is (`ElsewhereRule`): what this device knows as
///   lately or later stands.
/// - **Only "forgotten" takes something out here.** What is merely not
///   in an answer says nothing.
/// - **A server that does not know this device's mark** began anew or
///   lost what it had: it answers with everything, and is told again
///   everything this device has. The later of the two stands at both.
///
/// The catalogue is asked what each title is (its picture, its
/// episodes): the server keeps an id, and no name.
public actor StandingsTogether {
    /// Looks are this far apart at the least.
    static let every: TimeInterval = 60
    /// While a film plays, the server is told this often.
    static let tellEvery: TimeInterval = 30

    public struct Outcome: Equatable, Sendable {
        /// Films and episodes now in the history from the server.
        public var taken = 0
        /// Taken out here because their people took them out elsewhere.
        public var forgotten = 0
        public var knownHere = 0
        public var notListed = 0
        public var noPlace = 0
        /// The catalogue could not be asked what a title is: it is asked
        /// again at the next look.
        public var notRead = 0

        public var changedTheHistory: Bool { taken > 0 || forgotten > 0 }
    }

    private let keeping: any StandingKeeping
    private let profile: String
    /// The device's own history, which nothing here tells of.
    private let history: any WatchHistory
    private let kept: any StandingTellingStore
    private let catalogue: any Catalogue
    private let log: any EventLog
    private let now: @Sendable () -> Date
    private var telling: StandingTelling
    private var looked: Date?
    private var looking: Task<Outcome, Never>?
    private var sending: Task<Void, Never>?
    /// Something was to be told while a telling ran.
    private var again = false
    /// When each film or episode was last told in this run, and whether
    /// as watched.
    private var lastTold: [Playable: (at: Date, watched: Bool)] = [:]
    /// The plays that stand: every word of theirs is told at once.
    private var stands: Set<Playable> = []
    /// What was taken from the server, by when it was so: it is not told
    /// back.
    private var theirs: [Playable: Date] = [:]
    /// When the server last could not be told: it is not tried again at
    /// once for every word of a play that goes on.
    private var failed: Date?

    /// `profile`: the id the server knows the profile by. `history`: the
    /// device's own; the screens are handed `told` in its place.
    public init(keeping: any StandingKeeping, profile: String, history: any WatchHistory, kept: any StandingTellingStore,
                catalogue: any Catalogue, log: any EventLog, now: @escaping @Sendable () -> Date = { Date() }) {
        self.keeping = keeping
        self.profile = profile
        self.history = history
        self.kept = kept
        self.catalogue = catalogue
        self.log = log
        self.now = now
        telling = kept.load()
    }

    /// The history as the screens and a play are handed it: the device's
    /// own, with what is recorded or taken out through it told behind.
    public nonisolated var told: any WatchHistory {
        ToldHistory(own: history, together: self, now: now)
    }

    /// Where a play says that it stands, or goes on.
    public nonisolated var plays: any PlayTelling {
        ToldPlays(together: self)
    }

    /// Looks, unless it did lately (`anyway`: the app came to the front,
    /// or a play ended). What it changed in the history.
    @discardableResult
    public func look(anyway: Bool = false) async -> Outcome {
        if let looking { return await looking.value }
        if !anyway, let looked, now().timeIntervalSince(looked) < Self.every { return Outcome() }
        looked = now()
        let task = Task { await read() }
        looking = task
        let outcome = await task.value
        looking = nil
        return outcome
    }

    /// Everything this device has to tell is told now, or given up on
    /// until the next chance: for whoever asks the server, right after,
    /// what it makes of where the films stand.
    public func tellNow() async {
        send()
        await settled()
    }

    /// Everything that was to be told has been, or was given up on until
    /// the next chance. For a test.
    public func settled() async {
        while let task = sending { await task.value }
    }

    // MARK: what a play and the screens say

    /// What is recorded through `told` is a play's: nothing else writes
    /// there.
    fileprivate func recorded(_ entry: WatchEntry) {
        if keeping.keeps(entry.playable) {
            telling.played[entry.playable] = entry.at
            kept.save(telling)
        }
        let last = lastTold[entry.playable]
        let due = last.map { $0.watched != entry.watched || now().timeIntervalSince($0.at) >= Self.tellEvery } ?? true
        let waits = failed.map { now().timeIntervalSince($0) < Self.tellEvery } ?? false
        guard stands.contains(entry.playable) || (due && !waits) else { return }
        send()
    }

    fileprivate func forgot(_ playables: [Playable], at: Date) {
        let known = playables.filter { keeping.keeps($0) }
        guard !known.isEmpty else { return }
        telling.forgotten.removeAll { known.contains($0.playable) }
        telling.forgotten += known.map { StandingTelling.Forgotten(playable: $0, at: at) }
        for playable in known { telling.played[playable] = nil }
        kept.save(telling)
        send()
    }

    fileprivate func moment(_ moment: SharedMoment, of playable: Playable) {
        switch moment {
        case .playing:
            stands.remove(playable)
        case .left, .finished:
            // Its place is this play's last word for now: told at once,
            // and so is whatever it says while it stands.
            stands.insert(playable)
            send()
        }
    }

    // MARK: telling

    private func send() {
        guard sending == nil else {
            again = true
            return
        }
        sending = Task {
            // A server that could not be told is not asked again at once.
            var told = true
            repeat {
                again = false
                told = await tellTheUntold()
            } while again && told
            sending = nil
        }
    }

    /// To a server that was never told, everything is news and nothing
    /// that was taken out for another.
    private func meet() {
        guard let known = telling.server, known != keeping.server else { return }
        telling = StandingTelling()
        theirs = [:]
    }

    /// The oldest first, so many at once: what was taken out here, and
    /// everything in the history newer than what was told last. False
    /// where the server could not be told.
    private func tellTheUntold() async -> Bool {
        meet()
        let since = telling.toldUpTo
        let entries = history.entries().filter { entry in since.map { entry.at > $0 } ?? true }
        var untold = telling.forgotten.map { (standing: Standing(playable: $0.playable, state: .forgotten, at: $0.at), entry: WatchEntry?.none) }
        for entry in entries where keeping.keeps(entry.playable) && theirs[entry.playable] != entry.at {
            guard let standing = Standing(entry, here: isPlayedHere(entry)) else { continue }
            untold.append((standing, entry))
        }
        untold.sort { $0.standing.at < $1.standing.at }
        var count = 0
        var first = 0
        while first < untold.count {
            let some = Array(untold[first..<min(first + keeping.atOnce, untold.count)])
            do {
                try await keeping.tell(some.map(\.standing), of: profile)
            } catch {
                failed = now()
                log.note("places: the server was not told where \(untold.count - count) film(s) and episode(s) stand: \(Self.why(error)) They are told at the next chance")
                return false
            }
            failed = nil
            let at = now()
            for one in some {
                if let entry = one.entry {
                    lastTold[entry.playable] = (at, entry.watched)
                    telling.toldUpTo = max(telling.toldUpTo ?? entry.at, entry.at)
                    // The server heard of this play up to here.
                    if isPlayedHere(entry) { telling.played[entry.playable] = nil }
                } else {
                    telling.forgotten.removeAll { $0.playable == one.standing.playable && $0.at == one.standing.at }
                }
            }
            telling.server = keeping.server
            kept.save(telling)
            count += some.count
            first += some.count
        }
        // What a server keeps no standing of is not asked about again.
        if let newest = entries.map(\.at).max(), newest > (telling.toldUpTo ?? .distantPast) {
            telling.toldUpTo = newest
            telling.server = keeping.server
            kept.save(telling)
        }
        if count > 1 { log.note("places: the server was told where \(count) films and episodes stand") }
        return true
    }

    /// Whether an entry of the history is what this device's own play
    /// left, and the server has not heard: the moments are the same but
    /// for how each was written down.
    private func isPlayedHere(_ entry: WatchEntry) -> Bool {
        telling.played[entry.playable].map { abs($0.timeIntervalSince(entry.at)) < 1 } ?? false
    }

    // MARK: looking

    private func read() async -> Outcome {
        var outcome = Outcome()
        send()
        await settled()
        do {
            meet()
            let had = telling.mark
            let answer = try await keeping.changed(since: had, of: profile)
            let taken = await take(answer.standings, into: &outcome)
            // A title the catalogue could not be asked about is asked for
            // again: the mark stays where it was.
            if outcome.notRead == 0 { telling.mark = answer.mark }
            telling.server = keeping.server
            let lost = answer.whole && had != nil
            if lost {
                // The server began anew, or lost what it had: it is told
                // everything this device has, and keeps the later,
                // but for what it said this very moment.
                telling.toldUpTo = nil
                theirs = taken
            }
            kept.save(telling)
            if lost {
                log.note("places: the server did not know where this device had read to: it is told everything this device has")
                send()
            }
            if !answer.standings.isEmpty {
                log.note("places: \(answer.standings.count) changed on the server since the last look: \(outcome.taken) taken into this device's history, "
                    + "\(outcome.forgotten) taken out of it, \(outcome.knownHere) known here already, "
                    + "\(outcome.notListed) of episodes the catalogue does not list, \(outcome.noPlace) too early to matter, "
                    + "\(outcome.notRead) of titles the catalogue could not be asked about")
            }
        } catch {
            log.note("places: the server was not asked what changed: \(Self.why(error))")
        }
        return outcome
    }

    /// The oldest first, so that the newest word of a title is the last
    /// one kept.
    /// What was taken, by when it was so.
    private func take(_ standings: [Standing], into outcome: inout Outcome) async -> [Playable: Date] {
        var taken: [Playable: Date] = [:]
        var details: [String: TitleDetail] = [:]
        for standing in standings.sorted(by: { $0.at < $1.at }) {
            let playable = standing.playable
            let local = history.entry(of: playable)
            let early = standing.at.addingTimeInterval(-ElsewhereRule.sameWithin)
            // What this device knows as lately or later stands: a place of
            // its own, or that it took the title out.
            if let local, local.at >= early {
                outcome.knownHere += 1
                continue
            }
            if telling.forgotten.contains(where: { $0.playable == playable && $0.at >= early }) {
                outcome.knownHere += 1
                continue
            }
            let play: PlayedElsewhere
            var length: Double?
            switch standing.state {
            case .forgotten:
                if local != nil {
                    history.forget(playable)
                    outcome.forgotten += 1
                }
                continue
            case .left(let position, let duration):
                play = PlayedElsewhere(playable: playable, name: "", state: .left(part: position / duration, runtime: duration), at: standing.at)
            case .watched(let duration):
                play = PlayedElsewhere(playable: playable, name: "", state: .finished, at: standing.at)
                length = duration
            }
            let id = playable.titleID
            if details[id] == nil {
                let isSeries: Bool
                if case .episode = playable { isSeries = true } else { isSeries = false }
                guard let detail = try? await catalogue.detail(of: Title(id: id, kind: isSeries ? .series : .film, name: "")) else {
                    outcome.notRead += 1
                    continue
                }
                details[id] = detail
            }
            guard let detail = details[id] else { continue }
            switch ElsewhereRule.verdict(on: play, local: local, detail: detail) {
            case .keep(var entry):
                if entry.duration <= 0, let length { entry.duration = length }
                history.record(entry)
                theirs[playable] = entry.at
                taken[playable] = entry.at
                // What stands now is another device's play, not this one's.
                telling.played[playable] = nil
                outcome.taken += 1
            case .knownHere: outcome.knownHere += 1
            case .notListed: outcome.notListed += 1
            case .noPlace: outcome.noPlace += 1
            }
        }
        return taken
    }

    private static func why(_ error: any Error) -> String {
        switch error {
        case StandingRefusal.busy: return "a guest told more than a guest may."
        case StandingRefusal.noSuchProfile: return "the server has no such profile."
        default: return (error as? Failure)?.message ?? "the request failed."
        }
    }
}

/// The device's own history, with what is recorded or taken out through
/// it told to the server behind it.
private final class ToldHistory: WatchHistory, @unchecked Sendable {
    private let own: any WatchHistory
    private let together: StandingsTogether
    private let now: @Sendable () -> Date

    init(own: any WatchHistory, together: StandingsTogether, now: @escaping @Sendable () -> Date) {
        self.own = own
        self.together = together
        self.now = now
    }

    func entries() -> [WatchEntry] { own.entries() }
    func entry(of playable: Playable) -> WatchEntry? { own.entry(of: playable) }

    func record(_ entry: WatchEntry) {
        own.record(entry)
        Task { [together] in await together.recorded(entry) }
    }

    func forget(_ playable: Playable) {
        own.forget(playable)
        let at = now()
        Task { [together] in await together.forgot([playable], at: at) }
    }

    /// Everything that was here is taken out, and its people's other
    /// devices are to hear of each.
    func forgetAll() {
        let all = own.entries().map(\.playable)
        own.forgetAll()
        let at = now()
        Task { [together] in await together.forgot(all, at: at) }
    }
}

/// A play's moments, for the server: that it stands, or goes on.
private struct ToldPlays: PlayTelling {
    let together: StandingsTogether

    func tell(_ moment: SharedMoment, of play: SharedPlay, at: Date) {
        Task { [together] in await together.moment(moment, of: play.playable) }
    }
}
