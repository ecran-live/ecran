import Domain
import Foundation
import Phrasebook
@testable import Presentation
import Testing
import TestSupport

/// The credits of a file that does not name them: what the server read
/// off the picture of its ending, when it is asked, and what the screen
/// offers there. The next episode is offered and waits for a press:
/// nothing starts by itself on the picture's word.
@MainActor
@Suite struct PlayerCreditsTests {
    private static let episode = Playable.episode(seriesID: "tt0108778", season: 10, number: 1)

    /// One play of an episode of 1500 s that another follows, with
    /// fakes all round and a clock the test moves.
    @MainActor
    private final class Play {
        let engine = FakePlaybackEngine()
        let log = RecordingLog()
        let history = MemoryWatchHistory()
        let skips: FakeSkipSource
        let model: PlayerModel
        private let t0 = Date(timeIntervalSince1970: 1_000_000)
        private let box = ClockBox()
        private(set) var clock = 0.0

        init(chapters: [Chapter] = [], skips: FakeSkipSource) {
            self.skips = skips
            let friends = Title(id: "tt0108778", kind: .series, name: "Friends")
            let first = Episode(seriesID: "tt0108778", season: 10, number: 1, name: "One")
            let second = Episode(seriesID: "tt0108778", season: 10, number: 2, name: "The One Where Ross Is Fine")
            let detail = TitleDetail(title: friends, episodes: [first, second])
            let row = StreamRow(id: 0, delivery: .ownFile, source: "Home", resolution: "1080P", release: "Friends.S10.1080p",
                                url: URL(string: "https://server.test/e1.secret-token/file/a?season=10&episode=1"))
            let box = box
            box.now = t0
            model = PlayerModel(request: PlaybackRequest(playable: PlayerCreditsTests.episode, row: row, heading: "Friends · S10 · E1",
                                                         title: friends, episode: first),
                                engine: engine, host: FakePlaybackHost(), display: FakeDisplay(), history: history, choices: MemoryTrackChoices(),
                                looks: MemorySubtitleLook(), catalogue: FakeCatalogue(onDetail: { _ in detail }),
                                source: FakeStreamSource { _ in [] }, tap: FakePlaybackTap(), skips: skips, next: NextTogether(keeping: FakeNext.following(in: FakeCatalogue(onDetail: { _ in detail })), profile: "ana", log: RecordingLog()), log: log) { box.now }
            _ = model.begin()
            at(0, .duration(1500))
            at(0.5, .chapters(chapters))
        }

        /// An engine event at `seconds` of the test's clock.
        func at(_ seconds: Double, _ event: EngineEvent) {
            clock = seconds
            box.now = t0.addingTimeInterval(seconds)
            model.handle(TimedEngineEvent(at: box.now, event))
        }

        /// The picture appears and plays its first two seconds, the
        /// clock at 10 s after them: the server was asked, and what
        /// follows the episode is known.
        func begin() async {
            at(0.8, .firstFrame)
            at(0.8, .position(0))
            at(8, .sample(sample))
            at(8, .paused(false))
            var p = 0.04
            while p <= 2.0001 {
                at(8 + p, .position(p))
                p += 0.04
            }
            await answered()
            await model.lookingAhead?.value
        }

        /// The picture is there, `seconds` of the clock on.
        func position(_ place: Double, after seconds: Double = 1) {
            at(clock + seconds, .position(place))
        }

        /// A second of the engine's account, `seconds` on.
        func sampled(after seconds: Double = 1) {
            at(clock + seconds, .sample(sample))
        }

        /// A jump by the remote, as the engine reports it.
        func jump(by seconds: Double, landingAt place: Double) {
            clock += 1
            box.now = t0.addingTimeInterval(clock)
            model.seek(by: seconds)
            at(clock + 0.1, .position(place))
            at(clock + 0.1, .seekLanded)
            at(clock + 0.1, .position(place + 0.04))
        }

        func close() {
            clock += 1
            box.now = t0.addingTimeInterval(clock)
            model.close()
        }

        /// What the asking that runs was answered is in.
        func answered() async {
            await model.askingSkips?.value
        }

        func said(_ line: String) -> Bool { log.lines.contains("play: \(line)") }

        var watched: Bool? { history.entry(of: PlayerCreditsTests.episode)?.watched }

        private var sample: EngineSample {
            EngineSample(ahead: 20.7, localBytes: 40_000_000, sizeBytes: 1_815_664_880, bytesPerSecond: 2_500_000,
                         durationKnown: true, connections: 2)
        }
    }

    @MainActor
    private final class ClockBox {
        var now = Date()
    }

    private static let named = [Chapter(start: 0, name: "Part 01"), Chapter(start: 1400, name: "Credits")]

    // MARK: what the screen offers

    @Test func whereTheServerFoundTheCreditsTheNextEpisodeIsOfferedAndWaitsForAPress() async {
        let play = Play(skips: FakeSkipSource { _ in found(1420, .cut) })
        await play.begin()
        #expect(play.said("skip: the server says (asking 1): no intro, no recap, the credits from 23:40 by cut; that is all it will know"))
        #expect(play.said("credits: begin at 23:40 of 25:00, from the server, by the picture (a cut to black before the last scene)"))
        play.position(1419)
        #expect(play.model.screen.next == nil)
        play.position(1420.04)
        #expect(play.model.screen.next?.line == "S10 · E2 · The One Where Ross Is Fine")
        // No seconds, and no word about Menu: it waits for a press.
        #expect(play.model.screen.next?.startsIn == nil && play.model.screen.next?.stays == nil)
        #expect(play.said("next: Friends · S10 · E2 offered at the credits the server found, 23:40"))
        for _ in 1...15 { play.sampled() }
        #expect(play.model.handOver == nil && play.model.screen.next?.startsIn == nil)
        #expect(!play.log.lines.contains { $0.contains("starts in") })
        // Menu is not the model's there: nothing counts down that it could stop.
        #expect(!play.model.watchCredits())
        // The centre starts it.
        play.model.select()
        #expect(play.model.handOver?.heading == "Friends · S10 · E2")
        #expect(play.said("remote: next episode, from the credits the server found at 23:40"))
    }

    @Test func blackToTheEndIsOfferedTheSameWay() async {
        let play = Play(skips: FakeSkipSource { _ in found(1300, .black) })
        await play.begin()
        #expect(play.said("credits: begin at 21:40 of 25:00, from the server, by the picture (black to the end)"))
        play.position(1300.04)
        #expect(play.model.screen.next != nil && play.model.screen.next?.startsIn == nil)
        for _ in 1...10 { play.sampled() }
        #expect(play.model.handOver == nil)
    }

    @Test func leftInTheCreditsTheServerFoundTheEpisodeIsWatched() async {
        // Eighty seconds before the end: by the file's length alone this would be come back to.
        let play = Play(skips: FakeSkipSource { _ in found(1420, .cut) })
        await play.begin()
        play.position(1421)
        play.close()
        #expect(play.watched == true)
        let before = Play(skips: FakeSkipSource { _ in found(1420, .cut) })
        await before.begin()
        before.position(1419)
        before.close()
        #expect(before.watched == false)
    }

    @Test func theFilesOwnChaptersWinAndCountDownAsTheyDid() async {
        let play = Play(chapters: Self.named, skips: FakeSkipSource { _ in found(1450, .cut) })
        await play.begin()
        #expect(play.said("chapters: the credits begin at 23:20 of 25:00"))
        #expect(!play.log.lines.contains { $0.contains("credits: begin at") })
        play.position(1400.04)
        #expect(play.model.screen.next?.startsIn == PlayerModel.nextStartsInCreditsAfter)
        #expect(play.model.screen.next?.stays == "Menu: watch the credits")
        #expect(play.said("next: Friends · S10 · E2 offered at the credits, 23:20"))
        for _ in 1...5 { play.sampled() }
        #expect(play.model.handOver?.heading == "Friends · S10 · E2")
        #expect(play.said("next: nobody stopped it in the credits"))
    }

    @Test func aPlaceThatCannotBeTheCreditsIsSaidOnceAndOffersNothing() async {
        let play = Play(skips: FakeSkipSource { _ in found(100, .black) })
        await play.begin()
        #expect(play.log.lines.filter { $0.contains("not taken") }
            == ["play: credits: the server's 1:40 is not where a file of 25:00 can begin its credits (its second half, and not its very end): not taken"])
        play.position(101)
        play.sampled()
        #expect(play.model.screen.next == nil)
    }

    // MARK: a jump to the end, as before

    @Test func aJumpIntoTheLastPartStillCountsDownWhateverThePictureSays() async {
        // The server's credits begin thirty seconds before the end; the last part of the file a minute before it.
        let play = Play(skips: FakeSkipSource { _ in found(1470, .cut) })
        await play.begin()
        play.jump(by: 1448, landingAt: 1450)
        #expect(play.said("seek: into the last part of a file that names no credits; the next episode is offered from there"))
        #expect(play.model.screen.next?.startsIn == PlayerModel.nextStartsInCreditsAfter)
        #expect(play.model.screen.next?.stays == "Menu: keep watching")
        #expect(play.said("next: Friends · S10 · E2 starts in 5 s, after a jump to 24:10, near the end"))
        for _ in 1...5 { play.sampled() }
        #expect(play.model.handOver?.heading == "Friends · S10 · E2")
        #expect(play.said("next: nobody stopped it near the end"))
    }

    @Test func playedIntoTheServersCreditsAJumpOnIntoTheLastPartCountsDownAndOneBackDoesNot() async {
        let play = Play(skips: FakeSkipSource { _ in found(1420, .cut) })
        await play.begin()
        play.position(1420.04)
        #expect(play.model.screen.next != nil && play.model.screen.next?.startsIn == nil)
        play.jump(by: 30, landingAt: 1450)
        #expect(play.model.screen.next?.startsIn == PlayerModel.nextStartsInCreditsAfter)
        // Back, still in the credits the server found: offered, and waiting for a press again.
        play.jump(by: -20, landingAt: 1430)
        #expect(play.model.screen.next != nil && play.model.screen.next?.startsIn == nil)
        for _ in 1...10 { play.sampled() }
        #expect(play.model.handOver == nil)
        // Back out of them: nothing is offered.
        play.jump(by: -20, landingAt: 1410)
        #expect(play.model.screen.next == nil)
    }

    @Test func theServersWordIsNotTakenUnderAnOfferThatIsOnTheScreen() async {
        // It answers at its second asking, while the offer of a jump to the end is up.
        let play = Play(skips: FakeSkipSource { asking in asking < 2 ? reading() : found(1380, .black) })
        await play.begin()
        play.jump(by: 1448, landingAt: 1450)
        #expect(play.model.watchCredits())
        #expect(play.model.screen.next != nil)
        play.sampled(after: 30)
        await play.answered()
        #expect(play.skips.asked.count == 2)
        #expect(play.said("skip: the server says (asking 2): no intro, no recap, the credits from 23:00 by black; that is all it will know"))
        #expect(!play.log.lines.contains { $0.contains("credits: begin at") })
        // The offer goes (a jump back, before where the server's credits begin): its word is taken then.
        play.jump(by: -100, landingAt: 1350)
        #expect(play.model.screen.next == nil)
        play.sampled()
        #expect(play.said("credits: begin at 23:00 of 25:00, from the server, by the picture (black to the end)"))
        play.position(1380.04)
        #expect(play.model.screen.next != nil && play.model.screen.next?.startsIn == nil)
    }

    // MARK: the asking

    @Test func whileTheServerHasStillToReadTheEndingItIsAskedAgainEveryHalfMinute() async {
        let play = Play(skips: FakeSkipSource { asking in asking < 4 ? reading() : found(1420, .cut) })
        await play.begin()
        #expect(play.said("skip: the server says (asking 1): no intro, no recap, no credits; it has still to read the file's ending"))
        // Not before its thirty seconds are over.
        play.sampled(after: 20)
        #expect(play.skips.asked.count == 1)
        play.sampled(after: 11)
        await play.answered()
        #expect(play.skips.asked.count == 2)
        play.sampled(after: 30)
        await play.answered()
        play.sampled(after: 30)
        await play.answered()
        #expect(play.skips.asked.count == 4)
        #expect(play.said("credits: begin at 23:40 of 25:00, from the server, by the picture (a cut to black before the last scene)"))
        // They are known: nothing more is asked.
        play.sampled(after: 30)
        play.sampled(after: 30)
        await play.answered()
        #expect(play.skips.asked.count == 4)
    }

    @Test func itIsAskedOnPastTheIntrosTenMinutesAndTheIntrosOwnAskingIsAsItWas() async {
        // Still working on the first minutes too: the intro's asking goes every twenty seconds, then ends by its own rule.
        let play = Play(skips: FakeSkipSource { _ in SkipTimes(settled: false, creditsSettled: false) })
        await play.begin()
        #expect(play.said("skip: the server says (asking 1): no intro, no recap, no credits; it is still working on this file, and has still to read its ending"))
        play.sampled(after: 20)
        await play.answered()
        #expect(play.skips.asked.count == 2)
        play.position(700)
        play.sampled(after: 20)
        await play.answered()
        #expect(play.said("skip: the server is not asked again in this play (past where an intro is looked for)"))
        #expect(play.skips.asked.count == 2)
        // The credits' asking goes on, every thirty.
        play.sampled(after: 10)
        await play.answered()
        #expect(play.skips.asked.count == 3)
        play.sampled(after: 30)
        await play.answered()
        #expect(play.skips.asked.count == 4)
    }

    @Test func aServerThatReadTheEndingAndFoundNoneSaysSoAndIsNotAskedAgain() async {
        let play = Play(skips: FakeSkipSource { asking in asking < 2 ? reading() : SkipTimes() })
        await play.begin()
        play.sampled(after: 30)
        await play.answered()
        #expect(play.said("credits: the server has read the file's ending and found none; it is not asked again for them in this play"))
        play.sampled(after: 30)
        play.sampled(after: 30)
        await play.answered()
        #expect(play.skips.asked.count == 2)
        // And one that had nothing to read from the first says nothing of it.
        let plain = Play(skips: FakeSkipSource { _ in SkipTimes() })
        await plain.begin()
        plain.sampled(after: 30)
        plain.sampled(after: 30)
        #expect(plain.skips.asked.count == 1)
        #expect(!plain.log.lines.contains { $0.contains("credits:") })
    }

    @Test func aFileThatNamesItsCreditsIsNotAskedAboutThemAgain() async {
        let play = Play(chapters: Self.named, skips: FakeSkipSource { _ in reading() })
        await play.begin()
        play.sampled(after: 30)
        play.sampled(after: 30)
        await play.answered()
        #expect(play.skips.asked.count == 1)
    }

    @Test func inTheFilesLastSecondsNothingIsAsked() async {
        let play = Play(skips: FakeSkipSource { _ in reading() })
        await play.begin()
        play.position(1475)
        play.sampled(after: 30)
        play.sampled(after: 30)
        await play.answered()
        #expect(play.skips.asked.count == 1)
        // Back from there, it is asked again.
        play.position(900)
        play.sampled(after: 1)
        await play.answered()
        #expect(play.skips.asked.count == 2)
    }

    @Test func itIsAskedSoManyTimesAtMost() async {
        let play = Play(skips: FakeSkipSource { _ in reading() })
        await play.begin()
        for _ in 0..<(PlayerModel.asksCreditsAtMost + 5) {
            play.sampled(after: 30)
            await play.answered()
        }
        #expect(play.skips.asked.count == 1 + PlayerModel.asksCreditsAtMost)
        #expect(play.said("credits: the server is not asked again for them in this play (asked 120 times while it had still to read the file's ending)"))
    }

    @Test func aServerThatHasNoSuchAnswerIsNotAskedForTheCreditsEither() async {
        let play = Play(skips: FakeSkipSource { _ in nil })
        await play.begin()
        play.sampled(after: 30)
        play.sampled(after: 30)
        await play.answered()
        #expect(play.skips.asked.count == 1)
    }

    @Test func anAskingForTheCreditsThatFailsIsAskedAgain() async {
        let play = Play(skips: FakeSkipSource { asking in
            if asking == 2 { throw Failure("The server did not answer within 10 s.", .timedOut(seconds: 10), from: .server) }
            return asking < 3 ? reading() : found(1420, .cut)
        })
        await play.begin()
        play.sampled(after: 30)
        await play.answered()
        #expect(play.said("skip: the server could not be asked where the intro is: The server did not answer within 10 s."))
        play.sampled(after: 30)
        await play.answered()
        #expect(play.skips.asked.count == 3)
        #expect(play.said("credits: begin at 23:40 of 25:00, from the server, by the picture (a cut to black before the last scene)"))
    }
}

/// The server found the credits by the picture, and knows all it will.
private func found(_ start: Double, _ by: SkipTimes.Credits.Picture) -> SkipTimes {
    SkipTimes(credits: SkipTimes.Credits(start: start, by: by))
}

/// The server knows the file's first minutes and has still to read its ending.
private func reading() -> SkipTimes {
    SkipTimes(creditsSettled: false)
}
