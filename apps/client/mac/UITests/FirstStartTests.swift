import XCTest

/// A server that has no owner, made its owner's from the app: its
/// address typed, the page of its word in the code's place, a slip and a
/// wrong word turned away, the server's own word proved, the server's
/// own page in the window of its pages with the app's line over it, a
/// password chosen there, and "Done" for the library.
///
/// It is driven against a stage of its own, left at its first start
/// (`StageWithNoOwner`): a server has one. **No picture is kept while the
/// server's word shows**, in the app's field or in the server's page;
/// Xcode's own recording of a test that failed would show it, the word
/// of a stage that ends with the run.
@MainActor
final class FirstStartTests: XCTestCase {
    private var stage: StageWithNoOwner!
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
        stage = try StageWithNoOwner()
        let named = ProcessInfo.processInfo.environment["ECRAN_APP"].flatMap { $0.isEmpty ? nil : URL(fileURLWithPath: $0) }
        app = named.map { XCUIApplication(url: $0) } ?? XCUIApplication()
        // Apart, under a name of its own: a Mac that was never paired.
        app.launchArguments = ["-AppleLanguages", "(en)", "-apart", "spec-first-start", "-ApplePersistenceIgnoreState", "YES"]
    }

    override func tearDown() async throws {
        app?.terminate()
    }

    func testAServerWithNoOwnerIsMadeYoursByItsWordAndAPasswordAtItsOwnPage() throws {
        app.launch()

        // The server is named by its address: it is asked what it is, and then whether it has an owner.
        let address = app.textFields["setup.address"]
        XCTAssertTrue(address.waitForExistence(timeout: 20), "the page that finds a server did not come")
        address.click()
        address.typeText(stage.server + "\n")
        XCTAssertTrue(app.staticTexts["Make this server yours"].waitForExistence(timeout: 20), "a server with no owner did not get the page of its word")
        XCTAssertFalse(app.staticTexts["pair.code"].exists, "a server with no owner shows a code")
        let field = app.textFields["first.word"], go = app.buttons["first.continue"]
        XCTAssertTrue(field.exists && go.exists && app.buttons["first.paste"].exists, "the word's page lacks its field or a button")
        XCTAssertFalse(go.isEnabled, "\"Continue\" can be pressed with no word")
        keep("the page of a server's word")

        // A slip of the hand is caught by the page, and costs no try.
        field.click()
        field.typeText("ABCD-EFGH")
        XCTAssertFalse(go.isEnabled, "\"Continue\" can be pressed with a part of a word")

        // A whole word that is not the server's: one sentence, and the page stays.
        field.typeKey("a", modifierFlags: .command)
        field.typeText(String(repeating: "A", count: 32))
        XCTAssertTrue(go.isEnabled, "\"Continue\" is dimmed under a whole word")
        go.click()
        let problem = app.staticTexts["That is not this server's word, or something else answered in its place. Nothing more was sent."]
        XCTAssertTrue(problem.waitForExistence(timeout: 20), "a word that is not the server's was not said to be that")
        keep("a word that is not the server's")

        // The server's own word. No picture from here until the page is another.
        field.click()
        field.typeKey("a", modifierFlags: .command)
        field.typeText(stage.word)
        go.click()

        // This Mac is paired at once, and the window of the server's pages opens where its owner is made.
        let pages = app.windows.containing(.any, identifier: "server.pages.web").firstMatch
        XCTAssertTrue(pages.waitForExistence(timeout: 20), "the word was not taken, or the window of the server's pages did not open")
        XCTAssertTrue(pages.webViews.staticTexts["Make this server yours"].waitForExistence(timeout: 20),
                      "the page where the owner is made did not come over a connection held to the server's key")
        let line = pages.staticTexts["server.pages.line"]
        XCTAssertTrue(line.waitForExistence(timeout: 5), "the app says nothing of a password manager over the page where a password is chosen")
        XCTAssertEqual(words(of: line), "Make a password in your password manager and paste it into both fields. Nothing offers one in this window.")
        XCTAssertEqual(words(of: pages.webViews.textFields.firstMatch).filter { $0 != "-" }, stage.word.filter { $0 != "-" },
                       "the word did not come with the page, into its field")
        XCTAssertTrue(app.staticTexts["Home"].exists, "the library did not open under the server's page: what was paired was not kept at once")

        // A password, made up for this run, typed into the server's own page twice.
        let password = UUID().uuidString
        let fields = pages.webViews.secureTextFields
        XCTAssertEqual(fields.count, 2, "the server's page has not its two fields for a password")
        for index in 0..<2 {
            fields.element(boundBy: index).click()
            fields.element(boundBy: index).typeText(password)
        }
        pages.webViews.buttons["Make this server mine"].click()

        // The server has its owner, who is signed in: its overview, and the app's line gone.
        XCTAssertTrue(pages.webViews.staticTexts["Make it play"].waitForExistence(timeout: 20), "the word and a password made no owner")
        XCTAssertFalse(line.exists, "the app's line about a password manager stayed over another page")
        keep("the server's overview after its first start", of: pages)

        // "Done" is the library.
        pages.buttons["server.pages.done"].click()
        XCTAssertTrue(pages.waitForNonExistence(timeout: 5), "\"Done\" did not close the window of the server's pages")
        XCTAssertTrue(app.staticTexts["Home"].exists, "the library is not under the window that was closed")
        keep("the library of a server that was just made somebody's")
    }

    /// A picture of a window, kept with the run's results; `of`: the
    /// window, where it is not the app's first.
    private func keep(_ name: String, of other: XCUIElement? = nil) {
        let window = other ?? app.windows.firstMatch
        guard window.exists else { return }
        let picture = XCTAttachment(screenshot: window.screenshot())
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
    }

    /// What a line of words, or a field, says: its value where it has one, else its name.
    private func words(of element: XCUIElement) -> String {
        (element.value as? String).flatMap { $0.isEmpty ? nil : $0 } ?? element.label
    }
}
