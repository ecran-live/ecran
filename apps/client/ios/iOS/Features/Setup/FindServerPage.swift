import Domain
import Phrasebook
import Presentation
import SwiftUI

/// Which server: those of the home's network to tap, and an address to
/// type under them. A server found later moves nothing that is there.
struct FindServerPage: View {
    @Environment(\.phrases) private var phrases
    @State private var model: FindServerModel
    let onCancel: (() -> Void)?
    let onChosen: (FindServerModel.Chosen) -> Void

    @State private var typed = ""

    init(model: FindServerModel, onCancel: (() -> Void)?, onChosen: @escaping (FindServerModel.Chosen) -> Void) {
        _model = State(initialValue: model)
        self.onCancel = onCancel
        self.onChosen = onChosen
    }

    var body: some View {
        // The page moves under the keyboard, which covers half a phone.
        ScrollView(.vertical) {
            VStack(spacing: 18) {
                BrandMark()
                    .frame(width: 76, height: 76)
                Text(phrases.setup.connectToYourServer)
                    .font(.title2.weight(.bold))
                    .multilineTextAlignment(.center)
                VStack(spacing: 10) {
                    Text(heading)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    ForEach(model.servers) { server in
                        Button { take { await model.choose(server) } } label: {
                            HStack {
                                Image(systemName: "server.rack")
                                Text(server.name).lineLimit(1)
                                Spacer(minLength: 16)
                                Text(server.address?.shown ?? "")
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .tint(.white)
                        .accessibilityIdentifier("setup.server")
                    }
                    HStack(spacing: 8) {
                        TextField(phrases.setup.typeAnAddress, text: $typed)
                            .textFieldStyle(.roundedBorder)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                            .keyboardType(.URL)
                            .submitLabel(.go)
                            .onSubmit(connect)
                            .accessibilityIdentifier("setup.address")
                        Button(phrases.setup.connect, action: connect)
                            .buttonStyle(.bordered)
                            .tint(.white)
                            .disabled(typed.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                    .padding(.top, 6)
                }
                .controlSize(.large)
                .frame(maxWidth: 440)
                // One place, kept whether it says something or not: what is
                // above it does not move.
                Group {
                    if let asking = model.asking {
                        HStack(spacing: 8) {
                            ProgressView().controlSize(.small)
                            Text(asking)
                        }
                        .foregroundStyle(.secondary)
                    } else {
                        Text(model.problem ?? " ").foregroundStyle(.red)
                    }
                }
                .font(.callout)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 440, minHeight: 60, alignment: .top)
                .accessibilityIdentifier("setup.word")
                if let onCancel {
                    Button(phrases.common.cancel, action: onCancel)
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity)
            // In the middle of the screen, where there is room.
            .containerRelativeFrame(.vertical, alignment: .center)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
        .background(Brand.ground.ignoresSafeArea())
        .task { await model.look() }
    }

    private var heading: String {
        if !model.servers.isEmpty { return phrases.setup.onYourNetwork }
        return model.hasSettled ? phrases.setup.noServerFoundYet : phrases.setup.lookingForServers
    }

    private func connect() {
        take { await model.choose(typed: typed) }
    }

    private func take(_ choice: @escaping @MainActor () async -> FindServerModel.Chosen?) {
        Task { if let chosen = await choice() { onChosen(chosen) } }
    }
}
