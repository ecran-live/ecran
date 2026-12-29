import Domain
import Foundation

/// What the titles' files were found to be (their rate, their release),
/// in the app's preferences, on this Apple TV only: for the next play
/// of a title to ask the TV set ahead (`PictureMemory`). The newest
/// `limit` titles are kept. One set for the device: it is about files,
/// not about who watches.
public final class DefaultsPictureMemory: PictureMemory, @unchecked Sendable {
    static let key = "pictureMemory"

    private let defaults: UserDefaults
    private let limit: Int
    private let now: @Sendable () -> Date
    private let lock = NSLock()
    private var kept: [String: Kept]

    public init(defaults: UserDefaults = .standard, limit: Int = 300, now: @escaping @Sendable () -> Date = { Date() }) {
        self.defaults = defaults
        self.limit = limit
        self.now = now
        // Anything else under the key is read as nothing remembered.
        kept = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode([String: Kept].self, from: $0) } ?? [:]
    }

    public func picture(of titleID: String) -> RememberedPicture? {
        lock.withLock { kept[titleID].map { RememberedPicture(framesPerSecond: $0.rate, release: $0.release) } }
    }

    public func remember(_ picture: RememberedPicture, of titleID: String) {
        lock.withLock {
            // The same again is not written again: a play says it at every start.
            if let old = kept[titleID], old.rate == picture.framesPerSecond, old.release == picture.release { return }
            kept[titleID] = Kept(rate: picture.framesPerSecond, release: picture.release, at: now().timeIntervalSince1970)
            if kept.count > limit {
                let oldest = kept.sorted { $0.value.at < $1.value.at }.prefix(kept.count - limit)
                oldest.forEach { kept.removeValue(forKey: $0.key) }
            }
            defaults.set(try? JSONEncoder().encode(kept), forKey: Self.key)
        }
    }

    // How it is written. Nothing outside this file sees this shape.

    private struct Kept: Codable {
        var rate: Double
        var release: String?
        var at: Double
    }
}
