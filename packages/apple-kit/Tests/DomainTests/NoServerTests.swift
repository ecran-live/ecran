import Domain
import Foundation
import Testing

/// What the app has where it was handed no way to a server.
@Suite struct NoServerTests {
    private let link = ServerLink(host: "server.test", kept: "a made-up way back to server.test")
    private let episode = Playable.episode(seriesID: "tt0108778", season: 10, number: 1)
    private let friends = Title(id: "tt0108778", kind: .series, name: "Friends", trailer: "IEEbUzffzrk")

    @Test func whatWouldListOrTellFailsInWordsAndWhatMayKnowNothingKnowsNothing() async throws {
        let none = NoServer()
        await #expect(throws: Failure.self) { _ = try await none.streams(on: link).rows(for: episode) }
        await #expect(throws: Failure.self) { _ = try await none.charts(on: link).titles(of: .netflix) }
        #expect(try await none.releases(on: link, patience: nil).here(["tt0108778"]).isEmpty)
        #expect(try await none.releases(on: link, patience: 2).here(["tt0108778"]).isEmpty)
        #expect(try await none.related(on: link).related(to: friends) == nil)
        #expect(none.trailers(on: link).trailer(of: friends) == nil)
    }

    @Test func itBringsNoWordsAndKnowsNoRefusal() throws {
        let none = NoServer()
        #expect(none.phrases(in: .english) == nil && none.phrases(in: .romanian) == nil)
        let asked = try #require(URL(string: "https://server.test/e1.token/file/abc"))
        #expect(none.refusal(answered: URL(string: "https://server.test/instead/busy.mp4"), requested: asked) == nil)
    }
}
