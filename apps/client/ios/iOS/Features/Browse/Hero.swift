import Domain
import Phrasebook
import Presentation
import SwiftUI

/// The large picture at the top of a browse page: a title's wide
/// picture, and over it the title's words and what can be done with it,
/// as buttons. Where the page is narrow the picture fills the page's
/// width and fades into the ground at its foot, the words under one
/// another and Play as wide as the page; beside a side bar the picture
/// keeps to the right and the words stand at its left. A tap on the
/// title's name opens its page, and so does one on the picture.
///
/// `over`: how much of the screen's top the picture reaches under, which
/// the words keep out of.
struct Hero: View {
    @Environment(\.phrases) private var phrases
    @Environment(\.layout) private var layout
    let preview: BrowseModel.Preview?
    /// "Play", or "Resume": what the title's page would play.
    var play: (Title) -> Void = { _ in }
    var isListed: (Title) -> Bool = { _ in false }
    var toggleListed: (Title) -> Void = { _ in }
    /// The title's page is asked for.
    var open: (Title) -> Void = { _ in }
    var over: CGFloat = 0

    var body: some View {
        Brand.ground
            .overlay(alignment: layout.isBroad ? .trailing : .center) { picture }
            .overlay(alignment: .bottomLeading) {
                words
                    .padding(.horizontal, layout.gutter)
                    .padding(.bottom, 14)
            }
            .frame(height: layout.hero + over)
            .clipped()
            .contentShape(Rectangle())
            .onTapGesture {
                if let title = preview?.title { open(title) }
            }
            .animation(.easeInOut(duration: 0.3), value: preview)
    }

    private var height: CGFloat { layout.hero + over }

    @ViewBuilder
    private var picture: some View {
        let wide = RemoteImage(url: preview?.title.backdrop, symbol: nil)
            .id(preview?.title.backdrop)
            .transition(.opacity)
            .accessibilityHidden(true)
        if layout.isBroad {
            wide
                .frame(width: height * 16 / 9, height: height)
                .mask {
                    LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.5)],
                                   startPoint: .leading, endPoint: .trailing)
                }
                .mask { foot }
        } else {
            wide
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .mask { foot }
                // What stands over the picture's top is read on any picture.
                .overlay(alignment: .top) {
                    LinearGradient(colors: [Brand.ground.opacity(0.8), Brand.ground.opacity(0)], startPoint: .top, endPoint: .bottom)
                        .frame(height: over + 110)
                }
        }
    }

    /// The picture goes into the ground where the words and the rows begin.
    private var foot: some View {
        LinearGradient(stops: [.init(color: .black, location: 0.35), .init(color: .clear, location: 1)],
                       startPoint: .top, endPoint: .bottom)
    }

    @ViewBuilder
    private var words: some View {
        if let preview {
            VStack(alignment: .leading, spacing: 8) {
                Button { open(preview.title) } label: {
                    TitleLogo(title: preview.title, most: layout.logo)
                        .id(preview.title.id)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("hero.title")
                .accessibilityLabel(preview.title.name)
                MetaLine(title: preview.title)
                if let caption = preview.caption {
                    Label(caption, systemImage: "play.fill")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Brand.accent)
                }
                if preview.notHere {
                    Label(phrases.browse.notHereYet, systemImage: "clock")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.7))
                }
                if layout.isBroad, let overview = preview.title.overview {
                    Text(overview)
                        .font(.callout)
                        .foregroundStyle(.white.opacity(0.85))
                        .lineLimit(2)
                        .frame(maxWidth: 520, alignment: .leading)
                }
                buttons(for: preview)
                    .padding(.top, 2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// A card of "Continue watching" has a caption of what is left: its
    /// button says "Resume".
    private func buttons(for preview: BrowseModel.Preview) -> some View {
        HStack(spacing: 9) {
            if !preview.notHere {
                Button { play(preview.title) } label: {
                    Label(phrases.title.play(resuming: preview.caption != nil, place: nil), systemImage: "play.fill")
                        .frame(maxWidth: layout.isBroad ? nil : .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.white)
                .foregroundStyle(.black)
                .accessibilityIdentifier("hero.play")
            }
            Button { toggleListed(preview.title) } label: {
                Label(phrases.title.myList, systemImage: isListed(preview.title) ? "checkmark" : "plus")
            }
            .buttonStyle(.bordered)
            .tint(.white)
            .accessibilityIdentifier("hero.list")
            .accessibilityLabel(isListed(preview.title) ? phrases.title.removeFromMyList : phrases.title.addToMyList)
        }
        .controlSize(.large)
    }
}
