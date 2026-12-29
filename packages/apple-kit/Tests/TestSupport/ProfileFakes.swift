import Domain
import Foundation

/// A server that keeps profiles, in memory: at most six, no two of one
/// name, and reachable or not as a test says.
public final class MemoryProfileKeeping: ProfileKeeping, @unchecked Sendable {
    public let server: String
    private let lock = NSLock()
    private var kept: [Profile]
    private var down = false
    private var calls: [String] = []
    private var hook: (@Sendable () async -> Void)?
    private let guests: Bool

    public init(server: String = "a-server", _ profiles: [Profile] = [], ofAGuest: Bool = false) {
        self.server = server
        kept = profiles
        guests = ofAGuest
    }

    public func ofAGuest() async throws -> Bool {
        try note("whose")
        return guests
    }

    /// What the server has now.
    public var has: [Profile] { lock.withLock { kept } }
    /// What it was asked, in order: `list`, `keep <id>`, `remove <id>`.
    public var asked: [String] { lock.withLock { calls } }

    /// Reachable or not, from now on.
    public func reachable(_ reachable: Bool) { lock.withLock { down = !reachable } }
    /// As if another device did it: no call is noted.
    public func elsewhere(_ change: (inout [Profile]) -> Void) { lock.withLock { change(&kept) } }
    /// Run once, while the next list is asked for.
    public func whileAsked(_ run: @escaping @Sendable () async -> Void) { lock.withLock { hook = run } }

    private func note(_ call: String) throws {
        try lock.withLock {
            calls.append(call)
            if down { throw Failure("The server cannot be reached.", .unreachable("down"), from: .server) }
        }
    }

    public func profiles() async throws -> [Profile] {
        try note("list")
        let run = lock.withLock { () -> (@Sendable () async -> Void)? in
            defer { hook = nil }
            return hook
        }
        await run?()
        return lock.withLock { kept }
    }

    public func keep(_ profile: Profile) async throws {
        try note("keep \(profile.id)")
        try lock.withLock {
            if kept.contains(where: { $0.id != profile.id && $0.name.lowercased() == profile.name.lowercased() }) { throw ProfileRefusal.taken }
            if let at = kept.firstIndex(where: { $0.id == profile.id }) {
                kept[at] = profile
            } else {
                guard kept.count < 6 else { throw ProfileRefusal.full }
                kept.append(profile)
            }
        }
    }

    public func remove(_ id: String) async throws {
        try note("remove \(id)")
        lock.withLock { kept.removeAll { $0.id == id } }
    }
}

public final class MemoryProfileTelling: ProfileTellingStore, @unchecked Sendable {
    private let lock = NSLock()
    private var kept: ProfileTelling

    public init(_ telling: ProfileTelling = ProfileTelling()) {
        kept = telling
    }

    public func load() -> ProfileTelling { lock.withLock { kept } }
    public func save(_ telling: ProfileTelling) { lock.withLock { kept = telling } }
}
