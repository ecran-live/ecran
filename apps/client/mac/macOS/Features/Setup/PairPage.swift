import Domain
import Phrasebook
import Presentation
import SwiftUI

/// The code that pairs this Mac, and where to type it. The server's page
/// is one click away on a Mac, so the page has a button that opens it in
/// the browser; the code is typed there by a hand, and never sent.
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
            Text(phrases.setup.onAPhoneOrComputerOpen)
                .foregroundStyle(.secondary)
            Text(model.opens)
                .font(.title3.weight(.semibold))
                .textSelection(.enabled)
                .accessibilityIdentifier("pair.address")
            Text(phrases.setup.thenTypeThisCode)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.top, 8)
            Text(model.code ?? " ")
                .font(.system(size: 58, weight: .heavy, design: .monospaced))
                .accessibilityIdentifier("pair.code")
            Text(phrases.setup.ifYouWereInvited)
                .font(.callout)
                .foregroundStyle(.secondary)
            HStack(spacing: 10) {
                if let page = model.picture {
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
}
