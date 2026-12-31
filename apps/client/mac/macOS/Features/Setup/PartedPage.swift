import Domain
import Phrasebook
import Presentation
import SwiftUI

/// The server took this Mac off its list, or another server answers at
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
    let own: any OwnAddresses
    let log: any EventLog
    @State private var pairsAgain = false

    var body: some View {
        if pairsAgain {
            JoinServerPage(finder: finder, pairing: pairing, firstStart: firstStart, own: own, log: log, beginningAt: server)
        } else {
            VStack(spacing: 16) {
                BrandMark()
                    .frame(width: 84, height: 84)
                    .padding(.bottom, 6)
                Text(another ? phrases.setup.anotherAnswers(for: server.called) : phrases.setup.noLongerPaired(with: server.called))
                    .font(.title2.weight(.bold))
                    .multilineTextAlignment(.center)
                Text(another ? phrases.setup.whyAnotherAnswers : phrases.setup.whyNoLongerPaired)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button(phrases.setup.pairAgain) { pairsAgain = true }
                    .controlSize(.large)
                    .keyboardShortcut(.defaultAction)
                    .padding(.top, 8)
                    .accessibilityIdentifier("parted.again")
            }
            .padding(40)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Brand.ground)
        }
    }
}
