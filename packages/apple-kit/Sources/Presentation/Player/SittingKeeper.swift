import Domain
import Foundation

/// The sitting, kept from one play to the next: each episode has a
/// player of its own, and the count of episodes that nobody touched has
/// to outlive them. One for the app. Kept in memory
/// only: an app that was started again was started by somebody.
@MainActor
public final class SittingKeeper {
    private var sitting: Sitting?
    /// The episode the last play went on to by itself: a play of it
    /// goes on with the sitting, a play of anything else begins one.
    private var follows: Playable?
    private let rule: Sitting.Rule
    private let asks: () -> Bool

    /// `asks`: the app's setting, read each time it matters.
    public init(rule: Sitting.Rule = .standard, asks: @escaping () -> Bool = { false }) {
        self.rule = rule
        self.asks = asks
    }

    /// A play begins. True where it goes on with a sitting: it is the
    /// episode the play before went on to with nobody pressing.
    @discardableResult
    public func begins(_ playable: Playable, at now: Date) -> Bool {
        if sitting != nil, follows == playable { return true }
        sitting = Sitting(from: now)
        follows = nil
        return false
    }

    /// Any press of the remote in the player.
    public func pressed(at now: Date) {
        if sitting == nil { sitting = Sitting(from: now) } else { sitting?.pressed(at: now) }
    }

    /// The play goes on to `next` with nobody pressing anything.
    public func goesOnByItself(to next: Playable) {
        sitting?.anEpisodeEndedByItself()
        follows = next
    }

    /// The episode that plays is at its end, or in its credits: is the
    /// question what comes, instead of the next episode by itself?
    public func isDue(at now: Date) -> Bool {
        asks() && (sitting?.asks(atTheEndOfOneMore: now, by: rule) ?? false)
    }

    /// "2 episode(s) went on by themselves, 47 min since the last press", for the log.
    public func words(at now: Date) -> String {
        guard let sitting else { return "no sitting" }
        return "\(sitting.endedUntouched) episode(s) went on by themselves, \(sitting.minutesUntouched(at: now)) min since the last press"
    }
}
