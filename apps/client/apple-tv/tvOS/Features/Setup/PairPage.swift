import Domain
import Presentation
import SwiftUI

/// The code that pairs this Apple TV, and where to type it, as the kit
/// says (`CodePlace`): at a name with a certificate as words, and as a
/// picture a phone's camera reads; at an address of the home's, where a
/// phone's browser is shown no page of the server's, the ways to the
/// server's pages as words and no picture. Its one button leaves it.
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
                    if let opens = model.place.opens {
                        Text(phrases.setup.onAPhoneOrComputerOpen)
                            .font(.system(size: 31))
                            .foregroundStyle(.secondary)
                        address(opens)
                        Text(phrases.setup.thenTypeThisCode)
                            .font(.system(size: 31))
                            .foregroundStyle(.secondary)
                            .padding(.top, 14)
                        code
                    } else {
                        Text(phrases.setup.typeThisCodeAtThePages)
                            .font(.system(size: 31))
                            .foregroundStyle(.secondary)
                        code
                        Text(phrases.setup.thePagesOpenInEcran)
                            .font(.system(size: 31))
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("pair.in-ecran")
                        if let onItsMachine = model.place.onItsMachine {
                            Text(phrases.setup.orOnTheServersOwnMachine)
                                .font(.system(size: 31))
                                .foregroundStyle(.secondary)
                                .padding(.top, 14)
                            address(onItsMachine)
                        }
                    }
                    Text(phrases.setup.ifYouWereInvited)
                        .font(.system(size: 27))
                        .foregroundStyle(.secondary)
                }
                .frame(width: 900, alignment: .leading)
                if let picture = model.place.picture {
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

    private var code: some View {
        Text(model.code ?? " ")
            .font(.system(size: 96, weight: .heavy, design: .monospaced))
            .accessibilityIdentifier("pair.code")
    }

    private func address(_ words: String) -> some View {
        Text(words)
            .font(.system(size: 42, weight: .semibold))
            .accessibilityIdentifier("pair.address")
    }
}
