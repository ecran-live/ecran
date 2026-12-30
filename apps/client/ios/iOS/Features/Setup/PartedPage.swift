import Domain
import Phrasebook
import Presentation
import SwiftUI

/// The server took this device off its list, or another server answers
/// at its address: the page that says so, with the one thing to do about
/// it. Nothing happens by itself.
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
            VStack(spacing: 16) {
                BrandMark()
                    .frame(width: 76, height: 76)
                    .padding(.bottom, 6)
                Text(another ? phrases.setup.anotherAnswers(for: server.called) : phrases.setup.noLongerPaired(with: server.called))
                    .font(.title3.weight(.bold))
                    .multilineTextAlignment(.center)
                Text(another ? phrases.setup.whyAnotherAnswers : phrases.setup.whyNoLongerPaired)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button { pairsAgain = true } label: {
                    Text(phrases.setup.pairAgain).frame(maxWidth: 320)
                }
                .buttonStyle(.borderedProminent)
                .tint(.white)
                .foregroundStyle(.black)
                .controlSize(.large)
                .padding(.top, 8)
                .accessibilityIdentifier("parted.again")
            }
            .padding(24)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Brand.ground.ignoresSafeArea())
        }
    }
}
