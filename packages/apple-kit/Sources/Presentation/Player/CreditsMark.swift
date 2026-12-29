import Domain

/// Where the credits of the file that plays begin, and whose word it
/// is that they begin there.
struct CreditsMark: Equatable, Sendable {
    /// Who says where they begin, the surest first.
    enum Origin: Equatable, Sendable {
        /// The file's own chapters (`EndCredits`).
        case chapters
        /// The server read it off the picture of the file's ending.
        case picture(SkipTimes.Credits.Picture)
    }

    /// Seconds from the beginning of the file.
    let start: Double
    let origin: Origin

    /// Whether the next episode starts by itself some seconds after
    /// the credits begin: only on the file's own word. What the server
    /// read off the picture is offered, and waits for a press: a cut
    /// to black may be followed by a last scene.
    var startsTheNextByItself: Bool { origin == .chapters }

    /// For the log.
    var words: String {
        switch origin {
        case .chapters: return "the file's own chapters"
        case .picture(.black): return "the server, by the picture (black to the end)"
        case .picture(.cut): return "the server, by the picture (a cut to black before the last scene)"
        case .picture(.unsaid): return "the server, which does not say by what"
        }
    }
}
