import Foundation

/// A newer version, installed by the app: the rules of it, which decide
/// everything and touch nothing.
///
/// The server fetches the image of a newer version and holds it to its
/// line of the project's signed list. Of what the server then says the app
/// takes a version alone: the file it opens is one it named itself, and
/// what is in it is run only once the system says that the team that
/// signed it is the one that signed the app that runs.
public enum Install {
    /// A release's version as the project writes one: three numbers, and of
    /// a beta its own number after them. A beta is before the stable
    /// release of its three numbers.
    public struct Version: Equatable, Sendable {
        let numbers: [Int]
        /// Nothing for a stable release.
        let beta: Int?

        public init?(_ text: String) {
            guard Reading.isVersion(text) else { return nil }
            var rest = Substring(text)
            var beta: Int?
            if let mark = text.range(of: "-beta.") {
                guard let number = Int(text[mark.upperBound...]), number >= 1 else { return nil }
                beta = number
                rest = text[..<mark.lowerBound]
            }
            let numbers = rest.split(separator: ".").compactMap { Int($0) }
            guard numbers.count == 3 else { return nil }
            self.numbers = numbers
            self.beta = beta
        }

        /// `0.0.0` is the version of no release: a build from the source.
        public var isNone: Bool { numbers == [0, 0, 0] }

        public func isAfter(_ other: Version) -> Bool {
            for (mine, theirs) in zip(numbers, other.numbers) where mine != theirs {
                return mine > theirs
            }
            switch (beta, other.beta) {
            case (nil, nil): return false
            case (nil, _): return true
            case (_, nil): return false
            case (let mine?, let theirs?): return mine > theirs
            }
        }
    }

    /// What the app finds of its own place as it starts: the folder it is
    /// in, and whether its person can change it.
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

    /// The name of the app in its folder, and in a release's image.
    public static let app = "\(Places.name).app"
    /// The name a newer app has beside the one that runs, while it is put
    /// in its place; and the one that ran, while it is taken away.
    public static let coming = ".\(Places.name) (coming).app"
    public static let going = ".\(Places.name) (going).app"

    /// Whether the app can put a newer one in its own place where it is:
    /// an app by its own name, in a folder its person can change, not on
    /// its image, and not the copy the system runs of an app that was never
    /// moved by hand.
    public static func canReplaceItself(_ spot: Spot) -> Bool {
        let parts = spot.app.split(separator: "/", omittingEmptySubsequences: true)
        guard spot.app.hasPrefix("/"), parts.last.map(String.init) == app else { return false }
        if parts.contains("AppTranslocation") { return false }
        return spot.canBeChanged && !spot.onADiskThatIsOnlyRead
    }

    /// What the server is told installs a newer version of it here
    /// (`ECRAN_INSTALLED_BY`): the image, where the app can replace itself;
    /// by hand where it cannot; and nothing by an app that is no release,
    /// or that nobody signed.
    public static func told(own: String, signed: Bool, spot: Spot) -> String? {
        guard let version = Version(own), !version.isNone, signed else { return nil }
        return canReplaceItself(spot) ? "image" : "hand"
    }

    /// The image of a newer version that the server fetched, as a file the
    /// app may open: in the folder the app itself named, under the name the
    /// app writes itself from the version. Nothing of what the server wrote
    /// is in it but a version, and only a version newer than the app's own
    /// has an image: a line that names an older one installs nothing.
    public static func image(in places: Places, newer: String, own: String) -> URL? {
        guard let newer = Version(newer).flatMap({ $0.isNone ? nil : $0 }), let own = Version(own), !own.isNone, newer.isAfter(own) else { return nil }
        return places.updates.appendingPathComponent("ecran-server-\(written(newer))-macos.dmg", isDirectory: false)
    }

    static func written(_ version: Version) -> String {
        let numbers = version.numbers.map(String.init).joined(separator: ".")
        return version.beta.map { "\(numbers)-beta.\($0)" } ?? numbers
    }

    /// What the system is asked of a newer app before anything of it is
    /// started: that Apple's own chain signed it as a Developer ID's app,
    /// for the team that signed the app that runs, under this app's own
    /// identifier. Nothing where the team or the identifier is none a
    /// signature has: a build nobody signed installs nothing.
    public static func requirement(team: String, identifier: String) -> String? {
        let letters = team.utf8.allSatisfy { ($0 >= 0x41 && $0 <= 0x5A) || ($0 >= 0x30 && $0 <= 0x39) }
        let named = identifier.utf8.allSatisfy {
            ($0 >= 0x61 && $0 <= 0x7A) || ($0 >= 0x41 && $0 <= 0x5A) || ($0 >= 0x30 && $0 <= 0x39) || $0 == 0x2E || $0 == 0x2D
        }
        guard team.utf8.count == 10, letters, !identifier.isEmpty, identifier.utf8.count <= 128, named else { return nil }
        return requirementText(team: team, identifier: identifier)
    }

    /// The requirement's words, which `tools/release.sh mac` holds a
    /// release's app to as well: a test holds the two equal.
    static func requirementText(team: String, identifier: String) -> String {
        "anchor apple generic and certificate 1[field.1.2.840.113635.100.6.2.6] exists"
            + " and certificate leaf[field.1.2.840.113635.100.6.1.13] exists"
            + " and certificate leaf[subject.OU] = \"\(team)\" and identifier \"\(identifier)\""
    }

    /// Where a newer app is put beside the one that runs, and the words the
    /// newer app's own program is started with: `install`, the app whose
    /// place it takes, and the program that must have ended first.
    public struct Plan: Equatable, Sendable {
        public let installed: URL
        public let coming: URL
        public let program: URL
        public let arguments: [String]

        public init(installed: URL, runs pid: Int32) {
            self.installed = installed
            coming = installed.deletingLastPathComponent().appendingPathComponent(Install.coming, isDirectory: true)
            program = coming.appendingPathComponent("Contents/MacOS/\(Places.name)", isDirectory: false)
            arguments = [Install.word, installed.path, String(pid)]
        }
    }

    /// The app's one word: the first it is started with, by an app that
    /// hands its place to it.
    public static let word = "install"

    /// What the app's program was asked as it started: to take the place of
    /// the app named, once the program named has ended. Nothing where the
    /// words are not those: an app that is opened.
    public struct Asked: Equatable, Sendable {
        public let installed: URL
        public let ends: Int32

        /// `arguments` without the program's own name; `runsFrom` is the
        /// app this program is in. The place taken is an app of the app's
        /// own name, in the folder this one stands in under its name of one
        /// that comes: nothing else is moved by this word.
        public init?(arguments: [String], runsFrom: URL) {
            guard arguments.count == 3, arguments[0] == Install.word, let pid = Int32(arguments[2]), pid > 1 else { return nil }
            let installed = URL(fileURLWithPath: arguments[1], isDirectory: true).standardizedFileURL
            let mine = runsFrom.standardizedFileURL
            guard arguments[1].hasPrefix("/"), installed.lastPathComponent == Install.app, mine.lastPathComponent == Install.coming,
                  installed.deletingLastPathComponent().path == mine.deletingLastPathComponent().path else { return nil }
            self.installed = installed
            ends = pid
        }
    }
}
