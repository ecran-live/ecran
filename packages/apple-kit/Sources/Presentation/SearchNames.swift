import Domain
import Foundation

/// A name the search offers to pick: what a press on it types, and what
/// the line of names shows for it (a long name is shown short).
public struct SearchName: Hashable, Sendable, Identifiable {
    public let name: String
    public let shown: String

    public var id: String { name }

    public init(name: String, shown: String) {
        self.name = name
        self.shown = shown
    }
}

/// The names the search offers to pick, so that a name is finished with
/// one press and not letter by letter.
///
/// Before anything is typed they are what the Apple TV already knows of
/// whoever is watching: their list, then what they watched. Nobody is
/// asked for those.
///
/// Once letters are typed, a name is offered when one of its words
/// begins with them, letter for letter once capitals, accents and
/// punctuation are put aside: "fr" offers "Friends", "run" offers "Blade
/// Runner", "wars m" offers "Star Wars: Maul". Nothing is guessed and
/// nothing near enough counts. The viewer's own come first, and from
/// the letters the catalogue is asked for (`SearchModel.shortestQuery`)
/// what it found follows, in its own order, a series and a film in turn.
enum SearchNames {
    /// More than this is a list to read, not a pick.
    static let most = 6

    /// A name longer than this is shown short: three of them fit beside
    /// a keyboard that is a grid, where two long ones filled the line.
    static let longest = 20

    static func offered(for typed: String, own: [Title], found: SearchResults?) -> [String] {
        let letters = plain(typed)
        let catalogueIsAsked = letters.count >= SearchModel.shortestQuery
        var names: [String] = []
        var seen: Set<String> = [letters] // a name that is typed already finishes nothing
        for title in own + (catalogueIsAsked ? inTurn(found) : []) where names.count < most {
            let name = plain(title.name)
            guard !name.isEmpty, letters.isEmpty || begins(aWordOf: name, with: letters), seen.insert(name).inserted else { continue }
            names.append(title.name)
        }
        return names
    }

    /// Whether a word of the name begins with these letters; both plain.
    static func begins(aWordOf name: String, with letters: String) -> Bool {
        (" " + name).contains(" " + letters)
    }

    /// Lower case, no accents, and nothing but letters, digits and
    /// single spaces.
    static func plain(_ text: String) -> String {
        let folded = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        let kept = folded.map { $0.isLetter || $0.isNumber ? $0 : " " }
        return String(kept).split(separator: " ").joined(separator: " ")
    }

    // MARK: what the line shows

    /// The names as the line shows them. One that is longer than
    /// `longest` is cut after the words that fit, and ends in "…". What
    /// is left of it has to tell it from the other names offered with
    /// it: while it could as well begin one of those ("Star Wars:
    /// Episode…" beside Episode V), it keeps one more word. A cut never
    /// ends on punctuation or on a joining word ("Star Wars: The…").
    static func shown(_ names: [String]) -> [SearchName] {
        let words = names.map { $0.split(separator: " ") }
        let plainNames = names.map { plain($0) + " " }
        var kept = words.map(fitting)
        var grew = true
        while grew {
            grew = false
            for index in names.indices where kept[index] < words[index].count {
                let start = plain(head(words[index], kept[index])) + " "
                let beginsAnother = plainNames.indices.contains { $0 != index && plainNames[$0].hasPrefix(start) }
                if beginsAnother {
                    kept[index] += 1
                    grew = true
                }
            }
        }
        return names.indices.map { index in
            let isWhole = kept[index] == words[index].count
            return SearchName(name: names[index], shown: isWhole ? names[index] : head(words[index], kept[index]) + "…")
        }
    }

    /// How many of a name's words fit in `longest` letters: all of them
    /// when the name does, and never none.
    private static func fitting(_ words: [Substring]) -> Int {
        guard words.joined(separator: " ").count > longest else { return words.count }
        var kept = 0
        var length = 0
        for word in words {
            let longer = length + (kept == 0 ? 0 : 1) + word.count
            if longer > longest, kept > 0 { break }
            length = longer
            kept += 1
        }
        return kept
    }

    /// A name's first words as a cut shows them: back to a word that
    /// can end a name (not "Star Wars: The", not "Maul -"), and without
    /// the punctuation after it.
    private static func head(_ words: [Substring], _ kept: Int) -> String {
        var head = Array(words.prefix(kept))
        while head.count > 1, let last = head.last, !canEnd(last) { head.removeLast() }
        var text = head.joined(separator: " ")
        while let last = text.last, !(last.isLetter || last.isNumber) { text.removeLast() }
        return text
    }

    private static let joiningWords: Set<String> = ["the", "a", "an", "of", "and", "in", "to"]

    private static func canEnd(_ word: Substring) -> Bool {
        let letters = plain(String(word))
        return !letters.isEmpty && !joiningWords.contains(letters)
    }

    /// The first series, the first film, the second series, and so on.
    private static func inTurn(_ found: SearchResults?) -> [Title] {
        guard let found else { return [] }
        var titles: [Title] = []
        for index in 0..<max(found.series.count, found.films.count) {
            if index < found.series.count { titles.append(found.series[index]) }
            if index < found.films.count { titles.append(found.films[index]) }
        }
        return titles
    }
}
