import Presentation
import SwiftUI

/// The search on the Apple TV's own keyboard: a line of letters over
/// the results on some Apple TVs, a grid beside them on others, in the
/// alphabet's order either way. Down from it lands on the first poster,
/// whichever key had the focus.
struct SystemKeyboardSearch: View {
    @Environment(\.phrases) private var phrases
    let model: SearchModel
    /// What the system's field holds; the model's `query` is the truth.
    @State private var field = ""
    /// Which poster has the focus; nil while the keyboard or a page has it.
    @FocusState private var focused: BrowseCard?

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 30) {
                SearchFound(model: model, focused: $focused)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // Also when the remote comes down from the keyboard: without
            // it the focus lands on the poster under the key it left.
            .defaultFocus($focused, model.firstCard, priority: .userInitiated)
        }
        .scrollClipDisabled()
        .searchable(text: Binding(get: { field }, set: { field = $0; model.setQuery($0) }), prompt: phrases.search.seriesAndFilms)
        // The model's word for what the field holds comes back here: a
        // name that was picked short is the whole name there, and the
        // system's field only takes a text that changes after its own.
        .onChange(of: model.query, initial: true) { _, query in
            if field != query { field = query }
        }
        .searchSuggestions {
            // A long name is shown short. The system draws what a press
            // types, not this text, so that is the short name too; the
            // model takes it for the whole name.
            ForEach(model.offers) { offer in
                Text(offer.shown).searchCompletion(offer.shown)
            }
        }
    }
}
