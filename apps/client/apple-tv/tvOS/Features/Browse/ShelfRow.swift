import Domain
import Phrasebook
import Presentation
import SwiftUI

/// One row of posters under a heading, scrolling sideways. `titles` nil:
/// still to come, drawn as empty cards. Where the page has a list
/// (`isListed`), holding a poster offers to put it on, or to take it
/// off, and a poster that is on it is marked (`marksListed`). A poster
/// of a title that has nothing to play yet (`isNotHere`) is dimmed and
/// says so. A poster of a series that has a new episode says so in its
/// corner, wherever the row is. `more`: a last card that opens the rest of what the row is
/// a part of. On a title's page a poster may say something across its
/// foot (`mark`: the film the page is of, one that was watched), and
/// the page's own film opens nothing (`opens`).
struct ShelfRow: View {
    @Environment(\.phrases) private var phrases
    @Environment(Dependencies.self) private var dependencies
    let heading: String
    let titles: [Title]?
    var focus: (Title) -> Void = { _ in }
    /// Which of the row's titles have nothing to play yet; nil: none.
    var isNotHere: ((Title) -> Bool)?
    /// What a poster says across its foot; nil: nothing.
    var mark: ((Title) -> TitleRow.Mark?)?
    /// What stands under a poster, in small letters (a film's year
    /// in its collection's row); nil: nothing, and no room kept for it.
    var caption: ((Title) -> String?)?
    /// Whether a press of the poster opens its title's page; nil: every one does.
    var opens: ((Title) -> Bool)?
    /// For a test to find the row by.
    var identifier: String?
    var isListed: ((Title) -> Bool)?
    var toggleListed: (Title) -> Void = { _ in }
    /// A tick on the posters that are on the list. Not in the list's own row.
    var marksListed = false
    var more: (label: String, open: () -> Void)?
    /// A row whose titles come with a name at most: what is told when a
    /// card is on the screen, for its picture to be found. Until it is
    /// there, and where there is none, the card has the name on it.
    var describe: ((Title) async -> Void)?
    /// Which row of a browse page this is, with the page's word on which
    /// of its cards has the focus; nil where nobody needs to know.
    var cards: (row: BrowseCard.Row, focused: FocusState<BrowseCard?>.Binding)?
    @Environment(\.openRoute) private var openRoute

    /// What the `more` card is called among the row's cards: no title's id.
    private static let moreCard = "row.more"

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(heading)
                .modifier(Identified(by: identifier))
                .font(.system(size: 31, weight: .bold))
                .padding(.leading, Layout.gutter)
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: 26) {
                    if let titles {
                        ForEach(titles) { title in
                            let marked = marksListed && isListed?(title) == true
                            let notHere = isNotHere?(title) == true
                            let mark = notHere ? nil : mark?(title)
                            let hasNew = !notHere && dependencies.hasNewEpisode(title)
                            VStack(spacing: 14) {
                            Button { openRoute(.title(title)) } label: {
                                RemoteImage(url: title.poster, symbol: title.kind == .series ? "tv" : "film",
                                            name: describe == nil ? nil : (title.name, title.year))
                                    .frame(width: Layout.poster.width, height: Layout.poster.height)
                                    .saturation(notHere ? 0 : 1)
                                    .opacity(notHere ? 0.45 : 1)
                                    .background(Color.black)
                                    .overlay(alignment: .bottom) {
                                        if notHere { NotHereMark() } else if let mark { PosterMark(mark: mark) }
                                    }
                                    .overlay(alignment: .topTrailing) {
                                        if marked { ListedMark() }
                                    }
                                    .overlay(alignment: .topLeading) {
                                        if hasNew { NewEpisodeTag() }
                                    }
                                    .overlay {
                                        if mark == .thisOne {
                                            RoundedRectangle(cornerRadius: Layout.corner).strokeBorder(Brand.accent, lineWidth: 4)
                                        }
                                    }
                            }
                            .buttonStyle(CardButtonStyle { focus(title) })
                            .task { await describe?(title) }
                            .disabled(opens?(title) == false)
                            .modifier(Named(cards.map { BrowseCard(row: $0.row, titleID: title.id) }, in: cards?.focused))
                            .modifier(ListMenu(isListed: isListed?(title), toggle: { toggleListed(title) }))
                            .accessibilityLabel([title.name, title.year].compactMap { $0 }.joined(separator: ", "))
                            .accessibilityValue([notHere ? phrases.browse.notHereYet : nil, mark.map { PosterMark.words(of: $0, in: phrases) },
                                                 hasNew ? phrases.browse.newEpisode : nil, marked ? phrases.browse.onMyList : nil]
                                .compactMap { $0 }.joined(separator: ", "))
                            if let caption {
                                // Its room is kept where a poster has none to say.
                                Text(caption(title) ?? " ")
                                    .font(.system(size: 24, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .accessibilityHidden(true)
                            }
                            }
                        }
                        if let more {
                            Button(action: more.open) {
                                VStack(spacing: 16) {
                                    Image(systemName: "square.grid.3x3.fill")
                                        .font(.system(size: 50, weight: .semibold))
                                    Text(more.label)
                                        .font(.system(size: 27, weight: .semibold))
                                }
                                .frame(width: Layout.poster.width, height: Layout.poster.height)
                                .background(Brand.placeholder)
                            }
                            .buttonStyle(CardButtonStyle())
                            .modifier(Named(cards.map { BrowseCard(row: $0.row, titleID: Self.moreCard) }, in: cards?.focused))
                            .accessibilityLabel(more.label)
                        }
                    } else {
                        ForEach(0..<8, id: \.self) { _ in
                            RoundedRectangle(cornerRadius: Layout.corner)
                                .fill(Brand.placeholder)
                                .frame(width: Layout.poster.width, height: Layout.poster.height)
                        }
                    }
                }
                // Room for the focused card to grow without being cut.
                .padding(.vertical, 22)
                .padding(.horizontal, Layout.gutter)
            }
            .scrollClipDisabled()
        }
        .focusSection()
    }
}

/// A poster of a title that is on the list: a tick in its corner.
struct ListedMark: View {
    var body: some View {
        Image(systemName: "checkmark")
            .font(.system(size: 20, weight: .heavy))
            .frame(width: 40, height: 40)
            .background(Brand.accent, in: Circle())
            .shadow(color: .black.opacity(0.5), radius: 6, y: 2)
            .padding(10)
    }
}

/// Across the foot of a dimmed poster: its title has nothing to play yet.
struct NotHereMark: View {
    @Environment(\.phrases) private var phrases

    var body: some View {
        Label(phrases.browse.notHereYet, systemImage: "clock")
            .font(.system(size: 20, weight: .semibold))
            .foregroundStyle(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background(.black.opacity(0.72))
    }
}

/// Across the foot of a poster on a title's page: the film the page
/// is of, among its collection's, or one that was watched.
struct PosterMark: View {
    @Environment(\.phrases) private var phrases
    let mark: TitleRow.Mark

    var body: some View {
        Label(Self.words(of: mark, in: phrases), systemImage: Self.symbol(of: mark))
            .font(.system(size: 20, weight: .semibold))
            .foregroundStyle(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background(mark == .thisOne ? AnyShapeStyle(Brand.accent.opacity(0.92)) : AnyShapeStyle(.black.opacity(0.72)))
    }

    static func words(of mark: TitleRow.Mark, in phrases: Phrasebook) -> String {
        switch mark {
        case .thisOne: return phrases.title.thisFilm
        case .watched: return phrases.title.watched
        case .next: return phrases.title.nextFilm
        }
    }

    private static func symbol(of mark: TitleRow.Mark) -> String {
        switch mark {
        case .thisOne: return "circle.inset.filled"
        case .watched: return "checkmark"
        case .next: return "forward.end.fill"
        }
    }
}

/// Binds a card to the page's word on which one has the focus.
private struct Named: ViewModifier {
    let card: BrowseCard?
    let focused: FocusState<BrowseCard?>.Binding?

    init(_ card: BrowseCard?, in focused: FocusState<BrowseCard?>.Binding?) {
        self.card = card
        self.focused = focused
    }

    func body(content: Content) -> some View {
        if let card, let focused {
            content.focused(focused, equals: card)
        } else {
            content
        }
    }
}

/// What holding a poster offers, on a page that has a list.
private struct ListMenu: ViewModifier {
    @Environment(\.phrases) private var phrases
    /// Nil: the page has no list, and holding offers nothing.
    let isListed: Bool?
    let toggle: () -> Void

    func body(content: Content) -> some View {
        if let isListed {
            content.contextMenu {
                Button(isListed ? phrases.browse.removeFromMyList : phrases.browse.addToMyList, action: toggle)
            }
        } else {
            content
        }
    }
}

/// A name for a test to find a view by, where it has one: an empty name
/// would hide the view's own words from the test.
private struct Identified: ViewModifier {
    let identifier: String?

    init(by identifier: String?) {
        self.identifier = identifier
    }

    func body(content: Content) -> some View {
        if let identifier {
            content.accessibilityIdentifier(identifier)
        } else {
            content
        }
    }
}
