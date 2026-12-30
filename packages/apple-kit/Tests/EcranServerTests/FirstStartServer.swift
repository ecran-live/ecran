import CryptoKit
import Domain
import Foundation
import Networking
@testable import EcranServer
@testable import Pairing

/// The server's side of a first start from an app, for these tests: it
/// answers an ask from what it kept of its word, and takes the proof of
/// whoever holds the word. The real one is `apps/server/core`.
final class FirstStartServer: HTTPExchange, @unchecked Sendable {
    private let lock = NSLock()
    private let held: [UInt8]
    private var stands: String
    private var answered: [UInt8: PairingSession] = [:]
    private var bodies: [(path: String, body: Data)] = []
    /// Answers that go astray: what the device gets in their place, one
    /// after the other, before the server's own.
    private var astray: [String: [Result<HTTPAnswer, HTTPError>]]
    private(set) var introduced: [String] = []
    private var headers: [[String: String]] = []

    /// `word`: the server's own, as it was made.
    init(word: String, stands: String = "open", astray: [String: [Result<HTTPAnswer, HTTPError>]] = [:]) {
        held = PairingAsk.held(of: word)
        self.stands = stands
        self.astray = astray
    }

    func sent(_ path: String) -> [Data] { lock.withLock { bodies.filter { $0.path == path }.map(\.body) } }
    var everythingSent: [Data] { lock.withLock { bodies.map(\.body) } }
    var credentialsSent: [String] { lock.withLock { headers.compactMap { $0["Authorization"] } } }

    func send(_ method: String, _ url: URL, headers: [String: String], body: Data?, timeout: TimeInterval) async throws -> HTTPAnswer {
        try lock.withLock {
            let path = url.path
            self.headers.append(headers)
            bodies.append((path, body ?? Data()))
            if var queue = astray[path], !queue.isEmpty {
                let first = queue.removeFirst()
                astray[path] = queue
                return try first.get()
            }
            if method == "GET", path == "/v1/first-start" { return PairingServer.json(["state": stands]) }
            guard method == "POST", stands == "open", let sent = body.flatMap({ try? JSONSerialization.jsonObject(with: $0) as? [String: String] }),
                  let sid = sent["session"].flatMap({ WireBytes($0)?.bytes }) else { return PairingServer.refused }
            if path == "/v1/first-start" {
                guard let message = WireBytes(sent["message"] ?? "")?.bytes else { return PairingServer.refused }
                let scalar = [UInt8](repeating: 7, count: 32)
                let mine = try CPace.share(secret: held, channel: CPace.firstStartChannel, sid: sid, scalar: scalar)
                let session = PairingSession(sid: sid, k: try CPace.multiply(scalar, message), asked: message, answered: mine)
                answered[sid[0]] = session
                let proof = Array(HMAC<SHA512>.authenticationCode(for: session.answered, using: session.proofKey))
                return PairingServer.json(["state": "answered", "message": WireBytes(mine).text, "proof": WireBytes(proof).text])
            }
            guard path == "/v1/first-start/proof", let session = answered[sid[0]], sent["proof"] == WireBytes(session.deviceProof).text,
                  let sealed = sent["sealed"].flatMap({ WireBytes($0)?.bytes }) else { return PairingServer.refused }
            introduced.append(String(decoding: try session.open(sealed, .fromDevice), as: UTF8.self))
            let handover = Array(#"{"server":{"key":"\#(PairingServer.key)"},"credential":"\#(PairingServer.credential)"}"#.utf8)
            return PairingServer.json(["sealed": WireBytes(try session.seal(handover, .fromServer)).text])
        }
    }

    func held(to key: HeldKey) -> any HTTPExchange { self }
}
