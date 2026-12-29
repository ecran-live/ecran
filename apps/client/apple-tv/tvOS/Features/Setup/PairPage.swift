import Domain
import Presentation
import SwiftUI

/// The code that pairs this Apple TV, and where to type it: as words, and
/// as a picture a phone's camera reads. Its one button leaves it.
struct PairPage: View {
    @Environment(\.phrases) private var phrases
    @State private var model: PairModel
    let onLeave: () -> Void
    let onJoined: (ServerLink) -> Void

    init(model: PairModel, onLeave: @escaping () -> Void, onJoined: @escaping (ServerLink) -> Void) {
        _model = State(initialValue: model)
        self.onLeave = onLeave
        self.onJoined = onJoined
    }

    var body: some View {
        VStack(spacing: 44) {
            Text(phrases.setup.pairThisDevice)
                .font(.title2.weight(.bold))
            HStack(alignment: .center, spacing: 90) {
                VStack(alignment: .leading, spacing: 18) {
                    Text(phrases.setup.onAPhoneOrComputerOpen)
                        .font(.system(size: 31))
                        .foregroundStyle(.secondary)
                    Text(model.opens)
                        .font(.system(size: 42, weight: .semibold))
                        .accessibilityIdentifier("pair.address")
                    Text(phrases.setup.thenTypeThisCode)
                        .font(.system(size: 31))
                        .foregroundStyle(.secondary)
                        .padding(.top, 14)
                    Text(model.code ?? " ")
                        .font(.system(size: 96, weight: .heavy, design: .monospaced))
                        .accessibilityIdentifier("pair.code")
                    Text(phrases.setup.ifYouWereInvited)
                        .font(.system(size: 27))
                        .foregroundStyle(.secondary)
                }
                .frame(width: 900, alignment: .leading)
                if let picture = model.picture {
                    CodePicture(address: picture, says: phrases.setup.orPointACamera)
                }
            }
            HStack(spacing: 16) {
                ProgressView()
                Text(model.status)
                    .font(.system(size: 27))
                    .foregroundStyle(model.isAnswering ? AnyShapeStyle(.secondary) : AnyShapeStyle(.red))
                    .accessibilityIdentifier("pair.word")
            }
            Button(phrases.setup.chooseAnotherServer, action: onLeave)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Brand.ground.ignoresSafeArea())
        .task { if let link = await model.run() { onJoined(link) } }
        // Menu leaves it as its button does.
        .onExitCommand(perform: onLeave)
    }
}
