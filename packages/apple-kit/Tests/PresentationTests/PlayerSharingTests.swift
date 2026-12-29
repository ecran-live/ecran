import Domain
import Foundation
@testable import Presentation
import Testing
import TestSupport

/// What a play tells the service the history is shared with: that it
/// plays, where it was left, that it was finished, by this app's own
/// rule of what finished is.
@MainActor
@Suite struct PlayerSharingTests {
    private static let ultron = Title(id: "tt2395427", kind: .film, name: "Avengers: Age of Ultron", year: "2015")
    private static let seconds = 8000.0

    @MainActor
    private final class Play {
        let engine = FakePlaybackEngine()
        let telling = RecordingPlayTelling()
        var now = Date(timeIntervalSince1970: 1_797_000_000)
        private(set) var model: PlayerModel!

        init(title: Title? = PlayerSharingTests.ultron) {
            let row = StreamRow(id: 0, delivery: .ownFile, source: "Home", resolution: "1080P", release: "A.Film.1080p",
                                url: URL(string: "https://server.test/e1.secret-token/file/a"))
            model = PlayerModel(request: PlaybackRequest(playable: .film(titleID: PlayerSharingTests.ultron.id), row: row, heading: "A film", title: title),
                                engine: engine, host: FakePlaybackHost(), display: FakeDisplay(), history: MemoryWatchHistory(),
                                choices: MemoryTrackChoices(), looks: MemorySubtitleLook(), catalogue: FakeCatalogue(),
                                source: FakeStreamSource { _ in [] }, tap: FakePlaybackTap(), skips: FakeSkipSource(),
                                elsewhere: telling, next: NextTogether(keeping: FakeNext.following(in: FakeCatalogue()), profile: "ana", log: RecordingLog()), log: RecordingLog()) { [unowned self] in self.now }
        }

        func at(_ event: EngineEvent) { model.handle(TimedEngineEvent(at: now, event)) }
        func pass(_ seconds: Double) { now = now.addingTimeInterval(seconds) }

        func begin() {
            _ = model.begin()
            at(.duration(PlayerSharingTests.seconds))
            pass(1)
            at(.firstFrame)
            at(.position(0))
            at(.sample(EngineSample(ahead: 20.7, localBytes: 40_000_000, sizeBytes: 900_000_000, durationKnown: true)))
            at(.paused(false))
            var p = 0.04
            while p <= 2.0001 {
                pass(0.04)
                at(.position(p))
                p += 0.04
            }
        }

        func plays(to place: Double) {
            pass(max(0, place - model.screen.position))
            at(.position(place))
        }

        var moments: [SharedMoment] { telling.told.map(\.moment) }
    }

    @Test func aPlayIsToldWhenItBeginsAtItsPausesAndWhereItWasLeft() {
        let play = Play()
        play.begin()
        #expect(play.moments == [.playing])
        #expect(play.telling.told.first?.play.title == Self.ultron)
        play.plays(to: 2000)
        play.model.togglePause()
        play.at(.paused(true))
        #expect(play.telling.told.last == .init(moment: .left, play: SharedPlay(playable: .film(titleID: Self.ultron.id), title: Self.ultron, part: 0.25)))
        play.pass(30)
        play.model.togglePause()
        play.at(.paused(false))
        #expect(play.moments == [.playing, .left, .playing])
        play.plays(to: 4000)
        play.model.close()
        #expect(play.moments == [.playing, .left, .playing, .left])
        #expect(play.telling.told.last?.play.part == 0.5)
    }

    @Test func aPlayLeftBeforeItsCreditsIsLeftWhereverItStandsAndOneInThemIsFinished() {
        // 85 % in and before the credits: left, by this app's rule, whatever the service's own.
        let before = Play()
        before.begin()
        before.plays(to: 6800)
        before.model.close()
        #expect(before.moments.last == .left)
        let inThem = Play()
        inThem.begin()
        inThem.plays(to: Self.seconds - 30)
        inThem.model.close()
        #expect(inThem.moments.last == .finished)
    }

    @Test func theEndOfTheFileIsFinishedOnceAndThePlayersOwnPauseThereIsNoPlace() {
        let play = Play()
        play.begin()
        play.plays(to: Self.seconds - 1)
        play.pass(1)
        play.at(.endOfFile(true))
        play.at(.paused(true))
        #expect(play.moments == [.playing], "nothing is told at the player's own pause at the end")
        play.model.close()
        #expect(play.moments == [.playing, .finished])
    }

    @Test func aPlayLeftInItsFirstSecondsLeavesNothingAndAFileWithoutATitleTellsNothing() {
        let early = Play()
        early.begin()
        early.plays(to: 10)
        early.model.close()
        #expect(early.moments == [.playing])
        let byAddress = Play(title: nil)
        byAddress.begin()
        byAddress.plays(to: 4000)
        byAddress.model.close()
        #expect(byAddress.telling.told.isEmpty)
    }
}
