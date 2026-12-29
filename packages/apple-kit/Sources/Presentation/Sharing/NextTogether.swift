import Domain
import Foundation

/// What a server answered to a question of what a press does.
public enum Said<Answer: Sendable>: Sendable {
    /// What it says: drawn as it is, and nothing worked out beside it.
    case said(Answer)
    /// It says none of it: it has no catalogue to read an order of
    /// episodes from, and its own folders hold nothing of the title.
    /// Nothing of it is drawn, and a series' page says why.
    case saysNone
    /// It could not be asked now: what it said last stands.
    case notNow
}

/// What a press does for one profile, as the pages and a play are handed
/// it: what there is to go on with, what a title's Play means, what
/// follows an episode, and what was finished, each asked of the server
/// the app is connected to.
///
/// **On a server that says them the app works none of them out.** Until
/// an answer comes a page shows what the server said last, and an answer
/// that fails changes nothing on a page. A page that is kept for as long
/// as the app runs keeps what it shows; what was finished is kept here,
/// for its page, which is made anew each time it is opened.
///
/// **A server with no catalogue answers from what its own folders hold**,
/// and of a title they hold nothing of it says none of it (`NoCatalogue`,
/// answered here as `saysNone`): the page that asked draws nothing of it,
/// and a series' page says in one sentence why. A server that has no
/// such ways at all is handed no `NextTogether`, and its pages draw
/// nothing of a press either: no rule of the app's own stands in.
///
/// **This device tells where its films stand before it asks**: a play
/// that was just left is in the server's answer, since the answer is
/// read from the places the server keeps.
public final class NextTogether: @unchecked Sendable {
    private let keeping: any NextKeeping
    private let profile: String
    private let tellFirst: @Sendable () async -> Void
    private let log: any EventLog
    private let lock = NSLock()
    private var finished: [Title]?
    private var new: Set<String> = []
    private var saidOf: [String: String] = [:]

    /// `profile`: the id the server knows the profile by. `tellFirst`:
    /// everything this device has to tell of where the profile's films
    /// stand is told, or given up on until the next chance
    /// (`StandingsTogether.tellNow`).
    public init(keeping: any NextKeeping, profile: String, tellFirst: @escaping @Sendable () async -> Void = {}, log: any EventLog) {
        self.keeping = keeping
        self.profile = profile
        self.tellFirst = tellFirst
        self.log = log
    }

    /// What was finished as the server last said it; nil where it has
    /// not said since the app began, or says none of it.
    public var watchedAsLastSaid: [Title]? { lock.withLock { finished } }

    /// The series that have a new episode, as the row to go on with last
    /// said it (`ContinuingLine.Why.new`): their posters say so, wherever
    /// they are drawn. Empty where the row was not said since the app
    /// began.
    public var newAsLastSaid: Set<String> { lock.withLock { new } }

    /// What there is to go on with, in the order it is drawn in.
    public func continuing() async -> Said<[ContinuingLine]> {
        await tellFirst()
        let answer = await asked("continuing", "what there is to go on with") { try await keeping.continuing(of: profile) }
        switch answer {
        case .said(let lines): lock.withLock { new = Set(lines.filter { $0.why == .new }.map(\.title.id)) }
        case .saysNone: lock.withLock { new = [] }
        case .notNow: break
        }
        return answer
    }

    /// What the title's Play means: nil where nothing plays.
    public func next(of title: Title) async -> Said<NextPlay?> {
        await tellFirst()
        return await asked("play", "what the Play of \(title.id) means") { try await keeping.next(of: title, after: nil, for: profile) }
    }

    /// What follows an episode of the title: nil where nothing does. Asked
    /// while that episode plays, and nothing is told for it first: the
    /// answer is the catalogue's order, whatever was played.
    public func next(of title: Title, after episode: Episode) async -> Said<NextPlay?> {
        await asked("after", "what follows \(title.id) \(episode.place)") { try await keeping.next(of: title, after: episode, for: profile) }
    }

    /// The films and the series that were finished, the one finished last
    /// first.
    public func watched() async -> Said<[Title]> {
        await tellFirst()
        let answer = await asked("watched", "what was finished") { try await keeping.watched(of: profile) }
        switch answer {
        case .said(let titles): lock.withLock { finished = titles }
        case .saysNone: lock.withLock { finished = nil }
        case .notNow: break
        }
        return answer
    }

    private func asked<Answer: Sendable>(_ question: String, _ what: String, _ work: () async throws -> Answer) async -> Said<Answer> {
        do {
            let answer = try await work()
            say(nil, of: question)
            return .said(answer)
        } catch is NoCatalogue {
            say("the server has no catalogue to say \(what) from, and says none of it", of: question)
            return .saysNone
        } catch is CancellationError {
            return .notNow
        } catch {
            say("the server was not asked \(what): \(Self.why(error)) What it said last stands", of: question)
            return .notNow
        }
    }

    /// A line of the log, once for as long as it is the same of the same
    /// kind of question: a page asks at every return to it.
    private func say(_ line: String?, of question: String) {
        let changed = lock.withLock { () -> Bool in
            guard saidOf[question] != line else { return false }
            saidOf[question] = line
            return true
        }
        if changed, let line { log.note("next: \(line)") }
    }

    private static func why(_ error: any Error) -> String {
        switch error {
        case StandingRefusal.busy: return "a guest asked more than a guest may."
        case StandingRefusal.noSuchProfile: return "the server has no such profile."
        default: return (error as? Failure)?.message ?? "the request failed."
        }
    }
}
