import Domain

/// The app's start gate on the local path: playback waits until 20 s of
/// video are ahead, or the whole file is local if that comes sooner.
/// The first frame is shown and held meanwhile.
///
/// On a fast link it does not wait that long: with the first picture
/// on the screen, a few seconds ahead are enough where the film arrives
/// several times faster than it plays, since what is ahead then only
/// grows. The 20 s stay the rule wherever it does not: a slow link, a
/// file the server is still waiting on its sources for.
struct StartGate {
    static let seconds = 20.0
    /// On a fast link: this much ahead,
    static let quickSeconds = 5.0
    /// and the film arriving this many times faster than it plays.
    static let quickRate = 4.0

    enum Verdict: Equatable {
        case wait
        /// Open, with why, for the log.
        case open(String)
    }

    private(set) var isOpen = false
    private var samplesWithoutDuration = 0

    /// Asked with each of the engine's samples until it opens.
    mutating func check(_ sample: EngineSample, firstFrameShown: Bool) -> Verdict {
        guard !isOpen else { return .open("already open") }
        var reason: String?
        if sample.complete {
            reason = "the whole file is local"
        } else if let ahead = sample.ahead, ahead >= Self.seconds {
            reason = String(format: "%.1f s ahead", ahead)
        } else if firstFrameShown, let ahead = sample.ahead, ahead >= Self.quickSeconds,
                  let arriving = sample.arriving, arriving >= Self.quickRate {
            reason = String(format: "%.1f s ahead, and the film arrives %.0f times as fast as it plays", ahead, arriving)
        } else if firstFrameShown, !sample.durationKnown {
            // Without a duration there is no "seconds ahead" to wait for.
            samplesWithoutDuration += 1
            if samplesWithoutDuration >= 3 { reason = "no duration, so no gate" }
        }
        guard let reason else { return .wait }
        isOpen = true
        return .open(reason)
    }
}
