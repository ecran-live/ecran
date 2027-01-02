import Domain
import EcranServer
import Networking
import Presentation
import SwiftUI

@main
struct EcranApp: App {
    @State private var dependencies: Dependencies
    /// What AppKit alone tells an app: that it is asked to quit, and that
    /// it is in front again.
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    init() {
        let dependencies = Dependencies(joining: .ecran())
        _dependencies = State(initialValue: dependencies)
        ThisApp.beginApart()
        AppDelegate.root = dependencies
        // A newer version of the app is looked for from the start, under
        // whichever window shows, and under none.
        Task { await dependencies.lookForANewerVersion() }
    }

    var body: some Scene {
        // One window: the library, and a play in its place.
        Window("Ecran", id: ThisApp.window) {
            RootView()
                .environment(dependencies)
                .frame(minWidth: Layout.least.width, minHeight: Layout.least.height)
        }
        .defaultSize(width: 1180, height: 720)
        // The window's bar says no name: the side bar has the brand's
        // word, and a play its film's.
        .windowToolbarStyle(.unified(showsTitle: false))
        .commands { EcranCommands(root: dependencies, language: dependencies.language, managesAServer: dependencies.managedServer != nil) }
        // The settings, in a window of their own, as a Mac's are: the
        // system puts them under the app's own menu, with ⌘,.
        Settings {
            SettingsView()
                .environment(dependencies)
        }
        // What the app contains that others wrote, and their licences:
        // a window of its own, opened from the app's menu.
        Window(dependencies.language.phrasebook.menus.acknowledgements, id: ThisApp.acknowledgements) {
            AcknowledgementsView()
        }
        .defaultSize(width: 900, height: 620)
        // The server's own pages, which its owner manages it by: a window
        // of its own, opened from the settings and from the app's menu,
        // and by nothing else: it is not put back at the next start.
        Window(dependencies.language.phrasebook.settings.server, id: ThisApp.serverPages) {
            ServerPagesWindow()
                .environment(dependencies)
        }
        .defaultSize(width: 1100, height: 760)
        .restorationBehavior(.disabled)
    }
}

extension ServerJoining {
    /// An Ecran server: found on the home's network or by its address,
    /// paired with by a code, or made its owner's by its word where it
    /// has none, and spoken to over the contract. The one place that says
    /// which server the app speaks to.
    ///
    /// For a run from a terminal or from Xcode, two launch arguments:
    ///
    ///     -pairWith 127.0.0.1    opens the page with the code at once, for the server at that address
    ///     -forgetServer 1        begins with no server: what the Keychain keeps of one outlives the app's removal
    ///     -apart spec            keeps what the run keeps under that name, begun with nothing (`ThisApp.apart`)
    @MainActor
    static func ecran() -> ServerJoining {
        // A server answers for itself: what is sent to it goes nowhere else.
        let http = URLSessionHTTPExchange(userAgent: ThisApp.userAgent, followsRedirects: false)
        let log = Dependencies.eventLog
        let finder = BonjourFinder(log: log)
        let pairing = EcranPairing(http: http, device: ThisApp.device, log: log)
        let firstStart = EcranFirstStart(http: http, device: ThisApp.device, log: log)
        // A server can run on a Mac: the page with a code is told this
        // Mac's own addresses, read from the system and asked of nobody.
        let own = SystemAddresses()
        // A run apart begins with no server, as it begins with nothing else.
        if UserDefaults.standard.bool(forKey: "forgetServer") || ThisApp.apart != nil {
            KeychainServerStore(service: ThisApp.keychain).save(nil)
        }
        let begun = UserDefaults.standard.string(forKey: "pairWith").flatMap { try? ServerAddress(typed: $0) }
            .map { FindServerModel.Chosen(address: $0, name: nil) }
        return ServerJoining(
            ways: { _, _ in EcranWays(http: http) },
            store: { KeychainServerStore(service: $0) },
            page: { onCancel, onJoined in
                AnyView(JoinServerPage(finder: finder, pairing: pairing, firstStart: firstStart, own: own, log: log, beginningAt: onCancel == nil ? begun : nil,
                                       onCancel: onCancel, onJoined: onJoined))
            },
            parted: { link, another in
                guard let server = JoinedServer(link) else { return AnyView(JoinServerPage(finder: finder, pairing: pairing, firstStart: firstStart, own: own, log: log)) }
                return AnyView(PartedPage(server: .init(address: server.address, name: server.name), another: another, finder: finder, pairing: pairing, firstStart: firstStart,
                                          own: own, log: log))
            })
    }
}
