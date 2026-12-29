import Domain

/// Where a file's closing credits begin, from the file's own chapters:
/// a chapter that whoever made the file named as the credits, in the
/// second half of the file. A file whose chapters name none, or that
/// has no chapters, has no such place by its own word: the app does
/// not guess. For an episode the server may then know one, read off
/// the picture of the file's ending (`CreditsPlan` says whose word
/// counts).
enum EndCredits {
    /// What a chapter is called when it is the credits, as
    /// `Chapter.plainName` has it. The name has to be one of these,
    /// whole: "Credits and Forward" is a scene.
    static let names: Set<String> = [
        "credits", "end credits", "closing credits", "end titles", "ending", "ed", "outro",
    ]
    /// Credits that leave less than this of the file are the end of the
    /// file: nothing is worth offering there.
    static let shortest = 5.0

    /// Seconds from the beginning of the file; nil where the file names
    /// none, or while its length is not known. Of several, the last.
    static func start(in chapters: [Chapter], duration: Double) -> Double? {
        guard duration > 0 else { return nil }
        return chapters
            .filter { chapter in
                guard let name = chapter.plainName, names.contains(name) else { return false }
                return holds(chapter.start, in: duration)
            }
            .map(\.start)
            .max()
    }

    /// Whether a place can be where a file of this length begins its
    /// credits, whoever says so: in its second half, and not at its
    /// very end.
    static func holds(_ start: Double, in duration: Double) -> Bool {
        duration > 0 && start >= duration / 2 && duration - start >= shortest
    }
}
