import Domain
import Foundation
import Networking
import Pairing

/// A first start from an app (docs/spec/first-start.md, "From an app"),
/// the device's side of it: the pairing's proof over what the server kept
/// of its word, on a channel of its own.
///
/// - **The word is never sent.** What crosses is a message that says
///   nothing of it, a proof, and what the two then seal.
/// - **One ask for a word.** An answer is one of the server's few tries
///   until its proof comes, so the same ask is sent again where nothing
///   answered, which the server tells the same and counts once, and no
///   new one is made for the same word.
/// - **An answer that does not prove the word ends it.** Whoever answered
///   is sent nothing more: no proof, and no name.
/// - **The proof is sent again as it was** where its answer was lost on
///   the way: the server then says the same, and no second device is made.
public struct EcranFirstStart: FirstStarting {
    private let http: any HTTPExchange
    private let device: String
    private let log: any EventLog
    private let pause: @Sendable () async throws -> Void
    /// How often a step is sent before nothing is said to answer.
    private static let sends = 4

    /// `device`: what this one is called in the server's list.
    public init(http: any HTTPExchange, device: String, log: any EventLog) {
        self.init(http: http, device: device, log: log, pause: { try await Task.sleep(for: .seconds(2)) })
    }

    init(http: any HTTPExchange, device: String, log: any EventLog, pause: @escaping @Sendable () async throws -> Void) {
        self.http = http
        self.device = device
        self.log = log
        self.pause = pause
    }

    public func state(at address: ServerAddress) async throws -> FirstStartState {
        do {
            let stands: FirstStartStands = try await ServerAsk(address: address, http: http).send("GET", "/v1/first-start", timeout: 8)
            return stands.state
        } catch is CancellationError {
            throw CancellationError()
        } catch let refusal as ServerAsk.Refusal where refusal.word != nil {
            // A server that says nothing of it there (it is asked from
            // outside its home, or has no such way) is paired by a code.
            return .owned
        } catch {
            throw JoiningFault.noServer
        }
    }

    public func start(at address: ServerAddress, named name: String?, word: FirstStartWord) async throws -> ServerLink {
        let server = ServerAsk(address: address, http: http)
        let ask: PairingAsk, session: PairingSession
        do {
            ask = try PairingAsk(word: word.plain)
        } catch {
            throw FirstStartFault.noAnswer
        }
        let asked = PairingAskSent(session: WireBytes(ask.session), message: WireBytes(ask.message))
        let answer: PairingAnswer = try await sent(to: server, "/v1/first-start", asked)
        guard case .answered(let message, let proof) = answer else { throw FirstStartFault.takesNoWord }
        do {
            session = try ask.hear(message: message, proof: proof)
        } catch {
            log.note("first start: what answered did not prove the word; nothing more was sent to it")
            throw FirstStartFault.notTheWord
        }
        // Sealed once: the key is for one message.
        let shown: PairingProofSent
        do {
            let introduction = try JSONEncoder().encode(Introduction(name: device))
            shown = PairingProofSent(session: asked.session, proof: WireBytes(session.deviceProof), sealed: WireBytes(try session.seal(Array(introduction))))
        } catch {
            throw FirstStartFault.noAnswer
        }
        let done: PairingDone = try await sent(to: server, "/v1/first-start/proof", shown)
        guard let opened = try? session.open(done.sealed.bytes),
              let handover = try? JSONDecoder().decode(Handover.self, from: Data(opened)) else {
            log.note("first start: what the server handed over could not be read")
            throw FirstStartFault.noAnswer
        }
        let link = EcranLink(address: address, name: name, key: handover.key, credential: handover.credential).serverLink
        log.note("first start: this device is paired with \(link), the server's first")
        return link
    }

    public func page(for word: FirstStartWord, of pages: ServerPages) -> ServerPages {
        guard var parts = URLComponents(url: pages.address, resolvingAgainstBaseURL: false) else { return pages }
        parts.path = "/"
        parts.queryItems = [URLQueryItem(name: "word", value: word.written)]
        guard let first = parts.url else { return pages }
        return ServerPages(name: pages.name, address: first, heldTo: pages.heldTo, store: pages.store, ownerIsMadeAt: [Self.formsPath])
    }

    /// Where the server answers the form of the page its owner is made
    /// at: sent back with a slip, the page that shows is still that one.
    static let formsPath = "/claim"

    /// One step, sent as it is until it is answered or refused. What the
    /// server refuses in the contract's words is its answer: it takes no
    /// word. What nothing answers is sent again, the same, a few times.
    private func sent<Answer: Decodable>(to server: ServerAsk, _ path: String, _ body: any Encodable) async throws -> Answer {
        var left = Self.sends
        while true {
            try Task.checkCancellation()
            do {
                return try await server.send("POST", path, body, timeout: 8)
            } catch let refusal as ServerAsk.Refusal where refusal.word != nil {
                log.note("first start: the server takes no word (HTTP \(refusal.status))")
                throw FirstStartFault.takesNoWord
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                left -= 1
                guard left > 0 else {
                    log.note("first start: nothing answered")
                    throw FirstStartFault.noAnswer
                }
            }
            do {
                try await pause()
            } catch {
                throw CancellationError()
            }
        }
    }
}
