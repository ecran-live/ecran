import Foundation

// What an app that asks for its own updates reaches everything through:
// the feed, where a newer version's image is kept, what was chosen and
// held, and the installer. Each is an adapter's to be; the rules are
// `UpdateFeed`, `Updates` and `Install`.

/// What somebody chose of the updates of the app on this device. It is
/// the device's own: told to no server, and following no person.
public struct UpdateChoice: Equatable, Sendable {
    /// What to be told of, and which releases are followed.
    public var check: UpdateCheck
    public var channel: UpdateChannel
    /// A newer version's file is fetched by itself, once it is told of;
    /// else on a press alone.
    public var fetches: Bool
    /// A version that was fetched is installed when the app is quit
    /// anyway; else on a press alone.
    public var installsAtQuit: Bool

    public init(check: UpdateCheck, channel: UpdateChannel, fetches: Bool, installsAtQuit: Bool) {
        self.check = check
        self.channel = channel
        self.fetches = fetches
        self.installsAtQuit = installsAtQuit
    }

    /// What stands until somebody chooses: every release of the kind the
    /// app is itself, so one that began as a beta follows the betas;
    /// fetched by itself, and installed at a quit.
    public static func first(for own: ReleaseVersion) -> UpdateChoice {
        UpdateChoice(check: .all, channel: own.kind, fetches: true, installsAtQuit: true)
    }
}

/// The update feed, asked. Its one adapter says what the app is and
/// nothing of who asks; what it gives is read by `UpdateFeed.read` and by
/// nobody before it.
public protocol UpdateFeedAsking: Sendable {
    /// What the feed gives at the address of a kind, as it came: nothing
    /// where it says that it has no release of the kind.
    func list(of kind: UpdateChannel) async throws(NotHeard) -> Data?
    /// A file of a release, handed on as it comes: never a byte more than
    /// its line says. A failure of `into` is the file not kept.
    func file(_ file: ReleaseFile, of version: ReleaseVersion, into: @escaping @Sendable (Data) throws -> Void) async throws(NotFetched)
}

/// Where a newer version's image is kept on the device: one file at the
/// most, under the release's own name for it.
public protocol UpdateImages: Sendable {
    /// The size and the SHA-256 of the file kept under this name, read
    /// from its bytes as they stand now; nothing where there is none.
    func kept(_ name: String) -> (size: Int64, sha256: String)?
    /// A file that comes, under no release's name; whatever was there
    /// before it goes.
    func begin() throws -> any ComingImage
    /// The file kept under this name, open for reading.
    func open(_ name: String) -> FileHandle?
    /// Takes away whatever is kept. Whether nothing is left.
    @discardableResult func empty() -> Bool
}

/// A file as it comes: written to, and given a release's name only by
/// whoever held its size and its hash to the list's line.
public protocol ComingImage: Sendable {
    func write(_ bytes: Data) throws
    /// Ends the writing: the size and the SHA-256 of what was written.
    func end() throws -> (size: Int64, sha256: String)
    func keep(as name: String) throws
}

/// What an app keeps of its updates from one run to the next.
public protocol UpdateKeeping: Sendable {
    /// What was chosen; nothing until somebody chose.
    func choice() -> UpdateChoice?
    func keep(_ choice: UpdateChoice)
    /// What the feed gave of a kind, as it was last held: a list and its
    /// signature's lines, as they came. It is read again, and held again,
    /// by whoever takes it from here.
    func answer(of kind: UpdateChannel) -> Data?
    func keep(_ answer: Data?, of kind: UpdateChannel)
    /// When the feed was last asked.
    func asked() -> UpdateAsk?
    func keep(_ asked: UpdateAsk)
    /// The version that was last to be installed as the app was quit, and
    /// how that ask of the installer ended.
    func quit() -> QuitInstall?
    func keep(_ quit: QuitInstall?)
}

/// A version that was to be installed as the app was quit: the one try by
/// itself that a version has.
public struct QuitInstall: Equatable, Sendable {
    public var version: ReleaseVersion
    /// How the ask of the installer ended; nothing where the app ended
    /// before it was answered.
    public var answer: InstallAnswer?

    public init(version: ReleaseVersion, answer: InstallAnswer? = nil) {
        self.version = version
        self.answer = answer
    }
}

/// How an ask of the installer ended.
public enum InstallAnswer: Equatable, Sendable {
    /// The newer app now waits for this one to end.
    case waits
    /// The installer's own word for why not.
    case not(NotInstalled)
    /// The installer did not answer: it could not be reached, or said a
    /// word this app does not know.
    case silent

    /// As it is kept: one word.
    public var word: String {
        switch self {
        case .waits: "waits"
        case .not(let why): why.rawValue
        case .silent: "silent"
        }
    }

    public init?(word: String) {
        switch word {
        case "waits": self = .waits
        case "silent": self = .silent
        default:
            guard let why = NotInstalled(rawValue: word) else { return nil }
            self = .not(why)
        }
    }

    /// What the installer's own answer means: nothing where the newer app
    /// now waits, and else one of its words.
    public init(answered word: String?) {
        guard let word else { self = .waits; return }
        self = NotInstalled(rawValue: word).map(InstallAnswer.not) ?? .silent
    }
}

public extension Install {
    /// What the installer is handed: a release's list, its signature, and
    /// the image as a file that is open for reading. The installer holds
    /// each itself.
    struct Handed: @unchecked Sendable {
        public let list: Data
        public let signature: Data
        public let image: FileHandle

        public init(list: Data, signature: Data, image: FileHandle) {
            self.list = list
            self.signature = signature
            self.image = image
        }
    }
}

/// The installer, asked by the app. Each answer comes on whatever thread
/// the installer's connection answers on, and never needs the main one:
/// an app that is asked to quit waits for the last of them there.
public protocol InstallerReaching: Sendable {
    /// How the app stands with a newer version where it is, as the
    /// installer finds it; nothing where the installer did not answer.
    func here(reply: @escaping @Sendable (Install.Here?) -> Void)
    /// A newer version, to be put in the app's place once the app has
    /// ended; opened then after a press, and left after a quit.
    func install(_ handed: Install.Handed, opens: Bool, reply: @escaping @Sendable (InstallAnswer) -> Void)
}

public extension InstallerReaching {
    func here() async -> Install.Here? {
        await withCheckedContinuation { answered in here { answered.resume(returning: $0) } }
    }

    func install(_ handed: Install.Handed, opens: Bool) async -> InstallAnswer {
        await withCheckedContinuation { answered in install(handed, opens: opens) { answered.resume(returning: $0) } }
    }
}
