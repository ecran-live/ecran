import Foundation

/// Where the parts of an episode's file that can be gone past are, and
/// where its credits begin, as the server knows them: for a file that
/// names none in its own chapters. Seconds from the beginning of the
/// file.
public struct SkipTimes: Equatable, Sendable {
    /// Whose word the times are.
    public enum Source: String, Equatable, Sendable {
        /// The server compared this file's sound with other episodes of
        /// its season: the times are this file's own.
        case sound
        /// What viewers elsewhere timed for the episode (IntroDB): the
        /// episode's, not this file's, so another cut may be off. A
        /// last resort.
        case crowd
    }

    public struct Part: Equatable, Sendable {
        public let start: Double
        /// Where a skip lands.
        public let end: Double
        public let by: Source
        /// By sound: how many other episodes of the season begin their
        /// intro at the same place. Two episodes alone may share a
        /// moment of the scene before it, so one that only one other
        /// agrees with may begin a moment early. 0 where the server
        /// does not say, and for the crowd's word.
        public let agreed: Int

        public init(start: Double, end: Double, by: Source, agreed: Int = 0) {
            self.start = start
            self.end = end
            self.by = by
            self.agreed = agreed
        }
    }

    /// Where the file's credits begin, as the server read it off the
    /// picture of the file's last minutes.
    public struct Credits: Equatable, Sendable {
        /// What the picture showed there.
        public enum Picture: String, Equatable, Sendable {
            /// The picture is black from there to the end of the file:
            /// credits written on black.
            case black
            /// The last cut to black in the file's last minute and a
            /// half: a last scene follows, with the credits over it.
            case cut
            /// The server does not say.
            case unsaid
        }

        public let start: Double
        public let by: Picture

        public init(start: Double, by: Picture) {
            self.start = start
            self.by = by
        }
    }

    public let intro: Part?
    public let recap: Part?
    /// False: the server is still working on this file's first
    /// minutes, and may know more of the two above when asked again.
    public let settled: Bool
    public let credits: Credits?
    /// False: the server has still to read the file's ending (it waits
    /// for the whole file to be on its disk), and may know the credits
    /// when asked again.
    public let creditsSettled: Bool

    public init(intro: Part? = nil, recap: Part? = nil, settled: Bool = true,
                credits: Credits? = nil, creditsSettled: Bool = true) {
        self.intro = intro
        self.recap = recap
        self.settled = settled
        self.credits = credits
        self.creditsSettled = creditsSettled
    }
}
