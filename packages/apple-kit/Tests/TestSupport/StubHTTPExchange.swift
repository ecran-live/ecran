import Foundation
import Networking

/// Answers each request by its method and address ("POST https://…"),
/// and remembers what was sent. One not in the table is a 404; a list
/// of answers is given one after the other, the last one from then on.
public final class StubHTTPExchange: HTTPExchange, @unchecked Sendable {
    public struct Sent: Sendable {
        public let method: String
        public let url: URL
        public let headers: [String: String]
        public let body: Data?

        /// The body as the JSON object it is; empty where it is none.
        public var json: [String: Any] {
            body.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:]
        }

        public var line: String { "\(method) \(url.absoluteString)" }
    }

    public enum Answer: Sendable {
        case status(Int, String = "", headers: [String: String] = [:])
        case failure(HTTPError)
    }

    private let lock = NSLock()
    private var answers: [String: [Answer]]
    private var kept: [Sent] = []
    private var keys: [HeldKey] = []

    public init(_ answers: [String: [Answer]] = [:]) {
        self.answers = answers
    }

    public var sent: [Sent] {
        lock.withLock { kept }
    }

    /// The keys this was held to, in the order it was.
    public var heldTo: [HeldKey] { lock.withLock { keys } }

    public func held(to key: HeldKey) -> any HTTPExchange {
        lock.withLock { keys.append(key) }
        return self
    }

    public func answer(_ line: String, with answers: [Answer]) {
        lock.withLock { self.answers[line] = answers }
    }

    public func send(_ method: String, _ url: URL, headers: [String: String], body: Data?, timeout: TimeInterval) async throws -> HTTPAnswer {
        let sent = Sent(method: method, url: url, headers: headers, body: body)
        let answer: Answer? = lock.withLock {
            kept.append(sent)
            guard var queue = answers[sent.line], let first = queue.first else { return nil }
            if queue.count > 1 {
                queue.removeFirst()
                answers[sent.line] = queue
            }
            return first
        }
        switch answer {
        case .status(let status, let body, let headers): return HTTPAnswer(status: status, body: Data(body.utf8), headers: headers)
        case .failure(let error): throw error
        case nil: return HTTPAnswer(status: 404)
        }
    }
}
