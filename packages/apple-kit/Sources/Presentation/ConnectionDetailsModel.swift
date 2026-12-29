import Domain
import Observation
import Phrasebook

/// Whether the connection's numbers are on the screen: the small panel
/// on the loading screen and beside the player's bar, for whoever runs
/// the server. The sentences the household reads are there either way.
/// On until somebody turns it off in the settings.
@MainActor
@Observable
public final class ConnectionDetailsModel {
    public private(set) var shows: Bool

    private let store: any ConnectionDetailsStore
    private let log: any EventLog

    /// Asked each time something is said: this model outlives a change
    /// of the language.
    private let phrases: Phrases

    public init(store: any ConnectionDetailsStore, log: any EventLog, phrases: @escaping Phrases = { .english }) {
        self.phrases = phrases
        self.store = store
        self.log = log
        shows = store.shows()
    }

    /// What the settings say of it, under its name.
    public var summary: String {
        phrases().settings.connectionDetails(shown: shows)
    }

    /// What its button does, as the button says it.
    public var action: String {
        phrases().settings.changeConnectionDetails(shown: shows)
    }

    public func toggle() {
        shows.toggle()
        store.keep(shows)
        log.note("settings: connection details \(shows ? "shown" : "hidden")")
    }
}
