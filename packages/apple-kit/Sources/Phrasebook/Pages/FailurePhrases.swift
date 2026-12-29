import Domain

/// Why the catalogue or the server could not be asked, or what it
/// answered instead of an answer.
public protocol FailurePhrases: Sendable {
    func sentence(_ reason: Failure.Reason, from party: Failure.Party) -> String
    /// A failure of no kind the app knows.
    var somethingUnexpected: String { get }
    /// The server has no catalogue to ask.
    var noCatalogue: String { get }
    /// What its owner does about it.
    var noCatalogueWhatToDo: String { get }
}

extension FailurePhrases {
    /// That the server has no catalogue to ask, and what its owner does
    /// about it, in one: said in place of the rows of the Series, Films
    /// and Anime pages, of what a search finds, and of the episodes of a
    /// series that the server's own folders hold nothing of.
    public var noCatalogueYet: String { "\(noCatalogue) \(noCatalogueWhatToDo)" }
}

extension FailurePhrases {
    /// A failure as this language says it; one without a kind is shown
    /// by its own message.
    public func sentence(for failure: Failure) -> String {
        guard let reason = failure.reason, let party = failure.party else { return failure.message }
        return sentence(reason, from: party)
    }
}
