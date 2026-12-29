import Domain
@testable import EcranServer
import Foundation
import Networking
import Testing
import TestSupport

/// A profile's list on an Ecran server, held to the contract's own
/// example files: what the server's tests are held to as well.
@Suite struct EcranListTests {
    private static let now = Date(timeIntervalSince1970: 1_897_000_000)
    private let link = EcranLink(address: try! ServerAddress(typed: "10.0.0.2"), name: "Ecran", key: WireBytes(PairingServer.key)!,
                                 credential: Credential(PairingServer.credential)!)
    private let list = "https://10.0.0.2:32726/v1/profiles/everyone/list"

    private func ago(_ seconds: Double) -> Date { Self.now.addingTimeInterval(-seconds) }

    /// The ways' own, told the time: a test's clock stands.
    private func keeping(_ http: StubHTTPExchange) throws -> EcranList {
        var keeping = try #require(EcranWays(http: http).list(on: link.serverLink) as? EcranList)
        keeping.now = { Self.now }
        return keeping
    }

    private func changed(_ body: Data, since mark: String? = nil) async throws -> ListChanged {
        let at = "GET \(list)" + (mark.map { "?since=\($0)" } ?? "")
        return try await keeping(StubHTTPExchange([at: [.status(200, String(decoding: body, as: UTF8.self))]])).changed(since: mark, of: "everyone")
    }

    @Test func everyGoodExampleOfAListIsRead() async throws {
        #expect(try await changed(Examples.good("list", "what-changed")) == ListChanged(lines: [
            ListLine(titleID: "tt0063350", kind: .film, state: .on, at: ago(40)),
            ListLine(titleID: "tt0108778", kind: .series, state: .off, at: ago(12)),
        ], mark: "3f9a1c0b7d2e4f60-42", whole: false))
        #expect(try await changed(Examples.good("list", "nothing-kept-yet")) == ListChanged(lines: [], mark: "0", whole: true))
        #expect(try await changed(Examples.good("list", "nothing-changed")) == ListChanged(lines: [], mark: "3f9a1c0b7d2e4f60-42", whole: false))
        let all = try await changed(Examples.good("list", "all-of-them"))
        #expect(all.whole && all.lines.map(\.titleID) == ["tt0025316", "tt0108778", "tt0063350"])
        for example in try Examples.all("list", "good") {
            _ = try await changed(example.data)
        }
        // The mark is said back as it came, and one that is none is not said.
        _ = try await changed(Examples.good("list", "nothing-changed"), since: "3f9a1c0b7d2e4f60-42")
        let http = StubHTTPExchange(["GET \(list)": [.status(200, #"{"lines":[],"mark":"0","whole":true}"#)]])
        _ = try await keeping(http).changed(since: "../x", of: "everyone")
        #expect(http.sent.map(\.line) == ["GET \(list)"])
    }

    @Test func everyBadExampleIsNoAnswer() async throws {
        for example in try Examples.all("list", "bad") {
            await #expect(throws: Failure.self, "\(example.name)") { try await changed(example.data) }
        }
        // And an answer with a line that is none is no answer, though the
        // others in it are good.
        let good = try Examples.good("list-line", "a-film-on")
        for example in try Examples.all("list-line", "bad") {
            let body = Data(#"{"mark":"0","lines":["#.utf8) + good + Data(",".utf8) + example.data + Data("]}".utf8)
            await #expect(throws: Failure.self, "\(example.name)") { try await changed(body) }
        }
        // More lines than a list is ever told in.
        let many = (0...ListAnswer.most).map { #"{"title":{"kind":"movie","ids":{"imdb":"tt\#(1_000_000 + $0)"}},"state":"off","ago":1}"# }.joined(separator: ",")
        await #expect(throws: Failure.self) { try await changed(Data(#"{"mark":"0","lines":[\#(many)]}"#.utf8)) }
    }

    @Test func aLineIsSaidAsTheContractsExamplesSayIt() async throws {
        for example in try Examples.all("list-line", "good") {
            let wanted = try #require(try JSONSerialization.jsonObject(with: example.data) as? NSDictionary)
            let read = try await changed(Data(#"{"mark":"0","lines":["#.utf8) + example.data + Data("]}".utf8))
            let line = try #require(read.lines.first)
            let http = StubHTTPExchange(["POST \(list)": [.status(204)]])
            try await keeping(http).tell([line], of: "everyone")
            let sent = try #require(http.sent.first)
            #expect(sent.line == "POST \(list)" && sent.headers["Content-Type"] == "application/json", "\(example.name)")
            #expect(sent.headers["Authorization"] == "Bearer \(PairingServer.credential)")
            #expect((sent.json["lines"] as? [NSDictionary]) == [wanted], "\(example.name)")
        }
    }

    /// A server is told how long ago, by this device's clock, in whole
    /// seconds and never of the future; a title it has no id for is told
    /// to nobody, and neither is more than it takes at once.
    @Test func aServerIsToldHowLongAgoAndOnlyWhatItKeeps() async throws {
        let http = StubHTTPExchange(["POST \(list)": [.status(204)]])
        let keeping = try keeping(http)
        try await keeping.tell([
            ListLine(titleID: "tt0063350", kind: .film, state: .on, at: ago(90.4)),
            ListLine(titleID: "tt0108778", kind: .series, state: .off, at: Self.now.addingTimeInterval(3600)),
            ListLine(titleID: "tt0025316", kind: .film, state: .on, at: ago(20 * 365 * 86400)),
            ListLine(titleID: "a-file", kind: .film, state: .on, at: ago(5)),
        ], of: "everyone")
        let said = try #require(http.sent.first?.json["lines"] as? [[String: Any]])
        #expect(said.map { $0["ago"] as? Int } == [90, 0, 315_360_000])
        #expect(said.allSatisfy { $0["at"] == nil && ($0["title"] as? [String: Any])?["season"] == nil })
        #expect(keeping.keeps("tt0063350") && !keeping.keeps("a-file") && keeping.atOnce == 20)
        try await keeping.tell([ListLine(titleID: "a-file", kind: .film, state: .on, at: ago(5))], of: "everyone")
        #expect(http.sent.count == 1)
        let many = (0..<21).map { ListLine(titleID: "tt\(1_000_000 + $0)", kind: .film, state: .on, at: ago(1)) }
        await #expect(throws: Failure.self) { try await keeping.tell(many, of: "everyone") }
        await #expect(throws: Failure.self) { try await keeping.tell(Array(many.prefix(1)), of: "every/one") }
        #expect(http.sent.count == 1)
    }

    /// What a device has something to do about is said as that: a guest
    /// who told more than a guest may, and a profile that is gone.
    @Test func aRefusalADeviceActsOnIsSaidAsThat() async throws {
        let busy = StubHTTPExchange(["POST \(list)": [.status(429, #"{"error":{"word":"busy"}}"#)], "GET \(list)": [.status(404, #"{"error":{"word":"not-found"}}"#)]])
        let line = ListLine(titleID: "tt0063350", kind: .film, state: .on, at: Self.now)
        await #expect(throws: StandingRefusal.busy) { try await keeping(busy).tell([line], of: "everyone") }
        await #expect(throws: StandingRefusal.noSuchProfile) { try await keeping(busy).changed(since: nil, of: "everyone") }
        let down = StubHTTPExchange(["POST \(list)": [.status(500, "")]])
        await #expect(throws: Failure.self) { try await keeping(down).tell([line], of: "everyone") }
    }
}
