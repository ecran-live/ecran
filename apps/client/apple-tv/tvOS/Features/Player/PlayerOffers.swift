import Presentation
import SwiftUI

/// What the corner of the screen offers over a picture: "Skip intro"
/// while the file's intro plays ("Skip recap" while its recap does),
/// "Next episode" while its credits do
/// (or after a jump to the end of a file that names none), with which
/// episode that is over the button, the seconds until it starts by
/// itself in it, and under it what stops that.
///
/// Over the bare picture it is drawn as the button under the focus,
/// which it is: the centre of the remote takes it. While the bar is up
/// the focus is in the bar, whose buttons do the same: the skip is then
/// only there, and the next episode stays here for its seconds, quiet
/// until up from the bar's line reaches it (`BarFocus.nextOffer`): it
/// is then the button under the focus again.
///
/// Where an intro was gone past by itself (a profile's own choice in
/// the settings), the same corner says so for a moment, in words that
/// are not a button: "Intro skipped".
struct PlayerOffers: View {
    @Environment(\.phrases) private var phrases
    let screen: PlayerScreen

    var body: some View {
        ZStack {
            if let skip = screen.skip, !screen.showsBar {
                CornerOffer(label: skip, symbol: "forward.fill", caption: nil, hint: nil, name: "player.skip",
                            overBar: false, hasFocus: true)
                    .transition(.opacity)
            } else if let next = screen.next, screen.phase != .ended, screen.skip == nil {
                // A film that follows a film waits for the press: no seconds run to it.
                CornerOffer(label: next.isAFilm ? phrases.player.nextFilm
                                : next.startsIn.map(phrases.player.nextEpisode(in:)) ?? phrases.player.nextEpisode,
                            symbol: "forward.end.fill",
                            caption: next.line, hint: next.stays, name: "player.nextOffer", overBar: screen.showsBar,
                            hasFocus: screen.nextOfferHasFocus)
                    .transition(.opacity)
            } else if let skipped = screen.skipped {
                CornerWord(text: skipped, overBar: screen.showsBar)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: screen.skip)
        .animation(.easeInOut(duration: 0.25), value: screen.skipped)
        .animation(.easeInOut(duration: 0.25), value: screen.next != nil)
        .animation(.easeInOut(duration: 0.2), value: screen.showsBar)
        .allowsHitTesting(false)
    }
}

/// One offer, in the corner, clear of the subtitles; above the bar when
/// the bar is up.
private struct CornerOffer: View {
    let label: String
    let symbol: String
    /// A line over the button; nil: the button says it all.
    let caption: String?
    /// A small line under the button: what another press does.
    let hint: String?
    /// What a test finds it by.
    let name: String
    let overBar: Bool
    /// The centre of the remote takes it: bright and solid. Else glass.
    let hasFocus: Bool

    var body: some View {
        VStack(alignment: .trailing, spacing: 14) {
            if let caption, !caption.isEmpty {
                Text(caption)
                    .font(.system(size: 25, weight: .semibold))
                    .lineLimit(1)
                    .shadow(color: .black.opacity(0.9), radius: 6, y: 2)
                    .frame(maxWidth: 700, alignment: .trailing)
            }
            Label(label, systemImage: symbol)
                .font(.system(size: 30, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(hasFocus ? Color.black : Color.white)
                .padding(.horizontal, 36)
                .frame(height: 76)
                .background(hasFocus ? AnyShapeStyle(.white) : AnyShapeStyle(.black.opacity(0.55)), in: RoundedRectangle(cornerRadius: 14))
                .overlay {
                    RoundedRectangle(cornerRadius: 14).strokeBorder(.white.opacity(hasFocus ? 0 : 0.5), lineWidth: 2)
                }
                .shadow(color: .black.opacity(0.5), radius: 18, y: 10)
            if let hint {
                Text(hint)
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(.white.opacity(0.85))
                    .shadow(color: .black.opacity(0.9), radius: 6, y: 2)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([label, caption, hint].compactMap { $0 }.joined(separator: ": "))
        .accessibilityIdentifier(name)
        .accessibilityAddTraits(hasFocus ? .isSelected : [])
        .animation(.easeOut(duration: 0.15), value: hasFocus)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        .padding(.trailing, Layout.gutter)
        .padding(.bottom, (overBar ? PlayerOffers.barHeight : 90) - (hint == nil ? 0 : 40))
        .ignoresSafeArea()
    }
}

/// A word in the corner where an offer would stand: what the player
/// just did by itself. Nothing to press.
private struct CornerWord: View {
    let text: String
    let overBar: Bool

    var body: some View {
        Label(text, systemImage: "forward.fill")
            .font(.system(size: 27, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 30)
            .frame(height: 64)
            .background(.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 14))
            .shadow(color: .black.opacity(0.5), radius: 18, y: 10)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(text)
            .accessibilityIdentifier("player.skipped")
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            .padding(.trailing, Layout.gutter)
            .padding(.bottom, overBar ? PlayerOffers.barHeight : 90)
            .ignoresSafeArea()
    }
}

extension PlayerOffers {
    /// How far up from the screen's bottom the bar's line is, with room
    /// over it: where an offer sits while the bar is up.
    static let barHeight: CGFloat = 330
}
