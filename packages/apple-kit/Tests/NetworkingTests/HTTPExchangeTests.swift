import Foundation
import Network
@testable import Networking
import Testing

/// A request whose answer sends it on to another address.
@Suite struct HTTPExchangeTests {
    /// One port of this machine that answers every request by what its path
    /// says, and counts them.
    private final class Answers: @unchecked Sendable {
        private let queue = DispatchQueue(label: "answers")
        private let listener: NWListener
        private var seen: [String] = []

        init() throws {
            let only = NWParameters.tcp
            only.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
            listener = try NWListener(using: only)
        }

        var requests: [String] { queue.sync { seen } }

        func start() async -> UInt16 {
            listener.newConnectionHandler = { [self] connection in
                connection.start(queue: queue)
                connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { data, _, _, _ in
                    let request = String(decoding: data ?? Data(), as: UTF8.self)
                    self.seen.append(request)
                    let answer = request.hasPrefix("GET /on ") ? "HTTP/1.1 302 Found\r\nLocation: /there\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"
                        : "HTTP/1.1 200 OK\r\nContent-Length: 5\r\nConnection: close\r\n\r\nthere"
                    connection.send(content: Data(answer.utf8), completion: .contentProcessed { _ in connection.cancel() })
                }
            }
            return await withCheckedContinuation { ready in
                listener.stateUpdateHandler = { [listener] state in
                    if case .ready = state { ready.resume(returning: listener.port!.rawValue) }
                }
                listener.start(queue: queue)
            }
        }

        func stop() { listener.cancel() }
    }

    @Test func aServerThatSendsOnIsNotFollowedWhereThatIsAsked() async throws {
        let answers = try Answers()
        defer { answers.stop() }
        let port = await answers.start()
        let url = try #require(URL(string: "http://127.0.0.1:\(port)/on"))
        let stays = URLSessionHTTPExchange(userAgent: "test", followsRedirects: false)
        let answer = try await stays.send("GET", url, headers: ["Authorization": "Bearer made-up"], body: nil, timeout: 5)
        #expect(answer.status == 302)
        #expect(answers.requests.count == 1)
        let follows = URLSessionHTTPExchange(userAgent: "test")
        #expect(try await follows.send("GET", url, headers: [:], body: nil, timeout: 5).status == 200)
    }
}
