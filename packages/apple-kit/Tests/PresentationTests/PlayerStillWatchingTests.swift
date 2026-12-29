import Domain
import Foundation
import Phrasebook
@testable import Presentation
import Testing
import TestSupport

/// "Are you still watching?": after three episodes and ninety minutes
/// with nobody at the remote, the end of an episode asks instead of
/// going on to the next one.
@MainActor
@Suite struct PlayerStillWatchingTests {
    private static let friends = Title(id: "tt0108778", kind: .series, name: "Friends")

    private static func episode(_ number: Int) -> Episode {
        Episode(seriesID: "tt0108778", season: 10, number: number, name: "Episode \(number)")
    }

    @MainActor
    private final class ClockBox {
        var now = Date(timeIntervalSince1970: 1_000_000)
    }

    /// The app's setting, as the keeper reads it.
    @MainActor
    private final class Setting {
        var asks: Bool
        init(_ asks: Bool) { self.asks = asks }
    }

    /// An evening on the sofa: one clock and one sitting, for the
    /// plays that follow one another.
    @MainActor
    private final class Evening {
        let log = RecordingLog()
        let keeper: SittingKeeper
        let box = ClockBox()

        init(asks: Bool = true) {
            let setting = Setting(asks)
            keeper = SittingKeeper { setting.asks }
        }

        func pass(seconds: Double) { box.now = box.now.addingTimeInterval(seconds) }

        /// An episode of so many minutes, opened: by somebody, or as
        /// what the play before went on to.
        func play(_ number: Int, minutes: Double = 22, chapters: [Chapter] = []) async -> Play {
            let play = Play(number: number, minutes: minutes, evening: self)
            await play.begin(chapters: chapters)
            return play
        }

        /// The episode plays to its end with nobody pressing anything,
        /// and what follows it does, the next episode by itself or the
        /// question.
        func watchUntouched(_ number: Int, minutes: Double = 22) async -> Play {
            let play = await play(number, minutes: minutes)
            play.playsToItsEnd()
            play.secondsPass(PlayerModel.nextStartsAfter)
            return play
        }

        func said(_ line: String) -> Bool { log.lines.contains("play: \(line)") }
    }

    @MainActor
    private final class Play {
        let engine = FakePlaybackEngine()
        let model: PlayerModel
        private let evening: Evening
        private let seconds: Double

        init(number: Int, minutes: Double, evening: Evening) {
            self.evening = evening
            seconds = minutes * 60
            let episodes = (1...12).map(PlayerStillWatchingTests.episode)
            let detail = TitleDetail(title: PlayerStillWatchingTests.friends, episodes: episodes)
            let row = StreamRow(id: 0, delivery: .ownFile, source: "Home", resolution: "1080P", release: "Friends.S10.1080p",
                                url: URL(string: "https://server.test/e1.secret-token/file/a?season=10&episode=\(number)"))
            let box = evening.box
            model = PlayerModel(request: PlaybackRequest(playable: .episode(seriesID: "tt0108778", season: 10, number: number), row: row,
                                                         heading: "Friends · S10 · E\(number)", title: PlayerStillWatchingTests.friends,
                                                         episode: episodes[number - 1]),
                                engine: engine, host: FakePlaybackHost(), display: FakeDisplay(), history: MemoryWatchHistory(),
                                choices: MemoryTrackChoices(), looks: MemorySubtitleLook(), catalogue: FakeCatalogue(onDetail: { _ in detail }),
                                source: FakeStreamSource { _ in [] }, tap: FakePlaybackTap(), skips: FakeSkipSource(),
                                sitting: evening.keeper, next: NextTogether(keeping: FakeNext.following(in: FakeCatalogue(onDetail: { _ in detail })), profile: "ana", log: RecordingLog()), log: evening.log) { box.now }
        }

        func at(_ event: EngineEvent) {
            model.handle(TimedEngineEvent(at: evening.box.now, event))
        }

        /// The picture appears and plays its first two seconds; what
        /// follows the episode is known.
        func begin(chapters: [Chapter]) async {
            _ = model.begin()
            at(.duration(seconds))
            at(.chapters(chapters))
            evening.pass(seconds: 1)
            at(.firstFrame)
            at(.position(0))
            at(.sample(EngineSample(ahead: 20.7, localBytes: 40_000_000, sizeBytes: 900_000_000, durationKnown: true)))
            at(.paused(false))
            var p = 0.04
            while p <= 2.0001 {
                evening.pass(seconds: 0.04)
                at(.position(p))
                p += 0.04
            }
            await model.askingSkips?.value
            await model.lookingAhead?.value
        }

        /// The rest of the file goes by, to `place` of it.
        func plays(to place: Double) {
            evening.pass(seconds: max(0, place - model.screen.position))
            at(.position(place))
        }

        func playsToItsEnd() {
            plays(to: seconds - 1)
            evening.pass(seconds: 1)
            at(.endOfFile(true))
        }

        func secondsPass(_ count: Int) {
            for _ in 0..<count {
                evening.pass(seconds: 1)
                at(.sample(EngineSample(complete: true, durationKnown: true)))
            }
        }
    }

    // MARK: the rule, over an evening

    @Test func afterThreeLongEpisodesNobodyTouchedTheEndAsksInsteadOfGoingOn() async {
        let evening = Evening()
        let first = await evening.watchUntouched(1, minutes: 45)
        #expect(first.model.handOver?.heading == "Friends · S10 · E2" && first.model.screen.question == nil)
        let second = await evening.watchUntouched(2, minutes: 45)
        #expect(second.model.handOver?.heading == "Friends · S10 · E3")
        #expect(evening.said("sitting: it goes on, 1 episode(s) went on by themselves, 45 min since the last press"))
        let third = await evening.play(3, minutes: 45)
        third.playsToItsEnd()
        // In place of the seconds to the next one: the question, the focus on going on.
        #expect(third.model.screen.phase == .ended)
        #expect(third.model.screen.next == nil)
        #expect(third.model.screen.question?.focus == .goOn)
        #expect(third.model.screen.question?.line == "S10 · E4 · Episode 4")
        #expect(evening.said("still watching? asked at the end of the file: Friends · S10 · E4 waits for the answer"))
        // Nothing starts by itself, however long nobody answers.
        third.secondsPass(600)
        #expect(third.model.handOver == nil && !third.model.isOver)
        #expect(third.model.screen.question != nil)
    }

    @Test func aHalfHourComedyGoesOnByItselfFourTimesAndAsksAfterTheFifth() async {
        let evening = Evening()
        for number in 1...4 {
            let play = await evening.watchUntouched(number)
            #expect(play.model.handOver?.heading == "Friends · S10 · E\(number + 1)", "after episode \(number)")
            #expect(play.model.screen.question == nil)
        }
        let fifth = await evening.watchUntouched(5)
        #expect(fifth.model.handOver == nil)
        #expect(fifth.model.screen.question?.intent.heading == "Friends · S10 · E6")
    }

    @Test func aPressInAnEpisodeBeginsTheCountAgain() async {
        let evening = Evening()
        _ = await evening.watchUntouched(1, minutes: 45)
        _ = await evening.watchUntouched(2, minutes: 45)
        let third = await evening.play(3, minutes: 45)
        third.plays(to: 600)
        third.model.showControls()
        third.playsToItsEnd()
        #expect(third.model.screen.question == nil)
        third.secondsPass(PlayerModel.nextStartsAfter)
        #expect(third.model.handOver?.heading == "Friends · S10 · E4")
        // The third and the fourth since the press, and the fifth's end past ninety minutes of it.
        let fourth = await evening.watchUntouched(4, minutes: 45)
        #expect(fourth.model.handOver?.heading == "Friends · S10 · E5")
        let fifth = await evening.watchUntouched(5, minutes: 45)
        #expect(fifth.model.handOver == nil && fifth.model.screen.question != nil)
    }

    @Test func whereTheSettingIsOffNobodyIsEverAsked() async {
        let evening = Evening(asks: false)
        for number in 1...6 {
            let play = await evening.watchUntouched(number, minutes: 45)
            #expect(play.model.handOver?.heading == "Friends · S10 · E\(number + 1)")
            #expect(play.model.screen.question == nil)
        }
        #expect(!evening.log.lines.contains { $0.contains("still watching") })
    }

    // MARK: the question's buttons

    /// Three long episodes nobody touched, the third at its end.
    private func asked() async -> (Evening, Play) {
        let evening = Evening()
        _ = await evening.watchUntouched(1, minutes: 45)
        _ = await evening.watchUntouched(2, minutes: 45)
        let third = await evening.play(3, minutes: 45)
        third.playsToItsEnd()
        third.secondsPass(30)
        return (evening, third)
    }

    @Test func theCentreOnContinuePlaysTheNextEpisodeAndTheSittingBeginsAgain() async {
        let (evening, third) = await asked()
        third.model.select()
        #expect(third.model.handOver?.heading == "Friends · S10 · E4")
        #expect(third.model.screen.question == nil)
        #expect(evening.said("remote: Continue, at the question"))
        // The fourth, the fifth and the sixth go by before anybody is asked again.
        let fourth = await evening.watchUntouched(4, minutes: 45)
        #expect(fourth.model.handOver?.heading == "Friends · S10 · E5")
        let fifth = await evening.watchUntouched(5, minutes: 45)
        #expect(fifth.model.handOver?.heading == "Friends · S10 · E6")
        let sixth = await evening.watchUntouched(6, minutes: 45)
        #expect(sixth.model.handOver == nil && sixth.model.screen.question != nil)
    }

    @Test func rightReachesStopWhichLeavesThePlayerAndLeftGoesBack() async {
        let (evening, third) = await asked()
        third.model.move(.right)
        #expect(third.model.screen.question?.focus == .stop)
        third.model.move(.left)
        #expect(third.model.screen.question?.focus == .goOn)
        third.model.move(.right)
        third.model.move(.right)
        #expect(third.model.screen.question?.focus == .stop)
        third.model.select()
        #expect(third.model.isOver && third.model.handOver == nil)
        #expect(evening.said("remote: Stop, at the question: the sitting ends here"))
        // The same episode opened again by somebody is no long sitting.
        let again = await evening.play(3, minutes: 45)
        again.playsToItsEnd()
        #expect(again.model.screen.question == nil)
    }

    @Test func playPauseTakesTheButtonUnderTheFocusAndMenuLeaves() async {
        let (_, third) = await asked()
        third.model.togglePause()
        #expect(third.model.handOver?.heading == "Friends · S10 · E4")
        let (evening, other) = await asked()
        // Not this model's: the page leaves, as Menu does at any end.
        #expect(!other.model.menu())
        #expect(evening.said("remote: Menu at the question: the sitting ends here"))
        #expect(other.model.handOver == nil)
    }

    @Test func anArrowHeldOrAJumpDoesNothingUnderTheQuestion() async {
        let (_, third) = await asked()
        let orders = third.engine.orders.count
        third.model.hold(.left)
        third.model.seek(by: -10)
        #expect(third.engine.orders.count == orders)
        #expect(third.model.screen.question?.focus == .goOn)
    }

    // MARK: in the credits

    @Test func inTheCreditsNothingCountsDownAndTheOfferStillTakesAPress() async {
        let evening = Evening()
        _ = await evening.watchUntouched(1, minutes: 45)
        _ = await evening.watchUntouched(2, minutes: 45)
        let credits = [Chapter(start: 0, name: "Part 01"), Chapter(start: 2600, name: "Credits")]
        let third = await evening.play(3, minutes: 45, chapters: credits)
        third.plays(to: 2600.04)
        third.secondsPass(8)
        // Offered, with no seconds: it waits, and the credits play out.
        #expect(third.model.screen.next?.intent.heading == "Friends · S10 · E4")
        #expect(third.model.screen.next?.startsIn == nil)
        #expect(third.model.handOver == nil)
        #expect(evening.said("still watching: 2 episode(s) went on by themselves, 133 min since the last press: the next episode does not start by itself"))
        // Somebody is there after all: the offer under the centre starts it.
        third.model.select()
        #expect(third.model.handOver?.heading == "Friends · S10 · E4")
    }

    @Test func aPressInTheCreditsGivesTheSecondsBack() async {
        let evening = Evening()
        _ = await evening.watchUntouched(1, minutes: 45)
        _ = await evening.watchUntouched(2, minutes: 45)
        let credits = [Chapter(start: 0, name: "Part 01"), Chapter(start: 2600, name: "Credits")]
        let third = await evening.play(3, minutes: 45, chapters: credits)
        third.plays(to: 2600.04)
        third.secondsPass(3)
        #expect(third.model.screen.next?.startsIn == nil)
        // Down brings the bar up: somebody is there.
        third.model.move(.down)
        third.secondsPass(1)
        #expect(third.model.screen.next?.startsIn == PlayerModel.nextStartsInCreditsAfter)
        third.secondsPass(PlayerModel.nextStartsInCreditsAfter)
        #expect(third.model.handOver?.heading == "Friends · S10 · E4")
    }
}
