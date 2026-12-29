import Domain
import Phrasebook
import Presentation
import SwiftUI

/// Joining a server, from finding it to being paired: one page after the
/// other. Begun at a server already, the code is the first of them.
struct JoinServerPage: View {
    @Environment(Dependencies.self) private var dependencies
    @Environment(\.phrases) private var phrases
    private let finder: any ServerFinding
    private let pairing: any ServerPairing
    private let log: any EventLog
    private let onCancel: (() -> Void)?
    private let onJoined: () -> Void
    @State private var chosen: FindServerModel.Chosen?

    /// `onCancel`: there where the page may be left, a server being joined
    /// already.
    init(finder: any ServerFinding, pairing: any ServerPairing, log: any EventLog, beginningAt chosen: FindServerModel.Chosen? = nil,
         onCancel: (() -> Void)? = nil, onJoined: @escaping () -> Void = {}) {
        self.finder = finder
        self.pairing = pairing
        self.log = log
        self.onCancel = onCancel
        self.onJoined = onJoined
        _chosen = State(initialValue: chosen)
    }

    var body: some View {
        if let chosen {
            PairPage(model: PairModel(server: chosen, pairing: pairing, log: log, phrases: phrases),
                     onLeave: { self.chosen = nil },
                     onJoined: { link in
                         dependencies.session.connect(link)
                         onJoined()
                     })
                     .id(chosen.address)
        } else {
            FindServerPage(model: FindServerModel(finder: finder, pairing: pairing, log: log, phrases: phrases),
                           onCancel: onCancel, onChosen: { self.chosen = $0 })
        }
    }
}
