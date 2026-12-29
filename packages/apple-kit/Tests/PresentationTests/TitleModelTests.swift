import Domain
import Foundation
import Phrasebook
@testable import Presentation
import Testing
import TestSupport

@MainActor
@Suite struct TitleModelTests {
    private let series = Title(id: "tt0108778", kind: .series, name: "")

    private func detail(seasons: [Int]) -> TitleDetail {
        TitleDetail(title: Title(id: "tt0108778", kind: .series, name: "Friends", year: "1994–2004"),
                    episodes: seasons.flatMap { season in
                        (1...2).map { Episode(seriesID: "tt0108778", season: season, number: $0) }
                    })
    }

    @Test func aSeriesOpensOnItsFirstSeasonProper() async {
        let detail = detail(seasons: [0, 2, 1])
        let model = TitleModel(title: series, catalogue: FakeCatalogue(onDetail: { _ in detail }), history: MemoryWatchHistory(), list: MemoryMyList(), log: RecordingLog())
        #expect(model.name == "")
        await model.loadIfNeeded()
        #expect(model.name == "Friends")
        #expect(model.seasons.map(\.number) == [1, 2, 0])
        #expect(model.selectedSeason == 1)
        #expect(model.season?.episodes.count == 2)
    }

    // MARK: the titles it leads to

    private let endgame = Title(id: "tt4154796", kind: .film, name: "Avengers: Endgame")
    private let avengers = Title(id: "tt0848228", kind: .film, name: "The Avengers")
    private let doomsday = Title(id: "tt21357150", kind: .film, name: "Avengers: Doomsday")
    private let civilWar = Title(id: "tt3498820", kind: .film, name: "Captain America: Civil War")
    private let loki = Title(id: "tt9140554", kind: .series, name: "Loki")

    private func leadsTo(_ related: RelatedTitles?, history: MemoryWatchHistory = MemoryWatchHistory(), missing: MissingTitles? = nil,
                         log: RecordingLog = RecordingLog(), phrases: Phrasebook = .english) async -> (TitleModel, FakeRelated) {
        let source = FakeRelated { _ in related }
        let endgame = endgame
        let model = TitleModel(title: endgame, catalogue: FakeCatalogue(onDetail: { _ in TitleDetail(title: endgame) }), history: history,
                               list: MemoryMyList(), missing: missing, related: source, log: log, phrases: phrases)
        await model.loadIfNeeded()
        await model.relating?.value
        return (model, source)
    }

    @Test func aFilmLeadsToItsCollectionUnderItsNameAndThenToTitlesLikeIt() async {
        let log = RecordingLog()
        let related = RelatedTitles(collection: .init(name: "The Avengers Collection", films: [avengers, endgame, doomsday]),
                                    similar: [civilWar, loki], notHere: [doomsday.id])
        let (model, source) = await leadsTo(related, log: log)
        #expect(source.asked == ["tt4154796"])
        #expect(model.rowsSettled)
        #expect(model.rows == [
            TitleRow(kind: .collection, heading: "The Avengers Collection", titles: [avengers, endgame, doomsday]),
            TitleRow(kind: .similar, heading: "More like this", titles: [civilWar, loki]),
        ])
        #expect(log.lines.contains("title tt4154796: leads to 3 of \"The Avengers Collection\" and 2 like it, 1 not here yet"))
        // The page coming back into view does not ask again, and the rows stay as they came.
        await model.loadIfNeeded()
        await model.relating?.value
        #expect(source.asked == ["tt4154796"])
    }

    @Test func aTitleWithNoCollectionHasTheOneRowAndOneNothingIsKnownOfHasNone() async {
        let (model, _) = await leadsTo(RelatedTitles(similar: [civilWar]), phrases: .romanian)
        #expect(model.rows == [TitleRow(kind: .similar, heading: "Titluri asemănătoare", titles: [civilWar])])
        let log = RecordingLog()
        let (bare, _) = await leadsTo(nil, log: log)
        #expect(bare.rows.isEmpty)
        #expect(log.lines.contains("title tt4154796: the server knows nothing it leads to"))
        // A collection its keeper gave no name is called one.
        let (unnamed, _) = await leadsTo(RelatedTitles(collection: .init(name: "", films: [avengers, endgame])))
        #expect(unnamed.rows.map(\.heading) == ["Collection"])
        // Rows with nothing in them are no rows.
        let (empty, _) = await leadsTo(RelatedTitles())
        #expect(empty.rows.isEmpty)
    }

    @Test func aServerThatFailsLeavesThePageWithoutRowsAndSaysSoInTheLog() async {
        let log = RecordingLog()
        let endgame = endgame
        let source = FakeRelated { _ in throw Failure("The server did not answer within 15 s.", .timedOut(seconds: 15), from: .server) }
        let model = TitleModel(title: endgame, catalogue: FakeCatalogue(onDetail: { _ in TitleDetail(title: endgame) }),
                               history: MemoryWatchHistory(), list: MemoryMyList(), related: source, log: log)
        await model.loadIfNeeded()
        await model.relating?.value
        #expect(model.rows.isEmpty)
        // The page goes on without them: what stands under the rows is drawn.
        #expect(model.rowsSettled)
        #expect(model.state.value != nil)
        #expect(log.lines.contains("title tt4154796: what it leads to was not had: The server did not answer within 15 s."))
    }

    @Test func inTheCollectionThisFilmIsMarkedAndWhatWasWatchedIsTicked() async {
        let history = MemoryWatchHistory()
        history.record(WatchEntry(playable: .film(titleID: avengers.id), position: 0, duration: 8000, watched: true, at: Date()))
        history.record(WatchEntry(playable: .film(titleID: civilWar.id), position: 0, duration: 8000, watched: true, at: Date()))
        history.record(WatchEntry(playable: .film(titleID: doomsday.id), position: 600, duration: 8000, at: Date()))
        let related = RelatedTitles(collection: .init(name: "The Avengers Collection", films: [avengers, endgame, doomsday]), similar: [civilWar])
        let (model, _) = await leadsTo(related, history: history)
        let collection = model.rows[0], similar = model.rows[1]
        #expect(model.mark(on: avengers, in: collection) == .watched)
        #expect(model.mark(on: endgame, in: collection) == .thisOne)
        // One that was begun and not ended is not ticked.
        #expect(model.mark(on: doomsday, in: collection) == nil)
        // The titles like it carry no mark.
        #expect(model.mark(on: civilWar, in: similar) == nil)
        // The film's own poster opens nothing: its page is this one.
        #expect(!model.opens(endgame))
        #expect(model.opens(avengers))
        // Under a poster of the collection, the year its film came out.
        #expect(model.caption(of: avengers, in: collection) == avengers.year)
        #expect(model.caption(of: civilWar, in: similar) == nil)
        // A film of the collection watched since: ticked when the page is back in view.
        history.record(WatchEntry(playable: .film(titleID: doomsday.id), position: 0, duration: 8000, watched: true, at: Date()))
        model.refreshProgress()
        #expect(model.mark(on: doomsday, in: collection) == .watched)
    }

    @Test func theCollectionsRowSaysTheYearsAndMarksTheFilmAfterTheOneFinishedLast() async {
        let ultron = Title(id: "tt2395427", kind: .film, name: "Avengers: Age of Ultron", year: "2015")
        let infinityWar = Title(id: "tt4154756", kind: .film, name: "Avengers: Infinity War", year: "2018")
        let history = MemoryWatchHistory()
        let related = RelatedTitles(collection: .init(name: "The Avengers Collection", films: [avengers, ultron, infinityWar, endgame, doomsday]),
                                    similar: [civilWar])
        // Nothing of it finished: no film is next.
        let (fresh, _) = await leadsTo(related, history: history)
        #expect(fresh.nextFilm == nil)
        // The first one finished: the second is next, and says its year.
        history.record(WatchEntry(playable: .film(titleID: avengers.id), position: 0, duration: 8000, watched: true, at: Date(timeIntervalSince1970: 100)))
        let (model, _) = await leadsTo(related, history: history)
        let collection = model.rows[0]
        #expect(model.mark(on: avengers, in: collection) == .watched)
        #expect(model.mark(on: ultron, in: collection) == .next)
        #expect(model.mark(on: infinityWar, in: collection) == nil)
        #expect(model.caption(of: ultron, in: collection) == "2015")
        #expect(model.caption(of: ultron, in: model.rows[1]) == nil)
        // That one finished too, while the page was away: the third.
        history.record(WatchEntry(playable: .film(titleID: ultron.id), position: 0, duration: 8000, watched: true, at: Date(timeIntervalSince1970: 200)))
        model.refreshProgress()
        #expect(model.mark(on: ultron, in: collection) == .watched)
        #expect(model.mark(on: infinityWar, in: collection) == .next)
        // The page's own film says that it is this one, also when it is next.
        history.record(WatchEntry(playable: .film(titleID: infinityWar.id), position: 0, duration: 8000, watched: true, at: Date(timeIntervalSince1970: 300)))
        model.refreshProgress()
        #expect(model.nextFilm == endgame.id)
        #expect(model.mark(on: endgame, in: collection) == .thisOne)
    }

    @Test func aRowsTitleWithNothingToPlayIsSaidSoAndItsOwnPageOffersToTell() async {
        let missing = MissingTitles()
        let related = RelatedTitles(collection: .init(name: "The Avengers Collection", films: [avengers, endgame, doomsday]),
                                    similar: [civilWar, loki], notHere: [doomsday.id, loki.id])
        let (model, _) = await leadsTo(related, missing: missing)
        #expect(model.isNotHere(doomsday))
        #expect(model.isNotHere(loki))
        #expect(!model.isNotHere(avengers))
        // The page of such a title, opened from the row, has "Tell me when it is here" in Play's place.
        let doomsday = doomsday
        let page = TitleModel(title: doomsday, catalogue: FakeCatalogue(onDetail: { _ in TitleDetail(title: doomsday) }),
                              history: MemoryWatchHistory(), list: MemoryMyList(), waitList: MemoryWaitList(), missing: missing,
                              log: RecordingLog())
        #expect(page.notHere)
        #expect(!model.notHere)
        // Once the server says it came, its poster is as the others are.
        missing.came([loki.id])
        #expect(!model.isNotHere(loki))
    }

    // MARK: what the page's top shows

    @Test func thePagesTopIsItsOwnTitleUntilACardOfARowHasTheFocusAndAgainWhenTheFocusIsBack() async {
        let picture = URL(string: "https://pictures.test/avengers.jpg")!
        let own = Title(id: "tt4154796", kind: .film, name: "Avengers: Endgame", backdrop: URL(string: "https://pictures.test/endgame.jpg")!)
        let avengers = Title(id: "tt0848228", kind: .film, name: "The Avengers", year: "2012", backdrop: picture,
                             overview: "Earth's mightiest heroes.", rating: "8.0", genres: ["Action"], trailer: "eOrNdBpGMv8")
        let related = RelatedTitles(collection: .init(name: "The Avengers Collection", films: [avengers, own, doomsday]),
                                    similar: [civilWar, loki], notHere: [doomsday.id])
        let model = TitleModel(title: own, catalogue: FakeCatalogue(onDetail: { _ in
            TitleDetail(title: own, overview: "After the snap.", runtime: "181 min")
        }), history: MemoryWatchHistory(), list: MemoryMyList(), related: FakeRelated { _ in related }, log: RecordingLog())
        await model.loadIfNeeded()
        await model.relating?.value
        // Its own, with what the catalogue said of it.
        #expect(model.face == TitleFace(title: own, runtime: "181 min", overview: "After the snap.", backdrop: own.backdrop,
                                        notHere: false, isThePagesOwn: true))
        #expect(model.trailerTitle == nil)

        // A card of the collection: its title as the row handed it on,
        // and its trailer is the one the large picture may play.
        model.focus(onCard: avengers)
        #expect(model.face == TitleFace(title: avengers, runtime: nil, overview: "Earth's mightiest heroes.", backdrop: picture,
                                        notHere: false, isThePagesOwn: false))
        #expect(model.trailerTitle == avengers)
        // Along the row, and down to the titles like it.
        model.focus(onCard: doomsday)
        #expect(model.face.title == doomsday)
        #expect(model.face.notHere)
        model.focus(onCard: loki)
        #expect(model.face.title == loki)
        #expect(!model.face.notHere)

        // Up to the buttons (or onto an episode, or the facts): its own again.
        model.focusOnThePagesOwn()
        #expect(model.face.isThePagesOwn)
        #expect(model.face.title == own)
        #expect(model.trailerTitle == nil)
    }

    @Test func thePagesOwnFilmInItsCollectionIsThePagesOwnThereToo() async {
        let related = RelatedTitles(collection: .init(name: "The Avengers Collection", films: [avengers, endgame]), similar: [civilWar])
        let (model, _) = await leadsTo(related)
        model.focus(onCard: avengers)
        #expect(!model.face.isThePagesOwn)
        // Its own poster cannot take the focus; were it told so, the top stays the page's own.
        model.focus(onCard: endgame)
        #expect(model.face.isThePagesOwn)
        #expect(model.trailerTitle == nil)
    }

    @Test func aCardsTitleThatCameSinceIsNoLongerSaidToBeMissing() async {
        let missing = MissingTitles()
        let related = RelatedTitles(collection: nil, similar: [civilWar, loki], notHere: [loki.id])
        let (model, _) = await leadsTo(related, missing: missing)
        model.focus(onCard: loki)
        #expect(model.face.notHere)
        missing.came([loki.id])
        #expect(!model.face.notHere)
    }

    // MARK: what the page says of it, and its trailer

    private struct Trailers: TrailerSource {
        func trailer(of title: Title) -> Trailer? {
            title.trailer.flatMap { URL(string: "https://server.test/trailer/\($0).mp4") }.map { Trailer(titleID: title.id, file: $0) }
        }
    }

    @Test func aFilmsPageSaysWhatTheCatalogueKnowsOfItUnderHeadings() async {
        let film = Title(id: "tt0083658", kind: .film, name: "Blade Runner")
        let detail = TitleDetail(title: film, cast: ["Harrison Ford", "Rutger Hauer", "Sean Young"], directors: ["Ridley Scott"],
                                 writers: ["Hampton Fancher", "David Webb Peoples"],
                                 released: Date(timeIntervalSince1970: 393_811_200), country: "United States, United Kingdom",
                                 awards: "Nominated for 2 Oscars.")
        let model = TitleModel(title: film, catalogue: FakeCatalogue(onDetail: { _ in detail }), history: MemoryWatchHistory(), list: MemoryMyList(), log: RecordingLog())
        // Nothing before the catalogue has answered.
        #expect(model.facts.isEmpty)
        await model.loadIfNeeded()
        #expect(model.facts == [
            TitleFact("Director", "Ridley Scott"),
            TitleFact("Writers", "Hampton Fancher, David Webb Peoples"),
            TitleFact("Cast", "Harrison Ford, Rutger Hauer, Sean Young"),
            TitleFact("Released", "25 June 1982"),
            TitleFact("Made in", "United States, United Kingdom"),
            TitleFact("Awards", "Nominated for 2 Oscars."),
        ])
        // Its one line is a series' page's.
        #expect(model.credits == nil)
        // What the catalogue does not know is left out, heading and all.
        let bare = TitleModel(title: film, catalogue: FakeCatalogue(onDetail: { _ in TitleDetail(title: film, directors: ["A", "B"]) }),
                              history: MemoryWatchHistory(), list: MemoryMyList(), log: RecordingLog())
        await bare.loadIfNeeded()
        #expect(bare.facts == [TitleFact("Directors", "A, B")])
    }

    @Test func aSeriesPageSaysItInOneLine() async {
        let known = Title(id: "tt0108778", kind: .series, name: "Friends")
        let detail = TitleDetail(title: known, cast: ["Jennifer Aniston", "Courteney Cox", "Lisa Kudrow", "Matt LeBlanc"],
                                 writers: ["David Crane", "Marta Kauffman", "A Third"], country: "United States",
                                 awards: "Won 6 Primetime Emmys.")
        let model = TitleModel(title: series, catalogue: FakeCatalogue(onDetail: { _ in detail }), history: MemoryWatchHistory(), list: MemoryMyList(), log: RecordingLog())
        await model.loadIfNeeded()
        #expect(model.credits == "With Jennifer Aniston, Courteney Cox, Lisa Kudrow  ·  By David Crane, Marta Kauffman  ·  United States")
        #expect(model.facts.isEmpty)
        let nothing = TitleModel(title: series, catalogue: FakeCatalogue(onDetail: { _ in TitleDetail(title: known) }),
                                 history: MemoryWatchHistory(), list: MemoryMyList(), log: RecordingLog())
        await nothing.loadIfNeeded()
        #expect(nothing.credits == nil)
    }

    @Test func thePageOffersTheTrailerTheCatalogueNamesAndNoneWhereItNamesNone() async {
        // Opened from what this Apple TV kept: no trailer's name until the catalogue answers.
        let kept = Title(id: "tt0108778", kind: .series, name: "Friends")
        let detail = TitleDetail(title: Title(id: "tt0108778", kind: .series, name: "Friends", trailer: "H29XSxoKp80"))
        let log = RecordingLog()
        let model = TitleModel(title: kept, catalogue: FakeCatalogue(onDetail: { _ in detail }), history: MemoryWatchHistory(),
                               list: MemoryMyList(), trailers: Trailers(), log: log)
        #expect(model.trailer == nil && model.openTrailer() == nil)
        await model.loadIfNeeded()
        #expect(model.trailer?.titleID == "tt0108778")
        #expect(model.openTrailer()?.file.absoluteString == "https://server.test/trailer/H29XSxoKp80.mp4")
        #expect(log.lines.last == "title tt0108778: trailer opened")
        // The catalogue names none: no button.
        let none = TitleModel(title: kept, catalogue: FakeCatalogue(onDetail: { _ in TitleDetail(title: kept) }), history: MemoryWatchHistory(),
                              list: MemoryMyList(), trailers: Trailers(), log: RecordingLog())
        await none.loadIfNeeded()
        #expect(none.trailer == nil)
        // A page without a source of trailers offers none either.
        let without = TitleModel(title: detail.title, catalogue: FakeCatalogue(), history: MemoryWatchHistory(), list: MemoryMyList(), log: RecordingLog())
        #expect(without.trailer == nil)
    }

    @Test func openingATitlesPageTellsTheServerThatItsTrailerIsAboutToBeWantedOnce() async {
        // From a row's card, which names its trailer: at once, before the catalogue has answered.
        let card = Title(id: "tt0083658", kind: .film, name: "Blade Runner", trailer: "eogpIG53Cis")
        let source = RecordingTrailers()
        let log = RecordingLog()
        let model = TitleModel(title: card, catalogue: FakeCatalogue(onDetail: { _ in TitleDetail(title: card) }), history: MemoryWatchHistory(),
                               list: MemoryMyList(), trailers: source, log: log)
        await model.loadIfNeeded()
        await model.preparing?.value
        #expect(source.told == [RecordingTrailers.Told(["eogpIG53Cis"], soon: true)])
        #expect(log.lines.contains("title tt0083658: its trailer asked to be made ready"))
        // The page coming back into view says nothing more.
        await model.loadIfNeeded()
        #expect(source.told.count == 1)
        // From what this Apple TV kept, which names none: once the catalogue has named it.
        let kept = Title(id: "tt0108778", kind: .series, name: "Friends")
        let named = TitleDetail(title: Title(id: "tt0108778", kind: .series, name: "Friends", trailer: "H29XSxoKp80"))
        let later = RecordingTrailers()
        let second = TitleModel(title: kept, catalogue: FakeCatalogue(onDetail: { _ in named }), history: MemoryWatchHistory(),
                                list: MemoryMyList(), trailers: later, log: RecordingLog())
        #expect(second.preparing == nil)
        await second.loadIfNeeded()
        await second.preparing?.value
        #expect(later.told == [RecordingTrailers.Told(["H29XSxoKp80"], soon: true)])
        // A title with no trailer anywhere says nothing.
        let silent = RecordingTrailers()
        let third = TitleModel(title: kept, catalogue: FakeCatalogue(onDetail: { _ in TitleDetail(title: kept) }), history: MemoryWatchHistory(),
                               list: MemoryMyList(), trailers: silent, log: RecordingLog())
        await third.loadIfNeeded()
        #expect(silent.told.isEmpty)
    }

    @Test func aSeriesOfSpecialsOnlyStillOpensOnSomething() async {
        let detail = detail(seasons: [0])
        let model = TitleModel(title: series, catalogue: FakeCatalogue(onDetail: { _ in detail }), history: MemoryWatchHistory(), list: MemoryMyList(), log: RecordingLog())
        await model.loadIfNeeded()
        #expect(model.selectedSeason == 0)
    }

    @Test func selectingASeasonThatExistsMovesThere() async {
        let detail = detail(seasons: [1, 2])
        let model = TitleModel(title: series, catalogue: FakeCatalogue(onDetail: { _ in detail }), history: MemoryWatchHistory(), list: MemoryMyList(), log: RecordingLog())
        await model.loadIfNeeded()
        model.select(season: 2)
        #expect(model.season?.number == 2)
        model.select(season: 7)
        #expect(model.season?.number == 2)
    }

    @Test func thePageComingBackIntoViewDoesNotAskAgain() async {
        let calls = Counter()
        let detail = detail(seasons: [1, 2])
        let model = TitleModel(title: series, catalogue: FakeCatalogue(onDetail: { _ in
            calls.bump()
            return detail
        }), history: MemoryWatchHistory(), list: MemoryMyList(), log: RecordingLog())
        await model.loadIfNeeded()
        model.select(season: 2)
        await model.loadIfNeeded()
        #expect(calls.value == 1)
        #expect(model.selectedSeason == 2)
    }

    @Test func aFailureIsShownAndLoadTriesAgainKeepingNothingStale() async {
        let calls = Counter()
        let detail = detail(seasons: [1])
        let model = TitleModel(title: series, catalogue: FakeCatalogue(onDetail: { _ in
            if calls.bump() == 1 { throw Failure("The server did not answer within 15 s.") }
            return detail
        }), history: MemoryWatchHistory(), list: MemoryMyList(), log: RecordingLog())
        await model.loadIfNeeded()
        #expect(model.state == .failed("The server did not answer within 15 s."))
        #expect(model.seasons.isEmpty)
        await model.load()
        #expect(model.detail == detail)
    }

    @Test func aCancelledLoadLeavesThePageReadyToLoadAgain() async {
        let detail = detail(seasons: [1])
        let calls = Counter()
        let model = TitleModel(title: series, catalogue: FakeCatalogue(onDetail: { _ in
            if calls.bump() == 1 { throw CancellationError() }
            return detail
        }), history: MemoryWatchHistory(), list: MemoryMyList(), log: RecordingLog())
        await model.loadIfNeeded()
        #expect(model.state == .idle)
        await model.loadIfNeeded()
        #expect(model.detail == detail)
    }

    @Test func whatWasFoundIsLoggedInCounts() async {
        let log = RecordingLog()
        let detail = detail(seasons: [0, 1, 2])
        let model = TitleModel(title: series, catalogue: FakeCatalogue(onDetail: { _ in detail }), history: MemoryWatchHistory(), list: MemoryMyList(), log: log)
        await model.loadIfNeeded()
        #expect(log.lines == ["title tt0108778 \"Friends\": 2 seasons, 4 episodes, 2 specials"])
    }

    // MARK: the button, and what was watched

    private let friends = Title(id: "tt0108778", kind: .series, name: "Friends")
    private let now = Date(timeIntervalSince1970: 1_000_000)

    private func episode(_ season: Int, _ number: Int) -> Episode {
        Episode(seriesID: "tt0108778", season: season, number: number, name: "Episode \(number)")
    }

    /// What a press does, as a server says what a title's Play means.
    private func said(_ keeping: FakeNext) -> NextTogether {
        NextTogether(keeping: keeping, profile: "ana", log: RecordingLog())
    }

    /// A series' page on a server that says which episode its button plays.
    private func page(_ says: FakeNext, history: MemoryWatchHistory = MemoryWatchHistory(), log: RecordingLog = RecordingLog()) async -> TitleModel {
        let detail = TitleDetail(title: friends, episodes: [episode(1, 1), episode(1, 2), episode(2, 1)])
        let model = TitleModel(title: series, catalogue: FakeCatalogue(onDetail: { _ in detail }), history: history, list: MemoryMyList(),
                               next: said(says), log: log)
        await model.loadIfNeeded()
        return model
    }

    @Test func aSeriesNeverWatchedPlaysItsFirstEpisode() async {
        let model = await page(FakeNext(next: { _, _ in NextPlay(why: .first, episode: (1, 1)) }))
        #expect(model.nextUp?.episode == episode(1, 1))
        #expect(model.playLabel == "Play S1 · E1" && model.playDetail == nil)
        #expect(model.intent() == PlayIntent(title: friends, episode: episode(1, 1)))
        #expect(model.marks.isEmpty)
    }

    @Test func anUnfinishedEpisodeIsResumedAndItsSeasonOpened() async {
        let history = MemoryWatchHistory([
            WatchEntry(playable: episode(2, 1).playable, title: friends, episode: episode(2, 1), position: 180, duration: 1320, at: now),
            WatchEntry(playable: episode(1, 2).playable, title: friends, episode: episode(1, 2), position: 0, duration: 1320, watched: true,
                       at: now.addingTimeInterval(-3600)),
        ])
        let model = await page(FakeNext(next: { _, _ in NextPlay(why: .left(position: 180, duration: 1320), episode: (2, 1)) }), history: history)
        #expect(model.playLabel == "Resume S2 · E1" && model.playDetail == "19 min left")
        #expect(model.selectedSeason == 2)
        #expect(model.marks["1:2"] == 1)
        #expect(abs((model.marks["2:1"] ?? 0) - 180.0 / 1320) < 0.001)
        #expect(model.intent(fromStart: true)?.fromStart == true)
    }

    @Test func aFinishedEpisodeLeadsToTheNextAndTheLastOneBackToTheFirst() async {
        let history = MemoryWatchHistory([
            WatchEntry(playable: episode(1, 2).playable, title: friends, episode: episode(1, 2), position: 0, duration: 1320, watched: true, at: now),
        ])
        let says = FakeNext(next: { _, _ in NextPlay(why: .next, episode: (2, 1)) })
        let model = await page(says, history: history)
        #expect(model.playLabel == "Play S2 · E1")
        history.record(WatchEntry(playable: episode(2, 1).playable, title: friends, episode: episode(2, 1), position: 0, duration: 1320,
                                  watched: true, at: now.addingTimeInterval(60)))
        says.says(next: { _, _ in NextPlay(why: .again, episode: (1, 1)) })
        model.refreshProgress()
        await model.asking?.value
        #expect(model.playLabel == "Play S1 · E1")
        #expect(model.playDetail == "You have watched it all. From the beginning again.")
    }

    @Test func aFilmsButtonIsKnownBeforeTheCatalogueAnswers() {
        let film = Title(id: "tt0083658", kind: .film, name: "Blade Runner")
        let history = MemoryWatchHistory([
            WatchEntry(playable: .film(titleID: film.id), title: film, position: 1200, duration: 7200, at: now),
        ])
        let model = TitleModel(title: film, catalogue: FakeCatalogue(), history: history, list: MemoryMyList(), log: RecordingLog())
        #expect(model.playLabel == "Resume" && model.playDetail == "1 h 40 min left")
        #expect(model.canPlay)
        #expect(model.intent() == PlayIntent(title: film))
    }

    @Test func aPostersPlayAndItsVersionsAreWhatThePagesButtonWouldPlay() async {
        // A series nobody opened the page of: its episodes are asked for first, and the next one for whoever watches is the answer.
        let history = MemoryWatchHistory([
            WatchEntry(playable: episode(1, 1).playable, title: friends, episode: episode(1, 1), position: 0, duration: 1320, watched: true, at: now),
        ])
        let detail = TitleDetail(title: friends, episodes: [episode(1, 1), episode(1, 2), episode(2, 1)])
        let model = TitleModel(title: series, catalogue: FakeCatalogue(onDetail: { _ in detail }), history: history, list: MemoryMyList(),
                               next: said(FakeNext(next: { _, _ in NextPlay(why: .next, episode: (1, 2)) })), log: RecordingLog())
        #expect(await model.intentOnceKnown() == PlayIntent(title: friends, episode: episode(1, 2)))
        let versions = await model.versionsOnceKnown()
        #expect(versions == VersionsOf(title: friends, episode: episode(1, 2)))
        #expect(versions?.playable == episode(1, 2).playable)

        // A film is itself, before the catalogue says anything of it.
        let film = Title(id: "tt0083658", kind: .film, name: "Blade Runner")
        let page = TitleModel(title: film, catalogue: FakeCatalogue(), history: MemoryWatchHistory(), list: MemoryMyList(), log: RecordingLog())
        #expect(await page.intentOnceKnown() == PlayIntent(title: film))
        #expect(await page.versionsOnceKnown()?.playable == .film(titleID: film.id))
    }

    @Test func aSeriesWhoseEpisodesAreNotKnownHasNothingToPlayAndNoVersionsToList() async {
        let model = TitleModel(title: series, catalogue: FakeCatalogue(), history: MemoryWatchHistory(), list: MemoryMyList(), log: RecordingLog())
        #expect(await model.intentOnceKnown() == nil)
        #expect(await model.versionsOnceKnown() == nil)
    }

    // MARK: the list

    @Test func aTitleIsPutOnTheListAsTheCatalogueHasItAndTakenOffAgain() async {
        let list = MemoryMyList()
        let log = RecordingLog()
        let known = Title(id: "tt0108778", kind: .series, name: "Friends", poster: URL(string: "https://images.test/p/friends"))
        let detail = TitleDetail(title: known, episodes: [episode(1, 1)])
        let model = TitleModel(title: series, catalogue: FakeCatalogue(onDetail: { _ in detail }), history: MemoryWatchHistory(), list: list, log: log)
        // Opened by its id alone: there is nothing to list yet.
        #expect(!model.isOnMyList && !model.canList)
        model.toggleMyList()
        #expect(list.titles().isEmpty)
        await model.loadIfNeeded()
        #expect(model.canList)
        model.toggleMyList()
        #expect(model.isOnMyList)
        #expect(list.titles() == [known])
        #expect(log.lines.last == "title tt0108778: put on My List (1 on it)")
        model.toggleMyList()
        #expect(!model.isOnMyList && list.titles().isEmpty)
        #expect(log.lines.last == "title tt0108778: taken off My List (0 on it)")
    }

    @Test func aPageKnowsAtOnceThatItsTitleIsOnTheListAndSeesItTakenOffElsewhere() {
        let film = Title(id: "tt0083658", kind: .film, name: "Blade Runner")
        let list = MemoryMyList([film])
        let model = TitleModel(title: film, catalogue: FakeCatalogue(), history: MemoryWatchHistory(), list: list, log: RecordingLog())
        #expect(model.isOnMyList && model.canList)
        // Taken off on the home page while this page was underneath.
        list.remove(film.id)
        model.refreshProgress()
        #expect(!model.isOnMyList)
    }

    // MARK: a title that is not here yet

    @Test func aTitleTheChartsSaidHasNothingToPlayOffersToTellInPlaysPlace() async {
        let film = Title(id: "tt0204714", kind: .film, name: "Ultraman", poster: URL(string: "https://images.test/p/ultraman"))
        let missing = MissingTitles()
        missing.note(ChartTitles(series: [], films: [film], notHere: [film.id]))
        let list = MemoryWaitList()
        let log = RecordingLog()
        let model = TitleModel(title: film, catalogue: FakeCatalogue(), history: MemoryWatchHistory(), list: MemoryMyList(),
                               waitList: list, missing: missing, log: log)
        #expect(model.notHere && !model.isWaitedFor && model.canWait)
        #expect(model.waitLabel == "Tell me when it is here")
        #expect(model.playDetail == "Not here yet.")
        model.toggleWaiting()
        #expect(model.isWaitedFor && list.waiting() == [film])
        #expect(model.waitLabel == "You will be told")
        #expect(model.playDetail == "Not here yet. When it is, it will be first on Home.")
        #expect(log.lines.last == "title tt0204714: waited for (1 waited for)")
        // Pressed again: the asking is taken back, and the page still says it is not here.
        model.toggleWaiting()
        #expect(!model.isWaitedFor && model.notHere && list.waiting().isEmpty)
        #expect(log.lines.last == "title tt0204714: no longer waited for (0 waited for)")
    }

    @Test func aTitleThatIsHerePlaysAsBeforeAndOneStillWaitedForDoesNotWhateverTheChartsSay() {
        let film = Title(id: "tt0083658", kind: .film, name: "Blade Runner")
        let here = TitleModel(title: film, catalogue: FakeCatalogue(), history: MemoryWatchHistory(), list: MemoryMyList(),
                              waitList: MemoryWaitList(), missing: MissingTitles(), log: RecordingLog())
        #expect(!here.notHere && here.playLabel == "Play" && here.playDetail == nil)
        // Opened from the list or the search after a new launch: no chart was read yet, and it is still waited for.
        let waited = TitleModel(title: film, catalogue: FakeCatalogue(), history: MemoryWatchHistory(), list: MemoryMyList(),
                                waitList: MemoryWaitList(waiting: [film]), missing: MissingTitles(), log: RecordingLog())
        #expect(waited.notHere && waited.isWaitedFor)
        // A page with nothing to keep the asking in offers to play, as before.
        let plain = TitleModel(title: film, catalogue: FakeCatalogue(), history: MemoryWatchHistory(), list: MemoryMyList(), log: RecordingLog())
        #expect(!plain.notHere && !plain.canWait)
    }

    @Test func theServerFoundItWhileThePageWasUnderneathAndItPlaysAtTheReturn() {
        let film = Title(id: "tt0204714", kind: .film, name: "Ultraman")
        let missing = MissingTitles()
        missing.note(ChartTitles(series: [], films: [film], notHere: [film.id]))
        let list = MemoryWaitList(waiting: [film])
        let model = TitleModel(title: film, catalogue: FakeCatalogue(), history: MemoryWatchHistory(), list: MemoryMyList(),
                               waitList: list, missing: missing, log: RecordingLog())
        #expect(model.notHere)
        list.came([film.id])
        missing.came([film.id])
        model.refreshProgress()
        #expect(!model.notHere && !model.isWaitedFor && model.playLabel == "Play")
    }

    @Test func openingThePageOfOneThatCameTakesItOutOfTheArrived() async {
        let film = Title(id: "tt0204714", kind: .film, name: "Ultraman")
        let list = MemoryWaitList(arrived: [film])
        let log = RecordingLog()
        let model = TitleModel(title: film, catalogue: FakeCatalogue(), history: MemoryWatchHistory(), list: MemoryMyList(),
                               waitList: list, missing: MissingTitles(), log: log)
        #expect(!model.notHere)
        #expect(list.arrived() == [film])
        await model.loadIfNeeded()
        #expect(list.arrived().isEmpty)
        #expect(log.lines.contains("title tt0204714: it came and its page was opened"))
    }

    @Test func aPageOpenedByItsIdAloneWaitsOnlyOnceItKnowsTheTitlesName() async {
        let known = Title(id: "tt0108778", kind: .series, name: "Friends")
        let missing = MissingTitles()
        missing.note(ChartTitles(series: [known], films: [], notHere: [known.id]))
        let list = MemoryWaitList()
        let detail = TitleDetail(title: known, episodes: [episode(1, 1)])
        let model = TitleModel(title: series, catalogue: FakeCatalogue(onDetail: { _ in detail }), history: MemoryWatchHistory(),
                               list: MemoryMyList(), waitList: list, missing: missing, log: RecordingLog())
        #expect(model.notHere && !model.canWait)
        model.toggleWaiting()
        #expect(list.waiting().isEmpty)
        await model.loadIfNeeded()
        model.toggleWaiting()
        #expect(list.waiting() == [known])
    }
}
