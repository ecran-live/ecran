struct EnglishHistory: HistoryPhrases {
    let device: EnglishDevice

    let history = "History"
    func history(of viewer: String) -> String { "\(viewer)'s history" }
    let whatWasPlayedAndWhere = "What was played, when, and on which device"
    let historyTile = "History, what was played and on which device"

    let today = "Today"
    let yesterday = "Yesterday"

    let watched = "Watched"
    func left(at position: String, of length: String) -> String { "To \(position) of \(length)" }

    var onThisDevice: String { "On \(device.this)" }
    func on(_ device: String) -> String { "On \(device)" }
    let onADeviceNoLongerPaired = "On a device that is no longer paired"

    let aTitleNotLookedUp = "A title that could not be looked up"

    let forget = "Forget"
    func forgetPlay(of name: String) -> String { "Forget this play of \(name)" }
    let forgetAll = "Forget all"
    let forgetAllQuestion = "Every play goes from this history, on every device. Where each film or episode stands is kept."
    let earlierPlays = "Earlier plays"

    let nothingPlayedYet = "Nothing was played yet"
    let whatIsListed = "A film or an episode that is played from this server is listed here, with the device it was on."
    let couldNotBeRead = "The history could not be read from the server."
    let couldNotBeForgotten = "The server could not be told to forget it."
    let guestIsBusy = "The server takes no more changes for a moment. Try again shortly."

    func row(_ name: String, _ far: String, _ hour: String, _ device: String) -> String { "\(name), \(far), \(hour), \(device)" }
}
