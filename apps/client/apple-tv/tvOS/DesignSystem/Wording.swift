import Domain
import Foundation
import Phrasebook

// The app's words for the catalogue's values, in the language it speaks.
// What a season and an episode are called is the package's
// (`CatalogueWords`), since every device's pages say it.

extension TitleDetail {
    /// "1994–2004  ·  22 min  ·  ★ 8.8"
    var factsLine: String {
        [title.year, runtime, rating.map { "★ \($0)" }].compactMap { $0 }.joined(separator: "  ·  ")
    }
}
