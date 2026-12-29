import Domain
import Foundation

/// Keeps what one profile chose on this device together with what a
/// server keeps of it for every device of the same home, or of the same
/// guest: which subtitles are on by themselves, how they are drawn,
/// whether intros are gone past by themselves, and the sound and the
/// subtitles chosen for a film or a series.
///
/// **What this device has is what a play and the settings read, and
/// nothing waits for the server.** What is chosen through the stores this
/// hands out is so here at once and told behind it; what could not be
/// told is told at the next chance.
///
/// - **Each of the first three has a moment of its own**, and the tracks
///   one a title: the later moment stands, at the server and here, each
///   by itself.
/// - **What this device had before it met a server goes up once**: the
///   tracks with the moments they were chosen at, and of the other three
///   what somebody chose away from what an app begins with, as chosen at
///   that moment.
/// - **Clearing is one word, which names no title**: every track chosen
///   up to then goes, here at once and on the other devices when they
///   look. It is said before anything chosen since.
/// - **A look asks what changed since the server's mark** (`every` apart
///   at the least, one at a time). What is absent says nothing.
/// - **A server that does not know this device's mark** is told again
///   everything this device has.
public actor ChoicesTogether {
    /// Looks are this far apart at the least.
    static let every: TimeInterval = 60
    /// Two moments this near are one: a server keeps whole seconds, by
    /// its own clock.
    static let sameWithin: TimeInterval = 2

    public struct Outcome: Equatable, Sendable {
        /// Choices now on this device from the server: each of the three,
        /// and the tracks of each title.
        public var taken = 0
        /// The tracks chosen here went: their people cleared theirs
        /// elsewhere.
        public var cleared = false
        public var knownHere = 0

        public var changedTheChoices: Bool { taken > 0 || cleared }
    }

    /// One of the three that are a value each.
    fileprivate enum One: Sendable {
        case subtitles, look, intros
    }

    private let keeping: any ChoiceKeeping
    private let profile: String
    /// The device's own, which nothing here tells of.
    private let ownTracks: any TrackChoices
    private let ownLook: any SubtitleLookStore
    private let ownLanguage: any SubtitleLanguageStore
    private let ownIntros: any IntroSkippingStore
    private let kept: any ChoiceTellingStore
    private let log: any EventLog
    private let now: @Sendable () -> Date
    private var telling: ChoiceTelling
    private var looked: Date?
    private var looking: Task<Outcome, Never>?
    private var sending: Task<Void, Never>?
    /// Something was to be told while a telling ran.
    private var again = false
    /// The tracks taken from the server, by when they were chosen: they
    /// are not told back.
    private var theirs: [String: Date] = [:]

    /// `profile`: the id the server knows the profile by. The four stores
    /// are the device's own; a play and the settings are handed `tracks`,
    /// `look`, `language` and `intros` in their place.
    public init(keeping: any ChoiceKeeping, profile: String, tracks: any TrackChoices, look: any SubtitleLookStore,
                language: any SubtitleLanguageStore, intros: any IntroSkippingStore, kept: any ChoiceTellingStore, log: any EventLog,
                now: @escaping @Sendable () -> Date = { Date() }) {
        self.keeping = keeping
        self.profile = profile
        ownTracks = tracks
        ownLook = look
        ownLanguage = language
        ownIntros = intros
        self.kept = kept
        self.log = log
        self.now = now
        telling = kept.load()
    }

    /// The tracks chosen a title, with what is chosen or cleared through
    /// them told behind.
    public nonisolated var tracks: any TrackChoices { ToldTracks(own: ownTracks, together: self, now: now) }
    /// How the subtitles are drawn, told behind.
    public nonisolated var look: any SubtitleLookStore { ToldLook(own: ownLook, together: self, now: now) }
    /// Which subtitles are on by themselves, told behind.
    public nonisolated var language: any SubtitleLanguageStore { ToldLanguage(own: ownLanguage, together: self, now: now) }
    /// Whether intros are gone past by themselves, told behind.
    public nonisolated var intros: any IntroSkippingStore { ToldIntros(own: ownIntros, together: self, now: now) }

    /// Looks, unless it did lately (`anyway`: the app came to the front).
    /// What it changed of what this device has.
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

    // MARK: what a play and the settings do

    fileprivate func chose(_ one: One, at: Date) {
        let moment = ChoiceTelling.Moment(at: at, told: false)
        switch one {
        case .subtitles: telling.subtitles = moment
        case .look: telling.look = moment
        case .intros: telling.intros = moment
        }
        kept.save(telling)
        send()
    }

    fileprivate func choseTracks() {
        send()
    }

    fileprivate func cleared(at: Date) {
        telling.cleared = ChoiceTelling.Moment(at: at, told: false)
        theirs = [:]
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

    /// A server that was never told is told what this device had before
    /// it: of the three, what somebody chose away from what an app begins
    /// with, as chosen now.
    private func meet() {
        guard telling.server != keeping.server else { return }
        let before = telling.server == nil ? telling : ChoiceTelling()
        telling = ChoiceTelling(server: keeping.server)
        theirs = [:]
        let moment = ChoiceTelling.Moment(at: now(), told: false)
        // What was chosen here a moment ago, before any server was told,
        // keeps its moment.
        telling.subtitles = before.subtitles.map { .init(at: $0.at, told: false) } ?? (ownLanguage.language() != .standard ? moment : nil)
        telling.look = before.look.map { .init(at: $0.at, told: false) } ?? (ownLook.look() != .standard ? moment : nil)
        telling.intros = before.intros.map { .init(at: $0.at, told: false) } ?? (ownIntros.skipsByItself() ? moment : nil)
        telling.cleared = before.cleared.map { .init(at: $0.at, told: false) }
        kept.save(telling)
    }

    /// That it was cleared first and by itself; then what was chosen of
    /// the three, and the tracks chosen after what was told last, the
    /// oldest first and so many titles at once. False where the server
    /// could not be told.
    private func tellTheUntold() async -> Bool {
        meet()
        do {
            // What is chosen while a telling runs has a moment of its own,
            // and is not told by it: only what was said is marked as told.
            if let cleared = telling.cleared, !cleared.told {
                try await keeping.tell(Choices(cleared: cleared.at), of: profile)
                if telling.cleared?.at == cleared.at { telling.cleared?.told = true }
                kept.save(telling)
            }
            var said = Choices()
            if let moment = telling.subtitles, !moment.told {
                let language = ownLanguage.language()
                // A language a server has no word for stays this device's.
                if keeping.keeps(language) { said.subtitles = .init(language, at: moment.at) } else { telling.subtitles?.told = true }
            }
            if let moment = telling.look, !moment.told { said.look = .init(ownLook.look(), at: moment.at) }
            if let moment = telling.intros, !moment.told { said.skipsIntros = .init(ownIntros.skipsByItself(), at: moment.at) }
            let since = telling.tracksToldUpTo
            let chosen = ownTracks.kept().filter { one in since.map { one.at > $0 } ?? true }
            let untold = chosen.filter { keeping.keeps($0) && theirs[$0.titleID] != $0.at }.sorted { $0.at < $1.at }
            var first = 0
            repeat {
                said.tracks = Array(untold[first..<min(first + keeping.tracksAtOnce, untold.count)])
                if !said.isEmpty {
                    try await keeping.tell(said, of: profile)
                }
                if let at = said.subtitles?.at, telling.subtitles?.at == at { telling.subtitles?.told = true }
                if let at = said.look?.at, telling.look?.at == at { telling.look?.told = true }
                if let at = said.skipsIntros?.at, telling.intros?.at == at { telling.intros?.told = true }
                if let newest = said.tracks.map(\.at).max() { telling.tracksToldUpTo = max(telling.tracksToldUpTo ?? newest, newest) }
                kept.save(telling)
                first += said.tracks.count
                said = Choices()
            } while first < untold.count
            // What a server keeps no tracks of is not asked about again.
            if let newest = chosen.map(\.at).max(), newest > (telling.tracksToldUpTo ?? .distantPast) {
                telling.tracksToldUpTo = newest
                kept.save(telling)
            }
            if untold.count > 1 { log.note("choices: the server was told what was chosen for \(untold.count) titles") }
            return true
        } catch {
            log.note("choices: the server was not told what was chosen: \(Self.why(error)) It is told at the next chance")
            return false
        }
    }

    // MARK: looking

    private func read() async -> Outcome {
        var outcome = Outcome()
        send()
        await settled()
        do {
            let had = telling.mark
            let answer = try await keeping.changed(since: had, of: profile)
            let said = take(answer.choices, into: &outcome)
            telling.mark = answer.mark
            let lost = answer.whole && had != nil
            if lost {
                // The server began anew, or lost what it had: it is told
                // everything this device has, and keeps the later, but
                // for what it said this very moment.
                telling.tracksToldUpTo = nil
                if !said.contains(.subtitles) { telling.subtitles?.told = false }
                if !said.contains(.look) { telling.look?.told = false }
                if !said.contains(.intros) { telling.intros?.told = false }
                if answer.choices.cleared == nil { telling.cleared?.told = false }
            }
            kept.save(telling)
            if lost {
                log.note("choices: the server did not know where this device had read to: it is told everything this device has")
                send()
            }
            if outcome.changedTheChoices {
                log.note("choices: \(outcome.taken) taken from the server since the last look, \(outcome.knownHere) known here already"
                    + (outcome.cleared ? "; what was chosen for the titles was cleared on another device, and is cleared here" : ""))
            }
        } catch {
            log.note("choices: the server was not asked what changed: \(Self.why(error))")
        }
        return outcome
    }

    /// What a server said, taken where it is later than what this device
    /// has. Which of the three it said.
    private func take(_ choices: Choices, into outcome: inout Outcome) -> Set<One> {
        var said: Set<One> = []
        func later(than here: ChoiceTelling.Moment?, _ at: Date) -> Bool {
            here.map { $0.at < at.addingTimeInterval(-Self.sameWithin) } ?? true
        }
        if let chosen = choices.subtitles {
            said.insert(.subtitles)
            if later(than: telling.subtitles, chosen.at) {
                ownLanguage.keep(chosen.value)
                telling.subtitles = .init(at: chosen.at, told: true)
                outcome.taken += 1
            } else {
                outcome.knownHere += 1
            }
        }
        if let chosen = choices.look {
            said.insert(.look)
            if later(than: telling.look, chosen.at) {
                ownLook.keep(chosen.value)
                telling.look = .init(at: chosen.at, told: true)
                outcome.taken += 1
            } else {
                outcome.knownHere += 1
            }
        }
        if let chosen = choices.skipsIntros {
            said.insert(.intros)
            if later(than: telling.intros, chosen.at) {
                ownIntros.keep(chosen.value)
                telling.intros = .init(at: chosen.at, told: true)
                outcome.taken += 1
            } else {
                outcome.knownHere += 1
            }
        }
        if let moment = choices.cleared {
            if later(than: telling.cleared, moment) {
                // Every track chosen up to then goes, whichever device
                // chose it.
                if ownTracks.kept().contains(where: { $0.at <= moment }) { outcome.cleared = true }
                ownTracks.forget(upTo: moment)
                theirs = theirs.filter { $0.value > moment }
                telling.cleared = .init(at: moment, told: true)
            } else {
                outcome.knownHere += 1
            }
        }
        // The oldest first, so that the newest word of a title is the
        // last one taken.
        let here = Dictionary(ownTracks.kept().map { ($0.titleID, $0.at) }, uniquingKeysWith: max)
        for tracks in choices.tracks.sorted(by: { $0.at < $1.at }) {
            let early = tracks.at.addingTimeInterval(-Self.sameWithin)
            // What this device chose as lately or later stands; and so
            // does its clearing, where that is later.
            if let chosen = here[tracks.titleID], chosen >= early {
                outcome.knownHere += 1
                continue
            }
            if let cleared = telling.cleared, cleared.at >= tracks.at {
                outcome.knownHere += 1
                continue
            }
            ownTracks.take(tracks)
            theirs[tracks.titleID] = tracks.at
            outcome.taken += 1
        }
        return said
    }

    private static func why(_ error: any Error) -> String {
        switch error {
        case StandingRefusal.busy: return "a guest told more than a guest may."
        case StandingRefusal.noSuchProfile: return "the server has no such profile."
        default: return (error as? Failure)?.message ?? "the request failed."
        }
    }
}

/// The device's own choices of tracks, with what is chosen or cleared
/// through them told to the server behind.
private final class ToldTracks: TrackChoices, @unchecked Sendable {
    private let own: any TrackChoices
    private let together: ChoicesTogether
    private let now: @Sendable () -> Date

    init(own: any TrackChoices, together: ChoicesTogether, now: @escaping @Sendable () -> Date) {
        (self.own, self.together, self.now) = (own, together, now)
    }

    func choice(for titleID: String) -> TrackChoice? { own.choice(for: titleID) }
    func kept() -> [KeptTrackChoice] { own.kept() }

    func keep(_ choice: TrackChoice, for titleID: String) {
        own.keep(choice, for: titleID)
        Task { [together] in await together.choseTracks() }
    }

    /// Everything chosen for the titles is cleared, here and, once the
    /// server heard, on the profile's other devices.
    func forgetAll() {
        own.forgetAll()
        let at = now()
        Task { [together] in await together.cleared(at: at) }
    }

    /// What another device chose or cleared is no news to the server.
    func take(_ kept: KeptTrackChoice) { own.take(kept) }
    func forget(upTo moment: Date) { own.forget(upTo: moment) }
}

private final class ToldLook: SubtitleLookStore, @unchecked Sendable {
    private let own: any SubtitleLookStore
    private let together: ChoicesTogether
    private let now: @Sendable () -> Date

    init(own: any SubtitleLookStore, together: ChoicesTogether, now: @escaping @Sendable () -> Date) {
        (self.own, self.together, self.now) = (own, together, now)
    }

    func look() -> SubtitleLook { own.look() }

    func keep(_ look: SubtitleLook) {
        own.keep(look)
        let at = now()
        Task { [together] in await together.chose(.look, at: at) }
    }

    /// Back to what an app begins with, which is told as chosen.
    func forget() {
        own.forget()
        let at = now()
        Task { [together] in await together.chose(.look, at: at) }
    }
}

private final class ToldLanguage: SubtitleLanguageStore, @unchecked Sendable {
    private let own: any SubtitleLanguageStore
    private let together: ChoicesTogether
    private let now: @Sendable () -> Date

    init(own: any SubtitleLanguageStore, together: ChoicesTogether, now: @escaping @Sendable () -> Date) {
        (self.own, self.together, self.now) = (own, together, now)
    }

    func language() -> SubtitleLanguage { own.language() }

    func keep(_ language: SubtitleLanguage) {
        own.keep(language)
        let at = now()
        Task { [together] in await together.chose(.subtitles, at: at) }
    }

    func forget() {
        own.forget()
        let at = now()
        Task { [together] in await together.chose(.subtitles, at: at) }
    }
}

private final class ToldIntros: IntroSkippingStore, @unchecked Sendable {
    private let own: any IntroSkippingStore
    private let together: ChoicesTogether
    private let now: @Sendable () -> Date

    init(own: any IntroSkippingStore, together: ChoicesTogether, now: @escaping @Sendable () -> Date) {
        (self.own, self.together, self.now) = (own, together, now)
    }

    func skipsByItself() -> Bool { own.skipsByItself() }

    func keep(_ skipsByItself: Bool) {
        own.keep(skipsByItself)
        let at = now()
        Task { [together] in await together.chose(.intros, at: at) }
    }

    func forget() {
        own.forget()
        let at = now()
        Task { [together] in await together.chose(.intros, at: at) }
    }
}
