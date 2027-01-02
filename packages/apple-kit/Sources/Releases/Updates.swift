/// The newest list of a kind that was held, as much of it as is gone on
/// with: its version, its day, its lowest safe version, and of its files
/// the one that is installed here.
public struct HeldRelease: Equatable, Sendable {
    public var version: ReleaseVersion
    public var day: String
    public var safe: ReleaseVersion
    /// The line of the file that is installed here; none where nothing
    /// installs a newer version, or the list names no such file.
    public var file: ReleaseFile?

    /// No list of the kind was held.
    public static let none = HeldRelease(version: .none, day: "", safe: .none, file: nil)

    public init(version: ReleaseVersion, day: String = "", safe: ReleaseVersion, file: ReleaseFile? = nil) {
        self.version = version
        self.day = day
        self.safe = safe
        self.file = file
    }

    /// What is kept of a list that was held, with the line of the file of
    /// this name where the list has one.
    public init(_ release: Release, installed name: String? = nil) {
        self.init(version: release.version, day: release.day, safe: release.safe, file: name.flatMap { release.file(named: $0) })
    }

    public var isNone: Bool { version.isNone }
}

/// How an app stands with hearing of a newer version of itself: what is so
/// once it holds the newest list of each kind. The server's own rule
/// (`domain.Updates.Hearing` there), and both are held to the same vectors.
public struct Updates: Equatable, Sendable {
    /// The version that runs.
    public var own: ReleaseVersion
    /// What its person wants to be told of, and which releases are
    /// followed.
    public var check: UpdateCheck
    public var channel: UpdateChannel
    /// Something installs a newer version here, so its file is to be had.
    public var installs: Bool

    /// The newest version of what is followed that a held list named, and
    /// that release's day.
    public private(set) var newest: ReleaseVersion = .none
    public private(set) var day: String = ""
    /// The lowest safe version the one that runs is held to, and, where it
    /// is below that, the version that mends it.
    public private(set) var safe: ReleaseVersion = .none
    public private(set) var mends: ReleaseVersion = .none
    /// The line of the file that is to be had: that of the version that is
    /// told of, where something installs it here.
    public private(set) var file: ReleaseFile?
    /// The version whose file is kept here, held to its line of the list;
    /// none where no file is kept.
    public var fetched: ReleaseVersion = .none

    public init(own: ReleaseVersion, check: UpdateCheck, channel: UpdateChannel, installs: Bool = false) {
        self.own = own
        self.check = check
        self.channel = channel
        self.installs = installs
    }

    /// Whether the feed may be asked at all: what runs is a release, and
    /// the build carries a key to hold a list to.
    public var couldAsk: Bool { !own.isNone && !ReleaseKeys.projects.isEmpty }

    /// Whether the feed is asked.
    public var asks: Bool { couldAsk && check != .off }

    /// Whether the newest beta is asked for too: where betas are followed,
    /// and where a beta runs, whatever is followed, since a beta's fault is
    /// said by a beta's list.
    public var asksBeta: Bool { asks && (channel == .beta || own.isBeta) }

    /// A version newer than the one that runs is out, of those followed.
    public var isNewer: Bool { asks && newest.isAfter(own) }

    /// The version that runs is below the lowest safe one.
    public var isUnsafe: Bool { asks && safe.isAfter(own) }

    /// Whether its person is told of a version: a newer one where they
    /// want to hear of every release, and one that mends their own
    /// whatever they chose but to hear nothing.
    public var tells: Bool { isUnsafe || (check == .all && isNewer) }

    /// The version that is told of, where one is: the one that mends the
    /// one that runs, or else the newest.
    public var told: ReleaseVersion? {
        guard tells else { return nil }
        return isUnsafe ? mends : newest
    }

    /// The version whose file is to be fetched: the one that is told of,
    /// where something installs it here, its list names the file, and the
    /// file is not kept yet.
    public var toFetch: ReleaseVersion? {
        guard installs, file != nil, let told, fetched != told else { return nil }
        return told
    }

    /// The file of the version that is told of is kept, held to its line,
    /// and can be installed.
    public var isReady: Bool {
        installs && !fetched.isNone && told == fetched
    }

    /// Whether the version that is ready is installed as the app is quit:
    /// where that was chosen, and that version was not tried at a quit
    /// before. A version is tried once by itself: one whose install leaves
    /// the old app standing would else be copied and tried at every quit,
    /// with nobody told. A press tries as often as it is pressed.
    public func installsAtQuit(chosen: Bool, tried: ReleaseVersion) -> Bool {
        chosen && isReady && tried != fetched
    }

    /// How it stands once it holds these lists, the newest of each kind.
    ///
    /// The stable releases are followed, and the betas too where they were
    /// chosen: the newest is the higher of the two then, so a stable
    /// release overtakes a beta without anybody copying one list into the
    /// other's place.
    ///
    /// What runs is held to the lowest safe version of its own kind: a
    /// stable release to the stable list's, and never to a beta's; a beta
    /// to the beta list's and the stable's both.
    public func hearing(stable: HeldRelease, beta: HeldRelease) -> Updates {
        var heard = self
        var newest = stable
        var mends = stable
        if channel == .beta, beta.version.isAfter(newest.version) { newest = beta }
        heard.newest = newest.version
        heard.day = newest.day
        heard.safe = stable.safe
        if own.isBeta {
            if beta.safe.isAfter(heard.safe) { heard.safe = beta.safe }
            if beta.version.isAfter(mends.version) { mends = beta }
        }
        heard.mends = heard.safe.isAfter(own) ? mends.version : .none
        // The file to be had is that of the version that is told of, from
        // the list that names that version: of no other version, and none
        // where nothing is told of.
        heard.file = nil
        if installs, let told = heard.told {
            for held in [stable, beta] where held.version == told { heard.file = held.file }
        }
        return heard
    }
}
