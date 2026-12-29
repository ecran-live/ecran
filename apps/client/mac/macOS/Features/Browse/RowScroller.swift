import SwiftUI

/// A row of cards under its heading, moving sideways: under two fingers
/// or a wheel, and by an arrow at each end that has further to go, which
/// show while the pointer is over the row.
struct RowScroller<Cards: View>: View {
    let heading: String
    @ViewBuilder var cards: () -> Cards

    @State private var position = ScrollPosition(edge: .leading)
    @State private var reach = Reach()
    @State private var hasThePointer = false

    /// Where the row stands, and how far it can go.
    private struct Reach: Equatable {
        var at: CGFloat = 0
        var furthest: CGFloat = 0
        var page: CGFloat = 0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(heading)
                .font(.headline)
                .padding(.leading, Layout.gutter)
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: Layout.between, content: cards)
                    // Room for a card to rise under the pointer without being cut.
                    .padding(.vertical, 10)
                    .padding(.horizontal, Layout.gutter)
            }
            .scrollIndicators(.hidden)
            .scrollPosition($position)
            .onScrollGeometryChange(for: Reach.self) { geometry in
                Reach(at: geometry.contentOffset.x, furthest: max(0, geometry.contentSize.width - geometry.containerSize.width),
                      page: geometry.containerSize.width)
            } action: { _, now in
                reach = now
            }
            .overlay(alignment: .leading) {
                if hasThePointer, reach.at > 1 { arrow("chevron.left", by: -1) }
            }
            .overlay(alignment: .trailing) {
                if hasThePointer, reach.at < reach.furthest - 1 { arrow("chevron.right", by: 1) }
            }
        }
        .onHover { hasThePointer = $0 }
    }

    /// Most of a windowful that way, and no further than the row's end.
    private func arrow(_ symbol: String, by way: CGFloat) -> some View {
        Button {
            let there = min(max(0, reach.at + way * reach.page * 0.8), reach.furthest)
            withAnimation(.easeInOut(duration: 0.3)) { position.scrollTo(x: there) }
        } label: {
            Image(systemName: symbol)
                .font(.title3.weight(.semibold))
                .frame(width: 34, height: 34)
                .background(.black.opacity(0.6), in: Circle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 6)
        .transition(.opacity)
    }
}
