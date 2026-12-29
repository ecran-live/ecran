import Presentation
import SwiftUI

/// The search on the app's own keys: what is typed and the keyboard at
/// the left, and beside them the names to pick over the rows of what
/// was found. Right from the keyboard lands on the first poster,
/// whichever key it left from, and up from the posters is the names;
/// while there is no poster (nothing typed yet, nothing found), right
/// from any key lands on a name instead, since the names are then all
/// there is to reach. Left from the posters goes back to the key
/// nearest to them, so that right is the posters again (a middle key
/// to land on was tried: the way back to the posters was then five
/// presses).
///
/// A press on a name types it, and the focus goes on to the poster of
/// the title that was picked, or to the first one found for it; until
/// that is there it stays on the name, which the line keeps for as
/// long (the rule is `SearchModel`'s).
struct QwertySearch: View {
    let model: SearchModel
    /// Which poster has the focus; nil while a key, a name or a page has it.
    @FocusState private var focused: BrowseCard?
    /// Which name has the focus; nil while none has.
    @FocusState private var name: SearchName.ID?

    /// Between the keys and where a row that was moved along is cut,
    /// and from there to where the posters begin. A row keeps its own
    /// gutter inside its scrolling, which is more than is wanted here.
    private static let clear: CGFloat = 22
    private static let lead: CGFloat = 24
    /// Between the names and what is under them.
    private static let under: CGFloat = 14
    /// How far down the keys go: the typed line and the gap under it,
    /// then the keys.
    private static let keysEnd: CGFloat = 70 + 30 + QwertyKeyboard.height

    var body: some View {
        HStack(alignment: .top, spacing: Self.clear) {
            VStack(alignment: .leading, spacing: 30) {
                SearchTyped(text: model.query)
                QwertyKeyboard(press: model.press)
            }
            // As far down as the page goes: the lower row of posters
            // stands under the keys' end, and left from it found
            // nothing straight ahead (found by the remote's test,
            // once a pick could land in that row).
            .frame(width: QwertyKeyboard.width, alignment: .leading)
            .frame(maxHeight: .infinity, alignment: .top)
            .focusSection()

            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: Self.under) {
                    // The names stand beside what is typed, over the
                    // keys' first row, so no key has a name at its
                    // right, and the remote goes only where something
                    // is straight ahead of it: with no poster under
                    // the names it stopped at a row's last key (found
                    // on the TV). So while nothing under
                    // them takes the focus, the sentence there is part
                    // of their section, which then runs down as far as
                    // the keys do and is what every key has at its
                    // right. The names are the same views either way:
                    // one that has the focus keeps it.
                    VStack(alignment: .leading, spacing: Self.under) {
                        // The line keeps its room while it has no name to
                        // offer: the posters do not jump up when one is picked.
                        names.frame(height: 74)
                        // At its own height, where it stood before
                        // the section was made to reach the keys' end.
                        if namesAreAlone { found.fixedSize(horizontal: false, vertical: true) }
                    }
                    .frame(maxWidth: .infinity, minHeight: namesAreAlone ? Self.keysEnd : nil, alignment: .topLeading)
                    .focusSection()
                    if !namesAreAlone {
                        found
                            .focusSection()
                            .defaultFocus($focused, model.firstCard, priority: .userInitiated)
                    }
                }
                .padding(.leading, Self.lead)
            }
            // Two rows of posters are the most there is, and they fit
            // the screen down to its edge: nothing has to move up under
            // the tabs for the lower row to take the focus.
            .ignoresSafeArea(.container, edges: .bottom)
        }
        .onChange(of: name != nil) { _, has in model.nameFocus(has) }
        .onChange(of: model.picksFound) { toThePickedPoster() }
    }

    /// The name that was picked hands the focus to its title's poster
    /// (`SearchModel.pickedCard`). Asked again until the focus has left
    /// the name, for a second and a half: the posters may still have
    /// to be drawn before one of them can take it.
    private func toThePickedPoster() {
        guard let poster = model.pickedCard else { return }
        Task { @MainActor in
            for _ in 0..<10 where name != nil {
                focused = poster
                try? await Task.sleep(for: .milliseconds(150))
            }
        }
    }

    /// Nothing under the names can take the focus: no poster, and no
    /// "Try again" after a failure.
    private var namesAreAlone: Bool {
        if case .failed = model.state { return false }
        return model.firstCard == nil
    }

    /// What was found, or the sentence in its place.
    private var found: some View {
        VStack(alignment: .leading, spacing: 8) {
            SearchFound(model: model, focused: $focused)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The names to pick, in a line: a long one shown short, and a
    /// press types the whole of it.
    private var names: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 14) {
                ForEach(model.offers) { offer in
                    Button(offer.shown) { model.pick(offer.name) }
                        .buttonStyle(NameStyle())
                        .focused($name, equals: offer.id)
                        .accessibilityIdentifier("search.name")
                }
            }
            .padding(.vertical, 6)
            .padding(.horizontal, Layout.gutter)
        }
        .scrollClipDisabled()
        .padding(.horizontal, -Layout.gutter)
    }
}

/// What is typed, over the keys: the letters as they are, a mark where
/// the next one goes, and what the search is for while there is none.
private struct SearchTyped: View {
    @Environment(\.phrases) private var phrases
    let text: String

    var body: some View {
        HStack(spacing: 18) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 42, weight: .bold))
                .foregroundStyle(.secondary)
            if text.isEmpty {
                Text(phrases.search.seriesAndFilms)
                    .foregroundStyle(.tertiary)
            } else {
                HStack(spacing: 4) {
                    Text(text)
                        .lineLimit(1)
                        .truncationMode(.head)
                        .minimumScaleFactor(0.6)
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Brand.accent)
                        .frame(width: 4, height: 50)
                }
            }
        }
        .font(.system(size: 46, weight: .bold))
        .frame(height: 70)
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("search.typed")
        .accessibilityLabel(phrases.search.typed)
        .accessibilityValue(text)
    }
}

/// A name to pick: a capsule, white with dark letters under the focus.
private struct NameStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Name(configuration: configuration)
    }

    private struct Name: View {
        let configuration: Configuration
        @Environment(\.isFocused) private var isFocused

        var body: some View {
            configuration.label
                .font(.system(size: 30, weight: .medium))
                .lineLimit(1)
                .padding(.horizontal, 26)
                .frame(height: 62)
                .foregroundStyle(isFocused ? Color.black : Color.white.opacity(0.85))
                .background(isFocused ? Color.white : Color.white.opacity(0.14), in: Capsule())
                .scaleEffect(isFocused ? 1.06 : 1)
                .animation(.easeOut(duration: 0.15), value: isFocused)
        }
    }
}
