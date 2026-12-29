import Foundation

/// The ways to a server: every port the app reaches the server it is
/// connected to through, made by whoever knows how that server is
/// spoken to. The composition root is handed one and names no adapter
/// of a server itself; the app's entry point decides which.
///
/// A way is made for a link each time a screen model is, and keeps
/// nothing between two of them that the screen models do not.
public protocol ServerWays: Sendable {
    /// A playable's rows, in the server's order.
    func streams(on link: ServerLink) -> any StreamSource
    /// Where the server is told that a file began to play.
    func tap(on link: ServerLink) -> any PlaybackTap
    /// Where an intro, a recap and the credits of a file are asked for.
    func skips(on link: ServerLink) -> any SkipSource
    func trailers(on link: ServerLink) -> any TrailerSource
    /// `patience`: how long an answer is waited for, in seconds, where
    /// a page waits for it before it draws; nil: as long as the way
    /// itself waits.
    func releases(on link: ServerLink, patience: TimeInterval?) -> any ReleaseSource
    func related(on link: ServerLink) -> any RelatedSource
    /// The rows this server brings to the home page; nil for a server
    /// that has none to bring: the page then asks nobody.
    func rows(on link: ServerLink) -> (any RowSource)?

    /// The profiles this server keeps for the home, or the guest, this
    /// device is of; nil for a server that keeps none: each device then
    /// has its own, as it had before.
    func people(on link: ServerLink) -> (any ProfileKeeping)?

    /// Where the films and episodes of a profile stand, as this server
    /// keeps it for the home, or the guest, this device is of; nil for a
    /// server that keeps none: each device then has its own history, as
    /// it had before.
    func standings(on link: ServerLink) -> (any StandingKeeping)?

    /// The history of a profile's plays, as this server keeps it for the
    /// home, or the guest, this device is of; nil for a server that keeps
    /// none: the app then has no page of it.
    func history(on link: ServerLink) -> (any HistoryKeeping)?

    /// A profile's list ("My List"), as this server keeps it for the
    /// home, or the guest, this device is of; nil for a server that keeps
    /// none: each device then has its own list, as it had before.
    func list(on link: ServerLink) -> (any ListKeeping)?

    /// What a profile chose (the subtitles' language and look, whether
    /// intros are skipped, the tracks chosen a title), as this server
    /// keeps it; nil for a server that keeps none: each device then has
    /// its own choices, as it had before.
    func choices(on link: ServerLink) -> (any ChoiceKeeping)?

    /// What this server's catalogue says of a title, in a language the
    /// app speaks, and its pictures; nil for a server that keeps no
    /// catalogue of its own: the app's own catalogue is then asked for
    /// everything, as it was before.
    func titles(on link: ServerLink, in language: AppLanguage) -> (any TitleKeeping)?

    /// What a press does, as this server says it for the profiles this
    /// device reaches, with a title's name in a language the app speaks;
    /// nil for a server that says none of it: the app's own rules then
    /// answer, as they did before.
    func next(on link: ServerLink, in language: AppLanguage) -> (any NextKeeping)?

    /// This server's own pages, which its owner manages it by, for an app
    /// that can show a page; nil for a server that has none, and on a
    /// link that opens nothing.
    func pages(on link: ServerLink) -> ServerPages?

    /// What this server has words of its own for, in a language the
    /// app speaks; nil: nothing, and the app's own words stand.
    func phrases(in language: AppLanguage) -> (any ServerPhrases)?

    /// An answer this server gives in place of a file it cannot give,
    /// told from the file's own by its address: `answered` is where
    /// the answer came from, `requested` what was asked for. Nil: the
    /// answer is taken for the file's.
    func refusal(answered: URL?, requested: URL) -> ServerRefusal?

    /// What this server means by an answer that holds nothing of a file,
    /// read off its status and the beginning of its body. Nil for one
    /// that means nothing more than its status does. The whole of it is
    /// nil for a server that says nothing in a body: none is read then.
    var playWords: (@Sendable (_ status: Int, _ body: Data) -> PlayWord?)? { get }

    /// Where it is told that the server no longer takes this device: the
    /// link that was asked on, and what is left of it (`isParted`). Set
    /// once, before anything is asked. A server that takes nothing back
    /// never tells.
    func whenParted(_ tell: @escaping @Sendable (_ from: ServerLink, _ left: ServerLink) -> Void)

    /// Where it is told that another server answers at the address of this
    /// one: nothing was sent to it, and nothing of the link is forgotten.
    /// Set once, before anything is asked. Ways that hold a server to no
    /// key never tell.
    func whenAnotherAnswers(_ tell: @escaping @Sendable (_ on: ServerLink) -> Void)
}

public extension ServerWays {
    func rows(on link: ServerLink) -> (any RowSource)? { nil }
    func people(on link: ServerLink) -> (any ProfileKeeping)? { nil }
    func standings(on link: ServerLink) -> (any StandingKeeping)? { nil }
    func history(on link: ServerLink) -> (any HistoryKeeping)? { nil }
    func list(on link: ServerLink) -> (any ListKeeping)? { nil }
    func choices(on link: ServerLink) -> (any ChoiceKeeping)? { nil }
    func titles(on link: ServerLink, in language: AppLanguage) -> (any TitleKeeping)? { nil }
    func next(on link: ServerLink, in language: AppLanguage) -> (any NextKeeping)? { nil }
    func pages(on link: ServerLink) -> ServerPages? { nil }
    var playWords: (@Sendable (_ status: Int, _ body: Data) -> PlayWord?)? { nil }
    func whenParted(_ tell: @escaping @Sendable (_ from: ServerLink, _ left: ServerLink) -> Void) {}
    func whenAnotherAnswers(_ tell: @escaping @Sendable (_ on: ServerLink) -> Void) {}
}

/// What a server said in place of a file, in the log's words (English,
/// the exact ones).
public struct ServerRefusal: Equatable, Sendable {
    /// As the first answer to a file's request: the download ends, and
    /// this is why.
    public let instead: String
    /// As an answer once the file's size is known: that answer is
    /// refused with this, and the download goes on asking.
    public let changed: String

    public init(instead: String, changed: String) {
        self.instead = instead
        self.changed = changed
    }
}

/// Why a server sends nothing of a file it was asked for, as far as a
/// play has something to do about it.
public enum PlayWord: String, Equatable, Sendable {
    /// It does not have the bytes yet, and may have them in a moment.
    case notYet = "not-yet"
    /// This device has as many plays flowing as it may.
    case busy
    /// It cannot get the bytes from where they are.
    case unavailable
    /// The address is one of the server's no longer: asked what there is
    /// to play, it gives the same file another.
    case ended
    /// It will not give this file to this device.
    case refused
}

/// The page of the phrasebook that a server brings: what only the
/// server the app is connected to has words for, in one language. A
/// nil answer is "no word of mine": the app says what it would have.
public protocol ServerPhrases: Sendable {
    /// How a row reaches the player, where the server has a name for
    /// that way.
    func delivery(of row: StreamRow) -> String?
    /// What a row sounds like, where that is not the original's sound.
    func sound(of row: StreamRow) -> String?
    /// Why a play could not go on, in a sentence that says what to do,
    /// where `sentence` (the engine's own, in English) is one of this
    /// server's refusals.
    func failure(_ sentence: String) -> String?
}
