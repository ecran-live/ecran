import Domain
import Foundation

// How the watch history is written into the preferences. Nothing outside
// this target sees these shapes. A title is written as `TitleWire`.

enum HistoryWire {
    static func data(of entries: [WatchEntry]) -> Data {
        (try? JSONEncoder().encode(entries.map(Entry.init))) ?? Data()
    }

    /// Entries that do not decode are dropped; anything else under the
    /// key is read as no history.
    static func entries(from data: Data?) -> [WatchEntry] {
        guard let data, let stored = try? JSONDecoder().decode([Lenient].self, from: data) else { return [] }
        return stored.compactMap { $0.entry?.entry }
    }

    /// "tt8946378", "tt0108778:10:1": the ids the server is asked with.
    static func name(of playable: Playable) -> String {
        switch playable {
        case .film(let titleID): return titleID
        case .episode(let seriesID, let season, let number): return "\(seriesID):\(season):\(number)"
        }
    }

    /// The other way; nil for anything that is not such a name.
    static func playable(named name: String) -> Playable? {
        let parts = name.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
        switch parts.count {
        case 1 where !parts[0].isEmpty:
            return .film(titleID: parts[0])
        case 3:
            guard !parts[0].isEmpty, let season = Int(parts[1]), let number = Int(parts[2]) else { return nil }
            return .episode(seriesID: parts[0], season: season, number: number)
        default:
            return nil
        }
    }

    private struct Lenient: Decodable {
        let entry: Entry?
        init(from decoder: Decoder) throws { entry = try? Entry(from: decoder) }
    }

    struct Entry: Codable {
        var id: String
        var season: Int?
        var number: Int?
        var title: TitleWire?
        var episodeName: String?
        var still: URL?
        var position: Double
        var duration: Double
        var watched: Bool
        var at: Double
        var release: String?

        init(_ entry: WatchEntry) {
            switch entry.playable {
            case .film(let titleID):
                id = titleID
            case .episode(let seriesID, let season, let number):
                id = seriesID
                self.season = season
                self.number = number
            }
            title = entry.title.map(TitleWire.init)
            episodeName = entry.episode?.name
            still = entry.episode?.still
            position = entry.position
            duration = entry.duration
            watched = entry.watched
            at = entry.at.timeIntervalSince1970
            release = entry.release
        }

        var entry: WatchEntry {
            let playable: Playable
            var episode: Episode?
            if let season, let number {
                playable = .episode(seriesID: id, season: season, number: number)
                episode = Episode(seriesID: id, season: season, number: number, name: episodeName, still: still)
            } else {
                playable = .film(titleID: id)
            }
            return WatchEntry(playable: playable, title: title?.title, episode: title == nil ? nil : episode,
                              position: position, duration: duration, watched: watched,
                              at: Date(timeIntervalSince1970: at), release: release)
        }
    }
}
