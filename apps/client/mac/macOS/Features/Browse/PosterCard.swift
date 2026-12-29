import Domain
import Phrasebook
import SwiftUI

/// A title's poster, rising a little under the pointer. What it says of
/// its title is drawn over it: a tick where it is on the list, a tag for
/// a new episode, a line across its foot where it has nothing to play yet.
struct PosterCard: View {
    @Environment(\.phrases) private var phrases
    /// The library is kept under a play: a poster then names nothing
    /// under the pointer, which is over the picture.
    @Environment(\.isUnderAPlay) private var isUnderAPlay
    let title: Title
    /// The poster carries the title's name until its picture is there.
    var isNamed = false
    var isListed = false
    var isNotHere = false
    var hasNewEpisode = false
    @State private var hasThePointer = false

    var body: some View {
        RemoteImage(url: title.poster, symbol: title.kind == .series ? "tv" : "film",
                    name: isNamed ? (title.name, title.year) : nil)
            .frame(width: Layout.poster.width, height: Layout.poster.height)
            .saturation(isNotHere ? 0 : 1)
            .opacity(isNotHere ? 0.45 : 1)
            .background(Color.black)
            .overlay(alignment: .bottom) {
                if isNotHere {
                    Label(phrases.browse.notHereYet, systemImage: "clock")
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .padding(.horizontal, 6)
                        .frame(maxWidth: .infinity, minHeight: 24)
                        .background(.black.opacity(0.72))
                }
            }
            .overlay(alignment: .topTrailing) {
                if isListed {
                    Image(systemName: "checkmark")
                        .font(.caption2.weight(.heavy))
                        .frame(width: 20, height: 20)
                        .background(Brand.accent, in: Circle())
                        .padding(6)
                }
            }
            .overlay(alignment: .topLeading) {
                if hasNewEpisode, !isNotHere {
                    Text(phrases.browse.newEpisode)
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Brand.accent, in: Capsule())
                        .padding(6)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: Layout.corner))
            .overlay {
                RoundedRectangle(cornerRadius: Layout.corner).strokeBorder(.white.opacity(hasThePointer ? 0.9 : 0), lineWidth: 2)
            }
            .scaleEffect(hasThePointer ? 1.05 : 1)
            .shadow(color: .black.opacity(hasThePointer ? 0.5 : 0), radius: 10, y: 5)
            .animation(.easeOut(duration: 0.12), value: hasThePointer)
            .onHover { hasThePointer = $0 }
            .help(isUnderAPlay ? "" : [title.name, title.year].compactMap { $0 }.joined(separator: ", "))
            .accessibilityElement(children: .ignore)
            .accessibilityIdentifier("poster")
            .accessibilityLabel([title.name, title.year].compactMap { $0 }.joined(separator: ", "))
            .accessibilityValue([isNotHere ? phrases.browse.notHereYet : nil, hasNewEpisode && !isNotHere ? phrases.browse.newEpisode : nil,
                                 isListed ? phrases.browse.onMyList : nil].compactMap { $0 }.joined(separator: ", "))
    }
}
