import Domain
import Observation
import Phrasebook

/// Which keyboard the search is typed on: the app's own keys in a
/// typewriter's order, or the Apple TV's own in the alphabet's. The
/// app's own until somebody chooses the other in the settings.
@MainActor
@Observable
public final class SearchKeyboardModel {
    public private(set) var keyboard: SearchKeyboard

    private let store: any SearchKeyboardStore
    private let log: any EventLog

    /// Asked each time something is said: this model outlives a change
    /// of the language.
    private let phrases: Phrases

    public init(store: any SearchKeyboardStore, log: any EventLog, phrases: @escaping Phrases = { .english }) {
        self.phrases = phrases
        self.store = store
        self.log = log
        keyboard = store.keyboard()
    }

    /// What the settings say of it, under its name.
    public var summary: String {
        phrases().settings.summary(of: keyboard)
    }

    /// What its button does, as the button says it.
    public var action: String {
        phrases().settings.change(from: keyboard)
    }

    /// The other of the two.
    public func toggle() {
        keyboard = keyboard == .qwerty ? .system : .qwerty
        store.keep(keyboard)
        log.note("settings: the search is typed on \(keyboard == .qwerty ? "the app's QWERTY keys" : "the Apple TV's own keyboard")")
    }
}
