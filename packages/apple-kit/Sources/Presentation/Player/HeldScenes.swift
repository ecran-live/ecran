import Domain
import Foundation

/// The pictures over the knob in one hold of an arrow:
/// which place was asked last, what came back for it, and for the log
/// how many pictures there were, how long the knob waited for each, and
/// how many places asked had none.
///
/// Over the knob stands the scene under it or nothing (the clock
/// alone): a picture stays while the knob runs
/// on only as long as it is still that place's (`ScenePicture.shows`),
/// and a place that has none takes the last one away.
struct HeldScenes: Equatable {
    /// The last answer, and the place it was asked for.
    private var picture: ScenePicture?
    private var askedFor: Double?
    private(set) var shown = 0
    private(set) var missing = 0
    /// How long each asking that brought a picture took, from the
    /// asking to the answer, in seconds.
    private var waits: [Double] = []

    /// Whether that place is worth an asking: not the one just answered
    /// (a knob stopped a little before the file's end stays there).
    func asks(_ place: Double) -> Bool {
        askedFor != place
    }

    mutating func answered(_ picture: ScenePicture?, for place: Double, after seconds: Double = 0) {
        askedFor = place
        guard let picture, picture.shows(place) else {
            missing += 1
            self.picture = nil
            return
        }
        waits.append(seconds)
        // The same keyframe again is the same picture, counted once.
        if picture.at != self.picture?.at { shown += 1 }
        self.picture = picture
    }

    /// What stands over a knob that is at `place` now.
    func picture(at place: Double) -> ScenePicture? {
        guard let picture, picture.shows(place) else { return nil }
        return picture
    }

    /// For the hold's line in the log: ", 14 picture(s) over the knob
    /// (each 21 ms after its asking in the middle, 40 ms at the
    /// slowest), none at 2 place(s) asked"; nothing where none was asked.
    var words: String {
        guard shown + missing > 0 else { return "" }
        var words = ", \(shown) picture(s) over the knob"
        let sorted = waits.sorted()
        if let slowest = sorted.last {
            words += String(format: " (each %.0f ms after its asking in the middle, %.0f ms at the slowest)",
                            sorted[sorted.count / 2] * 1000, slowest * 1000)
        }
        return words + (missing > 0 ? ", none at \(missing) place(s) asked" : "")
    }
}
