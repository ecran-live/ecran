import Phrasebook
import Presentation
import SwiftUI

/// What the corner of the picture offers while it plays: past the
/// file's intro or its recap, and on to the next episode while the
/// credits run. Each is a button to click.
///
/// **An offer stands where the bar leaves it room, whether the bar is up
/// or not.** A pointer on its way to an offer brings the bar up; an
/// offer that made way for the bar then would move from under the
/// pointer, and the click would fall on the bar's button that came
/// there.
struct PlayerOffers: View {
    @Environment(\.phrases) private var phrases
    let screen: PlayerScreen
    let model: PlayerModel

    var body: some View {
        VStack(alignment: .trailing, spacing: 6) {
            if let skip = screen.skip {
                offer(skip, symbol: "forward.fill") { model.skipIntro() }
                    .accessibilityIdentifier("player.offer.skip")
            } else if let skipped = screen.skipped {
                Text(skipped)
                    .font(.callout.weight(.semibold))
                    .padding(.horizontal, 14)
                    .frame(height: 36)
                    .background(.black.opacity(0.6), in: RoundedRectangle(cornerRadius: 9))
            } else if let next = screen.next, screen.phase.hasPicture {
                offer(next.startsIn.map(phrases.player.nextEpisode(in:)) ?? phrases.player.nextEpisode, symbol: "forward.end.fill") {
                    model.playNext()
                }
                .accessibilityIdentifier("player.offer.next")
                if let stays = next.stays {
                    Text(stays)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.75))
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        .padding(.trailing, 26)
        .padding(.bottom, Self.overTheBar)
    }

    /// Clear of the bar's line, its buttons and what it says over them.
    private static let overTheBar: CGFloat = 128

    private func offer(_ words: String, symbol: String, take: @escaping () -> Void) -> some View {
        Button(action: take) {
            Label(words, systemImage: symbol)
                .font(.callout.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(.black)
                .padding(.horizontal, 14)
                .frame(height: 36)
                .background(.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 9))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
