import Domain
import Foundation

/// What this device keeps of telling a server what one profile chose, in
/// the app's preferences: which server, the mark it handed over, when
/// each choice was made as this device has it and whether the server
/// heard, and up to when the tracks chosen here were told.
///
/// `scope` is the profile's, as for its choices: nil for the first
/// profile.
public final class DefaultsChoiceTelling: ChoiceTellingStore, @unchecked Sendable {
    static let key = "choiceTelling"

    private let defaults: UserDefaults
    private let key: String

    public init(defaults: UserDefaults = .standard, scope: String? = nil) {
        self.defaults = defaults
        key = scope.map { "\(Self.key).\($0)" } ?? Self.key
    }

    /// Anything else under the key is read as nothing kept.
    public func load() -> ChoiceTelling {
        guard let data = defaults.data(forKey: key), let kept = try? JSONDecoder().decode(Kept.self, from: data) else { return ChoiceTelling() }
        return ChoiceTelling(server: kept.server, mark: kept.mark, subtitles: kept.subtitles?.moment, look: kept.look?.moment, intros: kept.intros?.moment,
                             cleared: kept.cleared?.moment, tracksToldUpTo: kept.tracksToldUpTo.map(Date.init(timeIntervalSince1970:)))
    }

    public func save(_ telling: ChoiceTelling) {
        let kept = Kept(server: telling.server, mark: telling.mark, subtitles: telling.subtitles.map(Kept.Moment.init), look: telling.look.map(Kept.Moment.init),
                        intros: telling.intros.map(Kept.Moment.init), cleared: telling.cleared.map(Kept.Moment.init),
                        tracksToldUpTo: telling.tracksToldUpTo?.timeIntervalSince1970)
        defaults.set(try? JSONEncoder().encode(kept), forKey: key)
    }

    public func forget() {
        defaults.removeObject(forKey: key)
    }

    // How it is written. Nothing outside this file sees this shape.

    private struct Kept: Codable {
        struct Moment: Codable {
            var at: Double
            var told: Bool

            init(_ moment: ChoiceTelling.Moment) {
                at = moment.at.timeIntervalSince1970
                told = moment.told
            }

            var moment: ChoiceTelling.Moment { .init(at: Date(timeIntervalSince1970: at), told: told) }
        }

        var server: String?
        var mark: String?
        var subtitles: Moment?
        var look: Moment?
        var intros: Moment?
        var cleared: Moment?
        var tracksToldUpTo: Double?
    }
}
