import Domain
@testable import EcranServer
import Foundation
import Testing

/// The contract's kinds as this app reads them, held to the contract's own
/// examples: every good one is read, every bad one refused.
@Suite struct WireTests {
    private func holds<Kind: Decodable>(_ kind: String, _ type: Kind.Type) throws {
        let good = try Examples.all(kind, "good"), bad = try Examples.all(kind, "bad")
        #expect(!good.isEmpty && !bad.isEmpty, "\(kind) has no examples")
        for example in good {
            #expect(throws: Never.self, "\(kind)/good/\(example.name)") { try JSONDecoder().decode(type, from: example.data) }
        }
        for example in bad {
            #expect(throws: (any Error).self, "\(kind)/bad/\(example.name)") { try JSONDecoder().decode(type, from: example.data) }
        }
    }

    @Test func everyAnswersExamplesAreReadOrRefused() throws {
        try holds("server", ServerInfo.self)
        try holds("failure", FailureWord.self)
        try holds("pairing-answer", PairingAnswer.self)
        try holds("pairing-done", PairingDone.self)
        try holds("handover", Handover.self)
        try holds("versions", VersionsAnswer.self)
        try holds("skip", SkipAnswer.self)
        try holds("rows", RowsAnswer.self)
    }

    /// As the JSON it is, whatever order its members are in.
    private func json(_ data: Data) throws -> NSDictionary { try #require(try JSONSerialization.jsonObject(with: data) as? NSDictionary) }

    private func bytes(of member: String, in json: NSDictionary) throws -> WireBytes {
        let text = try #require(json[member] as? String)
        return try #require(WireBytes(text))
    }

    @Test func whatIsSentIsTheContractsOwnExampleOfIt() throws {
        let ask = try json(Examples.good("pairing-ask", "a-device-asks"))
        let session = try bytes(of: "session", in: ask)
        let message = try bytes(of: "message", in: ask)
        #expect(try json(JSONEncoder().encode(PairingAskSent(session: session, message: message))) == ask)

        let shown = try json(Examples.good("pairing-proof", "a-device-proves"))
        let proof = try bytes(of: "proof", in: shown)
        let sealed = try bytes(of: "sealed", in: shown)
        #expect(try json(JSONEncoder().encode(PairingProofSent(session: session, proof: proof, sealed: sealed))) == shown)

        #expect(try json(JSONEncoder().encode(Introduction(name: "The television"))) == json(Examples.good("introduction", "a-television")))

        let reference = try json(Examples.all("reference", "good")[0].data)
        #expect(try json(JSONEncoder().encode(ReferenceSent(play: #require(reference["play"] as? String)))) == reference)

        let asked: [(String, Playable)] = [("a-film", .film(titleID: "tt0063350")), ("an-episode", .episode(seriesID: "tt0108778", season: 10, number: 1)),
                                           ("a-special", .episode(seriesID: "tt0108778", season: 0, number: 2))]
        for (name, playable) in asked {
            let question = try #require(VersionsAsk(playable))
            #expect(try json(JSONEncoder().encode(question)) == json(Examples.good("versions-ask", name)))
        }
    }

    @Test(arguments: [Playable.film(titleID: "0063350"), .film(titleID: "tt123"), .film(titleID: "tt12345678901"), .film(titleID: "kitsu:1"),
                      .episode(seriesID: "tt0108778", season: 10, number: 0), .episode(seriesID: "tt0108778", season: -1, number: 1)])
    func whatTheContractHasNoQuestionForIsNotAsked(playable: Playable) {
        #expect(VersionsAsk(playable) == nil)
    }

    @Test func aMemberThatIsNotKnownIsPassedOver() throws {
        let grown = Data(#"{"product":"ecran","version":"2","contract":["v1","v9"],"colour":"violet"}"#.utf8)
        #expect(try JSONDecoder().decode(ServerInfo.self, from: grown).speaksOurs)
        let newer = Data(#"{"product":"ecran","version":"2","contract":["v2"]}"#.utf8)
        #expect(try !JSONDecoder().decode(ServerInfo.self, from: newer).speaksOurs)
    }

    @Test func bytesHaveOneWayToBeWritten() {
        #expect(WireBytes("_-8")?.bytes == [0xff, 0xef])
        #expect(WireBytes([0xff, 0xef]).text == "_-8")
        // Padding, the other alphabet, a space, and an end whose last bits
        // belong to no byte.
        for other in ["_-8=", "/+8", "_- 8", "_-9", "A", ""] { #expect(WireBytes(other) == nil, "\(other)") }
    }

    @Test func aMessageAndAProofAreAsLongAsTheyAreAndNoOther() {
        func answer(_ message: Int, _ proof: Int) -> PairingAnswer? {
            let said = ["state": "answered", "message": WireBytes([UInt8](repeating: 1, count: message)).text,
                        "proof": WireBytes([UInt8](repeating: 1, count: proof)).text]
            return try? JSONDecoder().decode(PairingAnswer.self, from: JSONEncoder().encode(said))
        }
        #expect(answer(32, 64) != nil)
        #expect(answer(31, 64) == nil && answer(33, 64) == nil && answer(32, 63) == nil && answer(32, 65) == nil)
    }

    @Test func aCredentialIsAnIdAndASecret() {
        let id = String(repeating: "a", count: 22), secret = String(repeating: "b", count: 43)
        #expect(Credential("\(id).\(secret)")?.header == "Bearer \(id).\(secret)")
        for other in [id, "\(id).", "\(id).\(secret.dropLast())", "\(id.dropLast()).\(secret)", "\(id).\(secret).\(secret)",
                      "\(id).\(secret.dropLast())\n", "\(id).\(secret.dropLast())="] {
            #expect(Credential(other) == nil, "\(other.debugDescription)")
        }
    }

    @Test func whateverTheDeviceIsCalledTheServerTakesItsName() {
        #expect(Introduction(name: "  Apple\nTV\u{202E} ").name == "AppleTV")
        #expect(Introduction(name: "\n").name == "Apple TV")
        #expect(Introduction(name: String(repeating: "n", count: 90)).name.count == 64)
    }

    @Test func aVersionBecomesARowThatPlaysFromItsReference() throws {
        let answer = try JSONDecoder().decode(VersionsAnswer.self, from: Examples.good("versions", "two-versions"))
        let address = try ServerAddress(typed: "10.0.0.2")
        let rows = answer.versions.enumerated().map { $1.row(at: $0, on: address, heldTo: nil) }
        #expect(rows.map(\.resolution) == ["2160p", "1080p"])
        #expect(rows.map(\.fileBytes) == [21_474_836_480, 4_294_967_296])
        #expect(rows.map(\.sourceCount) == [3, 0])
        #expect(rows.map(\.dubbed) == [false, true])
        #expect(rows[0].release == "Night of the Living Dead 2160p" && rows[0].source == "Library" && rows[0].isOffered)
        #expect(rows[0].url?.absoluteString == "http://10.0.0.2:32726/v1/play/\(answer.versions[0].play)")
    }
}
