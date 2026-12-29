import Foundation
import Network
@testable import Networking
import Testing
import TestSupport

/// Requests to a server that is held to its key, against the system's own
/// `openssl` as the server.
@Suite struct HeldKeyTests {
    /// `openssl s_server`: with `answering`, a page for every request;
    /// without, it writes down whatever it was sent.
    private final class Shows {
        let url: URL
        private let process = Process()
        private let wrote: URL

        init(_ shown: ShownCertificate, answering: Bool) async throws {
            let port = Int.random(in: 20_000..<60_000)
            url = URL(string: "https://127.0.0.1:\(port)/")!
            wrote = FileManager.default.temporaryDirectory.appendingPathComponent("wrote-\(UUID().uuidString)")
            FileManager.default.createFile(atPath: wrote.path, contents: nil)
            process.executableURL = URL(fileURLWithPath: "/usr/bin/openssl")
            process.arguments = ["s_server", "-accept", String(port), "-cert", shown.file.path, "-key", shown.file.path] + (answering ? ["-www"] : ["-quiet"])
            process.standardInput = Pipe()
            process.standardOutput = try FileHandle(forWritingTo: wrote)
            process.standardError = FileHandle.nullDevice
            try process.run()
            try await Task.sleep(for: .milliseconds(400))
        }

        var heard: String { (try? String(contentsOf: wrote, encoding: .utf8)) ?? "" }

        deinit {
            process.terminate()
            try? FileManager.default.removeItem(at: wrote)
        }
    }

    /// One port of this machine that speaks no TLS: whatever it is sent, it
    /// answers in the clear and hangs up.
    private final class Plain: @unchecked Sendable {
        let url: URL
        private let listener: NWListener

        init() async throws {
            let only = NWParameters.tcp
            only.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
            let listener = try NWListener(using: only), queue = DispatchQueue(label: "plain")
            listener.newConnectionHandler = { connection in
                connection.start(queue: queue)
                connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { _, _, _, _ in
                    let answer = Data("HTTP/1.1 400 Bad Request\r\nContent-Length: 0\r\nConnection: close\r\n\r\n".utf8)
                    connection.send(content: answer, completion: .contentProcessed { _ in connection.cancel() })
                }
            }
            let port = await withCheckedContinuation { ready in
                listener.stateUpdateHandler = { [listener] state in
                    if case .ready = state { ready.resume(returning: listener.port!.rawValue) }
                }
                listener.start(queue: queue)
            }
            url = URL(string: "https://127.0.0.1:\(port)/")!
            self.listener = listener
        }

        deinit { listener.cancel() }
    }

    private let sent = ["Authorization": "Bearer made-up"]

    @Test func theServerThatShowsItsKeyIsAskedWhateverElseItsCertificateSays() async throws {
        // Its days are over, it names no address, and nobody vouches for it.
        let shown = try ShownCertificate(days: -2)
        let server = try await Shows(shown, answering: true)
        let http = URLSessionHTTPExchange(userAgent: "test").held(to: shown.held)
        #expect(try await http.send("GET", server.url, headers: sent, body: nil, timeout: 5).status == 200)
        // Held to nothing, the system refuses it, and the app says of which
        // name: its certificate is its operator's to mend.
        await #expect(throws: HTTPError.notSecure(host: server.url.host ?? "")) {
            try await URLSessionHTTPExchange(userAgent: "test").send("GET", server.url, headers: [:], body: nil, timeout: 5)
        }
    }

    /// What asks the catalogue holds to no key either, and says the same.
    @Test func aCertificateNobodyVouchesForIsSaidAsThatWhereNoServerIsAsked() async throws {
        let server = try await Shows(try ShownCertificate(days: -2), answering: true)
        await #expect(throws: HTTPError.notSecure(host: server.url.host ?? "")) {
            try await URLSessionHTTPClient(userAgent: "test").get(server.url, timeout: 5)
        }
    }

    /// Where a server is held to its key the system looks at no certificate,
    /// so what fails there is never said as one: the same failure that is a
    /// certificate's under a name is a server not reached at home.
    @Test func aHeldServerThatSpeaksNoTLSIsNotSaidAsACertificate() async throws {
        let plain = try await Plain()
        await #expect(throws: HTTPError.notSecure(host: plain.url.host ?? "")) {
            try await URLSessionHTTPExchange(userAgent: "test").send("GET", plain.url, headers: [:], body: nil, timeout: 5)
        }
        let http = URLSessionHTTPExchange(userAgent: "test").held(to: try ShownCertificate().held)
        await #expect { try await http.send("GET", plain.url, headers: sent, body: nil, timeout: 5) } throws: {
            if case .unreachable = $0 as? HTTPError { true } else { false }
        }
    }

    @Test func anotherServerIsSentNothing() async throws {
        let server = try await Shows(try ShownCertificate(), answering: false)
        let http = URLSessionHTTPExchange(userAgent: "test").held(to: try ShownCertificate().held)
        await #expect(throws: HTTPError.anotherKey) { try await http.send("GET", server.url, headers: sent, body: nil, timeout: 5) }
        try await Task.sleep(for: .milliseconds(200))
        #expect(!server.heard.contains("Bearer") && !server.heard.contains("GET"))
    }

    @Test func nothingGoesInTheClearWhereAServerIsHeld() async throws {
        let http = URLSessionHTTPExchange(userAgent: "test").held(to: try ShownCertificate().held)
        await #expect { try await http.send("GET", URL(string: "http://127.0.0.1:9/")!, headers: sent, body: nil, timeout: 5) } throws: {
            $0 as? HTTPError == .unreachable("this server is spoken to encrypted alone")
        }
    }

    @Test func aKeyIsReadInTheOneFormThePairingHandsItOver() throws {
        let key = try ShownCertificate().key
        #expect(key.count == 91 && HeldKey(key) != nil)
        #expect(HeldKey(Array(key.dropLast())) == nil && HeldKey(key + [0]) == nil && HeldKey([]) == nil)
        var another = key
        another[15] ^= 1
        #expect(HeldKey(another) == nil)
        var squeezed = key
        squeezed[26] = 2
        #expect(HeldKey(squeezed) == nil)
    }
}
