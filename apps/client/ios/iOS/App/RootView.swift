import Domain
import Presentation
import SwiftUI

/// The page that joins a server until there is one; the app after, for
/// whoever watched last. Where the server took this device back, the
/// page that says so and pairs it again.
struct RootView: View {
    @Environment(Dependencies.self) private var dependencies
    @Environment(\.scenePhase) private var phase
    @Environment(\.horizontalSizeClass) private var across
    @Environment(\.verticalSizeClass) private var down
    @Environment(\.openURL) private var openURL
    /// Whether the settings are open. Kept here, over the library: a
    /// language or a server chosen in them makes the library anew, and
    /// the settings stay where they were.
    @State private var settings = false
    /// The server's own pages, over the app, after a first start from
    /// this device: they begin at the page where the server's owner is
    /// made.
    @State private var owning: ServerPagesModel?

    var body: some View {
        // Where the library has the side bar the settings are a sheet.
        let hasASideBar = Layout.hasASideBar(across: across, down: down)
        Group {
            if let link = dependencies.session.link {
                // Another link is another server, another profile
                // another history, another language other words on
                // every page: start over.
                MainView(link: link, settings: $settings, opensAt: settings && !hasASideBar ? [.settings] : [])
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
        .background(Brand.ground.ignoresSafeArea())
        .environment(\.phrases, dependencies.language.phrasebook)
        .sheet(isPresented: Binding(get: { settings && hasASideBar && dependencies.session.link != nil },
                                    set: { settings = $0 })) {
            SettingsSheet { settings = false }
                .environment(dependencies)
                .environment(\.phrases, dependencies.language.phrasebook)
                .tint(Brand.accent)
                .preferredColorScheme(.dark)
        }
        .fullScreenCover(isPresented: Binding(get: { owning != nil }, set: { if !$0 { owning = nil } })) {
            if let owning {
                ServerPagesCover(model: owning) { self.owning = nil }
                    .environment(\.phrases, dependencies.language.phrasebook)
                    .tint(Brand.accent)
                    .preferredColorScheme(.dark)
            }
        }
        // A word that was proved: the server's page, where its owner is
        // made, comes over the library, and "Done" there is the library.
        // Where the settings were the way to it they are closed first,
        // and given the moment their sheet takes to go: iOS shows one
        // thing over a page at a time.
        .task(id: dependencies.hasPagesToBeginAt) {
            guard dependencies.hasPagesToBeginAt else { return }
            if settings {
                settings = false
                try? await Task.sleep(for: .milliseconds(700))
            }
            owning = dependencies.serverPagesModel { openURL($0) }
        }
        // The pages are a server's while the app has that one.
        .onChange(of: dependencies.managedServer) { _, now in
            if now?.store != owning?.pages.store { owning = nil }
        }
        // A server that is forgotten takes the settings with it: the
        // next one's library opens at its home.
        .onChange(of: dependencies.session.link == nil) { _, none in
            if none { settings = false }
        }
        // At the start, and whenever the server is another or none: what
        // the pages of a server that was left kept here goes with it.
        .task(id: dependencies.pagesStore) { await dependencies.keepOnlyThePagesOfThisServer() }
        .onChange(of: phase) { before, now in
            // The app is in front again: a server another one answered
            // for is looked for once more.
            if now == .active, before != .active { dependencies.session.lookAgain() }
        }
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
