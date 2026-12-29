import Domain
import Foundation
import Phrasebook
@testable import Presentation
import Testing
import TestSupport

@MainActor
@Suite struct LaunchModelTests {
    private let friends = Title(id: "tt0108778", kind: .series, name: "Friends")
    private let now = Date(timeIntervalSince1970: 1_000_000)

    private func episode(_ number: Int) -> Episode {
        Episode(seriesID: friends.id, season: 10, number: number, name: "Episode \(number)")
    }

    private func row(_ id: Int, _ release: String, _ delivery: StreamRow.Delivery = .ownFile, resolution: String = "1080P") -> StreamRow {
        StreamRow(id: id, delivery: delivery, source: "Home", resolution: resolution, release: release,
                  url: delivery == .none ? nil : URL(string: "https://server.test/e1.secret-token/file/\(id)?s=ab12"))
    }

    @Test func theServersFirstOfferedRowIsPlayed() async {
        let rows = [row(0, "Friends.S10.HLS", .hls), row(1, "Friends.S10.1080p"), row(2, "Friends.S10.720p", resolution: "720P")]
        let log = RecordingLog()
        let model = LaunchModel(intent: PlayIntent(title: friends, episode: episode(2)), source: FakeStreamSource { _ in rows },
                                history: MemoryWatchHistory(), log: log)
        #expect(model.state == .finding)
        await model.run()
        guard case .ready(let request) = model.state else {
            Issue.record("nothing was chosen")
            return
        }
        #expect(request.row == rows[1])
        #expect(request.heading == "Friends · S10 · E2")
        #expect(request.title == friends && request.episode == episode(2))
        #expect(log.lines == ["launch Friends · S10 · E2: 1080P Friends.S10.1080p (the server's first, of 3)"])
        #expect(log.lines.allSatisfy { !$0.contains("secret-token") && !$0.contains("http") })
    }

    @Test func aSeriesStaysOnTheReleaseItWasLastPlayedFrom() async {
        let rows = [row(0, "Friends.S10.1080p"), row(1, "Friends.S10.720p", resolution: "720P")]
        let history = MemoryWatchHistory([
            WatchEntry(playable: episode(1).playable, title: friends, episode: episode(1), position: 0, duration: 1320, watched: true,
                       at: now, release: "Friends.S10.720p"),
        ])
        let model = LaunchModel(intent: PlayIntent(title: friends, episode: episode(2)), source: FakeStreamSource { _ in rows },
                                history: history, log: RecordingLog())
        await model.run()
        guard case .ready(let request) = model.state else {
            Issue.record("nothing was chosen")
            return
        }
        #expect(request.row == rows[1])
    }

    @Test func aVersionTakenAheadForTheNextEpisodeIsNotAskedForAgain() async {
        let calls = Counter()
        let log = RecordingLog()
        let kept = row(1, "Friends.S10.1080p")
        let intent = PlayIntent(title: friends, episode: episode(2)).prepared(with: kept)
        let model = LaunchModel(intent: intent, source: FakeStreamSource { _ in
            calls.bump()
            return []
        }, history: MemoryWatchHistory(), log: log)
        await model.run()
        #expect(calls.value == 0)
        guard case .ready(let request) = model.state else {
            Issue.record("the prepared version was not taken")
            return
        }
        #expect(request.row == kept && request.episode == episode(2) && !request.fromStart)
        #expect(log.lines == ["launch Friends · S10 · E2: the version taken for it while the episode before it played; the server is not asked again"])
    }

    @Test func aVersionChosenByHandIsNotAskedFor() async {
        let calls = Counter()
        let chosen = row(4, "Friends.S10.480p")
        let model = LaunchModel(intent: PlayIntent(title: friends, episode: episode(2), row: chosen, fromStart: true),
                                source: FakeStreamSource { _ in
                                    calls.bump()
                                    return []
                                }, history: MemoryWatchHistory(), log: RecordingLog())
        await model.run()
        #expect(calls.value == 0)
        guard case .ready(let request) = model.state else {
            Issue.record("the chosen version was not taken")
            return
        }
        #expect(request.row == chosen && request.fromStart)
    }

    // MARK: a version that does not start

    private func playing(_ model: LaunchModel) -> PlaybackRequest? {
        if case .ready(let request) = model.state { return request }
        return nil
    }

    @Test func aVersionThatDidNotStartIsLeftForTheNextInTheServersOrder() async throws {
        let calls = Counter()
        // The server tags every address anew in each list: a version is known by what it is.
        let lists = [1, 2, 3, 4].map { tag in
            [row(0, "Friends.S10.1080p"), row(1, "Friends.S10.720p", resolution: "720P"), row(2, "Friends.S10.480p", resolution: "480P")].map {
                StreamRow(id: $0.id, delivery: $0.delivery, source: $0.source, resolution: $0.resolution, release: $0.release,
                          url: URL(string: "https://server.test/e1.secret-token/file/\($0.id)?s=tag\(tag)"))
            }
        }
        let log = RecordingLog()
        let model = LaunchModel(intent: PlayIntent(title: friends, episode: episode(2)), source: FakeStreamSource { _ in
            lists[calls.bump() - 1]
        }, history: MemoryWatchHistory(), log: log)
        await model.run()
        let first = try #require(playing(model))
        #expect(first.row == lists[0][0] && first.attempt == 1)

        await model.tryAnother(than: first)
        let second = try #require(playing(model))
        #expect(calls.value == 2)
        #expect(second.row == lists[1][1] && second.attempt == 2)
        #expect(log.lines.suffix(2) == [
            "launch Friends · S10 · E2: 1080P Friends.S10.1080p did not start; the server is asked for another version",
            "launch Friends · S10 · E2: 720P Friends.S10.720p (the server's first, of 3; 1 that did not start left out)",
        ])
        // Said of a play that is no longer the one on the screen: nothing.
        await model.tryAnother(than: first)
        #expect(calls.value == 2 && playing(model) == second)

        await model.tryAnother(than: second)
        let third = try #require(playing(model))
        #expect(third.row == lists[2][2] && third.attempt == 3)

        // Three were given their minute: it is not a version's fault any more.
        await model.tryAnother(than: third)
        #expect(model.state == .noneStarted(tried: 3))
        #expect(calls.value == 3)
        #expect(log.lines.last == "launch Friends · S10 · E2: 480P Friends.S10.480p did not start either; 3 versions tried, no more are")
        #expect(log.lines.allSatisfy { !$0.contains("secret-token") && !$0.contains("http") })

        // "Try again" begins afresh, with all of them.
        await model.retry()
        #expect(playing(model)?.row == lists[3][0] && playing(model)?.attempt == 1)
    }

    @Test func aVersionKeptAheadThatDoesNotStartIsLeftForTheReleaseLastPlayedOnceTheServerHasIt() async throws {
        // As it once happened: the list the next episode's version was
        // taken from had only public releases; asked again, the server
        // has the pack.
        let publicRow = row(4, "Friends Season 10 S10 (1080p Bluray x265)")
        let history = MemoryWatchHistory([
            WatchEntry(playable: episode(9).playable, title: friends, episode: episode(9), position: 0, duration: 1429, watched: true,
                       at: now, release: "Friends.S10.1080p"),
        ])
        let log = RecordingLog()
        let fresh = [row(0, "Friends.S10.720p", resolution: "720P"), row(1, "Friends.S10.1080p"), publicRow]
        let model = LaunchModel(intent: PlayIntent(title: friends, episode: episode(10)).prepared(with: publicRow),
                                source: FakeStreamSource { _ in fresh }, history: history, log: log)
        await model.run()
        let kept = try #require(playing(model))
        #expect(kept.row == publicRow && model.changesVersionItself)
        await model.tryAnother(than: kept)
        #expect(playing(model)?.row == fresh[1] && playing(model)?.attempt == 2)
        #expect(log.lines.last == "launch Friends · S10 · E10: 1080P Friends.S10.1080p (the release last played, of 3; 1 that did not start left out)")
    }

    @Test func theSameReleaseAnotherWayIsAnotherVersion() async throws {
        let rows = [row(0, "Friends.S10.1080p"), row(1, "Friends.S10.1080p", .elsewhere), row(2, "Friends.S10.720p", resolution: "720P")]
        let model = LaunchModel(intent: PlayIntent(title: friends, episode: episode(2)), source: FakeStreamSource { _ in rows },
                                history: MemoryWatchHistory(), log: RecordingLog())
        await model.run()
        await model.tryAnother(than: try #require(playing(model)))
        #expect(playing(model)?.row == rows[1])
    }

    @Test func aVersionChosenByHandIsSomebodysChoiceAndIsNotChanged() async throws {
        let calls = Counter()
        let chosen = row(4, "Friends.S10.480p")
        let others = [row(0, "Friends.S10.1080p")]
        let model = LaunchModel(intent: PlayIntent(title: friends, episode: episode(2), row: chosen), source: FakeStreamSource { _ in
            calls.bump()
            return others
        }, history: MemoryWatchHistory(), log: RecordingLog())
        await model.run()
        let request = try #require(playing(model))
        #expect(!model.changesVersionItself)
        await model.tryAnother(than: request)
        #expect(calls.value == 0 && model.state == .ready(request))
    }

    @Test func whereTheServerHasNoOtherVersionThatIsSaid() async throws {
        let rows = [row(0, "Friends.S10.1080p"), StreamRow(id: 1, delivery: .none, source: "Public", release: "Friends.S10")]
        let log = RecordingLog()
        let model = LaunchModel(intent: PlayIntent(title: friends, episode: episode(2)), source: FakeStreamSource { _ in rows },
                                history: MemoryWatchHistory(), log: log)
        await model.run()
        await model.tryAnother(than: try #require(playing(model)))
        #expect(model.state == .noneStarted(tried: 1))
        #expect(log.lines.last == "launch Friends · S10 · E2: no other version among 2 row(s) from the server")
    }

    @Test func aServerThatCannotBeAskedForAnotherIsSaidAndAskingAgainStillLeavesTheFirstOut() async throws {
        let calls = Counter()
        let rows = [row(0, "Friends.S10.1080p"), row(1, "Friends.S10.720p", resolution: "720P")]
        let model = LaunchModel(intent: PlayIntent(title: friends, episode: episode(2)), source: FakeStreamSource { _ in
            if calls.bump() == 2 { throw Failure("The server did not answer within 60 s.") }
            return rows
        }, history: MemoryWatchHistory(), log: RecordingLog())
        await model.run()
        await model.tryAnother(than: try #require(playing(model)))
        #expect(model.state == .failed("The server did not answer within 60 s."))
        await model.retry()
        #expect(playing(model)?.row == rows[1] && playing(model)?.attempt == 2)
    }

    @Test func nothingOfferedIsSaidAndAskingAgainCanFindSomething() async {
        let calls = Counter()
        let rows = [row(0, "Friends.S10.1080p")]
        let model = LaunchModel(intent: PlayIntent(title: friends, episode: episode(2)), source: FakeStreamSource { _ in
            calls.bump() == 1 ? [StreamRow(id: 0, delivery: .none, source: "Public", release: "Friends.S10")] : rows
        }, history: MemoryWatchHistory(), log: RecordingLog())
        await model.run()
        #expect(model.state == .nothing)
        await model.run() // once only
        #expect(calls.value == 1)
        await model.retry()
        #expect(calls.value == 2)
        if case .ready = model.state {} else { Issue.record("asking again found nothing") }
    }

    @Test func aServerThatCannotBeAskedIsAFailureInItsWords() async {
        let model = LaunchModel(intent: PlayIntent(title: friends, episode: episode(2)), source: FakeStreamSource { _ in
            throw Failure("The server did not answer within 60 s.")
        }, history: MemoryWatchHistory(), log: RecordingLog())
        await model.run()
        #expect(model.state == .failed("The server did not answer within 60 s."))
    }

    @Test func aFilePlayedByItsAddressHasNoTitleToRemember() async {
        let file = Title(id: "address:file.mkv", kind: .film, name: "file.mkv")
        let chosen = StreamRow(id: 0, delivery: .other, source: "A file by its address", release: "file.mkv",
                               url: URL(string: "http://127.0.0.1:8767/file.mkv"))
        let model = LaunchModel(intent: PlayIntent(playable: .film(titleID: file.id), title: file, row: chosen),
                                source: FakeStreamSource { _ in [] }, history: MemoryWatchHistory(), log: RecordingLog())
        await model.run()
        guard case .ready(let request) = model.state else {
            Issue.record("not ready")
            return
        }
        #expect(request.title == nil && request.heading == "file.mkv")
    }

    // MARK: words for a version

    @Test func aVersionIsSaidInWordsToChooseBy() {
        let big = StreamRow(id: 0, delivery: .ownFile, source: "🔒Home 🌐", resolution: "1080P", release: "Friends.S10.1080p",
                            fileBytes: 1_815_664_880, sourceCount: 113)
        #expect(VersionWords.summary(of: big) == "1080p · 1.8 GB")
        #expect(VersionWords.delivery(of: big) == "From the server · 113 sources")
        let small = StreamRow(id: 1, delivery: .elsewhere, source: "Elsewhere", resolution: "2160P", release: "Friends.4K", fileBytes: 850_000_000)
        #expect(VersionWords.summary(of: small) == "4K · 850 MB")
        // A way the server brings no name for is the server's, like any other.
        #expect(VersionWords.delivery(of: small) == "From the server")
        let bare = StreamRow(id: 2, delivery: .ownFile, source: "Public", release: "Friends", sourceCount: 1)
        #expect(VersionWords.summary(of: bare) == "Standard")
        #expect(VersionWords.delivery(of: bare) == "From the server · 1 source")
        // A dubbed release has no word of the app's own: an original says nothing, and so does it.
        let dubbed = StreamRow(id: 3, delivery: .ownFile, source: "Home", resolution: "1080P", release: "Inside.Out.2.2024.1080p.BluRay",
                               fileBytes: 11_200_000_000, sourceCount: 102, dubbed: true)
        #expect(VersionWords.details(of: dubbed) == "11.2 GB · From the server · 102 sources")
        #expect(VersionWords.details(of: dubbed, in: .romanian) == "11,2 GB · De pe server · 102 surse")
        #expect(VersionWords.sound(of: big) == nil && VersionWords.details(of: big) == "1.8 GB · From the server · 113 sources")
    }

    @Test func whatTheServerHasWordsForIsSaidInItsWords() {
        let spoken = Phrasebook.english.with(server: ServerPhrasesFake())
        let small = StreamRow(id: 1, delivery: .elsewhere, source: "Elsewhere", resolution: "2160P", release: "Friends.4K", fileBytes: 850_000_000)
        #expect(VersionWords.delivery(of: small, in: spoken) == "By another way")
        // In the line a version is chosen by, in its details and in what is read out; a row it has no word for is as before.
        let dubbed = StreamRow(id: 3, delivery: .ownFile, source: "Home", resolution: "1080P", release: "Inside.Out.2.2024.1080p.BluRay",
                               fileBytes: 11_200_000_000, sourceCount: 102, dubbed: true)
        #expect(VersionWords.details(of: dubbed, in: spoken) == "11.2 GB · In another sound · From the server · 102 sources")
        #expect(VersionWords.summary(of: dubbed, in: spoken) == "1080p · 11.2 GB · In another sound")
        let plain = StreamRow(id: 2, delivery: .ownFile, source: "Public", release: "Friends", sourceCount: 1)
        #expect(VersionWords.details(of: plain, in: spoken) == "From the server · 1 source")
    }

    // MARK: plain words for a wait and a failure

    @Test(arguments: [
        ("the link", "The connection dropped. Waiting for it to come back."),
        ("the sources", "The server is still fetching this from its sources."),
        ("a trickle (270 B/s; the server answers)", "The connection is very slow right now."),
        ("checking the connection", "Checking the connection…"),
        ("the server (it answers, but not with this file)", "The server is not sending this file right now. Trying again."),
        ("the link or the sources (nothing local yet to tell them apart)", "Waiting for the server to answer."),
        ("something new", "Waiting on something new."),
    ])
    func aWaitIsSaidTheWayTheSofaHearsIt(what: String, sentence: String) {
        #expect(PlainWords.waiting(on: what) == sentence)
    }

    @Test func aFailureSaysWhatToDo() {
        #expect(PlainWords.failure("The download failed: the server answered HTTP 404: this file cannot be fetched.")
            == "The server no longer has this version. Try another one.")
        // A refusal of the server's own is said in the server's words, and before the app's.
        let spoken = Phrasebook.english.with(server: ServerPhrasesFake())
        #expect(PlainWords.failure("The download failed: the server says no: HTTP 404.", in: spoken) == "The server says no to this version.")
        #expect(PlainWords.failure("The download failed: the server answered HTTP 404: this file cannot be fetched.", in: spoken)
            == "The server no longer has this version. Try another one.")
        // A guest's last day, met in the middle of a film: the address was
        // over, and asking for the file's new one said why.
        #expect(PlainWords.failure("The server could not be asked for this file again: The server answered \"guest-over\": this guest's last day is over.")
            == "Your time at this server is over. Ask whoever invited you for another day.")
        #expect(PlainWords.failure("The player could not go on: unknown format.") == "This version could not be played. Try another one.")
    }

    @Test func whatIsLeftIsSaidInMinutesAndHours() {
        #expect(ClockText.left(1140) == "19 min left")
        #expect(ClockText.left(6000) == "1 h 40 min left")
        #expect(ClockText.left(7200) == "2 h left")
        #expect(ClockText.left(40) == "under a minute left")
    }
}
