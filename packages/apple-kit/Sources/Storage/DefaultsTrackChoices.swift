import Domain
import Foundation

/// Which sound and which subtitles were chosen, per film or series, in
/// the app's preferences, on this Apple TV only. The newest `limit`
/// titles are kept. `scope` keeps one set apart from another (one per
/// profile); nil is the set the app kept before there were profiles.
public final class DefaultsTrackChoices: TrackChoices, @unchecked Sendable {
    static let key = "trackChoices"

    private let defaults: UserDefaults
    private let key: String
    private let limit: Int
    private let now: @Sendable () -> Date
    private let lock = NSLock()
    private var chosen: [String: Kept]

    public init(defaults: UserDefaults = .standard, scope: String? = nil, limit: Int = 300,
                now: @escaping @Sendable () -> Date = { Date() }) {
        self.defaults = defaults
        self.limit = limit
        self.now = now
        let key = scope.map { "\(Self.key).\($0)" } ?? Self.key
        self.key = key
        // Anything else under the key is read as nothing chosen.
        chosen = defaults.data(forKey: key).flatMap { try? JSONDecoder().decode([String: Kept].self, from: $0) } ?? [:]
    }

    public func choice(for titleID: String) -> TrackChoice? {
        lock.withLock { chosen[titleID]?.choice }
    }

    public func keep(_ choice: TrackChoice, for titleID: String) {
        lock.withLock {
            chosen[titleID] = Kept(choice, at: now())
            write()
        }
    }

    public func forgetAll() {
        lock.withLock {
            chosen = [:]
            defaults.removeObject(forKey: key)
        }
    }

    public func kept() -> [KeptTrackChoice] {
        lock.withLock {
            chosen.map { KeptTrackChoice(titleID: $0.key, choice: $0.value.choice, at: Date(timeIntervalSince1970: $0.value.at)) }
        }
    }

    public func take(_ taken: KeptTrackChoice) {
        lock.withLock {
            if let here = chosen[taken.titleID], here.at >= taken.at.timeIntervalSince1970 { return }
            chosen[taken.titleID] = Kept(taken.choice, at: taken.at)
            write()
        }
    }

    public func forget(upTo moment: Date) {
        lock.withLock {
            let before = chosen.count
            chosen = chosen.filter { $0.value.at > moment.timeIntervalSince1970 }
            if chosen.count != before { write() }
        }
    }

    /// Writes the newest `limit`. Whoever calls it holds the lock.
    private func write() {
        if chosen.count > limit {
            let oldest = chosen.sorted { $0.value.at < $1.value.at }.prefix(chosen.count - limit)
            oldest.forEach { chosen.removeValue(forKey: $0.key) }
        }
        if chosen.isEmpty {
            defaults.removeObject(forKey: key)
        } else {
            defaults.set(try? JSONEncoder().encode(chosen), forKey: key)
        }
    }

    // How it is written. Nothing outside this file sees these shapes.

    private struct Kept: Codable {
        var audio: Wish?
        /// Subtitles were chosen away.
        var subtitlesOff: Bool?
        var subtitles: Wish?
        var at: Double

        init(_ choice: TrackChoice, at: Date) {
            audio = choice.audio.map(Wish.init)
            switch choice.subtitles {
            case .off: subtitlesOff = true
            case .track(let wish): subtitles = Wish(wish)
            case nil: break
            }
            self.at = at.timeIntervalSince1970
        }

        var choice: TrackChoice {
            let read: SubtitleWish? = subtitlesOff == true ? .off : subtitles.map { .track($0.wish) }
            return TrackChoice(audio: audio?.wish, subtitles: read)
        }
    }

    private struct Wish: Codable {
        var language: String?
        var name: String?
        var channels: Int?
        var forced: Bool?
        var hardOfHearing: Bool?

        init(_ wish: TrackWish) {
            language = wish.language
            name = wish.name
            channels = wish.channels
            forced = wish.isForced ? true : nil
            hardOfHearing = wish.isForHardOfHearing ? true : nil
        }

        var wish: TrackWish {
            TrackWish(language: language, name: name, channels: channels, isForced: forced ?? false,
                      isForHardOfHearing: hardOfHearing ?? false)
        }
    }
}
