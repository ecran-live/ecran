import Foundation

/// How much of the device's storage a play may use: what is
/// free on the volume that holds the app's `Caches`, less a floor of
/// 10 GB. The current file alone is held against it; a file that does not fit is kept a part at a time.
public struct DiskBudget: Equatable, Sendable {
    public static let floorBytes: Int64 = 10_000_000_000

    public let free: Int64
    public let total: Int64

    public init(free: Int64, total: Int64) {
        self.free = free
        self.total = total
    }

    public var budget: Int64 { free - Self.floorBytes }

    public func holds(_ fileBytes: Int64) -> Bool { fileBytes <= budget }

    /// How much of a file too large for the budget is kept at a time: the
    /// budget, or, where little is free, half of that, up to a gigabyte.
    /// Nil where that is too little to play from.
    public var window: Int64? {
        let bytes = max(budget, min(1_000_000_000, free / 2))
        return bytes >= 256_000_000 ? bytes : nil
    }

    /// Nil when the volume cannot be read.
    public static func read() -> DiskBudget? {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        guard let values = try? caches.resourceValues(forKeys: [.volumeAvailableCapacityKey, .volumeTotalCapacityKey]),
              let free = values.volumeAvailableCapacity, let total = values.volumeTotalCapacity else { return nil }
        return DiskBudget(free: Int64(free), total: Int64(total))
    }
}
