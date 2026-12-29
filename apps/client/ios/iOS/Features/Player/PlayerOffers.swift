import Phrasebook
import Presentation
import SwiftUI

/// What the corner of the picture offers while it plays: past the
/// file's intro or its recap, and on to the next episode while the
/// credits run, with the button that lets the credits play instead.
/// Each is a button to tap.
///
/// **An offer stands where the bar leaves it room, whether the bar is up
/// or not.** A finger on its way to an offer may bring the bar up; an
/// offer that made way for the bar then would move from under it.
struct PlayerOffers: View {
    @Environment(\.phrases) private var phrases
    let screen: PlayerScreen
    let model: PlayerModel

    var body: some View {
        VStack(alignment: .trailing, spacing: 8) {
            if let skip = screen.skip {
                offer(skip, symbol: "forward.fill") { model.skipIntro() }
                    .accessibilityIdentifier("player.offer.skip")
            } else if let skipped = screen.skipped {
                Text(skipped)
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 14)
                    .frame(height: 40)
                    .background(.black.opacity(0.6), in: RoundedRectangle(cornerRadius: 10))
            } else if let next = screen.next, screen.phase.hasPicture {
                // Side by side: one under the other would reach up
                // among the bar's three large buttons on a phone.
                HStack(spacing: 8) {
                    // While its seconds count: the way to see the credits.
                    if let stays = next.stays {
                        Button { _ = model.watchCredits() } label: {
                            Text(stays)
                                .font(.footnote.weight(.semibold))
                                .padding(.horizontal, 12)
                                .frame(height: 44)
                                .background(.black.opacity(0.6), in: RoundedRectangle(cornerRadius: 11))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("player.offer.credits")
                    }
                    offer(next.startsIn.map(phrases.player.nextEpisode(in:)) ?? phrases.player.nextEpisode, symbol: "forward.end.fill") {
                        model.playNext()
                    }
                    .accessibilityIdentifier("player.offer.next")
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        .padding(.trailing, 14)
        .padding(.bottom, Self.overTheBar)
    }

    /// Clear of the bar's line and its buttons, and under the three
    /// large ones in its middle.
    static let overTheBar: CGFloat = 104

    private func offer(_ words: String, symbol: String, take: @escaping () -> Void) -> some View {
        Button(action: take) {
            Label(words, systemImage: symbol)
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(.black)
                .padding(.horizontal, 16)
                .frame(height: 44)
                .background(.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 11))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
