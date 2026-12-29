import Domain
import Foundation
import Phrasebook
@testable import Presentation
import Testing
import TestSupport

@MainActor
@Suite struct PlayerModelTests {
    private let episode = Playable.episode(seriesID: "tt0108778", season: 10, number: 1)
    private let t0 = Date(timeIntervalSince1970: 1_000_000)

    /// One play with fakes all round and a clock the test moves.
    @MainActor
    private final class Play {
        let engine = FakePlaybackEngine()
        let host = FakePlaybackHost()
        let display: FakeDisplay
        let log = RecordingLog()
        let resume: MemoryWatchHistory
        let choices: MemoryTrackChoices
        let looks: MemorySubtitleLook
        let tap: FakePlaybackTap
        let model: PlayerModel
        let t0: Date
        var clock: Double = 0

        init(episode: Playable, t0: Date, resumeAt: Double? = nil, tap: FakePlaybackTap = FakePlaybackTap(),
             title: Title? = nil, of listed: Episode? = nil, catalogue: FakeCatalogue = FakeCatalogue(),
             choices: MemoryTrackChoices = MemoryTrackChoices(), looks: MemorySubtitleLook = MemorySubtitleLook(),
             sounds: MemorySound? = nil, reads: SubtitleLanguage = .standard,
             source: FakeStreamSource = FakeStreamSource { _ in [] }, skips: FakeSkipSource = FakeSkipSource(),
             attempt: Int = 1, phrases: Phrasebook = .english, display: FakeDisplay = FakeDisplay()) {
            self.t0 = t0
            self.display = display
            self.tap = tap
            self.choices = choices
            self.looks = looks
            resume = MemoryWatchHistory(resumeAt.map {
                [WatchEntry(playable: episode, position: $0, duration: 1682, at: t0.addingTimeInterval(-3600))]
            } ?? [])
            let row = StreamRow(id: 0, delivery: .ownFile, source: "Home", resolution: "1080P", release: "Friends.S10.1080p",
                                url: URL(string: "https://server.test/e1.secret-token/file/a"))
            let request = PlaybackRequest(playable: episode, row: row, heading: "Friends · S10 · E1", title: title, episode: listed,
                                          attempt: attempt)
            let box = ClockBox()
            model = PlayerModel(request: request, engine: engine, host: host, display: display, history: resume, choices: choices, looks: looks,
                                sounds: sounds, reads: reads, catalogue: catalogue, source: source, tap: tap, skips: skips, next: NextTogether(keeping: FakeNext.following(in: catalogue), profile: "ana", log: RecordingLog()), log: log,
                                phrases: phrases) { box.now }
            self.box = box
            box.now = t0
            _ = model.begin()
        }

        private let box: ClockBox

        /// An engine event at `seconds` of the test's clock.
        func at(_ seconds: Double, _ event: EngineEvent) {
            clock = seconds
            box.now = t0.addingTimeInterval(seconds)
            model.handle(TimedEngineEvent(at: box.now, event))
        }

        func move(to seconds: Double) {
            clock = seconds
            box.now = t0.addingTimeInterval(seconds)
        }

        /// Opens the gate and plays to `position`, a frame every 40 ms.
        func playToPosition(_ position: Double, startingAt wall: Double = 8) {
            at(0.8, .firstFrame)
            at(0.8, .position(0))
            at(wall, .sample(EngineSample(ahead: 20.7, localBytes: 40_000_000, sizeBytes: 1_815_664_880,
                                          bytesPerSecond: 2_500_000, durationKnown: true, connections: 2)))
            at(wall, .paused(false))
            var p = 0.04
            while p <= position + 0.0001 {
                at(wall + p, .position(p))
                p += 0.04
            }
        }

        var pauses: [Bool] {
            engine.orders.compactMap { if case .setPaused(let paused) = $0 { return paused } else { return nil } }
        }
    }

    @MainActor
    private final class ClockBox {
        var now = Date()
    }

    private func play(resumeAt: Double? = nil) -> Play {
        Play(episode: episode, t0: t0, resumeAt: resumeAt)
    }

    // MARK: the start gate

    @Test func theEngineIsStartedOnceAndTheSystemToldWhatPlays() {
        let play = play()
        // How the subtitles are to be drawn, then the file.
        #expect(play.engine.orders.count == 2)
        #expect(play.engine.orders.first == .draw(.standard))
        guard case .start(let request, let position)? = play.engine.orders.last else {
            Issue.record("the engine was not started")
            return
        }
        #expect(request.heading == "Friends · S10 · E1" && position == nil)
        #expect(play.host.title == "Friends · S10 · E1")
        #expect(play.model.begin() == nil)
        #expect(play.model.screen.phase == .opening)
        #expect(play.model.screen.status == "Getting it from the server…")
    }

    @Test func theGateHoldsTheFirstFrameUntilTwentySecondsAreAhead() {
        let play = play()
        play.at(0.8, .firstFrame)
        play.at(1, .sample(EngineSample(ahead: 2.4, sizeBytes: 1_000, durationKnown: true)))
        #expect(play.model.screen.phase == .startGate)
        #expect(play.model.screen.status == "Loading…")
        #expect(play.model.screen.connection.contains(ConnectionFact("Ahead", "2 of 20 s")))
        #expect(abs((play.model.screen.loading ?? 0) - 0.12) < 0.001)
        #expect(play.model.screen.firstFrameShown)
        #expect(play.pauses.isEmpty)
        play.at(8, .sample(EngineSample(ahead: 20.7, sizeBytes: 1_000, durationKnown: true)))
        #expect(play.pauses == [false])
        #expect(play.log.lines.contains("play: start gate open after 8.0 s: 20.7 s ahead"))
    }

    /// On a fast link a few seconds ahead are enough, and the gate is
    /// looked at between the seconds while the picture is held.
    @Test func onAFastLinkTheGateOpensBetweenTheSecondsWithAFewSecondsAhead() {
        let play = play()
        play.at(5, .firstFrame)
        play.at(5, .glance(EngineSample(ahead: 3.5, sizeBytes: 1_000, arriving: 10, durationKnown: true)))
        #expect(play.model.screen.phase == .startGate)
        #expect(play.pauses.isEmpty)
        play.at(5.5, .glance(EngineSample(ahead: 8.2, sizeBytes: 1_000, arriving: 10, durationKnown: true)))
        #expect(play.pauses == [false])
        #expect(play.log.lines.contains("play: start gate open after 5.5 s: 8.2 s ahead, and the film arrives 10 times as fast as it plays"))
    }

    @Test func aLookBetweenTheSecondsCountsNoSecondAndIsNothingOnceTheGateIsOpen() {
        let play = play()
        play.at(0.8, .firstFrame)
        let lines = play.log.lines.count
        for look in 1...20 {
            play.at(0.8 + Double(look) * 0.25, .glance(EngineSample(ahead: 2, sizeBytes: 1_000, arriving: 1.5, durationKnown: true)))
        }
        // Twenty of the engine's seconds would have written the play's numbers twice.
        #expect(play.log.lines.count == lines)
        #expect(play.model.screen.phase == .startGate)
        #expect(play.pauses.isEmpty)
        play.at(8, .sample(EngineSample(ahead: 20.7, sizeBytes: 1_000, durationKnown: true)))
        #expect(play.pauses == [false])
        play.at(8.25, .glance(EngineSample(ahead: 30, sizeBytes: 1_000, arriving: 10, durationKnown: true)))
        #expect(play.pauses == [false])
    }

    @Test func whileItWaitsTheScreenSaysOnWhat() {
        let play = play()
        play.at(6, .sample(EngineSample(ahead: 3, sizeBytes: 1_000, waitingOn: "the sources", durationKnown: true)))
        #expect(play.model.screen.status == "The server is still fetching this from its sources.")
        // The exact words and the numbers are the connection's, apart from the sentence.
        #expect(play.model.screen.connection.contains(ConnectionFact("Ahead", "3 of 20 s")))
        #expect(play.model.screen.connection.last == ConnectionFact("Waiting on", "the sources"))
        #expect(play.model.screen.detail == nil)
        play.at(7, .sample(EngineSample(ahead: 3, sizeBytes: 1_000, waitingOn: "checking the connection", durationKnown: true)))
        #expect(play.model.screen.status == "Checking the connection…")
    }

    @Test func aPauseDuringTheGateIsKeptForWhenItOpens() {
        let play = play()
        play.at(0.8, .firstFrame)
        play.at(1, .sample(EngineSample(ahead: 2, sizeBytes: 1_000, durationKnown: true)))
        play.move(to: 2)
        play.model.togglePause()
        #expect(play.pauses.isEmpty)
        #expect(play.model.screen.status == "Loading… It will stay paused.")
        play.at(8, .sample(EngineSample(ahead: 21, sizeBytes: 1_000, durationKnown: true)))
        // The engine is left paused, and the system may sleep.
        #expect(play.pauses.isEmpty)
        #expect(play.host.updates.last?.holding == false)
        play.move(to: 20)
        play.model.togglePause()
        #expect(play.pauses == [false])
    }

    @Test func theGatesOwnPauseIsNotTheUsers() {
        let play = play()
        play.at(0.5, .paused(true))
        #expect(!play.log.lines.contains { $0.contains("pause=") })
        #expect(!play.host.updates.contains { !$0.holding })
    }

    // MARK: a version that does not start

    private let silent = "the link or the sources (nothing local yet to tell them apart)"

    @Test func aVersionThatDeliversNothingInItsFirstMinuteDidNotStart() {
        let play = play()
        for second in stride(from: 1.0, through: 59, by: 1) {
            play.at(second, .sample(EngineSample(waitingOn: silent, connections: Int(second / 13) + 1)))
        }
        #expect(!play.model.didNotStart)
        #expect(play.model.screen.status == "Waiting for the server to answer.")
        play.at(60, .sample(EngineSample(waitingOn: silent, connections: 5)))
        #expect(play.model.didNotStart)
        #expect(play.log.lines.contains("play: nothing of this version arrived in 60 s (waiting on \(silent))"))
        // The play itself goes on waiting, and says what it knows: whether
        // another version is taken is not its to decide.
        #expect(play.model.screen.phase == .startGate)
        #expect(play.model.screen.status == "This version is not starting. Press Menu to go back and choose another.")
        #expect(!play.engine.orders.contains(.stop))
        // Said once.
        play.at(61, .sample(EngineSample(waitingOn: silent, connections: 5)))
        #expect(play.log.lines.filter { $0.contains("nothing of this version arrived") }.count == 1)
    }

    @Test func itIsSeenWithoutASampleToo() {
        // Before the engine has anything to sample, its pulse still comes.
        let play = play()
        play.at(1, .pulse(readBlocked: false, waitingOn: silent))
        play.at(59.9, .pulse(readBlocked: false, waitingOn: silent))
        #expect(!play.model.didNotStart && play.model.screen.phase == .opening)
        // The same pulse as every one before it: nothing changed but the clock.
        play.at(60, .pulse(readBlocked: false, waitingOn: silent))
        #expect(play.model.didNotStart)
        #expect(play.model.screen.status == "This version is not starting. Press Menu to go back and choose another.")
    }

    @Test func aStartThatIsOnlySlowIsNotThat() {
        let play = play()
        play.at(30, .sample(EngineSample(ahead: 0, localBytes: 70_000, sizeBytes: 1_800_000_000, bytesPerSecond: 2_300,
                                         waitingOn: "a trickle (2300 B/s; the server answers)")))
        play.at(90, .sample(EngineSample(ahead: 1, localBytes: 210_000, sizeBytes: 1_800_000_000, bytesPerSecond: 2_300,
                                         waitingOn: "a trickle (2300 B/s; the server answers)")))
        #expect(!play.model.didNotStart)
        #expect(play.model.screen.status == "The connection is very slow right now.")
    }

    // MARK: what the server says in place of the file

    @Test func aVersionTheServerCannotGetHasNotStartedAtOnce() {
        for word in [PlayWord.unavailable, .refused] {
            let play = play()
            play.at(2, .said(word, nothingHere: true))
            #expect(play.model.didNotStart)
            #expect(play.model.screen.status == "This version is not starting. Press Menu to go back and choose another.")
        }
        let refused = play()
        refused.at(2, .said(.refused, nothingHere: true))
        refused.at(2, .failed("The download failed: the server said \"refused\": this version is not for this device."))
        #expect(refused.model.didNotStart && refused.model.screen.status == "The server does not give this version to this Apple TV. Try another one.")
    }

    @Test func whatMayPassIsWaitedForInItsWords() {
        for (word, sentence) in [(PlayWord.notYet, "The server is still fetching this version."),
                                 (.busy, "This Apple TV already has two plays open. Waiting for one to end.")] {
            let play = play()
            play.at(2, .said(word, nothingHere: true))
            play.at(2.1, .pulse(readBlocked: false, waitingOn: "the server (\"\(word.rawValue)\")"))
            #expect(!play.model.didNotStart && play.model.screen.status == sentence)
            // Within the minute that a version has.
            play.at(60, .pulse(readBlocked: false, waitingOn: "the server (\"\(word.rawValue)\")"))
            #expect(play.model.didNotStart)
        }
    }

    @Test func inTheMiddleOfAFilmNoWordIsAStartThatFailed() {
        let play = play()
        play.playToPosition(2)
        play.at(12, .said(.unavailable, nothingHere: false))
        #expect(!play.model.didNotStart && play.model.screen.phase == .playing)
    }

    /// The file this play is of, as a list made later has it.
    private func listed(_ path: String, release: String = "Friends.S10.1080p") -> StreamRow {
        StreamRow(id: 3, delivery: .ownFile, source: "Home", resolution: "1080P", release: release, url: URL(string: "https://server.test/\(path)"))
    }

    private func addresses(_ play: Play) -> [String?] {
        play.engine.orders.compactMap { if case .goOn(let request) = $0 { return request.row.url?.path } else { return nil } }
    }

    @Test func anAddressThatIsOverIsFollowedByTheFilesNewOneAndThePlayGoesOn() async {
        let rows = [listed("other", release: "Friends.S10.2160p"), listed("new")]
        let skips = FakeSkipSource()
        let play = Play(episode: episode, t0: t0, source: FakeStreamSource { _ in rows }, skips: skips)
        play.playToPosition(2)
        play.at(12, .said(.ended, nothingHere: false))
        // Said again before the list came: asked once.
        play.at(12.1, .said(.ended, nothingHere: false))
        await play.model.listingAgain?.value
        #expect(addresses(play) == ["/new"])
        #expect(play.model.screen.phase == .playing && !play.model.didNotStart)
        // Much later, with more of the file here, that address is over too.
        play.at(90_000, .sample(EngineSample(ahead: 30, localBytes: 900_000_000, durationKnown: true)))
        play.at(90_001, .said(.ended, nothingHere: false))
        await play.model.listingAgain?.value
        #expect(addresses(play) == ["/new", "/new"])
        // One that brought nothing and is over as well is the end of it.
        play.at(90_002, .said(.ended, nothingHere: false))
        #expect(play.model.listingAgain == nil && addresses(play).count == 2)
        #expect(play.model.screen.status == "The server no longer has this version. Try another one.")
    }

    @Test func aFileTheServerHasNoLongerIsAVersionThatDidNotStart() async {
        let rows = [listed("other", release: "Friends.S10.2160p")]
        let atTheStart = Play(episode: episode, t0: t0, source: FakeStreamSource { _ in rows })
        atTheStart.at(1, .said(.ended, nothingHere: true))
        await atTheStart.model.listingAgain?.value
        #expect(atTheStart.model.didNotStart && addresses(atTheStart).isEmpty)
        let later = Play(episode: episode, t0: t0, source: FakeStreamSource { _ in rows })
        later.playToPosition(2)
        later.at(12, .said(.ended, nothingHere: false))
        await later.model.listingAgain?.value
        #expect(!later.model.didNotStart)
        #expect(later.model.screen.status == "The server no longer has this version. Try another one.")
    }

    @Test func aServerThatCannotBeAskedAgainIsSaidSo() async {
        let play = Play(episode: episode, t0: t0, source: FakeStreamSource { _ in throw Failure("Could not reach the server.") })
        play.playToPosition(2)
        play.at(12, .said(.ended, nothingHere: false))
        await play.model.listingAgain?.value
        #expect(play.model.screen.status == "The server could not be asked to go on with this file. Go back and play it again.")
        #expect(play.model.screen.detail?.contains("server.test") == false)
        // A play that was left asks for nothing more.
        let left = Play(episode: episode, t0: t0, source: FakeStreamSource { _ in [] })
        left.at(1, .said(.ended, nothingHere: true))
        let asking = left.model.listingAgain
        left.model.close()
        await asking?.value
        #expect(!left.model.didNotStart && addresses(left).isEmpty)
    }

    @Test func aPlayThatFailedOrPlaysIsNotThat() {
        let failed = play()
        failed.at(3, .failed("The download failed: the server answered HTTP 404: this file cannot be fetched."))
        failed.at(61, .pulse(readBlocked: false, waitingOn: nil))
        #expect(!failed.model.didNotStart)
        let playing = play()
        playing.playToPosition(2)
        playing.at(70, .sample(EngineSample(ahead: 30, localBytes: 0, durationKnown: true)))
        #expect(!playing.model.didNotStart)
    }

    @Test func theVersionTakenAfterOneThatDidNotStartSaysSoUntilItHasSomething() {
        let play = Play(episode: episode, t0: t0, attempt: 2)
        #expect(play.model.screen.status == "That version did not start. Trying another one.")
        play.at(1, .sample(EngineSample(waitingOn: silent)))
        #expect(play.model.screen.phase == .startGate)
        #expect(play.model.screen.status == "That version did not start. Trying another one.")
        play.at(2, .sample(EngineSample(ahead: 2.4, localBytes: 3_000_000, sizeBytes: 1_800_000_000, durationKnown: true)))
        #expect(play.model.screen.status == "Loading…")
        // And if this one has nothing either, the same words as for any.
        let second = Play(episode: episode, t0: t0, attempt: 2)
        second.at(60, .pulse(readBlocked: false, waitingOn: silent))
        #expect(second.model.didNotStart)
        #expect(second.model.screen.status == "This version is not starting. Press Menu to go back and choose another.")
    }

    // MARK: a start that takes long, and the connection's numbers

    @Test func aStartSaysHowLongItHasToGoOnceThereIsARateToGoBy() {
        let play = play()
        play.at(0.8, .firstFrame)
        for second in stride(from: 1.0, through: 10, by: 1) {
            play.at(second, .sample(EngineSample(ahead: second / 2, localBytes: Int64(second) * 500_000, sizeBytes: 1_815_664_880,
                                                 bytesPerSecond: 500_000, durationKnown: true, connections: 3)))
            // Not before five seconds of it have been seen.
            if second < 6 { #expect(play.model.screen.status == "Loading…") }
        }
        // 5 of 20 s there, half a second of video a second: 30 s to go.
        #expect(play.model.screen.status == "Starting in about 30 seconds")
        #expect(abs((play.model.screen.loading ?? 0) - 0.25) < 0.001)
        // What it waits on comes before a guess.
        play.at(11, .sample(EngineSample(ahead: 5.5, localBytes: 5_500_000, sizeBytes: 1_815_664_880, waitingOn: "the sources",
                                         durationKnown: true, connections: 3)))
        #expect(play.model.screen.status == "The server is still fetching this from its sources.")
    }

    @Test func aPlayInRomanianSaysItsSentencesInRomanianAndItsLogInEnglish() {
        let play = Play(episode: episode, t0: t0, phrases: .romanian)
        #expect(play.model.screen.status == "Se aduce de pe server…")
        play.at(0.8, .firstFrame)
        for second in stride(from: 1.0, through: 10, by: 1) {
            play.at(second, .sample(EngineSample(ahead: second / 2, localBytes: Int64(second) * 500_000, sizeBytes: 1_815_664_880,
                                                 bytesPerSecond: 500_000, durationKnown: true, connections: 3)))
        }
        #expect(play.model.screen.status == "Începe în aproximativ 30 de secunde")
        #expect(play.model.screen.connection.map(\.label).prefix(2) == ["Versiune", "Viteză"])
        play.at(11, .sample(EngineSample(ahead: 5.5, localBytes: 5_500_000, sizeBytes: 1_815_664_880, waitingOn: "the sources",
                                         durationKnown: true, connections: 3)))
        #expect(play.model.screen.status == "Serverul încă aduce acest fișier de la sursele lui.")
        play.at(13, .sample(EngineSample(ahead: 5.5, localBytes: 5_500_000, sizeBytes: 1_815_664_880, waitingOn: "the sources",
                                         durationKnown: true, connections: 3)))
        #expect(play.model.screen.patience == "Durează mai mult decât de obicei.")
        // What failed is said in Romanian; the engine's own sentence stays as the small print and in the log.
        play.at(14, .failed("The download failed: the server answered HTTP 404."))
        #expect(play.model.screen.status == "Serverul nu mai are această versiune. Încearcă alta.")
        #expect(play.model.screen.detail == "The download failed: the server answered HTTP 404.")
        play.model.close()
        #expect(play.log.lines.last?.contains("FAILED: The download failed: the server answered HTTP 404.") == true)
        let romanian = CharacterSet(charactersIn: "ăâîșțĂÂÎȘȚ")
        #expect(play.log.lines.allSatisfy { $0.rangeOfCharacter(from: romanian) == nil })
    }

    @Test func aStartThatTakesLongerThanOneDoesSaysSoKindly() {
        let play = play()
        play.at(0.8, .firstFrame)
        play.at(11, .sample(EngineSample(ahead: 4, localBytes: 4_000_000, sizeBytes: 1_815_664_880, durationKnown: true)))
        #expect(play.model.screen.patience == nil)
        play.at(12, .sample(EngineSample(ahead: 4.4, localBytes: 4_400_000, sizeBytes: 1_815_664_880, durationKnown: true)))
        #expect(play.model.screen.patience == "This is taking longer than usual.")
        // Once it plays there is nothing to be patient about.
        play.at(40, .sample(EngineSample(ahead: 20.2, localBytes: 20_000_000, sizeBytes: 1_815_664_880, durationKnown: true)))
        #expect(play.model.screen.patience == nil)
        // A version that will not come says that instead.
        let dead = Play(episode: episode, t0: t0)
        dead.at(30, .sample(EngineSample(waitingOn: silent)))
        #expect(dead.model.screen.patience == "This is taking longer than usual.")
        dead.at(60, .sample(EngineSample(waitingOn: silent)))
        #expect(dead.model.didNotStart && dead.model.screen.patience == nil)
    }

    @Test func theConnectionsNumbersAreApartFromTheWordsAndHoldNoAddress() {
        let play = play()
        #expect(play.model.screen.connection.map(\.label) == ["Version"])
        play.at(0.8, .firstFrame)
        play.at(3, .sample(EngineSample(ahead: 6.2, localBytes: 47_000_000, sizeBytes: 1_815_664_880, bytesPerSecond: 2_275_000,
                                        waitingOn: "the sources", durationKnown: true, connections: 3, hangs: 1, answeredInMs: 118)))
        let screen = play.model.screen
        #expect(screen.connection.map { "\($0.label): \($0.value)" } == [
            "Version: 1080p · Friends.S10.1080p", "Speed: 18.2 Mb/s", "Server answered in: 118 ms", "Ahead: 6 of 20 s",
            "On this Apple TV: 47 MB of 1.8 GB", "Connections: 3, 1 hung", "Waiting on: the sources",
        ])
        // The sentence the household reads has none of it.
        #expect(screen.status == "The server is still fetching this from its sources.")
        #expect(screen.connection.allSatisfy { !$0.value.contains("secret-token") && !$0.value.contains("http") })
    }

    // MARK: playing

    @Test func aFilePlayingSaysNothing() {
        let play = play()
        play.playToPosition(5)
        #expect(play.model.screen.phase == .playing)
        #expect(play.model.screen.status == nil)
        #expect(play.model.screen.stalls == 0)
        #expect(play.log.lines.contains("play: playing after 8.0 s with 20.7 s ahead"))
    }

    @Test func aStallIsCountedAndTheScreenSaysWhatItWaitsOn() {
        let play = play()
        play.playToPosition(5)
        play.at(13.2, .pulse(readBlocked: true, waitingOn: "the link"))
        #expect(play.model.screen.phase == .playing)
        play.at(13.6, .pulse(readBlocked: true, waitingOn: "the link"))
        #expect(play.model.screen.phase == .stalled)
        #expect(play.model.screen.status == "The connection dropped. Waiting for it to come back.")
        #expect(play.model.screen.connection.contains(ConnectionFact("Waiting on", "the link")))
        #expect(play.model.screen.stalls == 1)
        play.at(20, .position(5.04))
        #expect(play.model.screen.phase == .playing)
        #expect(play.model.screen.status == nil)
        #expect(abs(play.model.screen.stallSeconds - 7) < 0.01)
        #expect(play.log.lines.contains { $0.hasPrefix("play: STALL #1: position frozen at 5.0 s") && $0.hasSuffix("waiting on the link") })
        #expect(play.log.lines.contains("play: stall over after 7.0 s (position advanced; waiting for data)"))
    }

    @Test func aStallNobodyCanExplainIsSaidAsSuch() {
        let play = play()
        play.playToPosition(5)
        play.at(13.6, .pulse(readBlocked: false, waitingOn: nil))
        #expect(play.model.screen.phase == .stalled)
        #expect(play.model.screen.status == "The picture froze, though no data is missing.")
    }

    @Test func thePlayPauseButtonMovesTheEnginesSwitchAndThePauseIsNotAStall() {
        let play = play()
        play.playToPosition(5)
        play.move(to: 14)
        play.model.togglePause()
        #expect(play.pauses == [false, true])
        play.at(14.1, .paused(true))
        #expect(play.model.screen.phase == .paused)
        #expect(play.host.updates.last?.holding == false)
        play.at(60, .pulse(readBlocked: false, waitingOn: nil))
        #expect(play.model.screen.stalls == 0)
        play.move(to: 61)
        play.model.togglePause()
        #expect(play.pauses == [false, true, false])
    }

    @Test func theSamePressDeliveredTwiceTogglesOnce() {
        let play = play()
        play.playToPosition(5)
        play.move(to: 14)
        play.model.togglePause()
        play.move(to: 14.1)
        play.host.send(.command(.toggle))
        #expect(play.pauses == [false, true])
        #expect(play.log.lines.contains { $0.contains("ignored") })
    }

    @Test func aPauseTheSystemSentIsLoggedAsTheSystems() {
        let play = play()
        play.playToPosition(5)
        play.move(to: 30)
        play.host.send(.command(.pause))
        #expect(play.pauses == [false, true])
        #expect(play.log.lines.contains("play: system command: pause"))
    }

    @Test func aSeekIsAnOrderAndTheWaitAfterItIsNotAStall() {
        let play = play()
        play.playToPosition(5)
        play.move(to: 14)
        play.model.seek(by: 60)
        #expect(play.engine.orders.contains(.seek(by: 60)))
        play.at(14.1, .position(65))
        play.at(14.2, .seekLanded)
        play.at(15, .pulse(readBlocked: true, waitingOn: nil))
        #expect(play.model.screen.phase == .seeking)
        #expect(play.model.screen.status == "Loading…")
        #expect(play.model.screen.stalls == 0)
    }

    // MARK: the intro

    private let chapters = [Chapter(start: 0, name: "Part 01"), Chapter(start: 3, name: "Intro"),
                            Chapter(start: 91, name: "Part 02"), Chapter(start: 1326, name: "Credits")]

    @Test func whileTheFilesIntroPlaysOnePressGoesPastIt() {
        let play = play()
        play.at(0.5, .chapters(chapters))
        #expect(play.log.lines.contains("play: chapters: 4 (Part 01, Intro, Part 02, Credits); the intro is 0:03 to 1:31"))
        // Not before the picture moves, and not before the intro.
        #expect(play.model.screen.skip == nil)
        play.playToPosition(2)
        #expect(play.model.screen.skip == nil)
        play.at(11, .position(3.04))
        #expect(play.model.screen.skip == "Skip intro")
        #expect(play.log.lines.contains("play: skip intro offered at 0:03"))
        // On a pause it is still offered.
        play.at(12, .paused(true))
        #expect(play.model.screen.phase == .paused && play.model.screen.skip == "Skip intro")
        play.at(13, .paused(false))

        play.move(to: 14)
        play.model.skipIntro()
        #expect(play.engine.orders.last == .seekTo(91))
        #expect(play.log.lines.contains("play: remote: skip intro, from 0:03 to 1:31"))
        // The offer goes with the press: a second one orders nothing.
        #expect(play.model.screen.skip == nil)
        play.model.skipIntro()
        #expect(play.engine.orders.filter { $0 == .seekTo(91) }.count == 1)
        // The wait for the picture there is a seek's, not a stall; the bar stays down.
        play.at(14.1, .position(91))
        play.at(14.2, .seekLanded)
        play.at(15, .pulse(readBlocked: true, waitingOn: nil))
        #expect(play.model.screen.phase == .seeking)
        #expect(play.model.screen.stalls == 0)
        #expect(!play.model.screen.showsBar)
        #expect(play.model.screen.skip == nil)
    }

    @Test func theOfferEndsWithTheIntroAndComesBackWithIt() {
        let play = play()
        play.at(0.5, .chapters(chapters))
        play.playToPosition(4)
        #expect(play.model.screen.skip == "Skip intro")
        // Watched to its end: the offer goes two seconds before it.
        play.at(20, .position(89.5))
        #expect(play.model.screen.skip == nil)
        play.model.skipIntro()
        #expect(!play.engine.orders.contains(.seekTo(91)))
        // Back into it by the remote: it is offered again.
        play.at(30, .position(40))
        #expect(play.model.screen.skip == "Skip intro")
        // Not under the panel of the sound and the subtitles.
        play.at(31, .tracks([MediaTrack(kind: .audio, id: 1, language: "eng", codec: "ac3", channels: 6, isOn: true)]))
        play.model.openTracks()
        #expect(play.model.screen.skip == nil)
        play.model.closeTracks()
        #expect(play.model.screen.skip == "Skip intro")
    }

    @Test func aFileThatNamesNoIntroOffersNothing() {
        let play = play()
        play.at(0.5, .chapters([]))
        #expect(play.log.lines.contains("play: chapters: none in this file, so no intro to skip"))
        play.playToPosition(5)
        #expect(play.model.screen.skip == nil)
        play.model.skipIntro()
        #expect(!play.engine.orders.contains { if case .seekTo = $0 { return true } else { return false } })

        let film = self.play()
        film.at(0.5, .chapters([Chapter(start: 0, name: "Chapter 01"), Chapter(start: 585, name: "Chapter 02")]))
        #expect(film.log.lines.contains("play: chapters: 2, none of them called an intro"))
        film.playToPosition(5)
        #expect(film.model.screen.skip == nil)
    }

    @Test func leavingTheAppIsNotAStall() {
        let play = play()
        play.playToPosition(5)
        play.move(to: 13.1)
        play.host.send(.active(false))
        play.at(20, .pulse(readBlocked: true, waitingOn: nil))
        #expect(play.model.screen.stalls == 0)
        #expect(play.model.screen.phase == .playing)
    }

    // MARK: the app left for the Apple TV's home screen

    @Test func aPlayIsPausedWhenTheAppIsLeftAndStandsPausedWhenItIsBack() {
        let play = play()
        play.at(0, .duration(1682))
        play.playToPosition(40)
        play.at(48.1, .position(40.1))
        // The bar was up with the focus on its line.
        play.move(to: 49)
        play.model.move(.up)
        play.model.move(.up)
        #expect(play.model.screen.barFocus == .line)
        play.move(to: 50)
        play.host.send(.active(false))
        play.host.send(.inFront(false))
        #expect(play.pauses == [false, true])
        #expect(play.log.lines.contains("play: system: the app entered the background"))
        #expect(play.log.lines.contains("play: the app is left at 0:40: the play is paused there, until somebody is back and presses play"))
        // Its place is kept at once: the app may never run again.
        #expect(play.resume.position(of: episode) == 40.1)
        play.at(50.1, .paused(true))
        // Half an hour on the Apple TV's home screen.
        play.move(to: 1850)
        play.host.send(.inFront(true))
        // The system took the picture's decoder from the app it sent
        // away: the engine makes it anew once the app is active.
        #expect(!play.engine.orders.contains(.renewPicture))
        play.host.send(.active(true))
        #expect(play.engine.orders.last == .renewPicture)
        #expect(play.pauses == [false, true], "nothing starts it but a press")
        #expect(play.model.screen.phase == .paused)
        #expect(play.model.screen.showsBar)
        #expect(play.model.screen.barFocus == .control(.playPause))
        #expect(play.model.screen.stalls == 0)
        #expect(play.log.lines.contains("play: the app is in front again: the play stands paused at 0:40, where it was left"))
        // The press that is under the focus plays on.
        play.model.press(.playPause)
        #expect(play.pauses == [false, true, false])
    }

    @Test func aPauseOfSomebodysOwnIsNotTouchedByLeaving() {
        let play = play()
        play.at(0, .duration(1682))
        play.playToPosition(40)
        play.move(to: 50)
        play.model.togglePause()
        play.at(50.1, .paused(true))
        play.host.send(.inFront(false))
        #expect(play.pauses == [false, true])
        #expect(play.log.lines.contains("play: the app is left: nothing to pause (the play was paused already)"))
        play.move(to: 600)
        play.host.send(.inFront(true))
        #expect(play.pauses == [false, true])
        #expect(!play.log.lines.contains { $0.contains("the app is in front again") })
        // Its picture's decoder went with the app all the same.
        play.host.send(.active(true))
        #expect(play.engine.orders.filter { $0 == .renewPicture }.count == 1)
        play.host.send(.active(false))
        play.host.send(.active(true))
        #expect(play.engine.orders.filter { $0 == .renewPicture }.count == 1)
        #expect(play.model.screen.phase == .paused)
    }

    @Test func anOverlayOfTheSystemsOverTheAppPausesNothing() {
        let play = play()
        play.playToPosition(5)
        play.move(to: 14)
        // The Control Centre, Siri: inactive, and still in front.
        play.host.send(.active(false))
        play.host.send(.active(true))
        #expect(play.pauses == [false])
        #expect(!play.engine.orders.contains(.renewPicture))
    }

    @Test func leftBeforeThePictureCameNothingIsSetPlayingUntilTheAppIsBack() {
        // The start gets ready while the app still runs, behind the
        // Apple TV's home screen.
        let play = play()
        play.at(0.8, .firstFrame)
        play.at(1, .sample(EngineSample(ahead: 2, sizeBytes: 1_000, durationKnown: true)))
        play.host.send(.inFront(false))
        #expect(play.log.lines.contains("play: the app is left before the picture came: nothing is set playing until the app is in front again"))
        play.at(3, .sample(EngineSample(ahead: 20.7, sizeBytes: 1_000, durationKnown: true)))
        #expect(play.pauses.isEmpty, "the start is ready, and nothing was set playing")
        play.move(to: 300)
        play.host.send(.inFront(true))
        #expect(play.log.lines.contains("play: the app is in front again: the start goes on"))
        #expect(play.pauses == [false])

        // The app is back before the start is ready: it opens as ever.
        let other = self.play()
        other.at(0.8, .firstFrame)
        other.at(1, .sample(EngineSample(ahead: 2, sizeBytes: 1_000, durationKnown: true)))
        other.host.send(.inFront(false))
        other.move(to: 300)
        other.host.send(.inFront(true))
        #expect(other.pauses.isEmpty)
        other.at(301, .sample(EngineSample(ahead: 20.7, sizeBytes: 1_000, durationKnown: true)))
        #expect(other.pauses == [false])
        #expect(other.model.screen.status?.contains("paused") != true)
    }

    @Test func aPauseOfSomebodysOwnAtTheStartOutlivesLeaving() {
        let play = play()
        play.at(0.8, .firstFrame)
        play.at(1, .sample(EngineSample(ahead: 2, sizeBytes: 1_000, durationKnown: true)))
        play.move(to: 2)
        play.model.togglePause()
        play.host.send(.inFront(false))
        play.move(to: 300)
        play.host.send(.inFront(true))
        play.at(301, .sample(EngineSample(ahead: 20.7, sizeBytes: 1_000, durationKnown: true)))
        #expect(play.pauses.isEmpty)
        #expect(play.host.updates.last?.holding == false)
    }

    @Test func theSecondsAtTheEndAreNotCountedWhileTheAppIsAway() async {
        let play = seriesPlay()
        play.at(0, .duration(100))
        play.playToPosition(99)
        await play.model.lookingAhead?.value
        play.at(110, .endOfFile(true))
        play.at(111, .sample(EngineSample(complete: true, durationKnown: true)))
        #expect(play.model.screen.next?.startsIn == PlayerModel.nextStartsAfter - 1)
        play.host.send(.inFront(false))
        #expect(play.log.lines.contains("play: the app is left: nothing to pause (the file was at its end)"))
        for second in 2...12 {
            play.at(110 + Double(second), .sample(EngineSample(complete: true, durationKnown: true)))
        }
        #expect(play.model.handOver == nil, "the next episode does not start where nobody sees it")
        #expect(play.model.screen.next?.startsIn == PlayerModel.nextStartsAfter - 1)
        // Back: the seconds go on from where they stood.
        play.host.send(.inFront(true))
        for second in 13..<(13 + PlayerModel.nextStartsAfter - 1) {
            play.at(110 + Double(second), .sample(EngineSample(complete: true, durationKnown: true)))
        }
        #expect(play.model.handOver?.heading == "Friends · S10 · E2")
    }

    @Test func theSecondsInTheCreditsAreNotCountedWhileTheAppIsAway() async {
        let play = await playInTheCredits()
        aSecond(play, at: 62)
        #expect(play.model.screen.next?.startsIn == PlayerModel.nextStartsInCreditsAfter - 1)
        play.host.send(.inFront(false))
        #expect(play.pauses == [false, true])
        // The app runs on for a moment before it is frozen, and the
        // engine has not said its pause yet.
        for second in 63...70 { aSecond(play, at: Double(second)) }
        #expect(play.model.handOver == nil)
    }

    // MARK: the end, a failure

    @Test func theEndOfTheFileClosesTheScreenAndForgetsThePosition() {
        let play = play(resumeAt: nil)
        play.at(0, .duration(100))
        play.playToPosition(99)
        play.at(110, .endOfFile(true))
        #expect(play.model.screen.phase == .ended)
        #expect(play.model.isOver)
        #expect(play.host.updates.last?.holding == false)
        play.model.close()
        #expect(play.resume.position(of: episode) == nil)
        #expect(play.resume.entry(of: episode)?.watched == true)
    }

    @Test func aFailureIsShownInItsWords() {
        let play = play()
        play.at(0.7, .failed("download: the server answered HTTP 410: this file cannot be fetched"))
        #expect(play.model.screen.phase == .failed)
        #expect(play.model.screen.status == "The server no longer has this version. Try another one.")
        #expect(play.model.screen.detail?.hasSuffix("the server answered HTTP 410: this file cannot be fetched") == true)
        #expect(play.host.updates.last?.holding == false)
    }

    /// The player stops short of the file's end, as it does it: its own pause first.
    private func endShort(_ play: Play, at wall: Double) {
        play.at(wall, .paused(true))
        play.at(wall, .endOfFile(true))
    }

    @Test func anEndShortOfTheFileIsOpenedAgainThereAndThePlayGoesOn() {
        let play = play()
        play.at(0, .duration(1682))
        play.playToPosition(5)
        play.at(20, .position(300))
        endShort(play, at: 21)
        // Not the end, and not a failure: the file is opened where it stopped, and plays.
        // (the bar that the engine's own pause brought up for that instant goes with it)
        #expect(play.engine.orders.suffix(3) == [.seekTo(300), .setPaused(false), .liftSubtitles(false)])
        #expect(play.model.screen.phase == .seeking)
        #expect(play.model.screen.status == "Loading…")
        #expect(!play.model.screen.showsBar, "the engine's own pause leaves no bar up")
        #expect(!play.model.isOver && play.model.handOver == nil)
        #expect(play.log.lines.contains("play: the player ended the stream at 5:00 of 28:02, short of the file's end: the file is opened again there (1 of 2 within a minute)"))
        // The end's own position (the file's length) comes after it, as the player sends it: not the picture.
        play.at(21.1, .position(1682))
        #expect(play.model.screen.phase == .seeking)
        // The picture comes back and moves on.
        play.at(21.2, .endOfFile(false))
        play.at(21.2, .paused(false))
        play.at(21.4, .seekLanded)
        #expect(play.model.screen.phase == .seeking, "until the picture moves there")
        play.at(21.5, .position(300.1))
        play.at(22.2, .position(300.8))
        #expect(play.model.screen.phase == .playing)
        #expect(play.model.screen.stalls == 0, "the wait was a seek's, not a stall")
        #expect(play.log.lines.contains("play: the file plays on from 5:00"))
        #expect(!play.log.lines.contains("play: the file plays on from 28:02"))
        #expect(play.host.updates.last?.holding == true)
    }

    @Test func aFileThatStopsThereEveryTimeIsAFailureAfterTwoTries() {
        let play = play()
        play.at(0, .duration(1682))
        play.playToPosition(5)
        play.at(20, .position(300))
        endShort(play, at: 21)
        play.at(21.3, .endOfFile(false))
        endShort(play, at: 21.6)
        #expect(play.model.screen.phase == .seeking)
        play.at(21.9, .endOfFile(false))
        endShort(play, at: 22.2)
        #expect(play.engine.orders.filter { $0 == .seekTo(300) }.count == 2)
        #expect(play.model.screen.phase == .failed)
        #expect(play.model.screen.status == "This version stops before its end. Try another one.")
        #expect(play.model.screen.detail == "The player gave up on the stream at 5:00 of 28:02, and again after the file was opened there 2 times.")
        #expect(!play.model.isOver)
    }

    @Test func twoTriesAreForAMinuteAndAnEndMuchLaterIsOpenedAgainToo() {
        let play = play()
        play.at(0, .duration(1682))
        play.playToPosition(5)
        for (wall, position) in [(20.0, 300.0), (40.0, 320.0), (105.0, 380.0)] {
            play.at(wall, .position(position))
            endShort(play, at: wall + 1)
            play.at(wall + 1.2, .endOfFile(false))
            play.at(wall + 1.2, .paused(false))
            play.at(wall + 1.5, .seekLanded)
            play.at(wall + 2, .position(position + 1))
            #expect(play.model.screen.phase == .playing, "after the end at \(position) s")
        }
        #expect(play.engine.orders.contains(.seekTo(380)), "the third, more than a minute after the first")
    }

    @Test func aFileOpenedAgainThatShowsNothingIsAFailure() {
        let play = play()
        play.at(0, .duration(1682))
        play.playToPosition(5)
        play.at(20, .position(300))
        endShort(play, at: 21)
        play.at(50, .pulse(readBlocked: false, waitingOn: nil))
        #expect(play.model.screen.phase == .seeking)
        play.at(51.5, .pulse(readBlocked: false, waitingOn: nil))
        #expect(play.model.screen.phase == .failed)
        #expect(play.model.screen.detail == "The player gave up on the stream at 5:00 of 28:02, and showed nothing in 30 s after the file was opened again there.")
    }

    @Test func aPauseSomebodyAskedForIsKeptWhenTheFileIsOpenedAgain() {
        let play = play()
        play.at(0, .duration(1682))
        play.playToPosition(5)
        play.at(20, .position(300))
        play.move(to: 21)
        play.model.togglePause()
        play.at(21.1, .paused(true))
        play.at(25, .endOfFile(true))
        #expect(play.engine.orders.suffix(2) == [.seekTo(300), .setPaused(true)])
        // A paused picture does not move on: its first frame there is the sign.
        play.at(25.2, .endOfFile(false))
        play.at(25.4, .seekLanded)
        #expect(play.model.screen.phase == .paused)
    }

    @Test func theFilesRealEndIsStillTheEnd() {
        let play = play()
        play.at(0, .duration(100))
        play.playToPosition(5)
        play.at(20, .position(98))
        endShort(play, at: 21)
        #expect(play.model.screen.phase == .ended)
        #expect(!play.engine.orders.contains(.seekTo(98)))
    }

    // MARK: resume

    @Test func aPlayResumesWhereTheLastOneStopped() {
        let play = play(resumeAt: 600)
        guard case .start(_, let position)? = play.engine.orders.last else {
            Issue.record("the engine was not started")
            return
        }
        #expect(position == 600)
        #expect(play.log.lines.contains("play: resuming at 10:00"))
    }

    @Test func closingKeepsThePositionAndStopsEverything() {
        let play = play()
        play.at(0, .duration(1682))
        play.playToPosition(40)
        play.move(to: 50)
        play.model.close()
        #expect(abs((play.resume.position(of: episode) ?? 0) - 40) < 0.05)
        // Left in the middle: its file stays, for when it is taken up again.
        #expect(play.engine.orders.last == .stopKeepingFile)
        #expect(play.host.ended)
        play.model.close()
        #expect(play.engine.orders.filter { $0 == .stopKeepingFile || $0 == .stop }.count == 1)
    }

    // MARK: the file of a play that was left

    @Test func aPlayLeftInTheMiddleKeepsItsFileAndSaysHowMuchOfIt() {
        let play = play()
        play.at(0, .duration(1682))
        play.playToPosition(40)
        play.move(to: 50)
        play.model.close()
        #expect(play.engine.orders.last == .stopKeepingFile)
        #expect(play.log.lines.contains(
            "play: left before the end: this file stays on this device, for when it is taken up again (38 of 1732 MiB)"))
        #expect(play.log.lines.last?.contains("file kept: 38 of 1732 MiB") == true)
    }

    @Test func aWholeFileLeftInTheMiddleIsKeptWhole() {
        let play = play()
        play.at(0, .duration(1682))
        play.playToPosition(40)
        play.at(50, whole())
        play.move(to: 52)
        play.model.close()
        #expect(play.engine.orders.last == .stopKeepingFile)
        #expect(play.log.lines.last?.contains("file kept: whole (1732 MiB)") == true)
    }

    @Test func aPlayLeftInItsFirstSecondsKeepsItsFileThoughItKeepsNoPlace() {
        // Ten seconds in: nothing is kept of where it was (a look, not a watch); the bytes are here all the same.
        let play = play()
        play.at(0, .duration(1682))
        play.playToPosition(10)
        play.move(to: 20)
        play.model.close()
        #expect(play.resume.position(of: episode) == nil)
        #expect(play.engine.orders.last == .stopKeepingFile)
    }

    @Test func aPlayLeftAtItsEndDoesNotKeepItsFile() {
        let play = play()
        play.at(0, .duration(100))
        play.playToPosition(99)
        play.move(to: 110)
        play.model.close()
        #expect(play.engine.orders.last == .stop)
        #expect(play.log.lines.allSatisfy { !$0.contains("this file stays") && !$0.contains("file kept") })
    }

    @Test func aPlayThatFailedDoesNotKeepItsFile() {
        let play = play()
        play.at(0, .duration(1682))
        play.playToPosition(40)
        play.at(50, .failed("The download failed: the server answered HTTP 404."))
        play.move(to: 55)
        play.model.close()
        #expect(play.engine.orders.last == .stop)
    }

    @Test func aPlayThatGotNothingHasNoFileToKeep() {
        let play = play()
        play.at(3, .sample(EngineSample(ahead: nil, localBytes: 0, sizeBytes: nil, waitingOn: "the server", connections: 1)))
        play.move(to: 5)
        play.model.close()
        #expect(play.engine.orders.last == .stop)
    }

    @Test func aPlayThatNeverStartedLeavesTheKeptPositionAlone() {
        let play = play(resumeAt: 600)
        play.at(0.7, .failed("download: the server answered HTTP 404: this file cannot be fetched"))
        play.model.close()
        #expect(play.resume.position(of: episode) == 600)
    }

    @Test func thePositionIsKeptAsThePlayGoes() {
        let play = play()
        play.at(0, .duration(1682))
        play.playToPosition(40)
        for second in 1...PlayerModel.logEvery {
            play.at(50 + Double(second), .sample(EngineSample(ahead: 300, sizeBytes: 1_000, durationKnown: true)))
        }
        #expect(abs((play.resume.position(of: episode) ?? 0) - 40) < 0.05)
    }

    // MARK: what was watched

    @Test func aPlayIsRememberedWithWhatItIsAndTheReleaseItCameFrom() {
        let friends = Title(id: "tt0108778", kind: .series, name: "Friends")
        let listed = Episode(seriesID: "tt0108778", season: 10, number: 1, name: "The One After Joey and Rachel Kiss")
        let play = Play(episode: episode, t0: t0, title: friends, of: listed)
        play.at(0, .duration(1682))
        play.playToPosition(40)
        play.move(to: 50)
        play.model.close()
        let kept = play.resume.entry(of: episode)
        #expect(kept?.title == friends && kept?.episode == listed)
        #expect(kept?.release == "Friends.S10.1080p" && kept?.duration == 1682 && kept?.watched == false)
        #expect(kept?.at == t0.addingTimeInterval(50))
    }

    @Test func aPlayLeftInItsFirstSecondsChangesNothingThatWasKept() {
        let play = play(resumeAt: 600)
        play.at(0, .duration(1682))
        play.at(0.8, .firstFrame)
        play.at(0.8, .position(600))
        play.at(8, .sample(EngineSample(ahead: 21, sizeBytes: 1_000, durationKnown: true)))
        play.at(8, .paused(false))
        play.at(8.04, .position(600.04))
        play.move(to: 9)
        play.model.seek(by: -595)
        play.at(9.1, .position(5))
        play.at(9.2, .seekLanded)
        play.at(11, .position(7))
        play.model.close()
        #expect(play.resume.position(of: episode) == 600)
    }

    // MARK: the sound and the subtitles

    private let english = MediaTrack(kind: .audio, id: 1, language: "eng", codec: "ac3", channels: 6, isOn: true)

    private func subtitle(_ id: Int, _ language: String, on: Bool = false) -> MediaTrack {
        MediaTrack(kind: .subtitles, id: id, language: language, codec: "subrip", isOn: on)
    }

    private var selects: (Play) -> [FakePlaybackEngine.Order] {
        { play in play.engine.orders.filter { if case .select = $0 { return true } else { return false } } }
    }

    @Test func theFilesTracksAreListedInWordsWithTheHouseholdsLanguagesFirst() {
        let play = play()
        #expect(play.model.screen.tracks == nil)
        play.at(0.5, .tracks([english, subtitle(1, "bul"), subtitle(2, "rum"), subtitle(3, "ger"), subtitle(4, "eng", on: true)]))
        let menu = play.model.screen.tracks
        // "Off", English, Romanian, a line, then the rest as the file has them.
        #expect(menu?.subtitles.map(\.label) == ["Off", "English", "Romanian", "Bulgarian", "German"])
        #expect(menu?.subtitles.map(\.track) == [nil, 4, 2, 1, 3])
        #expect(menu?.subtitlesLineAfter == 3)
        #expect(menu?.subtitles.map(\.isOn) == [false, true, false, false, false])
        #expect(menu?.audio.map(\.label) == ["English"] && menu?.audio.first?.detail == "5.1 · ac3")
        #expect(menu?.summary == "English subtitles · English audio")
        // What the file already shows is not ordered again.
        #expect(selects(play).isEmpty)
        #expect(play.log.lines.contains("play: tracks: 1 audio: #1 en ac3 5.1 (on) · 4 subtitles: #1 bg, #2 ro, #3 de, #4 en (on)"))
        // No line where there is nothing to part: only the household's, or none of them.
        let ours = self.play()
        ours.at(0.5, .tracks([english, subtitle(1, "eng", on: true), subtitle(2, "rum")]))
        #expect(ours.model.screen.tracks?.subtitlesLineAfter == nil)
        let others = self.play()
        others.at(0.5, .tracks([english, subtitle(1, "bul"), subtitle(2, "ger")]))
        #expect(others.model.screen.tracks?.subtitlesLineAfter == nil)
        #expect(others.model.screen.tracks?.subtitles.map(\.label) == ["Off", "Bulgarian", "German"])
    }

    @Test func whereNothingWasChosenEnglishSubtitlesAreOnAndNothingIsKept() {
        let play = play()
        play.at(0.5, .tracks([english, subtitle(1, "rum"), subtitle(2, "eng")]))
        #expect(selects(play) == [.select(.subtitles, track: 2)])
        #expect(play.log.lines.contains("play: nothing was chosen for tt0108778: subtitles #2 English, what this profile reads"))
        // It is what stands, not what anybody chose: nothing is kept.
        #expect(play.choices.choice(for: "tt0108778") == nil)
        // Asked once per file.
        play.at(0.7, .tracks([english, subtitle(1, "rum"), subtitle(2, "eng", on: true)]))
        #expect(selects(play).count == 1)
        // A file without English plays as it is, also where it has Romanian.
        let romanian = self.play()
        romanian.at(0.5, .tracks([english, subtitle(1, "rum")]))
        #expect(selects(romanian).isEmpty)
    }

    @Test func aProfileThatReadsRomanianGetsRomanianWhereNothingWasChosenAndItLeadsThePanel() {
        let play = Play(episode: episode, t0: t0, reads: .language("ro"))
        play.at(0.5, .tracks([english, subtitle(1, "bul"), subtitle(2, "eng", on: true), subtitle(3, "rum")]))
        #expect(selects(play) == [.select(.subtitles, track: 3)])
        #expect(play.log.lines.contains("play: nothing was chosen for tt0108778: subtitles #3 Romanian, what this profile reads"))
        #expect(play.choices.choice(for: "tt0108778") == nil)
        // Its own language first, then the household's other one, a line, the rest.
        #expect(play.model.screen.tracks?.subtitles.map(\.label) == ["Off", "Romanian", "English", "Bulgarian"])
        #expect(play.model.screen.tracks?.subtitlesLineAfter == 3)
        #expect(!play.log.lines.contains { $0.contains("none in") })
    }

    @Test func aFileWithoutTheProfilesLanguagePlaysAsItIsAndTheLogCountsIt() {
        let play = Play(episode: episode, t0: t0, reads: .language("ro"))
        play.at(0.5, .tracks([english, subtitle(1, "eng", on: true), subtitle(2, "ger")]))
        // Not the household's other language in its place: the file as it is.
        #expect(selects(play).isEmpty)
        #expect(play.log.lines.filter { $0 == "play: subtitles: none in Romanian in this file, which this profile reads" }.count == 1)
        // Said once a file, not at every change of track.
        play.at(0.7, .tracks([english, subtitle(1, "eng"), subtitle(2, "ger", on: true)]))
        #expect(play.log.lines.filter { $0.contains("none in Romanian") }.count == 1)
    }

    @Test func aProfileThatReadsNoneHasTheFilesOwnTurnedOffAndNothingCounted() {
        let play = Play(episode: episode, t0: t0, reads: .off)
        play.at(0.5, .tracks([english, subtitle(1, "eng", on: true), subtitle(2, "rum")]))
        #expect(selects(play) == [.select(.subtitles, track: nil)])
        #expect(play.log.lines.contains("play: nothing was chosen for tt0108778: subtitles off, what this profile reads"))
        #expect(play.choices.choice(for: "tt0108778") == nil)
        #expect(!play.log.lines.contains { $0.contains("none in") })
        // Nothing on, nothing to order.
        let quiet = Play(episode: episode, t0: t0, reads: .off)
        quiet.at(0.5, .tracks([english, subtitle(1, "eng"), subtitle(2, "rum")]))
        #expect(selects(quiet).isEmpty)
        // The household's order in the panel, as nobody's language leads.
        #expect(quiet.model.screen.tracks?.subtitles.map(\.label) == ["Off", "English", "Romanian"])
    }

    @Test func whatWasChosenForTheSeriesComesBeforeWhatTheProfileReads() {
        let choices = MemoryTrackChoices()
        choices.keep(TrackChoice(subtitles: .track(TrackWish(language: "en"))), for: "tt0108778")
        let play = Play(episode: episode, t0: t0, choices: choices, reads: .language("ro"))
        play.at(0.5, .tracks([english, subtitle(1, "eng"), subtitle(2, "rum")]))
        #expect(selects(play) == [.select(.subtitles, track: 1)])
        #expect(play.log.lines.contains("play: kept choice: subtitles #1 English"))
        // And "Off" kept for it stays off for a profile that reads English.
        let off = MemoryTrackChoices()
        off.keep(TrackChoice(subtitles: .off), for: "tt0108778")
        let silent = Play(episode: episode, t0: t0, choices: off)
        silent.at(0.5, .tracks([english, subtitle(1, "eng", on: true)]))
        #expect(selects(silent) == [.select(.subtitles, track: nil)])
    }

    @Test func aChoiceOnThePanelIsAnOrderAndIsKeptForTheSeries() {
        let play = play()
        play.at(0.5, .tracks([english, subtitle(1, "eng"), subtitle(2, "rum")]))
        play.playToPosition(3)
        play.model.openTracks()
        #expect(play.model.screen.showsTracks)
        play.model.chooseSubtitles(2)
        // English came on by itself when the file loaded; the choice is the second order.
        #expect(selects(play) == [.select(.subtitles, track: 1), .select(.subtitles, track: 2)])
        #expect(play.choices.choice(for: "tt0108778") == TrackChoice(subtitles: .track(TrackWish(language: "ro"))))
        // The picture is the answer: the panel goes.
        #expect(!play.model.screen.showsTracks)
        play.at(12, .tracks([english, subtitle(1, "eng"), subtitle(2, "rum", on: true)]))
        #expect(play.model.screen.tracks?.subtitles.map(\.isOn) == [false, false, true])
        #expect(play.model.screen.tracks?.summary == "Romanian subtitles · English audio")
        // What the engine reports of its own switch is not a new order.
        #expect(selects(play).count == 2)
        #expect(play.log.lines.contains("play: remote: subtitles #2 Romanian, kept for tt0108778"))
    }

    @Test func aWaitRightAfterAChoiceOfATrackIsATrackWaitNotAStall() {
        let play = play()
        play.at(0.5, .tracks([english, subtitle(1, "eng"), subtitle(2, "rum")]))
        play.playToPosition(3)
        play.model.openTracks()
        play.model.chooseSubtitles(2)
        // mpv reads the file again from a little before the position.
        play.at(11.3, .pulse(readBlocked: true, waitingOn: nil))
        play.at(11.6, .pulse(readBlocked: true, waitingOn: nil))
        #expect(play.model.screen.phase == .seeking)
        #expect(play.model.screen.status == "Loading…")
        play.at(11.7, .position(3.04))
        #expect(play.model.screen.phase == .playing)
        #expect(play.model.screen.stalls == 0)
        #expect(play.log.lines.contains { $0.hasPrefix("play: track wait: position frozen at 3.0 s") })
        #expect(play.log.lines.contains("play: track wait over after 0.7 s (position advanced; waiting for data)"))
        play.move(to: 12)
        play.model.close()
        #expect(play.log.lines.last?.contains("stalls 0 (0.0 s) · track waits 1 (0.7 s)") == true)
    }

    @Test func aKeptChoiceFindsItsLanguageInTheNextFileWhateverItsNumber() {
        let kept = MemoryTrackChoices(["tt0108778": TrackChoice(audio: TrackWish(language: "ro", channels: 2),
                                                                subtitles: .track(TrackWish(language: "ro")))])
        let play = Play(episode: episode, t0: t0, choices: kept)
        let dub = MediaTrack(kind: .audio, id: 2, language: "ron", codec: "aac", channels: 2)
        play.at(0.5, .tracks([english, dub, subtitle(1, "bul"), subtitle(2, "eng"), subtitle(3, "rum")]))
        #expect(selects(play) == [.select(.audio, track: 2), .select(.subtitles, track: 3)])
        #expect(play.log.lines.contains("play: kept choice: subtitles #3 Romanian"))
        // Asked once per file, not at every report.
        play.at(0.7, .tracks([english, dub, subtitle(1, "bul"), subtitle(2, "eng"), subtitle(3, "rum", on: true)]))
        #expect(selects(play).count == 2)
    }

    @Test func subtitlesChosenAwayStayAwayInAFileThatTurnsItsOwnOn() {
        let play = play()
        play.at(0.5, .tracks([english, subtitle(1, "eng", on: true)]))
        play.model.openTracks()
        play.model.chooseSubtitles(nil)
        #expect(selects(play) == [.select(.subtitles, track: nil)])
        #expect(play.choices.choice(for: "tt0108778")?.subtitles == .off)

        let next = Play(episode: .episode(seriesID: "tt0108778", season: 10, number: 2), t0: t0, choices: play.choices)
        next.at(0.5, .tracks([english, subtitle(1, "eng", on: true)]))
        #expect(selects(next) == [.select(.subtitles, track: nil)])
    }

    @Test func aFileWithoutTheChosenLanguagePlaysAsItIsAndTheChoiceIsNotLost() {
        let kept = MemoryTrackChoices(["tt0108778": TrackChoice(subtitles: .track(TrackWish(language: "ro")))])
        let play = Play(episode: episode, t0: t0, choices: kept)
        play.at(0.5, .tracks([english, subtitle(1, "eng")]))
        #expect(selects(play).isEmpty)
        #expect(kept.choice(for: "tt0108778")?.subtitles == .track(TrackWish(language: "ro")))
    }

    @Test func anotherSeriesHasAChoiceOfItsOwn() {
        let kept = MemoryTrackChoices(["tt0903747": TrackChoice(subtitles: .track(TrackWish(language: "ro")))])
        let play = Play(episode: episode, t0: t0, choices: kept)
        play.at(0.5, .tracks([english, subtitle(1, "rum")]))
        #expect(selects(play).isEmpty)
    }

    @Test func thePanelNeedsALoadedFileAndGoesAtTheEnd() {
        let play = play()
        play.model.openTracks()
        #expect(!play.model.screen.showsTracks)
        play.at(0, .duration(100))
        play.at(0.5, .tracks([english]))
        play.playToPosition(99)
        play.model.openTracks()
        #expect(play.model.screen.showsTracks)
        #expect(play.model.screen.tracks?.subtitles.isEmpty == true)
        #expect(play.model.screen.tracks?.summary == "No subtitles in this file · English audio")
        play.model.closeTracks()
        #expect(!play.model.screen.showsTracks)
        play.model.openTracks()
        play.at(110, .endOfFile(true))
        #expect(!play.model.screen.showsTracks)
        play.model.openTracks()
        #expect(!play.model.screen.showsTracks)
        // A track the file does not have is no order.
        play.model.chooseAudio(7)
        #expect(selects(play).isEmpty)
    }

    // MARK: how the subtitles look, and the bar

    private func lifts(_ play: Play) -> [Bool] {
        play.engine.orders.compactMap { if case .liftSubtitles(let lifted) = $0 { return lifted } else { return nil } }
    }

    private func draws(_ play: Play) -> [SubtitleLook] {
        play.engine.orders.compactMap { if case .draw(let look) = $0 { return look } else { return nil } }
    }

    @Test func theKeptLookIsGivenToTheEngineBeforeTheFile() {
        let large = SubtitleLook(size: .large, hasBackground: true)
        let play = Play(episode: episode, t0: t0, looks: MemorySubtitleLook(large))
        #expect(play.engine.orders.first == .draw(large))
        #expect(play.model.screen.subtitleLook == large)
    }

    @Test func aLookChosenOnThePanelIsAnOrderIsKeptAndClosesThePanel() {
        let play = play()
        play.at(0.5, .tracks([english, subtitle(1, "eng", on: true)]))
        play.playToPosition(3)
        play.model.openTracks()
        play.model.drawSubtitles(SubtitleLook(size: .large))
        #expect(draws(play) == [.standard, SubtitleLook(size: .large)])
        #expect(play.looks.look() == SubtitleLook(size: .large))
        #expect(play.model.screen.subtitleLook.size == .large)
        // The picture is the answer: under the panel nothing can be judged.
        #expect(!play.model.screen.showsTracks)
        #expect(play.log.lines.contains("play: remote: subtitles drawn large, no background"))
        // The same again is no order, and closes the panel too.
        play.model.openTracks()
        play.model.drawSubtitles(SubtitleLook(size: .large))
        #expect(draws(play).count == 2)
        #expect(!play.model.screen.showsTracks)
        play.model.drawSubtitles(SubtitleLook(size: .large, hasBackground: true))
        #expect(play.looks.look().hasBackground)
        #expect(play.log.lines.contains("play: remote: subtitles drawn large, on a dark background"))
    }

    @Test func aPressPutsTheBarUpForFiveSecondsAndTheSubtitlesClearOfIt() {
        let play = play()
        play.playToPosition(3)
        #expect(!play.model.screen.showsBar)
        #expect(lifts(play).isEmpty)
        let wall = play.clock
        play.model.select()
        #expect(play.model.screen.showsBar)
        #expect(lifts(play) == [true])
        play.at(wall + 4.9, .position(3.5))
        #expect(play.model.screen.showsBar)
        play.at(wall + 5.1, .position(3.7))
        #expect(!play.model.screen.showsBar)
        #expect(lifts(play) == [true, false])
    }

    @Test func aPauseKeepsTheBarUpUntilItPlaysAgain() {
        let play = play()
        play.playToPosition(3)
        let wall = play.clock
        play.model.togglePause()
        play.at(wall + 0.1, .paused(true))
        #expect(play.model.screen.phase == .paused && play.model.screen.showsBar)
        // Long after the press: still paused, still there.
        play.at(wall + 60, .sample(EngineSample(ahead: 300, localBytes: 400_000_000, sizeBytes: 1_815_664_880,
                                                bytesPerSecond: 2_500_000, durationKnown: true, connections: 2)))
        #expect(play.model.screen.showsBar)
        #expect(lifts(play) == [true])
        play.model.togglePause()
        play.at(wall + 60.1, .paused(false))
        // The press that plays again shows it for its five seconds.
        #expect(play.model.screen.showsBar)
        play.at(wall + 65.2, .position(3.2))
        #expect(!play.model.screen.showsBar)
        #expect(lifts(play) == [true, false])
    }

    @Test func aChoiceOfATrackTakesTheBarAwaySoTheFirstLineIsRead() {
        let play = play()
        play.at(0.5, .tracks([english, subtitle(1, "eng"), subtitle(2, "rum")]))
        play.playToPosition(3)
        play.model.showControls()
        #expect(play.model.screen.showsBar)
        play.model.openTracks()
        play.model.chooseSubtitles(2)
        #expect(!play.model.screen.showsBar)
        #expect(lifts(play) == [true, false])
    }

    /// Where the screen is touched, a tap on the picture takes the bar
    /// away again; a pause keeps its bar.
    @Test func theBarIsTakenOffAPictureThatPlaysAndStaysOnAPause() {
        let play = play()
        play.playToPosition(3)
        play.model.hideControls()
        #expect(!play.model.screen.showsBar)
        play.model.showControls()
        #expect(play.model.screen.showsBar)
        play.model.hideControls()
        #expect(!play.model.screen.showsBar && play.model.screen.phase == .playing)
        #expect(lifts(play) == [true, false])
        play.model.togglePause()
        play.at(60, .paused(true))
        #expect(play.model.screen.showsBar)
        play.model.hideControls()
        #expect(play.model.screen.showsBar)
    }

    @Test func thereIsNoBarBeforeThePictureIsThere() {
        let play = play()
        play.model.togglePause()
        #expect(!play.model.screen.showsBar)
        #expect(lifts(play).isEmpty)
        play.model.select()
        play.model.showControls()
        #expect(!play.model.screen.showsBar && play.model.screen.controls.isEmpty)
    }

    // MARK: the bar's buttons

    @Test func theCentreBringsTheBarUpWithAButtonForEverythingTheRemoteCanDo() async {
        let play = seriesPlay()
        play.at(0, .duration(1500))
        play.at(0.5, .tracks([english, subtitle(1, "eng", on: true), subtitle(2, "rum")]))
        play.playToPosition(40)
        await play.model.lookingAhead?.value
        #expect(!play.model.screen.showsBar && play.model.screen.controls.isEmpty)
        play.move(to: 50)
        play.model.select()
        #expect(play.model.screen.showsBar)
        #expect(play.model.screen.controls == [.playPause, .nextEpisode, .subtitles, .audio])
        #expect(play.model.screen.barFocus == .control(.playPause))
        #expect(play.log.lines.contains("play: remote: the bar is up"))
        #expect(lifts(play) == [true])
        // Untouched for five seconds, it goes.
        play.at(55.1, .position(41))
        #expect(!play.model.screen.showsBar && play.model.screen.controls.isEmpty)
        // A film with no subtitles has less to offer.
        let film = self.play()
        film.at(0.5, .tracks([english]))
        film.playToPosition(3)
        film.model.showControls()
        #expect(film.model.screen.controls == [.playPause, .audio])
        // Before the file's tracks are known: play/pause alone.
        let bare = self.play()
        bare.playToPosition(3)
        bare.model.showControls()
        #expect(bare.model.screen.controls == [.playPause])
    }

    @Test func aJumpOverTheBarePictureBringsNothingUpAndABarThatIsUpStaysWithItsFocus() {
        let play = play()
        play.playToPosition(30)
        // Left and right over a picture that plays: 10 s, and nothing over it.
        let wall = play.clock
        play.model.move(.right)
        #expect(play.engine.orders.contains(.seek(by: 10)))
        #expect(!play.model.screen.showsBar && play.model.screen.controls.isEmpty)
        play.at(wall + 0.1, .position(40))
        play.at(wall + 0.2, .seekLanded)
        play.model.move(.left)
        #expect(play.engine.orders.contains(.seek(by: -10)))
        #expect(!play.model.screen.showsBar)
        #expect(lifts(play).isEmpty, "the subtitles stay where they are")
        #expect(play.log.lines.contains { $0.hasPrefix("play: seek +10 s from 0:") }, "\(play.log.lines.suffix(4))")
        // The centre still brings the bar up after a jump: it was no bar's press.
        play.model.select()
        #expect(play.model.screen.showsBar && play.model.screen.barFocus == .control(.playPause))
        #expect(play.pauses == [false], "and pauses nothing")
        // Brought up by the centre, it starts on play/pause, and a jump from there leaves the focus alone
        // and keeps the bar for its five seconds more.
        let other = self.play()
        other.playToPosition(3)
        let began = other.clock
        other.model.select()
        other.move(to: began + 4)
        other.model.seek(by: -10)
        #expect(other.model.screen.barFocus == .control(.playPause))
        other.at(began + 8.9, .position(0.5))
        #expect(other.model.screen.showsBar)
        other.at(began + 9.1, .position(0.7))
        #expect(!other.model.screen.showsBar)
    }

    @Test func aJumpOverTheBarePictureIsMarkedAtItsSideForAMoment() {
        let play = play()
        play.at(0, .duration(1500))
        play.playToPosition(30)
        let wall = play.clock
        #expect(play.model.screen.jump == nil)
        // Right: "+10 s", and still no bar.
        play.model.move(.right)
        #expect(play.model.screen.jump?.text == "+10 s" && play.model.screen.jump?.isForward == true)
        #expect(!play.model.screen.showsBar)
        // It stays through the wait for the picture, and goes a moment later by itself.
        play.at(wall + 0.3, .position(40))
        play.at(wall + 0.3, .seekLanded)
        play.at(wall + 1.4, .position(41.1))
        #expect(play.model.screen.jump?.text == "+10 s")
        play.at(wall + 1.6, .position(41.3))
        #expect(play.model.screen.jump == nil)
        // Presses the same way while it is up are one jump: it says their sum, and its moment begins again.
        play.model.move(.right)
        play.move(to: wall + 2.6)
        play.model.move(.right)
        #expect(play.model.screen.jump?.text == "+20 s")
        play.at(wall + 4.0, .position(61.4))
        #expect(play.model.screen.jump?.text == "+20 s")
        // A press the other way begins a new one.
        play.model.move(.left)
        #expect(play.model.screen.jump?.text == "−10 s" && play.model.screen.jump?.isForward == false)
        // The centre brings the bar up, whose line and clock say where the play is: the mark goes.
        play.model.select()
        #expect(play.model.screen.showsBar && play.model.screen.jump == nil)
        // And a jump made in the bar gets none.
        play.model.move(.up)
        play.model.move(.right)
        #expect(play.model.screen.barFocus == .line && play.model.screen.jump == nil)
    }

    @Test func aJumpsMarkSaysHowFarThePictureReallyGoes() {
        // Four seconds in, a jump back lands on the beginning.
        let play = play()
        play.at(0, .duration(1500))
        play.playToPosition(4)
        play.model.move(.left)
        #expect(play.model.screen.jump?.text == "−4 s")
        // At the very beginning there is nowhere to go, and nothing is said.
        let wall = play.clock
        play.at(wall + 0.2, .position(0))
        play.at(wall + 0.2, .seekLanded)
        play.at(wall + 2, .position(0))
        play.model.move(.left)
        #expect(play.model.screen.jump == nil)
        #expect(play.engine.orders.filter { $0 == .seek(by: -10) }.count == 2, "the engine is still told")
        // Before the picture moves there is no picture to mark.
        let early = self.play()
        early.at(0.8, .firstFrame)
        early.model.seek(by: 10)
        #expect(early.model.screen.jump == nil)
    }

    @Test func theArrowsMoveInTheBarAndKeepItUp() async {
        let play = seriesPlay()
        play.at(0, .duration(1500))
        play.at(0.5, .tracks([english, subtitle(1, "eng", on: true), subtitle(2, "rum")]))
        play.playToPosition(40)
        await play.model.lookingAhead?.value
        let wall = play.clock
        // Over the bare picture up and down bring the bar up, on play/pause.
        play.model.move(.down)
        #expect(play.model.screen.showsBar && play.model.screen.barFocus == .control(.playPause))
        #expect(play.model.screen.controls == [.playPause, .nextEpisode, .subtitles, .audio])
        // Right along the buttons, and no further than the last; left back, and no further than the first.
        for _ in 0..<5 { play.model.move(.right) }
        #expect(play.model.screen.barFocus == .control(.audio))
        play.model.move(.down)
        #expect(play.model.screen.barFocus == .control(.audio))
        play.model.move(.left)
        #expect(play.model.screen.barFocus == .control(.subtitles))
        for _ in 0..<5 { play.model.move(.left) }
        #expect(play.model.screen.barFocus == .control(.playPause))
        #expect(play.engine.orders.allSatisfy { if case .seek = $0 { return false } else { return true } }, "among the buttons nothing jumps")
        // Up is the line: there left and right jump, and down is the first button again.
        play.model.move(.up)
        #expect(play.model.screen.barFocus == .line)
        play.model.move(.up)
        play.model.move(.right)
        play.model.move(.left)
        #expect(play.engine.orders.contains(.seek(by: 10)) && play.engine.orders.contains(.seek(by: -10)))
        #expect(play.model.screen.barFocus == .line)
        play.model.move(.down)
        #expect(play.model.screen.barFocus == .control(.playPause))
        // Every press keeps the bar up for its five seconds more.
        play.move(to: wall + 4)
        play.model.move(.right)
        play.at(wall + 8.9, .position(40.5))
        #expect(play.model.screen.showsBar)
        play.at(wall + 9.1, .position(40.6))
        #expect(!play.model.screen.showsBar)
    }

    // MARK: an arrow held on the line

    /// A play of a 25 minute file at 40 s, the bar up and the focus on its line.
    private func playOnTheLine() -> Play {
        let play = play()
        play.at(0, .duration(1500))
        play.playToPosition(39)
        // Whole numbers from here: the picture at 40 s, the wall clock at 50.
        play.at(50, .position(40))
        play.model.showControls()
        play.model.move(.up)
        #expect(play.model.screen.barFocus == .line)
        return play
    }

    private func jumps(_ play: Play) -> [FakePlaybackEngine.Order] {
        play.engine.orders.filter {
            switch $0 {
            case .seek, .seekTo: return true
            default: return false
            }
        }
    }

    @Test func anArrowHeldOnTheLineRunsTheKnobAndThePictureGoesThereAtTheRelease() {
        let play = playOnTheLine()
        let wall = play.clock
        play.model.hold(.right)
        #expect(play.model.screen.aim == PlayerScreen.LineAim(position: 40, isForward: true))
        // The knob and the clock run with the engine's pulse; the picture plays on where it was.
        play.at(wall + 0.9, .position(40.9))
        play.at(wall + 1, .pulse(readBlocked: false, waitingOn: nil))
        #expect(play.model.screen.aim?.position == 40 + LineHold.distance(after: 1))
        #expect(play.model.screen.positionText == "1:05")
        #expect(play.model.screen.playedFraction == (40 + LineHold.distance(after: 1)) / 1500)
        #expect(play.model.screen.position == 40)
        play.at(wall + 2.9, .position(42.9))
        play.at(wall + 3, .pulse(readBlocked: false, waitingOn: nil))
        #expect(play.model.screen.position == 42.9)
        #expect(play.model.screen.aim?.position == 40 + LineHold.distance(after: 3))
        #expect(play.model.screen.positionText == "2:49")
        #expect(play.model.screen.leftText == "22 min left")
        #expect(jumps(play).isEmpty, "nothing jumps while it is held")
        // Let go: one jump, to where the knob was.
        play.at(wall + 3.9, .position(43.9))
        play.move(to: wall + 4)
        play.model.release()
        #expect(jumps(play) == [.seekTo(40 + LineHold.distance(after: 4))])
        #expect(play.model.screen.aim == nil)
        #expect(play.log.lines.contains("play: seek: right held on the line for 4.0 s, from 0:40 to 4:31"))
        // The wait for the picture there is a seek's, not a stall.
        play.at(wall + 4.1, .position(271.5))
        play.at(wall + 4.2, .seekLanded)
        play.at(wall + 5, .pulse(readBlocked: true, waitingOn: nil))
        #expect(play.model.screen.phase == .seeking && play.model.screen.stalls == 0)
    }

    @Test func heldTheOtherWayItRunsBackAndStopsAtTheBeginning() {
        let play = playOnTheLine()
        let wall = play.clock
        play.model.hold(.left)
        play.at(wall + 1, .pulse(readBlocked: false, waitingOn: nil))
        #expect(play.model.screen.aim == PlayerScreen.LineAim(position: 40 - LineHold.distance(after: 1), isForward: false))
        play.at(wall + 5, .pulse(readBlocked: false, waitingOn: nil))
        #expect(play.model.screen.aim?.position == 0)
        play.model.release()
        #expect(jumps(play) == [.seekTo(0)])
    }

    @Test func theBarStaysWhileAnArrowIsHeldAndForItsSecondsAfter() {
        let play = playOnTheLine()
        let wall = play.clock
        play.model.hold(.right)
        // Far longer than a bar stays after a press.
        for tenth in 1...120 { play.at(wall + Double(tenth) / 10, .pulse(readBlocked: false, waitingOn: nil)) }
        #expect(play.model.screen.showsBar && play.model.screen.barFocus == .line)
        // A file's end is not held past: the knob waits a little before it.
        #expect(play.model.screen.aim?.position == 1490)
        play.model.release()
        #expect(jumps(play) == [.seekTo(1490)])
        play.at(wall + 16.9, .position(1490))
        #expect(play.model.screen.showsBar)
        play.at(wall + 17.1, .position(1490.1))
        #expect(!play.model.screen.showsBar)
    }

    @Test func anArrowHeldOverTheBarePictureBringsTheBarUpOnItsLineAndRunsThere() {
        let play = play()
        play.at(0, .duration(1500))
        play.playToPosition(39)
        play.at(50, .position(40))
        #expect(!play.model.screen.showsBar)
        play.model.hold(.right)
        // The bar is what shows where the hold has got to: up, the focus on its line.
        #expect(play.model.screen.showsBar && play.model.screen.barFocus == .line)
        #expect(play.model.screen.aim == PlayerScreen.LineAim(position: 40, isForward: true))
        #expect(play.log.lines.contains("play: remote: right held over the picture: the bar is up, on its line"))
        play.at(53, .pulse(readBlocked: false, waitingOn: nil))
        #expect(play.model.screen.aim?.position == 40 + LineHold.distance(after: 3))
        #expect(play.model.screen.positionText == "2:49")
        #expect(jumps(play).isEmpty, "nothing jumps while it is held")
        // Let go: one jump, and the bar stays for its seconds, on the line.
        play.move(to: 54)
        play.model.release()
        #expect(jumps(play) == [.seekTo(40 + LineHold.distance(after: 4))])
        #expect(play.log.lines.contains("play: seek: right held on the line for 4.0 s, from 0:40 to 4:31"))
        #expect(play.model.screen.showsBar && play.model.screen.barFocus == .line && play.model.screen.aim == nil)
        play.at(58.9, .position(275))
        #expect(play.model.screen.showsBar)
        play.at(59.1, .position(275.2))
        #expect(!play.model.screen.showsBar)
    }

    @Test func anArrowOfAKeyboardHeldRunsTheKnobWhereverTheBarsFocusIs() {
        let play = play()
        play.at(0, .duration(1500))
        play.playToPosition(39)
        play.at(50, .position(40))
        play.model.showControls()
        #expect(play.model.screen.barFocus == .control(.playPause))
        // As the remote's: on a button of the bar a hold is nothing.
        play.model.hold(.right)
        #expect(play.model.screen.aim == nil)
        // As a keyboard's, where the bar has no focus to move: the line's.
        play.model.hold(.right, onTheLine: true)
        #expect(play.model.screen.barFocus == .line)
        #expect(play.model.screen.aim == PlayerScreen.LineAim(position: 40, isForward: true))
        play.move(to: 52)
        play.model.release()
        #expect(jumps(play) == [.seekTo(40 + LineHold.distance(after: 2))])
    }

    @Test func whatThePlayerCanDoIsSaidWhetherTheBarIsUpOrNot() {
        let play = play()
        // Before the picture: nothing.
        #expect(play.model.screen.canDo.isEmpty)
        play.at(0, .duration(1500))
        play.playToPosition(39)
        #expect(!play.model.screen.showsBar && play.model.screen.controls.isEmpty)
        #expect(play.model.screen.canDo.contains(.playPause))
        // The same as the bar's buttons once it is up.
        play.model.showControls()
        #expect(play.model.screen.canDo == play.model.screen.controls)
    }

    // MARK: how loud

    private func sounds(_ play: Play) -> [Sound] {
        play.engine.orders.compactMap {
            if case .sound(let sound) = $0 { return sound }
            return nil
        }
    }

    @Test func whereTheDevicesOwnRemoteHasTheSoundThePlayerHasNoNotionOfIt() {
        let play = play()
        play.at(0, .duration(1500))
        play.playToPosition(39)
        play.model.changeSound(by: -2)
        play.model.toggleMute()
        play.model.setSound(level: 0.3)
        #expect(play.model.screen.sound == nil && sounds(play).isEmpty)
        #expect(!play.model.screen.showsBar)
    }

    @Test func thePlayBeginsAsLoudAsTheLastOneWasLeft() {
        let play = Play(episode: episode, t0: t0, sounds: MemorySound(Sound(level: 0.4)))
        // Before the file: the engine is told with what it starts.
        #expect(sounds(play) == [Sound(level: 0.4)])
        guard case .start? = play.engine.orders.last else {
            Issue.record("the engine was told how loud after it was started")
            return
        }
        #expect(play.model.screen.sound == Sound(level: 0.4))
    }

    @Test func aKeyMovesTheLevelByAStepAndTheBarShowsIt() {
        let kept = MemorySound(Sound(level: 0.4))
        let play = Play(episode: episode, t0: t0, sounds: kept)
        play.at(0, .duration(1500))
        play.playToPosition(39)
        #expect(!play.model.screen.showsBar)
        play.model.changeSound(by: 1)
        #expect(play.model.screen.sound?.percent == 45 && sounds(play).last?.percent == 45)
        #expect(kept.sound().percent == 45, "the level is kept for the next play")
        #expect(play.model.screen.showsBar, "the slider is what says the level")
        #expect(play.log.lines.contains("play: sound: 45%"))
        play.model.changeSound(by: -3)
        #expect(play.model.screen.sound?.percent == 30)
        // No further than its two ends.
        play.model.changeSound(by: -40)
        #expect(play.model.screen.sound?.level == 0)
        play.model.changeSound(by: 400)
        #expect(play.model.screen.sound?.level == 1)
    }

    @Test func aSilenceKeepsTheLevelAndAKeyUpEndsIt() {
        let kept = MemorySound(Sound(level: 0.6))
        let play = Play(episode: episode, t0: t0, sounds: kept)
        play.at(0, .duration(1500))
        play.playToPosition(39)
        play.model.toggleMute()
        #expect(play.model.screen.sound == Sound(level: 0.6, isMuted: true) && kept.sound().isMuted)
        #expect(play.log.lines.contains("play: sound: silent, at 60%"))
        play.model.toggleMute()
        #expect(play.model.screen.sound == Sound(level: 0.6))
        play.model.toggleMute()
        play.model.changeSound(by: 1)
        #expect(play.model.screen.sound == Sound(level: 0.65))
    }

    @Test func theSliderIsFollowedAtOnceAndSaidInTheLogWhenItIsLetGo() {
        let play = Play(episode: episode, t0: t0, sounds: MemorySound())
        play.at(0, .duration(1500))
        play.playToPosition(39)
        for level in [0.9, 0.8, 0.72] { play.model.setSound(level: level) }
        #expect(sounds(play).suffix(3).map(\.percent) == [90, 80, 72])
        #expect(!play.log.lines.contains { $0.contains("sound:") })
        play.model.soundChosen()
        #expect(play.log.lines.contains("play: sound: 72%, by the slider"))
        // The same level again is no order.
        let orders = sounds(play).count
        play.model.setSound(level: 0.72)
        #expect(sounds(play).count == orders)
    }

    @Test func heldBackOverTheBarePictureItRunsBack() {
        let play = play()
        play.at(0, .duration(1500))
        play.playToPosition(39)
        play.at(50, .position(40))
        play.model.hold(.left)
        #expect(play.log.lines.contains("play: remote: left held over the picture: the bar is up, on its line"))
        play.at(51, .pulse(readBlocked: false, waitingOn: nil))
        #expect(play.model.screen.aim == PlayerScreen.LineAim(position: 40 - LineHold.distance(after: 1), isForward: false))
        play.move(to: 55)
        play.model.release()
        #expect(jumps(play) == [.seekTo(0)])
    }

    /// The press that began the hold jumped its 10 s and drew its mark:
    /// the bar that the hold brings up takes the mark's place.
    @Test func thePressThatBecameAHoldLeavesNoMarkUnderTheBar() {
        let play = play()
        play.at(0, .duration(1500))
        play.playToPosition(39)
        play.at(50, .position(40))
        play.model.move(.right)
        #expect(play.model.screen.jump != nil && !play.model.screen.showsBar)
        play.move(to: 50.5)
        play.model.hold(.right)
        #expect(play.model.screen.showsBar && play.model.screen.jump == nil)
        // The same arrow said again while it is held is not a press.
        play.model.move(.right)
        #expect(jumps(play) == [.seek(by: 10)])
    }

    @Test func aHoldWhereThereIsNoPictureOrThePanelIsOpenDoesNothing() {
        // Before the picture came.
        let loading = play()
        loading.at(0, .duration(1500))
        loading.model.hold(.right)
        loading.model.release()
        #expect(loading.model.screen.aim == nil && jumps(loading).isEmpty && !loading.model.screen.showsBar)
        // Under the subtitles' panel the remote is the panel's.
        let panel = play()
        panel.at(0, .duration(1500))
        panel.at(0.5, .tracks([english, subtitle(1, "eng"), subtitle(2, "rum")]))
        panel.playToPosition(40)
        panel.model.openTracks()
        panel.model.hold(.right)
        #expect(panel.model.screen.showsTracks && !panel.model.screen.showsBar && panel.model.screen.aim == nil)
        panel.model.release()
        #expect(jumps(panel).isEmpty)
        // A file whose length is not known has no line to run along.
        let unknown = play()
        unknown.playToPosition(40)
        unknown.model.hold(.right)
        unknown.model.release()
        #expect(unknown.model.screen.aim == nil && jumps(unknown).isEmpty && !unknown.model.screen.showsBar)
    }

    @Test func aHoldOnAButtonOrOfAnotherArrowIsWhatItsPressWas() {
        // On a button of the bar,
        let button = play()
        button.at(0, .duration(1500))
        button.playToPosition(40)
        button.model.showControls()
        button.model.hold(.right)
        #expect(button.model.screen.aim == nil && button.model.screen.barFocus == .control(.playPause))
        button.model.release()
        #expect(jumps(button).isEmpty)
        // and up or down, on the line or over the bare picture, are not a hold.
        let line = playOnTheLine()
        line.model.hold(.up)
        #expect(line.model.screen.aim == nil)
        let bare = play()
        bare.at(0, .duration(1500))
        bare.playToPosition(40)
        bare.model.hold(.down)
        #expect(bare.model.screen.aim == nil && !bare.model.screen.showsBar)
    }

    @Test func aPressSaidAgainWhileItIsHeldIsNotAPress() {
        let play = playOnTheLine()
        let wall = play.clock
        play.model.hold(.right)
        play.model.move(.right)
        play.model.move(.right)
        #expect(jumps(play).isEmpty)
        play.move(to: wall + 2)
        play.model.release()
        let landed = FakePlaybackEngine.Order.seekTo(40 + LineHold.distance(after: 2))
        #expect(jumps(play) == [landed])
        // Let go, the arrow is a press again.
        play.model.move(.right)
        #expect(jumps(play) == [landed, .seek(by: 10)])
    }

    @Test func aHoldThatEndsWithoutARealReleaseJumpsNowhere() {
        // The focus left the line (down, with the arrow still held).
        let play = playOnTheLine()
        let wall = play.clock
        play.model.hold(.right)
        play.at(wall + 2, .pulse(readBlocked: false, waitingOn: nil))
        play.model.move(.down)
        #expect(play.model.screen.aim == nil && play.model.screen.barFocus == .control(.playPause))
        play.model.release()
        #expect(jumps(play).isEmpty)
        // A release with nothing held is nothing.
        let other = playOnTheLine()
        other.model.release()
        #expect(jumps(other).isEmpty)
        // A hold that went nowhere (back, at the very beginning) is no jump.
        let start = self.play()
        start.at(0, .duration(1500))
        start.playToPosition(0.2)
        start.model.showControls()
        start.model.move(.up)
        start.model.hold(.left)
        start.move(to: start.clock + 3)
        start.model.release()
        #expect(jumps(start).isEmpty)
    }

    @Test func aHoldIntoTheLastPartOffersTheNextEpisodeLikeAJumpThere() async {
        let play = seriesPlay()
        play.at(0, .duration(1500))
        play.playToPosition(40)
        await play.model.lookingAhead?.value
        play.model.showControls()
        play.model.move(.up)
        let wall = play.clock
        play.model.hold(.right)
        play.move(to: wall + 12)
        play.model.release()
        #expect(jumps(play) == [.seekTo(1490)])
        #expect(play.log.lines.contains("play: seek: into the last part of a file that names no credits; the next episode is offered from there"))
    }

    @Test func theCentrePressesWhatHasTheFocusInTheBar() {
        let play = play()
        play.at(0.5, .tracks([english, subtitle(1, "eng", on: true)]))
        play.playToPosition(3)
        // On the line it pauses and plays.
        play.model.showControls()
        play.model.move(.up)
        #expect(play.model.screen.barFocus == .line)
        play.move(to: play.clock + 1)
        play.model.select()
        #expect(play.pauses.last == true)
        play.at(play.clock + 0.1, .paused(true))
        play.move(to: play.clock + 1)
        play.model.select()
        #expect(play.pauses.last == false)
        play.at(play.clock + 0.1, .paused(false))
        // On a button it is that button.
        play.model.move(.down)
        play.model.move(.right)
        #expect(play.model.screen.barFocus == .control(.subtitles))
        play.model.select()
        #expect(play.model.screen.showsTracks && play.model.screen.tracksFocus == .subtitles)
    }

    @Test func theBarsButtonsPauseOpenThePanelOnTheirColumnAndStartTheNextEpisode() async {
        let play = seriesPlay()
        play.at(0, .duration(1500))
        play.at(0.5, .tracks([english, subtitle(1, "eng", on: true), subtitle(2, "rum")]))
        play.playToPosition(40)
        await play.model.lookingAhead?.value
        play.move(to: 50)
        play.model.showControls()
        // Play/pause.
        play.model.press(.playPause)
        #expect(play.pauses.last == true)
        play.at(50.1, .paused(true))
        play.move(to: 51)
        play.model.press(.playPause)
        play.at(51.1, .paused(false))
        #expect(play.pauses.last == false)
        // The sound: the panel, on that column, and no bar under it.
        play.model.press(.audio)
        #expect(play.model.screen.showsTracks && play.model.screen.tracksFocus == .audio)
        #expect(!play.model.screen.showsBar && play.model.screen.controls.isEmpty)
        // Menu closes it, back to the bar on the button it came from.
        #expect(play.model.menu())
        #expect(!play.model.screen.showsTracks && play.model.screen.showsBar)
        #expect(play.model.screen.barFocus == .control(.audio))
        play.model.press(.subtitles)
        #expect(play.model.screen.showsTracks && play.model.screen.tracksFocus == .subtitles)
        // A choice closes the panel and takes the bar with it: the picture is the answer.
        play.model.chooseSubtitles(2)
        #expect(!play.model.screen.showsTracks && !play.model.screen.showsBar)
        // The next episode, at once.
        play.model.showControls()
        play.model.press(.nextEpisode)
        #expect(play.model.handOver?.heading == "Friends · S10 · E2")
        #expect(play.log.lines.contains { $0.hasPrefix("play: remote: next episode, from the bar at 0:") }, "\(play.log.lines.suffix(4))")
    }

    @Test func menuTakesTheBarOffAPictureThatPlaysAndLeavesFromAPause() {
        let play = play()
        play.playToPosition(3)
        // Over the bare picture Menu is not the model's: it leaves.
        #expect(!play.model.menu())
        play.model.showControls()
        #expect(play.model.menu())
        #expect(!play.model.screen.showsBar)
        #expect(!play.model.menu())
        // On a pause the bar stays for as long as the pause does, so Menu leaves.
        play.model.togglePause()
        play.at(play.clock + 0.1, .paused(true))
        #expect(play.model.screen.showsBar)
        #expect(!play.model.menu())
        #expect(play.model.screen.showsBar)
    }

    @Test func whileTheIntroPlaysTheBarHasItsButtonToo() {
        let play = play()
        play.at(0, .duration(1500))
        play.at(0.5, .chapters([Chapter(start: 0, name: "Part 01"), Chapter(start: 2, name: "Intro"), Chapter(start: 90, name: "Part 02")]))
        play.playToPosition(3)
        #expect(play.model.screen.skip == "Skip intro")
        // Over the bare picture the centre takes what the corner offers, and brings no bar up.
        play.model.showControls()
        #expect(play.model.screen.controls == [.playPause, .skipIntro])
        play.model.move(.right)
        #expect(play.model.screen.barFocus == .control(.skipIntro))
        play.model.select()
        #expect(play.engine.orders.contains(.seekTo(90)))
        // The button went from under the focus: play/pause has it.
        #expect(play.model.screen.controls == [.playPause])
        #expect(play.model.screen.barFocus == .control(.playPause))
    }

    // MARK: the next episode

    private let friends = Title(id: "tt0108778", kind: .series, name: "Friends")
    private let second = Episode(seriesID: "tt0108778", season: 10, number: 2, name: "The One Where Ross Is Fine")

    private func seriesPlay(source: FakeStreamSource = FakeStreamSource { _ in [] }, skips: FakeSkipSource = FakeSkipSource()) -> Play {
        let first = Episode(seriesID: "tt0108778", season: 10, number: 1, name: "One")
        let detail = TitleDetail(title: friends, episodes: [first, second])
        return Play(episode: episode, t0: t0, title: friends, of: first, catalogue: FakeCatalogue(onDetail: { _ in detail }),
                    source: source, skips: skips)
    }

    @Test func atTheEndOfAnEpisodeTheNextOneIsOfferedAndStartsByItself() async {
        let play = seriesPlay()
        play.at(0, .duration(100))
        play.playToPosition(99)
        await play.model.lookingAhead?.value
        #expect(play.log.lines.contains("play: next: Friends · S10 · E2 follows"))
        #expect(play.model.screen.next == nil)
        play.at(110, .endOfFile(true))
        #expect(!play.model.isOver)
        #expect(play.model.screen.next?.startsIn == PlayerModel.nextStartsAfter)
        #expect(play.model.screen.next?.line == "S10 · E2 · The One Where Ross Is Fine")
        for second in 1..<PlayerModel.nextStartsAfter {
            play.at(110 + Double(second), .sample(EngineSample(complete: true, durationKnown: true)))
        }
        #expect(play.model.screen.next?.startsIn == 1 && play.model.handOver == nil)
        play.at(120, .sample(EngineSample(complete: true, durationKnown: true)))
        #expect(play.model.handOver?.heading == "Friends · S10 · E2")
        // The episode that ended counts as watched.
        play.model.close()
        #expect(play.resume.entry(of: episode)?.watched == true)
    }

    @Test func aPressAtTheEndStartsTheNextEpisodeAtOnce() async {
        let play = seriesPlay()
        play.at(0, .duration(100))
        play.playToPosition(99)
        await play.model.lookingAhead?.value
        play.at(110, .endOfFile(true))
        play.move(to: 112)
        play.model.togglePause()
        #expect(play.model.handOver?.episode?.number == 2)
        #expect(play.pauses == [false])
    }

    /// A jump lands two seconds before the end of a file of 100 s, the
    /// player plays them out and pauses itself there, as it does at
    /// every end, and says no end of file (seen in a real play).
    private func jumpIntoTheLastSecondsAndPlayThemOut(_ play: Play) async {
        play.at(0, .duration(100))
        play.playToPosition(5)
        await play.model.lookingAhead?.value
        play.move(to: 20)
        play.model.seek(by: 93)
        play.at(20.3, .position(98))
        play.at(20.4, .seekLanded)
        var p = 98.04
        while p <= 99.8001 {
            play.at(20.4 + p - 98, .position(p))
            p += 0.04
        }
        play.at(22.4, .paused(true))
    }

    @Test func thePlayersOwnPauseAfterAJumpIntoTheLastSecondsIsTheEndOfTheFile() async {
        let play = seriesPlay()
        await jumpIntoTheLastSecondsAndPlayThemOut(play)
        #expect(play.log.lines.contains("play: the player paused itself at the file's end and named no end of file: this is the end"))
        #expect(play.log.lines.contains("play: end of file"))
        #expect(play.model.screen.phase == .ended)
        #expect(play.host.updates.last?.holding == false)
        // The next episode is counted down to, as at any end.
        #expect(play.model.screen.next?.line == "S10 · E2 · The One Where Ross Is Fine")
        for second in 1...PlayerModel.nextStartsAfter {
            play.at(22.4 + Double(second), .sample(EngineSample(complete: true, durationKnown: true)))
        }
        #expect(play.model.handOver?.heading == "Friends · S10 · E2")
        play.model.close()
        #expect(play.resume.entry(of: episode)?.watched == true)
    }

    @Test func anEndThePlayerNamesAfterItsPauseIsNotASecondEnd() async {
        let play = seriesPlay()
        await jumpIntoTheLastSecondsAndPlayThemOut(play)
        play.at(23.4, .sample(EngineSample(complete: true, durationKnown: true)))
        play.at(24.4, .sample(EngineSample(complete: true, durationKnown: true)))
        let left = play.model.screen.next?.startsIn
        play.at(24.5, .endOfFile(true))
        #expect(play.log.lines.filter { $0 == "play: end of file" }.count == 1)
        #expect(play.model.screen.next?.startsIn == left, "the seconds are not begun again")
        #expect(play.model.screen.phase == .ended)
        // And the player that named it says when it is over.
        play.at(30, .endOfFile(false))
        #expect(play.model.screen.phase != .ended)
    }

    @Test func aJumpBackFromAnEndThePlayerNeverNamedLeavesTheEnd() async {
        let play = seriesPlay()
        await jumpIntoTheLastSecondsAndPlayThemOut(play)
        #expect(play.model.screen.phase == .ended)
        // The last picture's own place is not a jump back.
        play.at(22.5, .position(99.76))
        #expect(play.model.screen.phase == .ended)
        play.move(to: 23)
        play.model.seek(by: -30)
        play.at(23.2, .position(69.8))
        play.at(23.3, .seekLanded)
        // The player's pause stands, as it does after any end: a press plays on.
        #expect(play.model.screen.phase == .paused)
        play.move(to: 25)
        play.model.togglePause()
        #expect(play.pauses.last == false)
        #expect(play.model.handOver == nil, "a press there plays on, and does not start the next episode")
    }

    @Test func aPauseSomebodyPressedInTheLastSecondsIsAPause() async {
        let play = seriesPlay()
        play.at(0, .duration(100))
        play.playToPosition(98)
        await play.model.lookingAhead?.value
        play.move(to: 110)
        play.model.togglePause()
        play.at(110.1, .paused(true))
        #expect(play.model.screen.phase == .paused)
        #expect(!play.log.lines.contains("play: end of file"))
        #expect(play.model.handOver == nil)
    }

    @Test func afterTheLastEpisodeAndAfterAFilmTheScreenCloses() async {
        let friends = Title(id: "tt0108778", kind: .series, name: "Friends")
        let last = Episode(seriesID: "tt0108778", season: 10, number: 18)
        let detail = TitleDetail(title: friends, episodes: [last])
        let play = Play(episode: episode, t0: t0, title: friends, of: last, catalogue: FakeCatalogue(onDetail: { _ in detail }))
        play.at(0, .duration(100))
        play.playToPosition(99)
        await play.model.lookingAhead?.value
        #expect(play.log.lines.contains("play: next: nothing follows this"))
        play.at(110, .endOfFile(true))
        #expect(play.model.isOver && play.model.screen.next == nil)
        // A film asks nobody.
        let film = self.play()
        film.at(0, .duration(100))
        film.playToPosition(99)
        #expect(film.model.lookingAhead == nil)
    }

    // MARK: the next episode, from the credits

    /// An episode of 1500 s whose file says that its credits begin at 1400.
    private func playInTheCredits(source: FakeStreamSource = FakeStreamSource { _ in [] }) async -> Play {
        let play = seriesPlay(source: source)
        play.at(0, .duration(1500))
        play.at(0.5, .chapters([Chapter(start: 0, name: "Part 01"), Chapter(start: 1400, name: "Credits")]))
        #expect(play.log.lines.contains("play: chapters: the credits begin at 23:20 of 25:00"))
        play.playToPosition(40)
        await play.model.lookingAhead?.value
        #expect(play.model.screen.next == nil)
        play.at(60, .position(1399))
        #expect(play.model.screen.next == nil)
        play.at(61, .position(1400.04))
        return play
    }

    /// One second of the play going by, as the engine reports it.
    private func aSecond(_ play: Play, at second: Double) {
        play.at(second, .sample(EngineSample(durationKnown: true)))
    }

    @Test func whileTheCreditsPlayTheNextEpisodeCountsDownAndStartsByItself() async {
        let play = await playInTheCredits()
        #expect(play.model.screen.next?.line == "S10 · E2 · The One Where Ross Is Fine")
        #expect(play.model.screen.next?.startsIn == PlayerModel.nextStartsInCreditsAfter)
        #expect(play.log.lines.contains("play: next: Friends · S10 · E2 offered at the credits, 23:20"))
        #expect(play.log.lines.contains("play: next: Friends · S10 · E2 starts in 5 s, from the credits at 23:20"))
        for second in 1...4 { aSecond(play, at: 61 + Double(second)) }
        #expect(play.model.handOver == nil && play.model.screen.next?.startsIn == 1)
        aSecond(play, at: 66)
        #expect(play.model.handOver?.heading == "Friends · S10 · E2")
        #expect(play.log.lines.contains("play: next: nobody stopped it in the credits"))
        // The offer goes with it, and the episode left there counts as watched.
        #expect(play.model.screen.next == nil)
        play.model.close()
        #expect(play.resume.entry(of: episode)?.watched == true)
    }

    @Test func theCentreStartsItAtOnceInTheCredits() async {
        let play = await playInTheCredits()
        aSecond(play, at: 62)
        play.move(to: 63)
        play.model.select()
        #expect(play.model.handOver?.heading == "Friends · S10 · E2")
        #expect(play.log.lines.contains("play: remote: next episode, from the credits at 23:20"))
        #expect(play.model.screen.next == nil)
    }

    @Test func upOverTheBarePictureLeavesTheFocusOnTheNextEpisodesOffer() async {
        let play = await playInTheCredits()
        #expect(play.model.screen.nextOfferHasFocus)
        // Up used to bring the bar up and take the focus to play/pause:
        // the centre then paused, with the next episode counting down.
        play.model.move(.up)
        #expect(!play.model.screen.showsBar && play.model.screen.nextOfferHasFocus)
        #expect(play.log.lines.contains("play: remote: up, to the next episode's offer, which has the focus"))
        aSecond(play, at: 62)
        #expect(play.model.screen.next?.startsIn == 4, "the seconds run on")
        play.move(to: 62.5)
        play.model.select()
        #expect(play.model.handOver?.heading == "Friends · S10 · E2")
        #expect(!play.engine.orders.contains(.setPaused(true)), "nothing was paused")
        // With nothing offered up brings the bar up, as before.
        let early = seriesPlay()
        early.at(0, .duration(1500))
        early.playToPosition(40)
        early.model.move(.up)
        #expect(early.model.screen.showsBar && early.model.screen.barFocus == .control(.playPause))
    }

    @Test func aHoldWhileTheNextEpisodeIsOfferedTakesTheFocusToTheLineWhereItIsDrawn() async {
        let play = await playInTheCredits()
        #expect(play.model.screen.nextOfferHasFocus && !play.model.screen.showsBar)
        play.model.hold(.left)
        // The focus went from the offer to the line, and the bar draws it there.
        #expect(play.model.screen.showsBar && play.model.screen.barFocus == .line && !play.model.screen.nextOfferHasFocus)
        #expect(play.model.screen.aim?.isForward == false)
    }

    @Test func inTheBarUpFromTheLineReachesTheNextEpisodesOfferAndTheCentreStartsItAtOnce() async {
        let play = await playInTheCredits()
        // Down brings the bar up, on play/pause: the offer stands over it, quiet.
        play.model.move(.down)
        #expect(play.model.screen.showsBar && play.model.screen.barFocus == .control(.playPause))
        #expect(play.model.screen.next != nil && !play.model.screen.nextOfferHasFocus)
        // Up is the line, and up again the offer.
        play.model.move(.up)
        #expect(play.model.screen.barFocus == .line && !play.model.screen.nextOfferHasFocus)
        play.model.move(.up)
        #expect(play.model.screen.barFocus == .nextOffer && play.model.screen.nextOfferHasFocus)
        #expect(play.log.lines.contains("play: remote: up from the line, to the next episode's offer"))
        // On it left, right and up do nothing: nothing jumps, and the focus stays.
        let orders = play.engine.orders.count
        play.model.move(.left)
        play.model.move(.right)
        play.model.move(.up)
        #expect(play.engine.orders.count == orders && play.model.screen.barFocus == .nextOffer)
        // Down is the line again, and up the offer.
        play.model.move(.down)
        #expect(play.model.screen.barFocus == .line)
        play.model.move(.up)
        // The seconds ran all the while, and the centre does not wait for the rest.
        aSecond(play, at: 62)
        #expect(play.model.screen.next?.startsIn == 4 && play.model.handOver == nil)
        play.move(to: 62.5)
        play.model.select()
        #expect(play.model.handOver?.heading == "Friends · S10 · E2")
        #expect(play.log.lines.contains("play: remote: next episode, from its offer over the bar, in the credits at 23:20"))
    }

    @Test func anOfferThatGoesFromUnderTheFocusLeavesItOnTheLine() async {
        let play = await playInTheCredits()
        play.model.move(.down)
        play.model.move(.up)
        play.model.move(.up)
        #expect(play.model.screen.barFocus == .nextOffer)
        // Back out of the credits: no offer, and the centre is the line's play/pause, not a next episode.
        play.at(62, .position(900))
        #expect(play.model.screen.next == nil && play.model.screen.showsBar)
        #expect(play.model.screen.barFocus == .line)
        play.model.select()
        #expect(play.model.handOver == nil)
        // Without an offer up from the line goes nowhere, as before.
        play.model.move(.up)
        #expect(play.model.screen.barFocus == .line)
    }

    @Test func afterAJumpToTheEndInTheBarUpReachesTheOfferToo() async {
        let play = await playWithoutCredits()
        // The bar up, the focus on its line, and a jump from there into the last part.
        play.move(to: 59.5)
        play.model.move(.down)
        play.model.move(.up)
        #expect(play.model.screen.barFocus == .line)
        jump(play, by: 1410, at: 60, landingAt: 1450)
        #expect(play.model.screen.showsBar && play.model.screen.next?.startsIn == PlayerModel.nextStartsInCreditsAfter)
        #expect(!play.model.screen.nextOfferHasFocus)
        play.model.move(.up)
        #expect(play.model.screen.nextOfferHasFocus)
        play.model.select()
        #expect(play.model.handOver?.heading == "Friends · S10 · E2")
        #expect(play.log.lines.contains { $0.hasPrefix("play: remote: next episode, from its offer over the bar, near the end at ") })
    }

    @Test func menuInTheCreditsLetsThemPlayAndTheNextEpisodeWaitsForAPress() async {
        let play = await playInTheCredits()
        for second in 1...3 { aSecond(play, at: 61 + Double(second)) }
        #expect(play.model.screen.next?.startsIn == 2)
        // The press is used up: it does not leave the player.
        #expect(play.model.watchCredits())
        #expect(play.log.lines.contains("play: remote: Menu at 23:20: the credits play on, the next episode waits for a press"))
        #expect(play.model.screen.next != nil && play.model.screen.next?.startsIn == nil)
        // However long the credits run, nothing starts by itself any more.
        for second in 1...30 { aSecond(play, at: 64 + Double(second)) }
        #expect(play.model.handOver == nil && play.model.screen.next?.startsIn == nil)
        // A second Menu is not the model's: it leaves.
        #expect(!play.model.watchCredits())
        // Out of the credits and in again: still theirs to watch.
        play.at(95, .position(900))
        play.at(96, .position(1410))
        aSecond(play, at: 97)
        #expect(play.model.screen.next != nil && play.model.screen.next?.startsIn == nil)
        // The centre still starts it, and the end still counts its five seconds.
        play.at(98, .position(1499.6))
        play.at(99, .endOfFile(true))
        #expect(play.model.screen.next?.startsIn == PlayerModel.nextStartsAfter)
    }

    @Test func theSecondsDoNotRunOnAPauseAndMenuIsNotTheModelsOutsideTheCredits() async {
        let play = await playInTheCredits()
        aSecond(play, at: 62)
        #expect(play.model.screen.next?.startsIn == 4)
        // On a pause it is still offered, without seconds; play/pause pauses, as anywhere.
        play.at(63, .paused(true))
        #expect(play.model.screen.phase == .paused && play.model.screen.next != nil && play.model.screen.next?.startsIn == nil)
        for second in 1...20 { aSecond(play, at: 63 + Double(second)) }
        #expect(play.model.handOver == nil)
        play.at(84, .paused(false))
        #expect(play.model.screen.next?.startsIn == 4)
        aSecond(play, at: 85)
        #expect(play.model.screen.next?.startsIn == 3)
        // Before the credits Menu leaves, as anywhere.
        let early = seriesPlay()
        early.at(0, .duration(1500))
        early.at(0.5, .chapters([Chapter(start: 0, name: "Part 01"), Chapter(start: 1400, name: "Credits")]))
        early.playToPosition(40)
        await early.model.lookingAhead?.value
        #expect(!early.model.watchCredits())
    }

    @Test func theOfferGoesWhenTheRemoteLeavesTheCreditsAndTheEndCountsDownAsBefore() async {
        let play = await playInTheCredits()
        #expect(play.model.screen.next != nil)
        aSecond(play, at: 61.5)
        #expect(play.model.screen.next?.startsIn == 4)
        // Back out of the credits: nothing is offered, nothing counts, and the centre does nothing.
        play.at(62, .position(900))
        #expect(play.model.screen.next == nil)
        for second in 1...12 { aSecond(play, at: 62 + Double(second) / 100) }
        play.model.select()
        #expect(play.model.handOver == nil)
        // In again: its seconds begin again.
        play.at(63, .position(1410))
        #expect(play.model.screen.next?.startsIn == PlayerModel.nextStartsInCreditsAfter)
        // Not under the panel of the sound and the subtitles, where the seconds do not run either.
        play.at(64, .tracks([MediaTrack(kind: .audio, id: 1, language: "eng", codec: "ac3", channels: 6, isOn: true)]))
        play.model.openTracks()
        #expect(play.model.screen.next == nil)
        for second in 1...12 { aSecond(play, at: 64 + Double(second) / 100) }
        #expect(play.model.handOver == nil)
        play.model.closeTracks()
        #expect(play.model.screen.next?.startsIn == PlayerModel.nextStartsInCreditsAfter)
        // The end of the file: the card with its five seconds, and the centre starts it too.
        play.at(79, .position(1499.6))
        play.at(80, .endOfFile(true))
        #expect(play.model.screen.next?.startsIn == PlayerModel.nextStartsAfter)
        play.move(to: 81)
        play.model.select()
        #expect(play.model.handOver?.episode?.number == 2)
    }

    @Test func leftInTheNamedCreditsTheEpisodeIsWatchedAndWhatWasKeptReadyStays() async {
        let rows = nextRows
        let play = await playInTheCredits(source: FakeStreamSource { _ in rows })
        play.at(62, whole())
        await play.model.preparing?.value
        #expect(keeps(play).count == 1)
        // A hundred seconds before the end: by the file's length alone this would be come back to.
        play.move(to: 63)
        play.model.close()
        #expect(play.resume.entry(of: episode)?.watched == true)
        #expect(keeps(play).count == 1 && play.engine.orders.last == .stop)
    }

    @Test func withoutNamedCreditsOrWithNothingToFollowNothingIsOfferedBeforeTheEnd() async {
        // No chapters: the last minute counts as watched, as before, and nothing is offered in it.
        let plain = seriesPlay()
        plain.at(0, .duration(1500))
        plain.at(0.5, .chapters([]))
        plain.playToPosition(40)
        await plain.model.lookingAhead?.value
        plain.at(60, .position(1460))
        #expect(plain.model.screen.next == nil)
        // A film names its credits: it counts as watched from there, and offers nothing.
        let film = self.play()
        film.at(0, .duration(7000))
        film.at(0.5, .chapters([Chapter(start: 0, name: "Chapter 01"), Chapter(start: 6500, name: "End Credits")]))
        film.playToPosition(40)
        film.at(60, .position(6501))
        #expect(film.model.screen.next == nil)
        film.model.select()
        #expect(film.model.handOver == nil)
        film.move(to: 61)
        film.model.close()
        #expect(film.resume.entry(of: episode)?.watched == true)
    }

    // MARK: the next episode, after a jump to the end

    /// An episode of 1500 s whose file names no credits: it counts as
    /// watched from 1440.
    private func playWithoutCredits() async -> Play {
        let play = seriesPlay()
        play.at(0, .duration(1500))
        play.at(0.5, .chapters([]))
        play.playToPosition(40)
        await play.model.lookingAhead?.value
        return play
    }

    /// A jump by the remote, as the engine reports it.
    private func jump(_ play: Play, by seconds: Double, at wall: Double, landingAt position: Double) {
        play.move(to: wall)
        play.model.seek(by: seconds)
        play.at(wall + 0.1, .position(position))
        play.at(wall + 0.2, .seekLanded)
        play.at(wall + 0.3, .position(position + 0.04))
    }

    @Test func aJumpToTheEndOfAFileThatNamesNoCreditsCountsDownToTheNextEpisode() async {
        let play = await playWithoutCredits()
        jump(play, by: 1410, at: 60, landingAt: 1450)
        #expect(play.log.lines.contains("play: seek: into the last part of a file that names no credits; the next episode is offered from there"))
        #expect(play.model.screen.next?.line == "S10 · E2 · The One Where Ross Is Fine")
        #expect(play.model.screen.next?.startsIn == PlayerModel.nextStartsInCreditsAfter)
        #expect(play.model.screen.next?.stays == "Menu: keep watching")
        #expect(play.log.lines.contains("play: next: Friends · S10 · E2 starts in 5 s, after a jump to 24:10, near the end"))
        // The jump brought no bar up: the corner's offer is all there is over the picture.
        #expect(!play.model.screen.showsBar)
        for second in 1...4 { aSecond(play, at: 60.3 + Double(second)) }
        #expect(play.model.handOver == nil && play.model.screen.next?.startsIn == 1)
        aSecond(play, at: 65.3)
        #expect(play.model.handOver?.heading == "Friends · S10 · E2")
        #expect(play.log.lines.contains("play: next: nobody stopped it near the end"))
    }

    @Test func playedIntoItsLastMinuteOrJumpedBackThereNothingIsOffered() async {
        // Played into, not jumped into: nothing, as before.
        let play = await playWithoutCredits()
        play.at(60, .position(1460))
        #expect(play.model.screen.next == nil)
        // A jump forward that stays short of the last part: nothing.
        jump(play, by: -100, at: 61, landingAt: 1360)
        jump(play, by: 60, at: 62, landingAt: 1420)
        #expect(play.model.screen.next == nil)
        // Into it: offered. Back again, even within it: somebody wants to see this.
        jump(play, by: 30, at: 63, landingAt: 1450)
        #expect(play.model.screen.next?.startsIn == PlayerModel.nextStartsInCreditsAfter)
        jump(play, by: -5, at: 64, landingAt: 1445)
        #expect(play.model.screen.next == nil)
        for second in 1...8 { aSecond(play, at: 64.3 + Double(second)) }
        #expect(play.model.handOver == nil)
    }

    @Test func menuAfterAJumpToTheEndLetsTheRestPlay() async {
        let play = await playWithoutCredits()
        jump(play, by: 1410, at: 60, landingAt: 1450)
        aSecond(play, at: 61.3)
        // No bar came up with the jump; the seconds are what Menu answers.
        #expect(!play.model.screen.showsBar)
        #expect(play.model.menu())
        #expect(play.log.lines.contains("play: remote: Menu at 24:10: the rest plays on, the next episode waits for a press"))
        #expect(play.model.screen.next != nil && play.model.screen.next?.startsIn == nil && play.model.screen.next?.stays == nil)
        for second in 1...10 { aSecond(play, at: 61.3 + Double(second)) }
        #expect(play.model.handOver == nil)
        // A second Menu is not the model's: it leaves.
        #expect(!play.model.menu())
        // The centre still starts it.
        play.model.select()
        #expect(play.model.handOver?.heading == "Friends · S10 · E2")
        #expect(play.log.lines.contains("play: remote: next episode, from near the end at 24:10"))
    }

    @Test func aJumpWhileTheSecondsRunBeginsThemAgainAndTheEndDoesNotCountThemTwice() async {
        let play = await playInTheCredits()
        for second in 1...3 { aSecond(play, at: 61 + Double(second)) }
        #expect(play.model.screen.next?.startsIn == 2)
        // Somebody is looking for a place in the credits: five seconds again from where they land.
        jump(play, by: 60, at: 65, landingAt: 1460)
        #expect(play.model.screen.next?.startsIn == PlayerModel.nextStartsInCreditsAfter)
        aSecond(play, at: 66)
        aSecond(play, at: 67)
        #expect(play.model.screen.next?.startsIn == 3)
        // The file ends under them: its card goes on from three, not from five again.
        jump(play, by: 38, at: 67.2, landingAt: 1498)
        aSecond(play, at: 68)
        aSecond(play, at: 69)
        #expect(play.model.screen.next?.startsIn == 3)
        play.at(69.5, .position(1499.9))
        play.at(69.6, .endOfFile(true))
        #expect(play.model.screen.phase == .ended && play.model.screen.next?.startsIn == 3)
        #expect(play.log.lines.contains("play: next: Friends · S10 · E2 starts in 3 s"))
    }

    // MARK: the next episode kept ready

    /// What the server lists for the next episode: the 720p first, then
    /// the release this play runs from (`Friends.S10.1080p`).
    private let nextRows = [
        StreamRow(id: 0, delivery: .ownFile, source: "Home", resolution: "720P", release: "Friends.S10.720p",
                  url: URL(string: "https://server.test/e1.secret-token/file/b?s=zz99"), fileName: "Friends.S10E02.720p.mkv",
                  fileBytes: 900_000_000),
        StreamRow(id: 1, delivery: .ownFile, source: "Home", resolution: "1080P", release: "Friends.S10.1080p",
                  url: URL(string: "https://server.test/e1.secret-token/file/c?s=zz99"), fileName: "Friends.S10E02.1080p.mkv",
                  fileBytes: 1_800_000_000),
    ]

    private func whole(_ kept: EngineSample.Kept? = nil) -> EngineEvent {
        .sample(EngineSample(ahead: 60, localBytes: 1_815_664_880, sizeBytes: 1_815_664_880, complete: true,
                             durationKnown: true, connections: 1, kept: kept))
    }

    private func keeps(_ play: Play) -> [PlaybackRequest?] {
        play.engine.orders.compactMap { if case .keepReady(let request) = $0 { return .some(request) } else { return nil } }
    }

    @Test func onceTheNextEpisodeIsFetchedTheServerIsAskedAgainWhereThisOnesIntroIs() async {
        // The first episode played of a season: the server has no other to compare it with, and says so for good.
        // Fetching the next one gives it another.
        let rows = nextRows
        let skips = FakeSkipSource { asking in
            asking < 2 ? SkipTimes() : SkipTimes(intro: SkipTimes.Part(start: 100, end: 140, by: .sound, agreed: 1))
        }
        let play = seriesPlay(source: FakeStreamSource { _ in rows }, skips: skips)
        play.at(0, .duration(1300))
        play.playToPosition(60)
        await play.model.askingSkips?.value
        #expect(skips.asked.count == 1)
        play.at(108, whole())
        await play.model.preparing?.value
        #expect(play.log.lines.contains(
            "play: skip: the next episode is being fetched, which gives the server another to compare this one with: it is asked again"))
        // After the asking's usual twenty seconds, not at once.
        play.at(118, whole())
        #expect(skips.asked.count == 1)
        play.at(129, whole())
        await play.model.askingSkips?.value
        #expect(skips.asked.count == 2)
        #expect(play.log.lines.contains("play: skip: the intro is 1:40 to 2:20, from the server, by comparing the sound of the season's episodes"))
        // What it knows now is known: no third asking.
        play.at(150, whole())
        play.at(171, whole())
        #expect(skips.asked.count == 2)
    }

    @Test func aServerWithoutSuchAnAnswerIsNotAskedAgainWhenTheNextEpisodeIsFetched() async {
        let rows = nextRows
        let skips = FakeSkipSource { _ in nil }
        let play = seriesPlay(source: FakeStreamSource { _ in rows }, skips: skips)
        play.at(0, .duration(1300))
        play.playToPosition(60)
        await play.model.askingSkips?.value
        play.at(108, whole())
        await play.model.preparing?.value
        play.at(129, whole())
        play.at(150, whole())
        #expect(skips.asked.count == 1)
    }

    @Test func onceThisFileIsWholeTheNextEpisodeIsKeptReadyOnTheSameRelease() async {
        let asked = Counter()
        let rows = nextRows
        let play = seriesPlay(source: FakeStreamSource { playable in
            asked.bump()
            #expect(playable == .episode(seriesID: "tt0108778", season: 10, number: 2))
            return rows
        })
        play.at(0, .duration(100))
        play.playToPosition(99)
        await play.model.lookingAhead?.value
        // Not before this play's own file is whole: one connection at a time.
        #expect(play.model.preparing == nil && asked.value == 0)
        play.at(108, whole())
        await play.model.preparing?.value
        #expect(asked.value == 1)
        #expect(keeps(play) == [PlaybackRequest(playable: .episode(seriesID: "tt0108778", season: 10, number: 2), row: rows[1],
                                                heading: "Friends · S10 · E2", title: friends, episode: second)])
        #expect(play.log.lines.contains("play: next: keeping Friends · S10 · E2 ready: 1080P Friends.S10.1080p (the release last played, of 2)"))
        // Once per play, whatever comes after.
        play.at(109, whole(EngineSample.Kept(localBytes: 40_000_000, sizeBytes: 1_800_000_000, complete: false)))
        #expect(asked.value == 1 && keeps(play).count == 1)
        // The hand-over carries the version: the server is not asked again.
        play.at(110, .endOfFile(true))
        play.move(to: 111)
        play.model.playNext()
        #expect(play.model.handOver?.row == rows[1] && play.model.handOver?.rowWasPrepared == true)
        // Leaving at the end leaves the file for the play that takes it.
        play.model.close()
        #expect(keeps(play).count == 1 && play.engine.orders.last == .stop)
        #expect(play.log.lines.last?.contains("next kept ready: 38 of 1717 MiB") == true)
        #expect(play.log.lines.allSatisfy { !$0.contains("secret-token") && !$0.contains("http") })
    }

    @Test func leftInTheMiddleWhatWasKeptReadyIsRemoved() async {
        let rows = nextRows
        let play = seriesPlay(source: FakeStreamSource { _ in rows })
        play.at(0, .duration(1320))
        play.playToPosition(40)
        await play.model.lookingAhead?.value
        play.at(50, whole())
        await play.model.preparing?.value
        #expect(keeps(play).count == 1)
        play.move(to: 52)
        play.model.close()
        // The next episode's file gives way to this one's: what comes next is this file again.
        #expect(play.engine.orders.suffix(2) == [.keepReady(nil), .stopKeepingFile])
        #expect(play.log.lines.contains("play: next: left before the end, what was kept ready is removed"))
        #expect(play.log.lines.last?.contains("file kept: whole (1732 MiB)") == true)
        #expect(play.log.lines.last?.contains("next not kept: left before the end") == true)
    }

    @Test func leftForTheNextEpisodeFromTheBarItIsWatchedWhereverThatWasAndWhatWasKeptReadyStays() async {
        let rows = nextRows
        let play = seriesPlay(source: FakeStreamSource { _ in rows })
        play.at(0, .duration(1320))
        play.playToPosition(40)
        await play.model.lookingAhead?.value
        play.at(50, whole())
        await play.model.preparing?.value
        #expect(keeps(play).count == 1)
        // Twenty-one minutes before the end: left with Menu, this would be come back to.
        play.move(to: 52)
        play.model.showControls()
        play.model.press(.nextEpisode)
        #expect(play.model.handOver?.row == rows[1] && play.model.handOver?.rowWasPrepared == true)
        #expect(play.log.lines.contains("play: next: this episode counts as watched: somebody went on from it"))
        play.model.close()
        #expect(play.resume.entry(of: episode)?.watched == true)
        #expect(play.resume.entry(of: episode)?.resumePosition == nil)
        // The file kept ready is the one the hand-over plays: it stays.
        #expect(keeps(play).count == 1 && play.engine.orders.last == .stop)
        #expect(!play.log.lines.contains("play: next: left before the end, what was kept ready is removed"))
    }

    @Test func nextEpisodePressedInTheFirstSecondsCountsTooAndMenuThereStillChangesNothing() async {
        // "Next episode" ten seconds in: done with this one, though a play left there keeps nothing.
        let play = seriesPlay()
        play.at(0, .duration(1320))
        play.playToPosition(10)
        await play.model.lookingAhead?.value
        play.model.showControls()
        play.model.press(.nextEpisode)
        play.model.close()
        #expect(play.resume.entry(of: episode)?.watched == true)
        // Left with Menu at the same place: nothing is kept of it.
        let left = seriesPlay()
        left.at(0, .duration(1320))
        left.playToPosition(10)
        await left.model.lookingAhead?.value
        left.model.close()
        #expect(left.resume.entry(of: episode) == nil)
    }

    @Test func leftInTheCreditsWhatWasKeptReadyStays() async {
        let rows = nextRows
        let play = seriesPlay(source: FakeStreamSource { _ in rows })
        play.at(0, .duration(100))
        play.playToPosition(50) // the last minute: it counts as watched
        await play.model.lookingAhead?.value
        play.at(60, whole())
        await play.model.preparing?.value
        play.move(to: 62)
        play.model.close()
        #expect(keeps(play).count == 1 && play.engine.orders.last == .stop)
    }

    @Test func whenTheServerCannotBeAskedNothingIsKeptAndTheNextEpisodeStartsAsAnyPlay() async {
        let play = seriesPlay(source: FakeStreamSource { _ in throw Failure("The server did not answer within 60 s.") })
        play.at(0, .duration(100))
        play.playToPosition(99)
        await play.model.lookingAhead?.value
        play.at(108, whole())
        await play.model.preparing?.value
        #expect(keeps(play).isEmpty)
        #expect(play.log.lines.contains("play: next: the server could not be asked, nothing is kept ready: The server did not answer within 60 s."))
        play.at(110, .endOfFile(true))
        play.model.playNext()
        #expect(play.model.handOver?.episode?.number == 2 && play.model.handOver?.row == nil)
        play.model.close()
        #expect(keeps(play).isEmpty)
    }

    @Test func aVersionKeptReadyThatGotNothingInItsTimeIsDroppedAtTheHandOverAndTheServerIsAskedAgain() async {
        // As it once happened: the list for the next episode was made while
        // what the server asks did not answer, and the release taken from
        // it never came, in the twenty-three minutes the episode played.
        let rows = nextRows
        let play = seriesPlay(source: FakeStreamSource { _ in rows })
        play.at(0, .duration(1320))
        play.playToPosition(40)
        await play.model.lookingAhead?.value
        play.at(50, whole())
        await play.model.preparing?.value
        #expect(keeps(play).count == 1)
        let nothing = EngineSample.Kept(localBytes: 0, sizeBytes: nil, complete: false)
        play.at(51, whole(nothing))
        play.at(1320, whole(nothing))
        play.at(1321, .endOfFile(true))
        play.move(to: 1326)
        play.model.playNext()
        #expect(play.model.handOver?.episode == second)
        #expect(play.model.handOver?.row == nil && play.model.handOver?.rowWasPrepared == false)
        #expect(keeps(play).count == 2 && keeps(play).last == .some(nil))
        #expect(play.log.lines.contains("play: next: nothing of the version kept ready for it reached this device in 60 s and more: "
                + "it is dropped, and the server is asked again"))
        play.model.close()
        // Removed once, and the summary says what became of it.
        #expect(keeps(play).count == 2 && play.engine.orders.last == .stop)
        #expect(play.log.lines.last?.contains("next not kept: nothing of it had arrived") == true)
    }

    @Test func oneThatTheShelfRemovedHasNothingEither() async {
        let rows = nextRows
        let play = seriesPlay(source: FakeStreamSource { _ in rows })
        play.at(0, .duration(1320))
        play.playToPosition(40)
        await play.model.lookingAhead?.value
        play.at(50, whole())
        await play.model.preparing?.value
        play.at(200, whole(nil))
        play.move(to: 201)
        play.model.showControls()
        play.model.press(.nextEpisode)
        #expect(play.model.handOver?.episode == second && play.model.handOver?.row == nil)
    }

    @Test func aVersionKeptReadyIsCarriedWhileItHasBytesOrHasNotHadItsTime() async {
        let rows = nextRows
        // A trickle is something: the version is carried, and its play gives it its own minute.
        let trickle = seriesPlay(source: FakeStreamSource { _ in rows })
        trickle.at(0, .duration(1320))
        trickle.playToPosition(40)
        await trickle.model.lookingAhead?.value
        trickle.at(50, whole())
        await trickle.model.preparing?.value
        trickle.at(400, whole(EngineSample.Kept(localBytes: 70_000, sizeBytes: 1_800_000_000, complete: false)))
        trickle.move(to: 401)
        trickle.model.playNext()
        #expect(trickle.model.handOver?.row == rows[1] && trickle.model.handOver?.rowWasPrepared == true)
        #expect(keeps(trickle).count == 1)
        // Nothing yet, fifty-nine seconds after it was taken: not yet its time.
        let early = seriesPlay(source: FakeStreamSource { _ in rows })
        early.at(0, .duration(1320))
        early.playToPosition(40)
        await early.model.lookingAhead?.value
        early.at(50, whole())
        await early.model.preparing?.value
        early.at(109, whole(EngineSample.Kept(localBytes: 0, sizeBytes: nil, complete: false)))
        early.model.playNext()
        #expect(early.model.handOver?.row == rows[1] && early.model.handOver?.rowWasPrepared == true)
        #expect(keeps(early).count == 1)
    }

    @Test func nothingIsKeptReadyBesideAFileInPartsOrAfterAFilm() async {
        let asked = Counter()
        let rows = nextRows
        let play = seriesPlay(source: FakeStreamSource { _ in
            asked.bump()
            return rows
        })
        play.at(0.3, .duration(100))
        play.at(0.8, .firstFrame)
        play.at(0.8, .position(0))
        play.at(1, .paused(false))
        play.at(1.04, .position(0.04))
        await play.model.lookingAhead?.value
        play.at(5, .sample(EngineSample(ahead: 90, localBytes: 20_000_000_000, sizeBytes: 90_000_000_000, inParts: true, resting: true, durationKnown: true)))
        #expect(play.model.screen.localFraction == nil)
        #expect(play.model.preparing == nil && asked.value == 0)
        let film = self.play()
        film.at(0, .duration(100))
        film.playToPosition(50)
        film.at(60, whole())
        #expect(film.model.preparing == nil)
    }

    // MARK: the playback tap

    @Test func theServerIsToldOnceWhenThePictureFirstMoves() async {
        let play = play()
        play.at(0.8, .firstFrame)
        play.at(1, .sample(EngineSample(ahead: 2, sizeBytes: 1_000, durationKnown: true)))
        #expect(play.model.telling == nil) // not while the gate holds the first frame
        play.playToPosition(5)
        await play.model.telling?.value
        #expect(play.tap.told.map(\.heading) == ["Friends · S10 · E1"])
        #expect(play.log.lines.contains("play: the server was told that this plays"))
        // A seek and what plays after it is the same play.
        play.move(to: 14)
        play.model.seek(by: 60)
        play.at(14.1, .position(65))
        play.at(14.2, .seekLanded)
        play.at(15, .position(65.04))
        #expect(play.tap.told.count == 1)
    }

    @Test func aTapThatFailsIsALineInTheLogAndThePlayGoesOn() async {
        let play = Play(episode: episode, t0: t0, tap: FakePlaybackTap(failing: Failure("The server did not answer within 10 s.")))
        play.playToPosition(5)
        await play.model.telling?.value
        #expect(play.log.lines.contains("play: the server was not told that this plays: The server did not answer within 10 s."))
        #expect(play.model.screen.phase == .playing)
    }

    // MARK: the log

    @Test func theSummaryCountsThePlayAndTheLogNeverHoldsAURL() {
        let play = play()
        play.at(0, .duration(1682))
        play.playToPosition(5)
        play.at(13.6, .pulse(readBlocked: true, waitingOn: "the link"))
        play.at(15, .position(5.04))
        play.move(to: 16)
        play.model.close()
        let summary = play.log.lines.last ?? ""
        #expect(summary.hasPrefix("play: summary: Friends · S10 · E1 · first frame 0.8 s · playing at 8.0 s with 21 s ahead · stalls 1 (2.0 s)"))
        #expect(play.log.lines.first == "play: open Friends · S10 · E1: 1080P · Friends.S10.1080p · Home")
        #expect(play.log.lines.allSatisfy { !$0.contains("secret-token") && !$0.contains("http") })
    }

    @Test func runPlaysUntilTheEngineStops() async {
        let engine = FakePlaybackEngine()
        let log = RecordingLog()
        let row = StreamRow(id: 0, delivery: .ownFile, source: "Home", release: "Friends.S10.1080p")
        let model = PlayerModel(request: PlaybackRequest(playable: episode, row: row, heading: "Friends"),
                                engine: engine, host: FakePlaybackHost(), display: FakeDisplay(), history: MemoryWatchHistory(),
                                choices: MemoryTrackChoices(), looks: MemorySubtitleLook(), catalogue: FakeCatalogue(),
                                source: FakeStreamSource { _ in [] }, tap: FakePlaybackTap(), skips: FakeSkipSource(), next: NextTogether(keeping: FakeNext.following(in: FakeCatalogue()), profile: "ana", log: RecordingLog()), log: log)
        let running = Task { await model.run() }
        while engine.orders.isEmpty { await Task.yield() }
        engine.send(.note("dl: open #1 from byte 0 (start)"), at: t0)
        while !log.lines.contains("play: dl: open #1 from byte 0 (start)") { await Task.yield() }
        model.close()
        await running.value
        #expect(engine.orders.last == .stop)
    }
}
