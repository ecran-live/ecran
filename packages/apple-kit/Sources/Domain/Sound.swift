import Foundation

/// How loud a play's sound is, on a device whose app has a say in it.
///
/// A television's sound is its own remote's, and an app there has no
/// notion of it. A Mac's player has a level of its own under the Mac's:
/// a slider, a key up and a key down, and a way to be silent that keeps
/// the level for when it is not.
public struct Sound: Equatable, Sendable {
    /// From 0, silence, to 1, as loud as the device plays anything.
    public let level: Double
    /// Silent for now, the level kept.
    public let isMuted: Bool

    public init(level: Double, isMuted: Bool = false) {
        self.level = min(1, max(0, level.isFinite ? level : 1))
        self.isMuted = isMuted
    }

    /// Where nothing was set: as loud as the device plays.
    public static let standard = Sound(level: 1)
    /// How far a key's press moves the level, in hundredths.
    public static let step = 5

    /// The level as a slider or a key set it. A level that is set is
    /// meant to be heard: it ends a silence.
    public func at(_ level: Double) -> Sound {
        Sound(level: level, isMuted: false)
    }

    /// So many presses of a key, up or down: whole steps, so that the
    /// level after ten presses is the level ten presses say.
    public func moved(by steps: Int) -> Sound {
        let whole = Int((level * 100 / Double(Self.step)).rounded()) + steps
        return at(Double(whole * Self.step) / 100)
    }

    public var toggled: Sound { Sound(level: level, isMuted: !isMuted) }

    /// What is heard: nothing while it is silent.
    public var heard: Double { isMuted ? 0 : level }

    /// The level in whole hundredths, as a page says it: 65.
    public var percent: Int { Int((level * 100).rounded()) }
}

/// Where the sound's level is kept on this device, from one play to the
/// next.
public protocol SoundStore: Sendable {
    /// `Sound.standard` where nothing was set.
    func sound() -> Sound
    func keep(_ sound: Sound)
}
