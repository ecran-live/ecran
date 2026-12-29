import Domain

/// Where a file's recap is, from the file's own chapters: a chapter
/// that whoever made the file named as the recap, as long as the
/// chapter after it says where it ends. As with the intro
/// (`IntroSkip`), the name has to be one of these, whole.
enum RecapSkip {
    /// In lower case, with nothing but letters and single spaces:
    /// "Previously on Lost" is not one of them, and is left alone.
    static let names: Set<String> = [
        "recap", "previously", "previously on", "last time", "last time on", "the story so far", "story so far",
    ]

    static func recap(in chapters: [Chapter]) -> Skippable? {
        let ordered = chapters.sorted { $0.start < $1.start }
        for (index, chapter) in ordered.enumerated() where index + 1 < ordered.count {
            guard let name = chapter.plainName, names.contains(name) else { continue }
            let end = ordered[index + 1].start
            guard end - chapter.start >= Skippable.shortest, end - chapter.start <= Skippable.longest else { continue }
            return Skippable(kind: .recap, start: chapter.start, end: end, origin: .chapters)
        }
        return nil
    }
}
