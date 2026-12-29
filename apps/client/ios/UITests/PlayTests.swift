import UIKit
import XCTest

/// A play on an iPhone or an iPad, as a person does it and with
/// nobody's hand: an episode begun from Home's large picture, its intro
/// gone past, the bar brought by a tap, paused, jumped in by the bar's
/// buttons, by the line and by a double tap, the film made to fill the
/// screen, left, and taken up again from "Continue watching"; the
/// sheet of the sound, and the play paused by the app being left; and
/// the credits that bring the next episode.
///
/// **Every play here is of the stage's series**: until a title has its
/// page, a play begins from a page's large picture, which on Home is
/// the first of the server's collection, and the stage's film is the
/// second.
///
/// It runs the app in English, in a simulator, against a server of its
/// own on the Mac (`Stage`), and apart, as `GroundTests` does. In a
/// simulator the film is decoded by software, and the stage's files are
/// small.
@MainActor
final class PlayTests: XCTestCase {
    private var stage: Stage!
    private var app: XCUIApplication!

    private var isAnIPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }

    /// The series of the stage's collection: two episodes of two minutes,
    /// each with an intro from 0:05 to 0:25 and credits from 1:40.
    private let series = "Sherlock Holmes"

    /// A place on the picture where the bar has nothing: over its three
    /// buttons, under its top.
    private let bare = CGVector(dx: 0.5, dy: 0.3)

    override func setUp() async throws {
        continueAfterFailure = false
        stage = try Stage()
        app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-apart", "spec", "-pairWith", stage.server]
    }

    override func tearDown() async throws {
        app?.terminate()
    }

    /// One test, in the order a person would do it: the stage's server
    /// keeps where an episode was left from one play to the next, as it
    /// does for a home, so what a play finds depends on the play before.
    /// **An episode of two minutes counts as watched from its middle**
    /// (its last 60 s): the first two parts keep under it.
    func testAnEpisodeUnderAFingerFromItsFirstTapToTheNextEpisode() throws {
        try pairAndOpenTheLibrary()
        if !isAnIPad { XCTAssertFalse(isOnItsSide, "an iPhone's library is on its side before anything plays") }
        let picture = try underAFingerAndTakenUpAgain()
        try theSheetAndTheAppLeft(picture)
        try theCreditsBringTheNextEpisode(picture)
    }

    /// An episode begun from Home's large picture, its intro gone past,
    /// the bar, a pause, the bar's jumps, the line, the fill, a double
    /// tap, the way out, and the card that takes it up again. Returns
    /// the picture of the play that was taken up, going on.
    private func underAFingerAndTakenUpAgain() throws -> XCUIElement {
        // Play on the large picture: of a series, its next episode for whoever watches: the first, for somebody new.
        let picture = try playWhatTheLargePictureShows()
        _ = try wait(90, "the first episode to play") { picture.label.contains("S1 · E1") && (self.seconds(of: picture) ?? 0) >= 1 ? true : nil }
        XCTAssertTrue(picture.label.hasPrefix(series), "the picture says \(picture.label)")
        // An iPhone has the picture on its side by itself; an iPad is not turned.
        if !isAnIPad { XCTAssertTrue(isOnItsSide, "a play on an iPhone is not on its side") }
        keep("an episode plays")

        // The file names its intro: the corner offers to go past it, and a tap lands where it ends.
        let skip = app.buttons["player.offer.skip"]
        XCTAssertTrue(skip.waitForExistence(timeout: 15), "the corner does not offer to go past the intro the file names")
        XCTAssertEqual(skip.label, "Skip intro")
        skip.tap()
        let after = try wait(20, "the play to land past the intro") { self.seconds(of: picture).flatMap { $0 >= 25 ? $0 : nil } }
        XCTAssertLessThan(after, 40, "a tap on \"Skip intro\" went further than the intro's end")

        // A tap on the picture brings the bar; its large button pauses, and the place stands still.
        let pause = try bringTheBar(over: picture)
        XCTAssertEqual(pause.label, "Pause")
        pause.tap()
        _ = try wait(10, "the pause to show") { self.isPaused(picture) ? true : nil }
        XCTAssertEqual(pause.label, "Play")
        let held = try XCTUnwrap(seconds(of: picture))
        usleep(1_500_000)
        XCTAssertEqual(seconds(of: picture), held, "a paused episode went on")
        keep("an episode paused, its bar up")

        // The bar has no level of sound; its top has the way out and the fill.
        XCTAssertFalse(app.sliders.firstMatch.exists, "the bar has a slider: the sound is the device's own buttons'")
        XCTAssertTrue(app.buttons["player.leave"].exists && app.buttons["player.fill"].exists, "the bar's top lacks the way out or the fill")

        // Ten seconds forward, by its button, and back: the picture lands on the file's nearest whole picture, some seconds either way.
        app.buttons["player.forward10"].tap()
        let on = try wait(20, "ten seconds forward") { self.seconds(of: picture).flatMap { $0 >= held + 5 ? $0 : nil } }
        XCTAssertLessThanOrEqual(on, held + 15, "the button went much further than ten seconds")
        app.buttons["player.back10"].tap()
        _ = try wait(20, "ten seconds back") { self.seconds(of: picture).flatMap { $0 <= on - 4 ? $0 : nil } }

        // The line, dragged on from where the play is: the picture goes there when the finger lifts.
        let line = app.descendants(matching: .any)["player.line"]
        XCTAssertTrue(line.exists, "a paused episode shows no line")
        line.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5))
            .press(forDuration: 0.3, thenDragTo: line.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.5)))
        let there = try wait(20, "the jump to where the line was let go") { self.seconds(of: picture).flatMap { (43...53).contains($0) ? $0 : nil } }
        keep("after the line was dragged")

        // The corner's button fills the screen with the film, and shows it whole again.
        let fill = app.buttons["player.fill"]
        XCTAssertEqual(fill.label, "Fill the screen")
        fill.tap()
        _ = try wait(5, "the button to offer the whole picture") { fill.label == "Show the whole picture" ? true : nil }
        keep("the film fills the screen")
        fill.tap()
        _ = try wait(5, "the button to offer to fill the screen") { fill.label == "Fill the screen" ? true : nil }

        // Play again; a tap on the picture takes the bar away.
        pause.tap()
        _ = try wait(30, "the episode to go on from there") { self.seconds(of: picture).flatMap { $0 >= there + 1 && !self.isPaused(picture) ? $0 : nil } }
        if pause.exists { picture.coordinate(withNormalizedOffset: bare).tap() }
        XCTAssertTrue(pause.waitForNonExistence(timeout: 8), "a tap on the picture did not take the bar away")

        // A double tap at the left goes ten seconds back, says so at that side, and brings no bar.
        let before = try XCTUnwrap(seconds(of: picture))
        picture.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.3)).doubleTap()
        let mark = app.descendants(matching: .any)["player.jump"]
        XCTAssertTrue(mark.waitForExistence(timeout: 3), "a double tap at the side says nothing")
        XCTAssertEqual(mark.label, "−10 s", "one double tap is one jump of ten seconds")
        keep("a double tap at the left side")
        _ = try wait(20, "the double tap's ten seconds") { self.seconds(of: picture).flatMap { $0 <= before - 4 ? $0 : nil } }
        XCTAssertFalse(pause.exists, "a double tap brought the bar")

        // Left by the bar's button: the library is back, upright on an iPhone.
        let left = try XCTUnwrap(seconds(of: picture))
        XCTAssertLessThan(left, 58, "the episode was left where it counts as watched: the rest of the test would find the next one")
        try leaveThePlayer(picture)
        if !isAnIPad { _ = try wait(10, "the library to stand upright again") { self.isOnItsSide ? nil : true } }
        keep("the library after an episode was left")

        // What was left is first of what there is to go on watching, and a tap takes it up there.
        XCTAssertTrue(app.staticTexts["Continue watching"].waitForExistence(timeout: 20), "an episode left before its middle is not offered to go on with")
        let again = app.buttons.matching(identifier: "continue.card").matching(NSPredicate(format: "label CONTAINS %@", series)).firstMatch
        XCTAssertTrue(again.waitForExistence(timeout: 10), "the row has no card of the series")
        again.tap()
        XCTAssertTrue(picture.waitForExistence(timeout: 30), "the player did not come again")
        let resumed = try wait(90, "the episode to go on from where it was left") {
            picture.label.contains("S1 · E1") ? self.seconds(of: picture).flatMap { $0 >= left - 12 ? $0 : nil } : nil
        }
        XCTAssertLessThanOrEqual(resumed, left + 12, "the episode was taken up far from where it was left")
        return picture
    }

    /// "Audio" opens the sheet over a play that goes on; the app left
    /// for the home screen pauses the play, and it stands paused when
    /// somebody is back.
    private func theSheetAndTheAppLeft(_ picture: XCUIElement) throws {
        _ = try bringTheBar(over: picture)
        let audio = app.buttons["player.audio"]
        XCTAssertTrue(audio.waitForExistence(timeout: 5), "the bar has no Audio")
        audio.tap()
        let done = app.buttons["player.tracks.done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5), "Audio opened no sheet")
        let sounds = app.buttons.matching(identifier: "player.tracks.audio")
        XCTAssertGreaterThanOrEqual(sounds.count, 1, "the sheet lists no sound")
        XCTAssertEqual(sounds.allElementsBoundByIndex.filter(\.isSelected).count, 1, "not one sound of the sheet is the one that is on")
        keep("the sheet of the sound and the subtitles")
        done.tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: 5), "\"Done\" did not close the sheet")
        XCTAssertFalse(isPaused(picture), "the play was paused under the sheet")

        // The app left for the home screen: back in it, the episode stands paused where it was, its bar up.
        XCUIDevice.shared.press(.home)
        sleep(2)
        app.activate()
        XCTAssertTrue(picture.waitForExistence(timeout: 15), "the play is gone after the app was left and opened again")
        _ = try wait(15, "the episode to stand paused after the app was left") { self.isPaused(picture) ? true : nil }
        let stood = try XCTUnwrap(seconds(of: picture))
        usleep(1_500_000)
        XCTAssertEqual(seconds(of: picture), stood, "an episode paused by leaving the app went on by itself")
        let play = app.buttons["player.playpause"]
        XCTAssertTrue(play.waitForExistence(timeout: 5) && play.label == "Play", "back in the app the bar is not up with Play")
        if !isAnIPad { XCTAssertTrue(isOnItsSide, "back in the app an iPhone's play is no longer on its side") }
        keep("back in the app: paused where it was")
    }

    /// Paused, with the bar up: a tap on the line goes into the credits
    /// the file names, the corner offers the next episode, and it starts
    /// by itself.
    private func theCreditsBringTheNextEpisode(_ picture: XCUIElement) throws {
        let play = app.buttons["player.playpause"]
        let line = app.descendants(matching: .any)["player.line"]
        line.coordinate(withNormalizedOffset: CGVector(dx: 0.86, dy: 0.5)).tap()
        _ = try wait(20, "the jump into the credits") { self.seconds(of: picture).flatMap { (98...112).contains($0) ? $0 : nil } }
        play.tap()
        let next = app.buttons["player.offer.next"]
        XCTAssertTrue(next.waitForExistence(timeout: 20), "the corner does not offer the next episode while the credits play")
        XCTAssertTrue(next.label.hasPrefix("Next episode"), "the offer reads \(next.label)")
        // Beside it, the button that lets the credits play: its own words, of no key.
        let credits = app.buttons["player.offer.credits"]
        if credits.exists {
            XCTAssertTrue(["Watch the credits", "Keep watching"].contains(credits.label), "the button beside the offer reads \(credits.label)")
        }
        keep("an episode's credits, with the next one offered")

        // Nobody taps anything: the next episode starts by itself, from its beginning.
        _ = try wait(60, "the second episode to play by itself") { picture.exists && picture.label.contains("S1 · E2") && (self.seconds(of: picture) ?? 0) >= 1 ? true : nil }
        XCTAssertLessThan(try XCTUnwrap(seconds(of: picture)), 30, "the next episode did not begin at its beginning")
        keep("the next episode, begun by itself")
        try leaveThePlayer(picture)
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

    /// Play on the page's large picture: the player's picture.
    private func playWhatTheLargePictureShows() throws -> XCUIElement {
        let play = app.buttons["hero.play"]
        XCTAssertTrue(play.waitForExistence(timeout: 20), "the large picture has no Play")
        play.tap()
        let picture = app.descendants(matching: .any)["player.picture"]
        XCTAssertTrue(picture.waitForExistence(timeout: 30), "the player did not come")
        return picture
    }

    /// A tap on the picture where the bar is not up: the bar's large button.
    private func bringTheBar(over picture: XCUIElement) throws -> XCUIElement {
        let button = app.buttons["player.playpause"]
        if !button.exists { picture.coordinate(withNormalizedOffset: bare).tap() }
        XCTAssertTrue(button.waitForExistence(timeout: 5), "a tap on the picture did not bring the bar")
        return button
    }

    private func leaveThePlayer(_ picture: XCUIElement) throws {
        _ = try bringTheBar(over: picture)
        app.buttons["player.leave"].tap()
        XCTAssertTrue(picture.waitForNonExistence(timeout: 10), "the bar's way out did not leave the play")
        XCTAssertTrue(app.staticTexts["My collection"].waitForExistence(timeout: 15) || app.buttons["hero.play"].waitForExistence(timeout: 5),
                      "the library did not come back")
    }

    /// Whether the app's window is wider than it is high.
    private var isOnItsSide: Bool {
        let window = app.windows.firstMatch.frame.size
        return window.width > window.height
    }

    /// The picture says what plays and where, and of an episode which
    /// one: "Sherlock Holmes, S1 · E1 · …, Paused, 0:41".
    private func isPaused(_ picture: XCUIElement) -> Bool {
        picture.label.contains(", Paused, ")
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
