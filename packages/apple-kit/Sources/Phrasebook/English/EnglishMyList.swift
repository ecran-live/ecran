struct EnglishMyList: MyListPhrases {
    let device: EnglishDevice

    let nothingOnTheList = "Nothing is on the list"
    var howToAdd: String { "\(device.holdFirst) a poster, or \(device.press) My List on a title's page, to put it here." }
    let removeFromMyList = "Remove from My List"

    let newestFirst = "Newest first"
    let aToZ = "A to Z"
    let all = "All"
    let series = "Series"
    let films = "Films"
    func order(_ label: String) -> String { "Order: \(label)" }
    func show(_ label: String) -> String { "Show: \(label)" }

    let nothingYet = "Nothing is on it yet."
    func series(_ count: Int) -> String { "\(count) series" }
    func films(_ count: Int) -> String { count == 1 ? "1 film" : "\(count) films" }
    func titles(_ count: Int, _ parts: [String]) -> String { "\(count) titles: \(parts.joined(separator: ", "))" }
}
