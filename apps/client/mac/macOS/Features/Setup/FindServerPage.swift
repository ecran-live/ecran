import Domain
import Phrasebook
import Presentation
import SwiftUI

/// Which server: those of the home's network to click, and an address to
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
        VStack(spacing: 22) {
            BrandMark()
                .frame(width: 84, height: 84)
            Text(phrases.setup.connectToYourServer)
                .font(.title.weight(.bold))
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
                            Spacer(minLength: 24)
                            Text(server.address?.shown ?? "")
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 6)
                        .frame(maxWidth: .infinity, minHeight: 30)
                    }
                    .controlSize(.large)
                    .accessibilityIdentifier("setup.server")
                }
                HStack(spacing: 8) {
                    TextField(phrases.setup.typeAnAddress, text: $typed)
                        .textFieldStyle(.roundedBorder)
                        .autocorrectionDisabled()
                        .onSubmit(connect)
                        .accessibilityIdentifier("setup.address")
                    Button(phrases.setup.connect, action: connect)
                        .disabled(typed.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                .controlSize(.large)
                .padding(.top, 6)
            }
            .frame(width: 440)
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
            .frame(maxWidth: 520, minHeight: 40)
            .accessibilityIdentifier("setup.word")
            if let onCancel {
                Button(phrases.common.cancel, action: onCancel)
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Brand.ground)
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
