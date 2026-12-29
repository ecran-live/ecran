import CryptoKit
import Domain
import Foundation
import Networking

/// The ways to an Ecran server, over the contract
/// (`packages/contract/openapi.json`). Each is made for the link the app
/// holds; what holds no credential is asked of nobody. A port that the
/// contract has nothing for (releases, related titles, trailers)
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

    /// The owner's pages, at the address this device was paired at: over
    /// TLS and held to the pairing's key at an address of the home's, and
    /// the system's to judge at a name with a certificate. A device that
    /// is paired no longer is handed none.
    public func pages(on link: ServerLink) -> ServerPages? {
        guard let kept = EcranLink(link), kept.credential != nil else { return nil }
        let store = Self.store(ofKey: kept.key.bytes), name = kept.name ?? kept.address.shown
        guard kept.address.isPlain else {
            return kept.address.url("/").map { ServerPages(name: name, address: $0, heldTo: nil, store: store) }
        }
        // What is no such key was handed over by no server of this contract's.
        guard HeldKey(kept.key.bytes) != nil, let first = kept.address.encrypted.url("/") else { return nil }
        return ServerPages(name: name, address: first, heldTo: kept.key.bytes, store: store)
    }

    /// The name of the store a server's pages keep their sign-in in: of its
    /// key, which every device paired with it holds, and nothing that
    /// opens it. The same for one server whatever its address, and another
    /// for every other.
    static func store(ofKey key: [UInt8]) -> UUID {
        var bytes = Array(SHA256.hash(data: Data("ecran pages ".utf8) + Data(key)).prefix(16))
        // The marks of a name its maker made its own way (RFC 9562, version 8).
        bytes[6] = bytes[6] & 0x0f | 0x80
        bytes[8] = bytes[8] & 0x3f | 0x80
        return UUID(uuid: (bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
                           bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]))
    }

    public func trailers(on link: ServerLink) -> any TrailerSource { NoServer().trailers(on: link) }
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
