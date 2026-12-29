import Domain
import Foundation
import Testing

/// What a server's own pages are held to, where an app shows them.
@Suite struct PagesRuleTests {
    private static let store = UUID(uuidString: "5E1F0000-0000-8000-8000-000000000001")!
    private let atHome = PagesRule(ServerPages(name: "Ecran", address: URL(string: "https://192.0.2.10:32726/")!, heldTo: [1, 2, 3], store: PagesRuleTests.store))
    private let named = PagesRule(ServerPages(name: "Ecran", address: URL(string: "https://ecran.example.com/")!, heldTo: nil, store: PagesRuleTests.store))

    @Test(arguments: ["https://192.0.2.10:32726/", "https://192.0.2.10:32726/devices", "HTTPS://192.0.2.10:32726/collection?folder=a",
                      "https://192.0.2.10:32726/guests/new#top"])
    func thePagesOfTheServerItselfEncryptedAreOpenedHere(address: String) {
        #expect(atHome.way(to: URL(string: address)) == .here)
    }

    /// Plain HTTP is opened nowhere, the server's own least of all: nothing
    /// of the system's refuses it at an address of the home's.
    @Test(arguments: ["http://192.0.2.10:32726/", "http://192.0.2.10:32726/devices", "http://www.example.com/", "about:blank",
                      "file:///etc/hosts", "ecran://title/tt0063350", "javascript:1", "data:text/html,a", "https://", ""])
    func whatIsNotEncryptedOrIsNoPageIsOpenedNowhere(address: String) {
        #expect(atHome.way(to: URL(string: address)) == .nowhere)
        #expect(named.way(to: URL(string: address)) == .nowhere)
    }

    @Test func noAddressIsOpenedNowhere() {
        #expect(atHome.way(to: nil) == .nowhere)
    }

    /// Another host, the same host on another port, and a name that only
    /// begins as the server's: each is somebody else's.
    @Test(arguments: ["https://www.example.com/find?q=a", "https://192.0.2.10/", "https://192.0.2.10:32727/", "https://192.0.2.11:32726/",
                      "https://192.0.2.10.example.com:32726/"])
    func anAddressOfSomebodyElsesIsNoPageOfTheServers(address: String) {
        #expect(atHome.way(to: URL(string: address)) == .outside)
    }

    /// An address that carries a name and a word before its host is taken
    /// for nobody's: it is how one host is made to look like another.
    @Test func anAddressWithSomebodyBeforeItsHostIsOpenedNowhere() {
        #expect(atHome.way(to: URL(string: "https://192.0.2.10:32726@www.example.com/")) == .nowhere)
        #expect(atHome.way(to: URL(string: "https://owner:word@192.0.2.10:32726/")) == .nowhere)
    }

    @Test func aNameWithACertificateHasItsUsualPort() {
        #expect(named.way(to: URL(string: "https://ecran.example.com/devices")) == .here)
        #expect(named.way(to: URL(string: "https://ecran.example.com:443/devices")) == .here)
        #expect(named.way(to: URL(string: "https://ECRAN.example.com/devices")) == .here)
        #expect(named.way(to: URL(string: "https://ecran.example.com:8443/devices")) == .outside)
        #expect(named.way(to: URL(string: "http://ecran.example.com/devices")) == .nowhere)
    }

    @Test func whoAnswersIsTheServerOnlyWhereItShowsTheKeyHeldTo() {
        #expect(atHome.answerer { $0 == [1, 2, 3] } == .theServer)
        #expect(atHome.answerer { _ in false } == .another)
    }

    /// At a name with a certificate no key is held to, and nobody is asked
    /// whether one is shown: the certificate is the system's to judge.
    @Test func whereNoKeyIsHeldToTheSystemJudges() {
        var asked = false
        #expect(named.answerer { _ in asked = true; return true } == .theSystems)
        #expect(!asked)
    }

    @Test func theStoresOfServersThisDeviceIsPairedWithNoLongerAreLeft() {
        let other = UUID(), third = UUID()
        #expect(PagesRule.left(of: [Self.store, other, third], besides: Self.store) == [other, third])
        #expect(PagesRule.left(of: [Self.store, other], besides: nil) == [Self.store, other])
        #expect(PagesRule.left(of: [], besides: Self.store).isEmpty)
    }
}
