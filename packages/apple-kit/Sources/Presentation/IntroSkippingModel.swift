import Domain
import Observation
import Phrasebook

/// Whether intros are gone past by themselves for whoever is watching:
/// the settings' switch. Off until somebody turns it on:
/// an intro then waits for a press of "Skip intro", as it
/// always did. The player reads the same store when a play begins.
@MainActor
@Observable
public final class IntroSkippingModel {
    public private(set) var skipsByItself: Bool

    private let store: any IntroSkippingStore
    private let log: any EventLog
    /// Whose it is, for the heading and the log; nil with one profile.
    private let viewer: String?
    private let phrases: Phrasebook

    public init(store: any IntroSkippingStore, log: any EventLog, viewer: String? = nil, phrases: Phrasebook = .english) {
        self.store = store
        self.log = log
        self.viewer = viewer
        self.phrases = phrases
        skipsByItself = store.skipsByItself()
    }

    /// Over it: "Intros", or "Intros, for Ana".
    public var heading: String {
        viewer.map(phrases.settings.intros(for:)) ?? phrases.settings.intros
    }

    /// What the settings say of it, under its name.
    public var summary: String {
        phrases.settings.intros(skippedByThemselves: skipsByItself)
    }

    /// What its button does, as the button says it.
    public var action: String {
        phrases.settings.changeIntros(skippedByThemselves: skipsByItself)
    }

    public func toggle() {
        skipsByItself.toggle()
        store.keep(skipsByItself)
        log.note("settings: intros \(skipsByItself ? "are skipped by themselves" : "wait for a press of Skip intro")\(viewer.map { ", for \($0)" } ?? "")")
    }
}
