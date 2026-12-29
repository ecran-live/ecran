import Domain
import Foundation
@testable import Presentation
import Testing
import TestSupport

/// Where a profile's films stand on this device, kept together with a
/// server's: what is told, when, and what is taken from an answer.
private let standingsT0 = Date(timeIntervalSince1970: 1_897_000_000)

@Suite struct StandingsTogetherTests {
    private static var t0: Date { standingsT0 }
    private static let film = Title(id: "tt0063350", kind: .film, name: "A film")
    private static let series = Title(id: "tt0108778", kind: .series, name: "A series")
    private static let filmPlay = Playable.film(titleID: film.id)

    private static func episode(_ number: Int) -> Playable { .episode(seriesID: series.id, season: 1, number: number) }

    private final class Clock: @unchecked Sendable {
        private let lock = NSLock()
        private var value = standingsT0
        var now: Date {
            get { lock.withLock { value } }
            set { lock.withLock { value = newValue } }
        }

        func advance(_ seconds: TimeInterval) { lock.withLock { value = value.addingTimeInterval(seconds) } }
    }

    private final class Rig: @unchecked Sendable {
        let server: FakeStandings
        let own: MemoryWatchHistory
        let kept: MemoryStandingTelling
        let log = RecordingLog()
        let clock = Clock()
        let together: StandingsTogether

        init(server: FakeStandings = FakeStandings(), history: [WatchEntry] = [], kept: StandingTelling = StandingTelling(),
             catalogue: FakeCatalogue? = nil) {
            self.server = server
            own = MemoryWatchHistory(history)
            self.kept = MemoryStandingTelling(kept)
            let clock = clock
            // The catalogue lists three episodes of the series.
            let listed = catalogue ?? FakeCatalogue(onDetail: { asked in
                let title = asked.kind == .film ? StandingsTogetherTests.film : StandingsTogetherTests.series
                let episodes = asked.kind == .film ? [] : (1...3).map { Episode(seriesID: StandingsTogetherTests.series.id, season: 1, number: $0, name: "Episode \($0)") }
                return TitleDetail(title: title, episodes: episodes)
            })
            together = StandingsTogether(keeping: server, profile: "everyone", history: own, kept: self.kept, catalogue: listed, log: log) { clock.now }
        }

        /// What the server was told, each tell as its titles' ids with how they stand.
        var told: [[String]] {
            server.told.map { $0.map(StandingsTogetherTests.words) }
        }

        func said(_ line: String) -> Bool { log.lines.contains { $0.hasPrefix("places: \(line)") } }
    }

    private static func words(_ standing: Standing) -> String {
        let name: String
        switch standing.playable {
        case .film(let id): name = id
        case .episode(_, _, let number): name = "e\(number)"
        }
        switch standing.state {
        case .left(let position, _): return "\(name) left \(Int(position))"
        case .watched: return "\(name) watched"
        case .forgotten: return "\(name) forgotten"
        }
    }

    private static func left(_ playable: Playable, at position: Double, ago: TimeInterval, from now: Date = standingsT0) -> WatchEntry {
        WatchEntry(playable: playable, title: playable == filmPlay ? film : series, position: position, duration: 6000, at: now.addingTimeInterval(-ago))
    }

    private static func standing(_ playable: Playable, _ state: Standing.State, ago: TimeInterval, from now: Date = standingsT0) -> Standing {
        Standing(playable: playable, state: state, at: now.addingTimeInterval(-ago))
    }

    private static func changed(_ standings: [Standing], mark: String = "k-1", whole: Bool = false) -> Result<StandingsChanged, any Error> {
        .success(StandingsChanged(standings: standings, mark: mark, whole: whole))
    }

    // MARK: telling

    /// What a device knew before the server did goes up once: the oldest
    /// first, so many at once, and nothing of it a second time.
    @Test func tellingNowHasToldEverythingByTheTimeItAnswersAndGivesUpWhereTheServerRefuses() async {
        // Whoever asks the server right after what it makes of the places waits for this.
        let rig = Rig(history: [Self.left(Self.filmPlay, at: 600, ago: 60), Self.left(Self.episode(1), at: 300, ago: 30)])
        await rig.together.tellNow()
        #expect(rig.told == [["tt0063350 left 600", "e1 left 300"]])
        // With nothing new to tell, nobody is told again.
        await rig.together.tellNow()
        #expect(rig.told.count == 1)
        // A server that cannot be told is given up on, and told at the next chance.
        let refusing = Rig(server: FakeStandings(refusals: [Failure("The server did not answer.")]), history: [Self.left(Self.filmPlay, at: 600, ago: 60)])
        await refusing.together.tellNow()
        #expect(refusing.told.isEmpty && refusing.said("the server was not told"))
        await refusing.together.tellNow()
        #expect(refusing.told == [["tt0063350 left 600"]])
    }

    @Test func whatADeviceAlreadyHasGoesUpOnce() async {
        let history = [Self.left(Self.episode(1), at: 100, ago: 300), Self.left(Self.episode(2), at: 200, ago: 200), Self.left(Self.filmPlay, at: 300, ago: 100),
                       // A position kept before there was a history has no length, and says nothing a server keeps.
                       WatchEntry(playable: Self.episode(3), position: 50, duration: 0, at: Self.t0.addingTimeInterval(-50)),
                       // A file played by its address is known by no id of the catalogue's.
                       WatchEntry(playable: .film(titleID: "a-file"), position: 50, duration: 100, at: Self.t0.addingTimeInterval(-10))]
        let rig = Rig(server: FakeStandings(atOnce: 2), history: history)
        await rig.together.look()
        #expect(rig.told == [["e1 left 100", "e2 left 200"], ["tt0063350 left 300"]])
        #expect(rig.server.marks == [nil])
        #expect(rig.kept.load() == StandingTelling(server: "a-server", mark: "0", toldUpTo: Self.t0.addingTimeInterval(-10)))
        // Nothing changed here since: nothing is told again, and the mark is said back.
        await rig.together.look(anyway: true)
        #expect(rig.told.count == 2 && rig.server.marks == [nil, "0"])
    }

    /// What is recorded through the history the screens are handed is so
    /// here at once, and told behind: at once the first time and when it
    /// is finished, and now and again while it plays.
    @Test func aPlayIsToldNowAndAgainAndNeverWaitedFor() async {
        let rig = Rig()
        let told = rig.together.told
        told.record(Self.left(Self.filmPlay, at: 40, ago: 0))
        #expect(rig.own.entry(of: Self.filmPlay)?.position == 40)
        await settle(rig)
        #expect(rig.told == [["tt0063350 left 40"]])
        for seconds in [10.0, 20] {
            rig.clock.advance(10)
            told.record(Self.left(Self.filmPlay, at: 40 + seconds, ago: 0, from: rig.clock.now))
        }
        await settle(rig)
        #expect(rig.told.count == 1 && rig.own.entry(of: Self.filmPlay)?.position == 60)
        rig.clock.advance(10)
        told.record(Self.left(Self.filmPlay, at: 70, ago: 0, from: rig.clock.now))
        await settle(rig)
        #expect(rig.told == [["tt0063350 left 40"], ["tt0063350 left 70"]])
        // Finished a moment later: that is told at once.
        rig.clock.advance(5)
        told.record(WatchEntry(playable: Self.filmPlay, title: Self.film, position: 0, duration: 6000, watched: true, at: rig.clock.now))
        await settle(rig)
        #expect(rig.told.last == ["tt0063350 watched"])
        #expect(told.entries() == rig.own.entries() && told.entry(of: Self.filmPlay)?.watched == true)
    }

    /// What this device's own play left says that it played here, so that
    /// the server's history has a line of it; what the device knew before
    /// it met the server does not, and neither does what it was told by
    /// the server.
    @Test func whatThisDevicesOwnPlayLeftSaysSoAndNothingElseDoes() async {
        let server = FakeStandings(answers: [Self.changed([Self.standing(Self.episode(2), .left(position: 700, duration: 6000), ago: 5)], mark: "k-2")])
        let rig = Rig(server: server, history: [Self.left(Self.episode(1), at: 100, ago: 300)])
        func here() -> [String] { rig.server.told.flatMap { $0 }.map { Self.words($0) + ($0.here ? ", here" : "") } }
        await rig.together.look()
        #expect(here() == ["e1 left 100"] && rig.own.entry(of: Self.episode(2))?.position == 700)
        let told = rig.together.told
        rig.clock.advance(10)
        told.record(Self.left(Self.filmPlay, at: 40, ago: 0, from: rig.clock.now))
        await settle(rig)
        #expect(here() == ["e1 left 100", "tt0063350 left 40, here"])
        // Told, it is kept as untold no longer.
        #expect(rig.kept.load().played.isEmpty)
        // The episode the server told of is played here now: that is this
        // device's own play, and says so.
        rig.clock.advance(40)
        told.record(Self.left(Self.episode(2), at: 730, ago: 0, from: rig.clock.now))
        await settle(rig)
        #expect(here().last == "e2 left 730, here")
    }

    /// A play whose word could not be told is still a play when it is told
    /// later, by an app that was opened again in between; taken out here,
    /// or stood over by another device's later play, it is none.
    @Test func aPlayThatCouldNotBeToldIsStillAPlayLater() async {
        let kept = MemoryStandingTelling()
        let own = MemoryWatchHistory([])
        let clock = Clock()
        func together(_ server: FakeStandings) -> StandingsTogether {
            StandingsTogether(keeping: server, profile: "everyone", history: own, kept: kept, catalogue: FakeCatalogue(onDetail: { TitleDetail(title: $0) }),
                              log: RecordingLog()) { clock.now }
        }
        let down = FakeStandings(refusals: (1...5).map { _ in Failure("The server did not answer.") })
        let first = together(down)
        first.told.record(Self.left(Self.filmPlay, at: 40, ago: 0))
        first.told.record(Self.left(Self.episode(1), at: 50, ago: 0))
        await first.settled()
        try? await Task.sleep(for: .milliseconds(50))
        await first.settled()
        #expect(down.told.isEmpty && kept.load().played.count == 2)
        // The episode is taken out here before anybody heard of its play.
        first.told.forget(Self.episode(1))
        try? await Task.sleep(for: .milliseconds(50))
        await first.settled()
        #expect(kept.load().played.keys.map { $0 } == [Self.filmPlay])
        // The app is opened again, and the server answers.
        clock.advance(600)
        let up = FakeStandings()
        let second = together(up)
        await second.look()
        let said = up.told.flatMap { $0 }
        #expect(said.map { Self.words($0) + ($0.here ? ", here" : "") }.sorted() == ["e1 forgotten", "tt0063350 left 40, here"])
        #expect(kept.load().played.isEmpty)
    }

    /// A play that stands (paused, left, closed) is told at once, and so
    /// is what it says while it stands.
    @Test func aPlayThatStandsIsToldAtOnce() async {
        let rig = Rig()
        let told = rig.together.told
        let play = SharedPlay(playable: Self.filmPlay, title: Self.film, part: 0.1)
        told.record(Self.left(Self.filmPlay, at: 40, ago: 0))
        await settle(rig)
        rig.clock.advance(10)
        told.record(Self.left(Self.filmPlay, at: 50, ago: 0, from: rig.clock.now))
        await settle(rig)
        #expect(rig.told.count == 1)
        rig.together.plays.tell(.left, of: play, at: rig.clock.now)
        await settle(rig)
        #expect(rig.told.last == ["tt0063350 left 50"])
        // The app is left a moment later, and keeps where it stands.
        rig.clock.advance(2)
        told.record(Self.left(Self.filmPlay, at: 51, ago: 0, from: rig.clock.now))
        await settle(rig)
        #expect(rig.told.last == ["tt0063350 left 51"])
        // It plays on: its words wait their turn again.
        rig.together.plays.tell(.playing, of: play, at: rig.clock.now)
        rig.clock.advance(5)
        told.record(Self.left(Self.filmPlay, at: 56, ago: 0, from: rig.clock.now))
        await settle(rig)
        #expect(rig.told.count == 3)
    }

    /// A server that takes no more for now loses nothing: what it was not
    /// told is told at the next chance, and not tried for every word of a
    /// play that goes on.
    @Test func whatCouldNotBeToldIsToldAtTheNextChance() async {
        let rig = Rig(server: FakeStandings(refusals: [StandingRefusal.busy, Failure("The server did not answer in 15 seconds.", .timedOut(seconds: 15), from: .server)]))
        let told = rig.together.told
        told.record(Self.left(Self.filmPlay, at: 40, ago: 0))
        await settle(rig)
        #expect(rig.told.isEmpty && rig.said("the server was not told where 1 film(s) and episode(s) stand: a guest told more than a guest may."))
        rig.clock.advance(10)
        told.record(Self.left(Self.filmPlay, at: 50, ago: 0, from: rig.clock.now))
        await settle(rig)
        #expect(rig.told.isEmpty && rig.log.lines.filter { $0.contains("was not told") }.count == 1)
        rig.clock.advance(20)
        told.record(Self.left(Self.filmPlay, at: 70, ago: 0, from: rig.clock.now))
        await settle(rig)
        rig.clock.advance(1)
        told.record(Self.left(Self.episode(1), at: 90, ago: 0, from: rig.clock.now))
        await settle(rig)
        #expect(rig.told.isEmpty && rig.log.lines.filter { $0.contains("was not told") }.count == 2)
        // The next look tells both, the film as it stands now.
        await rig.together.look()
        #expect(rig.told == [["tt0063350 left 70", "e1 left 90"]])
    }

    /// Taking a title out here is told as "forgotten", and what is cleared
    /// whole is told one by one.
    @Test func whatIsTakenOutHereIsToldAsForgotten() async {
        let rig = Rig(history: [Self.left(Self.filmPlay, at: 300, ago: 100), Self.left(Self.episode(1), at: 100, ago: 300)])
        await rig.together.look()
        let told = rig.together.told
        told.forget(Self.filmPlay)
        #expect(rig.own.entry(of: Self.filmPlay) == nil)
        await settle(rig)
        #expect(rig.told.last == ["tt0063350 forgotten"] && rig.kept.load().forgotten.isEmpty)
        told.record(Self.left(Self.episode(2), at: 20, ago: 0))
        await settle(rig)
        told.forgetAll()
        await settle(rig)
        #expect(rig.own.entries().isEmpty && Set(rig.told.last ?? []) == ["e1 forgotten", "e2 forgotten"])
        // A file the server keeps no standing of is not said to be forgotten.
        told.forget(.film(titleID: "a-file"))
        await settle(rig)
        #expect(rig.told.count == 4)
    }

    // MARK: looking

    /// What changed on the server is taken into this device's history,
    /// each as a play on another device is: with what the catalogue says
    /// the title is, since the server keeps an id and no name.
    @Test func whatWasLeftOnAnotherDeviceIsHereAtItsMinute() async {
        let rig = Rig(server: FakeStandings(answers: [Self.changed([
            Self.standing(Self.filmPlay, .left(position: 2710, duration: 5760), ago: 40),
            Self.standing(Self.episode(2), .watched(duration: 1320), ago: 30),
            // The catalogue lists no ninth episode, and a play of 10 seconds is too early to matter.
            Self.standing(Self.episode(9), .watched(duration: 1320), ago: 20),
            Self.standing(Self.episode(3), .left(position: 10, duration: 1320), ago: 10),
        ])]))
        let outcome = await rig.together.look()
        #expect(outcome == StandingsTogether.Outcome(taken: 2, notListed: 1, noPlace: 1) && outcome.changedTheHistory)
        let film = rig.own.entry(of: Self.filmPlay)
        #expect(film?.position == 2710 && film?.duration == 5760 && film?.title == Self.film && film?.at == Self.t0.addingTimeInterval(-40))
        let episode = rig.own.entry(of: Self.episode(2))
        #expect(episode?.watched == true && episode?.duration == 1320 && episode?.episode?.name == "Episode 2" && episode?.title == Self.series)
        #expect(rig.own.entries().count == 2 && rig.kept.load().mark == "k-1")
        // What came from the server is not told back to it.
        await rig.together.look(anyway: true)
        #expect(rig.told.isEmpty && rig.server.marks == [nil, "k-1"])
    }

    /// What this device knows as lately or later stands, a place of its
    /// own or that it took the title out, which the server could not be
    /// told yet.
    @Test func whatThisDeviceKnowsLaterStands() async {
        let rig = Rig(server: FakeStandings(refusals: [StandingRefusal.busy], answers: [Self.changed([
            Self.standing(Self.filmPlay, .left(position: 100, duration: 6000), ago: 500),
            Self.standing(Self.episode(1), .forgotten, ago: 500),
            Self.standing(Self.episode(2), .left(position: 100, duration: 6000), ago: 500),
        ])]), history: [Self.left(Self.filmPlay, at: 900, ago: 100), Self.left(Self.episode(1), at: 50, ago: 100)],
        kept: StandingTelling(server: "a-server", mark: "k-0", toldUpTo: Self.t0,
                              forgotten: [.init(playable: Self.episode(2), at: Self.t0.addingTimeInterval(-60))]))
        let outcome = await rig.together.look()
        #expect(outcome == StandingsTogether.Outcome(knownHere: 3) && !outcome.changedTheHistory)
        #expect(rig.own.entry(of: Self.filmPlay)?.position == 900 && rig.own.entry(of: Self.episode(1)) != nil && rig.own.entry(of: Self.episode(2)) == nil)
        #expect(rig.told.isEmpty && rig.server.marks == ["k-0"] && rig.kept.load().forgotten.count == 1)
        // It is told that the title was taken out at the next look.
        await rig.together.look(anyway: true)
        #expect(rig.told == [["e2 forgotten"]] && rig.kept.load().forgotten.isEmpty)
    }

    /// Only "forgotten" takes a title out here, and only one that is
    /// later than what this device has. What is merely not in an answer
    /// says nothing.
    @Test func onlyForgottenTakesSomethingOut() async {
        let history = [Self.left(Self.filmPlay, at: 900, ago: 500), Self.left(Self.episode(1), at: 50, ago: 500), Self.left(Self.episode(2), at: 60, ago: 500)]
        let rig = Rig(server: FakeStandings(answers: [Self.changed([Self.standing(Self.filmPlay, .forgotten, ago: 100)], whole: true)]),
                      history: history, kept: StandingTelling(server: "a-server", toldUpTo: Self.t0))
        let outcome = await rig.together.look()
        #expect(outcome == StandingsTogether.Outcome(forgotten: 1) && outcome.changedTheHistory)
        #expect(rig.own.entries().map(\.playable) == [Self.episode(1), Self.episode(2)] || rig.own.entries().map(\.playable) == [Self.episode(2), Self.episode(1)])
        // It was this device's first look: nothing is told for it.
        #expect(rig.told.isEmpty)
    }

    /// A server that does not know this device's mark began anew, or lost
    /// what it had: it is told everything this device has, but for what
    /// it said this very moment.
    @Test func aServerThatLostWhatItHadIsToldEverythingAgain() async {
        let history = [Self.left(Self.filmPlay, at: 900, ago: 500), Self.left(Self.episode(1), at: 50, ago: 400)]
        let rig = Rig(server: FakeStandings(answers: [Self.changed([Self.standing(Self.episode(2), .left(position: 70, duration: 6000), ago: 10)], mark: "n-1", whole: true)]),
                      history: history, kept: StandingTelling(server: "a-server", mark: "k-7", toldUpTo: Self.t0))
        await rig.together.look()
        await settle(rig)
        #expect(rig.server.marks == ["k-7"] && rig.told == [["tt0063350 left 900", "e1 left 50"]])
        #expect(rig.own.entry(of: Self.episode(2))?.position == 70 && rig.kept.load().mark == "n-1")
        #expect(rig.said("the server did not know where this device had read to"))
    }

    /// Another server is told everything, and nothing that was taken out
    /// for the one before it.
    @Test func anotherServerBeginsAnew() async {
        let rig = Rig(server: FakeStandings(server: "another"), history: [Self.left(Self.filmPlay, at: 900, ago: 500)],
                      kept: StandingTelling(server: "a-server", mark: "k-7", toldUpTo: Self.t0,
                                            forgotten: [.init(playable: Self.episode(1), at: Self.t0.addingTimeInterval(-5))]))
        await rig.together.look()
        #expect(rig.told == [["tt0063350 left 900"]] && rig.server.marks == [nil])
        #expect(rig.kept.load() == StandingTelling(server: "another", mark: "0", toldUpTo: Self.t0.addingTimeInterval(-500)))
    }

    /// A title the catalogue could not be asked about is asked for again:
    /// the mark stays where it was.
    @Test func aTitleTheCatalogueCouldNotBeAskedAboutIsAskedForAgain() async {
        let answers = [Self.changed([Self.standing(Self.filmPlay, .left(position: 100, duration: 6000), ago: 10)], mark: "k-8")]
        let down = Rig(server: FakeStandings(answers: answers), kept: StandingTelling(server: "a-server", mark: "k-7"),
                       catalogue: FakeCatalogue(onDetail: { _ in throw Failure("The catalogue could not be reached.", .unreachable("offline"), from: .server) }))
        let outcome = await down.together.look()
        #expect(outcome == StandingsTogether.Outcome(notRead: 1) && down.own.entries().isEmpty && down.kept.load().mark == "k-7")
        await down.together.look(anyway: true)
        #expect(down.server.marks == ["k-7", "k-7"])
    }

    /// A server that cannot be asked changes nothing here, and a profile
    /// it does not have is said so in the log.
    @Test func aServerThatCannotBeAskedChangesNothing() async {
        let rig = Rig(server: FakeStandings(answers: [.failure(StandingRefusal.noSuchProfile)]), history: [Self.left(Self.filmPlay, at: 900, ago: 500)],
                      kept: StandingTelling(server: "a-server", mark: "k-7", toldUpTo: Self.t0))
        let outcome = await rig.together.look()
        #expect(outcome == StandingsTogether.Outcome() && rig.own.entries().count == 1 && rig.kept.load().mark == "k-7")
        #expect(rig.said("the server was not asked what changed: the server has no such profile."))
    }

    /// Looks are a minute apart at the least, unless one is asked for
    /// anyway.
    @Test func looksAreAMinuteApart() async {
        let rig = Rig()
        await rig.together.look()
        rig.clock.advance(59)
        await rig.together.look()
        #expect(rig.server.marks.count == 1)
        await rig.together.look(anyway: true)
        rig.clock.advance(60)
        await rig.together.look()
        #expect(rig.server.marks.count == 3)
    }

    /// What a play says reaches the actor behind it: a test waits for
    /// that, and then for what was to be told.
    private func settle(_ rig: Rig) async {
        for _ in 0..<20 { await Task.yield() }
        try? await Task.sleep(for: .milliseconds(20))
        await rig.together.settled()
    }
}
