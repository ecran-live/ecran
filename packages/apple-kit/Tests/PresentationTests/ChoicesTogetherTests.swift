import Domain
import Foundation
@testable import Presentation
import Testing
import TestSupport

/// What a profile chose on this device, kept together with a server's:
/// what is told, when, and what is taken from an answer.
private let choicesT0 = Date(timeIntervalSince1970: 1_897_000_000)

@Suite struct ChoicesTogetherTests {
    private static var t0: Date { choicesT0 }
    private static let large = SubtitleLook(size: .large, hasBackground: true)

    private final class Clock: @unchecked Sendable {
        private let lock = NSLock()
        private var value = choicesT0
        var now: Date { lock.withLock { value } }
        func advance(_ seconds: TimeInterval) { lock.withLock { value = value.addingTimeInterval(seconds) } }
    }

    private final class Rig: @unchecked Sendable {
        let server: FakeChoices
        let tracks: MemoryTrackChoices
        let look: MemorySubtitleLook
        let language: MemorySubtitleLanguage
        let intros: MemoryIntroSkipping
        let kept: MemoryChoiceTelling
        let log = RecordingLog()
        let clock: Clock
        let together: ChoicesTogether

        init(server: FakeChoices = FakeChoices(), kept: MemoryChoiceTelling = MemoryChoiceTelling(), clock: Clock = Clock(), from other: Rig? = nil) {
            self.server = server
            self.clock = clock
            self.kept = kept
            tracks = other?.tracks ?? MemoryTrackChoices { clock.now }
            look = other?.look ?? MemorySubtitleLook()
            language = other?.language ?? MemorySubtitleLanguage()
            intros = other?.intros ?? MemoryIntroSkipping()
            together = ChoicesTogether(keeping: server, profile: "everyone", tracks: tracks, look: look, language: language, intros: intros, kept: kept,
                                       log: log) { clock.now }
        }

        /// The titles tracks are chosen for here, with the sound's language.
        var chosen: [String] { tracks.kept().sorted { $0.titleID < $1.titleID }.map { "\($0.titleID) \($0.choice.audio?.language ?? "-")" } }

        func said(_ line: String) -> Bool { log.lines.contains { $0.hasPrefix("choices: \(line)") } }
    }

    private static func heard(_ id: String, _ language: String, ago: TimeInterval, from now: Date = choicesT0) -> KeptTrackChoice {
        KeptTrackChoice(titleID: id, choice: TrackChoice(audio: TrackWish(language: language)), at: now.addingTimeInterval(-ago))
    }

    private static func changed(_ choices: Choices, mark: String = "k-1", whole: Bool = false) -> Result<ChoicesChanged, any Error> {
        .success(ChoicesChanged(choices: choices, mark: mark, whole: whole))
    }

    /// What a play or the settings do reaches the actor behind it: a test
    /// waits for that, and then for what was to be told.
    private func settle(_ rig: Rig) async {
        for _ in 0..<20 { await Task.yield() }
        try? await Task.sleep(for: .milliseconds(20))
        await rig.together.settled()
    }

    // MARK: telling

    /// What a device chose before the server kept any goes up once: the
    /// tracks with the moments they were chosen at, so many titles at
    /// once, and of the other three what somebody chose away from what an
    /// app begins with, as chosen now.
    @Test func whatADeviceChoseBeforeGoesUpOnce() async {
        let rig = Rig(server: FakeChoices(tracksAtOnce: 2))
        for (index, id) in ["tt0000003", "tt0000002", "tt0000001", "a-file"].enumerated() {
            rig.tracks.take(Self.heard(id, "en", ago: Double(index + 1) * 100))
        }
        rig.look.keep(Self.large)
        rig.intros.keep(true)
        await rig.together.look()
        #expect(rig.server.told == [
            Choices(look: .init(Self.large, at: Self.t0), skipsIntros: .init(true, at: Self.t0),
                    tracks: [Self.heard("tt0000001", "en", ago: 300), Self.heard("tt0000002", "en", ago: 200)]),
            Choices(tracks: [Self.heard("tt0000003", "en", ago: 100)]),
        ])
        #expect(rig.server.marks == [nil])
        let told = ChoiceTelling.Moment(at: Self.t0, told: true)
        #expect(rig.kept.load() == ChoiceTelling(server: "a-server", mark: "0", look: told, intros: told, tracksToldUpTo: Self.t0.addingTimeInterval(-100)))
        // Nothing changed here since: nothing is told again.
        rig.clock.advance(120)
        await rig.together.look()
        #expect(rig.server.told.count == 2 && rig.server.marks == [nil, "0"])
    }

    /// What is chosen through the stores a play and the settings are
    /// handed is so here at once and told behind, each by itself with a
    /// moment of its own.
    @Test func aChoiceIsSoHereAtOnceAndToldBehindEachByItself() async {
        let rig = Rig()
        await rig.together.look()
        #expect(rig.server.told.isEmpty)
        rig.clock.advance(10)
        rig.together.look.keep(Self.large)
        #expect(rig.look.look() == Self.large && rig.together.look.look() == Self.large)
        await settle(rig)
        #expect(rig.server.told == [Choices(look: .init(Self.large, at: Self.t0.addingTimeInterval(10)))])
        rig.clock.advance(10)
        rig.together.language.keep(.language("ro"))
        await settle(rig)
        rig.clock.advance(10)
        rig.together.intros.keep(true)
        rig.together.tracks.keep(TrackChoice(audio: TrackWish(language: "ja")), for: "tt0063350")
        await settle(rig)
        #expect(rig.language.language() == .language("ro") && rig.intros.skipsByItself() && rig.together.tracks.choice(for: "tt0063350")?.audio?.language == "ja")
        #expect(rig.server.told.dropFirst() == [
            Choices(subtitles: .init(.language("ro"), at: Self.t0.addingTimeInterval(20))),
            Choices(skipsIntros: .init(true, at: Self.t0.addingTimeInterval(30)), tracks: [Self.heard("tt0063350", "ja", ago: -30)]),
        ])
        // Back to what an app begins with is a choice too, and is told.
        rig.clock.advance(10)
        rig.together.look.forget()
        rig.together.language.forget()
        rig.together.intros.forget()
        await settle(rig)
        // In as many tellings as it took: each as chosen now.
        let last = rig.server.told.dropFirst(3)
        #expect(last.compactMap(\.look) == [.init(.standard, at: Self.t0.addingTimeInterval(40))])
        #expect(last.compactMap(\.subtitles) == [.init(.standard, at: Self.t0.addingTimeInterval(40))])
        #expect(last.compactMap(\.skipsIntros) == [.init(false, at: Self.t0.addingTimeInterval(40))] && last.allSatisfy { $0.tracks.isEmpty })
        #expect(rig.kept.load().look == .init(at: Self.t0.addingTimeInterval(40), told: true))
    }

    /// Clearing is one word that names no title, said first and by
    /// itself; what is chosen after it is told after it.
    @Test func clearingIsSaidFirstAndByItself() async {
        let rig = Rig()
        rig.together.tracks.keep(TrackChoice(audio: TrackWish(language: "en")), for: "tt0063350")
        await settle(rig)
        rig.clock.advance(60)
        rig.together.tracks.forgetAll()
        #expect(rig.chosen.isEmpty)
        rig.clock.advance(1)
        rig.together.tracks.keep(TrackChoice(audio: TrackWish(language: "ro")), for: "tt0108778")
        await settle(rig)
        #expect(rig.server.told.dropFirst() == [Choices(cleared: Self.t0.addingTimeInterval(60)), Choices(tracks: [Self.heard("tt0108778", "ro", ago: -61)])])
        #expect(rig.kept.load().cleared == .init(at: Self.t0.addingTimeInterval(60), told: true))
    }

    /// What could not be told is told at the next chance, by an app that
    /// was opened again in between; a guest told to wait tells later.
    @Test func whatCouldNotBeToldIsToldLater() async {
        let kept = MemoryChoiceTelling()
        let clock = Clock()
        let down = Rig(server: FakeChoices(refusals: (1...9).map { _ in Failure("The server did not answer.") }), kept: kept, clock: clock)
        down.together.look.keep(Self.large)
        down.together.tracks.keep(TrackChoice(audio: TrackWish(language: "en")), for: "tt0063350")
        await settle(down)
        clock.advance(30)
        down.together.tracks.forgetAll()
        await settle(down)
        clock.advance(30)
        down.together.tracks.keep(TrackChoice(audio: TrackWish(language: "ro")), for: "tt0108778")
        await settle(down)
        #expect(down.server.told.isEmpty && down.said("the server was not told what was chosen: The server did not answer."))
        #expect(kept.load().look == .init(at: Self.t0, told: false) && kept.load().cleared == .init(at: Self.t0.addingTimeInterval(30), told: false))
        // The app is opened again, and the server answers; then a guest's
        // server says to wait.
        clock.advance(600)
        let up = Rig(server: FakeChoices(refusals: [StandingRefusal.busy]), kept: kept, clock: clock, from: down)
        await up.together.look()
        #expect(up.server.told.isEmpty && up.said("the server was not told what was chosen: a guest told more than a guest may."))
        clock.advance(120)
        await up.together.look()
        #expect(up.server.told == [
            Choices(cleared: Self.t0.addingTimeInterval(30)),
            Choices(look: .init(Self.large, at: Self.t0), tracks: [Self.heard("tt0108778", "ro", ago: -60)]),
        ])
    }

    /// A language a server has no word for stays this device's, and is
    /// not asked about again.
    @Test func aLanguageTheServerHasNoWordForStaysHere() async {
        let rig = Rig()
        rig.together.language.keep(.language("no-such"))
        await settle(rig)
        rig.clock.advance(120)
        await rig.together.look()
        #expect(rig.server.told.isEmpty && rig.language.language() == .language("no-such"))
        #expect(rig.kept.load().subtitles == .init(at: Self.t0, told: true))
    }

    // MARK: looking

    /// What another device chose is taken where it is later than what
    /// this device has, each by itself; it is not told back.
    @Test func whatAnotherDeviceChoseIsTakenWhereItIsLater() async {
        let said = Choices(subtitles: .init(.language("ro"), at: Self.t0.addingTimeInterval(-30)), look: .init(SubtitleLook(size: .small), at: Self.t0.addingTimeInterval(-3600)),
                           skipsIntros: .init(true, at: Self.t0.addingTimeInterval(-30)),
                           tracks: [Self.heard("tt0000001", "ja", ago: 30), Self.heard("tt0000002", "ja", ago: 3600), Self.heard("tt0000003", "ja", ago: 30)])
        let server = FakeChoices(answers: [Self.changed(said, mark: "k-5"), Self.changed(Choices(), mark: "k-5")])
        let chosen = ChoiceTelling.Moment(at: Self.t0.addingTimeInterval(-600), told: true)
        let rig = Rig(server: server, kept: MemoryChoiceTelling(ChoiceTelling(server: "a-server", mark: "k-4", subtitles: chosen, look: chosen,
                                                                                tracksToldUpTo: Self.t0)))
        rig.language.keep(.language("de"))
        rig.look.keep(Self.large)
        rig.tracks.take(Self.heard("tt0000001", "en", ago: 600))
        rig.tracks.take(Self.heard("tt0000002", "en", ago: 600))
        let outcome = await rig.together.look()
        #expect(outcome == ChoicesTogether.Outcome(taken: 4, knownHere: 2) && outcome.changedTheChoices)
        #expect(rig.language.language() == .language("ro") && rig.look.look() == Self.large && rig.intros.skipsByItself())
        #expect(rig.chosen == ["tt0000001 ja", "tt0000002 en", "tt0000003 ja"])
        #expect(rig.server.told.isEmpty && rig.server.marks == ["k-4"])
        let kept = rig.kept.load()
        #expect(kept.mark == "k-5" && kept.subtitles == .init(at: Self.t0.addingTimeInterval(-30), told: true) && kept.look == chosen)
        #expect(kept.intros == .init(at: Self.t0.addingTimeInterval(-30), told: true))
        // An app that is opened again does not tell them back either.
        rig.clock.advance(120)
        let later = Rig(server: FakeChoices(answers: [Self.changed(Choices(), mark: "k-5")]), kept: rig.kept, clock: rig.clock, from: rig)
        await later.together.look()
        #expect(later.server.told.isEmpty)
    }

    /// What was cleared on another device goes here: every track chosen
    /// up to then, and none chosen after it.
    @Test func whatWasClearedElsewhereGoesHere() async {
        let server = FakeChoices(answers: [Self.changed(Choices(cleared: Self.t0.addingTimeInterval(-60), tracks: [Self.heard("tt0000004", "ko", ago: 30)]), mark: "k-6")])
        let rig = Rig(server: server, kept: MemoryChoiceTelling(ChoiceTelling(server: "a-server", mark: "k-5", tracksToldUpTo: Self.t0)))
        rig.tracks.take(Self.heard("tt0000001", "en", ago: 600))
        rig.tracks.take(Self.heard("tt0000002", "en", ago: 61))
        rig.tracks.take(Self.heard("tt0000003", "en", ago: 10))
        rig.look.keep(Self.large)
        let outcome = await rig.together.look()
        #expect(outcome == ChoicesTogether.Outcome(taken: 1, cleared: true))
        #expect(rig.chosen == ["tt0000003 en", "tt0000004 ko"] && rig.look.look() == Self.large)
        #expect(rig.kept.load().cleared == .init(at: Self.t0.addingTimeInterval(-60), told: true) && rig.server.told.isEmpty)
        #expect(rig.said("1 taken from the server since the last look, 0 known here already; what was chosen for the titles was cleared on another device"))
        // Cleared here later than a server says tracks were chosen: they are not taken.
        let stale = FakeChoices(answers: [Self.changed(Choices(tracks: [Self.heard("tt0000009", "fr", ago: 300, from: Self.t0.addingTimeInterval(200))]), mark: "k-7")])
        rig.clock.advance(120)
        let again = Rig(server: stale, kept: rig.kept, clock: rig.clock, from: rig)
        again.together.tracks.forgetAll()
        await settle(again)
        rig.clock.advance(80)
        let after = await again.together.look(anyway: true)
        #expect(after == ChoicesTogether.Outcome(knownHere: 1) && again.chosen.isEmpty)
    }

    /// A server that does not know this device's mark began anew, or lost
    /// what it had: it is told everything this device has, but for what it
    /// said this very moment.
    @Test func aServerThatLostItsMarkIsToldEverything() async {
        let said = Choices(subtitles: .init(.language("ro"), at: Self.t0.addingTimeInterval(-30)))
        let server = FakeChoices(answers: [Self.changed(said, mark: "n-1", whole: true), Self.changed(Choices(), mark: "n-2")])
        let chosen = ChoiceTelling.Moment(at: Self.t0.addingTimeInterval(-600), told: true)
        let rig = Rig(server: server, kept: MemoryChoiceTelling(ChoiceTelling(server: "a-server", mark: "k-7", subtitles: chosen, look: chosen, cleared: chosen,
                                                                                tracksToldUpTo: Self.t0)))
        rig.look.keep(Self.large)
        rig.tracks.take(Self.heard("tt0000001", "en", ago: 100))
        await rig.together.look()
        await settle(rig)
        #expect(rig.server.told == [
            Choices(cleared: Self.t0.addingTimeInterval(-600)),
            Choices(look: .init(Self.large, at: Self.t0.addingTimeInterval(-600)), tracks: [Self.heard("tt0000001", "en", ago: 100)]),
        ])
        #expect(rig.language.language() == .language("ro") && rig.kept.load().mark == "n-1")
        #expect(rig.said("the server did not know where this device had read to"))
    }

    /// Another server is told what this device has as a first one is; and
    /// looks are a minute apart at the least.
    @Test func anotherServerIsToldAnewAndLooksAreAMinuteApart() async {
        let chosen = ChoiceTelling.Moment(at: Self.t0.addingTimeInterval(-600), told: true)
        let rig = Rig(server: FakeChoices(server: "another-server"),
                      kept: MemoryChoiceTelling(ChoiceTelling(server: "a-server", mark: "k-7", look: chosen, tracksToldUpTo: Self.t0)))
        rig.look.keep(Self.large)
        rig.tracks.take(Self.heard("tt0000001", "en", ago: 100))
        await rig.together.look()
        #expect(rig.server.told == [Choices(look: .init(Self.large, at: Self.t0), tracks: [Self.heard("tt0000001", "en", ago: 100)])])
        #expect(rig.server.marks == [nil] && rig.kept.load().server == "another-server")
        rig.clock.advance(30)
        await rig.together.look()
        #expect(rig.server.marks.count == 1)
        await rig.together.look(anyway: true)
        #expect(rig.server.marks.count == 2)
    }
}
