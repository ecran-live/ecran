import Domain
import Foundation
@testable import Presentation
import Testing
import TestSupport

/// The TV set follows the file.
@MainActor
@Suite struct PlayerDisplayTests {
    private static let film = VideoFormat(framesPerSecond: 24000.0 / 1001, range: .standard, width: 1920, height: 804)
    private static let enough = EngineSample(ahead: 20.7, localBytes: 40_000_000, sizeBytes: 1_815_664_880,
                                             bytesPerSecond: 2_500_000, durationKnown: true, connections: 2)

    @MainActor
    private final class Play {
        let engine = FakePlaybackEngine()
        let display: FakeDisplay
        let log = RecordingLog()
        let model: PlayerModel
        private let box = ClockBox()
        private let t0 = Date(timeIntervalSince1970: 1_000_000)

        /// `pictures`: what earlier plays found of the titles' files. `episode`: the play is of
        /// an episode of Friends, from a release of its own; else of the film.
        init(display: FakeDisplay, pictures: MemoryPictures? = nil, episode: Bool = false) {
            self.display = display
            let row = StreamRow(id: 0, delivery: .ownFile, source: "Home", resolution: "1080P",
                                release: episode ? "Friends.S10E02.1080p" : "Blade.Runner.1982.1080p",
                                url: URL(string: "https://server.test/e1.secret-token/file/a"))
            let box = box
            box.now = t0
            let request = episode
                ? PlaybackRequest(playable: .episode(seriesID: "tt0108778", season: 10, number: 2), row: row, heading: "Friends · S10 · E2",
                                  episode: Episode(seriesID: "tt0108778", season: 10, number: 2))
                : PlaybackRequest(playable: .film(titleID: "tt0083658"), row: row, heading: "Blade Runner")
            model = PlayerModel(request: request,
                                engine: engine, host: FakePlaybackHost(), display: display, pictures: pictures, history: MemoryWatchHistory(),
                                choices: MemoryTrackChoices(), looks: MemorySubtitleLook(), catalogue: FakeCatalogue(),
                                source: FakeStreamSource { _ in [] }, tap: FakePlaybackTap(), skips: FakeSkipSource(),
                                next: NextTogether(keeping: FakeNext.following(in: FakeCatalogue()), profile: "ana", log: RecordingLog()),
                                log: log) { box.now }
            _ = model.begin()
        }

        func at(_ seconds: Double, _ event: EngineEvent) {
            box.now = t0.addingTimeInterval(seconds)
            model.handle(TimedEngineEvent(at: box.now, event))
        }

        var pauses: [Bool] {
            engine.orders.compactMap { if case .setPaused(let paused) = $0 { return paused } else { return nil } }
        }

        func logged(_ part: String) -> Bool { log.lines.contains { $0.contains(part) } }
    }

    @MainActor
    private final class ClockBox {
        var now = Date()
    }

    @Test func theSetIsAskedForTheFilesRateAndTheLogSaysWhatItDid() async {
        let play = Play(display: FakeDisplay(answering: .switched(seconds: 2.1)))
        play.at(0.7, .video(Self.film))
        play.at(0.8, .firstFrame)
        await play.model.following?.value
        #expect(play.display.asked == [DisplayRequest(hertz: 24000.0 / 1001, range: .standard)])
        #expect(play.log.lines.contains("play: picture: 1920 × 804, 23.976 a second, standard range"))
        #expect(play.log.lines.contains("play: display: the TV was asked for 23.976 Hz in the standard range and switched in 2.1 s"))
    }

    @Test func theStartWaitsUntilTheSetHasSwitched() async {
        let play = Play(display: FakeDisplay(answering: nil))
        play.at(0.7, .video(Self.film))
        play.at(0.8, .firstFrame)
        // Everything the gate asks for is there, and the set is still dark.
        play.at(8, .sample(Self.enough))
        while play.display.asked.isEmpty { await Task.yield() }
        play.at(9, .sample(Self.enough))
        #expect(play.pauses.isEmpty)
        play.display.answer(.switched(seconds: 2.4))
        await play.model.following?.value
        play.at(10, .sample(Self.enough))
        #expect(play.pauses == [false])
        #expect(play.logged("start gate open after 10.0 s"))
    }

    @Test func aSetThatNeedsNoSwitchHoldsNothingUp() async {
        let play = Play(display: FakeDisplay(answering: .noSwitch))
        play.at(0.7, .video(Self.film))
        await play.model.following?.value
        play.at(0.8, .firstFrame)
        play.at(8, .sample(Self.enough))
        #expect(play.pauses == [false])
        #expect(play.logged("display: the TV was asked for 23.976 Hz in the standard range and began no switch"))
    }

    @Test func whereTheAppleTVDoesNotAllowItNothingIsAskedAndNothingWaits() {
        let play = Play(display: FakeDisplay(isAllowed: false))
        play.at(0.7, .video(Self.film))
        play.at(0.8, .firstFrame)
        play.at(8, .sample(Self.enough))
        #expect(play.display.asked.isEmpty)
        #expect(play.pauses == [false])
        #expect(play.logged("display: not asked: the Apple TV is set not to match the TV to what plays"))
        play.model.close()
        #expect(play.display.released.isEmpty)
    }

    @Test func anAppWithNoWindowToAskThroughSaysThatAndNotThatTheSettingIsOff() {
        let play = Play(display: FakeDisplay(standing: DisplayStanding(permission: .noScreen, scenes: 1, windows: 0, throughKeyWindow: false)))
        play.at(0.7, .video(Self.film))
        play.at(0.8, .firstFrame)
        play.at(8, .sample(Self.enough))
        #expect(play.display.asked.isEmpty)
        #expect(play.pauses == [false])
        #expect(play.logged("display: not asked: the app has no window to ask the Apple TV through (0 window(s) in 1 scene(s))"))
        #expect(!play.logged("Match Content"))
    }

    /// The set is asked only where somebody chose it in the app's
    /// settings. Where nobody did, a play starts as soon as its file
    /// is ready, with no dark screen, and nothing is asked at the
    /// press either, whatever is remembered of the file.
    @Test func whereTheAppsOwnSettingIsOffNothingIsAskedAndNothingWaitsAndTheLogSaysWhy() {
        let play = Play(display: FakeDisplay(standing: DisplayStanding(permission: .notChosen)))
        play.at(0.7, .video(Self.film))
        play.at(0.8, .firstFrame)
        play.at(8, .sample(Self.enough))
        #expect(play.display.asked.isEmpty)
        #expect(play.pauses == [false])
        #expect(play.logged("display: not asked: the app is set not to match the TV to what plays (its Settings > The TV's frame rate)"))
        #expect(!play.logged("Match Content"))
        play.model.close()
        #expect(play.display.released.isEmpty)
        #expect(DisplayWords.short(DisplayStanding(permission: .notChosen)) == "TV not asked (off in the app's settings)")
        let asked = DisplayRequest(hertz: 23.976)
        #expect(DisplayWords.short(.notChosen, to: asked) == "TV not asked (off in the app's settings)")
        #expect(DisplayWords.of(.notChosen, to: asked) == DisplayWords.notChosen)
    }

    @Test func aSettingThatIsOffIsSaidWithTheWindowItWasReadThrough() {
        let off = DisplayStanding(permission: .off, scenes: 1, windows: 2, throughKeyWindow: true)
        #expect(DisplayWords.notAsked(off).hasSuffix("Match Content); tvOS said so through the key window, of 2 window(s) in 1 scene(s)"))
        #expect(DisplayWords.short(off) == "TV not asked (Match Content off)")
        let differing = DisplayStanding(permission: .off, scenes: 1, windows: 2, throughKeyWindow: false, windowsAllowing: 1)
        #expect(DisplayWords.notAsked(differing).hasSuffix("through the first window (none is key), of 2 window(s) in 1 scene(s); 1 other window(s) said it may"))
        #expect(DisplayWords.short(DisplayStanding(permission: .noScreen, windows: 0)) == "TV not asked (no screen to ask through)")
    }

    @Test func aFileThatSaysNoRateAsksNothing() {
        let play = Play(display: FakeDisplay())
        play.at(0.7, .video(VideoFormat(framesPerSecond: nil)))
        #expect(play.display.asked.isEmpty)
        #expect(play.logged("display: not asked: the file says no rate"))
        let other = Play(display: FakeDisplay())
        other.at(0.7, .video(VideoFormat(framesPerSecond: 12.5)))
        #expect(other.display.asked.isEmpty)
        #expect(other.logged("display: not asked: 12.5 a second is no rate a TV has a mode for"))
    }

    @Test func aSetIsNotSwitchedUnderAPictureThatPlays() {
        let play = Play(display: FakeDisplay())
        play.at(0.8, .firstFrame)
        play.at(8, .sample(Self.enough))
        #expect(play.pauses == [false])
        play.at(8.2, .video(Self.film))
        #expect(play.display.asked.isEmpty)
        #expect(play.logged("display: not asked: the picture was already playing"))
    }

    @Test func theSetIsAskedOnceInAPlay() async {
        let play = Play(display: FakeDisplay())
        play.at(0.7, .video(Self.film))
        await play.model.following?.value
        // mpv says it again after a seek, or with a picture of another size.
        play.at(30, .video(VideoFormat(framesPerSecond: 24000.0 / 1001, range: .standard, width: 1920, height: 800)))
        #expect(play.display.asked.count == 1)
    }

    @Test func theSetIsGivenBackWhenThePlayIsOverAndOnlyIfItWasAsked() async {
        let play = Play(display: FakeDisplay())
        play.at(0.7, .video(Self.film))
        await play.model.following?.value
        play.model.close()
        // Nothing follows a film left in the middle.
        #expect(play.display.released == [false])
        guard let stop = play.engine.orders.lastIndex(where: { if case .stop = $0 { return true } else { return false } }) else {
            Issue.record("the engine was not stopped")
            return
        }
        #expect(stop == play.engine.orders.count - 1)
        #expect(play.logged("summary: Blade Runner · no first frame · TV at 23.976 Hz (no switch) · "))

        let never = Play(display: FakeDisplay())
        never.model.close()
        #expect(never.display.released.isEmpty)
    }

    @Test func aPlayLeftWhileTheSetSwitchesGivesItBackAndSaysNothingAfter() async {
        let play = Play(display: FakeDisplay(answering: nil))
        play.at(0.7, .video(Self.film))
        while play.display.asked.isEmpty { await Task.yield() }
        play.model.close()
        #expect(play.display.released == [false])
        #expect(play.logged("TV asked for 23.976 Hz (no answer before the play was left)"))
        let lines = play.log.lines.count
        play.display.answer(.switched(seconds: 2))
        await play.model.following?.value
        #expect(play.log.lines.count == lines)
    }

    // MARK: asked ahead of the file

    private static let rate = 24000.0 / 1001
    private static let asBefore = RememberedPicture(framesPerSecond: rate, release: "Blade.Runner.1982.1080p")

    @Test func aReleasePlayedBeforeHasTheSetAskedAtThePressAndTheFileIsNotOpenedUntilItAnswered() async {
        let play = Play(display: FakeDisplay(answering: nil), pictures: MemoryPictures(["tt0083658": Self.asBefore]))
        // At the press: the set is asked, and the engine told to hold the file before it is started.
        while play.display.asked.isEmpty { await Task.yield() }
        #expect(play.display.asked == [DisplayRequest(hertz: Self.rate, range: .standard)])
        let held = play.engine.orders.firstIndex(of: .holdPicture)
        let started = play.engine.orders.firstIndex { if case .start = $0 { return true } else { return false } }
        #expect(held != nil && started != nil && held! < started!)
        #expect(!play.engine.orders.contains(.openPicture))
        #expect(play.logged("display: the TV is asked for 23.976 Hz ahead of the file, which is what this release was when it played before; the file is not opened until the TV has answered"))
        // The loading screen says so, while the file is on its way and the set is dark.
        #expect(play.model.screen.status == "Matching the TV to this film…")
        play.at(1.0, .sample(Self.enough))
        #expect(play.model.screen.status == "Matching the TV to this film…")
        #expect(play.pauses.isEmpty)

        play.display.answer(.switched(seconds: 3.1))
        await play.model.following?.value
        #expect(play.engine.orders.contains(.openPicture))
        #expect(play.logged("display: the TV was asked for 23.976 Hz in the standard range and switched in 3.1 s"))
        #expect(play.model.screen.status != "Matching the TV to this film…")
        // The file is what was remembered: nothing is asked again, and the play begins.
        play.at(3.6, .video(Self.film))
        play.at(3.7, .firstFrame)
        play.at(4.0, .sample(Self.enough))
        #expect(play.display.asked.count == 1)
        #expect(play.pauses == [false])
        #expect(!play.logged("not the"))
    }

    @Test func anotherEpisodeOfTheSeriesIsAskedAheadAndAnotherReleaseOfAFilmIsNot() async {
        let friends = RememberedPicture(framesPerSecond: 25, release: "Friends.S10E01.1080p")
        let episode = Play(display: FakeDisplay(answering: .switched(seconds: 2.4)), pictures: MemoryPictures(["tt0108778": friends]),
                           episode: true)
        #expect(episode.engine.orders.contains(.holdPicture))
        #expect(episode.logged("which is what the series' episode played before was"))
        #expect(episode.model.screen.status == "Matching the TV to this episode…")
        await episode.model.following?.value
        #expect(episode.display.asked == [DisplayRequest(hertz: 25, range: .standard)])
        #expect(episode.engine.orders.contains(.openPicture))

        // A film from another release than the one remembered may be made at another rate: the file is waited for.
        let other = RememberedPicture(framesPerSecond: 25, release: "Blade.Runner.1982.PAL.DVDRip")
        let film = Play(display: FakeDisplay(answering: .switched(seconds: 2.1)), pictures: MemoryPictures(["tt0083658": other]))
        #expect(film.display.asked.isEmpty && !film.engine.orders.contains(.holdPicture))
        film.at(0.7, .video(Self.film))
        await film.model.following?.value
        #expect(film.display.asked == [DisplayRequest(hertz: Self.rate, range: .standard)])
        // Nothing remembered, or no memory at all: as before.
        #expect(Play(display: FakeDisplay(), pictures: MemoryPictures()).display.asked.isEmpty)
        #expect(!Play(display: FakeDisplay()).engine.orders.contains(.holdPicture))
    }

    @Test func aFileThatIsNotWhatWasRememberedHasTheSetAskedAgainAndIsRememberedAsItIs() async {
        let wrong = RememberedPicture(framesPerSecond: 25, release: "Blade.Runner.1982.1080p")
        let pictures = MemoryPictures(["tt0083658": wrong])
        let play = Play(display: FakeDisplay(answering: .switched(seconds: 2.0)), pictures: pictures)
        await play.model.following?.value
        #expect(play.display.asked == [DisplayRequest(hertz: 25, range: .standard)])
        play.at(2.6, .video(Self.film))
        #expect(play.logged("display: the file is 23.976 a second, not the 25 asked for ahead"))
        #expect(play.model.screen.status == "Matching the TV to this film…")
        await play.model.following?.value
        #expect(play.display.asked.map(\.hertz) == [25, Self.rate])
        #expect(pictures.picture(of: "tt0083658") == Self.asBefore)
        play.at(4.8, .firstFrame)
        play.at(5.0, .sample(Self.enough))
        #expect(play.pauses == [false])
    }

    @Test func everyPlayLeavesWhatItsFileIsForTheNextAndWhereTheAppleTVDoesNotAllowItNothingIsHeld() async {
        let pictures = MemoryPictures()
        let first = Play(display: FakeDisplay(answering: .switched(seconds: 3.1)), pictures: pictures)
        #expect(!first.engine.orders.contains(.holdPicture))
        first.at(0.7, .video(Self.film))
        #expect(pictures.picture(of: "tt0083658") == Self.asBefore)
        // A rate no set has a mode for is not remembered.
        let odd = MemoryPictures()
        Play(display: FakeDisplay(), pictures: odd).at(0.7, .video(VideoFormat(framesPerSecond: 12.5)))
        #expect(odd.picture(of: "tt0083658") == nil)
        // "Match Content" is off: the file is opened at once, and the log says why at its first picture, as ever.
        let off = Play(display: FakeDisplay(isAllowed: false), pictures: pictures)
        #expect(off.display.asked.isEmpty && !off.engine.orders.contains(.holdPicture))
        #expect(off.model.screen.status != "Matching the TV to this film…")
        // A play left while the set is still switching: the engine is still told, and opens nothing once stopped.
        let left = Play(display: FakeDisplay(answering: nil), pictures: pictures)
        while left.display.asked.isEmpty { await Task.yield() }
        left.model.close()
        left.display.answer(.switched(seconds: 3.0))
        await left.model.following?.value
        #expect(left.engine.orders.contains(.openPicture))
        #expect(left.display.released == [false])
    }

    // MARK: the picture's shape

    @Test func theScreenSaysTheShapeTheFilmIsShownIn() {
        let play = Play(display: FakeDisplay())
        #expect(play.model.screen.pictureShape == nil)
        // As the engine says it, where it does: a picture whose points are not square.
        play.at(0.7, .video(VideoFormat(framesPerSecond: 25, width: 720, height: 576, shape: 16.0 / 9)))
        #expect(play.model.screen.pictureShape == 16.0 / 9)
    }

    @Test func whereTheEngineSaysNoShapeItIsTheSizeInTheFile() {
        #expect(VideoFormat(framesPerSecond: 24, width: 1920, height: 800).shownShape == 2.4)
        #expect(VideoFormat(framesPerSecond: 24).shownShape == nil)
        #expect(VideoFormat(framesPerSecond: 24, width: 1920, height: 0, shape: 0).shownShape == nil)
    }

}
