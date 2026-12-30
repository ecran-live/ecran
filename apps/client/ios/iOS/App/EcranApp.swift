import Domain
import EcranServer
import Networking
import Presentation
import SwiftUI

@main
struct EcranApp: App {
    /// Which way round the app may be shown: a play's page has the
    /// picture on its side (`TheScreen`).
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var dependencies = Dependencies(joining: .ecran())

    var body: some Scene {
        // One window: the library.
        WindowGroup {
            RootView()
                .environment(dependencies)
        }
        // What an iPad with a keyboard lists while ⌘ is held, and has
        // as its menu bar's menus.
        .commands { EcranCommands(dependencies: dependencies, changes: dependencies.onTheScreen.changes) }
    }
}

extension ServerJoining {
    /// An Ecran server: found on the home's network or by its address,
    /// paired with by a code, or made its owner's by its word where it
    /// has none, and spoken to over the contract. The one place that says
    /// which server the app speaks to.
    ///
    /// For a run from a terminal or from Xcode, launch arguments:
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
                AnyView(JoinServerPage(finder: finder, pairing: pairing, firstStart: firstStart, log: log, beginningAt: onCancel == nil ? begun : nil,
                                       onCancel: onCancel, onJoined: onJoined))
            },
            parted: { link, another in
                guard let server = JoinedServer(link) else { return AnyView(JoinServerPage(finder: finder, pairing: pairing, firstStart: firstStart, log: log)) }
                return AnyView(PartedPage(server: .init(address: server.address, name: server.name), another: another, finder: finder, pairing: pairing, firstStart: firstStart,
                                          log: log))
            })
    }
}
