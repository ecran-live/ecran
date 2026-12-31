import Domain
import Foundation
import Observation
import Phrasebook

/// The page that shows a code, until somebody typed it at the server's own
/// page. Nothing is typed here, and the page says where it is typed
/// (`CodePlace`): a view draws what that says and decides nothing.
@MainActor
@Observable
public final class PairModel {
    /// "1234 5678", as it is read out; nil for the moment before there is one.
    public private(set) var code: String?
    /// What the page says under the code.
    public private(set) var status: String
    /// The server is there and waited for: the page shows that it waits.
    public private(set) var isAnswering = true

    /// Where the code is typed: the server's page at a name with a
    /// certificate; at an address of the home's, the ways to the server's
    /// pages that are open.
    public let place: CodePlace

    private let server: FindServerModel.Chosen
    private let pairing: any ServerPairing
    private let log: any EventLog
    private let phrases: Phrasebook
    private var afterAnother = false

    /// `own`: this machine's own addresses, handed on a device a server
    /// can run on, where a browser on it may be the one on the server's
    /// own machine.
    public init(server: FindServerModel.Chosen, pairing: any ServerPairing, own: (any OwnAddresses)? = nil, log: any EventLog,
                phrases: Phrasebook = .english) {
        self.server = server
        self.pairing = pairing
        self.log = log
        self.phrases = phrases
        place = CodePlace(of: server.address, own: own)
        status = phrases.setup.waitingForTheCode
    }

    /// For as long as the page shows. The server, once it is joined; nil
    /// where the page was left before.
    public func run() async -> ServerLink? {
        log.note("pairing: a code is on the screen for \(server.address.shown)")
        for await step in pairing.pair(at: server.address, named: server.name) {
            switch step {
            case .code(let digits, let another):
                code = "\(digits.prefix(4)) \(digits.dropFirst(4))"
                afterAnother = another
            case .answering(let now):
                isAnswering = now
            case .joined(let link):
                return link
            }
            status = !isAnswering ? phrases.setup.notAnswering(server.called)
                : afterAnother ? phrases.setup.thatWasAnotherCode : phrases.setup.waitingForTheCode
        }
        return nil
    }
}
