import Domain
import Foundation
import Observation
import Phrasebook

/// Which language the app speaks: the Apple TV's own where the app
/// speaks it (English where it does not), until somebody chooses one in
/// the settings; then that one, on this Apple TV, whoever watches.
///
/// Everything else gets its words from here: a screen model is given
/// `phrasebook` when it is made, and the pages are made anew when the
/// language changes, as they are for another profile.
@MainActor
@Observable
public final class LanguageModel {
    public private(set) var language: AppLanguage
    /// Somebody chose it here; false: it is the Apple TV's own.
    public private(set) var isChosen: Bool
    /// The languages to choose from, each under its own name.
    public let languages = AppLanguage.allCases

    private let store: any LanguageStore
    private let log: any EventLog
    private let server: @MainActor (AppLanguage) -> (any ServerPhrases)?
    /// The device the app runs on, as its words name it.
    private let device: Device

    /// `preferred`: the device's languages, as the system lists them.
    /// `server`: the page the server brings to the phrasebook, in a
    /// language; nothing where it is left out. `device`: the one the app
    /// runs on, which its words name; the Apple TV where it is left out.
    public init(store: any LanguageStore, log: any EventLog, preferred: [String] = Locale.preferredLanguages,
                device: Device = .appleTV,
                server: @escaping @MainActor (AppLanguage) -> (any ServerPhrases)? = { _ in nil }) {
        self.store = store
        self.log = log
        self.server = server
        self.device = device
        let kept = store.language()
        isChosen = kept != nil
        language = kept ?? AppLanguage.ofDevice(preferred: preferred)
        log.note("language: \(Self.name(language)), \(isChosen ? "chosen in the settings" : "the device's own")")
    }

    /// Everything the app says, in the language it speaks now.
    public var phrasebook: Phrasebook { Phrasebook.of(language, on: device).with(server: server(language)) }

    /// What the settings say of it, under its heading.
    public var summary: String {
        isChosen ? phrasebook.settings.languageChosen : phrasebook.settings.languageOfTheDevice
    }

    /// Kept from here on, also where it is the one the app spoke
    /// already: it no longer follows the Apple TV's.
    public func choose(_ language: AppLanguage) {
        guard language != self.language || !isChosen else { return }
        self.language = language
        isChosen = true
        store.keep(language)
        log.note("settings: the app speaks \(Self.name(language))")
    }

    /// For the log, which is English.
    private static func name(_ language: AppLanguage) -> String {
        switch language {
        case .english: return "English"
        case .romanian: return "Romanian"
        }
    }
}
