/// Who is watching: the page of the profiles and the one that adds or
/// changes one.
public protocol ProfilePhrases: Sendable {
    var whosWatching: String { get }
    var watchingNow: String { get }
    var addProfile: String { get }
    var changePictureOrName: String { get }
    var everybodySharesOne: String { get }
    var holdToChange: String { get }
    /// "Remove Ana?"
    func removeQuestion(_ name: String) -> String
    var whatGoesWithIt: String { get }
    /// Read aloud: "Profile Ana", "Profile Ana, watching now".
    func profile(_ name: String, watchingNow: Bool) -> String

    // The page that adds or changes one.
    var newProfile: String { get }
    /// "Edit Ana".
    func edit(_ name: String) -> String
    var picture: String { get }
    var name: String { get }
    var orTypeAName: String { get }
    var save: String { get }
    var menuGoesBackWithoutSaving: String { get }
    /// Read aloud: "Name: Clever Fox", "Name: Clever Fox, chosen".
    func name(_ name: String, chosen: Bool) -> String
    /// Read aloud: "Picture: fox", with "letter" for the name's first
    /// letter.
    func picture(_ id: String?, chosen: Bool) -> String

    // What a guest is told, once, of the server they play from.
    var whatThisServerKeeps: String { get }
    var keepsOfAGuest: String { get }
    var understood: String { get }

    // Why a profile was not added or changed.
    func holdsAtMost(_ profiles: Int) -> String
    var profileIsGone: String { get }
    var needsAName: String { get }
    func nameAtMost(_ letters: Int) -> String
    /// "There is already a profile called Ana."
    func alreadyCalled(_ name: String) -> String

    /// The name a picture comes with ("Clever Fox" for the fox), by the
    /// picture's id; nil for a picture this language has no name for.
    func name(ofPicture id: String) -> String?
    /// More names to choose from, beside the pictures' own.
    var moreNames: [String] { get }
}
