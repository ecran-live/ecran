import Domain

struct EnglishFailures: FailurePhrases {
    let device: EnglishDevice

    func sentence(_ reason: Failure.Reason, from party: Failure.Party) -> String {
        let who = party == .sharing ? "Trakt" : "the server"
        let capitalised = who.prefix(1).uppercased() + who.dropFirst()
        switch reason {
        case .titleNotAskable: return "This title's id is not one \(who) can be asked for."
        case .unknownTitle: return "\(capitalised) does not know this title."
        case .rowNotAskable: return "This row is not one \(who) can be asked for."
        case .searchNotSendable: return "This search cannot be sent to \(who)."
        case .searchInterrupted: return "The search was interrupted."
        case .titleNotTellable: return "This title's id is not one \(who) can be told about."
        case .timedOut(let seconds): return "\(capitalised) did not answer within \(seconds) s."
        case .unreachable(let why): return "Could not reach \(who): \(why)"
        case .notSecure(let host):
            return party == .server
                ? "No secure connection could be made to \(host). Its certificate may be over, or for another name: tell whoever runs the server."
                : "No secure connection could be made to \(host). Try again later."
        case .status(let code): return "\(capitalised) answered HTTP \(code)."
        case .unreadable: return "\(capitalised) sent an answer this app cannot read."
        case .noneAnsweredIt: return "None of the server's sources answered. Try again in a moment."
        case .signedOut: return "\(capitalised) no longer takes this sign-in. Sign in again."
        case .notKnownThere: return "\(capitalised) does not know this film or episode."
        case .accountLimit: return "The account is at a limit of its plan with \(who)."
        case .appNotKnown: return "\(capitalised) does not know the app this build was registered as. Check its client id."
        case .notPaired: return "\(device.thisFirst) is no longer paired with \(who)."
        case .guestOver: return "Your time at this server is over. Ask whoever invited you for another day."
        case .askedTooMuch: return "That was too much in a row for this server. Wait a moment and try again."
        case .anotherServer: return "Another server answers where \(who) did."
        }
    }

    let somethingUnexpected = "Something unexpected went wrong."
    let noCatalogue = "This server has no catalogue yet."
    let noCatalogueWhatToDo = "Its owner adds a key at the server’s page, under “Catalogue”."
}
