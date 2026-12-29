import UIKit
import XCTest

/// The library at the widths and heights a place is made, with nobody's
/// hand: an iPhone turned on its side, where a place that is low keeps
/// the tabs and a large picture low enough to leave the first row in
/// sight; an iPad turned; and an iPad's window made a window, and then
/// narrow, and the whole screen again, with the settings open
/// throughout: a sheet over the side bar, a page over the tabs.
///
/// **A window is sized where iPadOS has windows of any size** (iPadOS
/// 26): a double tap on a window's top makes the whole screen a window
/// and a window the whole screen, and its corner is dragged like
/// anything else. On an older iPadOS that part is not run.
///
/// It runs after the classes before it in the alphabet, and reads what
/// the stage's server remembers of them before it holds anything to it.
/// It runs the app in English, in a simulator, against a server of its
/// own on the Mac (`Stage`), and apart, as `GroundTests` does.
@MainActor
final class WidthsTests: XCTestCase {
    private var stage: Stage!
    private var app: XCUIApplication!

    private var isAnIPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    override func setUp() async throws {
        continueAfterFailure = false
        stage = try Stage()
        app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-apart", "spec", "-pairWith", stage.server]
    }

    override func tearDown() async throws {
        // The device upright and the window the whole screen, for whatever runs next.
        XCUIDevice.shared.orientation = .portrait
        if isAnIPad, app?.state == .runningForeground { makeTheWindowWhole() }
        app?.terminate()
    }

    /// An iPhone on its side: the tabs stay, whatever its size, and the
    /// first row is in sight under the large picture; a title's page
    /// and the settings are a phone's pages still.
    func testAnIPhoneOnItsSide() throws {
        try XCTSkipIf(isAnIPad, "an iPad is turned in its own test")
        try pairAndOpenTheLibrary()
        XCUIDevice.shared.orientation = .landscapeLeft
        _ = try wait(10, "the library to turn on its side") { self.isOnItsSide ? true : nil }
        let home = app.tabBars.buttons["Home"]
        XCTAssertTrue(home.waitForExistence(timeout: 10), "on its side the library lost its tabs")
        XCTAssertFalse(app.staticTexts.matching(identifier: "sidebar.section").firstMatch.exists, "a place that is low has the side bar")
        // The large picture leaves the first row's heading in sight.
        let play = app.buttons["hero.play"]
        XCTAssertTrue(play.waitForExistence(timeout: 20) && play.isHittable, "on its side the large picture's Play is out of reach")
        let heading = app.staticTexts["My collection"]
        let window = app.windows.firstMatch.frame
        XCTAssertTrue(heading.exists && heading.frame.maxY < window.maxY, "on its side the first row is under the screen's foot: \(heading.frame) in \(window)")
        // The title's name on the large picture keeps under the page's head: the chips are over it.
        let chip = app.buttons.matching(identifier: "home.kind").firstMatch
        let title = app.buttons["hero.title"]
        XCTAssertTrue(chip.exists && title.exists, "on its side Home lost its chips or the large picture its title")
        XCTAssertGreaterThanOrEqual(title.frame.minY, chip.frame.maxY - 1, "on its side the title's name stands under the chips: \(title.frame) and \(chip.frame)")
        keep("an iPhone on its side, Home")

        // A title's page, and back.
        try shown("Sherlock Holmes").tap()
        let name = app.descendants(matching: .any)["title.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 10), "on its side a tap on a poster opened no page")
        XCTAssertTrue(app.buttons["title.play"].waitForExistence(timeout: 20), "on its side a title's page has no Play")
        keep("an iPhone on its side, a title's page")
        try goBack()

        // My List, History and the settings: pages over the tabs.
        app.tabBars.buttons["My List"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["mylist.heading"].waitForExistence(timeout: 10), "on its side My List's tab opened no page")
        keep("an iPhone on its side, My List")
        home.tap()
        app.buttons["who.menu"].tap()
        XCTAssertTrue(app.buttons["Settings"].waitForExistence(timeout: 5), "on its side the menu of who is watching did not come")
        app.buttons["Settings"].tap()
        XCTAssertTrue(app.staticTexts["settings.server"].waitForExistence(timeout: 10), "on its side the settings did not come")
        XCTAssertFalse(app.buttons["settings.done"].exists, "over the tabs the settings are a sheet")
        keep("an iPhone on its side, the settings")

        // Upright again, the settings are open still.
        XCUIDevice.shared.orientation = .portrait
        _ = try wait(10, "the library to stand upright") { self.isOnItsSide ? nil : true }
        XCTAssertTrue(app.staticTexts["settings.server"].waitForExistence(timeout: 10), "a turn closed the settings")
        try goBack()
        XCTAssertTrue(app.staticTexts["My collection"].waitForExistence(timeout: 15), "the library is not under the settings")
    }

    /// An iPad turned on its side has the side bar and a page of its
    /// broad sizes; its window made a window keeps the side bar, with a
    /// page beside it of a phone's sizes; made narrow, it has the tabs;
    /// and the settings stay open across all of it.
    func testAnIPadTurnedAndItsWindowMadeNarrowAndBack() throws {
        try XCTSkipUnless(isAnIPad, "an iPhone has no window to size")
        try pairAndOpenTheLibrary()
        makeTheWindowWhole()
        let sideBar = app.staticTexts.matching(identifier: "sidebar.section").firstMatch
        XCTAssertTrue(sideBar.waitForExistence(timeout: 10), "an iPad's whole screen has no side bar")
        keep("an iPad upright, Home")
        XCUIDevice.shared.orientation = .landscapeLeft
        _ = try wait(10, "the library to turn on its side") { self.isOnItsSide ? true : nil }
        XCTAssertTrue(sideBar.waitForExistence(timeout: 10) && app.buttons["hero.play"].isHittable, "on its side an iPad lost its side bar or its large picture")
        keep("an iPad on its side, Home")
        XCUIDevice.shared.orientation = .portrait
        _ = try wait(10, "the library to stand upright") { self.isOnItsSide ? nil : true }

        try XCTSkipUnless(ProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 26, "this iPadOS has no window of any size")

        // The settings, a sheet over the side bar.
        app.buttons["who.menu"].tap()
        XCTAssertTrue(app.buttons["Settings"].waitForExistence(timeout: 5), "the menu of who is watching did not come")
        app.buttons["Settings"].tap()
        let server = app.staticTexts["settings.server"]
        XCTAssertTrue(server.waitForExistence(timeout: 10) && app.buttons["settings.done"].exists, "over the side bar the settings are no sheet")

        // The whole screen made a window: wide enough for the side bar still, and the sheet stays.
        let whole = app.windows.firstMatch.frame.width
        tapTheWindowsTopTwice()
        let windowed = try wait(10, "the whole screen to become a window") { () -> CGFloat? in
            let now = self.app.windows.firstMatch.frame.width
            return now < whole - 40 ? now : nil
        }
        XCTAssertTrue(server.waitForExistence(timeout: 10) && app.buttons["settings.done"].exists, "a window \(Int(windowed)) points wide lost the settings' sheet")
        keep("an iPad's window, the settings a sheet")
        app.buttons["settings.done"].tap()
        XCTAssertTrue(sideBar.waitForExistence(timeout: 10), "a window \(Int(windowed)) points wide has no side bar")
        XCTAssertTrue(app.buttons["hero.play"].waitForExistence(timeout: 20), "beside the side bar the page has no large picture")
        keep("an iPad's window, Home beside the side bar")

        // A title's page beside the side bar, at that width.
        try shown("Sherlock Holmes").tap()
        let name = app.descendants(matching: .any)["title.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 10) && app.buttons["title.play"].waitForExistence(timeout: 20), "in a window a tap on a poster opened no page")
        keep("an iPad's window, a title's page")

        // The window made narrow, the title's page open: the tabs, and the page still.
        dragTheWindowsCornerIn()
        let tabs = app.tabBars.buttons["Home"]
        _ = try wait(15, "a narrow window to have the tabs") { tabs.exists ? true : nil }
        XCTAssertFalse(sideBar.exists, "a narrow window has the side bar")
        XCTAssertTrue(name.waitForExistence(timeout: 10), "a window made narrow closed the title's page")
        keep("an iPad's narrow window, a title's page")
        try goBack()
        XCTAssertTrue(app.buttons["hero.play"].waitForExistence(timeout: 20), "a narrow window's Home has no large picture")
        keep("an iPad's narrow window, Home")

        // The settings there are a page; the window whole again, they are the sheet, open still.
        app.buttons["who.menu"].tap()
        XCTAssertTrue(app.buttons["Settings"].waitForExistence(timeout: 5), "in a narrow window the menu of who is watching did not come")
        app.buttons["Settings"].tap()
        XCTAssertTrue(server.waitForExistence(timeout: 10), "in a narrow window the settings did not come")
        XCTAssertFalse(app.buttons["settings.done"].exists, "over the tabs the settings are a sheet")
        keep("an iPad's narrow window, the settings a page")
        makeTheWindowWhole()
        XCTAssertTrue(sideBar.waitForExistence(timeout: 10), "the whole screen has no side bar again")
        XCTAssertTrue(server.waitForExistence(timeout: 10) && app.buttons["settings.done"].waitForExistence(timeout: 5),
                      "the settings did not go from a page to the sheet when the window was made whole")
        keep("an iPad whole again, the settings a sheet")
        app.buttons["settings.done"].tap()
        XCTAssertTrue(app.staticTexts["My collection"].waitForExistence(timeout: 15), "the library is not under the settings")
    }

    // MARK: what the tests share

    private func pairAndOpenTheLibrary() throws {
        app.launch()
        let code = app.staticTexts["pair.code"]
        XCTAssertTrue(code.waitForExistence(timeout: 20), "the pairing's page did not come")
        let shown = try wait(20, "a code on the page") { code.label.filter(\.isNumber).count == 8 ? code.label.filter(\.isNumber) : nil }
        XCTAssertEqual(try stage.type(code: shown), 303, "the server did not take the code its owner typed")
        XCTAssertTrue(app.staticTexts["My collection"].waitForExistence(timeout: 30), "the library did not come, or has no row of the server's collection")
    }

    /// Whether the app's window is wider than it is high.
    private var isOnItsSide: Bool {
        let window = app.windows.firstMatch.frame.size
        return window.width > window.height
    }

    /// A double tap on the window's top: the whole screen becomes a
    /// window, and a window the whole screen.
    private func tapTheWindowsTopTwice() {
        let frame = app.windows.firstMatch.frame
        springboard.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: frame.midX, dy: frame.minY + 12)).doubleTap()
        usleep(1_500_000)
    }

    /// The window's corner at its foot, dragged far in: the narrowest window.
    private func dragTheWindowsCornerIn() {
        let frame = app.windows.firstMatch.frame
        let screen = springboard.frame
        let origin = springboard.coordinate(withNormalizedOffset: .zero)
        origin.withOffset(CGVector(dx: frame.maxX - 14, dy: frame.maxY - 14))
            .press(forDuration: 0.4, thenDragTo: origin.withOffset(CGVector(dx: screen.width * 0.4, dy: screen.height * 0.9)),
                   withVelocity: .slow, thenHoldForDuration: 0.3)
        usleep(1_500_000)
    }

    /// The window as wide as the screen again, whatever it was.
    private func makeTheWindowWhole() {
        for _ in 0..<2 where app.windows.firstMatch.frame.width < springboard.frame.width - 1 {
            tapTheWindowsTopTwice()
        }
    }

    /// The poster of a title that the page in front shows: one that takes a tap.
    private func shown(_ name: String) throws -> XCUIElement {
        try wait(20, "a poster of \(name) on the page") {
            self.app.descendants(matching: .any).matching(identifier: "poster").matching(NSPredicate(format: "label BEGINSWITH %@", name))
                .allElementsBoundByIndex.first { $0.isHittable }
        }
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
