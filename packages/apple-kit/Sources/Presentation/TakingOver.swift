import Domain

/// The start of an app that replaces another: what the app before left
/// is taken in once, by an app nobody has set up yet.
///
/// It runs before anything reads the preferences, so that who watches,
/// what they watched and the settings are there from the first screen.
///
/// Preferences reach the disk some seconds after they are set (14 s,
/// measured in the simulator), and a credential at once. An Apple TV
/// whose power goes in between starts again with the link and without
/// the rest, and must find the copy still there and take it:
///
/// - **the copy is removed at the start after** the one that took it,
///   not at once;
/// - **an app with a link and no preference at all is not set up**: it
///   is that Apple TV, and takes the copy again.
///
/// The other way round (the preferences kept, the credential lost) the
/// app asks to be joined to a server as a new one does, with everything
/// else there.
public enum TakingOver {
    public enum Outcome: Equatable, Sendable {
        case took(HandoverCount)
        /// The app before left nothing, or is not there.
        case nothingLeft
        /// This app has a server and preferences of its own: somebody set it up.
        case hasItsOwn
        /// What was left cannot be read: it stays where it is.
        case unreadable
        /// Taken at an earlier start.
        case takenBefore
    }

    @discardableResult
    public static func run(source: any HandoverSource, keep: any HandoverKeep, link: any ServerLinkStore, log: any EventLog) -> Outcome {
        if keep.taken {
            if source.left() != nil {
                source.remove()
                log.note("handover: the copy the app before left is removed; it was taken at an earlier start")
            }
            return .takenBefore
        }
        guard link.load() == nil || keep.holdsNothing else {
            log.note("handover: this app has a server and preferences of its own; nothing is taken from the app before")
            return .hasItsOwn
        }
        guard let left = source.left() else {
            log.note("handover: the app before left nothing")
            return .nothingLeft
        }
        guard let count = keep.take(left) else {
            log.note("handover: what the app before left cannot be read; nothing is taken")
            return .unreadable
        }
        // Counts only: the names would say who watches, the values where from.
        log.note("handover: took \(count.preferences) preference(s) and \(count.secrets) of \(left.secrets.count) credential(s) from the app before")
        return .took(count)
    }
}
