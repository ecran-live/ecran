import AppKit
import XCTest

/// The app from its first page to a film that plays, as a person does it
/// and with nobody's hand: paired by a code with a real server, the
/// server's collection in the library, a film played, paused, jumped in
/// and left, and taken up again from where it was left; an episode
/// whose intro is gone past and whose credits bring the next one; a
/// play's keys and the menu bar; a title's page with its versions; and
/// the search, the list and what was finished; the rows the server's
/// catalogue names and what its search finds; who is watching, with
/// the settings; a film left on one Mac and taken up on another; a play
/// as a line of the history, and forgotten there; and what the app says
/// of what others wrote.
///
/// It runs the app in English, against a server of its own (`Stage`),
/// and apart: what a run keeps (the server it joined, what was watched)
/// is kept under the spec's own name and begins with nothing, so that
/// every run is a first one, and whoever uses this Mac finds the app as
/// they left it. It takes the pointer and the keyboard while it runs.
@MainActor
final class PlayTests: XCTestCase {
    private var stage: Stage!
    private var app: XCUIApplication!

    /// The film of the stage's collection: a test picture, three minutes long.
    private let film = "Night of the Living Dead"
    /// The series of the stage's collection: two episodes of two minutes,
    /// each with an intro from 0:05 to 0:25 and credits from 1:40.
    private let series = "Sherlock Holmes"

    override func setUp() async throws {
        continueAfterFailure = false
        stage = try Stage()
        app = theApp(apart: "spec")
    }

    /// The app, to be started apart under a name: what it keeps is that
    /// name's own and begins with nothing, so two names are two Macs.
    private func theApp(apart name: String) -> XCUIApplication {
        // The app Xcode built for the spec; or the one the run names (`ECRAN_APP`):
        // a build for other Macs, driven as it is signed and handed on.
        let named = ProcessInfo.processInfo.environment["ECRAN_APP"].flatMap { $0.isEmpty ? nil : URL(fileURLWithPath: $0) }
        let app = named.map { XCUIApplication(url: $0) } ?? XCUIApplication()
        // Apart, and with nothing of an earlier run's window: macOS opens an app
        // in full screen, in a desktop of its own, where it was last quit so.
        app.launchArguments = ["-AppleLanguages", "(en)", "-apart", name, "-pairWith", stage.server,
                               "-ApplePersistenceIgnoreState", "YES"]
        return app
    }

    override func tearDown() async throws {
        app?.terminate()
    }

    func testFromTheCodeToAFilmThatPlaysAndIsTakenUpAgain() throws {
        try pairAndOpenTheLibrary()
        let picture = try play(film)
        let began = try wait(60, "the film to play") { self.seconds(of: picture).flatMap { $0 >= 2 ? $0 : nil } }
        keep("a film plays")

        // Space pauses: the place stands still, and the bar is up.
        app.typeKey(" ", modifierFlags: [])
        _ = try wait(10, "the pause to show") { self.isPaused(picture) ? true : nil }
        let held = try XCTUnwrap(seconds(of: picture))
        XCTAssertGreaterThanOrEqual(held, began)
        usleep(1_500_000)
        XCTAssertEqual(seconds(of: picture), held, "a paused film went on")
        keep("a film paused, its bar up")

        // The pointer over the line: the scene at that place stands over it, with its time, and nothing jumps.
        let line = app.descendants(matching: .any)["player.line"]
        XCTAssertTrue(line.waitForExistence(timeout: 5), "a paused film shows no bar with its line")
        line.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.5)).hover()
        let scene = app.descendants(matching: .any)["player.scene"]
        XCTAssertTrue(scene.waitForExistence(timeout: 5), "the line shows no scene of the place under the pointer")
        XCTAssertTrue(["2:14", "2:15", "2:16"].contains(scene.label), "three quarters along a film of three minutes is \(scene.label)")
        XCTAssertEqual(seconds(of: picture), held, "pointing at the line moved the film")
        keep("the scene under the pointer on the line")

        // A click in the middle of the line goes to the film's middle.
        line.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).click()
        let there = try wait(20, "the jump to the middle") { self.seconds(of: picture).flatMap { (85...95).contains($0) ? $0 : nil } }

        // Space plays again, from there.
        app.typeKey(" ", modifierFlags: [])
        _ = try wait(30, "the film to go on from the middle") { self.seconds(of: picture).flatMap { $0 >= there + 2 && !self.isPaused(picture) ? $0 : nil } }

        // Esc takes the bar away where it is up, then leaves: the library is back.
        try leaveThePlayer(picture)
        keep("the library after a film was left")

        // What was left is first of what there is to go on watching, and a click takes it up there.
        XCTAssertTrue(app.staticTexts["Continue watching"].waitForExistence(timeout: 20), "a film left in its middle is not offered to go on with")
        let again = app.buttons.matching(identifier: "continue.card").matching(NSPredicate(format: "label CONTAINS %@", film)).firstMatch
        XCTAssertTrue(again.waitForExistence(timeout: 10), "the row has no card of the film")
        again.click()
        XCTAssertTrue(picture.waitForExistence(timeout: 30), "the player did not come again")
        _ = try wait(60, "the film to go on from where it was left") { self.seconds(of: picture).flatMap { $0 >= there ? $0 : nil } }
        try leaveThePlayer(picture)
    }

    func testAnEpisodesIntroIsGonePastAndItsCreditsBringTheNextEpisode() throws {
        try pairAndOpenTheLibrary()

        // Play on a series is its next episode for whoever watches: the first, for somebody new.
        let picture = try play(series)
        _ = try wait(60, "the first episode to play") { picture.label.contains("S1 · E1") && (self.seconds(of: picture) ?? 0) >= 1 ? true : nil }

        // The file names its intro: the corner offers to go past it, and a click lands where it ends.
        let skip = app.buttons["player.offer.skip"]
        XCTAssertTrue(skip.waitForExistence(timeout: 15), "the corner does not offer to go past the intro the file names")
        XCTAssertEqual(skip.label, "Skip intro")
        keep("an episode's intro, with the offer to go past it")
        skip.click()
        let after = try wait(15, "the play to land past the intro") { self.seconds(of: picture).flatMap { $0 >= 25 ? $0 : nil } }
        XCTAssertLessThan(after, 40, "a click on \"Skip intro\" went further than the intro's end")
        XCTAssertFalse(skip.exists, "the offer stays after the intro")

        // Into the credits the file names, by the line: the corner offers the next episode, counting down.
        app.typeKey(" ", modifierFlags: [])
        let line = app.descendants(matching: .any)["player.line"]
        XCTAssertTrue(line.waitForExistence(timeout: 5), "a paused episode shows no bar with its line")
        line.coordinate(withNormalizedOffset: CGVector(dx: 0.86, dy: 0.5)).click()
        _ = try wait(20, "the jump into the credits") { self.seconds(of: picture).flatMap { (100...110).contains($0) ? $0 : nil } }
        app.typeKey(" ", modifierFlags: [])
        let next = app.buttons["player.offer.next"]
        XCTAssertTrue(next.waitForExistence(timeout: 15), "the corner does not offer the next episode while the credits play")
        XCTAssertTrue(next.label.hasPrefix("Next episode"), "the offer reads \(next.label)")
        keep("an episode's credits, with the next one offered")

        // Nobody presses anything: the next episode starts by itself, from its beginning.
        _ = try wait(40, "the second episode to play by itself") { picture.exists && picture.label.contains("S1 · E2") && (self.seconds(of: picture) ?? 0) >= 1 ? true : nil }
        XCTAssertLessThan(try XCTUnwrap(seconds(of: picture)), 30, "the next episode did not begin at its beginning")
        keep("the next episode, begun by itself")
        try leaveThePlayer(picture)
    }

    func testAPlaysKeysAndTheMenuBar() throws {
        try pairAndOpenTheLibrary()

        // The library has the window: the View menu's sections are its own, and no play is there for Playback.
        XCTAssertTrue(try item("Series", of: "View").isEnabled, "with the library in the window, View does not offer its sections")
        closeTheMenu()
        XCTAssertFalse(try item("Pause", of: "Playback").isEnabled, "Playback offers to pause where nothing plays")
        closeTheMenu()

        let picture = try play(film)
        let began = try wait(60, "the film to play") { self.seconds(of: picture).flatMap { $0 >= 2 ? $0 : nil } }

        // The window has taken the film's shape, and the film has it whole.
        _ = try wait(10, "the window to take the film's shape") {
            picture.frame.height > 0 && abs(picture.frame.width / picture.frame.height - 16.0 / 9) < 0.03 ? true : nil
        }
        keep("a film in a window of its own shape")

        // Right: ten seconds on, said at the picture's side for a moment, and no bar.
        app.typeKey(.rightArrow, modifierFlags: [])
        let mark = app.descendants(matching: .any)["player.jump"]
        XCTAssertTrue(mark.waitForExistence(timeout: 2), "a jump by an arrow is not said at the picture's side")
        XCTAssertEqual(mark.label, "+10 s", "one press of the arrow is one jump of ten seconds")
        keep("a jump by the right arrow")
        let on = try wait(10, "the jump forward") { self.seconds(of: picture).flatMap { $0 >= began + 9 ? $0 : nil } }
        // A jump lands on the file's next whole picture: the stage's film has one every two seconds.
        XCTAssertLessThan(on, began + 16, "one press of the arrow jumped more than once")
        // Left: back again.
        app.typeKey(.leftArrow, modifierFlags: [])
        _ = try wait(10, "the jump back") { self.seconds(of: picture).flatMap { $0 <= on - 4 ? $0 : nil } }

        // Down: the sound a step lower, and the bar comes with its slider, which says so. M: silent, and back.
        app.typeKey(.downArrow, modifierFlags: [])
        let level = app.sliders["player.sound"]
        XCTAssertTrue(level.waitForExistence(timeout: 5), "a change of the sound does not bring the bar with its slider")
        XCTAssertEqual(level.normalizedSliderPosition, 0.95, accuracy: 0.011, "one press of the down arrow is one step of the sound")
        app.typeKey("m", modifierFlags: [])
        _ = try wait(5, "the silence") { level.normalizedSliderPosition < 0.01 ? true : nil }
        keep("a film silenced, the bar up")
        app.typeKey("m", modifierFlags: [])
        app.typeKey(.upArrow, modifierFlags: [])
        _ = try wait(5, "the sound back, as loud as it was") { level.normalizedSliderPosition > 0.99 ? true : nil }

        // The menu bar says what a play can do now: what a film has no use for is dimmed, and never missing.
        XCTAssertTrue(try item("Forward 10 Seconds", of: "Playback").isEnabled)
        for name in ["Skip Intro", "Next Episode", "Watch the Credits", "Subtitles"] {
            let dimmed = app.menuBars.menuItems[name]
            XCTAssertTrue(dimmed.exists, "Playback has no \(name)")
            XCTAssertFalse(dimmed.isEnabled, "\(name) is offered for a film that has none")
        }
        XCTAssertTrue(app.menuBars.menuItems["Audio"].isEnabled, "a film with sound has no Audio to choose")
        XCTAssertTrue(app.menuBars.menuItems["Versions…"].isEnabled, "Playback does not offer the versions of what plays")
        // Pause from the menu, and Play from where Pause was.
        app.menuBars.menuItems["Pause"].click()
        _ = try wait(10, "the pause from the menu") { self.isPaused(picture) ? true : nil }
        try item("Play", of: "Playback").click()
        _ = try wait(10, "the play from the menu") { self.isPaused(picture) ? nil : true }
        // Under a play the library's sections are nobody's to change.
        XCTAssertFalse(try item("Series", of: "View").isEnabled, "View changes the library's section under a play")
        closeTheMenu()

        // F: the window has the screen whole. Esc: the window again, and the film still there.
        let window = app.windows.firstMatch
        let before = window.frame.size
        let screen = try XCTUnwrap(NSScreen.main?.frame.size)
        app.typeKey("f", modifierFlags: [])
        _ = try wait(10, "full screen") { abs(window.frame.width - screen.width) < 2 ? true : nil }
        // The window says its new size as it sets out for it: the picture is taken once it is there.
        usleep(2_500_000)
        keep("a film in full screen")
        app.typeKey(.escape, modifierFlags: [])
        _ = try wait(10, "the window back out of full screen") { abs(window.frame.width - before.width) < 2 ? true : nil }
        XCTAssertTrue(picture.exists, "Esc out of full screen left the play as well")
        _ = try wait(10, "the film to go on after full screen") { self.seconds(of: picture).flatMap { $0 > began ? $0 : nil } }
        usleep(2_500_000)
        keep("a film back in its window")
        try leaveThePlayer(picture)
        keep("the library after a play")

        // The library again: a section from the menu.
        try item("Series", of: "View").click()
        usleep(1_000_000)
        keep("the Series section, from the menu")
    }

    func testATitlesPageItsEpisodesAndItsVersions() throws {
        try pairAndOpenTheLibrary()

        // A click on a poster opens its title's page, in the library's place.
        let poster = card(named: series)
        XCTAssertTrue(poster.waitForExistence(timeout: 20), "\(series) is not in the collection's row")
        poster.click()
        let name = app.descendants(matching: .any)["title.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 10), "a click on a poster opened no page")
        _ = try wait(20, "the page to name its title") { name.label.contains(self.series) ? true : nil }

        // Somebody new: its Play is the first episode, once the catalogue has listed them.
        let play = app.buttons["title.play"]
        _ = try wait(30, "the page's Play to be the first episode") { play.isEnabled && play.label.contains("S1 · E1") ? true : nil }
        XCTAssertGreaterThanOrEqual(app.buttons.matching(identifier: "title.episode").count, 2, "the page lists no episodes")
        keep("a series' page")

        // A page is open over the section's own: the menu bar offers the way back.
        XCTAssertTrue(try item("Back", of: "View").isEnabled, "View offers no way back from a title's page")
        closeTheMenu()

        // Its versions, over the window: the first is what Play plays, and a click plays it.
        app.buttons["title.versions"].click()
        let versions = app.buttons.matching(identifier: "versions.row")
        XCTAssertTrue(versions.firstMatch.waitForExistence(timeout: 30), "the sheet lists no version of the episode")
        keep("the versions of an episode")
        versions.firstMatch.click()
        let picture = app.descendants(matching: .any)["player.picture"]
        XCTAssertTrue(picture.waitForExistence(timeout: 30), "a version that was chosen did not play")
        _ = try wait(60, "the chosen version to play") { picture.label.contains("S1 · E1") && (self.seconds(of: picture) ?? 0) >= 1 ? true : nil }

        // Over the play the menu bar lists them again, and marks the one that plays.
        try item("Versions…", of: "Playback").click()
        let playing = versions.matching(NSPredicate(format: "value == %@", "Playing now")).firstMatch
        XCTAssertTrue(playing.waitForExistence(timeout: 30), "over a play, no version is marked as the one playing")
        keep("the versions over a play")
        // Esc takes the list away, and the play goes on.
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(versions.firstMatch.waitForNonExistence(timeout: 5), "Esc did not take the versions away")
        XCTAssertTrue(picture.exists, "Esc over the versions left the play as well")

        // The play is left: the title's page is there as it was, and ⌘[ leads back to the library.
        try leaveThePlayer(picture, backTo: play)
        keep("a title's page after a play")
        app.typeKey("[", modifierFlags: .command)
        XCTAssertTrue(app.staticTexts["My collection"].waitForExistence(timeout: 10), "⌘[ did not lead back to the library")
    }

    func testTheSearchTheListAndWhatWasFinished() throws {
        try pairAndOpenTheLibrary()

        // The menu bar offers the search, and its key gives the field the keys: its page takes the library's place.
        // (By the key: the item itself stands over the window's own buttons, where a pointer left there brings up the system's tiles.)
        XCTAssertTrue(try item("Search", of: "View").isEnabled, "with the library in the window, View does not offer the search")
        closeTheMenu()
        app.typeKey("f", modifierFlags: .command)
        let field = app.textFields["search.field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5), "the side bar has no field to search in")
        XCTAssertTrue(app.staticTexts["Search for a series or a film"].waitForExistence(timeout: 5), "the search's page did not come")
        keep("the search, before anything is typed")

        // Letters typed: the catalogue's film by that name, as a poster. A right-click puts it on the list.
        field.click()
        field.typeText("night of the living")
        let found = card(named: film)
        XCTAssertTrue(found.waitForExistence(timeout: 30), "the search did not find \(film)")
        keep("what the search found")
        found.rightClick()
        let add = app.menuItems["Add to My List"]
        XCTAssertTrue(add.waitForExistence(timeout: 5), "a poster's menu does not offer the list")
        add.click()

        // My List, by its key: the film is on it, and a right-click takes it off.
        app.typeKey("5", modifierFlags: .command)
        XCTAssertTrue(app.staticTexts["mylist.heading"].waitForExistence(timeout: 5), "⌘5 did not open My List")
        XCTAssertTrue(card(named: film).waitForExistence(timeout: 10), "a title put on the list is not on its page")
        // The catalogue has a series and films by that name: whichever came first is the one on the list.
        XCTAssertTrue(["1 film", "1 series"].contains(words(of: app.staticTexts["mylist.summary"])),
                      "the list's page says \(words(of: app.staticTexts["mylist.summary"])) of one title")
        keep("My List")
        card(named: film).rightClick()
        let remove = app.menuItems["Remove from My List"]
        XCTAssertTrue(remove.waitForExistence(timeout: 5), "the list's own page does not offer to take a title off")
        remove.click()
        XCTAssertTrue(app.staticTexts["Nothing is on the list"].waitForExistence(timeout: 5), "the list's page does not say that it is empty")
        // And says how a title comes onto it, as a Mac does it.
        XCTAssertTrue(app.staticTexts["Right-click a poster, or click My List on a title's page, to put it here."].exists,
                      "the empty list does not say how a title is put on it with a pointer")

        // Home again. The film is played to its last minute and left: it was finished.
        app.typeKey("1", modifierFlags: .command)
        XCTAssertTrue(app.staticTexts["My collection"].waitForExistence(timeout: 10), "⌘1 did not open the home page")
        let picture = try play(film)
        _ = try wait(60, "the film to play") { self.seconds(of: picture).flatMap { $0 >= 1 ? $0 : nil } }
        app.typeKey(" ", modifierFlags: [])
        let line = app.descendants(matching: .any)["player.line"]
        XCTAssertTrue(line.waitForExistence(timeout: 5), "a paused film shows no bar with its line")
        line.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).click()
        _ = try wait(20, "the jump into the film's last minute") { self.seconds(of: picture).flatMap { $0 >= 150 ? $0 : nil } }
        try leaveThePlayer(picture)

        // The home page has the tile of what was finished, and its page has the film.
        let tile = app.buttons["home.watched"]
        XCTAssertTrue(tile.waitForExistence(timeout: 20), "a film that was finished brought no tile of what was watched")
        tile.click()
        XCTAssertTrue(app.staticTexts["watched.heading"].waitForExistence(timeout: 5), "the tile opened no page")
        XCTAssertTrue(card(named: film).waitForExistence(timeout: 10), "the film that was finished is not on the page of what was")
        keep("what was finished")
    }

    func testTheCataloguesRowsAndItsSearchAreTheServers() throws {
        try pairAndOpenTheLibrary()

        // Home: under the server's own rows, what its catalogue says is trending this week.
        // A row is made when it comes into the window, so the page is moved down until it is there.
        let page = app.windows.firstMatch
        let trending = app.staticTexts["Trending series this week"]
        _ = try wait(30, "Home's row of what is trending") {
            if trending.exists { return true }
            page.scroll(byDeltaX: 0, deltaY: -400)
            return nil
        }
        XCTAssertTrue(app.staticTexts["Trending films this week"].waitForExistence(timeout: 10), "Home has no row of the films that are trending")
        XCTAssertFalse(app.staticTexts["Popular series"].exists, "Home has a row of the app's own list beside the server's")
        keep("Home, with the rows the server's catalogue names")

        // Series, by its key: the rows the server names for a page of one kind, which do not say the kind again.
        app.typeKey("2", modifierFlags: .command)
        for heading in ["Popular", "New this year", "Top rated"] {
            XCTAssertTrue(app.staticTexts[heading].waitForExistence(timeout: 20), "Series has no row \"\(heading)\"")
        }
        // The stage's catalogue lists its own series first on every row of series.
        XCTAssertTrue(card(named: series).waitForExistence(timeout: 20), "the row of popular series does not hold \(series)")
        keep("Series, with the rows the server's catalogue names")

        // Anime, by its key: its rows say what they are of.
        app.typeKey("4", modifierFlags: .command)
        XCTAssertTrue(app.staticTexts["Popular anime series"].waitForExistence(timeout: 20), "Anime has no row of popular series")
        XCTAssertTrue(app.staticTexts["Popular anime films"].exists, "Anime has no row of popular films")
        keep("Anime, with the rows the server's catalogue names")

        // The search asks the server: the first letters of the series' name find it, and no film.
        app.typeKey("f", modifierFlags: .command)
        let field = app.textFields["search.field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5), "the side bar has no field to search in")
        field.click()
        field.typeText("sherl")
        XCTAssertTrue(card(named: series).waitForExistence(timeout: 30), "the search did not find \(series) by its first letters")
        XCTAssertFalse(card(named: film).exists, "the search for a series' letters found the film")
        keep("what the search found for a series' first letters")
    }

    func testWhoIsWatchingAndTheSettings() throws {
        try pairAndOpenTheLibrary()

        // The side bar's foot says who is watching; behind the name, a profile is added with nothing typed.
        let who = app.descendants(matching: .any)["sidebar.profile"]
        XCTAssertTrue(who.waitForExistence(timeout: 5), "the side bar does not say who is watching")
        who.click()
        let add = app.menuItems["Add profile"]
        XCTAssertTrue(add.waitForExistence(timeout: 5), "the profiles' menu does not offer to add one")
        add.click()
        let proposed = app.staticTexts["profiles.edit.name"]
        XCTAssertTrue(proposed.waitForExistence(timeout: 5), "the sheet that adds a profile did not come")
        let name = words(of: proposed)
        XCTAssertFalse(name.trimmingCharacters(in: .whitespaces).isEmpty, "a new profile is proposed no name")
        keep("a new profile, as it is proposed")
        app.buttons["profiles.save"].click()
        XCTAssertTrue(proposed.waitForNonExistence(timeout: 5), "Save did not make the profile")
        // The server is told behind it: its owner's page names the profile, and another device would have it.
        _ = try wait(10, "the server to have the profile that was made here") { try? self.stage.people().contains("<strong>\(name)</strong>") == true ? true : nil }

        // The new profile is chosen: the library comes anew, and the foot says its name.
        who.click()
        let other = app.menuItems[name]
        XCTAssertTrue(other.waitForExistence(timeout: 5), "the profile that was added is not offered")
        other.click()
        XCTAssertTrue(app.staticTexts["My collection"].waitForExistence(timeout: 30), "the library did not come for another profile")
        _ = try wait(10, "the side bar to say who watches now") { self.name(of: who).contains(name) ? true : nil }
        keep("the library of another profile")

        // It is removed again, once that was confirmed.
        who.click()
        let remove = app.menuItems["Remove"]
        XCTAssertTrue(remove.waitForExistence(timeout: 5), "the profiles' menu does not offer to remove the one that watches")
        remove.click()
        let confirm = app.sheets.buttons["Remove"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "a profile is removed without a question")
        confirm.click()
        _ = try wait(10, "the first profile to watch again") { who.exists && !self.name(of: who).contains(name) ? true : nil }
        // And it is gone from the server, as from every other device at its next look.
        _ = try wait(10, "the server to have the removed profile no longer") { try? self.stage.people().contains("<strong>\(name)</strong>") == false ? true : nil }

        // The settings, by their key: a window of their own. This build names no Trakt app, and says so.
        app.typeKey(",", modifierFlags: .command)
        let language = app.descendants(matching: .any)["settings.language"]
        XCTAssertTrue(language.waitForExistence(timeout: 5), "⌘, opened no settings")
        let sharing = app.staticTexts["settings.sharing"]
        XCTAssertTrue(sharing.waitForExistence(timeout: 5), "the settings say nothing of the history on other devices")
        XCTAssertTrue(words(of: sharing).contains("no Trakt app"), "a build that names no Trakt app does not say so: \(words(of: sharing))")
        // Whose data the catalogue is: TMDB's logo over the sentence its terms ask for.
        XCTAssertTrue(app.images["settings.tmdb.logo"].exists, "the settings do not show TMDB's logo")
        // A newer version of the app itself: a run apart is no release, says so, and has nothing to ask the
        // update feed with; the app's own menu has the way to that part all the same.
        let standing = app.staticTexts["settings.updates.standing"]
        XCTAssertTrue(standing.exists, "the settings say nothing of a newer version of the app")
        XCTAssertTrue(words(of: standing).contains("no release"), "a run apart does not say that it asks nobody for a newer version: \(words(of: standing))")
        XCTAssertFalse(app.buttons["settings.updates.asknow"].exists, "a run apart has a button that asks the update feed")
        XCTAssertFalse(app.buttons["settings.updates.install"].exists, "a run apart has a button that installs a newer version")
        XCTAssertFalse(app.buttons["sidebar.updates"].exists, "the side bar says that a newer version is ready, in a run that asks nobody")
        XCTAssertTrue(app.menuBars.menuItems["Check for Updates…"].exists, "the app's menu has no way to the settings' part of a newer version")
        keep("the settings", of: app.windows.containing(.any, identifier: "settings.language").firstMatch)

        // Another language: the side bar says its sections in it. English again.
        language.radioButtons["Română"].click()
        XCTAssertTrue(app.staticTexts["Acasă"].waitForExistence(timeout: 10), "the library does not speak the language that was chosen")
        keep("the settings, in another language", of: app.windows.containing(.any, identifier: "settings.language").firstMatch)
        language.radioButtons["English"].click()
        XCTAssertTrue(app.staticTexts["Home"].waitForExistence(timeout: 10), "the library did not go back to English")
    }

    /// The server's own pages, in a window of their own: opened from the settings, drawn by the server,
    /// signed in to at the server's own page, and there without a sign-in when the window is opened again.
    func testTheServersOwnPagesAreManagedInAWindowOfTheirOwn() throws {
        try pairAndOpenTheLibrary()
        try XCTSkipIf(stage.password.isEmpty, "the spec was told no password of the stage's owner: UITests/run.sh hands it on")

        // The way in: a button of the settings, and the same in the app's own menu.
        app.typeKey(",", modifierFlags: .command)
        let manage = app.buttons["settings.server.manage"]
        XCTAssertTrue(manage.waitForExistence(timeout: 5), "the settings have no way to the server's own pages")
        XCTAssertTrue(manage.isEnabled, "the way to the server's own pages is dimmed on a Mac that is paired with one")
        XCTAssertTrue(app.menuBars.menuItems["Manage This Server…"].exists, "the app's menu has no way to the server's own pages")
        manage.click()

        // The server's own sign-in, drawn by the server: nothing of it is the app's.
        let pages = app.windows.containing(.any, identifier: "server.pages.web").firstMatch
        XCTAssertTrue(pages.waitForExistence(timeout: 10), "\"Manage this server…\" opened no window")
        let word = pages.webViews.secureTextFields.firstMatch
        XCTAssertTrue(word.waitForExistence(timeout: 20), "the server's sign-in did not come: the pages are not shown over a connection held to its key")
        XCTAssertEqual(pages.title, "Ecran on a stage", "the window is not called as the server is")
        keep("the server's sign-in, in a window of the app's", of: pages)
        word.click()
        word.typeText(stage.password + "\n")
        let overview = pages.webViews.staticTexts["Make it play"]
        XCTAssertTrue(overview.waitForExistence(timeout: 20), "the owner's password did not sign in: a form of the server's own page was not taken")
        keep("the server's overview, in a window of the app's", of: pages)

        // A way of the pages' own goes where it leads, in the same window.
        pages.webViews.links["People"].firstMatch.click()
        XCTAssertTrue(pages.webViews.staticTexts["Everyone"].waitForExistence(timeout: 20), "the page that names who is kept did not come")
        keep("the server's page of who is kept, in a window of the app's", of: pages)

        // Closed and opened again: the sign-in was kept, in the store that is this server's.
        pages.buttons[XCUIIdentifierCloseWindow].click()
        XCTAssertTrue(pages.waitForNonExistence(timeout: 5), "the window of the server's pages did not close")
        manage.click()
        XCTAssertTrue(overview.waitForExistence(timeout: 20), "the sign-in was not kept: the server asks for the password again")
        XCTAssertFalse(pages.webViews.secureTextFields.firstMatch.exists, "the sign-in was not kept: the server asks for the password again")
        pages.buttons[XCUIIdentifierCloseWindow].click()
    }

    /// What the app contains that others wrote: the app's own menu opens a window that lists the
    /// pieces, the app itself first, and shows the licence of the one that is chosen.
    /// A film left on one Mac is taken up on another of the same home, at
    /// its minute: the server keeps where it stands, and tells the other.
    func testAFilmLeftOnOneMacGoesOnAtItsMinuteOnAnother() throws {
        try pairAndOpenTheLibrary()
        let picture = try play(film)
        _ = try wait(60, "the film to play") { self.seconds(of: picture).flatMap { $0 >= 2 ? $0 : nil } }

        // To the film's middle, and on from there for a moment: a play left in its first seconds leaves nothing.
        app.typeKey(" ", modifierFlags: [])
        _ = try wait(10, "the pause to show") { self.isPaused(picture) ? true : nil }
        let line = app.descendants(matching: .any)["player.line"]
        XCTAssertTrue(line.waitForExistence(timeout: 5), "a paused film shows no bar with its line")
        line.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).click()
        let there = try wait(20, "the jump to the middle") { self.seconds(of: picture).flatMap { (85...95).contains($0) ? $0 : nil } }
        app.typeKey(" ", modifierFlags: [])
        _ = try wait(30, "the film to go on from the middle") { self.seconds(of: picture).flatMap { $0 >= there + 2 && !self.isPaused(picture) ? $0 : nil } }
        try leaveThePlayer(picture)

        // The server was told where the film stands: its owner's page says that one was left, and never which.
        _ = try wait(15, "the server to be told where the film stands") { try? self.stage.people().contains("1 film or episode left or watched") == true ? true : nil }
        XCTAssertFalse(try stage.people().contains("tt0"), "the owner's page names what was watched")
        app.terminate()

        // Another Mac of the same home: a run apart under another name has joined nothing and watched nothing.
        app = theApp(apart: "spec2")
        try pairAndOpenTheLibrary()
        XCTAssertTrue(app.staticTexts["Continue watching"].waitForExistence(timeout: 30), "a film left on another Mac is not offered to go on with")
        let left = app.buttons.matching(identifier: "continue.card").matching(NSPredicate(format: "label CONTAINS %@", film)).firstMatch
        XCTAssertTrue(left.waitForExistence(timeout: 10), "the row has no card of the film that was left on the other Mac")
        keep("a film left on another Mac, to go on with")
        left.click()
        let again = app.descendants(matching: .any)["player.picture"]
        XCTAssertTrue(again.waitForExistence(timeout: 30), "the player did not come")
        _ = try wait(60, "the film to go on from where the other Mac left it") { self.seconds(of: again).flatMap { $0 >= there ? $0 : nil } }
        keep("the film, gone on at the other Mac's minute")
        try leaveThePlayer(again)
    }

    /// A title put on My List on one Mac is on the list on another of the
    /// same home, named by the catalogue, and taken off there it is off
    /// the server's; and what was chosen in the settings of the first
    /// (larger subtitles, intros gone past by themselves) is chosen on
    /// the other. The server's owner is told how many titles are on a
    /// list, and never which.
    func testATitlePutOnTheListOnOneMacIsOnAnothersAndSoIsWhatWasChosen() throws {
        try pairAndOpenTheLibrary()

        // The film's poster in the collection's row: a right-click puts it on the list.
        let poster = card(named: film)
        XCTAssertTrue(poster.waitForExistence(timeout: 20), "\(film) is not in the collection's row")
        poster.rightClick()
        let add = app.menuItems["Add to My List"]
        XCTAssertTrue(add.waitForExistence(timeout: 5), "a poster's menu does not offer the list")
        add.click()
        // The server was told: its owner's page says that one title is on a list, and never which.
        _ = try wait(15, "the server to be told of the title on the list") { try? self.stage.people().contains("1 title on its list") == true ? true : nil }
        XCTAssertFalse(try stage.people().contains("tt0"), "the owner's page names what is on a list")

        // The settings: larger subtitles, and intros gone past by themselves.
        app.typeKey(",", modifierFlags: .command)
        let size = app.descendants(matching: .any)["settings.subtitles.size"]
        XCTAssertTrue(size.waitForExistence(timeout: 5), "the settings have no size of the subtitles")
        size.radioButtons["Large"].click()
        let intros = app.descendants(matching: .any)["settings.intros"]
        XCTAssertTrue(intros.waitForExistence(timeout: 5), "the settings have nothing of intros")
        XCTAssertFalse(isOn(intros), "a Mac that chose nothing skips intros by itself")
        intros.click()
        _ = try wait(5, "the intros to be gone past by themselves") { self.isOn(intros) ? true : nil }
        keep("the settings, with what was chosen", of: app.windows.containing(.any, identifier: "settings.language").firstMatch)
        // Told behind it: the server's page says nothing of what was chosen, so a moment is given for the word to go.
        _ = app.staticTexts["nothing-by-this-name"].waitForExistence(timeout: 3)
        XCTAssertFalse(try stage.people().contains("Large"), "the owner's page says what was chosen")
        app.terminate()

        // Another Mac of the same home: a run apart under another name has joined nothing, listed nothing and chosen nothing.
        app = theApp(apart: "spec2")
        try pairAndOpenTheLibrary()
        app.typeKey("5", modifierFlags: .command)
        XCTAssertTrue(app.staticTexts["mylist.heading"].waitForExistence(timeout: 5), "⌘5 did not open My List")
        let listed = card(named: film)
        XCTAssertTrue(listed.waitForExistence(timeout: 30), "a title put on the list on another Mac is not on this one's")
        keep("My List, with what another Mac put on it")
        app.typeKey(",", modifierFlags: .command)
        let sizeHere = app.descendants(matching: .any)["settings.subtitles.size"]
        XCTAssertTrue(sizeHere.waitForExistence(timeout: 5), "the settings have no size of the subtitles")
        _ = try wait(15, "the size chosen on the other Mac to be chosen here") { self.isOn(sizeHere.radioButtons["Large"]) ? true : nil }
        XCTAssertTrue(isOn(app.descendants(matching: .any)["settings.intros"]), "intros gone past by themselves on the other Mac are not here")
        keep("the settings, with what another Mac chose", of: app.windows.containing(.any, identifier: "settings.language").firstMatch)
        app.typeKey("w", modifierFlags: .command)

        // Taken off here, it is off the server's list: the owner's page says nothing of a list any more.
        listed.rightClick()
        let remove = app.menuItems["Remove from My List"]
        XCTAssertTrue(remove.waitForExistence(timeout: 5), "a listed poster's menu does not offer to take it off")
        remove.click()
        _ = try wait(15, "the server to be told that the title was taken off") { try? self.stage.people().contains("on its list<") == false ? true : nil }
    }

    /// A play is a line of the history, with the Mac it was on: the side
    /// bar's "History" lists it under its day, the row opens the title's
    /// page, and "Forget" takes that play out and leaves where the film
    /// stands. The server's owner is told how many plays, and never which.
    func testAPlayIsALineOfTheHistoryAndIsForgottenThere() throws {
        try pairAndOpenTheLibrary()
        // Before anything was played the page says so, and what it will hold.
        app.typeKey("6", modifierFlags: .command)
        XCTAssertTrue(app.staticTexts["history.heading"].waitForExistence(timeout: 10), "⌘6 did not open the history")
        XCTAssertTrue(app.staticTexts["Nothing was played yet"].waitForExistence(timeout: 10), "a history with no play does not say so")
        XCTAssertFalse(app.buttons["history.forgetall"].isEnabled, "there is nothing to forget, and the button is not dimmed")
        keep("the history, before anything was played")
        app.typeKey("1", modifierFlags: .command)
        XCTAssertTrue(app.staticTexts["My collection"].waitForExistence(timeout: 10), "⌘1 did not open the home page")

        // The film, to its middle and on for a moment: a play left in its first seconds leaves nothing.
        let picture = try play(film)
        _ = try wait(60, "the film to play") { self.seconds(of: picture).flatMap { $0 >= 2 ? $0 : nil } }
        app.typeKey(" ", modifierFlags: [])
        _ = try wait(10, "the pause to show") { self.isPaused(picture) ? true : nil }
        let line = app.descendants(matching: .any)["player.line"]
        XCTAssertTrue(line.waitForExistence(timeout: 5), "a paused film shows no bar with its line")
        line.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).click()
        let there = try wait(20, "the jump to the middle") { self.seconds(of: picture).flatMap { (85...95).contains($0) ? $0 : nil } }
        app.typeKey(" ", modifierFlags: [])
        _ = try wait(30, "the film to go on from the middle") { self.seconds(of: picture).flatMap { $0 >= there + 2 && !self.isPaused(picture) ? $0 : nil } }
        try leaveThePlayer(picture)

        // The server made a line of the play: its owner's page says that there is one, and never which.
        _ = try wait(15, "the server to have a line of the play") { try? self.stage.people().contains("1 play in its history") == true ? true : nil }
        XCTAssertFalse(try stage.people().contains("tt0"), "the owner's page names what was played")

        // The history has it, under today, on this Mac; and the menu bar leads there too.
        app.menuBars.menuBarItems["View"].click()
        let item = app.menuBars.menuItems["History"]
        XCTAssertTrue(item.waitForExistence(timeout: 5), "the View menu has no History")
        item.click()
        let row = app.buttons.matching(identifier: "history.row").matching(NSPredicate(format: "label CONTAINS %@", film)).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 15), "the play of a moment ago is no line of the history")
        XCTAssertTrue(row.label.contains("On this Mac") && row.label.contains("To 1:"), "the line says \(row.label)")
        XCTAssertTrue(app.staticTexts["Today"].exists, "the play of a moment ago is under no day")
        XCTAssertTrue(app.buttons["history.forgetall"].isEnabled, "a history with a play does not offer to forget all")
        keep("the history, with the play of a moment ago")

        // The row opens the title's page, and the way back leads to the history again.
        row.click()
        XCTAssertTrue(app.buttons["title.play"].waitForExistence(timeout: 15), "a line of the history opened no page of its title")
        app.typeKey("[", modifierFlags: .command)
        XCTAssertTrue(app.staticTexts["history.heading"].waitForExistence(timeout: 10), "the way back did not lead to the history")

        // Forgotten, the play is gone from the list and from the owner's count; where the film stands stays.
        let forget = app.buttons["history.forget"].firstMatch
        XCTAssertTrue(forget.waitForExistence(timeout: 10), "a line has no button that forgets it")
        forget.click()
        XCTAssertTrue(app.staticTexts["Nothing was played yet"].waitForExistence(timeout: 10), "the line that was forgotten is still listed")
        _ = try wait(10, "the server to have forgotten the play") { try? self.stage.people().contains("in its history") == false ? true : nil }
        XCTAssertTrue(try stage.people().contains("1 film or episode left or watched"), "forgetting a play took where the film stands")
        keep("the history, after the play was forgotten")
        app.typeKey("1", modifierFlags: .command)
        XCTAssertTrue(app.staticTexts["Continue watching"].waitForExistence(timeout: 20), "the film whose play was forgotten is not offered to go on with")
    }

    func testWhatTheAppSaysOfWhatOthersWrote() throws {
        app.launch()
        app.activate()
        XCTAssertTrue(app.staticTexts["pair.code"].waitForExistence(timeout: 20), "the app's first page did not come")

        // The app's own menu, under "About": a window of its own, with no server joined.
        // Asked of that menu alone: the system lists the window under Window by the same name.
        let own = app.menuBars.menuBarItems["Ecran"]
        XCTAssertTrue(own.waitForExistence(timeout: 5), "the menu bar has no menu of the app's own")
        own.click()
        let asked = own.menuItems["Acknowledgements"]
        XCTAssertTrue(asked.waitForExistence(timeout: 5), "the app's own menu has no Acknowledgements")
        asked.click()
        let pieces = app.descendants(matching: .any)["acknowledgements.pieces"]
        XCTAssertTrue(pieces.waitForExistence(timeout: 5), "Acknowledgements opened no window")
        let window = app.windows.containing(.any, identifier: "acknowledgements.pieces").firstMatch

        // The app itself is first, and chosen: what it links under the LGPL, and where its source is.
        let name = app.staticTexts["acknowledgements.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5), "the window names no piece")
        XCTAssertEqual(words(of: name), "Ecran", "the app itself is not the first piece")
        let texts = app.staticTexts.matching(identifier: "acknowledgements.text")
        let said = words(of: texts.firstMatch)
        XCTAssertTrue(said.contains("GNU Lesser General Public License") && said.contains("https://github.com/mpvkit/MPVKit"),
                      "the app does not say what it links under the LGPL, or where that is built from")
        keep("what the app contains, itself first", of: window)

        // The player, chosen: what mpv says of itself, and its licence's own text.
        let mpv = app.descendants(matching: .any)["acknowledgements.piece.mpv"]
        XCTAssertTrue(mpv.waitForExistence(timeout: 5), "the list does not name mpv")
        mpv.click()
        _ = try wait(5, "the player's licence") { self.words(of: name) == "mpv" ? true : nil }
        let licence = texts.allElementsBoundByIndex.map { words(of: $0) }.joined(separator: "\n")
        XCTAssertTrue(licence.contains("GNU LESSER GENERAL PUBLIC LICENSE"), "mpv's licence is not shown")
        keep("the player's licence", of: window)
    }

    // MARK: what the spec reads and does

    /// An item of one of the menu bar's menus, with that menu open.
    private func item(_ name: String, of menu: String) throws -> XCUIElement {
        let bar = app.menuBars.menuBarItems[menu]
        XCTAssertTrue(bar.waitForExistence(timeout: 5), "the menu bar has no \(menu)")
        bar.click()
        let item = app.menuBars.menuItems[name]
        XCTAssertTrue(item.waitForExistence(timeout: 5), "\(menu) has no \(name)")
        return item
    }

    private func closeTheMenu() {
        app.typeKey(.escape, modifierFlags: [])
    }

    /// From the app's first page to the library: the code on the page, typed by the owner at the server.
    private func pairAndOpenTheLibrary() throws {
        app.launch()
        // In front, on the screen that shows: a window on another desktop
        // than the one in front is no window to whoever looks for it.
        app.activate()

        // The page with the code: the owner types it at the server.
        let code = app.staticTexts["pair.code"]
        XCTAssertTrue(code.waitForExistence(timeout: 20), "the pairing's page did not come")
        XCTAssertTrue(app.staticTexts["Pair this Mac"].exists, "a Mac's pairing page says Mac")
        // The stage is at an address of the home's, and on this very Mac:
        // the page names the ways to the server's pages, and its button
        // leads to `localhost`. It is not clicked: it opens the browser.
        XCTAssertFalse(app.staticTexts["On a phone or computer, open"].exists, "the page sends a browser to an address of the home's")
        XCTAssertTrue(app.staticTexts["pair.in-ecran"].label.contains("Manage this server…"), "the page does not name the way through an Ecran that is paired")
        let port = stage.server.split(separator: ":").last.map(String.init) ?? ""
        XCTAssertEqual(app.staticTexts["pair.address"].label, "http://localhost:\(port)", "the page does not name the server's own machine at its port")
        XCTAssertTrue(app.buttons["pair.open"].exists, "on the server's own Mac the page has no way to its pages")
        keep("the page that pairs this Mac")
        let shown = try wait(20, "a code on the page") { self.digits(of: code).count == 8 ? self.digits(of: code) : nil }
        XCTAssertEqual(try stage.type(code: shown), 303, "the server did not take the code its owner typed")

        // The library: the server's own collection is a row of it.
        XCTAssertTrue(app.staticTexts["My collection"].waitForExistence(timeout: 30), "the library did not come, or has no row of the server's collection")
        keep("the library")
    }

    /// A right-click on a title's poster in the collection's row, then Play: the player's picture.
    private func play(_ title: String) throws -> XCUIElement {
        let poster = card(named: title)
        XCTAssertTrue(poster.waitForExistence(timeout: 20), "\(title) is not in the collection's row")
        poster.rightClick()
        let play = app.menuItems["Play"]
        XCTAssertTrue(play.waitForExistence(timeout: 5), "a poster's menu has no Play")
        play.click()
        let picture = app.descendants(matching: .any)["player.picture"]
        XCTAssertTrue(picture.waitForExistence(timeout: 30), "the player did not come")
        return picture
    }

    /// `backTo`: what is under the play, where that is not the library's first page.
    private func leaveThePlayer(_ picture: XCUIElement, backTo under: XCUIElement? = nil) throws {
        // Once for the bar where it is up, once to leave.
        for _ in 0..<3 where picture.exists {
            app.typeKey(.escape, modifierFlags: [])
            _ = picture.waitForNonExistence(timeout: 1)
        }
        XCTAssertFalse(picture.exists, "Esc did not leave the play")
        XCTAssertTrue((under ?? app.staticTexts["My collection"]).waitForExistence(timeout: 10), "what was under the play did not come back")
    }

    /// A picture of the app's window as it is now, kept with the run's
    /// results whatever the run finds: what a label cannot say (what is
    /// in the window's bar, what hangs over the picture) is seen there.
    /// `of`: the window, where it is not the app's first.
    private func keep(_ name: String, of other: XCUIElement? = nil) {
        let window = other ?? app.windows.firstMatch
        guard window.exists else { return }
        let picture = XCTAttachment(screenshot: window.screenshot())
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
    }

    /// A title's poster, by the name it begins with.
    private func card(named name: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: "poster").matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
    }

    /// What a control is called: a menu's button says it as its title.
    private func name(of element: XCUIElement) -> String {
        element.title.isEmpty ? element.label : element.title
    }

    /// What a line of words says: its value where it has one, else its name.
    private func words(of element: XCUIElement) -> String {
        (element.value as? String).flatMap { $0.isEmpty ? nil : $0 } ?? element.label
    }

    /// Whether a switch, or one choice of several, is on: macOS says so
    /// as a number of one control and as a word of another.
    private func isOn(_ element: XCUIElement) -> Bool {
        switch element.value {
        case let number as NSNumber: number.boolValue
        case let word as String: word == "1"
        default: false
        }
    }

    private func digits(of element: XCUIElement) -> String {
        ((element.value as? String).flatMap { $0.isEmpty ? nil : $0 } ?? element.label).filter(\.isNumber)
    }

    /// The picture says what plays and where: "Night of the Living Dead, Paused, 0:41";
    /// for an episode, which one: "Sherlock Holmes, S1 · E1 · …, 0:41".
    private func isPaused(_ picture: XCUIElement) -> Bool {
        picture.label.contains(", Paused, ")
    }

    /// Where the play is, from the "0:41" or "1:02:03" its name ends in; nil before the picture.
    private func seconds(of picture: XCUIElement) -> Int? {
        guard let clock = picture.label.split(separator: " ").last, clock.contains(":") else { return nil }
        let parts = clock.split(separator: ":").compactMap { Int($0) }
        guard parts.count >= 2, parts.count == clock.split(separator: ":").count else { return nil }
        return parts.reduce(0) { $0 * 60 + $1 }
    }

    /// Asked again and again until it answers, for so many seconds.
    private func wait<Found>(_ seconds: TimeInterval, _ what: String, for found: () -> Found?) throws -> Found {
        let until = Date().addingTimeInterval(seconds)
        while Date() < until {
            if let found = found() { return found }
            usleep(300_000)
        }
        XCTFail("waited \(Int(seconds)) s for \(what)")
        throw Waited.tooLong(what)
    }

    private enum Waited: Error {
        case tooLong(String)
    }
}
