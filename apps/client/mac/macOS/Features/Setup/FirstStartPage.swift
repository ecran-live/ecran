import Domain
import Phrasebook
import Presentation
import SwiftUI

/// A server that has no owner yet: the word it said as it started is
/// typed here, or pasted, and proved to the server and by it. Nothing of
/// the word is sent. A word that was proved pairs this Mac, and the
/// server's own page, where its owner's password is chosen, is what shows
/// next.
///
/// "Paste" is the system's own button: the app is handed what is pasted
/// on that press, and reads the clipboard at no other moment. Its word is
/// the system's, in the system's language.
struct FirstStartPage: View {
    @Environment(\.phrases) private var phrases
    @State private var model: FirstStartModel
    let onLeave: () -> Void
    /// The server was made somebody's elsewhere meanwhile: its code is
    /// what a device is paired by now.
    let onOwned: () -> Void
    let onJoined: (FirstStartModel.Joined) -> Void

    init(model: FirstStartModel, onLeave: @escaping () -> Void, onOwned: @escaping () -> Void,
         onJoined: @escaping (FirstStartModel.Joined) -> Void) {
        _model = State(initialValue: model)
        self.onLeave = onLeave
        self.onOwned = onOwned
        self.onJoined = onJoined
    }

    var body: some View {
        VStack(spacing: 14) {
            BrandMark()
                .frame(width: 84, height: 84)
                .padding(.bottom, 6)
            Text(phrases.setup.makeThisServerYours)
                .font(.title.weight(.bold))
            Text(model.says)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 520)
                .accessibilityIdentifier("first.says")
            HStack(spacing: 8) {
                TextField(phrases.setup.theServersWord, text: Bindable(model).typed)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(.title3, design: .monospaced))
                    .autocorrectionDisabled()
                    .onSubmit(go)
                    .accessibilityIdentifier("first.word")
                PasteButton(payloadType: String.self) { pasted in
                    MainActor.assumeIsolated { model.paste(pasted.first ?? "") }
                }
                .accessibilityIdentifier("first.paste")
            }
            .controlSize(.large)
            .disabled(model.state != .open || model.isAsking)
            .frame(width: 560)
            .padding(.top, 8)
            HStack(spacing: 10) {
                Button(phrases.setup.continueWithTheWord, action: go)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!model.canContinue)
                    .accessibilityIdentifier("first.continue")
                Button(phrases.setup.chooseAnotherServer, action: onLeave)
                    .keyboardShortcut(.cancelAction)
            }
            .controlSize(.large)
            .padding(.top, 6)
            // One place, kept whether it says something or not: what is
            // above it does not move.
            Group {
                if model.isAsking {
                    ProgressView().controlSize(.small)
                } else {
                    Text(model.problem ?? " ").foregroundStyle(.red)
                }
            }
            .font(.callout)
            .multilineTextAlignment(.center)
            .frame(maxWidth: 520, minHeight: 40)
            .accessibilityIdentifier("first.problem")
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Brand.ground)
        .task { await model.watch() }
        .onChange(of: model.state) { _, now in
            if now == .owned { onOwned() }
        }
    }

    private func go() {
        Task { if let joined = await model.go() { onJoined(joined) } }
    }
}
