import Domain
import Foundation
import Networking

/// The ways to an Ecran server, over the contract
/// (`packages/contract/openapi.json`). Each is made for the link the app
/// holds; what holds no credential is asked of nobody. A port that the
/// contract has nothing for (charts, releases, related titles, trailers)
/// knows nothing, as `NoServer` does.
public struct EcranWays: ServerWays {
    private let http: any HTTPExchange
    private let parting = Parting()
    private let another = Another()

    public init(http: any HTTPExchange) {
        self.http = http
    }

    public func whenParted(_ tell: @escaping @Sendable (_ from: ServerLink, _ left: ServerLink) -> Void) {
        parting.set(tell)
    }

    public func whenAnotherAnswers(_ tell: @escaping @Sendable (_ on: ServerLink) -> Void) {
        another.set(tell)
    }

    public func streams(on link: ServerLink) -> any StreamSource {
        guard let ask = ask(on: link) else { return NoServer().streams(on: link) }
        return EcranStreamSource(ask: ask)
    }

    public func tap(on link: ServerLink) -> any PlaybackTap {
        guard let ask = ask(on: link) else { return NoServer().tap(on: link) }
        return EcranPlaybackTap(ask: ask)
    }

    public func skips(on link: ServerLink) -> any SkipSource {
        guard let ask = ask(on: link) else { return NoServer().skips(on: link) }
        return EcranSkipTimes(ask: ask)
    }

    public func rows(on link: ServerLink) -> (any RowSource)? { ask(on: link).map { EcranRowSource(ask: $0) } }

    public func people(on link: ServerLink) -> (any ProfileKeeping)? {
        guard let ask = ask(on: link), let kept = EcranLink(link) else { return nil }
        return EcranProfiles(ask: ask, server: EcranProfiles.name(ofKey: kept.key.bytes))
    }

    public func standings(on link: ServerLink) -> (any StandingKeeping)? {
        guard let ask = ask(on: link), let kept = EcranLink(link) else { return nil }
        return EcranStandings(ask: ask, server: EcranProfiles.name(ofKey: kept.key.bytes))
    }

    public func history(on link: ServerLink) -> (any HistoryKeeping)? { ask(on: link).map { EcranHistory(ask: $0) } }

    public func list(on link: ServerLink) -> (any ListKeeping)? {
        guard let ask = ask(on: link), let kept = EcranLink(link) else { return nil }
        return EcranList(ask: ask, server: EcranProfiles.name(ofKey: kept.key.bytes))
    }

    public func choices(on link: ServerLink) -> (any ChoiceKeeping)? {
        guard let ask = ask(on: link), let kept = EcranLink(link) else { return nil }
        return EcranChoices(ask: ask, server: EcranProfiles.name(ofKey: kept.key.bytes))
    }

    public func titles(on link: ServerLink, in language: AppLanguage) -> (any TitleKeeping)? {
        ask(on: link).map { EcranTitles(ask: $0, language: language) }
    }

    public func next(on link: ServerLink, in language: AppLanguage) -> (any NextKeeping)? {
        ask(on: link).map { EcranNext(ask: $0, pictures: EcranTitles(ask: $0, language: language)) }
    }

    public func trailers(on link: ServerLink) -> any TrailerSource { NoServer().trailers(on: link) }
    public func charts(on link: ServerLink) -> any ChartSource { NoServer().charts(on: link) }
    public func releases(on link: ServerLink, patience: TimeInterval?) -> any ReleaseSource { NoServer().releases(on: link, patience: patience) }
    public func related(on link: ServerLink) -> any RelatedSource { NoServer().related(on: link) }
    public func phrases(in language: AppLanguage) -> (any ServerPhrases)? { EcranPhrases.of(language) }
    public var playWords: (@Sendable (_ status: Int, _ body: Data) -> PlayWord?)? { { EcranPlayWords.word(status: $0, body: $1) } }
    public func refusal(answered: URL?, requested: URL) -> ServerRefusal? { nil }

    private func ask(on link: ServerLink) -> ServerAsk? {
        guard let kept = EcranLink(link), let credential = kept.credential else { return nil }
        let parted: @Sendable () -> Void = { [parting] in parting.tell(from: link, left: kept.parted.serverLink) }
        // A name with a certificate is the system's to look at.
        guard kept.address.isPlain else { return ServerAsk(address: kept.address, credential: credential, http: http, parted: parted) }
        // At home: encrypted, and to the key the pairing handed over. What is
        // no such key was handed over by no server of this contract's.
        guard let key = HeldKey(kept.key.bytes) else { return nil }
        return ServerAsk(address: kept.address.encrypted, credential: credential, http: http.held(to: key), heldTo: kept.key.bytes,
                         parted: parted) { [another] in another.tell(link) }
    }

    /// Who is told that the server takes this device no longer.
    private final class Parting: @unchecked Sendable {
        private let lock = NSLock()
        private var told: (@Sendable (ServerLink, ServerLink) -> Void)?

        func set(_ tell: @escaping @Sendable (ServerLink, ServerLink) -> Void) { lock.withLock { told = tell } }
        func tell(from: ServerLink, left: ServerLink) { lock.withLock { told }?(from, left) }
    }

    /// Who is told that another server answers where this one did.
    private final class Another: @unchecked Sendable {
        private let lock = NSLock()
        private var told: (@Sendable (ServerLink) -> Void)?

        func set(_ tell: @escaping @Sendable (ServerLink) -> Void) { lock.withLock { told = tell } }
        func tell(_ on: ServerLink) { lock.withLock { told }?(on) }
    }
}
