import Domain
import Foundation
import Phrasebook
@testable import Presentation
import Security
import Testing
import TestSupport

/// The page that shows a server's own pages: what it lets through.
@MainActor
@Suite struct ServerPagesModelTests {
    private static let pages = ServerPages(name: "Ecran", address: URL(string: "https://192.0.2.10:32726/")!, heldTo: [1, 2, 3],
                                           store: UUID(uuidString: "5E1F0000-0000-8000-8000-000000000001")!)

    /// What a server shows, as the system hands it over.
    private static func shown() throws -> SecTrust {
        let made = try ShownCertificate()
        let text = try String(contentsOf: made.file, encoding: .utf8)
        let inside = try #require(text.components(separatedBy: "-----END CERTIFICATE-----").first?
            .components(separatedBy: "-----BEGIN CERTIFICATE-----").last)
        let bytes = try #require(Data(base64Encoded: inside, options: .ignoreUnknownCharacters))
        let certificate = try #require(SecCertificateCreateWithData(nil, bytes as CFData))
        var trust: SecTrust?
        #expect(SecTrustCreateWithCertificates(certificate, SecPolicyCreateBasicX509(), &trust) == errSecSuccess)
        return try #require(trust)
    }

    private final class Told {
        var another = 0
        var outside: [URL] = []
    }

    private func model(_ pages: ServerPages = pages, shows: Bool, told: Told, log: RecordingLog = RecordingLog(),
                       phrases: Phrasebook = .english) -> ServerPagesModel {
        ServerPagesModel(pages: pages, phrases: phrases.settings, log: log, shows: { key, _ in shows && key == [1, 2, 3] },
                         anotherAnswers: { told.another += 1 }, openOutside: { told.outside.append($0) })
    }

    @Test func whoShowsTheKeyIsTakenAndNobodyIsTold() throws {
        let told = Told(), model = model(shows: true, told: told)
        #expect(model.judge(try Self.shown()) == .theServer)
        #expect(told.another == 0)
        model.came()
        #expect(model.state == .shown)
    }

    /// Another server at the address: it is refused, the app is told once
    /// however many connections were tried, and the failure that follows
    /// says nothing in the pages' place, since the app's own page says it.
    @Test func whoShowsAnotherKeyIsRefusedAndTheAppIsToldOnce() throws {
        let told = Told(), log = RecordingLog(), model = model(shows: false, told: told, log: log)
        let shown = try Self.shown()
        #expect(model.judge(shown) == .another)
        #expect(model.judge(shown) == .another)
        #expect(told.another == 1)
        model.failed(givenUp: true)
        model.failed(givenUp: false)
        #expect(model.state == .opening)
        #expect(log.lines.contains("server pages: another server answers at the address; nothing was sent to it"))
        // Asked for again, another that answers is told again.
        model.again()
        #expect(model.asked == 1)
        #expect(model.judge(shown) == .another)
        #expect(told.another == 2)
    }

    @Test func atANameTheSystemJudgesAndNobodyIsAskedForAKey() throws {
        let told = Told()
        let named = ServerPages(name: "Ecran", address: URL(string: "https://ecran.example.com/")!, heldTo: nil, store: Self.pages.store)
        #expect(model(named, shows: false, told: told).judge(try Self.shown()) == .theSystems)
        #expect(told.another == 0)
    }

    @Test func thePagesOfTheServerAreOpenedHereAndPlainHTTPNowhere() {
        let told = Told(), model = model(shows: true, told: told)
        #expect(model.opensHere(URL(string: "https://192.0.2.10:32726/devices"), pressed: true))
        #expect(model.opensHere(URL(string: "https://192.0.2.10:32726/"), pressed: false))
        #expect(!model.opensHere(URL(string: "http://192.0.2.10:32726/devices"), pressed: true))
        #expect(!model.opensHere(nil, pressed: true))
        #expect(told.outside.isEmpty)
    }

    /// A link that leads elsewhere goes to the system's browser when
    /// somebody pressed it, and nowhere when a page asked by itself.
    @Test func aLinkThatLeadsElsewhereIsHandedOnOnlyWhenItWasPressed() {
        let told = Told(), model = model(shows: true, told: told)
        let elsewhere = URL(string: "https://www.example.com/find?q=a")!
        #expect(!model.opensHere(elsewhere, pressed: false))
        #expect(told.outside.isEmpty)
        #expect(!model.opensHere(elsewhere, pressed: true))
        #expect(told.outside == [elsewhere])
    }

    @Test func aPageThatDidNotComeIsSaidAndAskedForAgain() {
        let told = Told(), model = model(shows: true, told: told)
        model.failed(givenUp: false)
        #expect(model.state == .failed("The server does not answer."))
        model.again()
        #expect(model.state == .opening && model.asked == 1)
        model.came()
        #expect(model.state == .shown)
        model.reload()
        #expect(model.state == .shown && model.reloads == 1 && model.asked == 1)
    }

    /// What the system calls a failure and is none: an asking the app
    /// ended itself, and an address that was turned away, under which the
    /// page that shows stays.
    @Test func anAskingThatWasEndedOrTurnedAwayIsNoFailure() {
        let told = Told(), model = model(shows: true, told: told)
        model.came()
        model.failed(givenUp: true)
        #expect(model.state == .shown)
        _ = model.opensHere(URL(string: "https://www.example.com/"), pressed: true)
        model.failed(givenUp: false)
        #expect(model.state == .shown)
        // The next one that fails is a failure again.
        model.failed(givenUp: false)
        #expect(model.state == .failed("The server does not answer."))
    }

    /// The system does not always say that an address was turned away: a
    /// page of the server's asked for after one, that does not come, is
    /// said as any other.
    @Test func aPageAskedForAfterAnAddressWasTurnedAwayFailsAsItsOwn() {
        let told = Told(), model = model(shows: true, told: told)
        model.came()
        _ = model.opensHere(URL(string: "https://www.example.com/"), pressed: true)
        #expect(model.opensHere(URL(string: "https://192.0.2.10:32726/devices"), pressed: true))
        model.failed(givenUp: false)
        #expect(model.state == .failed("The server does not answer."))
    }

    @Test func itSaysItInRomanianToo() {
        let model = model(shows: true, told: Told(), phrases: .romanian)
        model.failed(givenUp: false)
        #expect(model.state == .failed("Serverul nu răspunde."))
    }

    /// The log says that the pages were opened, and never where.
    @Test func theLogNamesNoAddress() {
        let log = RecordingLog(), model = model(shows: true, told: Told(), log: log)
        _ = model.opensHere(URL(string: "https://www.example.com/find?q=a"), pressed: true)
        _ = model.opensHere(URL(string: "http://192.0.2.10:32726/"), pressed: true)
        model.came()
        model.failed(givenUp: false)
        #expect(log.lines.count == 4)
        #expect(log.lines.allSatisfy { !$0.contains("192.0.2.10") && !$0.contains("example.com") })
    }
}
