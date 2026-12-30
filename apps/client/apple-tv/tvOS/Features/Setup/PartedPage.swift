import Domain
import Presentation
import SwiftUI

/// The server took this Apple TV off its list, or another server answers at
/// its address: the page that says so, with the one thing to do about it.
/// Nothing happens by itself.
struct PartedPage: View {
    @Environment(\.phrases) private var phrases
    let server: FindServerModel.Chosen
    /// Another server answers where this one did.
    var another = false
    let finder: any ServerFinding
    let pairing: any ServerPairing
    let firstStart: (any FirstStarting)?
    let log: any EventLog
    @State private var pairsAgain = false

    var body: some View {
        if pairsAgain {
            JoinServerPage(finder: finder, pairing: pairing, firstStart: firstStart, log: log, beginningAt: server)
        } else {
            VStack(spacing: 32) {
                Image("Logo")
                    .resizable()
                    .frame(width: 150, height: 150)
                Text(another ? phrases.setup.anotherAnswers(for: server.called) : phrases.setup.noLongerPaired(with: server.called))
                    .font(.title2.weight(.bold))
                    .multilineTextAlignment(.center)
                Text(another ? phrases.setup.whyAnotherAnswers : phrases.setup.whyNoLongerPaired)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button(phrases.setup.pairAgain) { pairsAgain = true }
                    .accessibilityIdentifier("parted.again")
            }
            .frame(maxWidth: 1100)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Brand.ground.ignoresSafeArea())
        }
    }
}
