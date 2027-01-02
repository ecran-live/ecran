import Releases

struct EnglishUpdates: UpdatePhrases {
    let updates = "Updates"
    func thisIs(_ version: ReleaseVersion) -> String { "This is version \(version)\(version.isBeta ? ", a beta" : "")." }
    let noRelease = "This Ecran is no release of the project's: it was built from the source, or nobody signed it. It asks nobody whether a newer version is out."
    let installerDidNotAnswer = "The installer inside Ecran did not answer: the update feed is not asked, and no newer version is installed."

    func isOut(_ version: ReleaseVersion) -> String { "\(version) is out" }
    func isOutASecurityFix(_ version: ReleaseVersion) -> String { "\(version) is out, a security fix" }
    func isReady(_ version: ReleaseVersion) -> String { "\(version) is ready to install" }
    func newerIsOut(_ version: ReleaseVersion, of day: String?) -> String {
        day.map { "Version \(version) is out, of \($0)." } ?? "Version \(version) is out."
    }

    func hasAFault(_ own: ReleaseVersion, mends: ReleaseVersion) -> String {
        "Version \(own), which this Mac runs, has a fault of security. Version \(mends) mends it."
    }

    let noNewerVersion = "No newer version is out."
    let noSecurityFix = "No security fix is out for the version this Mac runs."
    let installedByHand = "It is installed by hand here: Ecran cannot put a newer version in its own place where it is. Dragged into a folder of applications that you can change, and opened there, it installs one on a click."

    func isFetching(_ version: ReleaseVersion) -> String { "It is fetching version \(version) from the update feed now." }
    func fetchesByItself(_ version: ReleaseVersion) -> String { "It fetches version \(version) from the update feed, by itself." }
    func couldNotFetch(_ version: ReleaseVersion, why: NotFetched, triesAgain: Bool) -> String {
        "It could not fetch version \(version): \(notFetched(why))." + (triesAgain ? " It tries again within the hour." : "")
    }

    func fetch(_ version: ReleaseVersion) -> String { "Fetch version \(version)" }
    func namesNoImage(_ version: ReleaseVersion) -> String {
        "The list of version \(version) names no image for a Mac: it is installed as this one was."
    }

    func isFetched(_ version: ReleaseVersion) -> String {
        "Version \(version) is fetched, and is the file that the project's signed list names."
    }

    func installAndRestart(_ version: ReleaseVersion) -> String { "Install version \(version) and restart" }
    let installWaitsForThePlay = "It can be installed once what plays is over."
    let installedWhenQuit = "It is installed when Ecran is quit."
    let closesToInstall = "Ecran closes now, and opens again as the newer version."
    func wasNotInstalled(_ version: ReleaseVersion, why: InstallAnswer) -> String {
        "Version \(version) was not installed: \(notInstalled(why))."
    }

    func wasNotInstalledAtQuit(_ version: ReleaseVersion, still own: ReleaseVersion, why: InstallAnswer?) -> String {
        let said = why.flatMap { $0 == .waits ? nil : ": \(notInstalled($0))" } ?? ""
        return "Version \(version) was to be installed when Ecran was quit, and this is still version \(own)\(said). It is not tried at a quit again: the button does."
    }

    let checkForUpdates = "Check for updates"
    let allReleases = "All releases"
    let securityFixesOnly = "Security fixes only"
    let off = "Off"
    let channel = "Channel"
    let stable = "Stable"
    let beta = "Beta"
    let aNewerVersion = "A newer version"
    let fetchByItself = "Fetch a newer version by itself"
    let installWhenQuit = "Install a newer version when Ecran is quit"

    let asksNobody = "Ecran asks nobody whether a newer version is out: you chose to hear of none. It does not hear of a security fix either."
    let isAsking = "It is asking the update feed now."
    let hasNotAsked = "It has not asked the update feed yet. It asks once a day."
    func asked(_ when: String) -> String { "It asked the update feed \(when). It asks once a day." }
    func learntNothing(_ when: String, why: NotHeard) -> String {
        "It asked the update feed \(when), and learnt nothing: \(notHeard(why)). It asks again within the hour."
    }

    func at(hour: String) -> String { "at \(hour)" }
    func on(day: String, hour: String) -> String { "on \(day), at \(hour)" }
    let askNow = "Ask now"
    let whatTheFeedSees = "The update feed is told nothing of this Mac, of who uses it or of your server: it sees the address this Mac asks from, when, and whether it asks for the betas too. Where a newer version is fetched, it sees which version that is."

    func notHeard(_ why: NotHeard) -> String {
        switch why {
        case .notReached: "the update feed could not be reached, or did not answer in time"
        case .nothingToGive: "the update feed has no list of a release to give"
        case .tooLarge: "the update feed answered more than \(UpdateFeed.answerMost >> 10) KiB, which is no list of a release"
        case .notSigned: "what the update feed answered is not signed by a key of the project's"
        case .noList: "what the update feed answered is signed, and is no list of a release"
        case .otherKind: "the update feed answered the list of a release of the other kind than was asked for"
        case .older: "the update feed answered the list of an older version than it gave before"
        }
    }

    func notFetched(_ why: NotFetched) -> String {
        switch why {
        case .notReached: "the update feed could not be reached, or did not give the file whole in time"
        case .notThere: "the update feed does not have the file of that version"
        case .tooLarge: "the file of that version is larger than \(UpdateFeed.fileMost >> 20) MiB, which Ecran does not fetch"
        case .notTheFile: "what the update feed gave is not the file that the project's signed list names, and was thrown away"
        case .notKept: "the file could not be kept on this Mac"
        }
    }

    func notInstalled(_ why: InstallAnswer) -> String {
        switch why {
        case .waits: "the newer version waits for Ecran to close"
        case .silent: "the installer inside Ecran did not answer"
        case .not(.notHere): "Ecran cannot put a newer version in its own place where it is"
        case .not(.notSigned): "nobody signed the Ecran that runs, so it cannot say who must have signed a newer one"
        case .not(.noRelease): "the Ecran that runs is no release"
        case .not(.notTheProjects): "the list of that version is not signed by a key of the project's"
        case .not(.notNewer): "that version is not newer than the one that runs"
        case .not(.noImage): "the list of that version names no image for a Mac"
        case .not(.notTheImage): "the file is not the one that the project's signed list names, and is fetched again"
        case .not(.notOpened): "the image could not be opened"
        case .not(.noAppInIt): "the image holds no Ecran"
        case .not(.notCopied): "the newer Ecran could not be copied beside this one"
        case .not(.notSignedAsThisOne): "macOS does not say that the newer Ecran was signed by whoever signed this one"
        case .not(.notStarted): "the newer Ecran's installer could not be started"
        }
    }
}
