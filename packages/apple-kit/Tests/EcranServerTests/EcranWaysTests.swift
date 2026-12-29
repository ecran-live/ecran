import CryptoKit
import Domain
@testable import EcranServer
import Foundation
import Networking
import Testing
import TestSupport

/// A paired device asking its server, and what is kept of one.
@Suite struct EcranWaysTests {
    private static let credential = Credential(PairingServer.credential)!
    private let kept = EcranLink(address: try! ServerAddress(typed: "10.0.0.2"), name: "Ecran", key: WireBytes(PairingServer.key)!, credential: credential)
    private let film = Playable.film(titleID: "tt0063350")
    private let asked = "POST https://10.0.0.2:32726/v1/versions"

    private func versions() throws -> String { String(decoding: try Examples.good("versions", "two-versions"), as: UTF8.self) }

    @Test func versionsAreAskedWithTheCredentialInItsHeaderAndTheTitleInTheBody() async throws {
        let http = StubHTTPExchange([asked: [.status(200, try versions())]])
        let rows = try await EcranWays(http: http).streams(on: kept.serverLink).rows(for: film)
        #expect(rows.map(\.id) == [0, 1])
        let sent = try #require(http.sent.first)
        #expect(sent.headers["Authorization"] == "Bearer \(PairingServer.credential)" && sent.headers["Content-Type"] == "application/json")
        #expect(!sent.url.absoluteString.contains("tt0063350"))
        // No row holds what opens the server.
        #expect(rows.allSatisfy { $0.url?.absoluteString.contains(PairingServer.credential) == false })
    }

    /// At home: encrypted, to the key the pairing handed over, and the same
    /// for what plays. A name with a certificate is the system's to look at.
    @Test func atHomeTheServerIsHeldToItsKeyAndElsewhereToItsCertificate() async throws {
        let http = StubHTTPExchange([asked: [.status(200, try versions())]]), key = try #require(WireBytes(PairingServer.key)).bytes
        let rows = try await EcranWays(http: http).streams(on: kept.serverLink).rows(for: film)
        #expect(http.heldTo == [try #require(HeldKey(key))])
        #expect(http.sent.allSatisfy { $0.url.scheme == "https" })
        #expect(rows.allSatisfy { $0.heldTo == key && $0.url?.absoluteString.hasPrefix("https://10.0.0.2:32726/v1/play/") == true })

        let named = EcranLink(address: try ServerAddress(typed: "https://ecran.example.com"), name: nil, key: kept.key, credential: Self.credential)
        let there = StubHTTPExchange(["POST https://ecran.example.com/v1/versions": [.status(200, try versions())]])
        let theirs = try await EcranWays(http: there).streams(on: named.serverLink).rows(for: film)
        #expect(there.heldTo.isEmpty && theirs.count == 2 && theirs.allSatisfy { $0.heldTo == nil })
    }

    /// The server's own pages: at home over TLS and held to the pairing's
    /// key, at a name the system's to judge, and in a store that is the
    /// server's own, whatever its address.
    @Test func theServersPagesAreHeldAsEverythingElseAndKeptApart() throws {
        let ways = EcranWays(http: StubHTTPExchange([:])), key = try #require(WireBytes(PairingServer.key)).bytes
        let atHome = try #require(ways.pages(on: kept.serverLink))
        #expect(atHome.address.absoluteString == "https://10.0.0.2:32726/" && atHome.heldTo == key && atHome.name == "Ecran")

        let named = EcranLink(address: try ServerAddress(typed: "https://ecran.example.com"), name: nil, key: kept.key, credential: Self.credential)
        let there = try #require(ways.pages(on: named.serverLink))
        #expect(there.address.absoluteString == "https://ecran.example.com/" && there.heldTo == nil && there.name == "ecran.example.com")
        // One server, wherever it answers, has one store.
        #expect(there.store == atHome.store)

        // Another server at the same address has another.
        let another = Array(P256.Signing.PrivateKey().publicKey.derRepresentation)
        let other = EcranLink(address: kept.address, name: "Ecran", key: WireBytes(another), credential: Self.credential)
        let theirs = try #require(ways.pages(on: other.serverLink))
        #expect(theirs.address == atHome.address && theirs.store != atHome.store)
        // The store's name is made of the key and is not the key.
        #expect(!key.starts(with: withUnsafeBytes(of: atHome.store.uuid) { Array($0) }))
    }

    /// A device that is paired no longer, a key that is none, and what
    /// this target did not write: each is handed no pages.
    @Test func whatOpensNothingHasNoPages() throws {
        let ways = EcranWays(http: StubHTTPExchange([:]))
        #expect(ways.pages(on: kept.parted.serverLink) == nil)
        let noKey = EcranLink(address: kept.address, name: nil, key: WireBytes([UInt8](repeating: 7, count: 91)), credential: Self.credential)
        #expect(ways.pages(on: noKey.serverLink) == nil)
        #expect(ways.pages(on: ServerLink(host: "10.0.0.2", kept: "{}", isParted: false)) == nil)
        #expect(NoServer().pages(on: kept.serverLink) == nil)
    }

    /// What no server of this contract hands over as its key: nothing is
    /// asked, rather than asked of anybody.
    @Test func aKeyThatIsNoneIsAskedNothingWith() async throws {
        let http = StubHTTPExchange([asked: [.status(200, try versions())]])
        let link = EcranLink(address: kept.address, name: nil, key: WireBytes([UInt8](repeating: 7, count: 91)), credential: Self.credential)
        await #expect(throws: (any Error).self) { try await EcranWays(http: http).streams(on: link.serverLink).rows(for: film) }
        #expect(http.sent.isEmpty)
    }

    /// Under a name the certificate is the system's to look at. One that is
    /// not in order is said as that, and the pairing stands: it is the
    /// operator's to mend, and nothing of the device's.
    @Test func aCertificateThatIsNotInOrderIsSaidAndThePairingStands() async throws {
        let ways = EcranWays(http: StubHTTPExchange([asked: [.failure(.notSecure(host: "ecran.example.com"))]]))
        let told = Recorder<ServerLink>(), parted = Recorder<ServerLink>()
        ways.whenAnotherAnswers { told.add($0) }
        ways.whenParted { from, _ in parted.add(from) }
        await #expect { try await ways.streams(on: kept.serverLink).rows(for: film) } throws: {
            ($0 as? Failure)?.reason == .notSecure(host: "ecran.example.com") && ($0 as? Failure)?.party == .server
        }
        #expect(told.all.isEmpty && parted.all.isEmpty)
    }

    @Test func anotherServerAtTheAddressIsToldAndThePairingStands() async throws {
        let ways = EcranWays(http: StubHTTPExchange([asked: [.failure(.anotherKey)]]))
        let told = Recorder<ServerLink>(), parted = Recorder<ServerLink>()
        ways.whenAnotherAnswers { told.add($0) }
        ways.whenParted { from, _ in parted.add(from) }
        await #expect { try await ways.streams(on: kept.serverLink).rows(for: film) } throws: { ($0 as? Failure)?.reason == .anotherServer }
        #expect(told.all == [kept.serverLink] && parted.all.isEmpty)
    }

    @Test func aDeviceTakenBackIsToldOnceItIsSaidSo() async throws {
        let http = StubHTTPExchange([asked: [.status(401, #"{"error":{"word":"not-paired"}}"#)]])
        let ways = EcranWays(http: http), told = Recorder<[ServerLink]>()
        ways.whenParted { told.add([$0, $1]) }
        await #expect { try await ways.streams(on: kept.serverLink).rows(for: film) } throws: { ($0 as? Failure)?.reason == .notPaired }
        let links = try #require(told.all.first)
        #expect(links[0] == kept.serverLink)
        #expect(links[1].isParted && links[1].host == "10.0.0.2")
        #expect(!links[1].kept.contains(PairingServer.credential))
        #expect(JoinedServer(links[1])?.name == "Ecran")
    }

    /// A page in between that asks for a sign-in of its own, a server in
    /// trouble, one that cannot be reached: the pairing stands.
    @Test(arguments: [StubHTTPExchange.Answer.status(401, "<html>"), .status(401, #"{"error":{"word":"refused"}}"#),
                      .status(503, #"{"error":{"word":"not-paired"}}"#), .failure(.unreachable("no route"))])
    func nothingElseEndsAPairing(answer: StubHTTPExchange.Answer) async throws {
        let ways = EcranWays(http: StubHTTPExchange([asked: [answer]])), told = Recorder<[ServerLink]>()
        ways.whenParted { told.add([$0, $1]) }
        await #expect(throws: Failure.self) { try await ways.streams(on: kept.serverLink).rows(for: film) }
        #expect(told.all.isEmpty)
    }

    @Test func aFailureSaysNothingOfWhereOrWithWhat() async throws {
        let http = StubHTTPExchange([asked: [.status(503, #"{"error":{"word":"unavailable"}}"#)]])
        await #expect { try await EcranWays(http: http).streams(on: kept.serverLink).rows(for: film) } throws: {
            guard let failure = $0 as? Failure else { return false }
            return failure.message.contains("unavailable") && !failure.message.contains("10.0.0.2") && failure.reason == .noneAnsweredIt
        }
        // The word without its status is something else's.
        let other = StubHTTPExchange([asked: [.status(500, #"{"error":{"word":"unavailable"}}"#)]])
        await #expect { try await EcranWays(http: other).streams(on: kept.serverLink).rows(for: film) } throws: { ($0 as? Failure)?.reason == .status(500) }
    }

    /// A guest's two words. Neither ends the pairing: the owner may give
    /// another day, and a question may be asked again.
    @Test(arguments: [(403, "guest-over", Failure.Reason.guestOver), (429, "busy", .askedTooMuch),
                      (500, "guest-over", .status(500)), (503, "busy", .status(503))])
    func whatAGuestIsToldIsReadWithItsStatus(status: Int, word: String, reason: Failure.Reason) async throws {
        let ways = EcranWays(http: StubHTTPExchange([asked: [.status(status, #"{"error":{"word":"\#(word)"}}"#)]])), told = Recorder<[ServerLink]>()
        ways.whenParted { told.add([$0, $1]) }
        await #expect { try await ways.streams(on: kept.serverLink).rows(for: film) } throws: { ($0 as? Failure)?.reason == reason }
        #expect(told.all.isEmpty)
    }

    /// The words of the contract's table for a play, each with its status
    /// and no other; a word that is not a play's, or not known yet, is none.
    @Test func aPlaysWordIsReadWithItsStatus() throws {
        let word = try #require(EcranWays(http: StubHTTPExchange()).playWords)
        let table: [String: (status: Set<Int>, word: PlayWord)] = [
            "refused": ([400, 403], .refused), "ended": ([410], .ended), "guest-over": ([403], .ended), "busy": ([429], .busy),
            "not-yet": ([503], .notYet), "unavailable": ([503], .unavailable)]
        for (name, body) in try Examples.all("failure", "good") {
            for status in [400, 401, 403, 404, 410, 429, 500, 502, 503] {
                #expect(word(status, body) == table[name].flatMap { $0.status.contains(status) ? $0.word : nil }, "\(name), \(status)")
            }
        }
        for body in ["", "<html>503</html>", #"{"error":"not-yet"}"#, #"{"error":{"word":"not-yet"}"#] { #expect(word(503, Data(body.utf8)) == nil) }
    }

    @Test func aVersionSaysWhereItComesFromAndWhetherItIsDubbed() throws {
        let ways = EcranWays(http: StubHTTPExchange())
        let english = try #require(ways.phrases(in: .english)), romanian = try #require(ways.phrases(in: .romanian))
        func row(_ source: String, _ holders: Int?, dubbed: Bool = false) -> StreamRow {
            StreamRow(id: 0, delivery: .ownFile, source: source, resolution: nil, release: "A film", url: nil, sourceCount: holders, dubbed: dubbed)
        }
        #expect(english.delivery(of: row("Library", 1)) == "From the server · Library · 1 source")
        #expect(english.delivery(of: row("Library", 0)) == "From the server · Library")
        #expect(romanian.delivery(of: row("Library", 3)) == "De pe server · Library · 3 surse")
        #expect(romanian.delivery(of: row("Library", 20)) == "De pe server · Library · 20 de surse")
        #expect(romanian.delivery(of: row("Library", 101)) == "De pe server · Library · 101 surse")
        // A file of the collection has no mark: the app's own words stand.
        #expect(english.delivery(of: row("", nil)) == nil && english.sound(of: row("", nil)) == nil)
        #expect(english.sound(of: row("", nil, dubbed: true)) == "Dubbed" && romanian.sound(of: row("", nil, dubbed: true)) == "Dublat")
    }

    @Test func aLinkThatOpensNothingIsAskedOfNobody() async throws {
        let http = StubHTTPExchange()
        for link in [kept.parted.serverLink, ServerLink(host: "server.test", kept: "another way's own")] {
            await #expect(throws: Failure.self) { try await EcranWays(http: http).streams(on: link).rows(for: film) }
        }
        #expect(http.sent.isEmpty)
    }

    @Test func whatIsKeptIsReadBackAndPrintsNothingOfIt() throws {
        let link = kept.serverLink
        #expect(EcranLink(link) == kept && !link.isParted)
        #expect(EcranLink(kept.parted.serverLink) == kept.parted)
        #expect(!"\(link) \(String(reflecting: link)) \(Self.credential) \(String(reflecting: Self.credential))".contains("YS1tYWRl"))
        #expect(EcranLink(kept: link.kept.replacingOccurrences(of: PairingServer.credential, with: "short")) == nil)
    }
}
