import Domain
import Observation
import Phrasebook

/// Whether the app asks, after a long sitting of episodes with nobody
/// at the remote, if anybody is still watching. Off until somebody
/// turns it on in the settings.
@MainActor
@Observable
public final class StillWatchingModel {
    public private(set) var asks: Bool

    private let store: any StillWatchingStore
    private let log: any EventLog

    /// Asked each time something is said: this model outlives a change
    /// of the language.
    private let phrases: Phrases

    public init(store: any StillWatchingStore, log: any EventLog, phrases: @escaping Phrases = { .english }) {
        self.phrases = phrases
        self.store = store
        self.log = log
        asks = store.asks()
    }

    /// What the settings say of it, under its name.
    public var summary: String {
        phrases().settings.stillWatching(asks: asks)
    }

    /// What its button does, as the button says it.
    public var action: String {
        phrases().settings.changeStillWatching(asks: asks)
    }

    public func toggle() {
        asks.toggle()
        store.keep(asks)
        log.note("settings: after a long sitting the app \(asks ? "asks" : "does not ask") whether anybody is still watching")
    }
}
