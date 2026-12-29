import CryptoKit
import Foundation
import Networking
@testable import EcranServer
@testable import Pairing

/// The server's side of the two steps of a pairing, for these tests: an
/// owner types a code at some moment, and an ask made with that code is
/// answered. The real one is `apps/server/core`.
final class PairingServer: HTTPExchange, @unchecked Sendable {
    static let credential = "YS1tYWRlLXVwLWRldmljZQ.YSBtYWRlLXVwIHNlY3JldCwgb2Ygbm8gZGV2aWNlLi4"
    static let key = "MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEk9iVDTblXOEkOUHkHMJT8L3sEyt2eLwr_HI95EGeZhDQUTcKXO4PiMK86vGZZ4M-crZREUjbbJagiSoML7NcbA"

    private let lock = NSLock()
    private var typed: String?
    private var answered: [UInt8: PairingSession] = [:]
    private var bodies: [(path: String, body: Data)] = []
    /// Answers that go astray: what the device gets in their place, one
    /// after the other, before the server's own.
    private var astray: [String: [Result<HTTPAnswer, HTTPError>]]
    private(set) var introduced: [String] = []
    private var headers: [[String: String]] = []

    init(typed: String? = nil, astray: [String: [Result<HTTPAnswer, HTTPError>]] = [:]) {
        self.typed = typed
        self.astray = astray
    }

    func type(_ code: String?) { lock.withLock { typed = code } }
    func sent(_ path: String) -> [Data] { lock.withLock { bodies.filter { $0.path == path }.map(\.body) } }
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
            guard let sent = body.flatMap({ try? JSONSerialization.jsonObject(with: $0) as? [String: String] }),
                  let sid = sent["session"].flatMap({ WireBytes($0)?.bytes }) else { return Self.refused }
            if path == "/v1/pairing" {
                guard let typed else { return Self.json(["state": "waiting"]) }
                guard let message = WireBytes(sent["message"] ?? "")?.bytes else { return Self.refused }
                let scalar = [UInt8](repeating: 7, count: 32)
                let mine = try CPace.share(code: typed, sid: sid, scalar: scalar)
                let session = PairingSession(sid: sid, k: try CPace.multiply(scalar, message), asked: message, answered: mine)
                answered[sid[0]] = session
                let proof = Array(HMAC<SHA512>.authenticationCode(for: session.answered, using: session.proofKey))
                return Self.json(["state": "answered", "message": WireBytes(mine).text, "proof": WireBytes(proof).text])
            }
            guard let session = answered[sid[0]], sent["proof"] == WireBytes(session.deviceProof).text,
                  let sealed = sent["sealed"].flatMap({ WireBytes($0)?.bytes }) else { return Self.refused }
            introduced.append(String(decoding: try session.open(sealed, .fromDevice), as: UTF8.self))
            let handover = Array(#"{"server":{"key":"\#(Self.key)"},"credential":"\#(Self.credential)"}"#.utf8)
            return Self.json(["sealed": WireBytes(try session.seal(handover, .fromServer)).text])
        }
    }

    func held(to key: HeldKey) -> any HTTPExchange { self }

    static let refused = HTTPAnswer(status: 403, body: Data(#"{"error":{"word":"refused"}}"#.utf8))
    static func json(_ members: [String: String]) -> HTTPAnswer {
        HTTPAnswer(status: 200, body: try! JSONSerialization.data(withJSONObject: members))
    }
}
