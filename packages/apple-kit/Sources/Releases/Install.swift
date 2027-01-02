import Foundation

/// A newer version of Ecran for a Mac, installed by the app's own
/// installer: the rules of it, which decide everything and touch nothing.
///
/// The app is in the sandbox and cannot write where it is installed. The
/// installer, a program of the app's own inside it, is outside the
/// sandbox, and trusts nothing the app says: it is handed a list, its
/// signature and an image's bytes, and holds each itself. The list is the
/// project's by its signature; the image is the list's by its line; the
/// version is newer than the one installed; and the app in the image is
/// run only once the system says that the team that signed it is the one
/// that signed the installer that runs.
public enum Install {
    /// The name of the app in its folder, and in a release's image.
    public static let app = "Ecran.app"
    /// The name a newer app has beside the one that is installed, while it
    /// is put in its place; and the one that was installed, while it is
    /// taken away.
    public static let coming = ".Ecran (coming).app"
    public static let going = ".Ecran (going).app"
    /// The installer in an app: its program, and where its bundle is.
    public static let program = "EcranInstaller"
    public static let service = "Contents/XPCServices/\(program).xpc"
    /// What an installer's identifier ends with, after the app's own.
    public static let ending = ".installer"
    /// The key of a bundle that says its version whole: the system's own
    /// two say three numbers, so two betas say the same there. A
    /// release's build writes it; an app built from the repository has
    /// none, and is the version of no release.
    public static let versionKey = "EcranVersion"

    /// The name of the image of a version, as a release's list names it.
    /// The installer writes it itself from the list's version, and takes
    /// the list's line of that very name.
    public static func image(of version: ReleaseVersion) -> String {
        "ecran-\(version)-macos.dmg"
    }

    /// The line of a list that is installed over a version: the list held
    /// to its signature by the project's keys, read, of a version newer
    /// than the one installed, and naming the image of its own version.
    /// Nothing of a list that is not signed is read as a list.
    public static func line(of list: Data, signature: Data, by keys: [ReleaseKey] = ReleaseKeys.projects, over installed: ReleaseVersion) throws(NotInstalled) -> (version: ReleaseVersion, file: ReleaseFile) {
        guard !installed.isNone else { throw .noRelease }
        guard ReleaseSignature.holds(list, signature: signature, by: keys, for: Release.namespace), let release = Release(list) else { throw .notTheProjects }
        guard release.version.isAfter(installed) else { throw .notNewer }
        guard let file = release.file(named: image(of: release.version)) else { throw .noImage }
        return (release.version, file)
    }

    /// What the installer finds of the app's place: the folder it is in,
    /// and whether its person can change it.
    public struct Spot: Equatable, Sendable {
        /// The app itself, as a path.
        public var app: String
        /// The app's folder and the app can be written by whoever runs it.
        public var canBeChanged: Bool
        /// The disk the app is on takes no writing: its image, opened.
        public var onADiskThatIsOnlyRead: Bool

        public init(app: String, canBeChanged: Bool, onADiskThatIsOnlyRead: Bool) {
            self.app = app
            self.canBeChanged = canBeChanged
            self.onADiskThatIsOnlyRead = onADiskThatIsOnlyRead
        }
    }

    /// Whether a newer app can be put in the place of this one where it
    /// is: an app by its own name, in a folder its person can change, not
    /// on its image, and not the copy the system runs of an app that was
    /// never moved by hand.
    public static func canReplaceItself(_ spot: Spot) -> Bool {
        let parts = spot.app.split(separator: "/", omittingEmptySubsequences: true)
        guard spot.app.hasPrefix("/"), parts.last.map(String.init) == app else { return false }
        if parts.contains("AppTranslocation") { return false }
        return spot.canBeChanged && !spot.onADiskThatIsOnlyRead
    }

    /// How an app stands with a newer version of itself where it is.
    public enum Here: String, Sendable {
        /// A newer version is installed here, by the installer.
        case installs
        /// A newer version is told of and not installed: the app cannot be
        /// replaced where it is.
        case tells
        /// The app is no release, or nobody signed it: nothing is asked.
        case nothing
    }

    /// How an app of a version stands, by who signed it and where it is.
    public static func here(own: ReleaseVersion, signed: Bool, spot: Spot) -> Here {
        guard !own.isNone, signed else { return .nothing }
        return canReplaceItself(spot) ? .installs : .tells
    }

    /// The app's identifier, by its installer's: what the installer was
    /// signed under, without its ending.
    public static func app(ofInstaller identifier: String) -> String? {
        guard identifier.hasSuffix(ending), identifier.count > ending.count else { return nil }
        return String(identifier.dropLast(ending.count))
    }

    /// What the system is asked of a newer app, and of the installer in
    /// it, before anything of it is started: that Apple's own chain signed
    /// it as a Developer ID's, for the team that signed the installer that
    /// runs, under the identifier given. Nothing where the team or the
    /// identifier is none a signature has: a build nobody signed installs
    /// nothing.
    public static func requirement(team: String, identifier: String) -> String? {
        let letters = team.utf8.allSatisfy { ($0 >= 0x41 && $0 <= 0x5A) || ($0 >= 0x30 && $0 <= 0x39) }
        let named = identifier.utf8.allSatisfy {
            ($0 >= 0x61 && $0 <= 0x7A) || ($0 >= 0x41 && $0 <= 0x5A) || ($0 >= 0x30 && $0 <= 0x39) || $0 == 0x2E || $0 == 0x2D
        }
        guard team.utf8.count == 10, letters, !identifier.isEmpty, identifier.utf8.count <= 128, named else { return nil }
        return requirementText(team: team, identifier: identifier)
    }

    /// The requirement's words, which `tools/release.sh` holds a release's
    /// app to as well: a test holds the two equal.
    static func requirementText(team: String, identifier: String) -> String {
        "anchor apple generic and certificate 1[field.1.2.840.113635.100.6.2.6] exists"
            + " and certificate leaf[field.1.2.840.113635.100.6.1.13] exists"
            + " and certificate leaf[subject.OU] = \"\(team)\" and identifier \"\(identifier)\""
    }

    /// Where a newer app is put beside the installed one, and the words
    /// the newer app's own installer is started with: `install`, the app
    /// whose place it takes, the program that must have ended first, and
    /// whether what then stands there is opened.
    public struct Plan: Equatable, Sendable {
        public let installed: URL
        public let coming: URL
        public let program: URL
        public let arguments: [String]

        public init(installed: URL, runs pid: Int32, opens: Bool) {
            self.installed = installed
            coming = installed.deletingLastPathComponent().appendingPathComponent(Install.coming, isDirectory: true)
            program = coming.appendingPathComponent("\(Install.service)/Contents/MacOS/\(Install.program)", isDirectory: false)
            arguments = [Install.word, installed.path, String(pid), opens ? Install.opens : Install.leaves]
        }
    }

    /// The installer's one word: the first it is started with, by an older
    /// installer that hands its app's place to this one's.
    public static let word = "install"
    /// The word's last: the app is opened once it stands there, after a
    /// press; or left, after a quit.
    public static let opens = "open"
    public static let leaves = "leave"

    /// What the installer's program was asked as it started: to put its
    /// app in the place of the one named, once the program named has
    /// ended. Nothing where the words are not those: then it is the
    /// service the app asks.
    public struct Asked: Equatable, Sendable {
        public let installed: URL
        public let ends: Int32
        public let opens: Bool

        /// `arguments` without the program's own name; `runsFrom` is the
        /// app this installer is in. The place taken is an app of the
        /// app's own name, in the folder this one stands in under its name
        /// of one that comes: nothing else is moved by this word.
        public init?(arguments: [String], runsFrom: URL) {
            guard arguments.count == 4, arguments[0] == Install.word, let pid = Int32(arguments[2]), pid > 1,
                  arguments[3] == Install.opens || arguments[3] == Install.leaves else { return nil }
            let installed = URL(fileURLWithPath: arguments[1], isDirectory: true).standardizedFileURL
            let mine = runsFrom.standardizedFileURL
            guard arguments[1].hasPrefix("/"), installed.lastPathComponent == Install.app, mine.lastPathComponent == Install.coming,
                  installed.deletingLastPathComponent().path == mine.deletingLastPathComponent().path else { return nil }
            self.installed = installed
            ends = pid
            opens = arguments[3] == Install.opens
        }
    }
}

/// Why a newer version was not installed: one word each, which the app has
/// the sentence for. None names a file or a folder of the machine's.
public enum NotInstalled: String, Error, Equatable, Sendable, CaseIterable {
    /// The app cannot be replaced where it is.
    case notHere = "not-here"
    /// Nobody signed the app that runs, or no team did.
    case notSigned = "not-signed"
    /// The app that runs is no release.
    case noRelease = "no-release"
    /// The list is not signed by a key of the project's, or is no list.
    case notTheProjects = "not-the-projects"
    /// The list's version is not newer than the one installed.
    case notNewer = "not-newer"
    /// The list names no image of its version.
    case noImage = "no-image"
    /// The bytes handed over are not the file the list's line names.
    case notTheImage = "not-the-image"
    case notOpened = "not-opened"
    case noAppInIt = "no-app-in-it"
    case notCopied = "not-copied"
    /// The system does not say that the newer app is signed by whoever
    /// signed this one.
    case notSignedAsThisOne = "not-signed-as-this-one"
    case notStarted = "not-started"
}

#if os(macOS)
/// What the app asks its installer. The installer answers what it finds
/// itself: where the app is, who signed it, which version it is.
@objc public protocol InstallerAsking {
    /// How the app stands with a newer version where it is: an
    /// `Install.Here`'s word.
    func here(reply: @escaping @Sendable (String) -> Void)
    /// A newer version, to be put in the app's place once the app has
    /// ended: a list, its signature, and the image as a file that is
    /// open. The answer is nothing where the newer app now waits for this
    /// one to end, and else a `NotInstalled`'s word.
    func install(list: Data, signature: Data, image: FileHandle, opens: Bool, reply: @escaping @Sendable (String?) -> Void)
}
#endif
