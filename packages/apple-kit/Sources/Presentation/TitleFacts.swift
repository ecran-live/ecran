import Domain
import Foundation
import Phrasebook

/// One thing a title's page says about the title beyond its overview:
/// a heading and its words ("Director", "Ridley Scott").
public struct TitleFact: Equatable, Sendable, Identifiable {
    public let label: String
    public let text: String

    public init(_ label: String, _ text: String) {
        self.label = label
        self.text = text
    }

    public var id: String { label }
}

/// What the catalogue knows of a title, in the page's words. Only what
/// it does know: a fact it has nothing for is left out, never guessed.
public enum TitleFacts {
    /// For a film's page, which has the room under its buttons: who
    /// made it, who is in it, when and where, and what it won.
    public static func list(of detail: TitleDetail, in phrases: Phrasebook = .english) -> [TitleFact] {
        let title = phrases.title
        var facts: [TitleFact] = []
        func add(_ heading: String, _ names: [String]) {
            guard !names.isEmpty else { return }
            facts.append(TitleFact(heading, names.joined(separator: ", ")))
        }
        add(title.directors(detail.directors.count), detail.directors)
        add(title.writers(detail.writers.count), detail.writers)
        add(title.cast, detail.cast)
        if let released = detail.released { facts.append(TitleFact(title.released, phrases.longDay(released))) }
        if let country = detail.country { facts.append(TitleFact(title.madeIn, country)) }
        if let awards = detail.awards { facts.append(TitleFact(title.awards, awards)) }
        return facts
    }

    /// For a series' page, whose lower half is its episodes: one small
    /// line. "With David Schwimmer, Jennifer Aniston  ·  By David
    /// Crane, Marta Kauffman  ·  United States". Nil with nothing to say.
    public static func line(of detail: TitleDetail, in title: any TitlePhrases = Phrasebook.english.title) -> String? {
        let parts = [
            detail.cast.isEmpty ? nil : title.with(detail.cast.prefix(3).joined(separator: ", ")),
            detail.writers.isEmpty ? nil : title.by(detail.writers.prefix(2).joined(separator: ", ")),
            detail.country,
        ].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: "  ·  ")
    }

    /// "25 June 1982": the day as the catalogue has it, whatever the
    /// Apple TV's own time zone is.
    static func day(_ date: Date) -> String {
        Phrasebook.english.longDay(date)
    }
}
