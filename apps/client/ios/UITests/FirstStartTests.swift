import XCTest

/// A server that has no owner, made its owner's from the app: its
/// address typed, the page of its word in the code's place, a slip and a
/// wrong word turned away, the server's own word proved, the server's
/// own page over the app with the app's line over it, a password chosen
/// there, and "Done" for the library.
///
/// It is driven against a stage of its own, left at its first start
/// (`StageWithNoOwner`): a server has one. **No picture is kept while the
/// server's word shows**, in the app's field or in the server's page;
/// Xcode's own recording of a test that failed would show it, the word
/// of a stage that ends with the run. iOS's own "Paste" is pressed by
/// nothing here: a spec has nothing on the clipboard that iOS lets it
/// paste without a question.
@MainActor
final class FirstStartTests: XCTestCase {
    private var stage: StageWithNoOwner!
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
        stage = try StageWithNoOwner()
        app = XCUIApplication()
        // Apart, under a name of its own: a device that was never paired.
        app.launchArguments = ["-AppleLanguages", "(en)", "-apart", "spec-first-start"]
    }

    override func tearDown() async throws {
        app?.terminate()
    }

    func testAServerWithNoOwnerIsMadeYoursByItsWordAndAPasswordAtItsOwnPage() throws {
        app.launch()

        // The server is named by its address: it is asked what it is, and then whether it has an owner.
        let address = app.textFields["setup.address"]
        XCTAssertTrue(address.waitForExistence(timeout: 30), "the page that finds a server did not come")
        address.tap()
        address.typeText(stage.server + "\n")
        XCTAssertTrue(app.staticTexts["Make this server yours"].waitForExistence(timeout: 20), "a server with no owner did not get the page of its word")
        XCTAssertFalse(app.staticTexts["pair.code"].exists, "a server with no owner shows a code")
        let field = app.descendants(matching: .any)["first.word"], go = app.buttons["first.continue"]
        XCTAssertTrue(field.exists && go.exists && app.descendants(matching: .any)["first.paste"].exists, "the word's page lacks its field or a button")
        XCTAssertFalse(go.isEnabled, "\"Continue\" can be pressed with no word")
        keep("the page of a server's word")

        // A slip of the hand is caught by the page, and costs no try.
        field.tap()
        field.typeText("ABCD-EFGH")
        XCTAssertFalse(go.isEnabled, "\"Continue\" can be pressed with a part of a word")

        // A whole word that is not the server's: one sentence, and the page stays.
        field.typeText(String(repeating: "A", count: 24))
        XCTAssertTrue(go.isEnabled, "\"Continue\" is dimmed under a whole word")
        go.tap()
        let problem = app.staticTexts["That is not this server's word, or something else answered in its place. Nothing more was sent."]
        XCTAssertTrue(problem.waitForExistence(timeout: 20), "a word that is not the server's was not said to be that")
        keep("a word that is not the server's")

        // The server's own word, in the other's place. No picture from here until the page is another.
        field.tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 40) + stage.word)
        go.tap()

        // The device is paired at once, and the server's page comes over the app, where its owner is made.
        let pages = app.webViews.firstMatch
        XCTAssertTrue(pages.staticTexts["Make this server yours"].waitForExistence(timeout: 30),
                      "the word was not taken, or the page where the owner is made did not come over a connection held to the server's key")
        let line = app.staticTexts["server.pages.line"]
        XCTAssertTrue(line.waitForExistence(timeout: 5), "the app says nothing of a password manager over the page where a password is chosen")
        XCTAssertEqual(line.label, "Your password manager is behind the key over the keyboard.")

        // A password, made up for this run, typed into the server's own page twice.
        let password = UUID().uuidString
        let fields = pages.secureTextFields
        XCTAssertEqual(fields.count, 2, "the server's page has not its two fields for a password")
        for index in 0..<2 {
            fields.element(boundBy: index).tap()
            fields.element(boundBy: index).typeText(password)
        }
        pages.buttons["Make this server mine"].tap()

        // The server has its owner, who is signed in: its overview, and the app's line gone.
        XCTAssertTrue(pages.staticTexts["Make it play"].waitForExistence(timeout: 20), "the word and a password made no owner")
        XCTAssertFalse(line.exists, "the app's line about a password manager stayed over another page")
        keep("the server's overview after its first start")

        // "Done" is the library.
        app.buttons["server.pages.done"].tap()
        XCTAssertTrue(pages.waitForNonExistence(timeout: 5), "\"Done\" did not leave the server's pages")
        // "Home" is a tab of the bar on an iPhone and an entry of the side bar on an iPad.
        let home = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Home")).firstMatch
        XCTAssertTrue(home.waitForExistence(timeout: 10), "the library is not under the pages that were left")
        keep("the library of a server that was just made somebody's")
    }

    /// A picture of the screen, kept with the run's results under a name.
    private func keep(_ name: String) {
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
    }
}
