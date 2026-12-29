import Domain
import Foundation
import Observation
import Phrasebook

/// The page that shows a code, until somebody typed it at the server's own
/// page. Nothing is typed here.
@MainActor
@Observable
public final class PairModel {
    /// "1234 5678", as it is read out; nil for the moment before there is one.
    public private(set) var code: String?
    /// What the page says under the code.
    public private(set) var status: String
    /// The server is there and waited for: the page shows that it waits.
    public private(set) var isAnswering = true

    /// What somebody opens on a phone or a computer, in words.
    public let opens: String
    /// The same page's address for a phone's camera, at the place where
    /// the code is typed.
    public let picture: URL?

    private let server: FindServerModel.Chosen
    private let pairing: any ServerPairing
    private let log: any EventLog
    private let phrases: Phrasebook
    private var afterAnother = false

    public init(server: FindServerModel.Chosen, pairing: any ServerPairing, log: any EventLog, phrases: Phrasebook = .english) {
        self.server = server
        self.pairing = pairing
        self.log = log
        self.phrases = phrases
        opens = server.address.text
        picture = server.address.url("/devices/pair")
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
