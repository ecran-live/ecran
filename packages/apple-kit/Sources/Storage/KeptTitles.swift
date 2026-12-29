import Domain
import Foundation

/// A list of titles under one key of the app's preferences: the titles
/// themselves, as JSON, the first one first. What the waiting list's
/// two halves are each kept as. Not safe by itself: whoever holds one
/// reads and writes it under a lock of their own.
///
/// It is read every time: two of these over the same key (a title's
/// page, the home page) cannot drift apart. A title that does not
/// decode is dropped; anything else under the key is read as an empty
/// list.
struct KeptTitles {
    let defaults: UserDefaults
    let key: String

    private struct Lenient: Decodable {
        let title: TitleWire?
        init(from decoder: Decoder) throws { title = try? TitleWire(from: decoder) }
    }

    func read() -> [Title] {
        guard let data = defaults.data(forKey: key), let kept = try? JSONDecoder().decode([Lenient].self, from: data) else { return [] }
        return kept.compactMap { $0.title?.title }
    }

    func write(_ titles: [Title]) {
        if titles.isEmpty {
            defaults.removeObject(forKey: key)
        } else {
            defaults.set(try? JSONEncoder().encode(titles.map(TitleWire.init)), forKey: key)
        }
    }

    func forget() {
        defaults.removeObject(forKey: key)
    }
}
