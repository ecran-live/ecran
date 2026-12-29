import Domain
import Foundation

/// What was asked of the TV set and what it did, in the log's words.
enum DisplayWords {
    /// Why nothing was asked, with what the app looked through: the
    /// log must tell an Apple TV whose setting is off from an app that
    /// found no window to ask through.
    static func notAsked(_ standing: DisplayStanding) -> String {
        let looked = "\(standing.windows) window(s) in \(standing.scenes) scene(s)"
        switch standing.permission {
        case .allowed:
            return "not asked"
        case .off:
            let others = standing.windowsAllowing > 0 ? "; \(standing.windowsAllowing) other window(s) said it may" : ""
            return "\(notAllowed); tvOS said so through \(standing.throughKeyWindow ? "the key window" : "the first window (none is key)"), of \(looked)\(others)"
        case .noScreen:
            return "\(noScreen) (\(looked))"
        case .notChosen:
            return notChosen
        }
    }

    static func short(_ standing: DisplayStanding) -> String {
        switch standing.permission {
        case .allowed: return "TV not asked"
        case .off: return "TV not asked (Match Content off)"
        case .noScreen: return "TV not asked (no screen to ask through)"
        case .notChosen: return notChosenShort
        }
    }

    static let notChosen = "not asked: the app is set not to match the TV to what plays (its Settings > The TV's frame rate)"
    static let notChosenShort = "TV not asked (off in the app's settings)"
    static let notAllowed = "not asked: the Apple TV is set not to match the TV to what plays (its Settings > Video and Audio > Match Content)"
    static let noScreen = "not asked: the app has no window to ask the Apple TV through"

    static func of(_ answer: DisplayAnswer, to request: DisplayRequest) -> String {
        let asked = "\(VideoWords.rate(request.hertz)) Hz in \(request.range == .standard ? "the standard range" : VideoWords.range(request.range))"
        switch answer {
        case .notAllowed:
            return notAllowed
        case .noScreen:
            return noScreen
        case .notChosen:
            return notChosen
        case .asItWas:
            return "the TV stays at \(asked), as the play before left it"
        case .switched(let seconds):
            return String(format: "the TV was asked for \(asked) and switched in %.1f s", seconds)
        case .noSwitch:
            return "the TV was asked for \(asked) and began no switch: it shows that already, or has no such mode"
        case .notOver(let seconds):
            return String(format: "the TV was asked for \(asked) and its switch was not over after %.1f s; the play goes on", seconds)
        }
    }

    /// The same in a few words, for a play's summary line.
    static func short(_ answer: DisplayAnswer, to request: DisplayRequest) -> String {
        let hertz = "TV at \(VideoWords.rate(request.hertz)) Hz"
        switch answer {
        case .notAllowed: return "TV not asked (Match Content off)"
        case .noScreen: return "TV not asked (no screen to ask through)"
        case .notChosen: return notChosenShort
        case .asItWas: return "\(hertz) (as it was)"
        case .switched(let seconds): return String(format: "\(hertz) (switched in %.1f s)", seconds)
        case .noSwitch: return "\(hertz) (no switch)"
        case .notOver(let seconds): return String(format: "\(hertz) (switch not over after %.1f s)", seconds)
        }
    }

    /// The set was asked at the press of Play, from what an earlier
    /// play found, and the file is held until it answers.
    static func ahead(_ request: DisplayRequest, of remembered: RememberedPicture, episode: Bool) -> String {
        "the TV is asked for \(VideoWords.rate(request.hertz)) Hz ahead of the file, which is what "
            + (episode ? "the series' episode played before was" : "this release was when it played before")
            + "; the file is not opened until the TV has answered"
    }

    /// The file said it is something else than was asked for ahead.
    static func notAsRemembered(_ video: VideoFormat, asked: DisplayRequest) -> String {
        "the file is \(video.framesPerSecond.map { VideoWords.rate($0) } ?? "of no known rate") a second, not the "
            + "\(VideoWords.rate(asked.hertz)) asked for ahead"
    }

    /// Why a file's picture asks nothing of the set.
    static func nothingToAsk(for video: VideoFormat) -> String {
        video.framesPerSecond.map { "not asked: \(VideoWords.rate($0)) a second is no rate a TV has a mode for" }
            ?? "not asked: the file says no rate"
    }
}
