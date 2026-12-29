import UIKit
import XCTest

/// The app under a keyboard's keys, as an iPad with one has it, and
/// with nobody's hand (on an iPhone the same keys were pressed and
/// reached nothing: iOS makes menus of an app's commands, and so their
/// keys, on an iPad alone, and the tests are not run there): the library's sections, the list, the history
/// and the search by ⌘1 to ⌘6 and ⌘F, the way back by ⌘[, the settings
/// by ⌘,; and under a play Space, the two arrows, S and F.
///
/// **What a spec cannot press is pressed by nobody**: a key held down
/// (a spec's key goes down and up at once), and Esc, which no way of a
/// simulator handed to the app. And a spec moves no pointer that the
/// app hears of: what a pointer does is in no test.
///
/// It is named to run after `WhoWatchesTests`, which clears what was
/// watched: what plays here is whatever Home's large picture offers,
/// and nothing is held to where it begins. It runs the app in English,
/// in a simulator, against a server of its own on the Mac (`Stage`),
/// and apart, as `GroundTests` does.
@MainActor
final class WithAKeyboardTests: XCTestCase {
    private var stage: Stage!
    private var app: XCUIApplication!

    private var isAnIPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }

    override func setUp() async throws {
        continueAfterFailure = false
        stage = try Stage()
        app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-apart", "spec", "-pairWith", stage.server]
    }

    override func tearDown() async throws {
        app?.terminate()
    }

    func testTheLibrarysKeys() throws {
        try XCTSkipUnless(isAnIPad, "iOS makes menus of an app's commands on an iPad alone")
        try pairAndOpenTheLibrary()

        // ⌘5 and ⌘6: My List and History; ⌘1: Home again. A spec's keyboard is no keyboard to
        // iPadOS until it has pressed a key, and a key with ⌘ pressed before that reaches
        // nothing: a plain key first, and the first ⌘-key again if it was not heard.
        app.typeKey("x", modifierFlags: [])
        let list = app.descendants(matching: .any)["mylist.heading"]
        for _ in 0..<3 where !list.exists {
            app.typeKey("5", modifierFlags: .command)
            _ = list.waitForExistence(timeout: 4)
        }
        XCTAssertTrue(list.exists, "⌘5 did not open My List")
        keep("after ⌘5")
        app.typeKey("6", modifierFlags: .command)
        XCTAssertTrue(app.descendants(matching: .any)["history.heading"].waitForExistence(timeout: 10), "⌘6 did not open History")
        app.typeKey("1", modifierFlags: .command)
        XCTAssertTrue(app.buttons["hero.play"].waitForExistence(timeout: 20), "⌘1 did not lead back to Home")

        // ⌘3: Films, the open one of the side bar's entries on an iPad, of Home's chips on an iPhone.
        let films = isAnIPad
            ? app.staticTexts.matching(identifier: "sidebar.section").matching(NSPredicate(format: "label == %@", "Films")).firstMatch
            : app.buttons.matching(identifier: "home.kind").matching(NSPredicate(format: "label == %@", "Films")).firstMatch
        XCTAssertTrue(films.waitForExistence(timeout: 10) && !films.isSelected, "Films is open before its key")
        app.typeKey("3", modifierFlags: .command)
        _ = try wait(10, "⌘3 to open Films") { films.isSelected ? true : nil }
        keep("after ⌘3")
        app.typeKey("1", modifierFlags: .command)
        _ = try wait(10, "⌘1 to lead back to Home") { films.isSelected ? nil : true }
        XCTAssertTrue(app.staticTexts["My collection"].waitForExistence(timeout: 20), "Home did not come back")

        // ⌘F: the search, its field with the keys: what is typed next is looked for. On iPadOS 18
        // the key reached nothing in a simulator (the library stayed where it was): not held there.
        if ProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 26 {
            app.typeKey("f", modifierFlags: .command)
            let field = app.textFields["search.field"]
            XCTAssertTrue(field.waitForExistence(timeout: 10), "⌘F opened no search")
            usleep(800_000)
            app.typeText("sherl")
            _ = try wait(10, "the search's field to hold what was typed after ⌘F") { (field.value as? String)?.lowercased().contains("sherl") == true ? true : nil }
            keep("after ⌘F and five letters")
            app.typeKey("1", modifierFlags: .command)
            XCTAssertTrue(app.buttons["hero.play"].waitForExistence(timeout: 20), "⌘1 did not lead back from the search")
        }

        // A title's page opened by a tap, and left by ⌘[.
        try shown("Sherlock Holmes").tap()
        let name = app.descendants(matching: .any)["title.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 10), "a tap on a poster opened no page")
        app.typeKey("[", modifierFlags: .command)
        XCTAssertTrue(name.waitForNonExistence(timeout: 10), "⌘[ did not lead back from a title's page")

        // ⌘,: the settings, a sheet on an iPad and a page on an iPhone.
        app.typeKey(",", modifierFlags: .command)
        XCTAssertTrue(app.staticTexts["settings.server"].waitForExistence(timeout: 10), "⌘, did not open the settings")
        keep("after ⌘,")
        if isAnIPad {
            app.buttons["settings.done"].tap()
        } else {
            app.typeKey("[", modifierFlags: .command)
        }
        XCTAssertTrue(app.buttons["hero.play"].waitForExistence(timeout: 15), "the library is not under the settings")
    }

    func testAPlaysKeys() throws {
        try XCTSkipUnless(isAnIPad, "iOS makes menus of an app's commands on an iPad alone")
        try pairAndOpenTheLibrary()
        let play = app.buttons["hero.play"]
        XCTAssertTrue(play.waitForExistence(timeout: 20), "the large picture has no Play")
        play.tap()
        let picture = app.descendants(matching: .any)["player.picture"]
        XCTAssertTrue(picture.waitForExistence(timeout: 30), "the player did not come")
        _ = try wait(90, "the play to begin") { (self.seconds(of: picture) ?? 0) >= 1 ? true : nil }

        // Space pauses: the bar is up, and the place stands still. Space again plays.
        let pause = app.buttons["player.playpause"]
        app.typeKey(" ", modifierFlags: [])
        _ = try wait(10, "Space to pause") { picture.label.contains(", Paused, ") ? true : nil }
        XCTAssertTrue(pause.waitForExistence(timeout: 5) && pause.label == "Play", "a pause by Space did not bring the bar")
        let held = try XCTUnwrap(seconds(of: picture))
        keep("paused by Space")

        // The right arrow goes ten seconds on, the left one back. The picture lands on the file's
        // nearest whole picture, some seconds either way; that one press is one jump, counted
        // neither by the menu and the page both nor as a key that is held, is read in the app's log.
        app.typeKey(XCUIKeyboardKey.rightArrow.rawValue, modifierFlags: [])
        let on = try wait(20, "the right arrow's ten seconds") { self.seconds(of: picture).flatMap { $0 >= held + 5 ? $0 : nil } }
        app.typeKey(XCUIKeyboardKey.leftArrow.rawValue, modifierFlags: [])
        _ = try wait(20, "the left arrow's ten seconds") { self.seconds(of: picture).flatMap { $0 <= on - 4 ? $0 : nil } }

        // F fills the screen with the film, and shows it whole again: the corner's button says which.
        let fill = app.buttons["player.fill"]
        XCTAssertTrue(fill.exists && fill.label == "Fill the screen", "a paused play's bar has no button to fill the screen")
        app.typeKey("f", modifierFlags: [])
        _ = try wait(5, "F to fill the screen") { fill.label == "Show the whole picture" ? true : nil }
        keep("filled by F")
        app.typeKey("f", modifierFlags: [])
        _ = try wait(5, "F to show the whole picture") { fill.label == "Fill the screen" ? true : nil }

        // Space plays again.
        app.typeKey(" ", modifierFlags: [])
        _ = try wait(20, "Space to play again") { !picture.label.contains(", Paused, ") ? true : nil }

        // The library's keys do nothing under a play: ⌘5 opens no list.
        app.typeKey("5", modifierFlags: .command)
        usleep(1_000_000)
        XCTAssertTrue(picture.exists, "⌘5 under a play took the play away")

        // Left by the bar's own button.
        if !pause.exists { picture.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)).tap() }
        XCTAssertTrue(app.buttons["player.leave"].waitForExistence(timeout: 5), "a tap on the picture did not bring the bar")
        app.buttons["player.leave"].tap()
        XCTAssertTrue(picture.waitForNonExistence(timeout: 10), "the bar's way out did not leave the play")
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

    private func posters(_ name: String) -> XCUIElementQuery {
        app.descendants(matching: .any).matching(identifier: "poster").matching(NSPredicate(format: "label BEGINSWITH %@", name))
    }

    /// The poster of a title that the page in front shows: one that takes a tap.
    private func shown(_ name: String) throws -> XCUIElement {
        try wait(20, "a poster of \(name) on the page") { self.posters(name).allElementsBoundByIndex.first { $0.isHittable } }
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
