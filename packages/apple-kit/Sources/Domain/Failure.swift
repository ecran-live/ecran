import Foundation

/// A failure in words the screen shows as they are. It carries
/// no URL: a server's URLs may hold what opens it.
///
/// `message` is the sentence in English, as the log has it. `reason`
/// says the same as a value, where the failure is one of the kinds the
/// app knows, so that a screen can say it in its viewer's language
/// (`Phrasebook`); a failure without one is shown by its message.
public struct Failure: Error, Equatable, Sendable {
    /// Who could not be asked, or answered badly.
    public enum Party: Equatable, Sendable {
        case server
        /// The service the watch history is shared with.
        case sharing
    }

    public enum Reason: Equatable, Sendable {
        /// The title's id is not one the party can be asked for.
        case titleNotAskable
        /// The catalogue has no such title.
        case unknownTitle
        /// The row is not one the catalogue can be asked for.
        case rowNotAskable
        case searchNotSendable
        case searchInterrupted
        /// The title's id is not one the server can be told about.
        case titleNotTellable
        case timedOut(seconds: Int)
        /// With the system's own words for why.
        case unreachable(String)
        /// No secure connection could be made to that name: its
        /// certificate is not in order, which is its operator's to mend.
        case notSecure(host: String)
        /// An HTTP status that is not a success.
        case status(Int)
        /// An answer the app cannot read.
        case unreadable
        /// The server asked where it gets things from, and none answered.
        case noneAnsweredIt
        /// The account's leave was taken back, or ran out and could not
        /// be renewed: somebody has to sign in again.
        case signedOut
        /// The service has no such film or episode: nothing is told of
        /// it, and nothing is guessed.
        case notKnownThere
        /// The account is at a limit of its plan with the service.
        case accountLimit
        /// The service does not know the app this build says it is.
        case appNotKnown
        /// The server knows no device by what this one sent: it was taken
        /// back, and is paired again.
        case notPaired
        /// This device is a guest's at the server, and the guest's last day
        /// is over. It stays paired: its owner may give another day.
        case guestOver
        /// The server answers a guest so many questions in a row, and this
        /// was one more.
        case askedTooMuch
        /// Another server answers where the one this device was paired with
        /// did.
        case anotherServer
    }

    public let message: String
    public let reason: Reason?
    public let party: Party?

    public init(_ message: String) {
        self.message = message
        reason = nil
        party = nil
    }

    public init(_ message: String, _ reason: Reason, from party: Party) {
        self.message = message
        self.reason = reason
        self.party = party
    }
}
