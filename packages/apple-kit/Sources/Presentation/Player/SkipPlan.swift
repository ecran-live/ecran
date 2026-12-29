import Domain

/// What can be gone past in the file that plays, and by whose word:
/// the file's own chapters first, then what the server
/// found by comparing the sound of the season's episodes, then what
/// viewers elsewhere timed for the episode. A surer word takes the
/// place of a less sure one, never the other way; and a part whose
/// offer is on the screen is not changed under it.
struct SkipPlan: Equatable, Sendable {
    private(set) var intro: Skippable?
    private(set) var recap: Skippable?

    /// The file's own chapters were listed. What they name is the
    /// file's, whatever was known before.
    mutating func marked(_ chapters: [Chapter]) {
        if let named = IntroSkip.intro(in: chapters) {
            intro = Skippable(kind: .intro, start: named.start, end: named.end, origin: .chapters)
        }
        if let named = RecapSkip.recap(in: chapters) { recap = named }
    }

    /// The server answered. `shown`: the part whose offer is on the
    /// screen now, which stays as it is. It answers what changed, for
    /// the log.
    mutating func told(_ times: SkipTimes, shown: Skippable.Kind?) -> [Skippable] {
        var changed: [Skippable] = []
        if let told = Skippable(.intro, times.intro), shown != .intro, Self.takes(told, over: intro) {
            intro = told
            changed.append(told)
        }
        if let told = Skippable(.recap, times.recap), shown != .recap, Self.takes(told, over: recap) {
            recap = told
            changed.append(told)
        }
        return changed
    }

    /// A word as sure or surer, that says something else.
    private static func takes(_ told: Skippable, over known: Skippable?) -> Bool {
        guard let known else { return true }
        return told.origin >= known.origin && told != known
    }

    /// What going past is offered of at this place: the intro where
    /// both are (a recap that runs into the intro ends where it does).
    func offered(at position: Double) -> Skippable? {
        if let intro, intro.isOffered(at: position) { return intro }
        if let recap, recap.isOffered(at: position) { return recap }
        return nil
    }

    /// Asking the server again could still better what is known of the
    /// intro: nothing is, or only the crowd's word.
    var introCouldBeSurer: Bool {
        intro.map { $0.origin == .crowd } ?? true
    }
}
