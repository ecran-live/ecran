import Domain
import Foundation

/// What a profile keeps of its sharing, in memory.
public final class MemorySharingKeep: SharingKeep, @unchecked Sendable {
    private let lock = NSLock()
    private var keptAccount: SharingAccount?
    private var keptMarks = SharingMarks()
    private var keptUntold: [UntoldFinish] = []

    public init(account: SharingAccount? = nil, marks: SharingMarks = SharingMarks()) {
        keptAccount = account
        keptMarks = marks
    }

    public func account() -> SharingAccount? { lock.withLock { keptAccount } }
    public func keep(_ account: SharingAccount?) { lock.withLock { keptAccount = account } }
    public func marks() -> SharingMarks { lock.withLock { keptMarks } }
    public func keep(_ marks: SharingMarks) { lock.withLock { keptMarks = marks } }
    public func untold() -> [UntoldFinish] { lock.withLock { keptUntold } }
    public func keep(untold: [UntoldFinish]) { lock.withLock { keptUntold = untold } }

    public func forget() {
        lock.withLock {
            keptAccount = nil
            keptMarks = SharingMarks()
            keptUntold = []
        }
    }
}

/// The service a history is shared with, as a test sets it: what each
/// call answers, and everything it was told.
public final class FakeHistorySharing: HistorySharing, @unchecked Sendable {
    public struct Told: Equatable, Sendable {
        public let moment: SharedMoment
        public let play: SharedPlay
        public let access: String

        public init(moment: SharedMoment, play: SharedPlay, access: String) {
            self.moment = moment
            self.play = play
            self.access = access
        }
    }

    private let lock = NSLock()
    private var toldPlays: [Told] = []
    private var toldFinishes: [[UntoldFinish]] = []
    private var asked: [String] = []
    private var steps: [SignInStep]

    public var code: Result<SignInCode, Failure>
    public var onRenew: @Sendable (SharingPass) throws -> SharingPass
    public var name: String
    /// Throws for a play the test wants refused.
    public var onTell: @Sendable (SharedMoment, SharedPlay, SharingPass) throws -> Void
    public var onTellFinished: @Sendable ([UntoldFinish]) throws -> Void
    public var marksNow: Result<SharingMarks, Failure>
    public var finishedElsewhere: [PlayedElsewhere]
    public var leftElsewhere: [PlayedElsewhere]

    public init(code: Result<SignInCode, Failure> = .failure(Failure("no code")), steps: [SignInStep] = [], name: String = "sofa",
                marks: SharingMarks = SharingMarks(), finished: [PlayedElsewhere] = [], left: [PlayedElsewhere] = [],
                onRenew: @escaping @Sendable (SharingPass) throws -> SharingPass = { $0 },
                onTell: @escaping @Sendable (SharedMoment, SharedPlay, SharingPass) throws -> Void = { _, _, _ in },
                onTellFinished: @escaping @Sendable ([UntoldFinish]) throws -> Void = { _ in }) {
        self.code = code
        self.steps = steps
        self.name = name
        marksNow = .success(marks)
        finishedElsewhere = finished
        leftElsewhere = left
        self.onRenew = onRenew
        self.onTell = onTell
        self.onTellFinished = onTellFinished
    }

    /// Every play told, in order, refused ones too.
    public var told: [Told] { lock.withLock { toldPlays } }
    public var finishesTold: [[UntoldFinish]] { lock.withLock { toldFinishes } }
    /// What was asked for, by name: "code", "step", "renew", "signOut", "name", "marks", "finished since …", "left".
    public var calls: [String] { lock.withLock { asked } }

    private func note(_ call: String) { lock.withLock { asked.append(call) } }

    public func signInCode() async throws -> SignInCode {
        note("code")
        return try code.get()
    }

    public func signIn(with code: SignInCode) async throws -> SignInStep {
        lock.withLock {
            asked.append("step")
            return steps.count > 1 ? steps.removeFirst() : steps.first ?? .waiting
        }
    }

    public func renew(_ pass: SharingPass) async throws -> SharingPass {
        note("renew")
        return try onRenew(pass)
    }

    public func signOut(_ pass: SharingPass) async { note("signOut") }

    public func accountName(_ pass: SharingPass) async throws -> String {
        note("name")
        return name
    }

    public func tell(_ moment: SharedMoment, of play: SharedPlay, pass: SharingPass) async throws {
        lock.withLock { toldPlays.append(Told(moment: moment, play: play, access: pass.access)) }
        try onTell(moment, play, pass)
    }

    public func tell(finished plays: [UntoldFinish], pass: SharingPass) async throws {
        lock.withLock { toldFinishes.append(plays) }
        try onTellFinished(plays)
    }

    public func marks(pass: SharingPass) async throws -> SharingMarks {
        note("marks")
        return try marksNow.get()
    }

    public func finished(since: Date?, pass: SharingPass) async throws -> [PlayedElsewhere] {
        note("finished since \(since.map { String(Int($0.timeIntervalSince1970)) } ?? "ever")")
        return finishedElsewhere
    }

    public func left(pass: SharingPass) async throws -> [PlayedElsewhere] {
        note("left")
        return leftElsewhere
    }
}

/// Keeps what a play told, for the service its history is shared with.
public final class RecordingPlayTelling: PlayTelling, @unchecked Sendable {
    public struct Told: Equatable, Sendable {
        public let moment: SharedMoment
        public let play: SharedPlay

        public init(moment: SharedMoment, play: SharedPlay) {
            self.moment = moment
            self.play = play
        }
    }

    private let lock = NSLock()
    private var kept: [Told] = []

    public init() {}

    public var told: [Told] { lock.withLock { kept } }

    public func tell(_ moment: SharedMoment, of play: SharedPlay, at: Date) {
        lock.withLock { kept.append(Told(moment: moment, play: play)) }
    }
}

/// What a profile keeps of telling a server where its films stand, in
/// memory.
public final class MemoryStandingTelling: StandingTellingStore, @unchecked Sendable {
    private let lock = NSLock()
    private var kept: StandingTelling

    public init(_ kept: StandingTelling = StandingTelling()) {
        self.kept = kept
    }

    public func load() -> StandingTelling { lock.withLock { kept } }
    public func save(_ telling: StandingTelling) { lock.withLock { kept = telling } }
    public func forget() { lock.withLock { kept = StandingTelling() } }
}

/// A server that keeps where a profile's films stand, as a test says it
/// does: what it was told, and what it answers.
public final class FakeStandings: StandingKeeping, @unchecked Sendable {
    private let lock = NSLock()
    public let server: String
    public let atOnce: Int
    private var toldSoFar: [[Standing]] = []
    private var asked: [String?] = []
    private var answers: [Result<StandingsChanged, any Error>]
    private var refusals: [any Error]

    /// `answers`: what each look is answered, in order; the last one again
    /// after them. `refusals`: what the first tells are refused with.
    public init(server: String = "a-server", atOnce: Int = 20, refusals: [any Error] = [], answers: [Result<StandingsChanged, any Error>] = []) {
        self.server = server
        self.atOnce = atOnce
        self.answers = answers
        self.refusals = refusals
    }

    /// Every tell that was taken, in order.
    public var told: [[Standing]] { lock.withLock { toldSoFar } }
    /// The mark each look said.
    public var marks: [String?] { lock.withLock { asked } }

    public func answer(_ changed: StandingsChanged) { lock.withLock { answers.append(.success(changed)) } }
    public func refuse(_ error: any Error) { lock.withLock { refusals.append(error) } }

    public func keeps(_ playable: Playable) -> Bool { playable.titleID.hasPrefix("tt") }

    public func tell(_ standings: [Standing], of profile: String) async throws {
        try lock.withLock {
            if !refusals.isEmpty { throw refusals.removeFirst() }
            toldSoFar.append(standings)
        }
    }

    public func changed(since mark: String?, of profile: String) async throws -> StandingsChanged {
        try lock.withLock {
            asked.append(mark)
            guard let next = answers.first else { return StandingsChanged(standings: [], mark: mark ?? "0", whole: mark == nil) }
            if answers.count > 1 { answers.removeFirst() }
            return try next.get()
        }
    }
}

public final class MemoryListTelling: ListTellingStore, @unchecked Sendable {
    private let lock = NSLock()
    private var kept: ListTelling

    public init(_ kept: ListTelling = ListTelling()) {
        self.kept = kept
    }

    public func load() -> ListTelling { lock.withLock { kept } }
    public func save(_ telling: ListTelling) { lock.withLock { kept = telling } }
    public func forget() { lock.withLock { kept = ListTelling() } }
}

public final class MemoryChoiceTelling: ChoiceTellingStore, @unchecked Sendable {
    private let lock = NSLock()
    private var kept: ChoiceTelling

    public init(_ kept: ChoiceTelling = ChoiceTelling()) {
        self.kept = kept
    }

    public func load() -> ChoiceTelling { lock.withLock { kept } }
    public func save(_ telling: ChoiceTelling) { lock.withLock { kept = telling } }
    public func forget() { lock.withLock { kept = ChoiceTelling() } }
}

/// A server that keeps a profile's list, as a test says it does: what it
/// was told, and what it answers.
public final class FakeList: ListKeeping, @unchecked Sendable {
    private let lock = NSLock()
    public let server: String
    public let atOnce: Int
    private var toldSoFar: [[ListLine]] = []
    private var asked: [String?] = []
    private var answers: [Result<ListChanged, any Error>]
    private var refusals: [any Error]

    /// `answers`: what each look is answered, in order; the last one again
    /// after them. `refusals`: what the first tells are refused with.
    public init(server: String = "a-server", atOnce: Int = 20, refusals: [any Error] = [], answers: [Result<ListChanged, any Error>] = []) {
        self.server = server
        self.atOnce = atOnce
        self.answers = answers
        self.refusals = refusals
    }

    /// Every tell that was taken, in order.
    public var told: [[ListLine]] { lock.withLock { toldSoFar } }
    /// The mark each look said.
    public var marks: [String?] { lock.withLock { asked } }

    public func answer(_ changed: ListChanged) { lock.withLock { answers.append(.success(changed)) } }
    public func refuse(_ error: any Error) { lock.withLock { refusals.append(error) } }

    public func keeps(_ titleID: String) -> Bool { titleID.hasPrefix("tt") }

    public func tell(_ lines: [ListLine], of profile: String) async throws {
        try lock.withLock {
            if !refusals.isEmpty { throw refusals.removeFirst() }
            toldSoFar.append(lines)
        }
    }

    public func changed(since mark: String?, of profile: String) async throws -> ListChanged {
        try lock.withLock {
            asked.append(mark)
            guard let next = answers.first else { return ListChanged(lines: [], mark: mark ?? "0", whole: mark == nil) }
            if answers.count > 1 { answers.removeFirst() }
            return try next.get()
        }
    }
}

/// A server that keeps what a profile chose, as a test says it does: what
/// it was told, and what it answers.
public final class FakeChoices: ChoiceKeeping, @unchecked Sendable {
    private let lock = NSLock()
    public let server: String
    public let tracksAtOnce: Int
    private var toldSoFar: [Choices] = []
    private var asked: [String?] = []
    private var answers: [Result<ChoicesChanged, any Error>]
    private var refusals: [any Error]

    public init(server: String = "a-server", tracksAtOnce: Int = 4, refusals: [any Error] = [], answers: [Result<ChoicesChanged, any Error>] = []) {
        self.server = server
        self.tracksAtOnce = tracksAtOnce
        self.answers = answers
        self.refusals = refusals
    }

    /// Every tell that was taken, in order.
    public var told: [Choices] { lock.withLock { toldSoFar } }
    /// The mark each look said.
    public var marks: [String?] { lock.withLock { asked } }

    public func answer(_ changed: ChoicesChanged) { lock.withLock { answers.append(.success(changed)) } }
    public func refuse(_ error: any Error) { lock.withLock { refusals.append(error) } }

    public func keeps(_ tracks: KeptTrackChoice) -> Bool { tracks.titleID.hasPrefix("tt") }
    public func keeps(_ language: SubtitleLanguage) -> Bool { language != .language("no-such") }

    public func tell(_ choices: Choices, of profile: String) async throws {
        try lock.withLock {
            if !refusals.isEmpty { throw refusals.removeFirst() }
            toldSoFar.append(choices)
        }
    }

    public func changed(since mark: String?, of profile: String) async throws -> ChoicesChanged {
        try lock.withLock {
            asked.append(mark)
            guard let next = answers.first else { return ChoicesChanged(choices: Choices(), mark: mark ?? "0", whole: mark == nil) }
            if answers.count > 1 { answers.removeFirst() }
            return try next.get()
        }
    }
}

/// A server's history of a profile's plays, in memory: what each page is
/// answered by the mark it is asked with, and what was forgotten.
public final class FakeHistory: HistoryKeeping, @unchecked Sendable {
    private let lock = NSLock()
    private var pages: [String: Result<HistoryPage, any Error>]
    private var refusals: [any Error]
    private var askedSoFar: [String?] = []
    private var forgottenSoFar: [String] = []
    private var allForgotten = 0

    /// `pages`: by the mark each is asked with, "" for the newest.
    /// `refusals`: what the first forgettings are refused with.
    public init(pages: [String: Result<HistoryPage, any Error>] = [:], refusals: [any Error] = []) {
        self.pages = pages
        self.refusals = refusals
    }

    /// The mark each page was asked with.
    public var asked: [String?] { lock.withLock { askedSoFar } }
    /// The lines that were forgotten, and how many times all of them were.
    public var forgotten: [String] { lock.withLock { forgottenSoFar } }
    public var forgotAll: Int { lock.withLock { allForgotten } }

    public func answer(_ page: Result<HistoryPage, any Error>, before mark: String = "") { lock.withLock { pages[mark] = page } }

    public func page(before mark: String?, of profile: String) async throws -> HistoryPage {
        try lock.withLock {
            askedSoFar.append(mark)
            return try pages[mark ?? ""]?.get() ?? HistoryPage(lines: [])
        }
    }

    public func forget(line id: String, of profile: String) async throws {
        try lock.withLock {
            if !refusals.isEmpty { throw refusals.removeFirst() }
            forgottenSoFar.append(id)
        }
    }

    public func forgetAll(of profile: String) async throws {
        try lock.withLock {
            if !refusals.isEmpty { throw refusals.removeFirst() }
            allForgotten += 1
        }
    }
}
