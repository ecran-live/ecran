import Domain
import Phrasebook
import Presentation
import SwiftUI

/// The large picture at the top of a browse page: a title's wide
/// picture, fading into the ground on the left, where its words are, and
/// at the bottom, where the rows begin. Under the words, what a poster's
/// right-click offers, as buttons: to play it, and to put it on the list
/// or take it off. A click anywhere else on it opens the title's page.
struct Hero: View {
    @Environment(\.phrases) private var phrases
    let preview: BrowseModel.Preview?
    /// What "Play" means for the title: found as its page finds it.
    var play: (Title) -> Void = { _ in }
    var isListed: (Title) -> Bool = { _ in false }
    var toggleListed: (Title) -> Void = { _ in }
    var open: (Title) -> Void = { _ in }

    var body: some View {
        Brand.ground
            .overlay(alignment: .trailing) { WidePicture(url: preview?.title.backdrop) }
            .overlay(alignment: .bottomLeading) {
                words
                    .padding(.leading, Layout.gutter)
                    .padding(.bottom, 14)
            }
            .frame(height: Layout.hero)
            .clipped()
            .contentShape(Rectangle())
            .onTapGesture {
                if let title = preview?.title { open(title) }
            }
            .animation(.easeInOut(duration: 0.3), value: preview)
    }

    @ViewBuilder
    private var words: some View {
        if let preview {
            VStack(alignment: .leading, spacing: 8) {
                TitleLogo(title: preview.title)
                    .id(preview.title.id)
                MetaLine(title: preview.title)
                if let caption = preview.caption {
                    Label(caption, systemImage: "play.fill")
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(Brand.accent)
                }
                if preview.notHere {
                    Label(phrases.browse.notHereYet, systemImage: "clock")
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.7))
                }
                if let overview = preview.title.overview {
                    Text(overview)
                        .font(.callout)
                        .foregroundStyle(.white.opacity(0.85))
                        .lineLimit(2)
                        .frame(maxWidth: 520, alignment: .leading)
                }
                buttons(for: preview)
                    .padding(.top, 2)
            }
        }
    }

    /// A card of "Continue watching" has a caption of what is left: its
    /// button says "Resume".
    private func buttons(for preview: BrowseModel.Preview) -> some View {
        HStack(spacing: 8) {
            if !preview.notHere {
                Button { play(preview.title) } label: {
                    Label(phrases.title.play(resuming: preview.caption != nil, place: nil), systemImage: "play.fill")
                }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("hero.play")
            }
            Button { toggleListed(preview.title) } label: {
                Label(phrases.title.myList, systemImage: isListed(preview.title) ? "checkmark" : "plus")
            }
            .accessibilityIdentifier("hero.list")
            .accessibilityLabel(isListed(preview.title) ? phrases.title.removeFromMyList : phrases.title.addToMyList)
        }
    }
}
