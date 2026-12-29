import Foundation

/// What a TV set is asked to show a play in: so many pictures a second,
/// in this range of light.
public struct DisplayRequest: Equatable, Sendable {
    public let hertz: Double
    public let range: VideoRange

    public init(hertz: Double, range: VideoRange = .standard) {
        self.hertz = hertz
        self.range = range
    }

    /// What a file's picture asks of the set: its own rate, as one of
    /// the rates sets have (`DisplayRate`). Nil where the file says no
    /// rate, or one no set has: nothing is asked then.
    ///
    /// The range asked for is the standard one whatever the file's own:
    /// the player draws every picture in the standard
    /// range today, and a set switched to a wider one would show that
    /// picture wrongly.
    public init?(showing video: VideoFormat) {
        guard let hertz = DisplayRate.of(video.framesPerSecond) else { return nil }
        self.init(hertz: hertz, range: .standard)
    }
}

/// The rates pictures are made at, which are the rates a TV set has a
/// mode for (a set shows 25 as 50 and 30 as 60: that is the Apple TV's
/// to choose, not the app's).
public enum DisplayRate {
    public static let known: [Double] = [24000.0 / 1001, 24, 25, 30000.0 / 1001, 30, 48, 50, 60000.0 / 1001, 60]
    /// How far from one of them a file's header may be and still mean
    /// it: files say 23.98, or 23.81 from a careless muxer.
    public static let tolerance = 0.01

    /// The known rate a file's own means: the nearest one, where that
    /// is within a hundredth of it. 23.976 stays 23.976 and is never
    /// made 24: a set at 24 would repeat a picture every 42 s.
    public static func of(_ framesPerSecond: Double?) -> Double? {
        guard let rate = framesPerSecond, rate.isFinite, rate > 0,
              let nearest = known.min(by: { abs($0 - rate) < abs($1 - rate) }),
              abs(nearest - rate) / nearest <= tolerance else { return nil }
        return nearest
    }
}

/// Whether a TV set may be asked at all, and what the app looked
/// through to learn it: the Apple TV's word is read from a window of
/// the app, and an app without one has nobody to ask. The two are
/// told apart because they are mended in different places: the one in
/// the Apple TV's Settings, by whoever holds the remote; the other in
/// the app.
public struct DisplayStanding: Equatable, Sendable {
    public enum Permission: Equatable, Sendable {
        /// The Apple TV lets an app ask.
        case allowed
        /// The Apple TV's own setting does not ("Match Content" is off).
        case off
        /// The app has no window to ask through.
        case noScreen
        /// The app's own setting says not to ask (Settings > "The
        /// TV's frame rate": off until somebody turns it on).
        case notChosen
    }

    public let permission: Permission
    /// The app's window scenes and their windows when it looked.
    public let scenes: Int
    public let windows: Int
    /// Whether the window asked through was the key one (the first one
    /// otherwise).
    public let throughKeyWindow: Bool
    /// Through how many of those windows the Apple TV says an app may
    /// ask: all of them or none, unless windows differ.
    public let windowsAllowing: Int

    public init(permission: Permission, scenes: Int = 1, windows: Int = 1, throughKeyWindow: Bool = true, windowsAllowing: Int? = nil) {
        self.permission = permission
        self.scenes = scenes
        self.windows = windows
        self.throughKeyWindow = throughKeyWindow
        self.windowsAllowing = windowsAllowing ?? (permission == .allowed ? windows : 0)
    }
}

/// What came of asking a TV set for a mode.
public enum DisplayAnswer: Equatable, Sendable {
    /// The Apple TV's own setting does not let an app ask ("Match
    /// Content" is off): nothing was asked.
    case notAllowed
    /// The app had no window to ask through: nothing was asked.
    case noScreen
    /// The app's own setting says not to ask: nothing was asked.
    case notChosen
    /// The same was asked for the play before and the set was left
    /// there: nothing to switch.
    case asItWas
    /// The set switched, and was dark for so long.
    case switched(seconds: Double)
    /// It was asked and began no switch: it shows that already, or has
    /// no such mode.
    case noSwitch
    /// A switch began and was not over when the waiting ended.
    case notOver(seconds: Double)
}
