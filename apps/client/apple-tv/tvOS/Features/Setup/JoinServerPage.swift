import Domain
import Presentation
import SwiftUI

/// Joining a server, from finding it to being paired: one page after the
/// other. Begun at a server already, the code is the first of them. A
/// server that says it has no owner yet has one sentence in the code's
/// place, until it has one: an Apple TV makes no owner.
struct JoinServerPage: View {
    @Environment(Dependencies.self) private var dependencies
    @Environment(\.phrases) private var phrases
    private let finder: any ServerFinding
    private let pairing: any ServerPairing
    private let firstStart: (any FirstStarting)?
    private let log: any EventLog
    private let onCancel: (() -> Void)?
    private let onJoined: () -> Void
    @State private var chosen: FindServerModel.Chosen?

    /// `firstStart`: where a server is asked whether it has an owner; nil
    /// for a kind of server that is not. `onCancel`: there where the page
    /// may be left, a server being joined already.
    init(finder: any ServerFinding, pairing: any ServerPairing, firstStart: (any FirstStarting)?, log: any EventLog, beginningAt chosen: FindServerModel.Chosen? = nil,
         onCancel: (() -> Void)? = nil, onJoined: @escaping () -> Void = {}) {
        self.finder = finder
        self.pairing = pairing
        self.firstStart = firstStart
        self.log = log
        self.onCancel = onCancel
        self.onJoined = onJoined
        _chosen = State(initialValue: chosen)
    }

    var body: some View {
        if let chosen, chosen.stands != .owned, let firstStart {
            NoOwnerPage(model: dependencies.firstStartModel(of: chosen, by: firstStart),
                        onLeave: { self.chosen = nil },
                        onOwned: { self.chosen = .init(address: chosen.address, name: chosen.name) })
                        .id(chosen.address)
        } else if let chosen {
            PairPage(model: PairModel(server: chosen, pairing: pairing, log: log, phrases: phrases),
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
