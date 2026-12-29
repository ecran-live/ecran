import Domain
import Foundation
@testable import Presentation
import Testing
import TestSupport

@MainActor
@Suite struct StreamsModelTests {
    private let episode = Playable.episode(seriesID: "tt0108778", season: 10, number: 1)

    private let served: [StreamRow] = [
        StreamRow(id: 0, delivery: .ownFile, source: "Home", resolution: "1080P", release: "Friends.S10.1080p",
                  url: URL(string: "https://server.test/e1.secret-token/file/a")),
        StreamRow(id: 1, delivery: .hls, source: "Home·HLS", resolution: "1080P", release: "Friends.S10.1080p",
                  url: URL(string: "https://server.test/e1.secret-token/hls/a/playlist.m3u8")),
        StreamRow(id: 2, delivery: .elsewhere, source: "Elsewhere", resolution: "720P", release: "Friends.Complete.720p",
                  url: URL(string: "https://server.test/e1.secret-token/elsewhere/b")),
        StreamRow(id: 3, delivery: .none, source: "Public", release: "Friends.S10.480p"),
    ]

    @Test func theServersOrderIsKeptAndOnlyOfferedRowsAreShown() async {
        let served = served
        let model = StreamsModel(playable: episode, source: FakeStreamSource { _ in served }, log: RecordingLog())
        await model.loadIfNeeded()
        #expect(model.state.value?.map(\.id) == [0, 2])
    }

    @Test func theServerIsAskedForThisPlayable() async {
        let episode = episode
        let model = StreamsModel(playable: episode, source: FakeStreamSource { asked in
            #expect(asked == episode)
            return []
        }, log: RecordingLog())
        await model.loadIfNeeded()
        #expect(model.state == .loaded([]))
    }

    @Test func thePageComingBackIntoViewDoesNotAskTheServerAgain() async {
        let calls = Counter()
        let model = StreamsModel(playable: episode, source: FakeStreamSource { _ in
            calls.bump()
            return []
        }, log: RecordingLog())
        await model.loadIfNeeded()
        await model.loadIfNeeded()
        #expect(calls.value == 1)
    }

    @Test func aFailureIsShownInItsWordsAndLoadTriesAgain() async {
        let calls = Counter()
        let served = served
        let model = StreamsModel(playable: episode, source: FakeStreamSource { _ in
            if calls.bump() == 1 { throw Failure("The server did not answer within 60 s.") }
            return served
        }, log: RecordingLog())
        await model.loadIfNeeded()
        #expect(model.state == .failed("The server did not answer within 60 s."))
        await model.load()
        #expect(model.state.value?.count == 2)
    }

    @Test func theLogCountsRowsAndNeverHoldsAURL() async {
        let log = RecordingLog()
        let served = served
        let model = StreamsModel(playable: episode, source: FakeStreamSource { _ in served }, log: log)
        await model.loadIfNeeded()
        #expect(log.lines == ["rows for series tt0108778 S10E1: 2 offered of 4 from the server; top: 1080P Friends.S10.1080p"])
        #expect(log.lines.allSatisfy { !$0.contains("secret-token") && !$0.contains("http") })
    }
}
