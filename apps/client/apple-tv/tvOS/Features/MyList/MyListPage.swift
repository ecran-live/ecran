import Domain
import Presentation
import SwiftUI

/// Everything on "My List", as a wall of posters: a press opens one,
/// holding it offers to take it off. The top of the page names the one
/// under the focus; over the posters, a line of choices orders them and
/// shows one kind at a time. The page opens on its first poster.
struct MyListPage: View {
    @Environment(\.phrases) private var phrases
    @Environment(Dependencies.self) private var dependencies
    @State private var model: MyListModel
    @Environment(\.openRoute) private var openRoute
    /// Which poster has the focus, by its title; nil while a menu or a
    /// page has it.
    @FocusState private var focused: String?
    @State private var last: String?

    init(model: MyListModel) {
        _model = State(initialValue: model)
    }

    private static let columns = Array(repeating: GridItem(.fixed(Layout.poster.width), spacing: 30), count: 7)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.horizontal, Layout.gutter)
                .padding(.top, 60)
                .padding(.bottom, 16)
            if model.offersOrder {
                choices
                    .padding(.horizontal, Layout.gutter - 26)
                    .padding(.bottom, 4)
            }
            if model.titles.isEmpty {
                StatusNote(kind: .message, headline: phrases.myList.nothingOnTheList, detail: phrases.myList.howToAdd)
            } else {
                ScrollView(.vertical) {
                    LazyVGrid(columns: Self.columns, alignment: .leading, spacing: 34) {
                        ForEach(model.shown) { title in
                            Button { openRoute(.title(title)) } label: {
                                RemoteImage(url: title.poster, symbol: title.kind == .series ? "tv" : "film")
                                    .frame(width: Layout.poster.width, height: Layout.poster.height)
                                    .overlay(alignment: .topLeading) {
                                        if dependencies.hasNewEpisode(title) { NewEpisodeTag() }
                                    }
                            }
                            .buttonStyle(CardButtonStyle())
                            .focused($focused, equals: title.id)
                            .accessibilityValue(dependencies.hasNewEpisode(title) ? phrases.browse.newEpisode : "")
                            .contextMenu {
                                Button(phrases.myList.removeFromMyList, role: .destructive) { model.remove(title) }
                            }
                            .accessibilityLabel([title.name, title.year].compactMap { $0 }.joined(separator: ", "))
                        }
                    }
                    // Room for the focused poster to grow without being cut.
                    .padding(.horizontal, Layout.gutter)
                    .padding(.top, 26)
                    .padding(.bottom, 80)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Brand.ground.ignoresSafeArea())
        .ignoresSafeArea()
        // On the first poster, not on the choices over it.
        .defaultFocus($focused, model.shown.first?.id)
        .onAppear { model.refresh() }
        // Another device of the same people may have changed the list:
        // the server is asked when the page shows, and the page read
        // again once it is in.
        .task {
            if await dependencies.lookAtTheListAndTheChoices(anyway: true) { model.refresh() }
        }
        .onChange(of: focused) { _, now in
            if let now { last = now }
        }
        // A poster that left (taken off by its menu, or on its own
        // page) cannot get the focus back: its heir takes it.
        .onChange(of: model.shown.map(\.id)) { before, _ in
            guard let last, let heir = model.heir(of: last, leaving: before) else { return }
            Task { @MainActor in
                for _ in 0..<8 where focused == nil {
                    focused = heir
                    try? await Task.sleep(for: .milliseconds(200))
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    /// What is read aloud of a choice: its words, and that it is on.
    private func chosen(_ label: String, _ isOn: Bool) -> String {
        isOn ? phrases.common.chosen(label) : label
    }

    /// How the posters are ordered and which kind is shown: one press
    /// each. The kinds only where the list has both.
    private var choices: some View {
        HStack(spacing: 6) {
            ForEach(MyListModel.Order.allCases, id: \.self) { order in
                Button(order.label(in: phrases.myList)) { model.show(in: order) }
                    .buttonStyle(ChipButtonStyle(isSelected: model.order == order))
                    .accessibilityLabel(chosen(phrases.myList.order(order.label(in: phrases.myList)), model.order == order))
            }
            if !model.offeredKinds.isEmpty {
                Rectangle().fill(.white.opacity(0.2)).frame(width: 2, height: 30).padding(.horizontal, 18)
                ForEach(model.offeredKinds, id: \.self) { kinds in
                    Button(kinds.label(in: phrases.myList)) { model.show(kinds) }
                        .buttonStyle(ChipButtonStyle(isSelected: model.kinds == kinds))
                        .accessibilityLabel(chosen(phrases.myList.show(kinds.label(in: phrases.myList)), model.kinds == kinds))
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 10)
        .focusSection()
    }

    /// Whose list, how much is on it, and which title the focus is on.
    private var header: some View {
        HStack(alignment: .lastTextBaseline, spacing: 24) {
            Text(model.heading)
                .font(.system(size: 58, weight: .heavy))
                .accessibilityIdentifier("mylist.heading")
            Text(model.summary)
                .font(.system(size: 27, weight: .medium))
                .foregroundStyle(.white.opacity(0.6))
            Spacer(minLength: 20)
            if let title = model.shown.first(where: { $0.id == (focused ?? last) }) {
                Text([title.name, title.year].compactMap { $0 }.joined(separator: "  ·  "))
                    .font(.system(size: 31, weight: .semibold))
                    .lineLimit(1)
            }
        }
    }
}
