import Foundation
import Phrasebook

/// How long until a play begins, guessed from how fast the start gate
/// fills: the seconds of video still missing, at the rate they have
/// been arriving. A guess, so the screen says "about", and it says
/// nothing where there is no rate to guess from: no number here moves
/// by the clock alone.
struct StartEstimate {
    private var marks: [(at: TimeInterval, ahead: Double)] = []
    /// Seconds to go, as last guessed; nil: nothing to go by.
    private(set) var seconds: Double?

    /// The rate is taken over this many of the engine's samples (one a
    /// second), and over no less than `leastSpan` seconds of them.
    static let window = 9
    static let leastSpan = 5.0

    /// With each of the engine's samples while the gate is closed:
    /// `ahead`, the seconds of video local past the start; `gate`, how
    /// many the start waits for.
    mutating func sampled(ahead: Double?, at time: TimeInterval, gate: Double) {
        guard let ahead else { return }
        marks.append((time, ahead))
        if marks.count > Self.window { marks.removeFirst() }
        guard let first = marks.first, time - first.at >= Self.leastSpan else { return }
        let rate = (ahead - first.ahead) / (time - first.at)
        // Nothing arriving, or so little that the number would be a
        // guess about the sources, not about this start.
        guard rate > 0.02 else {
            seconds = nil
            return
        }
        let fresh = max(0, gate - ahead) / rate
        // A guess does not creep up: it stays until it is clearly wrong.
        if let said = seconds, fresh > said, fresh < said * 1.5 { return }
        seconds = fresh
    }

    /// "about 15 seconds", "about a minute", "about 3 minutes". Nil
    /// under three seconds (it is starting) and past ten minutes (not a
    /// wait anybody is helped by a number for).
    static func words(_ seconds: Double, in player: any PlayerPhrases = Phrasebook.english.player) -> String? {
        switch seconds {
        case ..<3: return nil
        case ..<10: return player.about(seconds: Int(seconds.rounded()))
        case ..<52.5: return player.about(seconds: Int((seconds / 5).rounded()) * 5)
        case ..<90: return player.aboutAMinute
        case ..<600: return player.about(minutes: Int((seconds / 60).rounded()))
        default: return nil
        }
    }

    var words: String? { words(in: Phrasebook.english.player) }

    func words(in player: any PlayerPhrases) -> String? {
        seconds.flatMap { Self.words($0, in: player) }
    }
}
