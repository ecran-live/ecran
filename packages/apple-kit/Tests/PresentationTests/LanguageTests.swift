import Domain
import Foundation
import Phrasebook
@testable import Presentation
import Testing
import TestSupport

/// The app in another language: which one it speaks, that a screen
/// model says its sentences in it, and that the log stays English.
@MainActor
@Suite struct LanguageTests {
    private let friends = Title(id: "tt0108778", kind: .series, name: "Friends")

    // MARK: which language

    @Test func theAppleTVsOwnLanguageUntilSomebodyChoosesOne() {
        let log = RecordingLog()
        let model = LanguageModel(store: MemoryLanguage(), log: log, preferred: ["ro-RO", "en-GB"])
        #expect(model.language == .romanian && !model.isChosen)
        #expect(model.phrasebook.sections.settings == "Setări")
        #expect(model.summary == "Limba acestui Apple TV, până când alegi una aici.")
        #expect(LanguageModel(store: MemoryLanguage(), log: log, preferred: ["de-DE"]).language == .english)
        #expect(log.lines.first == "language: Romanian, the device's own")
    }

    /// The device is the one the model was told; the Apple TV where it was told none.
    @Test func itsWordsNameTheDeviceItWasTold() {
        let onAMac = LanguageModel(store: MemoryLanguage(), log: RecordingLog(), preferred: ["en-GB"], device: .mac)
        #expect(onAMac.summary == "The Mac's own language, until one is chosen here.")
        #expect(onAMac.phrasebook.setup.pairThisDevice == "Pair this Mac")
        onAMac.choose(.romanian)
        #expect(onAMac.phrasebook.setup.pairThisDevice == "Asociază acest Mac")
        let told = LanguageModel(store: MemoryLanguage(), log: RecordingLog(), preferred: ["en-GB"])
        #expect(told.phrasebook.setup.pairThisDevice == "Pair this Apple TV")
    }

    @Test func aChoiceIsKeptAndTheNextStartSpeaksIt() {
        let store = MemoryLanguage()
        let log = RecordingLog()
        let model = LanguageModel(store: store, log: log, preferred: ["en-GB"])
        #expect(model.language == .english && model.languages == [.english, .romanian])
        model.choose(.romanian)
        #expect(model.language == .romanian && model.isChosen && store.language() == .romanian)
        #expect(model.summary.hasPrefix("Tot ce spune aplicația."))
        // Whatever the Apple TV speaks by then.
        let next = LanguageModel(store: store, log: log, preferred: ["en-GB"])
        #expect(next.language == .romanian && next.isChosen)
        #expect(log.lines == ["language: English, the device's own", "settings: the app speaks Romanian",
                              "language: Romanian, chosen in the settings"])
    }

    @Test func choosingTheOneItSpeaksAlreadyKeepsItFromFollowingTheAppleTV() {
        let store = MemoryLanguage()
        let log = RecordingLog()
        let model = LanguageModel(store: store, log: log, preferred: ["en-GB"])
        model.choose(.english)
        #expect(model.isChosen && store.language() == .english)
        #expect(LanguageModel(store: store, log: log, preferred: ["ro-RO"]).language == .english)
        // A second press changes nothing and says nothing.
        let said = log.lines.count
        model.choose(.english)
        #expect(log.lines.count == said)
    }

    // MARK: what outlives a change of the language follows it

    @Test func theSettingsModelsSayTheirWordsInTheLanguageOfTheMoment() {
        let language = LanguageModel(store: MemoryLanguage(), log: RecordingLog(), preferred: ["en-GB"])
        let phrases: Phrases = { language.phrasebook }
        let keyboard = SearchKeyboardModel(store: MemorySearchKeyboard(), log: RecordingLog(), phrases: phrases)
        let connection = ConnectionDetailsModel(store: MemoryConnectionDetails(), log: RecordingLog(), phrases: phrases)
        #expect(keyboard.action == "Use the Apple TV's keyboard" && connection.action == "Hide connection details")
        language.choose(.romanian)
        #expect(keyboard.action == "Folosește tastatura Apple TV-ului")
        #expect(keyboard.summary == "QWERTY, așezată ca tastatura unui calculator.")
        #expect(connection.action == "Ascunde detaliile despre conexiune")
        language.choose(.english)
        #expect(keyboard.action == "Use the Apple TV's keyboard")
    }

    @Test func aNewProfileIsOfferedANameInTheLanguageAndRefusedInIt() {
        let language = LanguageModel(store: MemoryLanguage(.romanian), log: RecordingLog())
        let profiles = ProfilesModel(store: MemoryProfileStore(nil), memory: MemoryProfileMemory(), log: RecordingLog(),
                                     phrases: { language.phrasebook })
        let proposal = profiles.proposal()
        #expect(proposal.picture == "fox" && proposal.name == "Vulpea Isteață")
        #expect(profiles.names(besides: nil).contains("Șeful Popcornului"))
        guard case .refused(let why) = profiles.add(named: "   ") else {
            Issue.record("a profile without a name was added")
            return
        }
        #expect(why == "Un profil are nevoie de un nume.")
        // The page that adds one names each picture as the language does, under the same ids.
        let page = ProfileEditModel(purpose: .adding, profiles: profiles, phrases: .romanian)
        #expect(page.heading == "Profil nou" && page.name == "Vulpea Isteață")
        #expect(page.avatars.map(\.id) == ProfileAvatars.all.map(\.id))
        page.choose(picture: "owl")
        #expect(page.name == "Bufnița de Noapte")
    }

    // MARK: a page made in a language

    @Test func aBrowsePagesRowsAreHeadedInTheLanguageAndLoggedInEnglish() async {
        let log = RecordingLog()
        let found = [friends]
        let popular = [FakeCatalogue.popular(.series), FakeCatalogue.popular(.film)]
        let model = BrowseModel(page: .home, catalogue: FakeCatalogue(onShelf: { _ in found }).naming(popular), history: MemoryWatchHistory(),
                                list: MemoryMyList(), log: log, viewer: "Ana", phrases: .romanian)
        await model.lookForShelves()
        #expect(model.shelves.map(\.name) == ["Seriale populare", "Filme populare"])
        #expect(model.continueHeading == "Continuă vizionarea, Ana" && model.listHeading == "Lista lui Ana")
        await model.load(model.shelves[0])
        #expect(log.lines.contains("home row \"Popular series\": 1 titles"))
        #expect(log.lines.allSatisfy { !$0.contains("Seriale") })
        let films = BrowseModel(page: .films, catalogue: FakeCatalogue().naming([ShelfQuery(named: "movies-genre-horror", kind: .film, order: .popular, genre: "Horror")]),
                                history: MemoryWatchHistory(), list: MemoryMyList(), log: log, phrases: .romanian)
        await films.lookForShelves()
        #expect(films.shelves.map(\.name).contains("Groază"))
        // A service's own page says the kind and the service in the language; the log in English.
        let service = BrowseModel(page: .service(.netflix), catalogue: FakeCatalogue(),
                                  charts: FakeCharts { _ in ChartTitles(series: found, films: []) },
                                  history: MemoryWatchHistory(), list: MemoryMyList(), log: log, phrases: .romanian)
        #expect(service.shelves.map(\.name) == ["Seriale în tendințe pe Netflix", "Filme în tendințe pe Netflix"])
        await service.load(service.shelves[0])
        #expect(log.lines.contains("Netflix's page row \"Trending series on Netflix\": 1 titles"))
    }

    @Test func aRowThatFailsSaysSoInTheLanguageAndTheLogHasTheExactWords() async {
        let log = RecordingLog()
        let model = BrowseModel(page: .home, catalogue: FakeCatalogue(onShelf: { _ in
            throw Failure("The server did not answer within 15 s.", .timedOut(seconds: 15), from: .server)
        }).naming([FakeCatalogue.popular(.series), FakeCatalogue.popular(.film)]), history: MemoryWatchHistory(), list: MemoryMyList(), log: log, phrases: .romanian)
        await model.lookForShelves()
        for shelf in model.shelves { await model.load(shelf) }
        #expect(model.problem == "Serverul nu a răspuns în 15 s.")
        #expect(log.lines.contains("home row \"Popular series\" failed: The server did not answer within 15 s."))
    }

    @Test func theListsPageCountsInTheLanguage() {
        let titles = [friends, Title(id: "tt0083658", kind: .film, name: "Blade Runner")]
        let model = MyListModel(list: MemoryMyList(titles), kept: MemoryListArrangement(), log: RecordingLog(), phrases: .romanian)
        #expect(model.heading == "Lista mea")
        #expect(model.summary == "2 titluri: 1 serial, 1 film")
        #expect(MyListModel.Order.allCases.map { $0.label(in: Phrasebook.romanian.myList) } == ["Cele mai noi", "De la A la Z"])
    }

    // MARK: the rules that word a value

    @Test func aVersionIsWordedInTheLanguage() {
        let row = StreamRow(id: 0, delivery: .ownFile, source: "Home", resolution: "1080P", release: "Friends.S10.1080p",
                            url: URL(string: "https://server.test/a"), fileBytes: 1_740_000_000, sourceCount: 113)
        #expect(VersionWords.summary(of: row, in: .romanian) == "1080p · 1,7 GB")
        #expect(VersionWords.summary(of: row) == "1080p · 1.7 GB")
        #expect(VersionWords.delivery(of: row, in: .romanian) == "De pe server · 113 surse")
    }

    @Test func aFilesTracksAreNamedInTheLanguage() {
        let romanian = MediaTrack(kind: .subtitles, id: 2, language: "rum", isOn: true)
        let english = MediaTrack(kind: .audio, id: 1, language: "eng", codec: "ac3", channels: 6, isOn: true)
        #expect(TrackWords.name(of: romanian, in: .romanian) == "Română")
        #expect(TrackWords.name(of: MediaTrack(kind: .audio, id: 4), in: .romanian) == "Pista 4")
        #expect(TrackWords.summary(of: [english, romanian], in: .romanian) == "Subtitrare în română · Audio în engleză")
        #expect(TrackWords.summary(of: [english, romanian]) == "Romanian subtitles · English audio")
        // The log's words do not follow the language.
        #expect(TrackWords.order(.subtitles, track: romanian) == "subtitles #2 Romanian")
    }

    @Test func whatIsLeftAndAnEstimateInTheLanguage() {
        #expect(ClockText.left(19 * 60, in: Phrasebook.romanian.player) == "încă 19 min")
        #expect(ClockText.left(30, in: Phrasebook.romanian.player) == "mai puțin de un minut")
        #expect(StartEstimate.words(30, in: Phrasebook.romanian.player) == "aproximativ 30 de secunde")
        #expect(StartEstimate.words(30) == "about 30 seconds")
        #expect(PlainWords.waiting(on: "the sources (no data; the server answers)", in: Phrasebook.romanian.player)
            == "Serverul încă aduce acest fișier de la sursele lui.")
        #expect(PlainWords.failure("The download failed: the server answered HTTP 404.", in: .romanian)
            == "Serverul nu mai are această versiune. Încearcă alta.")
    }

    @Test func menuLeadsHomeFromEverySectionButHomeWhichItLeaves() {
        #expect(AppSection.home.menuLeadsTo == nil)
        for section in AppSection.allCases where section != .home {
            #expect(section.menuLeadsTo == .home)
        }
    }

    @Test func theSectionsAreNamedInTheLanguageAndTheLogKeepsTheEnglishOnes() {
        #expect(AppSection.allCases.map { $0.name(in: Phrasebook.romanian.sections) }
            == ["Căutare", "Acasă", "Seriale", "Filme", "Anime", "Setări", "Profiluri"])
        #expect(AppSection.settings.logName == "Settings")
    }
}
