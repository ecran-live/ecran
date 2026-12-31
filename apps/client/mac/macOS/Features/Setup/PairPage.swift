import Domain
import Phrasebook
import Presentation
import SwiftUI

/// The code that pairs this Mac, and where to type it, as the kit says
/// (`CodePlace`). At a name with a certificate the server's page is one
/// click away, so the page has a button that opens it in the browser. At
/// an address of the home's a browser is shown the server's pages on the
/// server's own machine alone: the page says the ways to them, and has the
/// button only where this Mac is that machine. The code is typed by a
/// hand, and never sent.
struct PairPage: View {
    @Environment(\.phrases) private var phrases
    @Environment(\.openURL) private var openURL
    @State private var model: PairModel
    let onLeave: () -> Void
    let onJoined: (ServerLink) -> Void

    init(model: PairModel, onLeave: @escaping () -> Void, onJoined: @escaping (ServerLink) -> Void) {
        _model = State(initialValue: model)
        self.onLeave = onLeave
        self.onJoined = onJoined
    }

    var body: some View {
        VStack(spacing: 10) {
            Text(phrases.setup.pairThisDevice)
                .font(.title.weight(.bold))
                .padding(.bottom, 10)
            if let opens = model.place.opens {
                Text(phrases.setup.onAPhoneOrComputerOpen)
                    .foregroundStyle(.secondary)
                address(opens)
                Text(phrases.setup.thenTypeThisCode)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.top, 8)
                code
            } else {
                Text(phrases.setup.typeThisCodeAtThePages)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                code
                Text(phrases.setup.thePagesOpenInEcran)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("pair.in-ecran")
                if let onItsMachine = model.place.onItsMachine {
                    Text(phrases.setup.orOnTheServersOwnMachine)
                        .foregroundStyle(.secondary)
                        .padding(.top, 4)
                    address(onItsMachine)
                        .padding(.bottom, 8)
                }
            }
            Text(phrases.setup.ifYouWereInvited)
                .font(.callout)
                .foregroundStyle(.secondary)
            HStack(spacing: 10) {
                if let page = model.place.opensHere {
                    Button(phrases.setup.openTheServersPage) { openURL(page) }
                        .keyboardShortcut(.defaultAction)
                        .accessibilityIdentifier("pair.open")
                }
                Button(phrases.setup.chooseAnotherServer, action: onLeave)
                    .keyboardShortcut(.cancelAction)
            }
            .controlSize(.large)
            .padding(.top, 14)
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(model.status)
                    .foregroundStyle(model.isAnswering ? AnyShapeStyle(.secondary) : AnyShapeStyle(.red))
                    .accessibilityIdentifier("pair.word")
            }
            .font(.callout)
            .padding(.top, 10)
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Brand.ground)
        .task { if let link = await model.run() { onJoined(link) } }
    }

    private var code: some View {
        Text(model.code ?? " ")
            .font(.system(size: 58, weight: .heavy, design: .monospaced))
            .accessibilityIdentifier("pair.code")
    }

    private func address(_ words: String) -> some View {
        Text(words)
            .font(.title3.weight(.semibold))
            .textSelection(.enabled)
            .accessibilityIdentifier("pair.address")
    }
}
