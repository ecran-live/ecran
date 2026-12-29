import Domain
import Phrasebook
import Presentation
import SwiftUI

/// The code that pairs this device, and where to type it. The server's
/// page opens in the browser, over this one: the page has a button that
/// copies the code for a paste there, and one that opens the server's
/// page. The code is typed or pasted there by a hand, and never sent.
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
                Text(phrases.setup.onAPhoneOrComputerOpen)
                    .foregroundStyle(.secondary)
                Text(model.opens)
                    .font(.body.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .textSelection(.enabled)
                    .accessibilityIdentifier("pair.address")
                Text(phrases.setup.thenTypeThisCode)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.top, 6)
                Text(model.code ?? " ")
                    .font(.system(size: 44, weight: .heavy, design: .monospaced))
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    .accessibilityIdentifier("pair.code")
                Text(phrases.setup.ifYouWereInvited)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                VStack(spacing: 10) {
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
                    if let page = model.picture {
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
