import Domain
import Foundation

/// What this device keeps of telling a server where one profile's films
/// and episodes stand, in the app's preferences: which server, the mark
/// it handed over, up to when this device's history was told, and what
/// was taken out here that the server has not heard of.
///
/// `scope` is the profile's, as for its history: nil for the first
/// profile.
public final class DefaultsStandingTelling: StandingTellingStore, @unchecked Sendable {
    static let key = "standingTelling"
    /// What was taken out and could not be told is not kept for ever.
    static let forgottenLimit = 200
    /// Nor what was played and could not be told: a device's history has
    /// so many entries.
    static let playedLimit = 200

    private let defaults: UserDefaults
    private let key: String

    public init(defaults: UserDefaults = .standard, scope: String? = nil) {
        self.defaults = defaults
        key = scope.map { "\(Self.key).\($0)" } ?? Self.key
    }

    /// Anything else under the key is read as nothing kept.
    public func load() -> StandingTelling {
        guard let data = defaults.data(forKey: key), let kept = try? JSONDecoder().decode(Kept.self, from: data) else { return StandingTelling() }
        return StandingTelling(server: kept.server, mark: kept.mark, toldUpTo: kept.toldUpTo.map(Date.init(timeIntervalSince1970:)),
                               forgotten: kept.forgotten.compactMap { one in
                                   HistoryWire.playable(named: one.name).map { .init(playable: $0, at: Date(timeIntervalSince1970: one.at)) }
                               },
                               played: (kept.played ?? []).reduce(into: [:]) { all, one in
                                   if let playable = HistoryWire.playable(named: one.name) { all[playable] = Date(timeIntervalSince1970: one.at) }
                               })
    }

    public func save(_ telling: StandingTelling) {
        let forgotten = telling.forgotten.suffix(Self.forgottenLimit).map { Kept.Forgotten(name: HistoryWire.name(of: $0.playable), at: $0.at.timeIntervalSince1970) }
        // The newest, where there are more than are kept.
        let played = telling.played.sorted { $0.value < $1.value }.suffix(Self.playedLimit)
            .map { Kept.Forgotten(name: HistoryWire.name(of: $0.key), at: $0.value.timeIntervalSince1970) }
        let kept = Kept(server: telling.server, mark: telling.mark, toldUpTo: telling.toldUpTo?.timeIntervalSince1970, forgotten: forgotten,
                        played: played.isEmpty ? nil : played)
        defaults.set(try? JSONEncoder().encode(kept), forKey: key)
    }

    public func forget() {
        defaults.removeObject(forKey: key)
    }

    // How it is written. Nothing outside this file sees this shape.

    private struct Kept: Codable {
        struct Forgotten: Codable {
            var name: String
            var at: Double
        }

        var server: String?
        var mark: String?
        var toldUpTo: Double?
        var forgotten: [Forgotten]
        /// A film or an episode and a moment, as `forgotten` has them;
        /// absent in what was kept before there was any.
        var played: [Forgotten]?
    }
}
