import Presentation
import SwiftUI

/// The server's own pages, over the whole screen ("Manage this server…"
/// in the settings): the pages are the server's, drawn by it, and shown
/// here encrypted and held to the key this device was handed when it was
/// paired. Over them the server's name, the way out and the one button
/// that asks for the page again. Where they began at the page the
/// server's owner is made at, the app says a line of its own over that
/// page, about a password manager.
///
/// The pages lay themselves out by the room they have, a phone's or an
/// iPad's, and have their own ways about: this page adds none.
struct ServerPagesCover: View {
    let model: ServerPagesModel
    let done: () -> Void
    @Environment(\.phrases) private var phrases

    var body: some View {
        NavigationStack {
            ZStack {
                Brand.ground.ignoresSafeArea()
                VStack(spacing: 0) {
                    if let line = model.saysOverThePage {
                        Text(line)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .frame(maxWidth: .infinity)
                            .accessibilityIdentifier("server.pages.line")
                    }
                    // Within the screen's safe part: the pages' own bar
                    // of tabs stands clear of the screen's foot.
                    ServerPagesWeb(model: model, asked: model.asked, reloads: model.reloads)
                }
                switch model.state {
                case .opening:
                    Brand.ground.ignoresSafeArea()
                    ProgressView()
                case .shown:
                    EmptyView()
                case let .failed(sentence):
                    Brand.ground.ignoresSafeArea()
                    VStack(spacing: 16) {
                        Text(sentence)
                            .font(.title3)
                            .multilineTextAlignment(.center)
                            .accessibilityIdentifier("server.pages.failed")
                        Button(phrases.common.tryAgain) { model.again() }
                            .buttonStyle(.borderedProminent)
                            .accessibilityIdentifier("server.pages.again")
                    }
                    .padding()
                }
            }
            .navigationTitle(model.pages.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Brand.ground, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(phrases.settings.doneWithThePages, action: done)
                        .accessibilityIdentifier("server.pages.done")
                }
                ToolbarItem(placement: .primaryAction) {
                    Button(phrases.settings.reloadThePage, systemImage: "arrow.clockwise") { model.reload() }
                        .disabled(model.state != .shown)
                        .accessibilityIdentifier("server.pages.reload")
                }
            }
        }
        .accessibilityIdentifier("server.pages")
    }
}
