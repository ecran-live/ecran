import Foundation
import Phrasebook

/// A position in a file as a clock reads: "12:34", or "1:02:03".
public enum ClockText {
    public static func of(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds > 0 else { return "0:00" }
        let total = Int(seconds)
        return total >= 3600
            ? String(format: "%d:%02d:%02d", total / 3600, total / 60 % 60, total % 60)
            : String(format: "%d:%02d", total / 60, total % 60)
    }

    /// What is left of a file, as somebody would say it: "19 min left",
    /// "1 h 40 min left", "under a minute left".
    public static func left(_ seconds: Double, in player: any PlayerPhrases = Phrasebook.english.player) -> String {
        guard seconds.isFinite, seconds >= 60 else { return player.underAMinuteLeft }
        let minutes = Int((seconds / 60).rounded())
        return player.left(hours: minutes / 60, minutes: minutes % 60)
    }
}
