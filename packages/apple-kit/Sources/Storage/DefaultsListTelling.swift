import Domain
import Foundation

/// What this device keeps of telling a server one profile's list, in the
/// app's preferences: which server, the mark it handed over, up to when
/// this device's list was told, and which titles were taken off here that
/// the server has not heard of.
///
/// `scope` is the profile's, as for its list: nil for the first profile.
public final class DefaultsListTelling: ListTellingStore, @unchecked Sendable {
    static let key = "listTelling"
    /// What was taken off and could not be told is not kept for ever.
    static let takenOffLimit = 200

    private let defaults: UserDefaults
    private let key: String

    public init(defaults: UserDefaults = .standard, scope: String? = nil) {
        self.defaults = defaults
        key = scope.map { "\(Self.key).\($0)" } ?? Self.key
    }

    /// Anything else under the key is read as nothing kept.
    public func load() -> ListTelling {
        guard let data = defaults.data(forKey: key), let kept = try? JSONDecoder().decode(Kept.self, from: data) else { return ListTelling() }
        return ListTelling(server: kept.server, mark: kept.mark, toldUpTo: kept.toldUpTo.map(Date.init(timeIntervalSince1970:)),
                           takenOff: kept.takenOff.map { .init(titleID: $0.id, kind: $0.series ? .series : .film, at: Date(timeIntervalSince1970: $0.at)) })
    }

    public func save(_ telling: ListTelling) {
        let takenOff = telling.takenOff.suffix(Self.takenOffLimit).map { Kept.TakenOff(id: $0.titleID, series: $0.kind == .series, at: $0.at.timeIntervalSince1970) }
        let kept = Kept(server: telling.server, mark: telling.mark, toldUpTo: telling.toldUpTo?.timeIntervalSince1970, takenOff: takenOff)
        defaults.set(try? JSONEncoder().encode(kept), forKey: key)
    }

    public func forget() {
        defaults.removeObject(forKey: key)
    }

    // How it is written. Nothing outside this file sees this shape.

    private struct Kept: Codable {
        struct TakenOff: Codable {
            var id: String
            var series: Bool
            var at: Double
        }

        var server: String?
        var mark: String?
        var toldUpTo: Double?
        var takenOff: [TakenOff]
    }
}
