import Domain
import Foundation
import Phrasebook

// The app's words for the catalogue's values, in the language it speaks:
// what a page says of a season and of an episode, on any device.

public extension Season {
    /// "Season 3"; "Specials" for the season the catalogue numbers 0.
    func label(in title: any TitlePhrases) -> String { isSpecials ? title.specials : title.season(number) }
}

public extension Episode {
    /// Its name; "Episode 4" where the catalogue has none for it.
    func displayName(in title: any TitlePhrases) -> String { name ?? title.episode(number) }

    /// "6 May 2004", or "Airs 6 May 2027" for one still to come. Nil
    /// where the catalogue names no day.
    func airedText(in phrases: Phrasebook, now: Date = .now) -> String? {
        guard let aired else { return nil }
        let day = phrases.shortDay(aired)
        return hasAired(by: now) ? day : phrases.title.airs(day)
    }
}
