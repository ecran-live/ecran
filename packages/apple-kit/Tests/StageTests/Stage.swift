import Domain
@testable import EcranServer
import Foundation
import Networking
import TestSupport

/// A real server to hold the kit's ways against: the repository's own
/// stage (`apps/server/core/cmd/ecran-stage`), which is the server itself and
/// the stand-in plugin on this machine alone, its owner made, with a
/// control that types a pairing's code as the owner would at the
/// server's page.
///
/// **Whoever runs these tests starts it, and says where it is** in two
/// variables of the environment (`apps/client/mac/UITests/kit.sh` does both).
/// Without them there is no stage and the suite is not run: `swift test`
/// by itself starts nothing and asks nobody. A third variable says that
/// the stage's server was given no key for its catalogue
/// (`ECRAN_STAGE_KEYLESS`): the tests of such a server are run against
/// it, and no others. A fourth, that the stage was left at its first
/// start (`ECRAN_STAGE_NO_OWNER`), with its word in a fifth
/// (`ECRAN_STAGE_WORD`): the first start from an app is run against it.
struct Stage: Sendable {
    /// Where the server listens, as an app is pointed at it: `127.0.0.1:50123`.
    let server: String
    private let control: String

    /// The stage this run was told of; nil where it was told of none.
    static let here: Stage? = {
        let environment = ProcessInfo.processInfo.environment
        guard let server = environment["ECRAN_STAGE_SERVER"], let control = environment["ECRAN_STAGE_CONTROL"],
              !server.isEmpty, !control.isEmpty else { return nil }
        return Stage(server: server, control: control)
    }()

    /// The same stage, where its server has no catalogue: it was built
    /// without the stand-in, so nobody gave it a key.
    static let keyless: Stage? = ProcessInfo.processInfo.environment["ECRAN_STAGE_KEYLESS"] == "1" ? here : nil

    /// The same stage, where its server was left at its first start: it
    /// has no owner, and nothing of an owner's doing is there.
    static let withNoOwner: Stage? = ProcessInfo.processInfo.environment["ECRAN_STAGE_NO_OWNER"] == "1" ? here : nil

    /// The word such a server said as it started, as the stage handed it
    /// on: made up for that start, and said nowhere.
    static let word: String? = ProcessInfo.processInfo.environment["ECRAN_STAGE_WORD"]

    /// The stage whose server has its owner and a catalogue: the stand-in's.
    static let withACatalogue: Stage? = keyless == nil && withNoOwner == nil ? here : nil

    /// A device paired with the stage: a code made here and typed by the
    /// stage as the server's owner.
    func join(http: any HTTPExchange, as device: String) async throws -> ServerLink {
        let address = try ServerAddress(typed: server)
        let pairing = EcranPairing(http: http, device: device, log: RecordingLog())
        try await pairing.look(at: address)
        var typed: Set<String> = []
        for await step in pairing.pair(at: address, named: "Ecran on a stage") {
            switch step {
            case .code(let digits, _):
                guard typed.insert(digits).inserted else { continue }
                let status = try await type(code: digits)
                guard status == 303 else { throw Unpaired.codeNotTaken(status: status) }
            case .answering:
                continue
            case .joined(let link):
                return link
            }
        }
        throw Unpaired.endedWithNoLink
    }

    enum Unpaired: Error {
        case codeNotTaken(status: Int)
        case endedWithNoLink
    }

    /// The owner types the code a device shows, at the server's own page:
    /// the server's status, 303 where it took the code.
    func type(code: String) async throws -> Int {
        let digits = code.filter(\.isNumber)
        guard let url = URL(string: "http://\(control)/pair?code=\(digits)") else { return 0 }
        let (answer, _) = try await URLSession.shared.data(from: url)
        return Int(String(decoding: answer, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
    }

    /// The owner opens the page that names who is kept: the page, as the
    /// server drew it.
    func people() async throws -> String {
        guard let url = URL(string: "http://\(control)/people") else { return "" }
        let (answer, _) = try await URLSession.shared.data(from: url)
        return String(decoding: answer, as: UTF8.self)
    }
}
