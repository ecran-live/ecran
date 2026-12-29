import Foundation
import Phrasebook
import UIKit

/// What this build of the app says of itself.
enum ThisApp {
    static let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
    static let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
    static let identifier = Bundle.main.bundleIdentifier ?? "live.ecran.app"
    /// What it tells whoever it asks that it is.
    static let userAgent = "Ecran-iOS/\(version)"
    /// The app this build is to Trakt, where the watch history is
    /// shared: its client id, from `Config/Local.xcconfig`. Nil: the
    /// build names none, and nothing is shared.
    static let traktClientID: String? = (Bundle.main.infoDictionary?["TraktClientID"] as? String)
        .map { $0.trimmingCharacters(in: .whitespaces) }.flatMap { $0.isEmpty ? nil : $0 }
    /// The device as iOS names it to an app, which a server lists it
    /// under: "iPhone" or "iPad". The name its owner gave it is handed
    /// only to an app Apple granted that, and this one asks for no grant.
    @MainActor static var device: String { UIDevice.current.name }
    /// Which of the two it runs on, for the words that name it.
    @MainActor static var kind: Device { UIDevice.current.userInterfaceIdiom == .pad ? .iPad : .iPhone }
    /// Where the app keeps what it can fetch again.
    static var caches: URL { FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0] }

    /// A run that is started apart (`-apart <a name>`) keeps what it
    /// keeps under that name, beside the app's own, and begins with
    /// nothing kept: the server it joins, who watches and what they
    /// watched. It is how the app's end-to-end spec runs, so that every
    /// run of it is a first one. Nil: the app's own.
    static let apart: String? = UserDefaults.standard.string(forKey: "apart").flatMap { name in
        !name.isEmpty && name.allSatisfy { $0.isLetter || $0.isNumber } ? name : nil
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
