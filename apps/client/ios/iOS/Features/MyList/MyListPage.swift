import Domain
import Phrasebook
import Presentation
import SwiftUI

/// Everything on "My List", as a wall of posters, as many across as the
/// page has room for and three on an iPhone held upright: a tap opens
/// one; a hold offers to play it, to list its versions and to take it
/// off, each of which its title's page has as a button. Over the
/// posters, the order they stand in and which kind is shown, each to
/// choose; the page opens the way it was left on this device.
struct MyListPage: View {
    @Environment(\.phrases) private var phrases
    @Environment(\.layout) private var layout
    @Environment(\.isUnderAPlay) private var isUnderAPlay
    @Environment(Dependencies.self) private var dependencies
    @State private var model: MyListModel

    init(model: MyListModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        GeometryReader { place in
            let wall = layout.wall(in: place.size.width)
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    if model.offersOrder { choices }
                    if model.titles.isEmpty {
                        ProblemNote(headline: phrases.myList.nothingOnTheList, detail: phrases.myList.howToAdd)
                    } else {
                        LazyVGrid(columns: Array(repeating: GridItem(.fixed(wall.layout.poster.width), spacing: layout.between, alignment: .top),
                                                 count: wall.across),
                                  alignment: .leading, spacing: 14) {
                            ForEach(model.shown) { title in
                                // Its name on the card where the catalogue has no picture of it.
                                PosterTile(title: title, isNamed: true, isListed: true, toggleListed: { model.remove(title) })
                            }
                        }
                        .environment(\.layout, wall.layout)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, layout.gutter)
                .padding(.top, 14)
                .padding(.bottom, 30)
            }
        }
        .background(Brand.ground.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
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
        VStack(alignment: .leading, spacing: 3) {
            Text(model.heading)
                .font(.largeTitle.weight(.bold))
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("mylist.heading")
            Text(model.summary)
                .font(.callout)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("mylist.summary")
        }
    }

    /// How the posters are ordered and which kind is shown: under one
    /// another where the page is narrow, side by side where it is not.
    /// The kinds only where the list has both.
    @ViewBuilder
    private var choices: some View {
        if layout.isBroad {
            HStack(spacing: 16) {
                order.fixedSize()
                kinds.fixedSize()
            }
        } else {
            VStack(spacing: 8) {
                order
                kinds
            }
        }
    }

    private var order: some View {
        Picker(phrases.myList.order(model.order.label(in: phrases.myList)),
               selection: Binding(get: { model.order }, set: { model.show(in: $0) })) {
            ForEach(MyListModel.Order.allCases, id: \.self) { order in
                Text(order.label(in: phrases.myList)).tag(order)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .accessibilityIdentifier("mylist.order")
    }

    @ViewBuilder
    private var kinds: some View {
        if !model.offeredKinds.isEmpty {
            Picker(phrases.myList.show(model.kinds.label(in: phrases.myList)),
                   selection: Binding(get: { model.kinds }, set: { model.show($0) })) {
                ForEach(model.offeredKinds, id: \.self) { kinds in
                    Text(kinds.label(in: phrases.myList)).tag(kinds)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .accessibilityIdentifier("mylist.kinds")
        }
    }
}
