import Domain
import Phrasebook
import SwiftUI

/// One row of posters under a heading. `titles` nil: still to come, drawn
/// as empty cards. Each poster is the library's (`PosterTile`): a tap
/// opens its title's page, a hold offers to play it and to list its
/// versions, and where the page has a list (`isListed`), to put it on
/// or to take it off; a poster that is on it is marked (`marksListed`).
struct ShelfRow: View {
    @Environment(\.layout) private var layout
    let heading: String
    let titles: [Title]?
    /// Which of the row's titles have nothing to play yet; nil: none.
    var isNotHere: ((Title) -> Bool)?
    var isListed: ((Title) -> Bool)?
    var toggleListed: (Title) -> Void = { _ in }
    /// A tick on the posters that are on the list. Not in the list's own row.
    var marksListed = false
    var hasNewEpisode: ((Title) -> Bool)?
    /// A row whose titles come with a name at most: what is told when a
    /// card is on the screen, for its picture to be found. Until it is
    /// there, and where there is none, the card has the name on it.
    var describe: ((Title) async -> Void)?
    /// Each card has its title's name on it until its picture is there:
    /// for a row of titles nobody has seen the posters of (what a search
    /// found), where an empty card would say nothing.
    var named = false
    /// Whether a tap on a poster opens its page: not the poster of the
    /// title whose page the row is on.
    var opens: (Title) -> Bool = { _ in true }

    var body: some View {
        RowScroller(heading: heading) {
            if let titles {
                ForEach(titles) { title in
                    PosterTile(title: title, isNamed: named || describe != nil, isListed: isListed?(title),
                               toggleListed: { toggleListed(title) }, marksListed: marksListed,
                               isNotHere: isNotHere?(title) == true, hasNewEpisode: hasNewEpisode?(title) == true,
                               opens: opens(title))
                        .task { await describe?(title) }
                }
            } else {
                ForEach(0..<8, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: Layout.corner)
                        .fill(Brand.placeholder)
                        .frame(width: layout.poster.width, height: layout.poster.height)
                }
            }
        }
    }
}
