import Presentation
import SwiftUI

/// A film's facts, each under its heading, three across, at the end of
/// its page. The block takes the focus as one: it has nothing to press,
/// and down from the row over it brings it onto the screen whole (the
/// page's rows move under its top, and what the focus
/// cannot reach would stay under the screen's foot).
struct TitleFactsGrid: View {
    let facts: [TitleFact]
    /// The block took the focus.
    var onFocus: () -> Void = {}
    @FocusState private var hasFocus: Bool

    /// The room between the block's edge and its words: the block's
    /// ground under the focus.
    static let inset: CGFloat = 24

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(520), spacing: 50, alignment: .topLeading), count: 3),
                  alignment: .leading, spacing: 34) {
            ForEach(facts) { fact in
                VStack(alignment: .leading, spacing: 8) {
                    Text(fact.label.uppercased())
                        .font(.system(size: 20, weight: .semibold))
                        .kerning(1.2)
                        .foregroundStyle(.white.opacity(0.5))
                    Text(fact.text)
                        .font(.system(size: 26))
                        .foregroundStyle(.white.opacity(0.9))
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(fact.label): \(fact.text)")
            }
        }
        .padding(Self.inset)
        .background(.white.opacity(hasFocus ? 0.1 : 0), in: RoundedRectangle(cornerRadius: 18))
        .animation(.easeOut(duration: 0.18), value: hasFocus)
        .focusable()
        .focused($hasFocus)
        .onChange(of: hasFocus) { _, focused in
            if focused { onFocus() }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("title.facts")
    }
}
