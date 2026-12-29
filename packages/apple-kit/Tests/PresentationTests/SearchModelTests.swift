import Domain
@testable import Presentation
import Testing
import TestSupport

@MainActor
@Suite struct SearchModelTests {
    private let friends = Title(id: "tt0108778", kind: .series, name: "Friends", year: "1994")

    private func model(_ catalogue: FakeCatalogue, list: MemoryMyList = MemoryMyList(),
                       history: MemoryWatchHistory = MemoryWatchHistory(), log: RecordingLog = RecordingLog()) -> SearchModel {
        SearchModel(catalogue: catalogue, list: list, history: history, log: log, rest: .milliseconds(10))
    }

    /// Waits until that many searches have reached the catalogue.
    private func out(_ searches: Int, _ calls: Counter) async {
        for _ in 0..<300 where calls.value < searches { try? await Task.sleep(for: .milliseconds(5)) }
    }

    @Test func aQueryIsSearchedOnceTheTypingRests() async {
        let friends = friends
        let model = model(FakeCatalogue(onSearch: { term in
            SearchResults(series: term == "friends" ? [friends] : [], films: [])
        }))
        model.setQuery("friends")
        #expect(model.isSearching)
        await model.settled()
        #expect(model.state == .loaded(SearchResults(series: [friends], films: [])))
        #expect(!model.isSearching)
    }

    @Test func onlyTheLastOfSeveralKeystrokesIsSent() async {
        let calls = Counter()
        let model = model(FakeCatalogue(onSearch: { term in
            calls.bump()
            return SearchResults(series: [], films: [Title(id: "tt1", kind: .film, name: term)])
        }))
        for typed in ["fr", "fri", "frie", "friends"] { model.setQuery(typed) }
        await model.settled()
        #expect(calls.value == 1)
        #expect(model.state.value?.films.first?.name == "friends")
    }

    @Test func theTermIsTrimmedAndAShortOneIsNotSent() async {
        let calls = Counter()
        let model = model(FakeCatalogue(onSearch: { term in
            calls.bump()
            return SearchResults(series: [], films: [Title(id: "tt1", kind: .film, name: term)])
        }))
        model.setQuery(" f ")
        await model.settled()
        #expect(calls.value == 0)
        #expect(model.state == .idle)

        model.setQuery("  up  ")
        await model.settled()
        #expect(model.state.value?.films.first?.name == "up")
    }

    @Test func clearingTheFieldClearsTheScreenAndDropsTheSearchInFlight() async {
        let friends = friends
        let model = model(FakeCatalogue(onSearch: { _ in
            try await Task.sleep(for: .milliseconds(50))
            return SearchResults(series: [friends], films: [])
        }))
        model.setQuery("friends")
        try? await Task.sleep(for: .milliseconds(30)) // the search is out
        model.setQuery("")
        #expect(model.state == .idle)
        #expect(!model.isSearching)
        try? await Task.sleep(for: .milliseconds(80)) // its answer would have landed by now
        #expect(model.state == .idle)
    }

    @Test func anAnswerToOtherLettersNeverLands() async {
        let calls = Counter()
        let model = model(FakeCatalogue(onSearch: { term in
            calls.bump()
            // The older query answers later than the newer one.
            if term == "old" { try? await Task.sleep(for: .milliseconds(80)) }
            return SearchResults(series: [], films: [Title(id: "tt1", kind: .film, name: term)])
        }))
        model.setQuery("old")
        await out(1, calls)
        model.setQuery("new")
        await model.settled()
        #expect(calls.value == 2)
        #expect(model.state.value?.films.first?.name == "new")
        #expect(model.foundFor == "new")
    }

    /// At a remote's pace: every letter comes before the answer to the
    /// one before it.
    @Test func anAnswerToFewerLettersIsShownWhileTheNewestSearchIsOnItsWay() async {
        let log = RecordingLog()
        let calls = Counter()
        let model = model(FakeCatalogue(onSearch: { term in
            calls.bump()
            try? await Task.sleep(for: .milliseconds(term == "fri" ? 1500 : 60))
            return SearchResults(series: [Title(id: "tt1", kind: .series, name: "found for \(term)")], films: [])
        }), log: log)
        model.setQuery("fr")
        await out(1, calls)
        model.setQuery("fri")
        // The answer to "fr" comes in; the one to "fri" is far off.
        for _ in 0..<100 where model.foundFor == nil { try? await Task.sleep(for: .milliseconds(10)) }
        #expect(model.state.value?.series.first?.name == "found for fr")
        #expect(model.foundFor == "fr")
        #expect(model.isSearching)
        await model.settled()
        #expect(model.state.value?.series.first?.name == "found for fri")
        #expect(model.foundFor == "fri")
        #expect(!model.isSearching)
        #expect(log.lines == ["search \"fr\": 1 series, 0 films; first: found for fr; shown while \"fri\" is searched",
                              "search \"fri\": 1 series, 0 films; first: found for fri"])
    }

    @Test func anOlderAnswerNeverTakesThePlaceOfANewerOne() async {
        let calls = Counter()
        let model = model(FakeCatalogue(onSearch: { term in
            calls.bump()
            try? await Task.sleep(for: .milliseconds(term == "fr" ? 150 : 20))
            return SearchResults(series: [Title(id: "tt1", kind: .series, name: "found for \(term)")], films: [])
        }))
        model.setQuery("fr")
        await out(1, calls)
        model.setQuery("fri")
        await model.settled()
        #expect(calls.value == 2)
        #expect(model.state.value?.series.first?.name == "found for fri")
        #expect(model.foundFor == "fri")
    }

    @Test func anAnswerToFewerLettersThatFoundNothingOrFailedIsNotShown() async {
        let calls = Counter()
        let answered = Counter()
        let model = model(FakeCatalogue(onSearch: { term in
            calls.bump()
            try? await Task.sleep(for: .milliseconds(term == "zzzz" ? 1500 : 100))
            answered.bump()
            if term == "zz" { return SearchResults(series: [], films: []) }
            if term == "zzz" { throw Failure("The server answered HTTP 502.") }
            return SearchResults(series: [Title(id: "tt1", kind: .series, name: "found for \(term)")], films: [])
        }))
        model.setQuery("zz")
        await out(1, calls)
        model.setQuery("zzz")
        await out(2, calls)
        model.setQuery("zzzz")
        await out(2, answered) // both older answers are in
        try? await Task.sleep(for: .milliseconds(30))
        #expect(model.state == .idle)
        #expect(model.isSearching)
        await model.settled()
        #expect(model.foundFor == "zzzz")
    }

    @Test func aSpaceAfterTheLettersAsksNothingNew() async {
        let calls = Counter()
        let model = model(FakeCatalogue(onSearch: { term in
            calls.bump()
            return SearchResults(series: [], films: [Title(id: "tt1", kind: .film, name: term)])
        }))
        model.setQuery("up")
        await model.settled()
        model.setQuery("up ")
        await model.settled()
        #expect(calls.value == 1)
        #expect(model.query == "up ")
        #expect(!model.isSearching)
    }

    @Test func resultsStayOnTheScreenWhileTheNextSearchRuns() async {
        let model = model(FakeCatalogue(onSearch: { term in
            SearchResults(series: [], films: [Title(id: "tt1", kind: .film, name: term)])
        }))
        model.setQuery("first")
        await model.settled()
        model.setQuery("second")
        #expect(model.isSearching)
        #expect(model.state.value?.films.first?.name == "first")
        await model.settled()
        #expect(model.state.value?.films.first?.name == "second")
    }

    @Test func aFailureIsShownInItsWordsAndRetryAsksAgain() async {
        let calls = Counter()
        let friends = friends
        let model = model(FakeCatalogue(onSearch: { _ in
            if calls.bump() == 1 { throw Failure("The server answered HTTP 502.") }
            return SearchResults(series: [friends], films: [])
        }))
        model.setQuery("friends")
        await model.settled()
        #expect(model.state == .failed("The server answered HTTP 502."))
        #expect(!model.isSearching)

        model.retry()
        await model.settled()
        #expect(model.query == "friends")
        #expect(model.state.value?.series == [friends])
    }

    @Test func onAServerWithNoCatalogueASearchSaysSoInOneSentenceAndNotThatItDidNotWork() async {
        let calls = Counter()
        let friends = friends
        let model = model(FakeCatalogue(onSearch: { _ in
            // Its owner gives the server a key after the first search.
            if calls.bump() == 1 { throw NoCatalogue() }
            if calls.value == 2 { throw Failure("The server answered HTTP 502.") }
            return SearchResults(series: [friends], films: [])
        }))
        #expect(model.failureHeadline == "The search did not work")
        model.setQuery("friends")
        await model.settled()
        // That the server has none over what its owner does about it: the two halves of the one sentence.
        #expect(model.failureHeadline == "This server has no catalogue yet.")
        #expect(model.state == .failed("Its owner adds a key at the server’s page, under “Catalogue”."))
        #expect(!model.isSearching)
        // Any other failure is a search that did not work, in its own words.
        model.retry()
        await model.settled()
        #expect(model.failureHeadline == "The search did not work" && model.state == .failed("The server answered HTTP 502."))
        model.retry()
        await model.settled()
        #expect(model.state.value?.series == [friends])
    }

    @Test func whatWasFoundIsLoggedInCounts() async {
        let log = RecordingLog()
        let friends = friends
        let model = model(FakeCatalogue(onSearch: { _ in SearchResults(series: [friends], films: []) }), log: log)
        model.setQuery("friends")
        await model.settled()
        #expect(log.lines == ["search \"friends\": 1 series, 0 films; first: Friends"])
    }

    // MARK: the names

    @Test func theNamesOfWhoeverIsWatchingAreOfferedBeforeTheCatalogueAnswers() async {
        let friends = friends
        let fringe = Title(id: "tt1119644", kind: .series, name: "Fringe")
        let history = MemoryWatchHistory()
        history.record(WatchEntry(playable: .film(titleID: "tt0083658"), title: Title(id: "tt0083658", kind: .film, name: "Blade Runner"),
                                  position: 60, duration: 7000, at: .now))
        history.record(WatchEntry(playable: .film(titleID: "tt2194499"), title: Title(id: "tt2194499", kind: .film, name: "About Time"),
                                  position: 60, duration: 7000, at: .now))
        let log = RecordingLog()
        let model = model(FakeCatalogue(onSearch: { _ in
            try? await Task.sleep(for: .milliseconds(60))
            return SearchResults(series: [friends, fringe], films: [Title(id: "tt2", kind: .film, name: "Frozen")])
        }), list: MemoryMyList([friends]), history: history, log: log)
        #expect(model.names.isEmpty)
        // Before anything is typed: the list, then what was watched.
        model.refreshListed()
        #expect(model.names == ["Friends", "About Time", "Blade Runner"])
        model.setQuery("f")
        #expect(model.names == ["Friends"])
        model.setQuery("fr")
        #expect(model.names == ["Friends"])
        await model.settled()
        #expect(model.names == ["Friends", "Frozen", "Fringe"])
        // More letters narrow them at once, before the catalogue is heard.
        model.setQuery("fri")
        #expect(model.names == ["Friends", "Fringe"])
        // A word inside a name counts; a name that is typed already is not offered.
        model.setQuery("run")
        #expect(model.names == ["Blade Runner"])
        await model.settled()
        model.setQuery("Blade Runner")
        #expect(model.names.isEmpty)
        #expect(log.lines.contains("search: \"Blade Runner\" picked from the names offered for \"run\""))
    }

    @Test func aNamePickedBeforeAnythingIsTypedIsSearchedLikeAnythingTyped() async {
        let friends = friends
        let adventure = Title(id: "tt2359704", kind: .series, name: "JoJo's Bizarre Adventure")
        let calls = Counter()
        let log = RecordingLog()
        let model = model(FakeCatalogue(onSearch: { term in
            calls.bump()
            return SearchResults(series: term == "JoJo's Bizarre Adventure" ? [adventure] : [], films: [])
        }), list: MemoryMyList([adventure, friends]), log: log)
        model.refreshListed()
        // Nobody was asked for these, and the long one is shown short.
        #expect(calls.value == 0)
        #expect(model.offers.map(\.shown).sorted() == ["Friends", "JoJo's Bizarre…"])
        // The system types a picked name the way the line showed it,
        // and says so more than once.
        model.setQuery("JoJo's Bizarre…")
        #expect(model.query == "JoJo's Bizarre Adventure")
        model.setQuery("JoJo's Bizarre…")
        model.setQuery("JoJo's Bizarre…")
        #expect(model.query == "JoJo's Bizarre Adventure")
        await model.settled()
        #expect(model.state.value?.series == [adventure])
        #expect(calls.value == 1)
        #expect(log.lines.contains("search: \"JoJo's Bizarre Adventure\" picked from the names offered before anything was typed"))
        // Cleared, the names are there again.
        model.setQuery("")
        #expect(Set(model.names) == ["Friends", "JoJo's Bizarre Adventure"])
    }

    // MARK: the app's own keys

    @Test func theAppsOwnKeysTypeAndWhatTheyTypeIsSearchedAsItRests() async {
        let friends = friends
        let calls = Counter()
        let log = RecordingLog()
        let model = model(FakeCatalogue(onSearch: { term in
            calls.bump()
            return SearchResults(series: term == "fri" ? [friends] : [], films: [])
        }), log: log)
        for letter in "fri" { model.press(.character(letter)) }
        #expect(model.query == "fri" && model.isSearching)
        await model.settled()
        #expect(calls.value == 1)
        #expect(model.state.value?.series == [friends])
        // A space asks nothing new; a letter taken away asks again;
        // under two letters nothing is asked and the screen is cleared.
        model.press(.space)
        #expect(model.query == "fri ")
        await model.settled()
        #expect(calls.value == 1)
        model.press(.delete)
        model.press(.delete)
        #expect(model.query == "fr")
        await model.settled()
        #expect(calls.value == 2)
        model.press(.clear)
        #expect(model.query.isEmpty && model.state == .idle && !model.isSearching)
        // Typing is never logged as a pick.
        #expect(!log.lines.contains { $0.contains("picked") })
    }

    @Test func aNamePickedBesideTheAppsOwnKeysIsTypedWholeAndSearched() async {
        let adventure = Title(id: "tt2359704", kind: .series, name: "JoJo's Bizarre Adventure")
        let log = RecordingLog()
        let model = model(FakeCatalogue(onSearch: { term in
            SearchResults(series: term == "JoJo's Bizarre Adventure" ? [adventure] : [], films: [])
        }), list: MemoryMyList([adventure]), log: log)
        model.refreshListed()
        for letter in "jo" { model.press(.character(letter)) }
        #expect(model.offers.map(\.shown) == ["JoJo's Bizarre…"])
        model.pick("JoJo's Bizarre Adventure")
        #expect(model.query == "JoJo's Bizarre Adventure")
        #expect(model.names.isEmpty)
        await model.settled()
        #expect(model.state.value?.series == [adventure])
        #expect(log.lines.contains("search: \"JoJo's Bizarre Adventure\" picked from the names offered for \"jo\""))
        // The keys go on from the name.
        model.press(.delete)
        #expect(model.query == "JoJo's Bizarre Adventur")
    }

    // MARK: the focus after a pick

    @Test func aPickedNamesAnswerLeadsTheFocusToTheFirstPosterAndTheLineStaysUnderTheFocus() async {
        let friends = friends
        let reunion = Title(id: "tt11337862", kind: .film, name: "Friends: The Reunion")
        let log = RecordingLog()
        let model = model(FakeCatalogue(onSearch: { _ in
            try? await Task.sleep(for: .milliseconds(30))
            return SearchResults(series: [friends], films: [reunion])
        }), list: MemoryMyList([friends]), log: log)
        model.refreshListed()
        #expect(model.offers.map(\.name) == ["Friends"])
        // The remote goes to the name and picks it.
        model.nameFocus(true)
        model.pick("Friends")
        #expect(model.query == "Friends")
        // What is typed is no longer offered, but the line is not
        // changed under the focus.
        #expect(model.names.isEmpty)
        #expect(model.offers.map(\.name) == ["Friends"])
        #expect(model.picksFound == 0)
        await model.settled()
        #expect(model.offers.map(\.name) == ["Friends"])
        #expect(model.picksFound == 1)
        #expect(model.pickedCard == BrowseCard(row: .found(.series), titleID: friends.id))
        #expect(log.lines.last == "search: the focus goes from the name to its title's poster")
        // The focus is on the poster: the line is brought up to what is typed.
        model.nameFocus(false)
        #expect(model.offers.map(\.name) == ["Friends: The Reunion"])
    }

    @Test func theFocusGoesToThePosterOfTheTitleThatWasPickedInWhicheverRowItIs() async {
        let series = Title(id: "tt1", kind: .series, name: "Blade Runner 2099")
        let film = Title(id: "tt2", kind: .film, name: "Blade Runner")
        let later = Title(id: "tt3", kind: .film, name: "Blade Runner 2049")
        let log = RecordingLog()
        let model = model(FakeCatalogue(onSearch: { _ in SearchResults(series: [series], films: [later, film]) }),
                          list: MemoryMyList([film]), log: log)
        model.refreshListed()
        model.nameFocus(true)
        model.pick("Blade Runner")
        await model.settled()
        // Not the first poster, which is a series that only begins so.
        #expect(model.firstCard == BrowseCard(row: .found(.series), titleID: "tt1"))
        #expect(model.pickedCard == BrowseCard(row: .found(.film), titleID: "tt2"))
        #expect(log.lines.last == "search: the focus goes from the name to its title's poster")
    }

    @Test func aSeriesAndAFilmOfOneNameAreToldApartByWhatTheViewerHas() async {
        let series = Title(id: "tt2802850", kind: .series, name: "Fargo")
        let film = Title(id: "tt0116282", kind: .film, name: "Fargo")
        let model = model(FakeCatalogue(onSearch: { _ in SearchResults(series: [series], films: [film]) }), list: MemoryMyList([film]))
        model.refreshListed()
        model.nameFocus(true)
        model.pick("Fargo")
        await model.settled()
        #expect(model.pickedCard == BrowseCard(row: .found(.film), titleID: film.id))
    }

    @Test func aNameWrittenAnotherWayIsTheSameAndOneThatOnlyBeginsSoIsNot() async {
        // A name the catalogue offered: nobody's own. Capitals, accents
        // and punctuation aside it is the film's; nothing nearer counts.
        let first = Title(id: "tt1", kind: .series, name: "Spider-Man: The Animated Series")
        let film = Title(id: "tt2", kind: .film, name: "Spider-Man")
        let model = model(FakeCatalogue(onSearch: { _ in SearchResults(series: [first], films: [film]) }))
        for letter in "spider" { model.press(.character(letter)) }
        await model.settled()
        model.nameFocus(true)
        model.pick("Spider-Man")
        await model.settled()
        #expect(model.pickedCard == BrowseCard(row: .found(.film), titleID: "tt2"))
    }

    @Test func aTitleTooFarAlongItsRowOrNotFoundLeavesTheFirstPoster() async {
        let others = (1...6).map { Title(id: "tt\($0)", kind: .film, name: "Up and Away \($0)") }
        let film = Title(id: "tt9", kind: .film, name: "Up")
        let log = RecordingLog()
        let model = model(FakeCatalogue(onSearch: { _ in SearchResults(series: [], films: others + [film]) }),
                          list: MemoryMyList([film]), log: log)
        model.refreshListed()
        model.nameFocus(true)
        model.pick("Up")
        await model.settled()
        #expect(model.pickedCard == BrowseCard(row: .found(.film), titleID: "tt1"))
        #expect(log.lines.last == "search: the focus goes from the name to the first poster found for it")
    }

    @Test func aPickIsAskedForAtOnceWithoutTheTypingsRest() async {
        let friends = friends
        let calls = Counter()
        let slow = SearchModel(catalogue: FakeCatalogue(onSearch: { _ in
            calls.bump()
            return SearchResults(series: [friends], films: [])
        }), list: MemoryMyList([friends]), history: MemoryWatchHistory(), log: RecordingLog(), rest: .seconds(30))
        slow.refreshListed()
        slow.nameFocus(true)
        slow.pick("Friends")
        await out(1, calls)
        await slow.settled()
        #expect(calls.value == 1)
        #expect(slow.picksFound == 1)
    }

    @Test func thePostersDoNotTakeTheFocusFromWhoeverLeftTheNameOrTypedOn() async {
        let friends = friends
        let model = model(FakeCatalogue(onSearch: { _ in
            try? await Task.sleep(for: .milliseconds(30))
            return SearchResults(series: [friends], films: [])
        }), list: MemoryMyList([friends]))
        model.refreshListed()
        // Back on the keys before the answer came.
        model.nameFocus(true)
        model.pick("Friends")
        model.nameFocus(false)
        await model.settled()
        #expect(model.state.value?.series == [friends])
        #expect(model.picksFound == 0)
        // A letter typed after the pick: its answer is no pick's.
        model.press(.clear)
        model.nameFocus(true)
        model.pick("Friends")
        model.press(.delete)
        await model.settled()
        #expect(model.query == "Friend")
        #expect(model.picksFound == 0)
    }

    @Test func aPickThatFindsNothingLeavesTheFocusWhereItIs() async {
        let friends = friends
        let model = model(FakeCatalogue(onSearch: { _ in SearchResults(series: [], films: []) }), list: MemoryMyList([friends]))
        model.refreshListed()
        model.nameFocus(true)
        model.pick("Friends")
        await model.settled()
        #expect(model.state == .loaded(SearchResults(series: [], films: [])))
        #expect(model.picksFound == 0)
        #expect(model.offers.map(\.name) == ["Friends"])
    }

    @Test func aNameTypedLetterByLetterMovesNoFocus() async {
        let friends = friends
        let model = model(FakeCatalogue(onSearch: { _ in SearchResults(series: [friends], films: []) }))
        for letter in "friends" { model.press(.character(letter)) }
        await model.settled()
        #expect(model.state.value?.series == [friends])
        #expect(model.picksFound == 0)
    }

    // MARK: the list

    @Test func downFromTheKeyboardLandsOnTheFirstPosterOfTheFirstRow() async {
        let friends = friends
        let film = Title(id: "tt1", kind: .film, name: "Friends with Benefits")
        let model = model(FakeCatalogue(onSearch: { term in
            SearchResults(series: term == "films only" ? [] : [friends, Title(id: "tt2", kind: .series, name: "Friends from College")],
                          films: term == "nothing" ? [] : [film])
        }))
        #expect(model.firstCard == nil)
        model.setQuery("friends")
        await model.settled()
        #expect(model.firstCard == BrowseCard(row: .found(.series), titleID: friends.id))
        model.setQuery("films only")
        await model.settled()
        #expect(model.firstCard == BrowseCard(row: .found(.film), titleID: film.id))
        model.setQuery("nothing")
        await model.settled()
        #expect(model.firstCard == BrowseCard(row: .found(.series), titleID: friends.id))
    }

    @Test func whatIsOnTheListIsMarkedAndAHeldPosterPutsItOnOrTakesItOff() {
        let list = MemoryMyList([friends])
        let log = RecordingLog()
        let model = model(FakeCatalogue(), list: list, log: log)
        let film = Title(id: "tt0083658", kind: .film, name: "Blade Runner")
        model.refreshListed()
        #expect(model.isOnMyList(friends) && !model.isOnMyList(film))
        model.toggleMyList(film)
        #expect(model.isOnMyList(film))
        #expect(list.titles() == [film, friends])
        model.toggleMyList(friends)
        #expect(!model.isOnMyList(friends))
        #expect(list.titles() == [film])
        #expect(log.lines == ["search: tt0083658 put on My List", "search: tt0108778 taken off My List"])
    }

    @Test func theListIsReadAgainAfterATitlesPageChangedIt() {
        let list = MemoryMyList()
        let model = model(FakeCatalogue(), list: list)
        #expect(!model.isOnMyList(friends))
        list.add(friends)
        model.refreshListed()
        #expect(model.isOnMyList(friends))
    }
}
