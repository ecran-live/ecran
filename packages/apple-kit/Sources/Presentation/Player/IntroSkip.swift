import Domain

/// The part of a file that the file itself calls its intro.
public struct Intro: Equatable, Sendable {
    public let start: Double
    /// Where the chapter after it begins: where a skip lands.
    public let end: Double
}

/// Where a file's intro is, from the file's own chapters: a chapter
/// that whoever made the file named as the intro, as long as the
/// chapter after it says where it ends. This is the first word on it
/// and the surest (`SkipPlan`); for an episode whose file names none,
/// the server is asked what it found by itself (`SkipSource`). The app
/// guesses nothing.
enum IntroSkip {
    /// What a chapter is called when it is the intro, in lower case and
    /// without anything but letters and single spaces. The name has to
    /// be one of these, whole: "Introduction to Chemistry" is a scene.
    static let names: Set<String> = [
        "intro", "opening", "op", "opening credits", "opening titles", "main title", "main titles", "title sequence",
    ]
    /// A chapter shorter than this is not worth a button, and one longer
    /// is not an intro, whatever it is called.
    static let shortest = Skippable.shortest
    static let longest = Skippable.longest
    /// The offer goes this long before the intro ends: a press that late
    /// would only make the picture jump.
    static let margin = Skippable.margin

    static func intro(in chapters: [Chapter]) -> Intro? {
        let ordered = chapters.sorted { $0.start < $1.start }
        for (index, chapter) in ordered.enumerated() where index + 1 < ordered.count {
            guard let name = chapter.plainName, names.contains(name) else { continue }
            let end = ordered[index + 1].start
            guard end - chapter.start >= shortest, end - chapter.start <= longest else { continue }
            return Intro(start: chapter.start, end: end)
        }
        return nil
    }

    /// Whether the skip is offered at this place in the file.
    static func offers(_ intro: Intro, at position: Double) -> Bool {
        position >= intro.start && position < intro.end - margin
    }
}
