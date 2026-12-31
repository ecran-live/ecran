import UIKit
import XCTest

/// The app from its first page to the library, as a person does it and
/// with nobody's hand, on an iPhone or an iPad: a server named by its
/// address, paired by a code with a real server, the code copied for
/// the server's page, the server's collection in the library, and the
/// ways about the library that the device's width has: a bar of tabs
/// and Home's kinds as chips, or a side bar.
///
/// It runs the app in English, in a simulator, against a server of its
/// own on the Mac (`Stage`), and apart: what a run keeps (the server it
/// joined) is kept under the spec's own name and begins with nothing,
/// so that every run is a first one.
@MainActor
final class GroundTests: XCTestCase {
    private var stage: Stage!
    private var app: XCUIApplication!

    /// What the simulator is, as the app's words name it.
    private var device: String { UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone" }

    /// The film and the series of the stage's collection.
    private let film = "Night of the Living Dead"
    private let series = "Sherlock Holmes"

    override func setUp() async throws {
        continueAfterFailure = false
        stage = try Stage()
        app = XCUIApplication()
    }

    override func tearDown() async throws {
        app?.terminate()
    }

    /// The app, started apart; `at`: begun at the server's own page of the code.
    private func launch(at server: String? = nil) {
        app.launchArguments = ["-AppleLanguages", "(en)", "-apart", "spec"] + (server.map { ["-pairWith", $0] } ?? [])
        app.launch()
    }

    func testAServerIsNamedByItsAddressAndTheCodeIsShown() throws {
        launch()
        // The first page: nothing is joined, and a stage announces nothing.
        XCTAssertTrue(app.staticTexts["Connect to your server"].waitForExistence(timeout: 20), "the first page did not come")
        let address = app.textFields["setup.address"]
        XCTAssertTrue(address.waitForExistence(timeout: 5), "the first page has nowhere to type an address")
        keep("the first page")

        // A name outside the home is not asked over plain HTTP, and the page says why.
        address.tap()
        address.typeText("example.com")
        app.buttons["Connect"].tap()
        let word = app.descendants(matching: .any)["setup.word"]
        _ = try wait(10, "the page to say that a name outside the home needs https") { word.label.contains("has to begin with https://") ? true : nil }

        // The stage's own: the page with the code, for this device by its name.
        address.tap()
        address.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 20))
        address.typeText(stage.server + "\n")
        XCTAssertTrue(app.staticTexts["Pair this \(device)"].waitForExistence(timeout: 20), "a typed address did not lead to the code, or the page does not name this \(device)")
        let code = app.staticTexts["pair.code"]
        _ = try wait(20, "a code on the page") { self.digits(of: code).count == 8 ? true : nil }

        // And back: another server may be chosen.
        app.buttons["Choose another server"].tap()
        XCTAssertTrue(app.staticTexts["Connect to your server"].waitForExistence(timeout: 10), "the code's page does not lead back")
    }

    func testFromTheCodeToTheLibraryAndAboutIt() throws {
        launch(at: stage.server)

        // The page with the code says where it is typed. The stage is at an
        // address of the home's, where no browser on this device is shown a
        // page of the server's: the page names the ways that are open, and
        // has no button that leads a browser anywhere.
        let code = app.staticTexts["pair.code"]
        XCTAssertTrue(code.waitForExistence(timeout: 20), "the pairing's page did not come")
        XCTAssertTrue(app.staticTexts["Pair this \(device)"].exists, "the pairing's page does not name this \(device)")
        XCTAssertFalse(app.staticTexts["In a browser, open"].exists, "the page sends a browser to an address of the home's")
        XCTAssertTrue(app.staticTexts["pair.in-ecran"].label.contains("Manage this server…"), "the page does not name the way through an Ecran that is paired")
        let port = stage.server.split(separator: ":").last.map(String.init) ?? ""
        XCTAssertEqual(app.staticTexts["pair.address"].label, "http://localhost:\(port)", "the page does not name the server's own machine at its port")
        let shown = try wait(20, "a code on the page") { self.digits(of: code).count == 8 ? self.digits(of: code) : nil }
        XCTAssertFalse(app.buttons["pair.copy"].exists, "a code typed on another device is copied on this one")
        XCTAssertFalse(app.buttons["pair.open"].exists, "the page opens a browser at an address that shows it no page")
        keep("the page that pairs this \(device)")

        // The owner types it at the server.
        XCTAssertEqual(try stage.type(code: shown), 303, "the server did not take the code its owner typed")

        // The library: the server's own collection is a row of it.
        XCTAssertTrue(app.staticTexts["My collection"].waitForExistence(timeout: 30), "the library did not come, or has no row of the server's collection")
        XCTAssertTrue(poster(film).waitForExistence(timeout: 20), "\(film) is not in the collection's row")
        XCTAssertTrue(poster(series).exists, "\(series) is not in the collection's row")
        keep("the library")

        // The large picture has Play, and the list's button beside it.
        let play = app.buttons["hero.play"]
        XCTAssertTrue(play.waitForExistence(timeout: 10), "the large picture has no Play")
        XCTAssertTrue(play.isEnabled, "Play on the large picture takes no tap")
        XCTAssertTrue(app.buttons["hero.list"].isEnabled, "My List on the large picture takes no tap")

        if device == "iPad" { try aboutItByTheSideBar() } else { try aboutItByTheTabsAndTheChips() }

        // Home again: under the server's own rows, what its catalogue says is trending this week.
        // A row is made when it comes onto the screen, so the page is moved up until it is there.
        let trending = app.staticTexts["Trending series this week"]
        _ = try wait(30, "Home's row of what is trending") {
            if trending.exists { return true }
            app.swipeUp()
            return nil
        }
        XCTAssertFalse(app.staticTexts["Popular series"].exists, "Home has a row of the app's own list beside the server's")
        keep("Home, with the rows the server's catalogue names")
    }

    /// Films: the rows the server's catalogue names for a page of one
    /// kind, which do not say the kind again; the stage's catalogue
    /// lists its own films first on every row of films.
    private func theRowsOfFilms() throws {
        XCTAssertTrue(app.staticTexts["Popular"].waitForExistence(timeout: 20), "Films has no row of what is popular")
        XCTAssertTrue(poster(film).waitForExistence(timeout: 20), "the row of popular films does not hold \(film)")
    }

    /// An iPhone: a bar of tabs at the foot, and Home's three kinds as chips at its head.
    private func aboutItByTheTabsAndTheChips() throws {
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 5), "an iPhone's library has no bar of tabs")
        XCTAssertTrue(tabs.buttons["Home"].isSelected, "Home is not the tab the library opens on")
        XCTAssertTrue(tabs.buttons["My List"].exists, "the bar has no My List")
        XCTAssertTrue(tabs.buttons["History"].exists, "the bar has no History, on a server that keeps one")

        // A chip opens its kind, is marked as open, and leads back.
        let kinds = app.buttons.matching(identifier: "home.kind")
        XCTAssertEqual(kinds.allElementsBoundByIndex.map(\.label), ["Series", "Films", "Anime"])
        let films = kinds.matching(NSPredicate(format: "label == %@", "Films")).firstMatch
        films.tap()
        _ = try wait(10, "the chip of Films to be the open one") { films.isSelected ? true : nil }
        try theRowsOfFilms()
        keep("Films, by its chip")
        films.tap()
        _ = try wait(10, "the chip to lead back to Home") { films.isSelected ? nil : true }
        XCTAssertTrue(app.staticTexts["My collection"].waitForExistence(timeout: 20), "Home did not come back")
    }

    /// An iPad: the side bar down the left edge, with every section.
    private func aboutItByTheSideBar() throws {
        // An entry is a picture and its name: the name is what is asked for, since both carry the entry's own.
        let sections = app.staticTexts.matching(identifier: "sidebar.section")
        _ = try wait(10, "the side bar's four sections") { sections.count == 4 ? true : nil }
        XCTAssertEqual(sections.allElementsBoundByIndex.map(\.label), ["Home", "Series", "Films", "Anime"])
        XCTAssertTrue(app.staticTexts.matching(identifier: "sidebar.mylist").firstMatch.exists, "the side bar has no My List")
        XCTAssertTrue(app.staticTexts.matching(identifier: "sidebar.history").firstMatch.exists, "the side bar has no History, on a server that keeps one")
        XCTAssertFalse(app.tabBars.firstMatch.exists, "an iPad at its whole width has a bar of tabs beside its side bar")

        let films = sections.matching(NSPredicate(format: "label == %@", "Films")).firstMatch
        let home = sections.matching(NSPredicate(format: "label == %@", "Home")).firstMatch
        XCTAssertTrue(home.isSelected, "Home is not what the library opens on")
        films.tap()
        _ = try wait(10, "Films to be the open one") { films.isSelected && !home.isSelected ? true : nil }
        try theRowsOfFilms()
        keep("Films, by the side bar")
        home.tap()
        _ = try wait(10, "Home to be the open one again") { home.isSelected ? true : nil }
        XCTAssertTrue(app.staticTexts["My collection"].waitForExistence(timeout: 20), "Home did not come back")
    }

    /// A title's poster, by the name it begins with.
    private func poster(_ name: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: "poster").matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
    }

    private func digits(of code: XCUIElement) -> String {
        code.label.filter(\.isNumber)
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
