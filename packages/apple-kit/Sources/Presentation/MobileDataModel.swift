import Domain
import Observation
import Phrasebook

/// Whether a film is played over mobile data, on a device that has
/// any: the question before a play, and the switch in the settings that
/// keeps its answer.
///
/// "Mobile data" is what the device's system calls an expensive way to
/// the network: its own mobile data, or another phone's hotspot. The
/// question is put when a play begins there, never in a film's middle:
/// a play that lost its Wi-Fi goes on, and so does the episode that
/// follows one by itself. **"Play" is kept**: the switch goes on and
/// nothing is asked again. **"Not now" keeps nothing**: a no that was
/// kept would leave a Play that does nothing, so the next play asks
/// again.
@MainActor
@Observable
public final class MobileDataModel {
    /// The switch: films play over mobile data without a question.
    public private(set) var plays: Bool
    /// The play that waits for an answer; nil: nothing is asked.
    public private(set) var asked: PlayIntent?

    private let store: any MobileDataStore
    private let path: any NetworkPath
    private let log: any EventLog

    /// Asked each time something is said: this model outlives a change
    /// of the language.
    private let phrases: Phrases

    public init(store: any MobileDataStore, path: any NetworkPath, log: any EventLog, phrases: @escaping Phrases = { .english }) {
        self.phrases = phrases
        self.store = store
        self.path = path
        self.log = log
        plays = store.plays()
    }

    /// What the settings say of it, under its name.
    public var summary: String {
        phrases().settings.mobileData(plays: plays)
    }

    public func toggle() {
        plays.toggle()
        store.keep(plays)
        log.note("settings: before a film is played over mobile data the app \(plays ? "does not ask" : "asks")")
    }

    /// Somebody asked for a play. The same play, where it may begin at
    /// once; nil where the question is put first, and the play waits
    /// for its answer (`asked`).
    public func begin(_ intent: PlayIntent) -> PlayIntent? {
        guard !plays, path.isExpensive() else { return intent }
        asked = intent
        log.note("play: not on Wi-Fi: asked before anything is played over mobile data")
        return nil
    }

    /// "Play": the answer is kept, and the play that waited begins.
    public func play() -> PlayIntent? {
        guard let intent = asked else { return nil }
        asked = nil
        plays = true
        store.keep(true)
        log.note("play: played over mobile data on somebody's word, which is kept: nothing is asked again")
        return intent
    }

    /// "Not now": nothing plays and nothing is kept.
    public func notNow() {
        guard asked != nil else { return }
        asked = nil
        log.note("play: not played over mobile data; the next play asks again")
    }
}
