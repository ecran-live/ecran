import Domain
import Foundation
import Networking
import Pairing

/// Joining an Ecran server: what answers at an address, and the pairing by
/// a code (docs/spec/pairing.md), the device's side of it.
///
/// - **One ask for a code's life.** The device sends the same message every
///   few seconds until it is answered, so that the server, which keeps
///   nothing of it, tells it the same again.
/// - **One answer for a code.** An answer that does not prove that the
///   server holds the code spends it, and another is made.
/// - **The new code waits for the old answer to go.** What the owner typed
///   stands at the server for a minute and would spend the new code as it
///   did the one before. The same ask is told the same while it stands, and
///   is no new answer, so the spent ask is sent on until it is told
///   something else; the new code is asked with from then.
/// - **The proof is sent again as it was** where its answer was lost on the
///   way: the server then says the same, and nothing is made twice.
public struct EcranPairing: ServerPairing {
    private let http: any HTTPExchange
    private let device: String
    private let log: any EventLog
    private let pause: @Sendable () async throws -> Void
    private let code: @Sendable () -> String

    /// `device`: what this one is called in the server's list.
    public init(http: any HTTPExchange, device: String, log: any EventLog) {
        self.init(http: http, device: device, log: log, pause: { try await Task.sleep(for: .seconds(3)) }, code: {
            var generator = SystemRandomNumberGenerator()
            return PairingCode.make(using: &generator)
        })
    }

    init(http: any HTTPExchange, device: String, log: any EventLog, pause: @escaping @Sendable () async throws -> Void,
         code: @escaping @Sendable () -> String) {
        self.http = http
        self.device = device
        self.log = log
        self.pause = pause
        self.code = code
    }

    public func look(at address: ServerAddress) async throws {
        do {
            let info: ServerInfo = try await ServerAsk(address: address, http: http).send("GET", "/v1/server", timeout: 8)
            guard info.speaksOurs else { throw JoiningFault.speaksAnother }
        } catch is CancellationError {
            throw CancellationError()
        } catch let fault as JoiningFault {
            throw fault
        } catch let refusal as ServerAsk.Refusal where refusal.word == "refused" {
            // The one thing the server refuses of that question is the name
            // it was asked by.
            throw JoiningFault.notByThatName
        } catch {
            throw JoiningFault.noServer
        }
    }

    public func pair(at address: ServerAddress, named name: String?) -> AsyncStream<PairingStep> {
        AsyncStream { steps in
            let work = Task {
                defer { steps.finish() }
                var before: Spent?
                while !Task.isCancelled {
                    do {
                        switch try await tryOneCode(at: address, named: name, after: before, steps) {
                        case .joined(let link):
                            log.note("pairing: this device is paired with \(link)")
                            steps.yield(.joined(link))
                            return
                        case .spent(let spent):
                            before = spent
                        }
                        try await pause()
                    } catch {
                        return
                    }
                }
            }
            steps.onTermination = { _ in work.cancel() }
        }
    }

    /// A code that paired nothing: what was asked with it, and what the
    /// server told it, where that was the answer of another code.
    private struct Spent {
        let ask: PairingAskSent
        let answer: PairingAnswer?
    }

    private enum Outcome {
        case joined(ServerLink)
        case spent(Spent)
    }

    /// A code from its making to its end. It throws when nobody waits any
    /// longer.
    private func tryOneCode(at address: ServerAddress, named name: String?, after before: Spent?,
                            _ steps: AsyncStream<PairingStep>.Continuation) async throws -> Outcome {
        let digits = code()
        let ask = try PairingAsk(code: digits)
        steps.yield(.code(digits, afterAnother: before != nil))
        if let before, let told = before.answer {
            let _: PairingAnswer = try await untilAnswered(at: address, "/v1/pairing", before.ask, steps) { $0 != told }
        }
        let asked = PairingAskSent(session: WireBytes(ask.session), message: WireBytes(ask.message))
        let answer: PairingAnswer = try await untilAnswered(at: address, "/v1/pairing", asked, steps) { $0 != .waiting }
        guard case .answered(let message, let proof) = answer else { return .spent(Spent(ask: asked, answer: nil)) }

        let session: PairingSession
        do {
            session = try ask.hear(message: message, proof: proof)
        } catch {
            log.note("pairing: the server was given another code; a new one is shown")
            return .spent(Spent(ask: asked, answer: answer))
        }
        let introduction = try JSONEncoder().encode(Introduction(name: device))
        // Sealed once: the key is for one message.
        let shown = PairingProofSent(session: asked.session, proof: WireBytes(session.deviceProof), sealed: WireBytes(try session.seal(Array(introduction))))
        do {
            let done: PairingDone = try await untilAnswered(at: address, "/v1/pairing/proof", shown, steps) { _ in true }
            let opened = try session.open(done.sealed.bytes)
            let handover = try JSONDecoder().decode(Handover.self, from: Data(opened))
            return .joined(EcranLink(address: address, name: name, key: handover.key, credential: handover.credential).serverLink)
        } catch let refusal as ServerAsk.Refusal {
            log.note("pairing: the server did not take the proof (HTTP \(refusal.status)); a new code is shown")
            return .spent(Spent(ask: asked, answer: nil))
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            log.note("pairing: what the server handed over could not be read; a new code is shown")
            return .spent(Spent(ask: asked, answer: nil))
        }
    }

    /// Asks the same until there is an answer that will do, and says when
    /// the server stops answering and when it does again. What the server
    /// refuses of the first step is its trouble and passes; of the second,
    /// it is the answer.
    private func untilAnswered<Answer: Decodable>(at address: ServerAddress, _ path: String, _ body: any Encodable,
                                                  _ steps: AsyncStream<PairingStep>.Continuation,
                                                  will: (Answer) -> Bool) async throws -> Answer {
        let server = ServerAsk(address: address, http: http)
        var answers = true
        func say(_ now: Bool) {
            guard now != answers else { return }
            answers = now
            steps.yield(.answering(now))
        }
        while true {
            try Task.checkCancellation()
            do {
                let answer: Answer = try await server.send("POST", path, body, timeout: 8)
                say(true)
                if will(answer) { return answer }
            } catch let refusal as ServerAsk.Refusal where refusal.word == "refused" && path.hasSuffix("/proof") {
                throw refusal
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                say(false)
            }
            try await pause()
        }
    }
}
