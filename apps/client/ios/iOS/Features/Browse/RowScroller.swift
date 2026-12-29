import SwiftUI

/// A row of cards under its heading, moving sideways under a finger.
struct RowScroller<Cards: View>: View {
    @Environment(\.layout) private var layout
    let heading: String
    @ViewBuilder var cards: () -> Cards

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(heading)
                .font(.headline)
                .padding(.leading, layout.gutter)
                .accessibilityAddTraits(.isHeader)
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: layout.between, content: cards)
                    .padding(.horizontal, layout.gutter)
            }
            .scrollIndicators(.hidden)
        }
    }
}
