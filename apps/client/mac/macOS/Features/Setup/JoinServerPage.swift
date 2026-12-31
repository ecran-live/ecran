import Domain
import Phrasebook
import Presentation
import SwiftUI

/// Joining a server, from finding it to being paired: one page after the
/// other. Begun at a server already, the code is the first of them. A
/// server that says it has no owner yet has the page of its word in the
/// code's place: no device is paired by a code before there is an owner.
struct JoinServerPage: View {
    @Environment(Dependencies.self) private var dependencies
    @Environment(\.phrases) private var phrases
    @Environment(\.openWindow) private var openWindow
    private let finder: any ServerFinding
    private let pairing: any ServerPairing
    private let firstStart: (any FirstStarting)?
    private let own: any OwnAddresses
    private let log: any EventLog
    private let onCancel: (() -> Void)?
    private let onJoined: () -> Void
    @State private var chosen: FindServerModel.Chosen?

    /// `firstStart`: how a server with no owner is made somebody's from
    /// this Mac; nil for a kind of server that is not. `own`: this Mac's
    /// own addresses, by which the page with the code knows whether the
    /// server's machine is this one. `onCancel`: there
    /// where the page may be left, a server being joined already.
    init(finder: any ServerFinding, pairing: any ServerPairing, firstStart: (any FirstStarting)?, own: any OwnAddresses, log: any EventLog,
         beginningAt chosen: FindServerModel.Chosen? = nil,
         onCancel: (() -> Void)? = nil, onJoined: @escaping () -> Void = {}) {
        self.finder = finder
        self.pairing = pairing
        self.firstStart = firstStart
        self.own = own
        self.log = log
        self.onCancel = onCancel
        self.onJoined = onJoined
        _chosen = State(initialValue: chosen)
    }

    var body: some View {
        if let chosen, chosen.stands != .owned, let firstStart {
            FirstStartPage(model: dependencies.firstStartModel(of: chosen, by: firstStart),
                           onLeave: { self.chosen = nil },
                           onOwned: { self.chosen = .init(address: chosen.address, name: chosen.name) },
                           onJoined: { joined in
                               // The server's own page, where its owner is
                               // made, in the window of its pages.
                               dependencies.began(joined)
                               onJoined()
                               if joined.pages != nil { openWindow(id: ThisApp.serverPages) }
                           })
                           .id(chosen.address)
        } else if let chosen {
            // A server can run on a Mac: the model is told this Mac's own
            // addresses, by which it knows the server's own machine.
            PairPage(model: PairModel(server: chosen, pairing: pairing, own: own, log: log, phrases: phrases),
                     onLeave: { self.chosen = nil },
                     onJoined: { link in
                         dependencies.session.connect(link)
                         onJoined()
                     })
                     .id(chosen.address)
        } else {
            FindServerPage(model: FindServerModel(finder: finder, pairing: pairing, firstStart: firstStart, log: log, phrases: phrases),
                           onCancel: onCancel, onChosen: { self.chosen = $0 })
        }
    }
}
