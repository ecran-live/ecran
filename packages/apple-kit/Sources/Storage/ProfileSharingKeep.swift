import Domain
import Foundation

/// What one profile keeps of the history it shares, on
/// this Apple TV only: **the account in the Keychain** (it is a
/// credential, as what opens the server is), and in the preferences how far
/// the service's plays were read and which finished plays are still to
/// be told.
///
/// `scope` is the profile's, as for its history: nil for the first
/// profile. Without a Keychain item (the package's tests) the account
/// lives as long as this object.
///
/// The Keychain is read once: a play asks whether its profile is signed
/// in at its every moment, and waits for nothing. So there is one of
/// these per profile for as long as the app runs (`DefaultsProfileMemory`).
public final class ProfileSharingKeep: SharingKeep, @unchecked Sendable {
    static let marksKey = "sharingMarks"
    static let untoldKey = "sharingUntold"
    /// A play that could not be told is not kept for ever.
    static let untoldLimit = 100

    private let defaults: UserDefaults
    private let item: KeychainItem?
    private let marksKey: String
    private let untoldKey: String
    private let lock = NSLock()
    /// The account as last read or written, once it was.
    private var known: SharingAccount??

    /// `service`: the app's bundle id, for the Keychain.
    public init(defaults: UserDefaults = .standard, scope: String? = nil, service: String? = nil) {
        self.defaults = defaults
        item = service.map { KeychainItem(service: $0, account: scope.map { "sharing.\($0)" } ?? "sharing") }
        marksKey = scope.map { "\(Self.marksKey).\($0)" } ?? Self.marksKey
        untoldKey = scope.map { "\(Self.untoldKey).\($0)" } ?? Self.untoldKey
    }

    public func account() -> SharingAccount? {
        lock.withLock {
            if let known { return known }
            let read = item.flatMap(Self.read)
            known = .some(read)
            return read
        }
    }

    private static func read(_ item: KeychainItem) -> SharingAccount? {
        guard let text = item.read(), let kept = try? JSONDecoder().decode(Kept.self, from: Data(text.utf8)) else { return nil }
        return SharingAccount(pass: SharingPass(access: kept.access, renewal: kept.renewal, expires: Date(timeIntervalSince1970: kept.expires)),
                              name: kept.name)
    }

    public func keep(_ account: SharingAccount?) {
        lock.withLock { known = .some(account) }
        guard let item else { return }
        let text = account.flatMap { account in
            (try? JSONEncoder().encode(Kept(access: account.pass.access, renewal: account.pass.renewal,
                                            expires: account.pass.expires.timeIntervalSince1970, name: account.name)))
                .flatMap { String(data: $0, encoding: .utf8) }
        }
        _ = item.write(text)
    }

    public func marks() -> SharingMarks {
        let kept = defaults.dictionary(forKey: marksKey) as? [String: Double] ?? [:]
        return SharingMarks(finished: kept["finished"].map(Date.init(timeIntervalSince1970:)), left: kept["left"].map(Date.init(timeIntervalSince1970:)))
    }

    public func keep(_ marks: SharingMarks) {
        var kept: [String: Double] = [:]
        kept["finished"] = marks.finished?.timeIntervalSince1970
        kept["left"] = marks.left?.timeIntervalSince1970
        defaults.set(kept, forKey: marksKey)
    }

    public func untold() -> [UntoldFinish] {
        let kept = defaults.array(forKey: untoldKey) as? [[String: Any]] ?? []
        return kept.compactMap { one in
            guard let name = one["name"] as? String, let playable = HistoryWire.playable(named: name), let at = one["at"] as? Double else { return nil }
            return UntoldFinish(playable: playable, at: Date(timeIntervalSince1970: at))
        }
    }

    public func keep(untold: [UntoldFinish]) {
        guard !untold.isEmpty else {
            defaults.removeObject(forKey: untoldKey)
            return
        }
        // The newest stay where there are too many.
        defaults.set(untold.suffix(Self.untoldLimit).map { ["name": HistoryWire.name(of: $0.playable), "at": $0.at.timeIntervalSince1970] as [String: Any] },
                     forKey: untoldKey)
    }

    public func forget() {
        keep(nil)
        defaults.removeObject(forKey: marksKey)
        defaults.removeObject(forKey: untoldKey)
    }

    private struct Kept: Codable {
        let access: String
        let renewal: String
        let expires: Double
        let name: String
    }
}
