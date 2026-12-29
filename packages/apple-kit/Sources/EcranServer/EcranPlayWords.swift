import Domain
import Foundation

/// The contract's word on a play that cannot begin or go on
/// (docs/spec/play.md, "A failure"). It is read with its status, never
/// alone: a page in between that answers for the server says nothing of
/// the file.
enum EcranPlayWords {
    static func word(status: Int, body: Data) -> PlayWord? {
        guard let said = (try? JSONDecoder().decode(FailureWord.self, from: body))?.word else { return nil }
        // A guest's last day is over, and with it every address they had:
        // asked what there is to play, the server says which it is.
        if said == "guest-over", status == 403 { return .ended }
        guard let word = PlayWord(rawValue: said) else { return nil }
        switch (word, status) {
        case (.refused, 400), (.refused, 403), (.ended, 410), (.busy, 429), (.notYet, 503), (.unavailable, 503): return word
        default: return nil
        }
    }
}
