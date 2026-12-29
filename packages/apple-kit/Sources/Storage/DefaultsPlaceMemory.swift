import Domain
import Foundation

/// Where the files were read when they last played (their index, the
/// place they were left at), in the app's preferences, on this Apple TV
/// only: for the next play of a file to have those fetched before it
/// is opened (`PlaceMemory`). The newest `limit` files
/// are kept. One set for the device: it is about files, not about who
/// watches.
public final class DefaultsPlaceMemory: PlaceMemory, @unchecked Sendable {
    static let key = "filePlaces"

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

    public func places(of file: String) -> FilePlaces? {
        lock.withLock { kept[file]?.places }
    }

    public func remember(_ places: FilePlaces, of file: String) {
        lock.withLock {
            // The same again is not written again.
            if kept[file]?.places == places { return }
            kept[file] = Kept(places, at: now().timeIntervalSince1970)
            if kept.count > limit {
                let oldest = kept.sorted { $0.value.at < $1.value.at }.prefix(kept.count - limit)
                oldest.forEach { kept.removeValue(forKey: $0.key) }
            }
            defaults.set(try? JSONEncoder().encode(kept), forKey: Self.key)
        }
    }

    // How it is written. Nothing outside this file sees this shape.

    private struct Kept: Codable {
        var size: Int64
        var index: Int64?
        var leftSeconds: Double?
        var leftByte: Int64?
        var duration: Double?
        var at: Double

        init(_ places: FilePlaces, at: Double) {
            size = places.size
            index = places.index
            leftSeconds = places.left?.seconds
            leftByte = places.left?.byte
            duration = places.duration
            self.at = at
        }

        var places: FilePlaces {
            var left: FilePlaces.Place?
            if let leftSeconds, let leftByte { left = FilePlaces.Place(seconds: leftSeconds, byte: leftByte) }
            return FilePlaces(size: size, index: index, left: left, duration: duration)
        }
    }
}
