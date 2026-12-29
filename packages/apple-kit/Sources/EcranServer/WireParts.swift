import Domain
import Foundation

// One version, by its reference: where its parts are, and the word that it
// began to play.

/// `reference`: the version as the server handed it over, and nothing of
/// which title it is.
struct ReferenceSent: Encodable, Equatable {
    let play: String
}

/// `skip`.
struct SkipAnswer: Decodable {
    enum Kind: String, Decodable { case intro, recap, credits }

    struct Part: Decodable {
        enum Over: String, Decodable { case black, scene }
        let kind: Kind
        let start: Double
        /// Nil for credits that go on to the file's end.
        let end: Double?
        /// The times are this very file's.
        let own: Bool
        let agreed: Int?
        let over: Over?

        enum CodingKeys: CodingKey { case kind, start, end, own, agreed, over }

        init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            kind = try container.decode(Kind.self, forKey: .kind)
            start = try container.decode(Double.self, forKey: .start)
            end = try container.decodeIfPresent(Double.self, forKey: .end)
            own = try container.decode(Bool.self, forKey: .own)
            agreed = try container.decodeIfPresent(Int.self, forKey: .agreed)
            over = try container.decodeIfPresent(Over.self, forKey: .over)
            let aDay = 0.0...86400.0
            guard aDay.contains(start), end.map(aDay.contains) ?? (kind == .credits), agreed.map({ (0...1000).contains($0) }) ?? true,
                  kind == .credits || !container.contains(.over) else {
                throw DecodingError.dataCorrupted(.init(codingPath: container.codingPath, debugDescription: "a part that is not as the contract says"))
            }
        }
    }

    let parts: [Part]
    let pending: [Kind]

    enum CodingKeys: CodingKey { case parts, pending }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        parts = try container.decode([Part].self, forKey: .parts)
        pending = try container.decode([Kind].self, forKey: .pending)
        guard parts.count <= 3, pending.count <= 3 else {
            throw DecodingError.dataCorrupted(.init(codingPath: container.codingPath, debugDescription: "more parts than there are kinds"))
        }
    }

    /// In the app's words. Times of this very file are as sure as a
    /// server's are; others are the episode's, from elsewhere, where
    /// another cut may be off: for an intro and a recap the last resort,
    /// and only ever a button. **Credits that are not this file's own are
    /// left out**: where the credits begin is where an episode counts as
    /// watched. An intro that ends before it begins is none.
    var times: SkipTimes {
        func part(_ kind: Kind) -> SkipTimes.Part? {
            parts.first { $0.kind == kind }.flatMap { part in
                part.end.flatMap { end in
                    end > part.start ? SkipTimes.Part(start: part.start, end: end, by: part.own ? .sound : .crowd, agreed: part.own ? part.agreed ?? 0 : 0) : nil
                }
            }
        }
        let credits = parts.first { $0.kind == .credits && $0.own }.map {
            SkipTimes.Credits(start: $0.start, by: $0.over == .black ? .black : $0.over == .scene ? .cut : .unsaid)
        }
        return SkipTimes(intro: part(.intro), recap: part(.recap), settled: !pending.contains(.intro) && !pending.contains(.recap),
                         credits: credits, creditsSettled: !pending.contains(.credits))
    }
}
