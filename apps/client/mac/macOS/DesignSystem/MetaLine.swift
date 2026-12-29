import Domain
import Phrasebook
import SwiftUI

/// "2024  ·  1 h 52 min  ·  ★ 8.4  ·  Comedy, Drama" under a title's
/// name: the year, the length and the rating as they are; the genres
/// in the app's language, where it has a word for the catalogue's.
struct MetaLine: View {
    let title: Title
    /// How long it runs, where the page knows.
    var runtime: String?
    @Environment(\.phrases) private var phrases

    private var parts: [String] {
        [title.year, runtime, title.rating.map { "★ \($0)" },
         title.genres.isEmpty ? nil : title.genres.prefix(3).map(phrases.browse.genre).joined(separator: ", ")].compactMap { $0 }
    }

    var body: some View {
        Text(parts.joined(separator: "  ·  "))
            .font(.callout.weight(.medium))
            .foregroundStyle(.white.opacity(0.75))
            .lineLimit(1)
    }
}
