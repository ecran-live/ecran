import Foundation

/// The update feed: the one host an app asks whether a newer version of
/// itself is out, and the one it fetches that version's file from. The
/// server's own rules of it in Swift (`domain.UpdatesAddress`,
/// `acts.Updates.ask` there): an address, a bound, a time, and what is
/// made of an answer. Nothing here asks anybody.
public enum UpdateFeed {
    public static let host = "updates.ecran.live"
    /// The most bytes of an answer that are looked at: a list of every
    /// file and its signature are some 8 KiB.
    public static let answerMost = 16 << 10
    /// The most bytes of a release's file that are fetched. A list's line
    /// that says more is not fetched: a Mac's image is some 50 MiB.
    public static let fileMost: Int64 = 256 << 20
    /// How long after an answer it could hold the feed is asked again, and
    /// how long after one it could not.
    public static let every: TimeInterval = 24 * 60 * 60
    public static let again: TimeInterval = 60 * 60
    /// The least time between two asks, whoever wants the second: a button
    /// is pressed as often as a hand likes.
    public static let apart: TimeInterval = 60
    /// How long after a fetch that kept nothing the file is fetched again
    /// by itself.
    public static let fileAgain: TimeInterval = 60 * 60
    /// The most an answer is waited for, and the most the fetch of a file
    /// takes.
    public static let answerWait: TimeInterval = 30
    public static let fileWait: TimeInterval = 30 * 60

    /// What an app's ask says it is: that an Ecran for a system asks, and
    /// where to read what that is. Never the version that runs: the feed's
    /// host is told nothing of who asks.
    public static func asker(on system: String) -> String {
        "Ecran-\(system) (https://ecran.live)"
    }

    /// Where the newest list of a kind is, with its signature's lines
    /// after it.
    public static func address(of kind: UpdateChannel) -> URL {
        at("/\(kind.rawValue).txt")
    }

    /// Where a file of a release is, by its line of the release's list.
    public static func address(of file: ReleaseFile, in version: ReleaseVersion) -> URL {
        at("/releases/\(version)/\(file.name)")
    }

    private static func at(_ path: String) -> URL {
        var address = URLComponents()
        address.scheme = "https"
        address.host = host
        address.path = path
        // A scheme, a host and a path that begins with a stroke are an
        // address, whatever the path's letters.
        return address.url ?? URL(fileURLWithPath: "/")
    }

    /// Reads what the feed gave at the address of a kind: the list of a
    /// release of that kind, held to its signature by the project's keys.
    ///
    /// The signature first: nothing of a text that is not the project's is
    /// read as a list, so a feed that is somebody else's for a day says
    /// nothing here. And a list is taken only at the address of its own
    /// kind: both kinds are signed by the same keys, and a beta's list at
    /// the stable's address would else be a beta told to who follows none.
    public static func read(_ answer: Data, of kind: UpdateChannel, by keys: [ReleaseKey] = ReleaseKeys.projects) throws(NotHeard) -> Release {
        guard answer.count <= answerMost else { throw .tooLarge }
        guard let (list, signature) = Release.split(answer),
              ReleaseSignature.holds(list, signature: signature, by: keys, for: Release.namespace) else { throw .notSigned }
        guard let release = Release(list) else { throw .noList }
        guard release.version.kind == kind else { throw .otherKind }
        return release
    }

    /// What is held of a kind once the feed answered: the list it gave,
    /// or what was held before where it gave none. `given` is nothing
    /// where the feed says that it has no release of the kind.
    ///
    /// The feed does not take back what it said: a list of a version below
    /// one that was held is not taken, and neither is "none" where one was
    /// held.
    public static func taking(_ given: Release?, over held: HeldRelease, installed name: (ReleaseVersion) -> String?) throws(NotHeard) -> HeldRelease {
        guard let given else {
            if !held.isNone { throw .nothingToGive }
            return held
        }
        guard !held.version.isAfter(given.version) else { throw .older }
        return HeldRelease(given, installed: name(given.version))
    }

    /// Whether the feed is asked now: the time for it has come, and the
    /// last ask began `apart` ago or longer.
    ///
    /// `asked` is the last ask that ended, which is kept from one run to
    /// the next, and whether it learnt what there is; `began` the last
    /// that began since the app started; `wanted` a moment from which an
    /// ask is wanted before its time: a press of "Ask now", a channel that
    /// changed.
    public static func isDue(at now: Date, asked: UpdateAsk?, began: Date?, wanted: Date?) -> Bool {
        // A moment that is after now is of a clock that was set back since:
        // it puts nothing off, or the asking would be off for good.
        // The minute is counted from when the last ask began; where the
        // app was opened since, from the ask that is kept.
        let last = [began ?? asked?.at].compactMap { $0 }.filter { $0 <= now }.max()
        if let last, now < last.addingTimeInterval(apart) { return false }
        if wanted != nil { return true }
        guard let asked, asked.at <= now else { return true }
        return now >= asked.at.addingTimeInterval(asked.heard ? every : again)
    }
}

/// When the feed was last asked, and whether that ask learnt what there
/// is. It is kept: an app is opened many times a day, and asks once.
public struct UpdateAsk: Equatable, Sendable {
    public var at: Date
    public var heard: Bool

    public init(at: Date, heard: Bool) {
        self.at = at
        self.heard = heard
    }
}

/// Why an ask of the feed learnt nothing: one word each, which the app
/// has the sentence for. None carries an address or a byte of an answer.
public enum NotHeard: String, Error, Equatable, Sendable, CaseIterable {
    /// The feed could not be reached, or did not answer in time.
    case notReached = "not-reached"
    /// It answered something that is no list: another status than a
    /// list's, or none of the kind where one was held.
    case nothingToGive = "nothing-to-give"
    /// It answered more than a list is.
    case tooLarge = "too-large"
    /// What it answered is not signed by a key of the project's.
    case notSigned = "not-signed"
    /// What is signed is no list.
    case noList = "no-list"
    /// The list is of a release of the other kind than was asked for.
    case otherKind = "other-kind"
    /// The list is of an older version than the feed gave before.
    case older
}

/// Why a newer version's file was not fetched: one word each.
public enum NotFetched: String, Error, Equatable, Sendable, CaseIterable {
    /// The feed could not be reached, or did not give the file whole in
    /// time.
    case notReached = "not-reached"
    /// The feed does not have the file of that version.
    case notThere = "not-there"
    /// The list's line says a file larger than is fetched.
    case tooLarge = "too-large"
    /// What came is not the file that the signed list names: it was
    /// thrown away.
    case notTheFile = "not-the-file"
    /// The file could not be kept on this device.
    case notKept = "not-kept"
}
