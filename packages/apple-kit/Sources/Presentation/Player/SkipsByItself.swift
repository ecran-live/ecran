import Foundation

/// Whether an intro is gone past with no press, for a profile that
/// asked for that in the settings (a switch beside the button; off
/// until somebody turns it on).
///
/// Once per play, when the play runs into the intro: by playing on
/// into it, by a jump forward that lands in it, or because its times
/// came while it played. Not where somebody chose to be in it: after
/// a jump back into it by the remote, or in a play taken up again
/// inside it. Never on the crowd's word, which is the episode's and
/// not this file's: that is only ever the button. Never a recap.
///
/// And by sound only where at least two other episodes of the season
/// begin their intro at the same place: two episodes alone can share a
/// moment of the scene before it (measured: 2.5 s), and a
/// jump nobody pressed must not take a line of the story with it. With
/// fewer, the intro is the button's, as if the switch were off.
struct SkipsByItself: Equatable, Sendable {
    let isOn: Bool
    /// It happened, or was given up, in this play: from now on the
    /// intro is the button's.
    private(set) var isOver = false
    /// Where the remote's last jump landed, if it went back.
    private var cameBackTo: Double?
    private var jumped = false

    /// A play taken up again this far past the intro's start is inside
    /// it: nearer, it runs into it.
    static let aMoment = 5.0
    /// By sound, so many other episodes have to agree on where it begins.
    static let agreeing = 2

    enum Verdict: Equatable, Sendable {
        case skip
        /// Not by itself in this play, and why, for the log.
        case leave(String)
    }

    init(isOn: Bool) {
        self.isOn = isOn
    }

    /// The remote jumped: to where, and which way.
    mutating func jumped(to target: Double, forward: Bool) {
        jumped = true
        cameBackTo = forward ? nil : target
    }

    /// Somebody pressed "Skip intro" themselves.
    mutating func pressed() {
        isOver = true
    }

    /// Asked at every place the play says it is at. `runs`: the
    /// picture moves, with nothing over it that holds the remote. Nil:
    /// nothing to do now.
    mutating func verdict(for intro: Skippable?, at position: Double, resumedAt: Double?, runs: Bool) -> Verdict? {
        guard isOn, !isOver, let intro, intro.kind == .intro, intro.origin != .crowd, intro.isOffered(at: position) else { return nil }
        if intro.origin == .sound, intro.agreed < Self.agreeing {
            isOver = true
            return .leave("only \(intro.agreed) other episode(s) agree on where it begins")
        }
        if !jumped, let resumedAt, resumedAt > intro.start + Self.aMoment, resumedAt < intro.end {
            isOver = true
            return .leave("the play was taken up again inside it")
        }
        if let cameBackTo, cameBackTo >= intro.start, cameBackTo < intro.end {
            isOver = true
            return .leave("somebody went back into it")
        }
        guard runs else { return nil }
        isOver = true
        return .skip
    }
}
