import Domain
import Phrasebook
import Presentation
import SwiftUI

/// Everything on "My List", as a wall of posters, as many across as the
/// window has room for: a click opens one, a right-click offers to play
/// it, to list its versions and to take it off. Over the posters, the
/// order they stand in and which kind is shown, each to choose; the page
/// opens the way it was left.
struct MyListPage: View {
    @Environment(\.phrases) private var phrases
    @Environment(\.isUnderAPlay) private var isUnderAPlay
    @Environment(Dependencies.self) private var dependencies
    @State private var model: MyListModel

    init(model: MyListModel) {
        _model = State(initialValue: model)
    }

    private static let columns = [GridItem(.adaptive(minimum: Layout.poster.width, maximum: Layout.poster.width),
                                           spacing: Layout.between, alignment: .top)]

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 14) {
                header
                if model.offersOrder { choices }
                if model.titles.isEmpty {
                    ProblemNote(headline: phrases.myList.nothingOnTheList, detail: phrases.myList.howToAdd)
                } else {
                    LazyVGrid(columns: Self.columns, alignment: .leading, spacing: 18) {
                        ForEach(model.shown) { title in
                            // Its name on the card where the catalogue has no picture of it.
                            PosterTile(title: title, isNamed: true, isListed: true, toggleListed: { model.remove(title) })
                        }
                    }
                    // Room for a poster to rise under the pointer.
                    .padding(.top, 6)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Layout.gutter)
            .padding(.top, 18)
            .padding(.bottom, 30)
        }
        .background(Brand.ground)
        // At every return to the page: a title's page may have changed the list.
        .onAppear { model.refresh() }
        // And another device of the same people may have: the server is
        // asked when the page shows, and the page read again once it is in.
        .task {
            if await dependencies.lookAtTheListAndTheChoices(anyway: true) { model.refresh() }
        }
        .onChange(of: isUnderAPlay) { _, under in
            if !under { model.refresh() }
        }
    }

    /// Whose list, and how much is on it.
    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Text(model.heading)
                .font(.title.weight(.bold))
                .accessibilityIdentifier("mylist.heading")
            Text(model.summary)
                .font(.callout)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("mylist.summary")
        }
    }

    /// How the posters are ordered and which kind is shown. The kinds
    /// only where the list has both.
    private var choices: some View {
        HStack(spacing: 16) {
            Picker(phrases.myList.order(model.order.label(in: phrases.myList)),
                   selection: Binding(get: { model.order }, set: { model.show(in: $0) })) {
                ForEach(MyListModel.Order.allCases, id: \.self) { order in
                    Text(order.label(in: phrases.myList)).tag(order)
                }
            }
            .accessibilityIdentifier("mylist.order")
            if !model.offeredKinds.isEmpty {
                Picker(phrases.myList.show(model.kinds.label(in: phrases.myList)),
                       selection: Binding(get: { model.kinds }, set: { model.show($0) })) {
                    ForEach(model.offeredKinds, id: \.self) { kinds in
                        Text(kinds.label(in: phrases.myList)).tag(kinds)
                    }
                }
                .accessibilityIdentifier("mylist.kinds")
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .fixedSize()
    }
}
