import Domain
import Foundation
import Phrasebook
@testable import Presentation
import Testing
import TestSupport

/// The intro and the recap of a file that does not name them: what the
/// server knows of them, when it is asked, and an intro gone past by
/// itself for a profile that asked for that.
@MainActor
@Suite struct PlayerSkipTests {
    private static let episode = Playable.episode(seriesID: "tt0108778", season: 10, number: 5)

    /// One play with fakes all round and a clock the test moves.
    @MainActor
    private final class Play {
        let engine = FakePlaybackEngine()
        let log = RecordingLog()
        let skips: FakeSkipSource
        let model: PlayerModel
        private let t0 = Date(timeIntervalSince1970: 1_000_000)
        private let box = ClockBox()
        private(set) var clock = 0.0

        init(_ playable: Playable = PlayerSkipTests.episode, byThemselves: Bool = false, resumeAt: Double? = nil,
             phrases: Phrasebook = .english, skips: FakeSkipSource) {
            self.skips = skips
            let t0 = t0
            let history = MemoryWatchHistory(resumeAt.map {
                [WatchEntry(playable: playable, position: $0, duration: 1623, at: t0.addingTimeInterval(-3600))]
            } ?? [])
            let row = StreamRow(id: 0, delivery: .ownFile, source: "Home", resolution: "1080P", release: "Friends.S10.1080p",
                                url: URL(string: "https://server.test/e1.secret-token/file/a?season=10&episode=5"))
            let box = box
            box.now = t0
            model = PlayerModel(request: PlaybackRequest(playable: playable, row: row, heading: "Friends · S10 · E5"),
                                engine: engine, host: FakePlaybackHost(), display: FakeDisplay(), history: history, choices: MemoryTrackChoices(),
                                looks: MemorySubtitleLook(), skipsIntrosByThemselves: byThemselves, catalogue: FakeCatalogue(),
                                source: FakeStreamSource { _ in [] }, tap: FakePlaybackTap(), skips: skips, next: NextTogether(keeping: FakeNext.following(in: FakeCatalogue()), profile: "ana", log: RecordingLog()), log: log,
                                phrases: phrases) { box.now }
            _ = model.begin()
        }

        /// An engine event at `seconds` of the test's clock.
        func at(_ seconds: Double, _ event: EngineEvent) {
            clock = seconds
            box.now = t0.addingTimeInterval(seconds)
            model.handle(TimedEngineEvent(at: box.now, event))
        }

        /// The picture appears and plays from `from` to `position`, a
        /// frame every 40 ms, the clock running with it from 8 s.
        func play(from: Double = 0, to position: Double) {
            at(0.8, .firstFrame)
            at(0.8, .position(from))
            at(8, .sample(sample))
            at(8, .paused(false))
            run(from: from, to: position)
        }

        /// Plays on, a frame every 40 ms.
        func run(from: Double, to position: Double) {
            let wall = clock
            var p = from + 0.04
            while p <= position + 0.0001 {
                at(wall + p - from, .position(p))
                p += 0.04
            }
        }

        /// A second of the engine's account, `seconds` on.
        func sampled(after seconds: Double) {
            at(clock + seconds, .sample(sample))
        }

        /// What the asking that runs was answered is in.
        func answered() async {
            await model.askingSkips?.value
        }

        var seeks: [Double] {
            engine.orders.compactMap { if case .seekTo(let place) = $0 { return place } else { return nil } }
        }

        func said(_ line: String) -> Bool { log.lines.contains("play: \(line)") }

        private var sample: EngineSample {
            EngineSample(ahead: 20.7, localBytes: 40_000_000, sizeBytes: 1_815_664_880, bytesPerSecond: 2_500_000,
                         durationKnown: true, connections: 2)
        }
    }

    @MainActor
    private final class ClockBox {
        var now = Date()
    }

    // MARK: the asking

    @Test func anEpisodeIsAskedAboutOnceItsPictureMoves() async {
        let play = Play(skips: FakeSkipSource { _ in bySound() })
        play.at(0.5, .chapters([]))
        play.at(0.8, .firstFrame)
        #expect(play.skips.asked.isEmpty)
        play.play(to: 2)
        await play.answered()
        #expect(play.skips.asked.count == 1)
        #expect(play.skips.asked.first?.playable == Self.episode)
        #expect(play.said("skip: the server says (asking 1): the intro 0:10 to 0:50 by sound (3 other episode(s) agree), no recap, no credits; that is all it will know"))
        #expect(play.said("skip: the intro is 0:10 to 0:50, from the server, by comparing the sound of the season's episodes"))
        // It said all it will: nothing more is asked, however long the play goes on.
        play.sampled(after: 25)
        play.sampled(after: 25)
        await play.answered()
        #expect(play.skips.asked.count == 1)
    }

    @Test func aFilmIsNotAskedAbout() async {
        let play = Play(.film(titleID: "tt0083658"), skips: FakeSkipSource { _ in bySound() })
        play.play(to: 2)
        play.sampled(after: 25)
        await play.answered()
        #expect(play.skips.asked.isEmpty)
        play.run(from: 2, to: 12)
        #expect(play.model.screen.skip == nil)
    }

    @Test func whileTheServerIsStillWorkingItIsAskedAgainNowAndThen() async {
        let play = Play(skips: FakeSkipSource { asking in asking < 3 ? SkipTimes(settled: false) : bySound(100, 140) })
        play.play(to: 2)
        await play.answered()
        #expect(play.said("skip: the server says (asking 1): no intro, no recap, no credits; it is still working on this file"))
        // Not before its twenty seconds are over.
        play.sampled(after: 10)
        #expect(play.skips.asked.count == 1)
        play.sampled(after: 10)
        await play.answered()
        #expect(play.skips.asked.count == 2)
        play.sampled(after: 20)
        await play.answered()
        #expect(play.skips.asked.count == 3)
        #expect(play.said("skip: the intro is 1:40 to 2:20, from the server, by comparing the sound of the season's episodes"))
        play.sampled(after: 20)
        play.sampled(after: 20)
        await play.answered()
        #expect(play.skips.asked.count == 3)
    }

    @Test func pastTheFilesFirstTenMinutesItIsNotAskedAgain() async {
        let play = Play(skips: FakeSkipSource { _ in SkipTimes(settled: false) })
        play.play(to: 2)
        await play.answered()
        play.at(20, .position(601))
        play.at(20.1, .seekLanded)
        play.sampled(after: 20)
        play.sampled(after: 20)
        #expect(play.skips.asked.count == 1)
        #expect(play.said("skip: the server is not asked again in this play (past where an intro is looked for)"))
    }

    @Test func onceTheIntroIsKnownBySoundItIsNotAskedAgainThoughTheServerWorksOn() async {
        let play = Play(skips: FakeSkipSource { _ in bySound(100, 140, agreed: 1, settled: false) })
        play.play(to: 2)
        await play.answered()
        play.sampled(after: 20)
        play.sampled(after: 20)
        #expect(play.skips.asked.count == 1)
        #expect(play.said("skip: the server is not asked again in this play (the intro is known)"))
    }

    @Test func aServerThatHasNoSuchAnswerIsNotAskedAgain() async {
        let play = Play(skips: FakeSkipSource { _ in nil })
        play.play(to: 2)
        await play.answered()
        #expect(play.said("skip: the server has nothing to say of this file's intro (not a file of its own, or a server that does not answer this); not asked again"))
        play.sampled(after: 20)
        play.sampled(after: 20)
        #expect(play.skips.asked.count == 1)
        play.run(from: 2, to: 12)
        #expect(play.model.screen.skip == nil && play.model.screen.status == nil)
    }

    @Test func anAskingThatFailsIsALineInTheLogOnceAndThePlayIsAsItWas() async {
        let play = Play(skips: FakeSkipSource { asking in
            if asking < 3 { throw Failure("The server did not answer within 10 s.", .timedOut(seconds: 10), from: .server) }
            return bySound(100, 140)
        })
        play.play(to: 2)
        await play.answered()
        play.sampled(after: 20)
        await play.answered()
        #expect(play.log.lines.filter { $0.contains("could not be asked") }
            == ["play: skip: the server could not be asked where the intro is: The server did not answer within 10 s."])
        #expect(play.model.screen.phase == .playing && play.model.screen.status == nil)
        // It is asked again as if it were still working, and may answer then.
        play.sampled(after: 20)
        await play.answered()
        #expect(play.skips.asked.count == 3)
        play.run(from: 2, to: 101)
        #expect(play.model.screen.skip == "Skip intro")
    }

    // MARK: the offer

    @Test func theServersIntroIsOfferedAndAPressGoesPastIt() async {
        let play = Play(skips: FakeSkipSource { _ in bySound() })
        play.at(0.5, .chapters([]))
        play.play(to: 2)
        await play.answered()
        #expect(play.model.screen.skip == nil)
        play.run(from: 2, to: 10.04)
        #expect(play.model.screen.skip == "Skip intro")
        #expect(play.said("skip intro offered at 0:10"))
        // The switch is off: nothing goes by itself.
        #expect(play.seeks.isEmpty && play.model.screen.skipped == nil)
        play.model.select()
        #expect(play.seeks == [50])
        #expect(play.said("remote: skip intro, from 0:10 to 0:50"))
        #expect(play.model.screen.skip == nil)
    }

    @Test func theFilesOwnChaptersWinWhateverTheServerSays() async {
        let play = Play(skips: FakeSkipSource { _ in bySound() })
        play.at(0.5, .chapters([Chapter(start: 0, name: "Part 01"), Chapter(start: 3, name: "Intro"), Chapter(start: 91, name: "Part 02")]))
        play.play(to: 2)
        await play.answered()
        #expect(play.said("skip: the intro stays as it was known, from the file's own chapters"))
        play.run(from: 2, to: 4)
        #expect(play.model.screen.skip == "Skip intro")
        play.model.skipIntro()
        #expect(play.seeks == [91])
    }

    @Test func theCrowdsWordIsOfferedUntilTheServerKnowsBetter() async {
        let play = Play(skips: FakeSkipSource { asking in asking == 1 ? byCrowd(settled: false) : bySound() })
        play.play(to: 2)
        await play.answered()
        #expect(play.said("skip: the intro is 0:12 to 1:00, from the server, from what viewers elsewhere timed for the episode"))
        play.sampled(after: 20)
        await play.answered()
        #expect(play.skips.asked.count == 2)
        play.run(from: 2, to: 10.04)
        #expect(play.model.screen.skip == "Skip intro")
        play.model.skipIntro()
        #expect(play.seeks == [50])
    }

    @Test func anOfferOnTheScreenIsNotChangedUnderIt() async {
        let play = Play(skips: FakeSkipSource { asking in asking == 1 ? byCrowd(settled: false) : bySound() })
        play.play(to: 2)
        await play.answered()
        play.run(from: 2, to: 13)
        #expect(play.model.screen.skip == "Skip intro")
        play.sampled(after: 20)
        await play.answered()
        #expect(play.skips.asked.count == 2)
        #expect(play.said("skip: the intro stays as it was known, from the server, from what viewers elsewhere timed for the episode: its offer is on the screen"))
        // The press goes where the offer that was up said it would.
        play.model.skipIntro()
        #expect(play.seeks == [60])
    }

    @Test func aRecapIsOfferedAndPressedAsAnIntroIs() async {
        let times = SkipTimes(intro: .init(start: 80, end: 125, by: .sound, agreed: 2), recap: .init(start: 0, end: 30, by: .crowd))
        let play = Play(skips: FakeSkipSource { _ in times })
        play.play(to: 2)
        await play.answered()
        #expect(play.model.screen.skip == "Skip recap")
        #expect(play.said("skip recap offered at 0:02"))
        // In the bar it is a button of its own, between play/pause and the rest.
        play.model.showControls()
        #expect(play.model.screen.controls == [.playPause, .skipRecap])
        play.model.press(.skipRecap)
        #expect(play.seeks == [30])
        #expect(play.said("remote: skip recap, from 0:02 to 0:30"))
        // The intro after it is offered in its turn.
        play.at(play.clock + 0.2, .position(30))
        play.at(play.clock + 0.1, .seekLanded)
        play.run(from: 30, to: 80.04)
        #expect(play.model.screen.skip == "Skip intro")
        #expect(play.model.screen.controls.isEmpty || play.model.screen.controls.contains(.skipIntro))
    }

    @Test func aFileThatNamesItsRecapOffersItWithNobodyAsked() async {
        let play = Play(.film(titleID: "tt0083658"), skips: FakeSkipSource())
        play.at(0.5, .chapters([Chapter(start: 0, name: "Recap"), Chapter(start: 40, name: "Intro"), Chapter(start: 130, name: "Part 01")]))
        #expect(play.said("chapters: the recap is 0:00 to 0:40"))
        play.play(to: 2)
        #expect(play.model.screen.skip == "Skip recap")
        play.model.skipIntro()
        #expect(play.seeks == [40])
        #expect(play.skips.asked.isEmpty)
    }

    @Test func theOffersAreSaidInTheLanguageTheAppSpeaks() async {
        let times = SkipTimes(intro: .init(start: 40, end: 90, by: .sound, agreed: 2), recap: .init(start: 0, end: 30, by: .crowd))
        let play = Play(byThemselves: true, phrases: .romanian, skips: FakeSkipSource { _ in times })
        play.play(to: 2)
        await play.answered()
        #expect(play.model.screen.skip == "Sari peste rezumat")
        play.run(from: 2, to: 40.04)
        #expect(play.model.screen.skipped == "Am sărit peste intro")
        // The log is English whatever the app speaks.
        #expect(play.said("skip: the intro is skipped by itself, from 0:40 to 1:30 (its times: the server, by comparing the sound of the season's episodes)"))
    }

    // MARK: by itself

    @Test func forAProfileThatAskedTheIntroIsGonePastByItselfOnceAndTheScreenSaysSo() async {
        let play = Play(byThemselves: true, skips: FakeSkipSource { _ in bySound(10, 50, agreed: 2) })
        #expect(play.said("skip: this profile has intros skipped by themselves"))
        play.play(to: 2)
        await play.answered()
        play.run(from: 2, to: 9.96)
        #expect(play.seeks.isEmpty)
        play.run(from: 9.96, to: 10.04)
        #expect(play.seeks == [50])
        #expect(play.model.screen.skipped == "Intro skipped")
        // No button meanwhile: there is nothing to press.
        #expect(play.model.screen.skip == nil)
        #expect(play.said("skip: the intro is skipped by itself, from 0:10 to 0:50 (its times: the server, by comparing the sound of the season's episodes)"))
        // The wait for the picture there is a seek's, not a stall.
        play.at(play.clock + 0.3, .position(50))
        play.at(play.clock + 0.1, .seekLanded)
        #expect(play.model.screen.stalls == 0)
        #expect(play.model.screen.skipped == "Intro skipped")
        // The word goes after its moment.
        play.run(from: 50, to: 55)
        #expect(play.model.screen.skipped == nil)
        // Back into it by the remote: it is the button's now, and stays.
        play.model.seek(by: -10)
        play.at(play.clock + 0.2, .position(45))
        play.at(play.clock + 0.1, .seekLanded)
        play.run(from: 45, to: 46)
        #expect(play.model.screen.skip == "Skip intro")
        #expect(play.seeks == [50])
        play.model.close()
        #expect(play.log.lines.last?.contains("intro skipped by itself") == true)
    }

    @Test func theFilesOwnChaptersAreGonePastByItselfToo() {
        let play = Play(.film(titleID: "tt0083658"), byThemselves: true, skips: FakeSkipSource())
        play.at(0.5, .chapters([Chapter(start: 0, name: "Part 01"), Chapter(start: 3, name: "Intro"), Chapter(start: 91, name: "Part 02")]))
        play.play(to: 3.04)
        #expect(play.seeks == [91])
        #expect(play.said("skip: the intro is skipped by itself, from 0:03 to 1:31 (its times: the file's own chapters)"))
    }

    @Test func bySoundItTakesTwoOtherEpisodesThatAgreeOrItIsTheButton() async {
        let play = Play(byThemselves: true, skips: FakeSkipSource { _ in bySound(10, 50, agreed: 1) })
        play.play(to: 2)
        await play.answered()
        play.run(from: 2, to: 12)
        #expect(play.seeks.isEmpty && play.model.screen.skipped == nil)
        #expect(play.model.screen.skip == "Skip intro")
        #expect(play.log.lines.filter { $0.contains("not skipped by itself") }
            == ["play: skip: the intro is not skipped by itself in this play (only 1 other episode(s) agree on where it begins): it is the button's"])
    }

    @Test func theCrowdsWordIsNeverGonePastByItself() async {
        let play = Play(byThemselves: true, skips: FakeSkipSource { _ in byCrowd() })
        play.play(to: 2)
        await play.answered()
        play.run(from: 2, to: 20)
        #expect(play.seeks.isEmpty && play.model.screen.skipped == nil)
        #expect(play.model.screen.skip == "Skip intro")
    }

    @Test func aRecapIsNeverGonePastByItself() async {
        let play = Play(byThemselves: true, skips: FakeSkipSource { _ in SkipTimes(recap: .init(start: 0, end: 30, by: .crowd)) })
        play.at(0.5, .chapters([Chapter(start: 40, name: "Recap"), Chapter(start: 70, name: "Part 01")]))
        play.play(to: 2)
        await play.answered()
        play.run(from: 2, to: 45)
        #expect(play.seeks.isEmpty)
        #expect(play.model.screen.skip == "Skip recap")
    }

    @Test func aPlayTakenUpAgainInsideTheIntroIsLeftThere() async {
        let play = Play(byThemselves: true, resumeAt: 30, skips: FakeSkipSource { _ in bySound(10, 50, agreed: 2) })
        play.play(from: 30, to: 32)
        await play.answered()
        play.run(from: 32, to: 33)
        #expect(play.seeks.isEmpty)
        #expect(play.model.screen.skip == "Skip intro")
        #expect(play.said("skip: the intro is not skipped by itself in this play (the play was taken up again inside it): it is the button's"))
    }

    @Test func whoeverGoesBackIntoTheIntroWatchesIt() async {
        // Its times come only once the play is past it.
        let play = Play(byThemselves: true, skips: FakeSkipSource { asking in asking == 1 ? SkipTimes(settled: false) : bySound(10, 50, agreed: 2) })
        play.play(to: 55)
        await play.answered()
        play.sampled(after: 20)
        await play.answered()
        play.model.seek(by: -10)
        play.at(play.clock + 0.2, .position(45))
        play.at(play.clock + 0.1, .seekLanded)
        play.run(from: 45, to: 46)
        #expect(play.seeks.isEmpty)
        #expect(play.model.screen.skip == "Skip intro")
        #expect(play.said("skip: the intro is not skipped by itself in this play (somebody went back into it): it is the button's"))
    }

    @Test func timesThatComeWhileTheIntroPlaysTakeThePlayPastTheRestOfIt() async {
        let play = Play(byThemselves: true, skips: FakeSkipSource { asking in asking == 1 ? SkipTimes(settled: false) : bySound(10, 80, agreed: 2) })
        play.play(to: 25)
        await play.answered()
        #expect(play.model.screen.skip == nil)
        play.sampled(after: 20)
        await play.answered()
        #expect(play.seeks == [80])
        #expect(play.model.screen.skipped == "Intro skipped")
    }

    @Test func itWaitsForAPictureThatStandsPaused() async {
        let play = Play(byThemselves: true, skips: FakeSkipSource { asking in asking == 1 ? SkipTimes(settled: false) : bySound(10, 80, agreed: 2) })
        play.play(to: 25)
        await play.answered()
        play.at(play.clock + 1, .paused(true))
        play.sampled(after: 20)
        await play.answered()
        // Paused: the button, in the bar a pause brings up.
        #expect(play.seeks.isEmpty)
        #expect(play.model.screen.controls.contains(.skipIntro))
        play.at(play.clock + 1, .paused(false))
        #expect(play.seeks == [80])
    }
}

/// What the server says of an intro it found by comparing the sound.
private func bySound(_ start: Double = 10, _ end: Double = 50, agreed: Int = 3, settled: Bool = true) -> SkipTimes {
    SkipTimes(intro: .init(start: start, end: end, by: .sound, agreed: agreed), settled: settled)
}

/// And of one it only has the crowd's word for.
private func byCrowd(_ start: Double = 12, _ end: Double = 60, settled: Bool = true) -> SkipTimes {
    SkipTimes(intro: .init(start: start, end: end, by: .crowd), settled: settled)
}
