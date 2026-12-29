import Phrasebook
import Presentation
import SwiftUI

/// The search's field at the side bar's head, where the library is
/// wide: typed into, with the series and films that fit shown beside
/// the side bar while the letters are typed. A tap in it and a first
/// letter each open the search's page; the cross at its end empties it.
struct SearchField: View {
    @Environment(\.phrases) private var phrases
    let model: SearchModel
    /// A menu asked for the search: the field takes the keys, and its
    /// page the library's place.
    @Binding var isAskedFor: Bool
    @FocusState private var hasTheKeys: Bool
    /// The search is wanted: its page takes the library's place.
    let began: () -> Void
    /// What the field holds; the model's `query` is the truth.
    @State private var typed = ""

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: AppSection.search.symbol)
                .foregroundStyle(.secondary)
            TextField(phrases.sections.search, text: $typed)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .focused($hasTheKeys)
                .accessibilityIdentifier("search.field")
            if !typed.isEmpty {
                Button { typed = "" } label: { Image(systemName: "xmark.circle.fill") }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 30, minHeight: 36)
                    .contentShape(Rectangle())
                    .accessibilityIdentifier("search.clear")
                    .accessibilityLabel(phrases.search.clear)
            }
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
        .background(.white.opacity(0.085), in: RoundedRectangle(cornerRadius: 10))
        // A tap anywhere on it opens the search's page, also before a
        // letter is typed.
        .simultaneousGesture(TapGesture().onEnded { began() })
        .onChange(of: typed) { _, text in
            model.setQuery(text)
            if !text.isEmpty { began() }
        }
        // The library opens the search's page; the field takes the
        // keys a moment after, once that page has the library's place.
        .onChange(of: isAskedFor, initial: true) { _, asked in
            guard asked else { return }
            DispatchQueue.main.async {
                hasTheKeys = true
                isAskedFor = false
            }
        }
        // A name that was picked is typed by the model: the field says it.
        .onChange(of: model.query, initial: true) { _, query in
            if typed != query { typed = query }
        }
    }
}
