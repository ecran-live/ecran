import XCTest

/// The pages of an Apple TV that has no server yet, with no server there:
/// the one that finds one, and the one with the code. A pairing made is
/// the package's tests' (`EcranPairingTests`), against a server's side.
@MainActor
final class JoiningTests: XCTestCase {
    private let app = XCUIApplication()

    private func launch(_ arguments: [String]) {
        continueAfterFailure = false
        app.launchArguments = ["-forgetServer", "1"] + arguments
        app.launch()
    }

    func testTheFirstPageTakesAnAddressAndLeadsNowhereElse() {
        launch(["-appLanguage", "en"])
        XCTAssertTrue(app.staticTexts["Connect to your server"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.textFields["setup.address"].exists)
        XCTAssertFalse(app.tabBars.firstMatch.exists, "no tab leads anywhere")
    }

    func testItSpeaksRomanianToo() {
        launch(["-appLanguage", "ro"])
        XCTAssertTrue(app.staticTexts["Conectează-te la serverul tău"].waitForExistence(timeout: 10))
    }

    /// Port 9 of this machine, where nothing answers: the code is there all
    /// the same, the page says who is silent, and its button leads back.
    func testTheCodeIsShownWhileTheServerIsSilentAndThePageCanBeLeft() {
        launch(["-appLanguage", "en", "-pairWith", "127.0.0.1:9"])
        let code = app.staticTexts["pair.code"]
        XCTAssertTrue(code.waitForExistence(timeout: 10))
        XCTAssertNotNil(code.label.range(of: "^[0-9]{4} [0-9]{4}$", options: .regularExpression), "eight digits, in two groups")
        // At an address of the home's: the ways to the server's pages as
        // words, the server's own machine at the port, and no address of
        // the home's for a phone or a camera.
        XCTAssertFalse(app.staticTexts["On a phone or computer, open"].exists, "the page sends a browser to an address of the home's")
        XCTAssertTrue(app.staticTexts["pair.in-ecran"].label.contains("Manage this server…"), "the page does not name the way through an Ecran that is paired")
        XCTAssertEqual(app.staticTexts["pair.address"].label, "http://localhost:9")
        XCTAssertTrue(app.staticTexts["127.0.0.1:9 is not answering. This page keeps asking."].waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons["Choose another server"].hasFocus)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(app.staticTexts["Connect to your server"].waitForExistence(timeout: 5))
    }
}
