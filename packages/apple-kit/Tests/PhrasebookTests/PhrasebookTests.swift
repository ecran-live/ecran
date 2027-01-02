import Domain
import Foundation
@testable import Phrasebook
import Releases
import Testing

/// The phrasebook: that each language has every page, says what it
/// should, and puts a number into a sentence by its own rules.
@Suite struct PhrasebookTests {
    private let english = Phrasebook.english
    private let romanian = Phrasebook.romanian

    @Test func eachLanguageHasItsOwnBook() {
        #expect(Phrasebook.of(.english).language == .english)
        #expect(Phrasebook.of(.romanian).language == .romanian)
        #expect(english.sections.home == "Home" && romanian.sections.home == "Acasă")
        #expect(AppLanguage.allCases.map(\.ownName) == ["English", "Română"])
    }

    // MARK: every sentence is there, in both

    /// A page's fixed sentences, by name: its stored constants.
    private func sentences(of page: Any) -> [String: String] {
        var found: [String: String] = [:]
        for child in Mirror(reflecting: page).children {
            guard let label = child.label else { continue }
            if let text = child.value as? String { found[label] = text }
            if let lines = child.value as? [String] { found[label] = lines.joined(separator: "\n") }
        }
        return found
    }

    private var pages: [(name: String, english: Any, romanian: Any)] {
        [("common", english.common, romanian.common), ("sections", english.sections, romanian.sections),
         ("browse", english.browse, romanian.browse), ("search", english.search, romanian.search),
         ("myList", english.myList, romanian.myList), ("title", english.title, romanian.title),
         ("versions", english.versions, romanian.versions), ("player", english.player, romanian.player),
         ("tracks", english.tracks, romanian.tracks), ("connection", english.connection, romanian.connection),
         ("settings", english.settings, romanian.settings), ("profiles", english.profiles, romanian.profiles),
         ("setup", english.setup, romanian.setup), ("failures", english.failures, romanian.failures),
         ("menus", english.menus, romanian.menus), ("updates", english.updates, romanian.updates)]
    }

    @Test func noSentenceIsEmptyInEitherLanguage() {
        for page in pages {
            for (language, book) in [("English", page.english), ("Romanian", page.romanian)] {
                let said = sentences(of: book)
                #expect(!said.isEmpty, "\(language) \(page.name) has no sentences")
                for (name, text) in said {
                    #expect(!text.trimmingCharacters(in: .whitespaces).isEmpty, "\(language) \(page.name).\(name) is empty")
                }
            }
        }
    }

    /// A sentence left in English in the Romanian book shows here. The
    /// words the two languages share are named, so that a new one is a
    /// decision and not an oversight.
    @Test func romanianSaysNothingInEnglishButTheWordsTheTwoShare() {
        let shared: Set<String> = ["Server", "Standard", "Anime", "Audio", "Trailer", "Beta"]
        for page in pages {
            let inEnglish = sentences(of: page.english)
            for (name, text) in sentences(of: page.romanian) where inEnglish[name] == text {
                #expect(shared.contains(text), "Romanian \(page.name).\(name) is the English \"\(text)\"")
            }
        }
    }

    /// Why a newer version was not heard of, not fetched or not installed:
    /// a sentence of its own for every word, in both languages, none the
    /// word itself and none left in English.
    @Test func everyReasonANewerVersionWasNotHadHasItsOwnSentence() {
        let installs: [InstallAnswer] = [.waits, .silent] + NotInstalled.allCases.map(InstallAnswer.not)
        for (book, other) in [(english.updates, romanian.updates), (romanian.updates, english.updates)] {
            let heard = NotHeard.allCases.map(book.notHeard), fetched = NotFetched.allCases.map(book.notFetched)
            let installed = installs.map(book.notInstalled)
            #expect(Set(heard).count == NotHeard.allCases.count)
            #expect(Set(fetched).count == NotFetched.allCases.count)
            #expect(Set(installed).count == installs.count && installs.count == 14)
            for sentence in heard + fetched + installed {
                #expect(sentence.count > 20 && !sentence.hasSuffix(".") && sentence.contains(" "), "\(sentence)")
            }
            #expect(Set(heard + fetched + installed).isDisjoint(with: NotHeard.allCases.map(other.notHeard) + NotFetched.allCases.map(other.notFetched) + installs.map(other.notInstalled)))
        }
        // The bounds are the rules' own numbers.
        #expect(english.updates.notHeard(.tooLarge).contains("16 KiB") && english.updates.notFetched(.tooLarge).contains("256 MiB"))
    }

    /// The choices are named as the server's own page names them: whoever
    /// chose there chooses here.
    @Test func theChoicesOfAnUpdateAreTheServersOwnWords() {
        let page = english.updates
        #expect([page.checkForUpdates, page.allReleases, page.securityFixesOnly, page.off] == ["Check for updates", "All releases", "Security fixes only", "Off"])
        #expect([page.channel, page.stable, page.beta] == ["Channel", "Stable", "Beta"])
        #expect(page.fetchByItself == "Fetch a newer version by itself" && page.askNow == "Ask now")
        #expect(english.menus.checkForUpdates == "Check for Updates…" && romanian.menus.checkForUpdates == "Caută actualizări…")
    }

    /// A menu's item is written as its language writes one, with the
    /// number in it by that language's rules.
    @Test func aMenusItemsAreWrittenAsEachLanguageWritesThem() {
        #expect(english.menus.back(seconds: 10) == "Back 10 Seconds" && english.menus.forward(seconds: 10) == "Forward 10 Seconds")
        #expect(romanian.menus.back(seconds: 10) == "Înapoi 10 secunde" && romanian.menus.forward(seconds: 30) == "Înainte 30 de secunde")
        #expect(english.menus.goBack == "Back" && romanian.menus.goBack == "Înapoi")
        // What a page's button says in small letters, a menu says large.
        #expect(english.player.skipIntro == "Skip intro" && english.menus.skipIntro == "Skip Intro")
        #expect(english.menus.acknowledgements == "Acknowledgements" && romanian.menus.acknowledgements == "Mențiuni")
    }

    /// The subtitles' page says where the same choices are while
    /// something plays: under the bar's own button, by the name the
    /// bar gives it. ("Press down" was true until the bar had buttons.)
    @Test func theSubtitlesPageNamesTheBarsButtonForTheSameChoices() {
        for book in [english, romanian] {
            #expect(book.settings.samePanelWhilePlaying.contains(book.player.subtitles))
        }
        #expect(english.settings.samePanelWhilePlaying == "While something plays, press the centre and choose Subtitles for the same choices.")
        #expect(romanian.settings.samePanelWhilePlaying == "În timpul redării, apasă pe centru și alege Subtitrare pentru aceleași opțiuni.")
    }

    // MARK: numbers in a sentence

    @Test(arguments: [(1, "1 film"), (2, "2 filme"), (19, "19 filme"), (20, "20 de filme"), (21, "21 de filme"),
                      (100, "100 de filme"), (101, "101 filme"), (119, "119 filme"), (120, "120 de filme"), (0, "0 filme")])
    func romanianPutsDeBeforeANounFromTwentyOn(count: Int, said: String) {
        #expect(romanian.myList.films(count) == said)
    }

    @Test func aStartIsEstimatedInEachLanguagesOwnWords() {
        #expect(english.player.startingIn(english.player.about(seconds: 20)) == "Starting in about 20 seconds")
        #expect(romanian.player.startingIn(romanian.player.about(seconds: 20)) == "Începe în aproximativ 20 de secunde")
        #expect(romanian.player.about(seconds: 5) == "aproximativ 5 secunde")
        #expect(romanian.player.about(minutes: 3) == "aproximativ 3 minute")
        #expect(romanian.player.aboutAMinute == "aproximativ un minut")
    }

    @Test func whatIsLeftOfAPlay() {
        #expect(english.player.left(hours: 0, minutes: 19) == "19 min left")
        #expect(english.player.left(hours: 2, minutes: 0) == "2 h left")
        #expect(english.player.left(hours: 1, minutes: 40) == "1 h 40 min left")
        #expect(romanian.player.left(hours: 0, minutes: 19) == "încă 19 min")
        #expect(romanian.player.left(hours: 1, minutes: 40) == "încă 1 h 40 min")
    }

    @Test func aListIsCounted() {
        #expect(english.myList.titles(12, [english.myList.series(8), english.myList.films(4)]) == "12 titles: 8 series, 4 films")
        #expect(english.myList.films(1) == "1 film")
        #expect(romanian.myList.titles(12, [romanian.myList.series(8), romanian.myList.films(4)]) == "12 titluri: 8 seriale, 4 filme")
        #expect(romanian.myList.series(1) == "1 serial")
        #expect(romanian.versions.fromTheServer(sources: 113) == "De pe server · 113 surse")
        #expect(romanian.versions.fromTheServer(sources: 1) == "De pe server · 1 sursă")
        #expect(english.versions.fromTheServer(sources: 1) == "From the server · 1 source")
    }

    // MARK: the rows' headings

    @Test func aRowsHeadingInEachLanguage() {
        let rows: [(ShelfHeading, String, String)] = [
            (.popular(.series), "Popular series", "Seriale populare"),
            (.new(.films), "New films", "Filme noi"),
            (.topRated(.films), "Top rated films", "Cele mai apreciate filme"),
            (.genre("Comedy", .series), "Comedy series", "Seriale de comedie"),
            (.genre("Family", .films), "Films for the family", "Filme pentru familie"),
            (.genre("Sci-Fi", .films), "Sci-Fi films", "Filme SF"),
            (.popularHere, "Popular", "Populare"),
            (.newThisYear, "New this year", "Noi anul acesta"),
            (.genreHere("Horror"), "Horror", "Groază"),
            (.popularAnime(.series), "Popular anime series", "Seriale anime populare"),
            (.topRatedAnime(.films), "Top rated anime films", "Cele mai apreciate filme anime"),
            (.animeGenre("Action"), "Action anime", "Anime de acțiune"),
            // What a server's catalogue ranks, and a series' genres as it files them.
            (.trendingThisWeek(.series), "Trending series this week", "Seriale în tendințe săptămâna aceasta"),
            (.trendingThisWeek(.films), "Trending films this week", "Filme în tendințe săptămâna aceasta"),
            (.genreHere("Action & Adventure"), "Action & Adventure", "Acțiune și aventură"),
            (.genreHere("Sci-Fi & Fantasy"), "Sci-Fi & Fantasy", "SF și fantasy"),
            (.animeGenre("Action & Adventure"), "Action & Adventure anime", "Anime de acțiune și aventură"),
            (.animeGenre("Sci-Fi & Fantasy"), "Sci-Fi & Fantasy anime", "Anime SF și fantasy"),
            (.becauseYouWatched("Friends"), "Because you watched Friends", "Pentru că ai vizionat Friends"),
        ]
        for (heading, inEnglish, inRomanian) in rows {
            #expect(english.browse.heading(heading) == inEnglish)
            #expect(romanian.browse.heading(heading) == inRomanian)
        }
    }

    @Test func aTitlesGenresAreInTheLanguageWhereItHasAWordForThem() {
        #expect(["Action", "Drama", "Sci-Fi"].map(romanian.browse.genre) == ["Acțiune", "Dramă", "SF"])
        #expect(["Crime", "Documentary", "Family"].map(romanian.browse.genre) == ["Crimă", "Documentar", "Familie"])
        #expect(romanian.browse.genre("Film-Noir") == "Film-Noir")
        #expect(["Action", "Drama", "Sci-Fi"].map(english.browse.genre) == ["Action", "Drama", "Sci-Fi"])
    }

    @Test func aGenreTheBookDoesNotKnowIsShownAsTheCatalogueHasIt() {
        #expect(romanian.browse.heading(.genreHere("Western")) == "Western")
        #expect(romanian.browse.heading(.genre("Western", .films)) == "Filme Western")
    }

    // MARK: failures

    @Test func aFailureIsSaidInTheLanguageWhereItsKindIsKnown() {
        let timedOut = Failure("The server did not answer within 15 s.", .timedOut(seconds: 15), from: .server)
        #expect(english.failures.sentence(for: timedOut) == "The server did not answer within 15 s.")
        #expect(romanian.failures.sentence(for: timedOut) == "Serverul nu a răspuns în 15 s.")
        let refused = Failure("The server answered HTTP 502.", .status(502), from: .server)
        #expect(english.failures.sentence(for: refused) == refused.message)
        #expect(romanian.failures.sentence(for: refused) == "Serverul a răspuns cu HTTP 502.")
        // One of no kind the app knows keeps its own words.
        #expect(romanian.failures.sentence(for: Failure("Something else.")) == "Something else.")
    }

    @Test func everyKindOfFailureIsTheAdaptersOwnSentenceInEnglish() {
        let kinds: [(Failure.Reason, Failure.Party, String)] = [
            (.titleNotAskable, .server, "This title's id is not one the server can be asked for."),
            (.unknownTitle, .server, "The server does not know this title."),
            (.rowNotAskable, .server, "This row is not one the server can be asked for."),
            (.searchNotSendable, .server, "This search cannot be sent to the server."),
            (.searchInterrupted, .server, "The search was interrupted."),
            (.titleNotTellable, .server, "This title's id is not one the server can be told about."),
            (.unreachable("offline"), .server, "Could not reach the server: offline"),
            (.notSecure(host: "ecran.example.com"), .server,
             "No secure connection could be made to ecran.example.com. Its certificate may be over, or for another name: tell whoever runs the server."),
            (.notSecure(host: "trakt.example.com"), .sharing, "No secure connection could be made to trakt.example.com. Try again later."),
            (.unreadable, .server, "The server sent an answer this app cannot read."),
            (.guestOver, .server, "Your time at this server is over. Ask whoever invited you for another day."),
            (.askedTooMuch, .server, "That was too much in a row for this server. Wait a moment and try again."),
        ]
        for (reason, party, said) in kinds {
            #expect(english.failures.sentence(reason, from: party) == said)
            #expect(romanian.failures.sentence(reason, from: party) != said)
        }
    }

    // MARK: what is not a sentence

    @Test func aDayAndANumberAreWrittenAsTheLanguageWritesThem() {
        let day = Date(timeIntervalSince1970: 393_811_200) // 25 June 1982, UTC
        #expect(english.longDay(day) == "25 June 1982")
        #expect(romanian.longDay(day) == "25 iunie 1982")
        #expect(english.decimal(1.74) == "1.7" && romanian.decimal(1.74) == "1,7")
        #expect(english.versions.gigabytes(english.decimal(1.74)) == "1.7 GB")
        #expect(romanian.decimal(850, places: 0) == "850")
    }

    @Test func anotherLanguageIsNamedInThisOne() {
        #expect(english.languageName(of: "ro") == "Romanian" && english.languageName(of: "en") == "English")
        #expect(romanian.languageName(of: "ro") == "Română" && romanian.languageName(of: "en") == "Engleză")
        #expect(english.languageName(of: "zxx-nothing") == nil)
        #expect(romanian.tracks.subtitles(in: "Engleză") == "Subtitrare în engleză")
    }

    // MARK: the profiles' names

    @Test func everyPictureHasANameInEachLanguageThatAProfileMayHave() {
        let pictures = ["fox", "panda", "owl", "penguin", "cat", "dog", "lion", "frog", "unicorn", "octopus", "koala", "tiger",
                        "monkey", "bear", "rabbit", "dino", "robot", "alien", "rocket"]
        for book in [english, romanian] {
            let names = pictures.compactMap(book.profiles.name(ofPicture:)) + book.profiles.moreNames
            #expect(names.count == pictures.count + 6)
            #expect(Set(names).count == names.count, "two profiles would be offered the same name")
            // `ProfilesModel.longestName`.
            #expect(names.allSatisfy { $0.count <= 20 }, "\(names.filter { $0.count > 20 }) are longer than a name may be")
        }
        #expect(romanian.profiles.name(ofPicture: "fox") == "Vulpea Isteață")
        #expect(romanian.profiles.name(ofPicture: "nothing") == nil)
    }
}
