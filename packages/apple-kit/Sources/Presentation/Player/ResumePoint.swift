import Foundation

/// What a stopped play leaves behind (the local resume position).
enum ResumePoint {
    /// A play stopped this early leaves nothing new.
    static let notBefore = 30.0

    enum Verdict: Equatable {
        /// Too early to matter: what was kept before stays as it was.
        case tooEarly
        /// The position to come back to.
        case resume(Double)
        /// In the credits, so the file counts as watched: from where the
        /// file itself says they begin (`EndCredits`), and in any file
        /// in its last 60 s, or the last 3 % of a long one.
        case watched
    }

    /// `credits`: where the file's own chapters say its credits begin;
    /// nil where it names none.
    static func verdict(position: Double, duration: Double, credits: Double? = nil) -> Verdict {
        guard duration > 0, position >= notBefore else { return .tooEarly }
        return position < watchedFrom(duration: duration, credits: credits) ? .resume(position) : .watched
    }

    /// Where a file of this length begins to count as watched: its last
    /// 60 s, or the last 3 % of a long one, or its named credits if
    /// they begin sooner.
    static func watchedFrom(duration: Double, credits: Double? = nil) -> Double {
        min(duration - max(60, duration * 0.03), credits ?? .infinity)
    }
}
