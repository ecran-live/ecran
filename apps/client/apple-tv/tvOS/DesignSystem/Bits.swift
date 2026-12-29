import Domain
import SwiftUI

/// How much of something has played, as a thin line.
struct ProgressLine: View {
    let fraction: Double

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.3))
                Capsule().fill(Brand.accent)
                    .frame(width: max(6, geometry.size.width * min(1, max(0, fraction))))
            }
        }
        .frame(height: 6)
    }
}

/// "2024 · ★ 8.4 · Comedy, Drama" under a title's name.
struct MetaLine: View {
    let title: Title
    var runtime: String?
    @Environment(\.phrases) private var phrases

    init(title: Title, runtime: String? = nil) {
        self.title = title
        self.runtime = runtime
    }

    /// The year, the length, the rating as they are; the genres in the
    /// app's language, where it has a word for the catalogue's.
    private var parts: [String] {
        [title.year, runtime, title.rating.map { "★ \($0)" },
         title.genres.isEmpty ? nil : title.genres.prefix(3).map(phrases.browse.genre).joined(separator: ", ")].compactMap { $0 }
    }

    var body: some View {
        Text(parts.joined(separator: "  ·  "))
            .font(.system(size: 27, weight: .medium))
            .foregroundStyle(.white.opacity(0.75))
            .lineLimit(1)
    }
}
