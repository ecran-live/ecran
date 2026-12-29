import Phrasebook
import Presentation
import SwiftUI

/// The search's field, at the side bar's head: typed into from the
/// Mac's keyboard, with the series and films that fit shown beside the
/// side bar while the letters are typed. A click in it, the menu bar's
/// "Search" and a first letter each open the search's page; Esc, or the
/// cross at its end, empties it.
struct SearchField: View {
    @Environment(\.phrases) private var phrases
    let model: SearchModel
    /// The menu bar asked for the search: the field takes the keys.
    @Binding var isAskedFor: Bool
    /// The search is wanted: its page takes the library's place.
    let began: () -> Void
    /// What the field holds; the model's `query` is the truth.
    @State private var typed = ""
    @FocusState private var hasTheKeys: Bool

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: AppSection.search.symbol)
                .foregroundStyle(.secondary)
            TextField(phrases.sections.search, text: $typed)
                .textFieldStyle(.plain)
                .focused($hasTheKeys)
                .onExitCommand { typed = "" }
                .accessibilityIdentifier("search.field")
            if !typed.isEmpty {
                Button { typed = "" } label: { Image(systemName: "xmark.circle.fill") }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("search.clear")
                    .accessibilityLabel(phrases.search.clear)
            }
        }
        .font(.callout)
        .padding(.horizontal, 8)
        .frame(height: 28)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 7))
        // A click anywhere on it, also where the field already has the
        // keys: the window gives them to its first field as it opens,
        // and that alone opens nothing.
        .simultaneousGesture(TapGesture().onEnded { began() })
        .onChange(of: typed) { _, text in
            model.setQuery(text)
            if !text.isEmpty { began() }
        }
        // A name that was picked is typed by the model: the field says it.
        .onChange(of: model.query, initial: true) { _, query in
            if typed != query { typed = query }
        }
        .onChange(of: isAskedFor) { _, asked in
            guard asked else { return }
            isAskedFor = false
            hasTheKeys = true
            began()
        }
    }
}
