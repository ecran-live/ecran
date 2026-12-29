import Domain
import Phrasebook
import SwiftUI

/// A title's poster as every page of the library has it: a click opens
/// the title's page; a right-click offers to play it, to list its
/// versions, and where the page has a list, to put it on or take it off.
struct PosterTile: View {
    @Environment(\.phrases) private var phrases
    @Environment(\.openPage) private var openPage
    @Environment(\.posterVerbs) private var verbs
    let title: Title
    /// The poster carries the title's name until its picture is there.
    var isNamed = false
    /// Whether it is on the list; nil where the page offers no list.
    var isListed: Bool?
    var toggleListed: () -> Void = {}
    /// A tick on a poster that is on the list. Not on the list's own.
    var marksListed = false
    var isNotHere = false
    var hasNewEpisode = false
    /// Whether a click opens its page: not the poster of the title
    /// whose page it stands on.
    var opens = true

    var body: some View {
        PosterCard(title: title, isNamed: isNamed, isListed: marksListed && isListed == true,
                   isNotHere: isNotHere, hasNewEpisode: hasNewEpisode)
            .onTapGesture(perform: open)
            .accessibilityAddTraits(opens ? .isButton : [])
            .accessibilityAction(.default, open)
            .contextMenu {
                if !isNotHere {
                    Button(phrases.player.play) { verbs.play(title) }
                    Button(phrases.menus.versions) { verbs.versions(title) }
                }
                if let isListed {
                    Button(isListed ? phrases.browse.removeFromMyList : phrases.browse.addToMyList, action: toggleListed)
                }
            }
    }

    private func open() {
        if opens { openPage(.title(title)) }
    }
}
