import Domain
import Networking

extension Failure {
    /// A request to Trakt that got no answer, as a sentence and as its kind.
    static func trakt(_ error: HTTPError) -> Failure {
        Failure(error.words(who: "Trakt"), error.reason, from: .sharing)
    }

    /// An answer of Trakt's that is not what was asked for, by its status.
    static func trakt(status: Int) -> Failure {
        switch status {
        case 401, 403:
            return Failure("Trakt no longer takes this sign-in: somebody has to sign in again.", .signedOut, from: .sharing)
        case 404:
            return Failure("Trakt does not know this film or episode.", .notKnownThere, from: .sharing)
        case 420, 426:
            return Failure("The Trakt account is at a limit of its plan.", .accountLimit, from: .sharing)
        default:
            return trakt(.status(status))
        }
    }
}

extension HTTPError {
    /// The same failure in the app's own words.
    var reason: Failure.Reason {
        switch self {
        case .timedOut(let seconds): return .timedOut(seconds: seconds)
        case .unreachable(let why): return .unreachable(why)
        case .status(let code): return .status(code)
        case .unreadable: return .unreadable
        case .anotherKey: return .anotherServer
        case .notSecure(let host): return .notSecure(host: host)
        }
    }
}
