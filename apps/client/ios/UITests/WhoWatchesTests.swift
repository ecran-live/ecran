import UIKit
import XCTest

/// What is whoever's that watches, on an iPhone or an iPad, as a person
/// reaches it and with nobody's hand: their list's page, with a title
/// put on it from its own page and taken off again; a play found in the
/// history, opened from there, and forgotten, and a film that was
/// finished behind Home's tile; a profile made, chosen and removed; and
/// the settings, where a switch is turned, the app is made to speak
/// another language and back with the settings still open, and what
/// was watched is cleared.
///
/// It runs the app in English, in a simulator, against a server of its
/// own on the Mac (`Stage`), and apart, as `GroundTests` does. **The
/// stage's server remembers from one test to the next**: each test here
/// reads what is so before it holds anything to it. Its name puts it
/// after the other classes of the spec: it finishes a film, which the
/// plays of the classes before it must not find finished.
@MainActor
final class WhoWatchesTests: XCTestCase {
    private var stage: Stage!
    private var app: XCUIApplication!

    private var isAnIPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }

    /// The film and the series of the stage's collection.
    private let film = "Night of the Living Dead"
    private let series = "Sherlock Holmes"

    override func setUp() async throws {
        continueAfterFailure = false
        stage = try Stage()
        app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-apart", "spec", "-pairWith", stage.server]
    }

    override func tearDown() async throws {
        app?.terminate()
    }

    func testMyListsPageAndATitleTakenOffIt() throws {
        try pairAndOpenTheLibrary()

        // Both titles of the collection on the list, each by its own page's button: the series last.
        try putOnTheList(film)
        try putOnTheList(series)

        // The list's page: its tab on an iPhone, its entry of the side bar on an iPad.
        try openTheLibrarys("My List", sideBar: "sidebar.mylist")
        XCTAssertTrue(app.staticTexts["mylist.heading"].waitForExistence(timeout: 10), "My List's page did not come")
        let theFilm = try shown(film), theSeries = try shown(series)
        XCTAssertTrue(app.staticTexts["mylist.summary"].label.contains("2"), "the page counts \(app.staticTexts["mylist.summary"].label)")
        keep("My List")

        // Newest first: the series, put on last, stands before the film; from A to Z the film does.
        let order = app.segmentedControls["mylist.order"]
        XCTAssertTrue(order.exists, "a list of two has no order to choose")
        if !order.buttons["Newest first"].isSelected { order.buttons["Newest first"].tap() }
        _ = try wait(5, "the series before the film, newest first") { self.stands(theSeries, before: theFilm) ? true : nil }
        order.buttons["A to Z"].tap()
        _ = try wait(5, "the film before the series, from A to Z") { self.stands(theFilm, before: theSeries) ? true : nil }
        keep("My List, from A to Z")
        order.buttons["Newest first"].tap()

        // Of one kind alone, and of all again.
        let kinds = app.segmentedControls["mylist.kinds"]
        XCTAssertTrue(kinds.exists, "a list of a film and a series has no kind to choose")
        kinds.buttons["Films"].tap()
        XCTAssertTrue(theSeries.waitForNonExistence(timeout: 5), "\"Films\" still shows the series")
        XCTAssertTrue(theFilm.exists, "\"Films\" does not show the film")
        kinds.buttons["All"].tap()
        XCTAssertTrue(theSeries.waitForExistence(timeout: 5), "\"All\" did not bring the series back")

        // A poster held: its menu takes it off the list, and it leaves the wall.
        theFilm.press(forDuration: 1.2)
        let off = app.buttons["Remove from My List"]
        XCTAssertTrue(off.waitForExistence(timeout: 5), "a poster's menu on the list does not offer to take it off")
        keep("a poster's menu on My List")
        off.tap()
        XCTAssertTrue(theFilm.waitForNonExistence(timeout: 10), "the film is still on the wall after it was taken off")

        // A tap opens a title's page, whose button takes it off as well: back on the list, nothing is on it.
        theSeries.tap()
        let list = app.buttons["title.list"]
        XCTAssertTrue(list.waitForExistence(timeout: 10), "a tap on a poster of the list opened no page")
        _ = try wait(10, "the page to say the series is on the list") { list.label == "Remove from My List" ? true : nil }
        list.tap()
        _ = try wait(5, "the page to say the series is off the list") { list.label == "Add to My List" ? true : nil }
        try goBack()
        XCTAssertTrue(app.staticTexts["Nothing is on the list"].waitForExistence(timeout: 10), "the list's page does not say that it is empty")
        keep("My List, with nothing on it")
    }

    func testAPlayIsInTheHistoryAndBehindWatchedAndForgotten() throws {
        try pairAndOpenTheLibrary()

        // The film, played from its page into its last minute, and left: a play to its credits.
        _ = try open(film)
        let play = app.buttons["title.play"]
        _ = try wait(20, "the page's Play") { play.exists && play.isEnabled ? true : nil }
        play.tap()
        let picture = app.descendants(matching: .any)["player.picture"]
        XCTAssertTrue(picture.waitForExistence(timeout: 30), "the page's Play started no player")
        _ = try wait(90, "the film to play") { picture.label.hasPrefix(self.film) && (self.seconds(of: picture) ?? 0) >= 1 ? true : nil }
        _ = try bringTheBar(over: picture)
        app.descendants(matching: .any)["player.line"].coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        let far = try wait(20, "the jump towards the film's end") { self.seconds(of: picture).flatMap { $0 >= 60 ? $0 : nil } }
        _ = try wait(30, "the film to go on from there") { self.seconds(of: picture).flatMap { $0 >= far + 2 ? $0 : nil } }
        if picture.exists {
            _ = try bringTheBar(over: picture)
            app.buttons["player.leave"].tap()
        }
        XCTAssertTrue(picture.waitForNonExistence(timeout: 10), "the bar's way out did not leave the play")
        try goBack()
        XCTAssertTrue(app.staticTexts["My collection"].waitForExistence(timeout: 10), "the way back did not lead to the library")

        // Finished: Home has the tile of what was, and behind it the page with the film.
        let tile = app.buttons["home.watched"]
        XCTAssertTrue(tile.waitForExistence(timeout: 30), "Home has no tile of what was finished, after a film played to its end")
        tile.tap()
        XCTAssertTrue(app.staticTexts["watched.heading"].waitForExistence(timeout: 10), "the tile opened no page")
        _ = try shown(film)
        keep("Watched")
        try goBack()
        XCTAssertTrue(app.staticTexts["My collection"].waitForExistence(timeout: 10), "the way back did not lead from Watched to Home")

        // The history: the play is a line of it, with the film's name; a tap opens the film's page.
        try openTheLibrarys("History", sideBar: "sidebar.history")
        XCTAssertTrue(app.staticTexts["history.heading"].waitForExistence(timeout: 10), "History's page did not come")
        let rows = app.buttons.matching(identifier: "history.row")
        let line = rows.matching(NSPredicate(format: "label CONTAINS %@", film)).firstMatch
        XCTAssertTrue(line.waitForExistence(timeout: 20), "the play of \(film) is no line of the history: \(rows.allElementsBoundByIndex.map(\.label))")
        XCTAssertTrue(app.staticTexts.matching(identifier: "history.day").firstMatch.label == "Today", "the newest day is not today")
        keep("History")
        line.tap()
        let name = app.descendants(matching: .any)["title.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 10), "a tap on a line opened no page")
        _ = try wait(20, "the page to name the film") { name.label.contains(self.film) ? true : nil }
        try goBack()
        XCTAssertTrue(line.waitForExistence(timeout: 10), "the way back did not lead to the history")

        // "Forget" on a line takes that one play out.
        let before = rows.count
        app.buttons.matching(identifier: "history.forget").firstMatch.tap()
        _ = try wait(15, "one line fewer after \"Forget\"") { rows.count == before - 1 ? true : nil }

        // "Forget all" asks again, and then nothing is left.
        let all = app.buttons["history.forgetall"]
        if all.isEnabled {
            all.tap()
            let again = app.buttons.matching(NSPredicate(format: "label == %@ AND identifier != %@", "Forget all", "history.forgetall")).firstMatch
            XCTAssertTrue(again.waitForExistence(timeout: 5), "\"Forget all\" did not ask again")
            keep("\"Forget all\", asked again")
            again.tap()
        }
        XCTAssertTrue(app.staticTexts["Nothing was played yet"].waitForExistence(timeout: 15), "the history is not empty after all of it was forgotten")
        keep("History, with nothing in it")
    }

    func testAProfileIsMadeChosenAndRemovedAndTheSettings() throws {
        try pairAndOpenTheLibrary()

        // Who is watching: the picture in Home's corner on an iPhone, the side bar's foot on an iPad.
        let who = app.buttons["who.menu"]
        XCTAssertTrue(who.waitForExistence(timeout: 10), "nothing says who is watching")
        who.tap()
        let add = app.buttons["Add profile"]
        XCTAssertTrue(add.waitForExistence(timeout: 5), "the menu of who is watching does not offer a new profile")
        XCTAssertTrue(app.buttons["Change picture or name"].exists && app.buttons["Settings"].exists, "the menu lacks a way to change the profile, or the settings")
        keep("who is watching")

        // A new profile: nobody types, it comes with a picture and that picture's name.
        add.tap()
        let save = app.buttons["profiles.save"]
        XCTAssertTrue(save.waitForExistence(timeout: 5), "the sheet of a new profile did not come")
        let named = app.staticTexts["profiles.edit.name"]
        let name = try wait(5, "a name given to the new profile") { named.label.trimmingCharacters(in: .whitespaces).isEmpty ? nil : named.label }
        XCTAssertTrue(save.isEnabled, "a new profile cannot be saved as it is proposed")
        keep("a new profile")
        save.tap()
        XCTAssertTrue(save.waitForNonExistence(timeout: 5), "\"Save\" did not put the sheet away")

        // It is among those to choose; chosen, the library is made anew for it, and it can be removed.
        XCTAssertTrue(app.staticTexts["My collection"].waitForExistence(timeout: 30), "the library did not come back after a profile was made")
        who.tap()
        let its = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
        XCTAssertTrue(its.waitForExistence(timeout: 5), "\(name) is not among the profiles to choose")
        keep("two profiles to choose from")
        its.tap()
        XCTAssertTrue(app.staticTexts["My collection"].waitForExistence(timeout: 30), "the library did not come for \(name)")
        _ = try wait(10, "the button of who is watching to name \(name)") { who.exists && who.label.contains(name) ? true : nil }
        who.tap()
        let remove = app.buttons["Remove"]
        XCTAssertTrue(remove.waitForExistence(timeout: 5), "a second profile cannot be removed")
        remove.tap()
        let again = app.buttons.matching(NSPredicate(format: "label == %@", "Remove")).firstMatch
        XCTAssertTrue(app.staticTexts["Remove \(name)?"].waitForExistence(timeout: 5) && again.exists, "\"Remove\" did not ask again")
        keep("a profile's removal, asked again")
        again.tap()
        XCTAssertTrue(app.staticTexts["My collection"].waitForExistence(timeout: 30), "the library did not come back after a profile was removed")
        _ = try wait(10, "the button of who is watching to name another than \(name)") { who.exists && !who.label.contains(name) ? true : nil }

        // The settings, behind the same menu: a page on an iPhone, a sheet on an iPad.
        who.tap()
        XCTAssertTrue(app.buttons["Settings"].waitForExistence(timeout: 5), "the menu did not come again")
        app.buttons["Settings"].tap()
        let server = app.staticTexts["settings.server"]
        XCTAssertTrue(server.waitForExistence(timeout: 10), "the settings did not come")
        XCTAssertTrue(stage.server.hasPrefix(server.label), "the settings name the server \(server.label), not \(stage.server)")
        keep("the settings")
        // Whose data the catalogue is: TMDB's logo over the sentence its terms ask for, at the page's foot.
        let logo = app.images["settings.tmdb.logo"]
        _ = try wait(20, "TMDB's logo at the settings' foot") {
            if logo.exists { return true }
            app.swipeUp()
            return nil
        }
        keep("the settings' foot, with TMDB's logo")
        app.swipeDown()
        app.swipeDown()

        // A switch of whoever watches, and the device's own for mobile data: each turned, and turned back.
        for name in ["settings.intros", "settings.mobiledata"] {
            let toggle = try theSwitch(name)
            let was = toggle.value as? String
            try flip(toggle)
            _ = try wait(5, "\(name) to be turned") { (toggle.value as? String) != was ? true : nil }
            if name == "settings.mobiledata" { keep("the settings, mobile data played without a question") }
            try flip(toggle)
            _ = try wait(5, "\(name) to be turned back") { (toggle.value as? String) == was ? true : nil }
        }

        // Another language makes every page anew, and the settings stay open, in that language; and back.
        try choose(language: "Română")
        XCTAssertTrue(app.navigationBars["Setări"].waitForExistence(timeout: 15), "the settings did not stay open in Romanian")
        keep("the settings, in Romanian")
        try choose(language: "English")
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 15), "the settings did not stay open in English again")

        // What was watched is cleared, once it was asked again.
        let clear = app.buttons["settings.clear"]
        try bring(clear)
        clear.tap()
        let confirm = app.buttons.matching(NSPredicate(format: "label == %@", "Clear")).firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "\"Clear what was watched\" did not ask again")
        confirm.tap()
        XCTAssertTrue(app.staticTexts["Nothing is remembered now."].waitForExistence(timeout: 10), "the settings do not say that nothing is remembered")
        keep("the settings, after what was watched was cleared")

        // Left: the library is under them as it was.
        if isAnIPad {
            app.buttons["settings.done"].tap()
        } else {
            try goBack()
        }
        XCTAssertTrue(app.staticTexts["My collection"].waitForExistence(timeout: 15), "the library is not under the settings")
    }

    /// The server's own pages, over the whole screen: opened from the settings, drawn by the server,
    /// signed in to at the server's own page, and there without a sign-in when they are opened again.
    func testTheServersOwnPagesOpenOverTheSettings() throws {
        try pairAndOpenTheLibrary()
        try XCTSkipIf(stage.password.isEmpty, "the spec was told no password of the stage's owner: UITests/run.sh hands it on")

        // The way in: a button of the settings.
        let who = app.buttons["who.menu"]
        XCTAssertTrue(who.waitForExistence(timeout: 10), "nothing says who is watching")
        who.tap()
        XCTAssertTrue(app.buttons["Settings"].waitForExistence(timeout: 5), "the menu of who is watching has no way to the settings")
        app.buttons["Settings"].tap()
        let manage = app.buttons["settings.server.manage"]
        XCTAssertTrue(manage.waitForExistence(timeout: 10), "the settings have no way to the server's own pages")
        XCTAssertTrue(manage.isEnabled, "the way to the server's own pages is dimmed on a device that is paired with one")
        manage.tap()

        // The server's own sign-in, drawn by the server, under the server's name and the way out.
        let pages = app.webViews["server.pages.web"]
        XCTAssertTrue(pages.waitForExistence(timeout: 10), "\"Manage this server…\" opened nothing")
        XCTAssertTrue(app.navigationBars["Ecran on a stage"].exists, "the page is not called as the server is")
        let word = pages.secureTextFields.firstMatch
        XCTAssertTrue(word.waitForExistence(timeout: 20), "the server's sign-in did not come: the pages are not shown over a connection held to its key")
        keep("the server's sign-in, in the app")
        word.tap()
        word.typeText(stage.password + "\n")
        let overview = pages.staticTexts["Make it play"]
        XCTAssertTrue(overview.waitForExistence(timeout: 20), "the owner's password did not sign in: a form of the server's own page was not taken")
        keep("the server's overview, in the app")

        // Left by its one button, and opened again: the sign-in was kept, in the store that is this server's.
        app.buttons["server.pages.done"].tap()
        XCTAssertTrue(manage.waitForExistence(timeout: 10), "\"Done\" did not leave the server's pages for the settings")
        manage.tap()
        XCTAssertTrue(overview.waitForExistence(timeout: 20), "the sign-in was not kept: the server asks for the password again")
        XCTAssertFalse(pages.secureTextFields.firstMatch.exists, "the sign-in was not kept: the server asks for the password again")
        keep("the server's pages, opened again without a sign-in")
        app.buttons["server.pages.done"].tap()
    }

    // MARK: what the tests share

    /// From the page with the code to the library: the code on the page, typed by the owner at the server.
    private func pairAndOpenTheLibrary() throws {
        app.launch()
        let code = app.staticTexts["pair.code"]
        XCTAssertTrue(code.waitForExistence(timeout: 20), "the pairing's page did not come")
        let shown = try wait(20, "a code on the page") { code.label.filter(\.isNumber).count == 8 ? code.label.filter(\.isNumber) : nil }
        XCTAssertEqual(try stage.type(code: shown), 303, "the server did not take the code its owner typed")
        XCTAssertTrue(app.staticTexts["My collection"].waitForExistence(timeout: 30), "the library did not come, or has no row of the server's collection")
    }

    /// One of the library's own pages: by its tab on an iPhone, by its entry of the side bar on an iPad.
    private func openTheLibrarys(_ tab: String, sideBar entry: String) throws {
        if isAnIPad {
            let its = app.staticTexts.matching(identifier: entry).firstMatch
            XCTAssertTrue(its.waitForExistence(timeout: 5), "the side bar has no \(tab)")
            its.tap()
        } else {
            let its = app.tabBars.buttons[tab]
            XCTAssertTrue(its.waitForExistence(timeout: 5), "the bar of tabs has no \(tab)")
            its.tap()
        }
    }

    /// A title's posters, by the name they begin with.
    private func posters(_ name: String) -> XCUIElementQuery {
        app.descendants(matching: .any).matching(identifier: "poster").matching(NSPredicate(format: "label BEGINSWITH %@", name))
    }

    /// The poster of a title that the page in front shows: one that takes a tap.
    private func shown(_ name: String) throws -> XCUIElement {
        try wait(20, "a poster of \(name) on the page") { self.posters(name).allElementsBoundByIndex.first { $0.isHittable } }
    }

    /// Whether one poster of a wall stands before another, as it is read: over it, or in its row to its left.
    private func stands(_ one: XCUIElement, before other: XCUIElement) -> Bool {
        guard one.exists, other.exists else { return false }
        let a = one.frame, b = other.frame
        return a.minY < b.minY - 1 || (abs(a.minY - b.minY) <= 1 && a.minX < b.minX)
    }

    /// A tap on a title's poster in the collection's row: its page, by the name on it.
    private func open(_ title: String) throws -> XCUIElement {
        try shown(title).tap()
        let name = app.descendants(matching: .any)["title.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 10), "a tap on a poster opened no page")
        _ = try wait(20, "the page to name its title") { name.label.contains(title) ? true : nil }
        return name
    }

    /// A title put on the list by its page's button, where it is not on it; and back to the library.
    private func putOnTheList(_ title: String) throws {
        _ = try open(title)
        let list = app.buttons["title.list"]
        let says = try wait(20, "the page's My List") { list.exists && list.isEnabled ? list.label : nil }
        if says == "Add to My List" {
            list.tap()
            _ = try wait(5, "the list's button to say that \(title) is on it") { list.label == "Remove from My List" ? true : nil }
        }
        try goBack()
        XCTAssertTrue(app.staticTexts["My collection"].waitForExistence(timeout: 10), "the way back did not lead to the library")
    }

    /// The way back at a page's top: iOS's own button.
    private func goBack() throws {
        let back = app.navigationBars.buttons["BackButton"].firstMatch
        if back.waitForExistence(timeout: 5) {
            back.tap()
        } else {
            let first = app.navigationBars.buttons.firstMatch
            XCTAssertTrue(first.exists, "the page has no way back")
            first.tap()
        }
    }

    /// A switch of the settings, by its name, brought onto the screen.
    private func theSwitch(_ name: String) throws -> XCUIElement {
        let toggle = app.switches[name]
        try bring(toggle)
        return toggle
    }

    /// The settings moved up until something of them can be tapped.
    private func bring(_ element: XCUIElement) throws {
        for _ in 0..<8 where !(element.exists && element.isHittable) {
            app.swipeUp(velocity: .slow)
        }
        XCTAssertTrue(element.exists && element.isHittable, "\(element) is not in the settings")
    }

    /// A tap on a switch itself: a row of a form has its name beside it, which turns nothing.
    private func flip(_ toggle: XCUIElement) throws {
        let knob = toggle.switches.firstMatch
        if knob.exists {
            knob.tap()
        } else {
            toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.94, dy: 0.5)).tap()
        }
    }

    /// The app's language, chosen in the settings by its own name.
    private func choose(language: String) throws {
        let picker = app.buttons["settings.language"]
        for _ in 0..<8 where !(picker.exists && picker.isHittable) {
            app.swipeDown(velocity: .slow)
        }
        XCTAssertTrue(picker.exists && picker.isHittable, "the settings have no language to choose")
        picker.tap()
        let its = app.buttons[language]
        XCTAssertTrue(its.waitForExistence(timeout: 5), "\(language) is not among the languages")
        its.tap()
    }

    /// A tap on the picture where the bar is not up: the bar's large button.
    private func bringTheBar(over picture: XCUIElement) throws -> XCUIElement {
        let button = app.buttons["player.playpause"]
        if !button.exists { picture.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)).tap() }
        XCTAssertTrue(button.waitForExistence(timeout: 5), "a tap on the picture did not bring the bar")
        return button
    }

    /// Where the play is, from the "0:41" or "1:02:03" its name ends in; nil before the picture.
    private func seconds(of picture: XCUIElement) -> Int? {
        guard picture.exists, let clock = picture.label.split(separator: " ").last, clock.contains(":") else { return nil }
        let parts = clock.split(separator: ":").compactMap { Int($0) }
        guard parts.count >= 2, parts.count == clock.split(separator: ":").count else { return nil }
        return parts.reduce(0) { $0 * 60 + $1 }
    }

    /// A picture of the screen, kept with the run's results under a name.
    private func keep(_ name: String) {
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
    }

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
