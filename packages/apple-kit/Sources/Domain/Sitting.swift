import Foundation

/// A sitting: episodes that follow one another on the screen while
/// nobody presses anything.
///
/// After enough of them, and enough time, the next episode does not
/// start by itself: the screen asks whether anybody is still watching.
/// The rule is Netflix's on a TV set (3 episodes and 90 minutes):
/// both have to hold, so a half-hour
/// comedy is asked about after its fifth episode in a row and an
/// hour-long series after its third. Any press of the remote in the
/// player begins the count again.
public struct Sitting: Equatable, Sendable {
    /// When it is time to ask.
    public struct Rule: Equatable, Sendable {
        /// So many episodes ended with nobody pressing anything,
        public let episodes: Int
        /// and so long has passed since the last press.
        public let seconds: TimeInterval

        public init(episodes: Int, seconds: TimeInterval) {
            self.episodes = max(1, episodes)
            self.seconds = max(0, seconds)
        }

        public static let standard = Rule(episodes: 3, seconds: 90 * 60)
    }

    /// Episodes that went on to the next one by themselves since the
    /// last press.
    public private(set) var endedUntouched = 0
    /// The last press; the sitting's beginning, which was one.
    public private(set) var untouchedSince: Date

    /// Somebody chose something to play.
    public init(from now: Date) {
        untouchedSince = now
    }

    /// Any press of the remote in the player.
    public mutating func pressed(at now: Date) {
        endedUntouched = 0
        untouchedSince = now
    }

    /// The episode that played went on to the next with no press.
    public mutating func anEpisodeEndedByItself() {
        endedUntouched += 1
    }

    /// The episode that plays is at its end: is this where to ask,
    /// instead of going on? It counts as one more that ended untouched.
    public func asks(atTheEndOfOneMore now: Date, by rule: Rule = .standard) -> Bool {
        endedUntouched + 1 >= rule.episodes && now.timeIntervalSince(untouchedSince) >= rule.seconds
    }

    /// Whole minutes since the last press, for the log.
    public func minutesUntouched(at now: Date) -> Int {
        max(0, Int(now.timeIntervalSince(untouchedSince) / 60))
    }
}
