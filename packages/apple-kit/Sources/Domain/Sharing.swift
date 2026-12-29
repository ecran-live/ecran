import Foundation

// The watch history shared with a service outside this Apple TV
// (Trakt), in the app's own words. Which service it
// is, its addresses and its JSON are its adapter's alone.

/// A code to sign in with on another device: the Apple TV shows it,
/// somebody enters it on a phone (the remote types nothing).
public struct SignInCode: Equatable, Sendable {
    /// What the service is asked with while the code is waited for. It
    /// is never shown and never written to the log.
    public let secret: String
    /// What the screen shows.
    public let code: String
    /// Where it is entered.
    public let address: URL
    public let expires: Date
    /// The service is not asked more often than this.
    public let every: TimeInterval

    public init(secret: String, code: String, address: URL, expires: Date, every: TimeInterval) {
        self.secret = secret
        self.code = code
        self.address = address
        self.expires = expires
        self.every = every
    }
}

/// An account's leave to speak for it, as the service gave it. It is a
/// credential: kept in the Keychain, never in the log.
public struct SharingPass: Equatable, Sendable {
    public let access: String
    /// What a new pass is asked for with, once: the service gives
    /// another with every pass.
    public let renewal: String
    public let expires: Date

    public init(access: String, renewal: String, expires: Date) {
        self.access = access
        self.renewal = renewal
        self.expires = expires
    }
}

/// What came of asking whether the code was entered.
public enum SignInStep: Equatable, Sendable {
    /// Nobody entered it yet.
    case waiting
    /// The service asks to be asked less often.
    case slowDown
    case signedIn(SharingPass)
    /// Somebody said no on the other device.
    case refused
    /// The code is past its time, or was used.
    case expired
}

/// A profile signed in: its pass, and the account's name as the
/// service gives it, for the settings to say.
public struct SharingAccount: Equatable, Sendable {
    public var pass: SharingPass
    public var name: String

    public init(pass: SharingPass, name: String) {
        self.pass = pass
        self.name = name
    }
}

/// A moment of a play, as the service is told it.
public enum SharedMoment: String, Equatable, Sendable {
    /// It plays, from here.
    case playing
    /// It stands, here: the place another device can go on from.
    case left
    /// Played to its credits.
    case finished
}

/// What plays, as the service is told it: the film or episode, and how
/// far into it, 0 to 1.
public struct SharedPlay: Equatable, Sendable {
    public let playable: Playable
    /// The film, or the episode's series. The service is told a film's
    /// name and year beside its id.
    public let title: Title
    public let part: Double

    public init(playable: Playable, title: Title, part: Double) {
        self.playable = playable
        self.title = title
        self.part = min(1, max(0, part))
    }
}

/// A play that was finished here and could not be told at the time: it
/// is told later, with when it was.
public struct UntoldFinish: Equatable, Sendable {
    public let playable: Playable
    public let at: Date

    public init(playable: Playable, at: Date) {
        self.playable = playable
        self.at = at
    }
}

/// A film or episode as another device left it with the service. Its
/// title is by the service's word (an id, a name, a year): the
/// catalogue is asked what it is before anything is kept of it.
public struct PlayedElsewhere: Equatable, Sendable {
    public enum State: Equatable, Sendable {
        case finished
        /// Left at this part of the whole, 0 to 1. `runtime`: how long
        /// the service says it runs, in seconds, where it says.
        case left(part: Double, runtime: Double?)
    }

    public let playable: Playable
    public let name: String
    public let state: State
    public let at: Date

    public init(playable: Playable, name: String, state: State, at: Date) {
        self.playable = playable
        self.name = name
        self.state = state
        self.at = at
    }
}

/// When the account's plays last changed with the service, by its own
/// clock: compared before anything is fetched.
public struct SharingMarks: Equatable, Sendable {
    /// The newest play finished, on any device.
    public var finished: Date?
    /// The newest place left.
    public var left: Date?

    public init(finished: Date? = nil, left: Date? = nil) {
        self.finished = finished
        self.left = left
    }
}
