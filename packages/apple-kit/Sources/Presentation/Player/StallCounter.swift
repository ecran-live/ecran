import Foundation

/// The stall counter, as measured in the rig.
///
/// A **stall** is the playback position frozen for at least 500 ms while
/// all of these hold: the user has not paused; playback has begun; the end
/// of the file has not been reached; no seek is in progress (a wait then
/// is a **seek wait**: from the seek until 1 s of playback has run past
/// it); the viewer has not just switched a track (a wait then is a
/// **track wait**: from the order until 1 s of playback has run past
/// it); and the app is active (a wait from
/// resigning active until 1 s of playback after it is active again is a
/// **background wait**, except that once the app is active again a wait
/// for data is a stall).
///
/// It is fed facts with the moment each happened and holds no clock, so
/// the same sequence always counts the same.
struct StallCounter {
    static let freezeThreshold: TimeInterval = 0.5
    /// A seek, a switch of a track, or a return from the background, is
    /// over once this much playback has run past it.
    static let settle: Double = 1.0
    /// An end of file is the file's own within this much of its length;
    /// short of that the player gave up on the stream.
    static let endIsWithin: Double = 5

    enum Kind: Equatable {
        case stall, seekWait, trackWait, backgroundWait
    }

    enum Event: Equatable {
        /// The position advanced for the first time: the start gate is over.
        case playbackBegan
        /// `number` counts within its kind.
        case began(Kind, number: Int, dataWait: Bool)
        /// `dataWait` false: the picture froze though no data was wanted
        /// (render, decode), which is still a stall.
        case ended(Kind, seconds: Double, why: String, dataWait: Bool)
        /// A stall that turned out to be the last frame of the file.
        case retracted
        /// The player gave up short of the file's end.
        case endedEarly(position: Double, duration: Double)
        case endOfFile
    }

    private(set) var stalls = 0
    private(set) var stallSeconds = 0.0
    /// Stalls during which nothing waited for data.
    private(set) var stallsNotData = 0
    private(set) var seekWaits = 0
    private(set) var seekWaitSeconds = 0.0
    private(set) var trackWaits = 0
    private(set) var trackWaitSeconds = 0.0
    private(set) var backgroundWaits = 0
    private(set) var backgroundSeconds = 0.0
    private(set) var playbackStarted = false
    private(set) var position = 0.0
    /// What is frozen right now.
    var frozen: Kind? { frozenSince == nil ? nil : kind }

    private var firstFrameShown = false
    private var lastPosition: Double?
    private var lastAdvanceAt: Date?
    private var userPaused = false
    private var eofReached = false
    private var finished = false
    private var seekPending = false
    private var restartSinceSeek = true
    private var advancedSinceSeek = 0.0
    private var trackPending = false
    private var advancedSinceTrack = 0.0
    private var kind = Kind.stall
    private var frozenSince: Date?
    private var sawDataWait = false
    /// The app is not active.
    private var appAway = false
    private var awayPending = false
    private var advancedSinceBack = 0.0
    private var starved = false

    mutating func firstFrame() {
        firstFrameShown = true
    }

    mutating func seekBegan() {
        seekPending = true
        restartSinceSeek = false
        advancedSinceSeek = 0
    }

    /// The frame at the seek's target is ready. The seek itself is over
    /// once the position has advanced `settle` from there.
    mutating func seekLanded() {
        restartSinceSeek = true
    }

    /// The viewer switched a subtitle or sound track in the middle of the
    /// play: the engine reads the file again from a little before the
    /// position, and a wait for that is the choice's, not the link's. It
    /// is over once the position has advanced `settle` from here.
    mutating func trackSwitched() {
        guard playbackStarted else { return }
        trackPending = true
        advancedSinceTrack = 0
    }

    /// Every change of the playback position.
    mutating func positionChanged(_ value: Double, at now: Date) -> [Event] {
        let previous = lastPosition
        lastPosition = value
        position = value
        guard let previous, firstFrameShown else { return [] }
        let delta = value - previous
        // Playback moving forward, as opposed to the jump a seek makes,
        // which may arrive before or after the frame at its target.
        let advanced = delta > 0 && (!seekPending || (restartSinceSeek && delta <= 1))
        guard advanced else { return [] }
        if seekPending {
            advancedSinceSeek += delta
            if advancedSinceSeek >= Self.settle { seekPending = false }
        }
        if trackPending {
            advancedSinceTrack += delta
            if advancedSinceTrack >= Self.settle { trackPending = false }
        }
        if awayPending, !appAway {
            advancedSinceBack += delta
            if advancedSinceBack >= Self.settle { awayPending = false }
        }
        var events: [Event] = []
        if !playbackStarted {
            playbackStarted = true
            events.append(.playbackBegan)
        }
        events += close(at: now, why: "position advanced")
        lastAdvanceAt = now
        return events
    }

    /// The engine's ten-a-second pulse. `readBlocked`: a read of the
    /// player is waiting for bytes that are not local.
    mutating func pulse(readBlocked: Bool, at now: Date) -> [Event] {
        guard playbackStarted, !userPaused, !eofReached, !finished, let last = lastAdvanceAt else { return [] }
        let waitingForData = starved || readBlocked
        if frozenSince != nil {
            if kind == .backgroundWait, !appAway, waitingForData {
                // The app is back and the picture is still frozen for want
                // of data: from here on it is a stall like any other.
                let events = close(at: now, why: "the app is active again and the play is waiting for data")
                awayPending = false
                lastAdvanceAt = now
                return events
            }
            if readBlocked { sawDataWait = true }
            return []
        }
        guard now.timeIntervalSince(last) >= Self.freezeThreshold else { return [] }
        frozenSince = last
        // Back in the foreground, only a freeze that is not a data wait is
        // still the background's (the picture coming back).
        kind = seekPending ? .seekWait
            : awayPending && (appAway || !waitingForData) ? .backgroundWait
            : trackPending ? .trackWait : .stall
        sawDataWait = waitingForData
        let number: Int
        switch kind {
        case .stall:
            stalls += 1
            number = stalls
        case .seekWait:
            seekWaits += 1
            number = seekWaits
        case .trackWait:
            trackWaits += 1
            number = trackWaits
        case .backgroundWait:
            backgroundWaits += 1
            number = backgroundWaits
        }
        return [.began(kind, number: number, dataWait: waitingForData)]
    }

    /// The engine paused itself for want of data, or stopped doing so.
    mutating func starvedChanged(_ value: Bool) {
        starved = value
        if value, frozenSince != nil { sawDataWait = true }
    }

    /// The app resigned active, or became active again.
    mutating func appActiveChanged(_ active: Bool, at now: Date) -> [Event] {
        guard active == appAway else { return [] }
        appAway = !active
        advancedSinceBack = 0
        guard !active else { return [] }
        awayPending = true
        // A stall under way is a stall up to here; the rest of the wait
        // belongs to the background.
        guard frozenSince != nil, kind == .stall else { return [] }
        let events = close(at: now, why: "the app left the foreground")
        lastAdvanceAt = now
        return events
    }

    /// The user's pause (the engine's own buffering pause is `starved`,
    /// and is exactly what a stall is).
    mutating func userPauseChanged(_ paused: Bool, at now: Date) -> [Event] {
        var events: [Event] = []
        if paused {
            events = close(at: now, why: "user paused")
        } else {
            lastAdvanceAt = now // the 500 ms run from the resume, not from before the pause
        }
        userPaused = paused
        return events
    }

    mutating func endOfFileChanged(_ eof: Bool, duration: Double, at now: Date) -> [Event] {
        var events: [Event] = []
        if eof {
            if duration > 0, position < duration - Self.endIsWithin {
                // The stream ended short of the file: the player gave up.
                events = close(at: now, why: "premature end of file")
                events.append(.endedEarly(position: position, duration: duration))
            } else if frozenSince != nil, kind == .stall {
                // The last frame of the file is not a stall.
                frozenSince = nil
                stalls -= 1
                events = [.retracted, .endOfFile]
            } else {
                events = close(at: now, why: "end of file")
                events.append(.endOfFile)
            }
        } else {
            lastAdvanceAt = now
        }
        eofReached = eof
        return events
    }

    /// The play is over: a wait under way is closed and counted.
    mutating func finish(at now: Date) -> [Event] {
        guard !finished else { return [] }
        let events = close(at: now, why: "the play was closed")
        finished = true
        return events
    }

    private mutating func close(at now: Date, why: String) -> [Event] {
        guard let since = frozenSince else { return [] }
        let seconds = max(0, now.timeIntervalSince(since))
        frozenSince = nil
        switch kind {
        case .seekWait: seekWaitSeconds += seconds
        case .trackWait: trackWaitSeconds += seconds
        case .backgroundWait: backgroundSeconds += seconds
        case .stall:
            stallSeconds += seconds
            if !sawDataWait { stallsNotData += 1 }
        }
        return [.ended(kind, seconds: seconds, why: why, dataWait: sawDataWait)]
    }
}
