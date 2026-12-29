import Domain
import Foundation

/// Keeps one profile's list ("My List") on this device together with what
/// a server keeps of it for every device of the same home, or of the same
/// guest: a title put on the list here is on the list there, and the
/// other way.
///
/// **This device's own list is what its screens read, and no page waits
/// for the server.** What is put on or taken off through `told` is so
/// here at once and told behind it; what could not be told is told at the
/// next chance, by one rule: every title on the list that was put on
/// after what was told last, and every title taken off that the server
/// has not heard of.
///
/// - **A look asks what changed since the server's mark** (`every` apart
///   at the least, one at a time). A title that is on is put on here as
///   of the moment the server says; one this device has as lately or
///   later stands as it is.
/// - **Only "off" takes a title off here.** What is merely not in an
///   answer says nothing.
/// - **A server that does not know this device's mark** began anew or
///   lost what it had: it answers with everything, and is told again
///   everything this device has. The later of the two stands at both.
///
/// The catalogue is asked what each title is (its name, its pictures):
/// the server keeps an id, and no name.
public actor ListTogether {
    /// Looks are this far apart at the least.
    static let every: TimeInterval = 60
    /// Two moments this near are one: a server keeps whole seconds, by
    /// its own clock.
    static let sameWithin: TimeInterval = 2

    public struct Outcome: Equatable, Sendable {
        /// Titles now on this device's list from the server.
        public var taken = 0
        /// Taken off here because their people took them off elsewhere.
        public var takenOff = 0
        public var knownHere = 0
        /// The catalogue could not be asked what a title is: it is asked
        /// again at the next look.
        public var notRead = 0

        public var changedTheList: Bool { taken > 0 || takenOff > 0 }
    }

    private let keeping: any ListKeeping
    private let profile: String
    /// The device's own list, which nothing here tells of.
    private let list: any MyList
    private let kept: any ListTellingStore
    private let catalogue: any Catalogue
    private let log: any EventLog
    private let now: @Sendable () -> Date
    private var telling: ListTelling
    private var looked: Date?
    private var looking: Task<Outcome, Never>?
    private var sending: Task<Void, Never>?
    /// Something was to be told while a telling ran.
    private var again = false
    /// What was taken from the server, by when it was so: it is not told
    /// back.
    private var theirs: [String: Date] = [:]

    /// `profile`: the id the server knows the profile by. `list`: the
    /// device's own; the screens are handed `told` in its place.
    public init(keeping: any ListKeeping, profile: String, list: any MyList, kept: any ListTellingStore, catalogue: any Catalogue,
                log: any EventLog, now: @escaping @Sendable () -> Date = { Date() }) {
        self.keeping = keeping
        self.profile = profile
        self.list = list
        self.kept = kept
        self.catalogue = catalogue
        self.log = log
        self.now = now
        telling = kept.load()
    }

    /// The list as the screens are handed it: the device's own, with what
    /// is put on or taken off through it told behind.
    public nonisolated var told: any MyList {
        ToldList(own: list, together: self, now: now)
    }

    /// Looks, unless it did lately (`anyway`: the app came to the front).
    /// What it changed of the list.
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

    /// Everything that was to be told has been, or was given up on until
    /// the next chance. For a test.
    public func settled() async {
        while let task = sending { await task.value }
    }

    // MARK: what the screens do

    fileprivate func putOn() {
        send()
    }

    fileprivate func tookOff(_ entries: [ListEntry], at: Date) {
        let known = entries.filter { keeping.keeps($0.title.id) }
        guard !known.isEmpty else { return }
        telling.takenOff.removeAll { one in known.contains { $0.title.id == one.titleID } }
        telling.takenOff += known.map { ListTelling.TakenOff(titleID: $0.title.id, kind: $0.title.kind, at: at) }
        for entry in known { theirs[entry.title.id] = nil }
        kept.save(telling)
        send()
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
    /// that was taken off for another.
    private func meet() {
        guard let known = telling.server, known != keeping.server else { return }
        telling = ListTelling()
        theirs = [:]
    }

    /// The oldest first, so many at once: what was taken off here, and
    /// every title put on after what was told last. False where the
    /// server could not be told.
    private func tellTheUntold() async -> Bool {
        meet()
        let since = telling.toldUpTo
        let entries = list.entries().filter { entry in since.map { entry.at > $0 } ?? true }
        var untold = telling.takenOff.map { ListLine(titleID: $0.titleID, kind: $0.kind, state: .off, at: $0.at) }
        for entry in entries where keeping.keeps(entry.title.id) && theirs[entry.title.id] != entry.at {
            // Put on again after it was taken off: the taking off is not
            // said after it.
            untold.removeAll { $0.titleID == entry.title.id && $0.at <= entry.at }
            untold.append(ListLine(entry))
        }
        untold.sort { $0.at < $1.at }
        var count = 0
        var first = 0
        while first < untold.count {
            let some = Array(untold[first..<min(first + keeping.atOnce, untold.count)])
            do {
                try await keeping.tell(some, of: profile)
            } catch {
                log.note("list: the server was not told of \(untold.count - count) title(s) put on the list or taken off it: \(Self.why(error)) They are told at the next chance")
                return false
            }
            for line in some {
                switch line.state {
                case .on: telling.toldUpTo = max(telling.toldUpTo ?? line.at, line.at)
                case .off: telling.takenOff.removeAll { $0.titleID == line.titleID && $0.at == line.at }
                }
            }
            telling.server = keeping.server
            kept.save(telling)
            count += some.count
            first += some.count
        }
        // A title put on again was said in the place of its taking off.
        let before = telling.takenOff.count
        telling.takenOff.removeAll { one in entries.contains { $0.title.id == one.titleID && $0.at >= one.at } }
        // What a server keeps no line of is not asked about again.
        if let newest = entries.map(\.at).max(), newest > (telling.toldUpTo ?? .distantPast) {
            telling.toldUpTo = newest
            telling.server = keeping.server
            kept.save(telling)
        } else if telling.takenOff.count != before {
            kept.save(telling)
        }
        if count > 1 { log.note("list: the server was told of \(count) titles put on the list or taken off it") }
        return true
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
            let taken = await take(answer.lines, into: &outcome)
            // A title the catalogue could not be asked about is asked for
            // again: the mark stays where it was.
            if outcome.notRead == 0 { telling.mark = answer.mark }
            telling.server = keeping.server
            let lost = answer.whole && had != nil
            if lost {
                // The server began anew, or lost what it had: it is told
                // everything this device has, and keeps the later, but
                // for what it said this very moment.
                telling.toldUpTo = nil
                theirs = taken
            }
            kept.save(telling)
            if lost {
                log.note("list: the server did not know where this device had read to: it is told everything this device has")
                send()
            }
            if !answer.lines.isEmpty {
                log.note("list: \(answer.lines.count) changed on the server since the last look: \(outcome.taken) put on this device's list, "
                    + "\(outcome.takenOff) taken off it, \(outcome.knownHere) known here already, "
                    + "\(outcome.notRead) of titles the catalogue could not be asked about")
            }
        } catch {
            log.note("list: the server was not asked what changed: \(Self.why(error))")
        }
        return outcome
    }

    /// The oldest first, so that the newest word of a title is the last
    /// one taken. What was put on, by when it was so.
    private func take(_ lines: [ListLine], into outcome: inout Outcome) async -> [String: Date] {
        var taken: [String: Date] = [:]
        for line in lines.sorted(by: { $0.at < $1.at }) {
            let early = line.at.addingTimeInterval(-Self.sameWithin)
            let local = list.entries().first { $0.title.id == line.titleID }
            // What this device did as lately or later stands: it put the
            // title on, or took it off.
            if let local, local.at >= early {
                outcome.knownHere += 1
                continue
            }
            if telling.takenOff.contains(where: { $0.titleID == line.titleID && $0.at >= early }) {
                outcome.knownHere += 1
                continue
            }
            switch line.state {
            case .off:
                if local != nil {
                    list.remove(line.titleID)
                    outcome.takenOff += 1
                }
            case .on:
                guard let detail = try? await catalogue.detail(of: Title(id: line.titleID, kind: line.kind, name: "")) else {
                    outcome.notRead += 1
                    continue
                }
                list.put(ListEntry(title: detail.title, at: line.at))
                theirs[line.titleID] = line.at
                taken[line.titleID] = line.at
                outcome.taken += 1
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

/// The device's own list, with what is put on or taken off through it
/// told to the server behind it.
private final class ToldList: MyList, @unchecked Sendable {
    private let own: any MyList
    private let together: ListTogether
    private let now: @Sendable () -> Date

    init(own: any MyList, together: ListTogether, now: @escaping @Sendable () -> Date) {
        self.own = own
        self.together = together
        self.now = now
    }

    func titles() -> [Title] { own.titles() }
    func entries() -> [ListEntry] { own.entries() }
    func contains(_ titleID: String) -> Bool { own.contains(titleID) }

    func add(_ title: Title) {
        own.add(title)
        Task { [together] in await together.putOn() }
    }

    /// What another device put on is no news to the server.
    func put(_ entry: ListEntry) { own.put(entry) }

    func remove(_ titleID: String) {
        guard let entry = own.entries().first(where: { $0.title.id == titleID }) else { return }
        own.remove(titleID)
        let at = now()
        Task { [together] in await together.tookOff([entry], at: at) }
    }

    /// Everything that was on it is taken off, and its people's other
    /// devices are to hear of each.
    func forgetAll() {
        let all = own.entries()
        own.forgetAll()
        let at = now()
        Task { [together] in await together.tookOff(all, at: at) }
    }
}
