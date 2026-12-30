import Domain
import Phrasebook
import Presentation
import SwiftUI

/// A server that has no owner yet: the word it said as it started is
/// typed here, or pasted, and proved to the server and by it. Nothing of
/// the word is sent. A word that was proved pairs this device, and the
/// server's own page, where its owner's password is chosen, is what shows
/// next, over the app.
///
/// "Paste" is iOS's own button: the app is handed what is pasted on that
/// press, and reads the clipboard at no other moment. Its word is the
/// system's, in the system's language.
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
        ScrollView(.vertical) {
            VStack(spacing: 12) {
                Text(phrases.setup.makeThisServerYours)
                    .font(.title2.weight(.bold))
                    .multilineTextAlignment(.center)
                Text(model.says)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("first.says")
                VStack(spacing: 10) {
                    TextField(phrases.setup.theServersWord, text: Bindable(model).typed, axis: .vertical)
                        .font(.system(.body, design: .monospaced))
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .keyboardType(.asciiCapable)
                        .lineLimit(1...3)
                        .padding(12)
                        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                        .disabled(model.state != .open || model.isAsking)
                        .accessibilityIdentifier("first.word")
                    Button(action: go) {
                        Text(phrases.setup.continueWithTheWord).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.white)
                    .foregroundStyle(.black)
                    .disabled(!model.canContinue)
                    .accessibilityIdentifier("first.continue")
                    PasteButton(payloadType: String.self) { pasted in
                        MainActor.assumeIsolated { model.paste(pasted.first ?? "") }
                    }
                    .buttonBorderShape(.capsule)
                    .labelStyle(.titleAndIcon)
                    .tint(.white.opacity(0.16))
                    .disabled(model.state != .open || model.isAsking)
                    .accessibilityIdentifier("first.paste")
                    Button(action: onLeave) {
                        Text(phrases.setup.chooseAnotherServer).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(.white)
                }
                .controlSize(.large)
                .frame(maxWidth: 360)
                .padding(.top, 12)
                // One place, kept whether it says something or not: what
                // is above it does not move.
                Group {
                    if model.isAsking {
                        ProgressView().controlSize(.small)
                    } else {
                        Text(model.problem ?? " ").foregroundStyle(.red)
                    }
                }
                .font(.callout)
                .multilineTextAlignment(.center)
                .frame(minHeight: 44)
                .accessibilityIdentifier("first.problem")
            }
            .padding(24)
            .frame(maxWidth: .infinity)
            .containerRelativeFrame(.vertical, alignment: .center)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
        .background(Brand.ground.ignoresSafeArea())
        .task { await model.watch() }
        .onChange(of: model.state) { _, now in
            if now == .owned { onOwned() }
        }
    }

    private func go() {
        Task { if let joined = await model.go() { onJoined(joined) } }
    }
}
