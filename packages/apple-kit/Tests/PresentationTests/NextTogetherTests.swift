import Domain
import Foundation
import Phrasebook
@testable import Presentation
import Testing
import TestSupport

/// What a press does is what the server says: the home page's row, a
/// title's button, what follows an episode and what was finished are the
/// server's answers, worded here and not worked out. A server that says
/// none of it leaves a page with nothing of it, and a series' page says
/// why; one that cannot be asked changes nothing on a page.
@MainActor
@Suite struct NextTogetherTests {
    private let now = Date(timeIntervalSince1970: 1_797_000_000)
    private let friends = Title(id: "tt0108778", kind: .series, name: "Friends", backdrop: URL(string: "https://images.test/b/friends"))
    private let holmes = Title(id: "tt0046642", kind: .series, name: "Sherlock Holmes")
    private let film = Title(id: "tt0083658", kind: .film, name: "Blade Runner")
    private let other = Title(id: "tt0063350", kind: .film, name: "Night of the Living Dead")

    private func episode(_ season: Int, _ number: Int, of series: Title? = nil) -> Episode {
        Episode(seriesID: (series ?? friends).id, season: season, number: number, name: "Episode \(number)")
    }

    /// As a server's line names an episode: by its numbers alone.
    private func bare(_ season: Int, _ number: Int, of series: Title? = nil, still: URL? = nil) -> Episode {
        Episode(seriesID: (series ?? friends).id, season: season, number: number, still: still)
    }

    /// Every series has two seasons of two episodes, each with a name.
    private var catalogue: FakeCatalogue {
        FakeCatalogue(onDetail: { title in
            TitleDetail(title: title, episodes: [(1, 1), (1, 2), (2, 1), (2, 2)].map {
                Episode(seriesID: title.id, season: $0.0, number: $0.1, name: "Episode \($0.1)")
            })
        })
    }

    private func together(_ keeping: FakeNext, told: Recorder<String>? = nil, log: RecordingLog = RecordingLog()) -> NextTogether {
        NextTogether(keeping: keeping, profile: "ana", tellFirst: { told?.add("told") }, log: log)
    }

    private func home(_ next: NextTogether?, history: MemoryWatchHistory = MemoryWatchHistory(), catalogue: FakeCatalogue? = nil,
                      topShelf: MemoryTopShelf? = nil, log: RecordingLog = RecordingLog()) -> BrowseModel {
        return BrowseModel(page: .home, catalogue: catalogue ?? self.catalogue, history: history, list: MemoryMyList(), next: next,
                           topShelf: topShelf, log: log)
    }

    /// A film left an hour in, and an episode finished: what this device knows, which draws no row by itself.
    private var played: MemoryWatchHistory {
        MemoryWatchHistory([
            WatchEntry(playable: .film(titleID: film.id), title: film, position: 3600, duration: 7200, at: now.addingTimeInterval(-60)),
            WatchEntry(playable: episode(1, 1).playable, title: friends, episode: episode(1, 1), position: 0, duration: 1320, watched: true,
                       at: now.addingTimeInterval(-600)),
        ])
    }

    // MARK: what there is to go on with

    @Test func theRowIsTheServersLinesInItsOrderEachWordedHere() async {
        let still = URL(string: "https://10.0.0.2:32726/v1/pictures/tt0108778/2/1")
        let keeping = FakeNext(continuing: { [friends, holmes, film] in [
            ContinuingLine(title: holmes, episode: Episode(seriesID: holmes.id, season: 2, number: 2), why: .new),
            ContinuingLine(title: film, why: .left(position: 1200, duration: 7200)),
            ContinuingLine(title: friends, episode: Episode(seriesID: friends.id, season: 2, number: 1, still: still), why: .next),
            ContinuingLine(title: holmes, episode: Episode(seriesID: holmes.id, season: 1, number: 1), why: .left(position: 60, duration: 1320)),
        ] })
        let log = RecordingLog()
        // The history says another row than the server: a film an hour in, and an episode that leads to S1 · E2.
        let model = home(together(keeping), history: played, log: log)
        await model.refreshContinuing()
        // The server's order, a title once; and each sentence is the app's.
        #expect(model.continuing.map(\.title.id) == [holmes.id, film.id, friends.id])
        #expect(model.continuing.map(\.caption) == ["New episode · S2 · E2", "1 h 40 min left", "Next: S2 · E1"])
        #expect(model.continuing.map(\.isNew) == [true, false, false])
        #expect(abs(model.continuing[1].fraction - 1200.0 / 7200) < 0.001 && model.continuing[0].fraction == 0)
        // An episode has its own name from the catalogue, and its picture as the line says it.
        #expect(model.continuing[0].intent.episode?.name == "Episode 2")
        #expect(model.continuing[2].intent == PlayIntent(title: friends, episode: Episode(seriesID: friends.id, season: 2, number: 1,
                                                                                          name: "Episode 1", still: still)))
        #expect(model.continuing[2].art == still)
        #expect(keeping.asked == [FakeNext.Asked(what: "continuing", profile: "ana")])
        #expect(log.lines.contains("home: 3 to continue watching"))
    }

    @Test func aLineTheCatalogueHasNoNameForIsDrawnByTheHistorysNameAndLeftOutWhereThereIsNone() async {
        let keeping = FakeNext(continuing: { [film, other] in [
            ContinuingLine(title: Title(id: film.id, kind: .film, name: ""), why: .left(position: 600, duration: 7200)),
            ContinuingLine(title: Title(id: other.id, kind: .film, name: ""), why: .left(position: 600, duration: 7200)),
        ] })
        let model = home(together(keeping), history: played)
        await model.refreshContinuing()
        #expect(model.continuing.map(\.title) == [film])
        #expect(model.continuing.first?.caption == "1 h 50 min left")
    }

    @Test func thisDeviceTellsWhereItsFilmsStandBeforeItAsks() async {
        let order = Recorder<String>()
        let keeping = FakeNext(continuing: {
            order.add("asked")
            return []
        }, watched: {
            order.add("asked")
            return []
        })
        let model = home(together(keeping, told: order))
        await model.refreshContinuing()
        await model.refreshWatched(lastFocusOn: nil)
        #expect(order.all == ["told", "asked", "told", "asked"])
    }

    @Test func aServerThatCannotBeAskedLeavesTheRowAsItSaidItLastAndNothingIsWorkedOut() async {
        let keeping = FakeNext(continuing: { [friends] in [ContinuingLine(title: friends, episode: Episode(seriesID: friends.id, season: 2, number: 1), why: .next)] })
        let log = RecordingLog()
        let model = home(together(keeping, log: log), history: played, log: log)
        await model.refreshContinuing()
        let said = model.continuing
        #expect(said.map(\.caption) == ["Next: S2 · E1"])
        for refusal in [Failure("The server did not answer.") as any Error, StandingRefusal.busy, StandingRefusal.noSuchProfile] {
            keeping.says(continuing: { throw refusal })
            await model.refreshContinuing()
            #expect(model.continuing == said)
        }
        // Said in the log once for as long as it is the same.
        #expect(log.lines.filter { $0.hasPrefix("next: the server was not asked what there is to go on with") }.count == 3)
        await model.refreshContinuing()
        #expect(log.lines.filter { $0.hasPrefix("next: the server was not asked what there is to go on with") }.count == 3)
        // A model that never had an answer shows no row of its own making.
        let fresh = home(together(FakeNext(continuing: { throw StandingRefusal.busy })), history: played)
        await fresh.refreshContinuing()
        #expect(fresh.continuing.isEmpty)
    }

    @Test func aServerThatSaysNoneOfItHasNoRowAndNothingIsWorkedOutInItsPlace() async {
        let keeping = FakeNext(continuing: { throw NoCatalogue() })
        let log = RecordingLog()
        let model = home(together(keeping, log: log), history: played, log: log)
        await model.refreshContinuing()
        // This device knows of a film that was left and of an episode that was finished: neither is drawn.
        #expect(model.continuing.isEmpty)
        #expect(log.lines.contains("next: the server has no catalogue to say what there is to go on with from, and says none of it"))
        // The same on a server that has no such ways at all.
        let without = home(nil, history: played)
        await without.refreshContinuing()
        #expect(without.continuing.isEmpty)
        // And the server's row once it says one.
        keeping.says(continuing: { [film] in [ContinuingLine(title: film, why: .left(position: 3600, duration: 7200))] })
        await model.refreshContinuing()
        #expect(model.continuing.map(\.caption) == ["1 h left"])
        // A row that was there goes once the server says none of it: it is not left as it was said last.
        keeping.says(continuing: { throw NoCatalogue() })
        await model.refreshContinuing()
        #expect(model.continuing.isEmpty)
    }

    @Test func aSeriesWhoseCardSaysNewEpisodeSaysSoOnItsPosterOnEveryPage() async {
        let keeping = FakeNext(continuing: { [friends, holmes, film] in [
            ContinuingLine(title: holmes, episode: Episode(seriesID: holmes.id, season: 2, number: 2), why: .new),
            ContinuingLine(title: friends, episode: Episode(seriesID: friends.id, season: 2, number: 1), why: .next),
            ContinuingLine(title: film, why: .left(position: 1200, duration: 7200)),
        ] })
        let next = together(keeping)
        let model = home(next, history: played)
        #expect(!model.hasNewEpisode(holmes))
        await model.refreshContinuing()
        // The one the row says is new, and no other: not one that is only next.
        #expect(model.hasNewEpisode(holmes) && !model.hasNewEpisode(friends) && !model.hasNewEpisode(film))
        // A page that has no such row reads what the home page's last said.
        let series = BrowseModel(page: .series, catalogue: catalogue, history: played, list: MemoryMyList(), next: next, log: RecordingLog())
        #expect(series.hasNewEpisode(holmes) && !series.hasNewEpisode(friends))
        #expect(next.newAsLastSaid == [holmes.id])
        // A server that cannot be asked leaves the mark; a row without the line takes it.
        keeping.says(continuing: { throw Failure("The server did not answer.") })
        await model.refreshContinuing()
        #expect(model.hasNewEpisode(holmes) && series.hasNewEpisode(holmes))
        keeping.says(continuing: { [friends] in [ContinuingLine(title: friends, episode: Episode(seriesID: friends.id, season: 2, number: 1), why: .next)] })
        await model.refreshContinuing()
        #expect(!model.hasNewEpisode(holmes) && !series.hasNewEpisode(holmes))
        // On a server that says nothing of a press no poster is marked.
        let without = home(nil, history: played)
        await without.refreshContinuing()
        #expect(!without.hasNewEpisode(holmes))
    }

    @Test func anAnswerThatAnotherAskingOvertookIsNotDrawn() async {
        let gate = Gate()
        let calls = Counter()
        let keeping = FakeNext(continuing: { [film, other] in
            // The first asking is answered late, with what was so before.
            guard calls.bump() == 1 else { return [ContinuingLine(title: other, why: .left(position: 60, duration: 5760))] }
            await gate.wait()
            return [ContinuingLine(title: film, why: .left(position: 60, duration: 7200))]
        })
        let model = home(together(keeping))
        let first = Task { await model.refreshContinuing() }
        while keeping.asked.isEmpty { await Task.yield() }
        await model.refreshContinuing()
        #expect(model.continuing.map(\.title) == [other])
        await gate.open()
        await first.value
        #expect(model.continuing.map(\.title) == [other])
    }

    @Test func takingALineOutForgetsItsPlaceAlsoWhereThisDeviceHasNothingOfIt() async {
        let history = MemoryWatchHistory()
        let keeping = FakeNext(continuing: { [film] in [ContinuingLine(title: film, why: .left(position: 60, duration: 7200))] })
        let told = ToldForgotten(history)
        let model = BrowseModel(page: .home, catalogue: catalogue, history: told, list: MemoryMyList(), next: together(keeping), log: RecordingLog())
        await model.refreshContinuing()
        let line = try! #require(model.continuing.first)
        keeping.says(continuing: { [] })
        await model.forget(line)
        #expect(told.forgotten == [.film(titleID: film.id)])
        #expect(model.continuing.isEmpty)
    }

    @Test func theAppleTVsHomeScreenIsLeftTheServersRow() async {
        let topShelf = MemoryTopShelf()
        let keeping = FakeNext(continuing: { [film] in [ContinuingLine(title: film, why: .left(position: 1200, duration: 7200))] })
        let model = home(together(keeping), topShelf: topShelf)
        await model.refreshContinuing()
        #expect(topShelf.shelf()?.cards.map(\.line) == ["Blade Runner · 1 h 40 min left"])
    }

    // MARK: what was finished

    @Test func theTileAndThePageOfWhatWasFinishedAreTheServersAnswer() async {
        let keeping = FakeNext(watched: { [friends, film, other] in [friends, Title(id: film.id, kind: .film, name: ""), Title(id: other.id, kind: .film, name: "")] })
        let next = together(keeping)
        // The history alone would say one film finished, and nothing of Friends.
        let history = MemoryWatchHistory([
            WatchEntry(playable: .film(titleID: film.id), title: film, position: 0, duration: 7200, watched: true, at: now),
            WatchEntry(playable: .film(titleID: holmes.id), title: Title(id: holmes.id, kind: .film, name: "A film"), position: 0, duration: 7200,
                       watched: true, at: now),
        ])
        let model = home(next, history: history)
        await model.refreshWatched(lastFocusOn: nil)
        // In the server's order; a film it has no name for by the history's name, and one neither names left out.
        #expect(model.watched?.leads == [friends, film])
        #expect(model.watched?.films == 1 && model.watched?.series == 1)
        // The page opens on what the server said last, and asks again.
        let page = WatchedModel(history: history, next: next, log: RecordingLog())
        #expect(page.watched.newest == [friends, film] && !page.isSettled)
        keeping.says(watched: { [friends] in [friends] })
        await page.refresh()
        #expect(page.isSettled && page.watched.newest == [friends] && page.watched.films.isEmpty && page.summary == "1 series")
        // A server that cannot be asked leaves the page as it is, and the page waits for nothing.
        keeping.says(watched: { throw Failure("The server did not answer.") })
        let later = WatchedModel(history: history, next: next, log: RecordingLog())
        await later.refresh()
        #expect(later.isSettled && later.watched.newest == [friends])
        await model.refreshWatched(lastFocusOn: nil)
        #expect(model.watched?.leads == [friends, film])
    }

    @Test func aServerThatSaysNoneOfItHasNothingFinishedToShow() async {
        let keeping = FakeNext(watched: { throw NoCatalogue() })
        let next = together(keeping)
        // This device knows of a film played to its credits: it is not read in the server's place.
        let history = MemoryWatchHistory([WatchEntry(playable: .film(titleID: film.id), title: film, position: 0, duration: 7200, watched: true, at: now)])
        let model = home(next, history: history)
        await model.refreshWatched(lastFocusOn: nil)
        #expect(model.watched == nil)
        let page = WatchedModel(history: history, next: next, log: RecordingLog())
        #expect(page.watched.isEmpty)
        await page.refresh()
        #expect(page.isSettled && page.watched.isEmpty)
        // What the page and the tile had goes once the server says none of it.
        keeping.says(watched: { [film] in [film] })
        await page.refresh()
        await model.refreshWatched(lastFocusOn: nil)
        #expect(page.watched.newest == [film] && model.watched?.leads == [film])
        keeping.says(watched: { throw NoCatalogue() })
        await page.refresh()
        await model.refreshWatched(lastFocusOn: nil)
        #expect(page.watched.isEmpty && model.watched == nil)
    }

    // MARK: a title's button

    private func page(of title: Title, _ keeping: FakeNext, history: MemoryWatchHistory = MemoryWatchHistory()) -> TitleModel {
        return TitleModel(title: title, catalogue: catalogue, history: history, list: MemoryMyList(), next: together(keeping), log: RecordingLog())
    }

    @Test func aSeriesButtonIsTheEpisodeTheServerSaysAndItsPageOpensOnThatSeason() async {
        let keeping = FakeNext(next: { _, _ in NextPlay(why: .left(position: 180, duration: 1320), episode: (2, 1)) })
        // The history says another episode than the server.
        let model = page(of: friends, keeping, history: played)
        await model.loadIfNeeded()
        #expect(model.nextUp?.episode == episode(2, 1))
        #expect(model.playLabel == "Resume S2 · E1" && model.playDetail == "19 min left")
        #expect(model.selectedSeason == 2)
        #expect(model.intent() == PlayIntent(title: friends, episode: episode(2, 1)))
        // How much of each episode has played is this device's own to say.
        #expect(model.marks["1:1"] == 1)
        #expect(keeping.asked == [FakeNext.Asked(what: "next \(friends.id)", profile: "ana")])

        // At a return to the page it is asked again, and the button stands until the answer is in.
        keeping.says(next: { _, _ in NextPlay(why: .next, episode: (2, 2)) })
        model.refreshProgress()
        #expect(model.playLabel == "Resume S2 · E1")
        await model.asking?.value
        #expect(model.playLabel == "Play S2 · E2" && model.playDetail == nil)

        keeping.says(next: { _, _ in NextPlay(why: .again, episode: (1, 1)) })
        model.refreshProgress()
        await model.asking?.value
        #expect(model.playLabel == "Play S1 · E1" && model.playDetail == "You have watched it all. From the beginning again.")

        keeping.says(next: { _, _ in NextPlay(why: .first, episode: (1, 1)) })
        model.refreshProgress()
        await model.asking?.value
        #expect(model.playLabel == "Play S1 · E1" && model.playDetail == nil)

        // An episode the catalogue's answer does not list is played by its numbers.
        keeping.says(next: { _, _ in NextPlay(why: .next, episode: (3, 1)) })
        model.refreshProgress()
        await model.asking?.value
        #expect(model.playable == .episode(seriesID: friends.id, season: 3, number: 1))

        // Where nothing plays, the page has no button to press.
        keeping.says(next: { _, _ in nil })
        model.refreshProgress()
        await model.asking?.value
        #expect(!model.canPlay && model.intent() == nil)
    }

    @Test func aServerThatCannotBeAskedLeavesTheButtonAsItIs() async {
        let keeping = FakeNext(next: { _, _ in throw Failure("The server did not answer.") })
        // A series' button waits for the server's word, and nothing is worked out for it.
        let model = page(of: friends, keeping, history: played)
        await model.loadIfNeeded()
        #expect(model.nextUp == nil && !model.canPlay)
        keeping.says(next: { _, _ in NextPlay(why: .next, episode: (1, 2)) })
        model.refreshProgress()
        await model.asking?.value
        #expect(model.playLabel == "Play S1 · E2")
        keeping.says(next: { _, _ in throw StandingRefusal.busy })
        model.refreshProgress()
        await model.asking?.value
        #expect(model.playLabel == "Play S1 · E2")
    }

    @Test func aSeriesTheServerSaysNothingOfHasNoButtonAndItsPageSaysWhyInOneSentence() async {
        let keeping = FakeNext(next: { _, _ in throw NoCatalogue() })
        // S1 · E1 was finished on this device: no order of episodes is worked out from it.
        let model = page(of: friends, keeping, history: played)
        #expect(model.noCatalogue == nil)
        await model.loadIfNeeded()
        #expect(model.nextUp == nil && !model.canPlay && model.intent() == nil)
        #expect(model.noCatalogue == "This server has no catalogue yet. Its owner adds a key at the server’s page, under “Catalogue”.")
        #expect(model.playDetail == model.noCatalogue)
        // Its owner gave the server a key since: the page has its button at its next showing.
        keeping.says(next: { _, _ in NextPlay(why: .next, episode: (1, 2)) })
        model.refreshProgress()
        await model.asking?.value
        #expect(model.noCatalogue == nil && model.playLabel == "Play S1 · E2" && model.playDetail == nil)
        // And none again once the server says none of it.
        keeping.says(next: { _, _ in throw NoCatalogue() })
        model.refreshProgress()
        await model.asking?.value
        #expect(model.nextUp == nil && model.noCatalogue != nil)
        // A film plays whatever the server says of it, from this device's own place, and its page says no such sentence.
        let ofAFilm = page(of: film, keeping, history: played)
        await ofAFilm.asking?.value
        #expect(ofAFilm.playLabel == "Resume" && ofAFilm.playDetail == "1 h left" && ofAFilm.noCatalogue == nil && ofAFilm.canPlay)
        // A server with no such ways says nothing of a series either, and no sentence: there is no catalogue to speak of.
        let without = TitleModel(title: friends, catalogue: catalogue, history: played, list: MemoryMyList(), log: RecordingLog())
        await without.loadIfNeeded()
        #expect(without.nextUp == nil && !without.canPlay && without.noCatalogue == nil)
    }

    @Test func aFilmsButtonIsThisDevicesPlaceUntilTheServerHasSaidAndTheServersFromThenOn() async {
        let gate = Gate()
        let keeping = FakeNext(next: { _, _ in
            await gate.wait()
            return NextPlay(why: .left(position: 1200, duration: 7200))
        })
        let history = played
        let model = page(of: film, keeping, history: history)
        // Known before anybody answers, as the device has it.
        #expect(model.playLabel == "Resume" && model.playDetail == "1 h left" && model.canPlay)
        await gate.open()
        await model.asking?.value
        #expect(model.playLabel == "Resume" && model.playDetail == "1 h 40 min left")
        #expect(keeping.asked == [FakeNext.Asked(what: "next \(film.id)", profile: "ana")])
        // What this device has does not take the server's word back.
        history.forget(.film(titleID: film.id))
        keeping.says(next: { _, _ in throw Failure("The server did not answer.") })
        model.refreshProgress()
        await model.asking?.value
        #expect(model.playDetail == "1 h 40 min left")
        // A film that was watched to its end plays again, and says so under its button as a series does.
        keeping.says(next: { _, _ in NextPlay(why: .again) })
        model.refreshProgress()
        await model.asking?.value
        #expect(model.playLabel == "Play" && model.playDetail == "You have watched it all. From the beginning again.")
        #expect(model.intent() == PlayIntent(title: film))
        keeping.says(next: { _, _ in NextPlay(why: .first) })
        model.refreshProgress()
        await model.asking?.value
        #expect(model.playLabel == "Play" && model.playDetail == nil)
    }

    @Test func aPostersPlayIsWhatTheServerSaysAskedOnce() async {
        let keeping = FakeNext(next: { title, _ in title.kind == .film ? NextPlay(why: .first) : NextPlay(why: .next, episode: (2, 2)) })
        let model = page(of: friends, keeping, history: played)
        #expect(await model.intentOnceKnown() == PlayIntent(title: friends, episode: episode(2, 2)))
        #expect(keeping.asked.count == 1)
        // Asked again of a page that has its answers, the server's word of now is waited for.
        keeping.says(next: { _, _ in NextPlay(why: .next, episode: (1, 2)) })
        #expect(await model.versionsOnceKnown() == VersionsOf(title: friends, episode: episode(1, 2)))
        #expect(keeping.asked.count == 2)
        let ofAFilm = page(of: film, keeping)
        #expect(await ofAFilm.intentOnceKnown() == PlayIntent(title: film))
        // A film plays without the server's word, which was asked for as its page was made.
        await ofAFilm.asking?.value
        #expect(keeping.asked.count == 3)
    }

    // MARK: what follows an episode

    private func request(_ title: Title?, _ episode: Episode?) -> PlaybackRequest {
        let row = StreamRow(id: 0, delivery: .ownFile, source: "Home", release: "A.File", url: URL(string: "https://server.example.com/v1/play/a"))
        return PlaybackRequest(playable: episode?.playable ?? .film(titleID: title?.id ?? "tt1"), row: row, heading: "", title: title, episode: episode)
    }

    @Test func whatFollowsAnEpisodeIsWhatTheServerSaysInTheCataloguesWords() async {
        let keeping = FakeNext(next: { _, after in after.map { _ in NextPlay(why: .next, episode: (2, 1)) } })
        let next = together(keeping)
        let playing = request(friends, episode(1, 1))
        // The catalogue's order would say S1 · E2.
        #expect(await NextEpisode.intent(after: playing, said: next, catalogue: catalogue) == PlayIntent(title: friends, episode: episode(2, 1)))
        #expect(keeping.asked == [FakeNext.Asked(what: "next \(friends.id) after 1:1", profile: "ana")])
        // Nothing follows where the server says nothing does, or cannot be asked.
        keeping.says(next: { _, _ in nil })
        #expect(await NextEpisode.intent(after: playing, said: next, catalogue: catalogue) == nil)
        keeping.says(next: { _, _ in throw Failure("The server did not answer.") })
        #expect(await NextEpisode.intent(after: playing, said: next, catalogue: catalogue) == nil)
        // Nor where the server says none of it, or has no such ways: the catalogue's order is not read in its place.
        keeping.says(next: { _, _ in throw NoCatalogue() })
        #expect(await NextEpisode.intent(after: playing, said: next, catalogue: catalogue) == nil)
        #expect(await NextEpisode.intent(after: playing, said: nil, catalogue: catalogue) == nil)
        // Nothing is asked about a film.
        let asked = keeping.asked.count
        #expect(await NextEpisode.intent(after: request(film, nil), said: next, catalogue: catalogue) == nil)
        #expect(keeping.asked.count == asked)
    }

    @Test func nothingIsToldBeforeAskingWhatFollowsAnEpisodeAndAPlayIsToldBeforeWhatItsButtonMeans() async {
        let told = Recorder<String>()
        let next = together(FakeNext(), told: told)
        _ = await next.next(of: friends, after: episode(1, 1))
        #expect(told.all.isEmpty)
        _ = await next.next(of: friends)
        #expect(told.all == ["told"])
    }
}

/// Opens once, for everybody who waits.
private actor Gate {
    private var isOpen = false
    private var waiting: [CheckedContinuation<Void, Never>] = []

    func wait() async {
        guard !isOpen else { return }
        await withCheckedContinuation { waiting.append($0) }
    }

    func open() {
        isOpen = true
        waiting.forEach { $0.resume() }
        waiting = []
    }
}

/// A history that remembers what was taken out through it.
private final class ToldForgotten: WatchHistory, @unchecked Sendable {
    private let own: MemoryWatchHistory
    private let lock = NSLock()
    private var kept: [Playable] = []

    init(_ own: MemoryWatchHistory) { self.own = own }

    var forgotten: [Playable] { lock.withLock { kept } }

    func entries() -> [WatchEntry] { own.entries() }
    func entry(of playable: Playable) -> WatchEntry? { own.entry(of: playable) }
    func record(_ entry: WatchEntry) { own.record(entry) }
    func forgetAll() { own.forgetAll() }

    func forget(_ playable: Playable) {
        lock.withLock { kept.append(playable) }
        own.forget(playable)
    }
}
