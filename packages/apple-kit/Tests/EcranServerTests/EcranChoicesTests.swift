import Domain
@testable import EcranServer
import Foundation
import Networking
import Testing
import TestSupport

/// What a profile chose on an Ecran server, held to the contract's own
/// example files: what the server's tests are held to as well.
@Suite struct EcranChoicesTests {
    private static let now = Date(timeIntervalSince1970: 1_897_000_000)
    private let link = EcranLink(address: try! ServerAddress(typed: "10.0.0.2"), name: "Ecran", key: WireBytes(PairingServer.key)!,
                                 credential: Credential(PairingServer.credential)!)
    private let choices = "https://10.0.0.2:32726/v1/profiles/everyone/choices"

    private func ago(_ seconds: Double) -> Date { Self.now.addingTimeInterval(-seconds) }

    /// The ways' own, told the time: a test's clock stands.
    private func keeping(_ http: StubHTTPExchange) throws -> EcranChoices {
        var keeping = try #require(EcranWays(http: http).choices(on: link.serverLink) as? EcranChoices)
        keeping.now = { Self.now }
        return keeping
    }

    private func changed(_ body: Data, since mark: String? = nil) async throws -> ChoicesChanged {
        let at = "GET \(choices)" + (mark.map { "?since=\($0)" } ?? "")
        return try await keeping(StubHTTPExchange([at: [.status(200, String(decoding: body, as: UTF8.self))]])).changed(since: mark, of: "everyone")
    }

    private var commentary: KeptTrackChoice {
        KeptTrackChoice(titleID: "tt0063350", choice: TrackChoice(audio: TrackWish(language: "en", name: "Commentary", channels: 2), subtitles: .off), at: ago(40))
    }

    @Test func everyGoodExampleOfTheChoicesIsRead() async throws {
        #expect(try await changed(Examples.good("choices", "what-changed")) == ChoicesChanged(
            choices: Choices(subtitles: .init(.language("ro"), at: ago(300)), tracks: [commentary]), mark: "3f9a1c0b7d2e4f60-42", whole: false))
        #expect(try await changed(Examples.good("choices", "nothing-kept-yet")) == ChoicesChanged(choices: Choices(), mark: "0", whole: true))
        #expect(try await changed(Examples.good("choices", "nothing-changed")) == ChoicesChanged(choices: Choices(), mark: "3f9a1c0b7d2e4f60-42", whole: false))
        let all = try await changed(Examples.good("choices", "all-of-them"))
        #expect(all.whole && all.choices.subtitles == .init(.off, at: ago(300)))
        #expect(all.choices.look == .init(SubtitleLook(size: .large, hasBackground: true), at: ago(86400)))
        #expect(all.choices.skipsIntros == .init(true, at: ago(86400)) && all.choices.cleared == ago(604_800))
        #expect(all.choices.tracks == [
            KeptTrackChoice(titleID: "tt0025316", choice: TrackChoice(subtitles: .track(TrackWish(language: "pt-br", isForHardOfHearing: true))), at: ago(7200)),
            KeptTrackChoice(titleID: "tt0108778", choice: TrackChoice(audio: TrackWish(language: "ja", channels: 6),
                                                                      subtitles: .track(TrackWish(language: "en", name: "Signs & Songs", isForced: true))), at: ago(12)),
            commentary,
        ])
        for example in try Examples.all("choices", "good") {
            _ = try await changed(example.data)
        }
    }

    @Test func everyBadExampleIsNoAnswer() async throws {
        for example in try Examples.all("choices", "bad") {
            await #expect(throws: Failure.self, "\(example.name)") { try await changed(example.data) }
        }
        // What a device may not say, a server may not either: each bad
        // example of what is told is no answer, with a mark and the tracks
        // an answer always has.
        for example in try Examples.all("choices-told", "bad") {
            var said = try #require(try JSONSerialization.jsonObject(with: example.data) as? [String: Any])
            // Nothing said, and no tracks, are an answer where nothing changed.
            guard !said.isEmpty, (said["tracks"] as? [Any])?.isEmpty != true else { continue }
            // As many titles as may be told at once is a device's bound.
            if let tracks = said["tracks"] as? [Any], tracks.count > EcranChoices.tracksAtOnce { continue }
            said["mark"] = "0"
            said["tracks"] = said["tracks"] ?? [Any]()
            let body = try JSONSerialization.data(withJSONObject: said)
            await #expect(throws: Failure.self, "\(example.name)") { try await changed(body) }
        }
    }

    @Test func whatIsChosenIsSaidAsTheContractsExamplesSayIt() async throws {
        for example in try Examples.all("choices-told", "good") {
            let wanted = try #require(try JSONSerialization.jsonObject(with: example.data) as? NSDictionary)
            // Read as an answer would be, and said again: the same.
            var answer = try #require(wanted as? [String: Any])
            answer["mark"] = "0"
            answer["tracks"] = answer["tracks"] ?? [Any]()
            let read = try await changed(try JSONSerialization.data(withJSONObject: answer))
            let http = StubHTTPExchange(["POST \(choices)": [.status(204)]])
            try await keeping(http).tell(read.choices, of: "everyone")
            let sent = try #require(http.sent.first, "\(example.name)")
            #expect(sent.line == "POST \(choices)" && sent.headers["Content-Type"] == "application/json", "\(example.name)")
            #expect(sent.headers["Authorization"] == "Bearer \(PairingServer.credential)")
            #expect((sent.json as NSDictionary) == wanted, "\(example.name)")
        }
    }

    /// A server is told how long ago, in whole seconds and never of the
    /// future; and only what the contract has words for. A track's own
    /// name that it does not take is left out, and the track said by its
    /// other words; a language it does not write, or a title it has no id
    /// for, is told to nobody.
    @Test func aServerIsToldOnlyWhatTheContractHasWordsFor() async throws {
        let http = StubHTTPExchange(["POST \(choices)": [.status(204)]])
        let keeping = try keeping(http)
        let long = String(repeating: "ș", count: 65)
        func heard(_ id: String, _ wish: TrackWish, at: Date = Self.now) -> KeptTrackChoice { KeptTrackChoice(titleID: id, choice: TrackChoice(audio: wish), at: at) }
        try await keeping.tell(Choices(
            subtitles: .init(.language("pt-br"), at: ago(5)), look: .init(SubtitleLook(size: .small, hasBackground: false), at: ago(90.4)),
            skipsIntros: .init(false, at: Self.now.addingTimeInterval(3600)), cleared: ago(20 * 365 * 86400),
            tracks: [
                heard("tt0000001", TrackWish(language: "en", name: long, channels: 6), at: ago(7)),
                heard("tt0000002", TrackWish(language: "en", name: "Commentary\nby its makers", channels: 0)),
                heard("tt0000003", TrackWish(language: "EN-us")),
                heard("a-file", TrackWish(language: "en")),
                KeptTrackChoice(titleID: "tt0000004", choice: TrackChoice(), at: Self.now),
            ]), of: "everyone")
        let said = try #require(http.sent.first?.json)
        #expect(said["subtitles"] == nil)
        #expect((said["look"] as? NSDictionary) == ["size": "small", "background": false, "ago": 90])
        #expect((said["intros"] as? NSDictionary) == ["skip": false, "ago": 0])
        #expect((said["cleared"] as? NSDictionary) == ["ago": 315_360_000])
        #expect((said["tracks"] as? [NSDictionary]) == [
            ["ids": ["imdb": "tt0000001"], "audio": ["language": "en", "channels": 6], "ago": 7],
            ["ids": ["imdb": "tt0000002"], "audio": ["language": "en"], "ago": 0],
        ])
        #expect(keeping.keeps(heard("tt0000001", TrackWish(language: "en", name: long))) && !keeping.keeps(heard("tt0000003", TrackWish(language: "EN-us"))))
        #expect(!keeping.keeps(heard("a-file", TrackWish(language: "en"))) && !keeping.keeps(KeptTrackChoice(titleID: "tt0000004", choice: TrackChoice(), at: Self.now)))
        #expect(keeping.keeps(.off) && keeping.keeps(.language("ro")) && !keeping.keeps(.language("pt-br")) && !keeping.keeps(.language("RO")))
        #expect(keeping.tracksAtOnce == 4)
        // Nothing the contract has words for is told to nobody, and more
        // titles than it takes at once are not sent.
        try await keeping.tell(Choices(subtitles: .init(.language("pt-br"), at: Self.now), tracks: [heard("a-file", TrackWish(language: "en"))]), of: "everyone")
        try await keeping.tell(Choices(), of: "everyone")
        #expect(http.sent.count == 1)
        let many = (0..<5).map { heard("tt\(1_000_000 + $0)", TrackWish(language: "en")) }
        await #expect(throws: Failure.self) { try await keeping.tell(Choices(tracks: many), of: "everyone") }
        await #expect(throws: Failure.self) { try await keeping.tell(Choices(cleared: Self.now), of: "every/one") }
        #expect(http.sent.count == 1)
    }

    /// A track's own name is somebody else's text, and a server's answer
    /// that has one outside its bounds is no answer.
    @Test func aTracksNameInAnAnswerIsHeldToItsBounds() async throws {
        func answer(_ name: String) -> Data {
            let escaped = String(decoding: try! JSONEncoder().encode(name), as: UTF8.self)
            return Data(#"{"mark":"0","tracks":[{"ids":{"imdb":"tt0063350"},"audio":{"language":"en","name":\#(escaped)},"ago":1}]}"#.utf8)
        }
        let longest = String(repeating: "\u{1F3AC}", count: 64)
        #expect(try await changed(answer(longest)).choices.tracks.first?.choice.audio?.name == longest)
        for name in [longest + "x", "", "a\nb", "a\tb", "a\u{1B}[2J", "a\u{85}b"] {
            await #expect(throws: Failure.self, "\(name.unicodeScalars.map(\.value))") { try await changed(answer(name)) }
        }
    }

    @Test func aRefusalADeviceActsOnIsSaidAsThat() async throws {
        let busy = StubHTTPExchange(["POST \(choices)": [.status(429, #"{"error":{"word":"busy"}}"#)], "GET \(choices)": [.status(404, #"{"error":{"word":"not-found"}}"#)]])
        await #expect(throws: StandingRefusal.busy) { try await keeping(busy).tell(Choices(cleared: Self.now), of: "everyone") }
        await #expect(throws: StandingRefusal.noSuchProfile) { try await keeping(busy).changed(since: nil, of: "everyone") }
    }
}
