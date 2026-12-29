import Domain
import Observation
import Phrasebook

/// The subtitles of whoever is watching, chosen away from a play: which
/// language is on by itself in a film or a series nobody chose any for,
/// and how they look (the same look the player's panel changes). Both
/// are kept for that profile and used from the next play on.
@MainActor
@Observable
public final class SubtitleStyleModel {
    public private(set) var look: SubtitleLook
    /// What the profile reads where nothing was chosen for a title.
    public private(set) var reads: SubtitleLanguage
    /// What it can be given to read: the household's languages, or none.
    public let languages = PreferredSubtitles.choices
    /// Whose look this is, where the Apple TV has more than one profile.
    public let viewer: String?
    public let sizes = SubtitleLook.Size.allCases

    private let store: any SubtitleLookStore
    private let language: any SubtitleLanguageStore
    private let log: any EventLog

    private let phrases: Phrasebook

    public init(store: any SubtitleLookStore, language: any SubtitleLanguageStore, log: any EventLog, viewer: String? = nil,
                phrases: Phrasebook = .english) {
        self.phrases = phrases
        self.store = store
        self.language = language
        self.log = log
        self.viewer = viewer
        look = store.look()
        reads = language.language()
    }

    /// "English · Medium", "Romanian · Large, on a dark background":
    /// for the button that opens the page.
    public var summary: String {
        let size = phrases.tracks.size(look.size)
        let drawn = look.hasBackground ? phrases.tracks.onADarkBackground(size) : size
        let read = reads == .off ? phrases.settings.subtitlesOffUnlessChosen : name(of: reads)
        return "\(read) · \(drawn)"
    }

    /// "English", "Romanian", "Off": a line of the page's list.
    public func name(of language: SubtitleLanguage) -> String {
        Self.name(of: language, in: phrases)
    }

    /// Read again: the player's panel may have changed the look since.
    public func refresh() {
        look = store.look()
        reads = language.language()
    }

    /// The language that is on by itself from the next play on.
    public func read(_ chosen: SubtitleLanguage) {
        guard chosen != reads else { return }
        reads = chosen
        language.keep(chosen)
        log.note(chosen == .off ? "settings: no subtitles on by themselves"
            : "settings: \(Self.name(of: chosen, in: .english)) subtitles on by themselves")
    }

    public func choose(_ size: SubtitleLook.Size) {
        var changed = look
        changed.size = size
        keep(changed)
    }

    public func setBackground(_ on: Bool) {
        var changed = look
        changed.hasBackground = on
        keep(changed)
    }

    private static func name(of language: SubtitleLanguage, in phrases: Phrasebook) -> String {
        switch language {
        case .off: return phrases.tracks.off
        case .language(let code): return phrases.languageName(of: code) ?? code
        }
    }

    private func keep(_ changed: SubtitleLook) {
        guard changed != look else { return }
        look = changed
        store.keep(changed)
        log.note("settings: subtitles drawn \(TrackWords.look(changed))")
    }
}
