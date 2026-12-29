import Domain
import Foundation
@testable import Presentation
import Testing
import TestSupport

/// A picture over the knob while an arrow is held.
@MainActor
@Suite struct PlayerScenesTests {
    @MainActor
    private final class Play {
        let engine = FakePlaybackEngine()
        let log = RecordingLog()
        let model: PlayerModel
        private let box = ClockBox()
        private let t0 = Date(timeIntervalSince1970: 1_000_000)

        /// A film of 1500 s at 40 s, the wall clock at 50, the bar up
        /// and the focus on its line.
        init() {
            let row = StreamRow(id: 0, delivery: .ownFile, source: "Home", resolution: "1080P", release: "Blade.Runner.1982.1080p",
                                url: URL(string: "https://server.test/e1.secret-token/file/a"))
            let box = box
            box.now = t0
            model = PlayerModel(request: PlaybackRequest(playable: .film(titleID: "tt0083658"), row: row, heading: "Blade Runner"),
                                engine: engine, host: FakePlaybackHost(), display: FakeDisplay(), history: MemoryWatchHistory(),
                                choices: MemoryTrackChoices(), looks: MemorySubtitleLook(), catalogue: FakeCatalogue(),
                                source: FakeStreamSource { _ in [] }, tap: FakePlaybackTap(), skips: FakeSkipSource(),
                                next: NextTogether(keeping: FakeNext.following(in: FakeCatalogue()), profile: "ana", log: RecordingLog()),
                                log: log) { box.now }
            _ = model.begin()
            at(0, .duration(1500))
            at(0.8, .firstFrame)
            at(0.8, .position(0))
            at(8, .sample(EngineSample(ahead: 20.7, localBytes: 40_000_000, sizeBytes: 1_815_664_880,
                                       bytesPerSecond: 2_500_000, durationKnown: true, connections: 2)))
            at(8, .paused(false))
            var p = 0.04
            while p <= 39.0001 {
                at(8 + p, .position(p))
                p += 0.04
            }
            at(50, .position(40))
        }

        func at(_ seconds: Double, _ event: EngineEvent) {
            move(to: seconds)
            model.handle(TimedEngineEvent(at: box.now, event))
        }

        func move(to seconds: Double) {
            box.now = t0.addingTimeInterval(seconds)
        }

        /// A pulse of the engine at that moment, and the answer to what it asked.
        func pulse(at seconds: Double) async {
            at(seconds, .pulse(readBlocked: false, waitingOn: nil))
            await model.picturing?.value
        }

        func onTheLine() {
            model.showControls()
            model.move(.up)
        }
    }

    @MainActor
    private final class ClockBox {
        var now = Date()
    }

    /// A file with a keyframe every 4 s, all of it on the device.
    private nonisolated static func everyFour(_ place: Double) -> ScenePicture? {
        let at = (place / 4).rounded(.down) * 4
        return ScenePicture(at: at, width: 2, height: 1, pixels: Data([UInt8(at.truncatingRemainder(dividingBy: 251)), 0, 0, 0, 0, 0, 0, 0]))
    }

    @Test func aHeldArrowHasTheSceneUnderTheKnobOverIt() async {
        let play = Play()
        play.engine.picturing(Self.everyFour)
        play.onTheLine()
        #expect(play.model.screen.scene == nil)
        play.model.hold(.right)
        await play.model.picturing?.value
        // Asked at once, for where the knob is: the keyframe just before it.
        #expect(play.engine.picturesAsked == [40])
        #expect(play.model.screen.scene?.at == 40)
        // And with every pulse, for where it has run to.
        await play.pulse(at: 51)
        let place = 40 + LineHold.distance(after: 1)
        #expect(play.engine.picturesAsked == [40, place])
        #expect(play.model.screen.aim?.position == place)
        #expect(play.model.screen.scene?.at == (place / 4).rounded(.down) * 4)
        // Let go: the real picture goes there, and the small one goes.
        play.move(to: 52)
        play.model.release()
        #expect(play.model.screen.scene == nil)
        #expect(play.log.lines.contains { $0.hasPrefix("play: seek: right held on the line for 2.0 s") && $0.hasSuffix(", 2 picture(s) over the knob (each 0 ms after its asking in the middle, 0 ms at the slowest)") })
        play.model.close()
        #expect(play.log.lines.contains { $0.hasPrefix("play: summary:") && $0.contains("pictures over the knob at 2 place(s)") })
    }

    @Test func aPlaceThatIsNotOnTheDeviceYetHasTheClockAlone() async {
        let play = Play()
        // The first 100 s of the file are here, and nothing after.
        play.engine.picturing { $0 < 100 ? Self.everyFour($0) : nil }
        play.onTheLine()
        play.model.hold(.right)
        await play.model.picturing?.value
        #expect(play.model.screen.scene != nil)
        // Three seconds held: the knob is past what is here.
        await play.pulse(at: 53)
        #expect((play.model.screen.aim?.position ?? 0) > 100)
        #expect(play.model.screen.scene == nil, "never a scene the knob has left")
        play.move(to: 53.5)
        play.model.release()
        #expect(play.log.lines.contains { $0.contains("1 picture(s) over the knob (each 0 ms after its asking in the middle, 0 ms at the slowest), none at 1 place(s) asked") })
    }

    @Test func aPictureFromAnotherPartOfTheFileIsNotShown() async {
        let play = Play()
        // A reader that lands far before the place asked.
        play.engine.picturing { ScenePicture(at: max(0, $0 - 400), width: 2, height: 1, pixels: Data(count: 8)) }
        play.onTheLine()
        play.model.hold(.right)
        await play.model.picturing?.value
        #expect(play.engine.picturesAsked == [40])
        #expect(play.model.screen.scene == nil)
    }

    @Test func aPictureStaysOnlyWhileItIsStillTheKnobsPlace() {
        var scenes = HeldScenes()
        #expect(scenes.asks(40))
        scenes.answered(Self.everyFour(41), for: 41, after: 0.021)
        #expect(!scenes.asks(41) && scenes.asks(41.5))
        #expect(scenes.picture(at: 41)?.at == 40)
        // The knob runs on while the next asking is out: the scene of
        // 0:40 stays for the seconds after it, and not for the minutes.
        #expect(scenes.picture(at: 60)?.at == 40)
        #expect(scenes.picture(at: 40 + ScenePicture.nearEnough + 1) == nil)
        // The same keyframe twice is one picture; a place without one takes it away.
        scenes.answered(Self.everyFour(43), for: 43)
        scenes.answered(nil, for: 300)
        #expect(scenes.picture(at: 300) == nil)
        #expect(scenes.shown == 1 && scenes.missing == 1)
        #expect(scenes.words == ", 1 picture(s) over the knob (each 21 ms after its asking in the middle, 21 ms at the slowest), none at 1 place(s) asked")
        #expect(HeldScenes().words == "")
    }

    @Test func aPressAsksForNoPicture() async {
        let play = Play()
        play.engine.picturing(Self.everyFour)
        play.onTheLine()
        play.model.move(.right)
        play.model.move(.right)
        await play.pulse(at: 51)
        #expect(play.engine.picturesAsked.isEmpty)
        #expect(play.model.screen.scene == nil)
    }

    @Test func aHoldOverTheBarePictureHasItToo() async {
        let play = Play()
        play.engine.picturing(Self.everyFour)
        #expect(!play.model.screen.showsBar)
        play.model.hold(.left)
        await play.model.picturing?.value
        #expect(play.model.screen.showsBar && play.model.screen.barFocus == .line)
        #expect(play.model.screen.scene?.at == 40)
    }

    @Test func anAnswerThatComesAfterTheReleaseIsDropped() async {
        let play = Play()
        play.engine.picturing(Self.everyFour)
        play.onTheLine()
        play.model.hold(.right)
        let asking = play.model.picturing
        play.move(to: 50.5)
        play.model.release()
        await asking?.value
        #expect(play.model.screen.scene == nil)
        #expect(play.model.screen.aim == nil)
    }

    // MARK: a pointer on the line

    @Test func aPointerOverTheLineIsShownTheSceneThereAndTheKnobStays() async {
        let play = Play()
        play.engine.picturing(Self.everyFour)
        play.model.showControls()
        play.model.point(at: 610)
        await play.model.pointing?.value
        #expect(play.model.screen.pointed?.position == 610 && play.model.screen.pointed?.positionText == "10:10")
        #expect(play.model.screen.pointed?.scene?.at == 608)
        // It points, and holds nothing: the knob and the clock are the play's.
        #expect(play.model.screen.aim == nil && play.model.screen.positionText == "0:40")
        // It leaves the line: nothing stands over it.
        play.model.point(at: nil)
        #expect(play.model.screen.pointed == nil)
        #expect(!play.engine.orders.contains { if case .seekTo = $0 { return true } else { return false } })
    }

    @Test func aPointerThatOutrunsTheReadingIsGivenItsNewestPlace() async {
        let play = Play()
        play.engine.picturing(Self.everyFour)
        play.model.showControls()
        for place in stride(from: 100.0, through: 400, by: 50) { play.model.point(at: place) }
        await play.model.pointing?.value
        await play.model.pointing?.value
        // The first place and the last, and none of those it passed.
        #expect(play.engine.picturesAsked == [100, 400])
        #expect(play.model.screen.pointed?.scene?.at == 400)
    }

    @Test func theKnobDraggedTakesTheClockAndTheSceneAndThePictureGoesThereWhenItIsLetGo() async {
        let play = Play()
        play.engine.picturing(Self.everyFour)
        play.model.showControls()
        play.model.drag(to: 300)
        await play.model.pointing?.value
        #expect(play.model.screen.aim == PlayerScreen.LineAim(position: 300, isForward: true))
        #expect(play.model.screen.scene?.at == 300 && play.model.screen.positionText == "5:00")
        #expect(play.model.screen.pointed == nil, "the knob has the scene now")
        // Off the line's end with the knob in hand: it stays in the file.
        play.model.drag(to: 9000)
        #expect(play.model.screen.aim?.position == 1500)
        play.model.drag(to: 20)
        await play.model.pointing?.value
        #expect(play.model.screen.aim == PlayerScreen.LineAim(position: 20, isForward: false))
        let jumps = { play.engine.orders.filter { if case .seekTo = $0 { return true } else { return false } } }
        #expect(jumps().isEmpty, "nothing jumps while the knob is held")
        play.model.drop()
        #expect(jumps() == [.seekTo(20)])
        #expect(play.model.screen.aim == nil && play.model.screen.showsBar)
        #expect(play.log.lines.contains("play: seek: the line's knob let go at 0:20, from 0:40"))
    }

    @Test func aClickOnTheLineIsAKnobTakenAndLetGoInOnePlace() {
        let play = Play()
        play.model.showControls()
        play.model.drag(to: 750)
        play.model.drop()
        #expect(play.engine.orders.last == .seekTo(750))
        // The picture is there. Let go where the play is: no jump.
        play.at(51, .seekLanded)
        play.at(51, .position(750))
        let before = play.engine.orders.count
        play.model.drag(to: 750.4)
        play.model.drop()
        #expect(play.engine.orders.count == before)
    }

    @Test func whileAnArrowIsHeldTheLineIsTheHoldsAndNotThePointers() {
        let play = Play()
        play.onTheLine()
        play.model.hold(.right)
        play.model.point(at: 900)
        play.model.drag(to: 900)
        #expect(play.model.screen.pointed == nil && play.model.screen.aim?.position == 40)
    }

}
