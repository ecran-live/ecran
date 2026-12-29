import Domain
import Presentation
import SwiftUI

/// The page that joins a server until there is one; the app after, for
/// whoever watched last. Where the server took this Mac back, the page
/// that says so and pairs it again.
struct RootView: View {
    @Environment(Dependencies.self) private var dependencies
    @Environment(\.scenePhase) private var phase

    var body: some View {
        Group {
            if let link = dependencies.session.link {
                // Another link is another server, another profile
                // another history, another language other words on
                // every page: start over.
                MainView(link: link)
                    .id(Watching(link: link, profile: dependencies.profiles.current.id, language: dependencies.language.language))
            } else if let parted = dependencies.session.parted, let page = dependencies.partedPage(parted, another: false) {
                page
            } else if let strange = dependencies.session.strange, let page = dependencies.partedPage(strange, another: true) {
                page
            } else {
                dependencies.joiningPage(onCancel: nil, onJoined: {})
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Brand.ground)
        .environment(\.phrases, dependencies.language.phrasebook)
        .onChange(of: phase) { before, now in
            // The app is in front again: a server another one answered
            // for is looked for once more.
            if now == .active, before != .active { dependencies.session.lookAgain() }
        }
        // At the start, and whenever the server is another or none: what
        // the pages of a server that was left kept here goes with it.
        .task(id: dependencies.pagesStore) { await dependencies.keepOnlyThePagesOfThisServer() }
        .tint(Brand.accent)
        .preferredColorScheme(.dark)
    }

    /// What the app's pages are built for: one server, one profile,
    /// one language.
    private struct Watching: Hashable {
        let link: ServerLink
        let profile: String
        let language: AppLanguage
    }
}
