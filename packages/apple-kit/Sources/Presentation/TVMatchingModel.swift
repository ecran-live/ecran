import Domain
import Observation
import Phrasebook

/// Whether the app asks the TV set to follow each file's frame rate:
/// movement in a film is then even, and the set
/// goes dark for about three seconds each time it switches. Off until
/// somebody turns it on in the settings: the dark screen comes both
/// when a play begins and when it is left.
@MainActor
@Observable
public final class TVMatchingModel {
    public private(set) var matches: Bool

    private let store: any TVMatchingStore
    private let log: any EventLog

    /// Asked each time something is said: this model outlives a change
    /// of the language.
    private let phrases: Phrases

    public init(store: any TVMatchingStore, log: any EventLog, phrases: @escaping Phrases = { .english }) {
        self.phrases = phrases
        self.store = store
        self.log = log
        matches = store.matches()
    }

    /// What the settings say of it, under its name.
    public var summary: String {
        phrases().settings.tvMatching(matched: matches)
    }

    /// What its button does, as the button says it.
    public var action: String {
        phrases().settings.changeTVMatching(matched: matches)
    }

    public func toggle() {
        matches.toggle()
        store.keep(matches)
        log.note("settings: the TV is \(matches ? "matched" : "not matched") to what plays")
    }
}
