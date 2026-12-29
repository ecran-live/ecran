import Domain
import Foundation
import Network

/// The servers of the home's network, as the system's own finder has them
/// (docs/spec/finding.md): services of the type `_ecran._tcp` in `local`.
/// What is kept of one is the address it answers at, never its host's name,
/// which the server makes up at each start.
public struct BonjourFinder: ServerFinding {
    private let log: any EventLog

    public init(log: any EventLog) {
        self.log = log
    }

    public func servers() -> AsyncStream<[FoundServer]> {
        AsyncStream { lists in
            let search = Search(log: log) { lists.yield($0) }
            lists.onTermination = { _ in search.stop() }
            search.start()
        }
    }

    /// One look through the network, on a queue of its own.
    private final class Search: @unchecked Sendable {
        private let queue = DispatchQueue(label: "finding servers")
        private let log: any EventLog
        private let tell: @Sendable ([FoundServer]) -> Void
        private var browser: NWBrowser?
        /// By name; a server whose address is not known (yet) is there too.
        private var found: [String: FoundServer] = [:]
        private var asking: [String: NWConnection] = [:]
        private var stopped = false

        init(log: any EventLog, tell: @escaping @Sendable ([FoundServer]) -> Void) {
            self.log = log
            self.tell = tell
        }

        func start() { queue.async { self.browse() } }

        func stop() {
            queue.async { [self] in
                stopped = true
                browser?.cancel()
                browser = nil
                asking.values.forEach { $0.cancel() }
                asking = [:]
            }
        }

        private func browse() {
            guard !stopped else { return }
            let browser = NWBrowser(for: .bonjour(type: "_ecran._tcp", domain: "local."), using: .tcp)
            self.browser = browser
            browser.stateUpdateHandler = { [weak self, weak browser] state in
                guard let self, let browser, browser === self.browser else { return }
                switch state {
                case .waiting(let why):
                    self.log.note("finding: the network is not looked through yet: \(why)")
                case .failed(let why):
                    self.log.note("finding: the search ended: \(why); another begins in 5 s")
                    self.browser = nil
                    self.queue.asyncAfter(deadline: .now() + 5) { self.browse() }
                default:
                    break
                }
            }
            browser.browseResultsChangedHandler = { [weak self, weak browser] results, _ in
                guard let self, let browser, browser === self.browser else { return }
                self.take(results.map(\.endpoint))
            }
            browser.start(queue: queue)
        }

        private func take(_ endpoints: [NWEndpoint]) {
            var now: [String: NWEndpoint] = [:]
            for case .service(let name, let type, let domain, let interface) in endpoints {
                now[name] = .service(name: name, type: type, domain: domain, interface: interface)
            }
            for gone in found.keys where now[gone] == nil {
                found[gone] = nil
                asking.removeValue(forKey: gone)?.cancel()
            }
            for (name, endpoint) in now where found[name] == nil {
                found[name] = FoundServer(name: name, address: nil)
                askWhere(endpoint, name: name)
            }
            say()
        }

        /// A name of the network becomes an address by a connection to it,
        /// which the system resolves: IPv4, the one the server announces.
        private func askWhere(_ endpoint: NWEndpoint, name: String) {
            let ways = NWParameters.tcp
            (ways.defaultProtocolStack.internetProtocol as? NWProtocolIP.Options)?.version = .v4
            let connection = NWConnection(to: endpoint, using: ways)
            asking[name] = connection
            connection.stateUpdateHandler = { [weak self, weak connection] state in
                guard let self, let connection, self.asking[name] === connection else { return }
                switch state {
                case .ready:
                    if case .hostPort(.ipv4(let host), let port)? = connection.currentPath?.remoteEndpoint {
                        self.found[name] = FoundServer(name: name, address: Self.address(of: host, port))
                    }
                    self.over(name, connection)
                case .failed:
                    self.over(name, connection)
                default:
                    break
                }
            }
            connection.start(queue: queue)
            // One that lost its power keeps its name on the network for a
            // while: nothing is waited for without an end.
            queue.asyncAfter(deadline: .now() + 10) { [weak self, weak connection] in
                guard let self, let connection, self.asking[name] === connection else { return }
                self.over(name, connection)
            }
        }

        private func over(_ name: String, _ connection: NWConnection) {
            asking[name] = nil
            connection.cancel()
            say()
        }

        private static func address(of host: IPv4Address, _ port: NWEndpoint.Port) -> ServerAddress? {
            let numbers = host.rawValue.map(String.init).joined(separator: ".")
            return try? ServerAddress(typed: "http://\(numbers):\(port.rawValue)")
        }

        private func say() {
            guard !stopped else { return }
            tell(found.values
                .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending })
        }
    }
}
