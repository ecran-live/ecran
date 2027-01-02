import Releases

/// A newer version of the app itself, on a device whose app asks for its
/// own updates and installs them: a Mac's. The settings' part "Updates",
/// the line at the side bar's foot, and why something was not heard, not
/// fetched or not installed.
///
/// The choices are named as the server's own page names them ("Check for
/// updates", "Channel"), since whoever chose there chooses here. What is
/// said is of this Mac alone, and names it: no other device's app shows
/// this page.
public protocol UpdatePhrases: Sendable {
    /// The part's name.
    var updates: String { get }
    /// "This is version 0.1.0-beta.3, a beta."
    func thisIs(_ version: ReleaseVersion) -> String
    /// In everything's place where the app is no release, or nobody
    /// signed it: it asks nobody.
    var noRelease: String { get }
    /// In everything's place where the installer did not answer.
    var installerDidNotAnswer: String { get }

    /// Beside the part's name, and at the side bar's foot: "0.1.0 is out".
    func isOut(_ version: ReleaseVersion) -> String
    func isOutASecurityFix(_ version: ReleaseVersion) -> String
    /// At the side bar's foot, once a version's file is kept.
    func isReady(_ version: ReleaseVersion) -> String
    /// "Version 0.1.0 is out, of 2 January 2027.", the day as the language
    /// writes one; without it where the list's day is no day.
    func newerIsOut(_ version: ReleaseVersion, of day: String?) -> String
    func hasAFault(_ own: ReleaseVersion, mends: ReleaseVersion) -> String
    var noNewerVersion: String { get }
    var noSecurityFix: String { get }
    /// Where the app cannot be replaced where it is: why, and what mends it.
    var installedByHand: String { get }

    // The newer version's file.
    func isFetching(_ version: ReleaseVersion) -> String
    func fetchesByItself(_ version: ReleaseVersion) -> String
    func couldNotFetch(_ version: ReleaseVersion, why: NotFetched, triesAgain: Bool) -> String
    /// The button that fetches.
    func fetch(_ version: ReleaseVersion) -> String
    /// The list names no image for a Mac.
    func namesNoImage(_ version: ReleaseVersion) -> String
    func isFetched(_ version: ReleaseVersion) -> String
    /// The button that installs.
    func installAndRestart(_ version: ReleaseVersion) -> String
    /// Under the button while something plays.
    var installWaitsForThePlay: String { get }
    /// Under the button where a quit installs.
    var installedWhenQuit: String { get }
    /// After the button's press, while the app ends.
    var closesToInstall: String { get }
    func wasNotInstalled(_ version: ReleaseVersion, why: InstallAnswer) -> String
    /// A version that a quit was to install, and the app is still the old
    /// one: with why, where the installer said.
    func wasNotInstalledAtQuit(_ version: ReleaseVersion, still own: ReleaseVersion, why: InstallAnswer?) -> String

    // The choices.
    var checkForUpdates: String { get }
    var allReleases: String { get }
    var securityFixesOnly: String { get }
    var off: String { get }
    var channel: String { get }
    var stable: String { get }
    var beta: String { get }
    var aNewerVersion: String { get }
    var fetchByItself: String { get }
    var installWhenQuit: String { get }

    // The asking.
    var asksNobody: String { get }
    var isAsking: String { get }
    var hasNotAsked: String { get }
    /// `when` is one of the two below.
    func asked(_ when: String) -> String
    func learntNothing(_ when: String, why: NotHeard) -> String
    /// "at 21:40", of today; "on 1 January, at 21:40", of another day.
    func at(hour: String) -> String
    func on(day: String, hour: String) -> String
    var askNow: String { get }
    /// What the feed's host learns of this Mac by being asked.
    var whatTheFeedSees: String { get }

    /// Why, each inside a sentence: after a colon, and with no full stop.
    func notHeard(_ why: NotHeard) -> String
    func notFetched(_ why: NotFetched) -> String
    func notInstalled(_ why: InstallAnswer) -> String
}
