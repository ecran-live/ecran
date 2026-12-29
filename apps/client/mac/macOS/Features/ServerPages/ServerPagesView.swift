import Presentation
import SwiftUI

/// The server's own pages, in a window of their own ("Manage this
/// server…" in the settings and in the app's menu): the pages are the
/// server's, drawn by it, and shown here encrypted and held to the key
/// this Mac was handed when it was paired.
///
/// The window is the server's while the app has one and this Mac is no
/// guest's: forgotten, taken back or answered for by another, it closes.
struct ServerPagesWindow: View {
    @Environment(Dependencies.self) private var dependencies
    @Environment(\.dismissWindow) private var dismissWindow
    @Environment(\.openURL) private var openURL
    @State private var model: ServerPagesModel?

    var body: some View {
        let phrases = dependencies.language.phrasebook
        Group {
            if let model {
                // Another server's pages are another web view's, with
                // that server's own store.
                ServerPagesView(model: model)
                    .id(ObjectIdentifier(model))
            } else {
                Brand.ground
            }
        }
        .frame(minWidth: 720, minHeight: 480)
        .environment(\.phrases, phrases)
        .tint(Brand.accent)
        .preferredColorScheme(.dark)
        .onAppear(perform: make)
        // Another server has other pages, and no server none.
        .onChange(of: dependencies.managedServer) { make() }
    }

    private func make() {
        model = dependencies.serverPagesModel { openURL($0) }
        if model == nil { dismissWindow(id: ThisApp.serverPages) }
    }
}

/// The pages, what is said in their place when none came, and the one
/// button over them.
struct ServerPagesView: View {
    let model: ServerPagesModel
    @Environment(\.phrases) private var phrases

    var body: some View {
        ZStack {
            ServerPagesWeb(model: model, asked: model.asked, reloads: model.reloads)
            switch model.state {
            case .opening:
                Brand.ground
                ProgressView()
            case .shown:
                EmptyView()
            case let .failed(sentence):
                Brand.ground
                VStack(spacing: 14) {
                    Text(sentence)
                        .font(.title3)
                        .accessibilityIdentifier("server.pages.failed")
                    Button(phrases.common.tryAgain) { model.again() }
                        .keyboardShortcut(.defaultAction)
                        .accessibilityIdentifier("server.pages.again")
                }
            }
        }
        .navigationTitle(model.pages.name)
        .navigationSubtitle(model.pages.heldTo == nil ? "" : phrases.settings.pagesAreEncrypted)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(phrases.settings.reloadThePage, systemImage: "arrow.clockwise") { model.reload() }
                    .keyboardShortcut("r", modifiers: .command)
                    .disabled(model.state != .shown)
                    .accessibilityIdentifier("server.pages.reload")
            }
        }
        .accessibilityIdentifier("server.pages")
    }
}
