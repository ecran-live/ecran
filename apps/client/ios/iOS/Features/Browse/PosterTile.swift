import Domain
import Phrasebook
import SwiftUI

/// A title's poster as every page of the library has it: a tap opens
/// the title's page; a hold offers to play it, to list its versions,
/// and where the page has a list, to put it on or take it off. **Each
/// thing the hold offers is a button on the title's page too**: nothing
/// is reached by a hold alone.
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
    /// Whether a tap opens its page: not the poster of the title whose
    /// page it stands on.
    var opens = true

    var body: some View {
        PosterCard(title: title, isNamed: isNamed, isListed: marksListed && isListed == true,
                   isNotHere: isNotHere, hasNewEpisode: hasNewEpisode)
            .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: Layout.corner))
            .onTapGesture(perform: open)
            .accessibilityAddTraits(opens ? .isButton : [])
            .accessibilityAction(.default, open)
            .contextMenu {
                if !isNotHere {
                    Button { verbs.play(title) } label: { Label(phrases.player.play, systemImage: "play.fill") }
                    Button { verbs.versions(title) } label: { Label(phrases.menus.versions, systemImage: "square.stack") }
                }
                if let isListed {
                    Button(action: toggleListed) {
                        Label(isListed ? phrases.browse.removeFromMyList : phrases.browse.addToMyList, systemImage: isListed ? "checkmark" : "plus")
                    }
                }
            }
    }

    private func open() {
        if opens { openPage(.title(title)) }
    }
}
