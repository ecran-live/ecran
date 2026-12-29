import Domain

/// Where the credits of the file that plays begin, and by whose word:
/// the file's own chapters first, then, where they name
/// none, what the server read off the picture of the file's ending.
/// The file's word takes the place of the server's whenever
/// it comes; the server's is not taken, and not changed, while the next
/// episode's offer is on the screen.
struct CreditsPlan: Equatable, Sendable {
    private(set) var mark: CreditsMark?
    /// The server's word, kept until it can be taken: the file's length
    /// may not be known yet, and an offer may be on the screen.
    private var told: SkipTimes.Credits?

    /// What a look at the plan changed, for the log.
    enum Change: Equatable, Sendable {
        /// The credits begin there now.
        case took(CreditsMark)
        /// The server's word is no place for a file's credits to begin
        /// (`EndCredits.holds`): it is not there.
        case refused(SkipTimes.Credits)
    }

    /// The file's own chapters name its credits.
    var areNamed: Bool { mark?.origin == .chapters }

    /// The server answered. Nothing is taken here: `settle` does that.
    /// An answer that names none leaves what it said before.
    mutating func told(_ credits: SkipTimes.Credits?) {
        if let credits { told = credits }
    }

    /// Looks at what is known now: when the chapters are listed, when
    /// the file's length is known, when the server answered, and as the
    /// play goes (an offer that kept the server's word waiting may have
    /// gone). `shown`: the next episode's offer is on the screen.
    mutating func settle(chapters: [Chapter], duration: Double, shown: Bool) -> Change? {
        if let named = EndCredits.start(in: chapters, duration: duration) {
            let file = CreditsMark(start: named, origin: .chapters)
            guard mark != file else { return nil }
            mark = file
            return .took(file)
        }
        // A chapter that was the credits while the length was another.
        if areNamed { mark = nil }
        guard let told, duration > 0 else { return nil }
        let server = CreditsMark(start: told.start, origin: .picture(told.by))
        guard mark != server else { return nil }
        guard EndCredits.holds(told.start, in: duration) else {
            self.told = nil
            return .refused(told)
        }
        guard !shown else { return nil }
        mark = server
        return .took(server)
    }
}
