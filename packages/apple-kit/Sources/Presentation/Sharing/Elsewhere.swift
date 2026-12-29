import Domain
import Foundation

/// Brings what was played on other devices into this Apple TV's
/// history: what the profile's account finished
/// elsewhere, and the places it left there.
///
/// **A look is cheap where nothing changed**: the service is asked when
/// the account's plays last changed, and only what is newer than the
/// last look is fetched and judged (`ElsewhereRule`). So a card taken
/// off "Continue watching" here does not come back by itself. Looks are
/// `every` apart at the least, one at a time.
///
/// Before it reads, it tells the service the finished plays that could
/// not be told when they ended. The catalogue is asked what each title
/// is (its picture, its episodes), once a look: the one every page is
/// handed, which is the server's.
public actor Elsewhere {
    static let every: TimeInterval = 300

    public struct Outcome: Equatable, Sendable {
        /// Films and episodes now in the history from elsewhere.
        public var taken = 0
        public var knownHere = 0
        public var notListed = 0
        public var noPlace = 0

        public var changedTheHistory: Bool { taken > 0 }
    }

    private let account: SharedAccount
    private let keep: any SharingKeep
    private let service: any HistorySharing
    private let history: any WatchHistory
    private let catalogue: any Catalogue
    private let log: any EventLog
    private let now: @Sendable () -> Date
    private var looked: Date?
    private var looking: Task<Outcome, Never>?

    public init(account: SharedAccount, keep: any SharingKeep, service: any HistorySharing, history: any WatchHistory,
                catalogue: any Catalogue, log: any EventLog, now: @escaping @Sendable () -> Date = { Date() }) {
        self.account = account
        self.keep = keep
        self.service = service
        self.history = history
        self.catalogue = catalogue
        self.log = log
        self.now = now
    }

    /// Looks, unless it did lately (`anyway`: right after a sign-in).
    /// What it took into the history; nothing where nobody is signed in.
    @discardableResult
    public func look(anyway: Bool = false) async -> Outcome {
        if let looking { return await looking.value }
        guard account.isSignedIn else { return Outcome() }
        if !anyway, let looked, now().timeIntervalSince(looked) < Self.every { return Outcome() }
        looked = now()
        let task = Task { await read() }
        looking = task
        let outcome = await task.value
        looking = nil
        return outcome
    }

    private func read() async -> Outcome {
        var outcome = Outcome()
        do {
            try await tellTheUntold()
            let service = service
            guard let marks = try await account.with({ try await service.marks(pass: $0) }) else { return outcome }
            let kept = keep.marks()
            var plays: [PlayedElsewhere] = []
            if marks.finished != kept.finished {
                let since = kept.finished
                plays += try await account.with { try await service.finished(since: since, pass: $0) } ?? []
            }
            if marks.left != kept.left {
                plays += try await account.with { try await service.left(pass: $0) } ?? []
            }
            // Only what is news since the last look.
            plays.removeAll { play in
                let mark = play.state == .finished ? kept.finished : kept.left
                return mark.map { play.at <= $0 } ?? false
            }
            await take(plays, into: &outcome)
            keep.keep(marks)
            if !plays.isEmpty || marks != kept {
                log.note("sharing: \(plays.count) play(s) on other devices since the last look: \(outcome.taken) taken into this device's history, "
                    + "\(outcome.knownHere) known here already, \(outcome.notListed) of episodes the catalogue does not list, "
                    + "\(outcome.noPlace) place(s) with nothing to count them against")
            }
        } catch {
            log.note("sharing: what was played on other devices was not read: \((error as? Failure)?.message ?? "the request failed")")
        }
        return outcome
    }

    private func tellTheUntold() async throws {
        let untold = keep.untold()
        guard !untold.isEmpty else { return }
        let service = service
        guard try await account.with({ try await service.tell(finished: untold, pass: $0) }) != nil else { return }
        // What was added meanwhile stays.
        keep.keep(untold: keep.untold().filter { !untold.contains($0) })
        log.note("sharing: \(untold.count) finished play(s) that could not be told when they ended were told now, with when they were")
    }

    /// The oldest first, so that the newest word of a title is the last one kept.
    private func take(_ plays: [PlayedElsewhere], into outcome: inout Outcome) async {
        var details: [String: TitleDetail?] = [:]
        for play in plays.sorted(by: { $0.at < $1.at }) {
            let local = history.entry(of: play.playable)
            if let local, local.at >= play.at.addingTimeInterval(-ElsewhereRule.sameWithin) {
                outcome.knownHere += 1
                continue
            }
            let id = play.playable.titleID
            if details[id] == nil {
                let isSeries: Bool
                if case .episode = play.playable { isSeries = true } else { isSeries = false }
                details[id] = .some(try? await catalogue.detail(of: Title(id: id, kind: isSeries ? .series : .film, name: play.name)))
            }
            guard let detail = details[id] ?? nil else {
                outcome.notListed += 1
                continue
            }
            switch ElsewhereRule.verdict(on: play, local: local, detail: detail) {
            case .keep(let entry):
                history.record(entry)
                outcome.taken += 1
            case .knownHere: outcome.knownHere += 1
            case .notListed: outcome.notListed += 1
            case .noPlace: outcome.noPlace += 1
            }
        }
    }
}
