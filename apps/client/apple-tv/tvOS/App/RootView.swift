import Domain
import Presentation
import SwiftUI

/// The page that joins a server until there is one; the app after, for
/// whoever watched last. Where the server took this Apple TV back, the
/// page that says so and pairs it again.
struct RootView: View {
    @Environment(Dependencies.self) private var dependencies
    /// The launch's pages and tab were opened: they are for the first
    /// start only, not for the pages built again for another profile.
    @State private var hasOpened = false
    /// The language the pages on the screen were made in.
    @State private var spoken: AppLanguage?
    @Environment(\.scenePhase) private var phase

    var body: some View {
        Group {
            if let link = dependencies.session.link {
                // Another link is another server, another profile
                // another history, another language other words on
                // every page: start over.
                MainView(link: link, opening: hasOpened ? [] : dependencies.options.open, on: landing)
                    .id(Watching(link: link, profile: dependencies.profiles.current.id, language: language))
                    .onAppear { hasOpened = true }
            } else if let parted = dependencies.session.parted, let page = dependencies.partedPage(parted, another: false) {
                page
            } else if let strange = dependencies.session.strange, let page = dependencies.partedPage(strange, another: true) {
                page
            } else {
                dependencies.joiningPage(onCancel: nil, onJoined: {})
            }
        }
        .environment(\.phrases, dependencies.language.phrasebook)
        .onAppear { spoken = language }
        .onChange(of: language) { spoken = language }
        .onChange(of: phase) { before, now in
            // Back from the home screen, not from a panel over the app.
            if now != .background, before == .background { dependencies.session.lookAgain() }
        }
        .tint(Brand.accent)
        .preferredColorScheme(.dark)
    }

    private var language: AppLanguage { dependencies.language.language }

    /// Where the pages open. The language is changed in the settings,
    /// and whoever changed it stays there to see it change.
    private var landing: AppSection {
        guard hasOpened else { return dependencies.options.section }
        return spoken != nil && spoken != language ? .settings : .home
    }

    /// What the app's pages are built for: one server, one profile,
    /// one language.
    private struct Watching: Hashable {
        let link: ServerLink
        let profile: String
        let language: AppLanguage
    }
}
