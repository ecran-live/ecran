import Domain
import Foundation
import Networking

/// A request to a server as the contract has it: JSON both ways, the
/// device's credential in its header, and a failure read as its word.
struct ServerAsk: Sendable {
    let address: ServerAddress
    var credential: Credential?
    let http: any HTTPExchange
    /// The key the server is held to at that address; nil where its
    /// certificate is the system's to look at.
    var heldTo: [UInt8]?
    /// Told when the server says that the credential is no device's.
    var parted: @Sendable () -> Void = {}
    /// Told when another server answers there.
    var another: @Sendable () -> Void = {}

    /// An answer that is not the one asked for.
    struct Refusal: Error, Equatable {
        let status: Int
        /// Nil where the answer was no failure of the contract's: something
        /// else answers there, or something between.
        let word: String?
    }

    /// It throws `Refusal`, `HTTPError` or `CancellationError`.
    func send<Answer: Decodable>(_ method: String, _ path: String, _ body: (any Encodable)? = nil, timeout: TimeInterval,
                                 as type: Answer.Type = Answer.self) async throws -> Answer {
        try await answer(to: method, path, body, timeout: timeout, with: 200).json(type)
    }

    /// Something the server is told, and has nothing to say to.
    func tell(_ path: String, _ body: any Encodable, timeout: TimeInterval) async throws {
        _ = try await answer(to: "POST", path, body, timeout: timeout, with: 204)
    }

    /// The same, by another method: something put there, or taken away.
    func tell(_ method: String, _ path: String, _ body: (any Encodable)?, timeout: TimeInterval) async throws {
        _ = try await answer(to: method, path, body, timeout: timeout, with: 204)
    }

    /// A picture of the server's catalogue: its bytes, asked for with the
    /// credential as everything is, where the server says it is a picture.
    func picture(at url: URL, timeout: TimeInterval) async throws -> Data {
        var headers = ["Accept": "image/jpeg, image/png, image/webp"]
        if let credential { headers["Authorization"] = credential.header }
        let answer: HTTPAnswer
        do {
            answer = try await http.send("GET", url, headers: headers, body: nil, timeout: timeout)
        } catch HTTPError.anotherKey {
            another()
            throw HTTPError.anotherKey
        }
        guard answer.status == 200, ["image/jpeg", "image/png", "image/webp"].contains(answer.header("Content-Type") ?? "") else {
            let word = try? answer.json(FailureWord.self).word
            if answer.status == 401, word == "not-paired", credential != nil { parted() }
            throw Refusal(status: answer.status, word: word)
        }
        return answer.body
    }

    private func answer(to method: String, _ path: String, _ body: (any Encodable)?, timeout: TimeInterval, with status: Int) async throws -> HTTPAnswer {
        guard let url = address.url(path) else { throw HTTPError.unreadable }
        var headers = ["Accept": "application/json"]
        if body != nil { headers["Content-Type"] = "application/json" }
        if let credential { headers["Authorization"] = credential.header }
        let answer: HTTPAnswer
        do {
            answer = try await http.send(method, url, headers: headers, body: body.map { try JSONEncoder().encode($0) }, timeout: timeout)
        } catch HTTPError.anotherKey {
            another()
            throw HTTPError.anotherKey
        }
        guard answer.status == status else {
            let word = try? answer.json(FailureWord.self).word
            // The word and its status together: a page in between that asks
            // for a sign-in of its own says nothing of this device.
            if answer.status == 401, word == "not-paired", credential != nil { parted() }
            throw Refusal(status: answer.status, word: word)
        }
        return answer
    }
}

extension Failure {
    /// A request of a paired device's that failed, for a screen.
    static func server(_ error: any Error) -> any Error {
        switch error {
        case let refusal as ServerAsk.Refusal where refusal.word == "not-paired":
            return Failure("The server knows no device by this credential: it is to be paired again.", .notPaired, from: .server)
        case let refusal as ServerAsk.Refusal where refusal.status == 503 && refusal.word == "unavailable":
            return Failure("The server answered \"unavailable\": nothing it asked answered.", .noneAnsweredIt, from: .server)
        case let refusal as ServerAsk.Refusal where refusal.status == 403 && refusal.word == "guest-over":
            return Failure("The server answered \"guest-over\": this guest's last day is over.", .guestOver, from: .server)
        case let refusal as ServerAsk.Refusal where refusal.status == 429 && refusal.word == "busy":
            return Failure("The server answered \"busy\": a guest asked more than a guest may.", .askedTooMuch, from: .server)
        case let refusal as ServerAsk.Refusal:
            return Failure("The server answered HTTP \(refusal.status)\(refusal.word.map { ", \"\($0)\"" } ?? "").", .status(refusal.status), from: .server)
        case HTTPError.timedOut(let seconds):
            return Failure(HTTPError.timedOut(seconds: seconds).words(who: "the server"), .timedOut(seconds: seconds), from: .server)
        case HTTPError.unreachable(let why):
            return Failure(HTTPError.unreachable(why).words(who: "the server"), .unreachable(why), from: .server)
        case HTTPError.status(let code):
            return Failure(HTTPError.status(code).words(who: "the server"), .status(code), from: .server)
        case HTTPError.unreadable:
            return Failure(HTTPError.unreadable.words(who: "the server"), .unreadable, from: .server)
        case HTTPError.anotherKey:
            return Failure(HTTPError.anotherKey.words(who: "the server"), .anotherServer, from: .server)
        case HTTPError.notSecure(let host):
            return Failure(HTTPError.notSecure(host: host).words(who: "the server"), .notSecure(host: host), from: .server)
        default:
            return error
        }
    }
}
