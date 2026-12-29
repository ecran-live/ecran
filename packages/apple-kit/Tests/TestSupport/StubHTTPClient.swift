import Foundation
import Networking

/// Answers each GET from a table keyed by the URL's text, and remembers
/// what was asked. A URL not in the table is a 404.
public final class StubHTTPClient: HTTPClient, @unchecked Sendable {
    public enum Answer: Sendable {
        case body(String)
        case failure(HTTPError)
    }

    private let lock = NSLock()
    private var answers: [String: Answer]
    private var asked: [URL] = []

    public init(_ answers: [String: Answer] = [:]) {
        self.answers = answers
    }

    public var requests: [URL] {
        lock.withLock { asked }
    }

    public func get(_ url: URL, timeout: TimeInterval) async throws -> Data {
        let answer = lock.withLock {
            asked.append(url)
            return answers[url.absoluteString]
        }
        switch answer {
        case .body(let text): return Data(text.utf8)
        case .failure(let error): throw error
        case nil: throw HTTPError.status(404)
        }
    }
}
