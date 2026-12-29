import Foundation

/// What the side of the picture says for a moment after a jump made
/// over the bare picture, where no bar comes up to show it: "+10 s".
///
/// Presses the same way while the mark is up are one jump, and it says
/// their sum; a press the other way begins a new one. It says how far
/// the picture really goes: a file's two ends stop a jump short.
public struct JumpMark: Equatable, Sendable {
    /// Where the picture was at the first press.
    public let from: Double
    /// What the presses asked for, summed: +20, or -10.
    public let asked: Double
    /// The file's length; 0 while it is not known.
    public let duration: Double

    public init(from: Double, asked: Double, duration: Double) {
        self.from = from
        self.asked = asked
        self.duration = duration
    }

    /// Forward: it is drawn at the right of the picture. Back: at the left.
    public var isForward: Bool { asked > 0 }

    /// How far the picture goes, in whole seconds, back as a negative
    /// number: no further than the file's beginning, or its end once
    /// its length is known.
    public var seconds: Int {
        let end = duration > 0 ? duration : Double.infinity
        let lands = min(end, max(0, from + asked))
        return Int((lands - from).rounded())
    }

    /// "+10 s", "−10 s", "+1 min 30 s". Nil where the picture does not
    /// move at all (a jump back at the very beginning): nothing is said
    /// of a jump that was none.
    public var text: String? {
        let seconds = self.seconds
        guard seconds != 0 else { return nil }
        let sign = seconds > 0 ? "+" : "−"
        let size = abs(seconds)
        if size < 60 { return "\(sign)\(size) s" }
        return size % 60 == 0 ? "\(sign)\(size / 60) min" : "\(sign)\(size / 60) min \(size % 60) s"
    }

    /// The mark after one more press, made while this one was up, with
    /// the picture at `position`.
    public func pressed(_ seconds: Double, at position: Double, duration: Double) -> JumpMark {
        (seconds > 0) == isForward
            ? JumpMark(from: from, asked: asked + seconds, duration: duration)
            : JumpMark(from: position, asked: seconds, duration: duration)
    }
}
