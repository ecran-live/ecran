import Domain
@testable import EcranServer
import Foundation
import Networking
import Testing
import TestSupport

/// The profiles an Ecran server keeps, held to the contract's own example
/// files: what the server's tests are held to as well.
@Suite struct EcranProfilesTests {
    private let link = EcranLink(address: try! ServerAddress(typed: "10.0.0.2"), name: "Ecran", key: WireBytes(PairingServer.key)!,
                                 credential: Credential(PairingServer.credential)!)
    private let list = "GET https://10.0.0.2:32726/v1/profiles"

    private func people(_ http: StubHTTPExchange) throws -> any ProfileKeeping {
        try #require(EcranWays(http: http).people(on: link.serverLink))
    }

    private func profiles(_ body: Data) async throws -> [Profile] {
        try await people(StubHTTPExchange([list: [.status(200, String(decoding: body, as: UTF8.self))]])).profiles()
    }

    @Test func everyGoodExampleOfTheProfilesIsRead() async throws {
        #expect(try await profiles(Examples.good("profiles", "nobody-yet")).isEmpty)
        #expect(try await profiles(Examples.good("profiles", "a-home")) == [
            Profile(id: "everyone", name: "Everyone", colour: 0),
            Profile(id: "3F2504E0-4F89-41D3-9A0C-0305E82C3301", name: "Ana", colour: 3, picture: "fox"),
        ])
        for example in try Examples.all("profiles", "good") {
            _ = try await profiles(example.data)
        }
    }

    @Test func everyBadExampleIsNoAnswer() async throws {
        for example in try Examples.all("profiles", "bad") {
            await #expect(throws: Failure.self, "\(example.name)") { try await profiles(example.data) }
        }
        // And a list with a profile that is none is no list.
        for example in try Examples.all("profile", "bad") {
            let body = Data(#"{"profiles":["#.utf8) + example.data + Data("]}".utf8)
            await #expect(throws: Failure.self, "\(example.name)") { try await profiles(body) }
        }
    }

    @Test func aListWithOneProfileTwiceIsNoAnswer() async throws {
        let one = #"{"id":"everyone","name":"Everyone","colour":0}"#
        let other = #"{"id":"everyone","name":"Another","colour":1}"#
        await #expect(throws: Failure.self) { try await profiles(Data(#"{"profiles":[\#(one),\#(other)]}"#.utf8)) }
    }

    @Test func aProfileIsSaidAsTheContractsExamplesSayIt() async throws {
        for example in try Examples.all("profile", "good") {
            let wanted = try #require(try JSONSerialization.jsonObject(with: example.data) as? NSDictionary)
            let read = try await profiles(Data(#"{"profiles":["#.utf8) + example.data + Data("]}".utf8))
            let profile = try #require(read.first)
            let at = "PUT https://10.0.0.2:32726/v1/profiles/\(profile.id)"
            let http = StubHTTPExchange([at: [.status(204)]])
            try await people(http).keep(profile)
            let sent = try #require(http.sent.first)
            #expect(sent.line == at && sent.headers["Content-Type"] == "application/json", "\(example.name)")
            #expect(sent.headers["Authorization"] == "Bearer \(PairingServer.credential)")
            #expect(sent.json as NSDictionary == wanted, "\(example.name)")
        }
    }

    @Test func aProfileIsTakenOutAtItsAddress() async throws {
        let at = "DELETE https://10.0.0.2:32726/v1/profiles/everyone"
        let http = StubHTTPExchange([at: [.status(204)]])
        try await people(http).remove("everyone")
        #expect(http.sent.map(\.line) == [at] && http.sent.first?.body == nil)
    }

    @Test func whatIsNoIdOfTheContractsIsInNoAddress() async throws {
        let http = StubHTTPExchange()
        await #expect(throws: Failure.self) { try await people(http).keep(Profile(id: "../device", name: "Ana", colour: 0)) }
        try await people(http).remove("../device")
        #expect(http.sent.isEmpty)
    }

    @Test func theServersWordsForAProfileItDoesNotKeep() async throws {
        let at = "PUT https://10.0.0.2:32726/v1/profiles/everyone"
        func kept(_ status: Int, _ word: String) async throws {
            try await people(StubHTTPExchange([at: [.status(status, #"{"error":{"word":"\#(word)"}}"#)]])).keep(.everyone)
        }
        await #expect(throws: ProfileRefusal.taken) { try await kept(409, "taken") }
        await #expect(throws: ProfileRefusal.full) { try await kept(409, "full") }
        await #expect(throws: Failure.self) { try await kept(429, "busy") }
        await #expect(throws: Failure.self) { try await kept(400, "refused") }
        await #expect(throws: Failure.self) { try await kept(403, "guest-over") }
    }

    @Test func aServerIsToldFromAnotherByItsKeyAndNothingThatOpensIt() throws {
        let name = try people(StubHTTPExchange()).server
        #expect(name.count == 24 && name.allSatisfy(\.isHexDigit))
        #expect(name == EcranProfiles.name(ofKey: link.key.bytes))
        #expect(name != EcranProfiles.name(ofKey: link.key.bytes.reversed()))
        #expect(!link.serverLink.kept.isEmpty && !PairingServer.credential.contains(name))
    }

    @Test func aDeviceIsToldWhetherItIsAGuests() async throws {
        let at = "GET https://10.0.0.2:32726/v1/device"
        func guests(_ example: String) async throws -> Bool {
            let body = String(decoding: try Examples.good("device", example), as: UTF8.self)
            return try await people(StubHTTPExchange([at: [.status(200, body)]])).ofAGuest()
        }
        #expect(try await guests("a-guests"))
        #expect(try await !guests("a-television"))
        #expect(try await !guests("a-name-alone"))
        await #expect(throws: Failure.self) {
            _ = try await people(StubHTTPExchange([at: [.status(200, #"{"name":"The television","since":"2030-01-01T12:00:00Z","guest":"yes"}"#)]])).ofAGuest()
        }
    }

    @Test func aLinkThatOpensNothingAsksNobody() {
        #expect(EcranWays(http: StubHTTPExchange()).people(on: link.parted.serverLink) == nil)
    }
}
