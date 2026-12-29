import Domain
import Presentation
import SwiftUI

/// Which server: those of the home's network to press, and an address to
/// type under them. The focus stands on the first server where one is
/// found as the page opens, and on the address where none is; one found
/// later moves nothing.
struct FindServerPage: View {
    @Environment(\.phrases) private var phrases
    @State private var model: FindServerModel
    let onCancel: (() -> Void)?
    let onChosen: (FindServerModel.Chosen) -> Void

    @State private var typed = ""
    @FocusState private var focused: Entry?

    private enum Entry: Hashable {
        case server(String)
        case address
    }

    init(model: FindServerModel, onCancel: (() -> Void)?, onChosen: @escaping (FindServerModel.Chosen) -> Void) {
        _model = State(initialValue: model)
        self.onCancel = onCancel
        self.onChosen = onChosen
    }

    var body: some View {
        VStack(spacing: 34) {
            Image("Logo")
                .resizable()
                .frame(width: 130, height: 130)
            Text(phrases.setup.connectToYourServer)
                .font(.title2.weight(.bold))
            VStack(spacing: 18) {
                Text(heading)
                    .font(.system(size: 27))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                ForEach(model.servers) { server in
                    Button { take { await model.choose(server) } } label: {
                        HStack {
                            Text(server.name).lineLimit(1)
                            Spacer(minLength: 40)
                            Text(server.address?.shown ?? "")
                                .font(.system(size: 25))
                                .foregroundStyle(.secondary)
                        }
                        .frame(width: 820)
                    }
                    .focused($focused, equals: .server(server.id))
                    .accessibilityIdentifier("setup.server")
                }
                TextField(phrases.setup.typeAnAddress, text: $typed)
                    .textContentType(.URL)
                    .keyboardType(.URL)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .onSubmit { take { await model.choose(typed: typed) } }
                    .frame(width: 880)
                    .focused($focused, equals: .address)
                    .accessibilityIdentifier("setup.address")
            }
            // One place, kept whether it says something or not: what is
            // above it does not move under the focus.
            Group {
                if let asking = model.asking {
                    HStack(spacing: 16) {
                        ProgressView()
                        Text(asking)
                    }
                    .foregroundStyle(.secondary)
                } else {
                    Text(model.problem ?? " ").foregroundStyle(.red)
                }
            }
            .font(.system(size: 27))
            .multilineTextAlignment(.center)
            .frame(minHeight: 70)
            .accessibilityIdentifier("setup.word")
            if let onCancel {
                Button(phrases.common.cancel, action: onCancel)
            }
        }
        .frame(maxWidth: 1200)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Brand.ground.ignoresSafeArea())
        .task { await model.look() }
        .onChange(of: model.servers) { before, now in
            guard before.isEmpty, !model.hasSettled, let first = now.first else { return }
            focused = .server(first.id)
        }
    }

    private var heading: String {
        if !model.servers.isEmpty { return phrases.setup.onYourNetwork }
        return model.hasSettled ? phrases.setup.noServerFoundYet : phrases.setup.lookingForServers
    }

    private func take(_ choice: @escaping @MainActor () async -> FindServerModel.Chosen?) {
        Task { if let chosen = await choice() { onChosen(chosen) } }
    }
}
