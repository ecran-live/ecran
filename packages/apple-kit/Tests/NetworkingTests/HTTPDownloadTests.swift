import Foundation
import Network
@testable import Networking
import Testing

/// A GET whose body is handed on as it comes, within a most.
@Suite struct HTTPDownloadTests {
    /// One port of this machine that answers every request by what its path
    /// says, and keeps what was asked.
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

        private static func answer(to request: String) -> Data {
            let body = Data(repeating: UInt8(ascii: "a"), count: 100_000)
            if request.hasPrefix("GET /on ") {
                return Data("HTTP/1.1 302 Found\r\nLocation: /whole\r\nContent-Length: 0\r\nConnection: close\r\n\r\n".utf8)
            }
            if request.hasPrefix("GET /none ") {
                return Data("HTTP/1.1 404 Not Found\r\nContent-Length: 9\r\nConnection: close\r\n\r\nnot there".utf8)
            }
            if request.hasPrefix("GET /claims ") {
                // Says a long body, and sends its beginning alone: enough
                // of it, and its type said, for the system to hand the
                // answer's head on without waiting for more.
                return Data("HTTP/1.1 200 OK\r\nContent-Type: application/octet-stream\r\nContent-Length: 1000000\r\n\r\n".utf8) + body.prefix(2000)
            }
            if request.hasPrefix("GET /unsaid ") {
                // No length said: the body ends with the connection.
                return Data("HTTP/1.1 200 OK\r\nConnection: close\r\n\r\n".utf8) + body
            }
            return Data("HTTP/1.1 200 OK\r\nContent-Length: \(body.count)\r\nConnection: close\r\n\r\n".utf8) + body
        }

        func start() async -> UInt16 {
            listener.newConnectionHandler = { [self] connection in
                connection.start(queue: queue)
                connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { data, _, _, _ in
                    let request = String(decoding: data ?? Data(), as: UTF8.self)
                    self.seen.append(request)
                    connection.send(content: Self.answer(to: request), completion: .contentProcessed { _ in
                        // The one that sends a beginning alone goes on holding the line.
                        if !request.hasPrefix("GET /claims ") { connection.cancel() }
                    })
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

    /// What was handed on, put together.
    private final class Taken: @unchecked Sendable {
        private let lock = NSLock()
        private var bytes = 0
        func add(_ more: Data) { lock.withLock { bytes += more.count } }
        var count: Int { lock.withLock { bytes } }
    }

    private struct Refused: Error {}

    @Test func aBodyIsHandedOnWholeAndNeverMoreOfItThanTheMost() async throws {
        let answers = try Answers()
        defer { answers.stop() }
        let port = await answers.start()
        let download = URLSessionHTTPDownload(userAgent: "Ecran-test (https://ecran.live)")
        func get(_ path: String, most: Int64, into: @escaping @Sendable (Data) throws -> Void) async throws -> Downloaded {
            try await download.get(try #require(URL(string: "http://127.0.0.1:\(port)/\(path)")), most: most, timeout: 5, within: 10, into: into)
        }

        // Whole, where it is as long as the most or shorter.
        let whole = Taken()
        #expect(try await get("whole", most: 100_000) { whole.add($0) } == .status(200))
        #expect(whole.count == 100_000)
        #expect(answers.requests.last?.contains("User-Agent: Ecran-test (https://ecran.live)") == true)

        // A body that says it is longer is not begun: nothing of it is
        // handed on, and nothing of it is waited for.
        let said = Taken()
        #expect(try await get("whole", most: 99_999) { said.add($0) } == .longer)
        #expect(said.count == 0)
        let claims = Taken()
        #expect(try await get("claims", most: 999_999) { claims.add($0) } == .longer)
        #expect(claims.count == 0)

        // One that says no length is ended once more came than the most,
        // and what was handed on is never more.
        let unsaid = Taken()
        #expect(try await get("unsaid", most: 50_000) { unsaid.add($0) } == .longer)
        #expect(unsaid.count <= 50_000)
        let fits = Taken()
        #expect(try await get("unsaid", most: 100_000) { fits.add($0) } == .status(200))
        #expect(fits.count == 100_000)

        // Another status: its body is not handed on.
        let none = Taken()
        #expect(try await get("none", most: 100_000) { none.add($0) } == .status(404))
        #expect(none.count == 0)

        // An address that sends on to another is not followed.
        let before = answers.requests.count
        let on = Taken()
        #expect(try await get("on", most: 100_000) { on.add($0) } == .status(302))
        #expect(on.count == 0 && answers.requests.count == before + 1)

        // Whoever takes the body refuses it: the request is ended.
        #expect(try await get("whole", most: 100_000) { _ in throw Refused() } == .notTaken)
    }

    @Test func aHostThatIsNotThereIsAFailureThatNamesNoAddress() async throws {
        let answers = try Answers()
        let port = await answers.start()
        answers.stop()
        let download = URLSessionHTTPDownload(userAgent: "test")
        let url = try #require(URL(string: "http://127.0.0.1:\(port)/whole"))
        do {
            _ = try await download.get(url, most: 10, timeout: 2, within: 2) { _ in }
            Issue.record("a port nobody listens on answered")
        } catch let error as HTTPError {
            #expect(!error.words(who: "the update feed").contains("127.0.0.1"))
        }
    }
}
