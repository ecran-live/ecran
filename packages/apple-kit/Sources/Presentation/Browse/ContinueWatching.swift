import Domain
import Foundation
import Phrasebook

/// One card of the "Continue watching" row: a film or an episode to go
/// on with, or the episode after the one that was finished.
public struct ContinueItem: Identifiable, Hashable, Sendable {
    public let intent: PlayIntent
    /// How much of it has played, 0 to 1; 0 for an episode not begun.
    public let fraction: Double
    /// "S10 · E1 · 19 min left", "Next: S10 · E2", "1 h 40 min left",
    /// "New episode · S6 · E13".
    public let caption: String
    /// A new episode of a series somebody follows: the card says so,
    /// and leads the row.
    public let isNew: Bool

    public init(intent: PlayIntent, fraction: Double, caption: String, isNew: Bool = false) {
        self.intent = intent
        self.fraction = fraction
        self.caption = caption
        self.isNew = isNew
    }

    public var id: Playable { intent.playable }
    public var title: Title { intent.title }
    /// The episode's own picture, else the title's wide one.
    public var art: URL? { intent.episode?.still ?? intent.title.backdrop ?? intent.title.poster }
}

/// "Continue watching", as the server says it: the app words each line
/// and works none of it out.
enum ContinueWatching {
    /// The row as a server says it (`ContinuingLine`), in the server's
    /// order: each line worded, and none worked out. The device's own
    /// history says only what the server's line does not: a name where
    /// the catalogue has none for the title (a line with neither is left
    /// out), and an episode's own name, which the catalogue is asked for
    /// where the history has not played that episode.
    static func items(said lines: [ContinuingLine], known entries: [WatchEntry], catalogue: any Catalogue,
                      in phrases: Phrasebook = .english) async -> [ContinueItem] {
        var seen = Set<String>()
        let drawn = lines.filter { seen.insert($0.title.id).inserted }
        return await withTaskGroup(of: (Int, ContinueItem?).self) { group in
            for (index, line) in drawn.enumerated() {
                group.addTask { (index, await item(said: line, known: entries, catalogue: catalogue, in: phrases)) }
            }
            var found: [(Int, ContinueItem)] = []
            for await (index, item) in group {
                if let item { found.append((index, item)) }
            }
            return found.sorted { $0.0 < $1.0 }.map(\.1)
        }
    }

    private static func item(said line: ContinuingLine, known entries: [WatchEntry], catalogue: any Catalogue,
                             in phrases: Phrasebook) async -> ContinueItem? {
        var title = line.title
        if title.name.isEmpty {
            guard let kept = entries.first(where: { ($0.title?.id ?? $0.playable.titleID) == title.id })?.title, !kept.name.isEmpty else { return nil }
            title = kept
        }
        var episode = line.episode
        if let said = line.episode {
            // The episode in the catalogue's words, its picture as the line says it.
            var words = entries.first { $0.playable == said.playable }?.episode
            if words == nil { words = (try? await catalogue.detail(of: line.title))?.episodes.first { $0.playable == said.playable } }
            if let words {
                episode = Episode(seriesID: said.seriesID, season: said.season, number: said.number, name: words.name, overview: words.overview,
                                  aired: words.aired, still: said.still ?? words.still)
            }
        }
        let intent = PlayIntent(title: title, episode: episode)
        switch line.why {
        case .left(let position, let duration):
            let caption = [episode?.place, ClockText.left(max(0, duration - position), in: phrases.player)].compactMap { $0 }.joined(separator: " · ")
            return ContinueItem(intent: intent, fraction: min(1, max(0, position / duration)), caption: caption)
        case .next:
            guard let episode else { return nil }
            return ContinueItem(intent: intent, fraction: 0, caption: phrases.browse.next(episode.place))
        case .new:
            guard let episode else { return nil }
            return ContinueItem(intent: intent, fraction: 0, caption: phrases.browse.newEpisode(episode.place), isNew: true)
        }
    }
}
