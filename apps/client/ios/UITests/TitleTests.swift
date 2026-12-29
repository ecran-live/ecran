import UIKit
import XCTest

/// A title on an iPhone or an iPad, as a person reaches it and with
/// nobody's hand: a poster tapped for its page, the page's buttons, its
/// versions in a sheet, a film played from its page and its versions
/// listed over the play; a series' episodes, and one episode's own
/// versions; a poster held for its menu; and the search, typed into and
/// tapped.
///
/// It runs the app in English, in a simulator, against a server of its
/// own on the Mac (`Stage`), and apart, as `GroundTests` does. **The
/// stage's server remembers from one test to the next**, as it does for
/// a home: what a title's button says, and whether a title is on the
/// list, depends on the tests before, and each test here reads it
/// before it holds anything to it.
@MainActor
final class TitleTests: XCTestCase {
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

    func testAFilmsPageItsVersionsAndAPlayFromIt() throws {
        try pairAndOpenTheLibrary()

        // A tap on a poster opens its title's page, over the page it stands on.
        let name = try open(film)
        keep("a film's page")

        // Its buttons: Play first, the list, the versions.
        let play = app.buttons["title.play"]
        _ = try wait(20, "the page's Play") { play.exists && play.isEnabled ? true : nil }
        XCTAssertTrue(["Play", "Resume"].contains(play.label), "a film's button reads \(play.label)")
        let list = app.buttons["title.list"]
        XCTAssertTrue(list.exists, "the page has no My List")

        // The list's button puts the film on and takes it off, and says which a tap would do.
        let before = list.label
        XCTAssertTrue(["Add to My List", "Remove from My List"].contains(before), "the list's button says \(before)")
        list.tap()
        _ = try wait(5, "the list's button to say the other thing") { list.label != before ? true : nil }
        list.tap()
        _ = try wait(5, "the list's button to say what it said") { list.label == before ? true : nil }

        // Its versions, in a sheet from the foot: listed, and taken away by "Cancel".
        app.buttons["title.versions"].tap()
        let versions = app.buttons.matching(identifier: "versions.row")
        XCTAssertTrue(versions.firstMatch.waitForExistence(timeout: 30), "the sheet lists no version of the film")
        XCTAssertTrue(app.staticTexts["versions.title"].label.contains(film), "the sheet is not the film's")
        keep("a film's versions")
        app.buttons["versions.cancel"].tap()
        XCTAssertTrue(versions.firstMatch.waitForNonExistence(timeout: 5), "\"Cancel\" did not take the versions away")

        // Play: the film, on its side on an iPhone.
        play.tap()
        let picture = app.descendants(matching: .any)["player.picture"]
        XCTAssertTrue(picture.waitForExistence(timeout: 30), "the page's Play started no player")
        _ = try wait(90, "the film to play") { picture.label.hasPrefix(self.film) && (self.seconds(of: picture) ?? 0) >= 1 ? true : nil }

        // The bar's "Versions": the same list, the one that plays marked; "Cancel" leaves the play as it was.
        _ = try bringTheBar(over: picture)
        let inBar = app.buttons["player.versions"]
        XCTAssertTrue(inBar.waitForExistence(timeout: 5), "a play's bar has no Versions")
        inBar.tap()
        let playing = versions.matching(NSPredicate(format: "value == %@", "Playing now")).firstMatch
        XCTAssertTrue(playing.waitForExistence(timeout: 30), "over a play, no version is marked as the one playing")
        keep("the versions over a play")
        app.buttons["versions.cancel"].tap()
        XCTAssertTrue(versions.firstMatch.waitForNonExistence(timeout: 5), "\"Cancel\" did not take the versions away over a play")
        XCTAssertTrue(picture.exists, "\"Cancel\" over the versions left the play as well")

        // Past its first half minute, where a play that is left leaves a place: a tap on the line.
        _ = try bringTheBar(over: picture)
        app.descendants(matching: .any)["player.line"].coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.5)).tap()
        _ = try wait(20, "the jump along the line") { self.seconds(of: picture).flatMap { (40...110).contains($0) ? $0 : nil } }

        // The play is left: the title's page is under it as it was, and now offers to go on and to begin again.
        _ = try bringTheBar(over: picture)
        app.buttons["player.leave"].tap()
        XCTAssertTrue(picture.waitForNonExistence(timeout: 10), "the bar's way out did not leave the play")
        XCTAssertTrue(name.waitForExistence(timeout: 10), "the title's page is not under a play that was left")
        _ = try wait(15, "the page to offer to go on") { play.label == "Resume" ? true : nil }
        XCTAssertTrue(app.buttons["title.again"].exists, "a film that was left has no \"From the beginning\"")
        keep("a film's page after a play")

        // The way back leads to the page the poster stands on.
        try goBack()
        XCTAssertTrue(app.staticTexts["My collection"].waitForExistence(timeout: 10), "the way back did not lead to the library")
    }

    func testASeriesPageItsEpisodesAndOneEpisodesOwnVersions() throws {
        try pairAndOpenTheLibrary()
        let name = try open(series)

        // Its Play is an episode, once the catalogue has listed them; the episodes stand under it, each with its versions.
        let play = app.buttons["title.play"]
        _ = try wait(30, "the page's Play to be an episode") { play.exists && play.isEnabled && play.label.contains("S1 · E") ? true : nil }
        let episodes = app.buttons.matching(identifier: "title.episode")
        XCTAssertGreaterThanOrEqual(episodes.count, 2, "the page lists no episodes")
        let each = app.buttons.matching(identifier: "title.episode.versions")
        XCTAssertEqual(each.count, episodes.count, "not every episode has the button of its versions")
        keep("a series' page")

        // The second episode's own versions: the sheet says which episode, and a tap on a version plays that one.
        each.element(boundBy: 1).tap()
        let versions = app.buttons.matching(identifier: "versions.row")
        XCTAssertTrue(versions.firstMatch.waitForExistence(timeout: 30), "the sheet lists no version of the episode")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "S1 · E2")).firstMatch.exists,
                      "the sheet does not say which episode's versions it lists")
        keep("an episode's versions")
        versions.firstMatch.tap()
        let picture = app.descendants(matching: .any)["player.picture"]
        XCTAssertTrue(picture.waitForExistence(timeout: 30), "a version that was chosen did not play")
        _ = try wait(90, "the chosen episode to play") { picture.label.contains("S1 · E2") && (self.seconds(of: picture) ?? 0) >= 1 ? true : nil }

        // Left: the page is there as it was.
        _ = try bringTheBar(over: picture)
        app.buttons["player.leave"].tap()
        XCTAssertTrue(picture.waitForNonExistence(timeout: 10), "the bar's way out did not leave the play")
        XCTAssertTrue(name.waitForExistence(timeout: 10), "the series' page is not under a play that was left")
    }

    func testAPosterHeldAndTheSearch() throws {
        try pairAndOpenTheLibrary()

        // A poster held: play it, its versions, and the list. Whether it is on the list is the poster's own word.
        let poster = poster(film)
        XCTAssertTrue(poster.waitForExistence(timeout: 20), "\(film) is not in the collection's row")
        let wasListed = (poster.value as? String ?? "").contains("On My List")
        poster.press(forDuration: 1.2)
        // The large picture's own button says the same of its own title: the menu's is the one that is not that one.
        let listIt = app.buttons.matching(NSPredicate(format: "label == %@ AND identifier != %@",
                                                      wasListed ? "Remove from My List" : "Add to My List", "hero.list")).firstMatch
        XCTAssertTrue(listIt.waitForExistence(timeout: 5), "a poster's menu does not offer the list")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label == %@ AND identifier != %@", "Play", "hero.play")).firstMatch.exists
            && app.buttons["Versions…"].exists, "a poster's menu lacks Play or Versions")
        keep("a poster's menu")
        listIt.tap()
        _ = try wait(10, "the poster to say that it is \(wasListed ? "off" : "on") the list") {
            (poster.value as? String ?? "").contains("On My List") != wasListed ? true : nil
        }

        // Its menu's Versions: the sheet, of the film.
        poster.press(forDuration: 1.2)
        let its = app.buttons["Versions…"]
        XCTAssertTrue(its.waitForExistence(timeout: 5), "a poster's menu did not come a second time")
        its.tap()
        XCTAssertTrue(app.buttons.matching(identifier: "versions.row").firstMatch.waitForExistence(timeout: 30), "the menu's Versions listed none")
        app.buttons["versions.cancel"].tap()

        // The search: the tab at the bar's end on an iPhone, the side bar's field on an iPad.
        let field: XCUIElement
        if isAnIPad {
            field = app.textFields["search.field"]
            XCTAssertTrue(field.waitForExistence(timeout: 5), "the side bar has no field to search in")
        } else {
            let tab = app.tabBars.buttons["Search"]
            XCTAssertTrue(tab.waitForExistence(timeout: 5), "the bar of tabs has no search")
            tab.tap()
            field = app.searchFields.firstMatch
            XCTAssertTrue(field.waitForExistence(timeout: 5), "the search's tab has no field")
        }
        field.tap()
        XCTAssertTrue(app.staticTexts["Search for a series or a film"].waitForExistence(timeout: 5), "the search's page did not come")
        keep("the search, before anything is typed")

        // Letters typed: the catalogue's film by that name, as a poster; a tap opens its page.
        field.typeText("night of the living")
        let found = self.poster(film)
        XCTAssertTrue(found.waitForExistence(timeout: 30), "the search did not find \(film)")
        keep("what the search found")
        found.tap()
        let name = app.descendants(matching: .any)["title.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 10), "a tap on what the search found opened no page")
        _ = try wait(20, "the page to name its title") { name.label.contains(self.film) ? true : nil }

        // Back to what was found, and from there to Home.
        try goBack()
        XCTAssertTrue(found.waitForExistence(timeout: 10), "the way back did not lead to what the search found")

        // The search asks the server: the first letters of the series' name find it, and no film.
        field.tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 24) + "sherl")
        XCTAssertTrue(self.poster(series).waitForExistence(timeout: 30), "the search did not find \(series) by its first letters")
        XCTAssertTrue(found.waitForNonExistence(timeout: 10), "the search for a series' letters still shows the film")
        keep("what the search found for a series' first letters")
        if isAnIPad {
            app.staticTexts.matching(identifier: "sidebar.section").firstMatch.tap()
        } else {
            app.tabBars.buttons["Home"].tap()
        }
        XCTAssertTrue(app.staticTexts["My collection"].waitForExistence(timeout: 10), "Home did not come back after the search")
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

    /// A title's poster, by the name it begins with.
    private func poster(_ name: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: "poster").matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
    }

    /// A tap on a title's poster in the collection's row: its page, by the name on it.
    private func open(_ title: String) throws -> XCUIElement {
        let poster = poster(title)
        XCTAssertTrue(poster.waitForExistence(timeout: 20), "\(title) is not in the collection's row")
        poster.tap()
        let name = app.descendants(matching: .any)["title.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 10), "a tap on a poster opened no page")
        _ = try wait(20, "the page to name its title") { name.label.contains(title) ? true : nil }
        return name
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
