import Foundation

/// Left or right of the remote held down on the bar's line.
///
/// While it is held, the line's knob and the bar's clock run that way,
/// faster and faster the longer it is held; the picture goes there once, at the
/// release. One jump, so one request to the server however far the hold
/// went: a jump for every step of the way would ask it for a place in
/// the file ten times a second.
public struct LineHold: Equatable, Sendable {
    /// Where the play was when the hold began.
    public let from: Double
    public let isForward: Bool
    /// The file's length.
    public let duration: Double

    public init(from: Double, isForward: Bool, duration: Double) {
        self.from = from
        self.isForward = isForward
        self.duration = duration
    }

    /// How fast the knob runs at first, in seconds of the file for each
    /// second held: two presses' worth, slow enough to stop on a scene.
    static let firstSpeed = 20.0
    /// It runs twice as fast after every so long held, and gathers
    /// that speed all the while, not in steps: held in steps of two
    /// seconds it feels constant with the remote in hand, since most
    /// holds are over before the first step.
    static let doublesEvery: TimeInterval = 1.5
    /// And no faster than this, ten minutes of the file a second: a
    /// film from end to end in about 17 s, an episode in under 8.
    static let fastest = 600.0
    /// The knob stops this far before the file's end: a hold looks for
    /// a place, it does not end the file. A press from there does.
    static let beforeTheEnd = 10.0

    /// How fast the knob runs after so long held.
    public static func speed(after held: TimeInterval) -> Double {
        min(fastest, firstSpeed * pow(2, max(0, held) / doublesEvery))
    }

    /// How far the knob has run after so long held: the speed above,
    /// summed over the time held.
    public static func distance(after held: TimeInterval) -> Double {
        let held = max(0, held)
        // When the speed stops growing.
        let fullSpeedAt = doublesEvery * log2(fastest / firstSpeed)
        let gathering = min(held, fullSpeedAt)
        let whileGathering = firstSpeed * doublesEvery / log(2) * (pow(2, gathering / doublesEvery) - 1)
        return whileGathering + fastest * (held - gathering)
    }

    /// Where the knob is after so long held: no further back than the
    /// file's beginning, no further on than a little before its end
    /// (and never back from where it began, in a hold forward that
    /// began past that).
    public func target(after held: TimeInterval) -> Double {
        let far = Self.distance(after: held)
        guard isForward else { return max(0, from - far) }
        return min(from + far, max(from, duration - Self.beforeTheEnd))
    }
}
