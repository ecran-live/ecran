import Presentation
import SwiftUI

/// A film's facts, each under its heading, at the end of its page: as
/// many across as the page has room for.
struct TitleFactsGrid: View {
    @Environment(\.layout) private var layout
    let facts: [TitleFact]

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: layout.isBroad ? 240 : 150), spacing: 22, alignment: .topLeading)],
                  alignment: .leading, spacing: 16) {
            ForEach(facts) { fact in
                VStack(alignment: .leading, spacing: 4) {
                    Text(fact.label.uppercased())
                        .font(.caption2.weight(.semibold))
                        .kerning(0.8)
                        .foregroundStyle(.white.opacity(0.5))
                    Text(fact.text)
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.9))
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(fact.label): \(fact.text)")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("title.facts")
    }
}
