import Domain
import Observation
import Phrasebook

/// The page that finds a server: those of the home's network by their
/// names, and an address typed where the one wanted is not among them. A
/// server is asked what it is before it is taken; which one it is, the
/// pairing then proves.
@MainActor
@Observable
public final class FindServerModel {
    /// The server to pair with.
    public struct Chosen: Equatable, Sendable {
        public let address: ServerAddress
        public let name: String?
        /// What the pages call it: its name, or its address.
        public var called: String { name ?? address.shown }

        public init(address: ServerAddress, name: String?) {
            self.address = address
            self.name = name
        }
    }

    public private(set) var servers: [FoundServer] = []
    /// What is being asked, in words; nil: nothing is.
    public private(set) var asking: String?
    /// Why the last one chosen was not taken.
    public private(set) var problem: String?
    /// The network was looked through for a moment: a page with no server
    /// by then says so, and one found later leaves the focus where it is.
    public private(set) var hasSettled = false

    private let finder: any ServerFinding
    private let pairing: any ServerPairing
    private let log: any EventLog
    private let phrases: Phrasebook
    private let settle: @Sendable () async -> Void

    public init(finder: any ServerFinding, pairing: any ServerPairing, log: any EventLog, phrases: Phrasebook = .english,
                settle: @escaping @Sendable () async -> Void = { try? await Task.sleep(for: .seconds(2)) }) {
        self.finder = finder
        self.pairing = pairing
        self.log = log
        self.phrases = phrases
        self.settle = settle
    }

    /// For as long as the page shows.
    public func look() async {
        let settling = Task { [weak self, settle] in
            await settle()
            guard !Task.isCancelled else { return }
            self?.hasSettled = true
        }
        defer { settling.cancel() }
        for await list in finder.servers() {
            if list.count != servers.count { log.note("finding: \(list.count) server(s) on the network") }
            servers = list
        }
    }

    /// One of the list, pressed. Nil: it is not taken, and the page says
    /// why (`problem`).
    public func choose(_ server: FoundServer) async -> Chosen? {
        guard asking == nil else { return nil }
        guard let address = server.address else {
            problem = phrases.setup.noServer(at: server.name)
            return nil
        }
        return await ask(Chosen(address: address, name: server.name))
    }

    /// An address, as it was typed.
    public func choose(typed: String) async -> Chosen? {
        guard asking == nil else { return nil }
        do {
            return await ask(Chosen(address: try ServerAddress(typed: typed), name: nil))
        } catch {
            switch error {
            case .notAnAddress: problem = phrases.setup.notAnAddress
            case .needsHTTPS(let host): problem = phrases.setup.needsHTTPS(host)
            }
            return nil
        }
    }

    private func ask(_ chosen: Chosen) async -> Chosen? {
        problem = nil
        asking = phrases.setup.asking(chosen.called)
        defer { asking = nil }
        do {
            try await pairing.look(at: chosen.address)
            return Task.isCancelled ? nil : chosen
        } catch is CancellationError {
            return nil
        } catch {
            let fault = error as? JoiningFault ?? .noServer
            log.note("joining: \(chosen.address.shown) was not taken: \(fault)")
            switch fault {
            case .noServer: problem = phrases.setup.noServer(at: chosen.called)
            case .speaksAnother: problem = phrases.setup.speaksAnother(at: chosen.called)
            case .notByThatName: problem = phrases.setup.notByThatName(chosen.address.shown)
            }
            return nil
        }
    }
}
