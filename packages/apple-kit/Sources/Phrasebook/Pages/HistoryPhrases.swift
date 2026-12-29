/// The page of the plays of whoever is watching, as the server keeps
/// them: a line a play, by day, with the device it was on. Its name is
/// the side bar's entry, the home page's tile and the menu's item too.
public protocol HistoryPhrases: Sendable {
    /// "History", or "Ana's history" where the device has more than one
    /// profile.
    var history: String { get }
    func history(of viewer: String) -> String
    /// Under the name in a tile's preview, and the tile read aloud.
    var whatWasPlayedAndWhere: String { get }
    var historyTile: String { get }

    /// A day's heading, for the two days that have a name.
    var today: String { get }
    var yesterday: String { get }

    /// How far a play went: "Watched", "To 31:07 of 45:00".
    var watched: String { get }
    func left(at position: String, of length: String) -> String

    /// Where a play was: "On this Mac", "On The television", and of a
    /// device the server keeps nothing of any longer.
    var onThisDevice: String { get }
    func on(_ device: String) -> String
    var onADeviceNoLongerPaired: String { get }

    /// A title the catalogue could not be asked about.
    var aTitleNotLookedUp: String { get }

    /// A row's button, and the same read aloud: "Forget this play of
    /// The General".
    var forget: String { get }
    func forgetPlay(of name: String) -> String
    /// The page's button, and what is asked before it is done.
    var forgetAll: String { get }
    var forgetAllQuestion: String { get }
    /// The button under the last row while there are earlier plays.
    var earlierPlays: String { get }

    /// The page while it has nothing, and what it will hold.
    var nothingPlayedYet: String { get }
    var whatIsListed: String { get }
    /// Why the page shows nothing, or did not do what was asked.
    var couldNotBeRead: String { get }
    var couldNotBeForgotten: String { get }
    var guestIsBusy: String { get }

    /// Read aloud for a row: "The General, watched, 21:40, on this Mac".
    func row(_ name: String, _ far: String, _ hour: String, _ device: String) -> String
}
