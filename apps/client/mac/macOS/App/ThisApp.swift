import Foundation
import Releases

/// What this build of the app says of itself.
enum ThisApp {
    static let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
    static let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
    static let identifier = Bundle.main.bundleIdentifier ?? "live.ecran.app"
    /// What it tells whoever it asks that it is.
    static let userAgent = "Ecran-macOS/\(version)"
    /// The app this build is to Trakt, where the watch history is
    /// shared: its client id, from `Config/Local.xcconfig`. Nil: the
    /// build names none, and nothing is shared.
    static let traktClientID: String? = (Bundle.main.infoDictionary?["TraktClientID"] as? String)
        .map { $0.trimmingCharacters(in: .whitespaces) }.flatMap { $0.isEmpty ? nil : $0 }
    /// The Mac by the name its owner gave it, which a server lists the device under.
    static var device: String { Host.current().localizedName ?? "Mac" }
    /// Where the app keeps what it can fetch again.
    static var caches: URL { FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0] }

    /// A run that is started apart (`-apart <a name>`) keeps what it
    /// keeps under that name, beside the app's own, and begins with
    /// nothing kept: the server it joins, who watches and what they
    /// watched. It is how the app's end-to-end spec runs, so that a spec
    /// neither reads nor changes what whoever uses this Mac has there.
    /// Nil: the app's own.
    static let apart: String? = UserDefaults.standard.string(forKey: "apart").flatMap { name in
        !name.isEmpty && name.allSatisfy { $0.isLetter || $0.isNumber } ? name : nil
    }

    /// The version whole, as a release's build writes it into the bundle
    /// (`EcranVersion`): the system's own two keys say three numbers, so
    /// two betas say the same there. The version of no release where the
    /// bundle says none, as a build from the repository does; and in a run
    /// apart, which asks nobody whether a newer version is out.
    static let release: ReleaseVersion = {
        guard apart == nil, let written = Bundle.main.infoDictionary?[Install.versionKey] as? String else { return .none }
        return ReleaseVersion(written) ?? .none
    }()

    /// Where a newer version's image is kept: a folder of the app's
    /// caches, since it can be fetched again. A run apart has its own.
    static var updates: URL { caches.appendingPathComponent(apart.map { "updates-\($0)" } ?? "updates", isDirectory: true) }

    /// The installer inside the app, as the system knows its service: by
    /// the app's identifier and its ending.
    static let installer = identifier + Install.ending

    /// The name of the app's one window, under which the system keeps
    /// where the window was and how its side bar stood. A run apart has
    /// a name of its own for it, so that it neither opens as the app
    /// was left nor leaves the app as the run ended.
    static let window = apart.map { "main-\($0)" } ?? "main"

    /// The name of the window that says what the app contains that
    /// others wrote.
    static let acknowledgements = "acknowledgements"
    /// The window of the server's own pages.
    static let serverPages = "server-pages"

    /// What the system kept of a run apart's window is forgotten as the
    /// next one begins: before the window is made.
    static func beginApart() {
        guard apart != nil else { return }
        let kept = UserDefaults.standard
        for key in kept.dictionaryRepresentation().keys where key.contains(window) {
            kept.removeObject(forKey: key)
        }
    }

    /// The name the Keychain keeps the app's items under.
    static let keychain = apart.map { "\(identifier).\($0)" } ?? identifier

    /// Where the app's preferences are kept. A run apart has its own,
    /// emptied as it begins. The composition root's, which is the main
    /// actor's: the stores it hands this to are each safe by themselves.
    @MainActor static let defaults: UserDefaults = {
        guard let apart else { return .standard }
        let name = "\(identifier).\(apart)"
        guard let own = UserDefaults(suiteName: name) else { return .standard }
        own.removePersistentDomain(forName: name)
        return own
    }()
}
