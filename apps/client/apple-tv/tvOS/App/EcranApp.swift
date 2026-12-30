import Domain
import EcranServer
import Networking
import Presentation
import SwiftUI

@main
struct EcranApp: App {
    @State private var dependencies = Dependencies(options: .fromLaunchArguments(), joining: .ecran())

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(dependencies)
        }
    }
}

extension ServerJoining {
    /// An Ecran server: found on the home's network or by its address,
    /// paired with by a code, and spoken to over the contract. The one place
    /// that says which server the app speaks to.
    ///
    /// For a run from a Mac, two launch arguments:
    ///
    ///     -pairWith 127.0.0.1    opens the page with the code at once, for the server at that address
    ///     -forgetServer 1        begins with no server: what the Keychain keeps of one outlives the app's removal
    @MainActor
    static func ecran() -> ServerJoining {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
        // A server answers for itself: what is sent to it goes nowhere else.
        let http = URLSessionHTTPExchange(userAgent: "Ecran-tvOS/\(version)", followsRedirects: false)
        let log = Dependencies.eventLog
        let finder = BonjourFinder(log: log)
        let pairing = EcranPairing(http: http, device: UIDevice.current.name, log: log)
        // Asked where a server stands with its owner, and nothing else:
        // an Apple TV proves no word.
        let firstStart = EcranFirstStart(http: http, device: UIDevice.current.name, log: log)
        if UserDefaults.standard.bool(forKey: "forgetServer"), let service = Bundle.main.bundleIdentifier {
            KeychainServerStore(service: service).save(nil)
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
            launched: { _, _ in nil },
            parted: { link, another in
                guard let server = JoinedServer(link) else { return AnyView(JoinServerPage(finder: finder, pairing: pairing, firstStart: firstStart, log: log)) }
                return AnyView(PartedPage(server: .init(address: server.address, name: server.name), another: another, finder: finder, pairing: pairing, firstStart: firstStart,
                                          log: log))
            })
    }
}
