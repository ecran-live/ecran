import Domain
@testable import EcranServer
import Foundation
import Networking
import Testing
import TestSupport

/// The server's rows for the home page.
@Suite struct EcranRowsTests {
    private let link = EcranLink(address: try! ServerAddress(typed: "10.0.0.2"), name: "Ecran", key: WireBytes(PairingServer.key)!,
                                 credential: Credential(PairingServer.credential)!)
    private let asked = "GET https://10.0.0.2:32726/v1/rows"

    private func rows(_ body: String) async throws -> ServerRows {
        try await #require(EcranWays(http: StubHTTPExchange([asked: [.status(200, body)]])).rows(on: link.serverLink)).rows()
    }

    @Test func aRowNamesItsTitlesAndWhatTheServerSaysOfThem() async throws {
        let body = #"""
        {"rows":[{"id":"collection/new","name":"My collection","titles":[{"kind":"movie","ids":{"imdb":"tt0063350"},"name":"Night of the Living Dead","year":1968}]},
         {"id":"library/out-of-copyright","name":"Out of copyright","titles":[{"kind":"movie","ids":{"imdb":"tt0013442"},"here":false},
          {"kind":"series","ids":{"imdb":"tt0108778"},"here":true},{"kind":"movie","ids":{"imdb":"tt0013442"},"name":"Twice"}]},
         {"id":"collection/new","name":"Twice","titles":[]}],"partial":true}
        """#
        let answer = try await rows(body)
        #expect(answer == ServerRows([
            ServerRow(id: "collection/new", name: "My collection",
                      titles: [Title(id: "tt0063350", kind: .film, name: "Night of the Living Dead", year: "1968")], isTheCollection: true),
            ServerRow(id: "library/out-of-copyright", name: "Out of copyright",
                      titles: [Title(id: "tt0013442", kind: .film, name: ""), Title(id: "tt0108778", kind: .series, name: "")], notHere: ["tt0013442"]),
        ], isPartial: true))
    }

    /// The collection's name is its own: no plugin's row passes for it.
    @Test func onlyTheServersOwnRowIsTheCollection() async throws {
        let answer = try await rows(#"{"rows":[{"id":"media/new","name":"My collection","titles":[]},{"id":"collections/new","name":"a","titles":[]}],"partial":false}"#)
        #expect(answer.rows.allSatisfy { !$0.isTheCollection })
    }

    @Test(arguments: ["media", "media/", "/new", "media/new/more", "Media/new", "m/new", "9media/new", "media/-new", "media/n w", "media/\(String(repeating: "a", count: 33))"])
    func aRowsIdIsAsTheContractSays(id: String) async {
        await #expect(throws: Failure.self) { try await rows(#"{"rows":[{"id":"\#(id)","name":"a","titles":[]}],"partial":false}"#) }
    }

    @Test func aRowOfMoreTitlesThanARowHoldsIsNone() async throws {
        func row(of count: Int) -> String {
            let titles = (0..<count).map { #"{"kind":"movie","ids":{"imdb":"tt\#(1_000_000 + $0)"}}"# }.joined(separator: ",")
            return #"{"rows":[{"id":"media/new","name":"a","titles":[\#(titles)]}],"partial":false}"#
        }
        #expect(try await rows(row(of: 100)).rows.first?.titles.count == 100)
        await #expect(throws: Failure.self) { try await rows(row(of: 101)) }
    }

    @Test func theAskingFindsOutThatTheDeviceWasTakenBack() async throws {
        let ways = EcranWays(http: StubHTTPExchange([asked: [.status(401, #"{"error":{"word":"not-paired"}}"#)]])), parted = Recorder<ServerLink>()
        ways.whenParted { parted.add($1) }
        let source = try #require(ways.rows(on: link.serverLink))
        await #expect { try await source.rows() } throws: { ($0 as? Failure)?.reason == .notPaired }
        #expect(parted.all.count == 1)
        // What opens nothing is asked of nobody.
        #expect(ways.rows(on: link.parted.serverLink) == nil)
    }
}
