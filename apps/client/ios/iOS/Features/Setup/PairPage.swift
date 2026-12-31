import Domain
import Phrasebook
import Presentation
import SwiftUI

/// The code that pairs this device, and where to type it, as the kit says
/// (`CodePlace`). At a name with a certificate the server's page opens in
/// the browser, over this one: the page has a button that copies the code
/// for a paste there, and one that opens the server's page. At an address
/// of the home's no browser on this device is shown a page of the
/// server's: the page says the ways to them, the code is typed on another
/// device, and neither button is there. The code is typed or pasted by a
/// hand, and never sent.
struct PairPage: View {
    @Environment(\.phrases) private var phrases
    @Environment(\.openURL) private var openURL
    @State private var model: PairModel
    /// The code that was last copied: the button says so for a moment.
    @State private var copied: String?
    let onLeave: () -> Void
    let onJoined: (ServerLink) -> Void

    init(model: PairModel, onLeave: @escaping () -> Void, onJoined: @escaping (ServerLink) -> Void) {
        _model = State(initialValue: model)
        self.onLeave = onLeave
        self.onJoined = onJoined
    }

    var body: some View {
        ScrollView(.vertical) {
            VStack(spacing: 9) {
                Text(phrases.setup.pairThisDevice)
                    .font(.title2.weight(.bold))
                    .padding(.bottom, 8)
                if let opens = model.place.opens {
                    Text(phrases.setup.onAPhoneOrComputerOpen)
                        .foregroundStyle(.secondary)
                    address(opens)
                    Text(phrases.setup.thenTypeThisCode)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.top, 6)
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
                            .multilineTextAlignment(.center)
                            .padding(.top, 4)
                        address(onItsMachine)
                            .padding(.bottom, 6)
                    }
                }
                Text(phrases.setup.ifYouWereInvited)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                VStack(spacing: 10) {
                    // Only where the server's page opens on this device:
                    // the copy is for a paste there, and stays here alone.
                    if let page = model.place.opensHere {
                        // First, since the page it is pasted at covers this one.
                        Button { copy() } label: {
                            Label(copied != nil && copied == model.code ? phrases.setup.codeCopied : phrases.setup.copyTheCode,
                                  systemImage: copied != nil && copied == model.code ? "checkmark" : "doc.on.doc")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.white)
                        .foregroundStyle(.black)
                        .disabled(model.code == nil)
                        .accessibilityIdentifier("pair.copy")
                        Button { openURL(page) } label: {
                            Text(phrases.setup.openTheServersPage).frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .tint(.white)
                        .accessibilityIdentifier("pair.open")
                    }
                    Button(action: onLeave) {
                        Text(phrases.setup.chooseAnotherServer).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(.white)
                }
                .controlSize(.large)
                .frame(maxWidth: 360)
                .padding(.top, 14)
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text(model.status)
                        .foregroundStyle(model.isAnswering ? AnyShapeStyle(.secondary) : AnyShapeStyle(.red))
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("pair.word")
                }
                .font(.callout)
                .padding(.top, 10)
            }
            .padding(24)
            .frame(maxWidth: .infinity)
            .containerRelativeFrame(.vertical, alignment: .center)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Brand.ground.ignoresSafeArea())
        .task { if let link = await model.run() { onJoined(link) } }
    }

    private var code: some View {
        Text(model.code ?? " ")
            .font(.system(size: 44, weight: .heavy, design: .monospaced))
            .minimumScaleFactor(0.6)
            .lineLimit(1)
            .accessibilityIdentifier("pair.code")
    }

    private func address(_ words: String) -> some View {
        Text(words)
            .font(.body.weight(.semibold))
            .multilineTextAlignment(.center)
            .textSelection(.enabled)
            .accessibilityIdentifier("pair.address")
    }

    private func copy() {
        guard let code = model.code else { return }
        CodeCopy.copy(code)
        copied = code
        Task {
            try? await Task.sleep(for: .seconds(2))
            if copied == code { copied = nil }
        }
    }
}
