import Presentation
import SwiftUI

/// At the end of an episode, after a long sitting that nobody touched:
/// "Are you still watching?", over the episode that
/// waits, with its two buttons. Where the focus is between them is the
/// model's, as in the bar: left and right move it, the centre takes
/// the button it is on, Menu leaves.
struct StillWatchingView: View {
    @Environment(\.phrases) private var phrases
    let question: PlayerScreen.StillWatching

    var body: some View {
        ZStack {
            Color.black.opacity(0.7).ignoresSafeArea()
            HStack(spacing: 40) {
                RemoteImage(url: question.intent.episode?.still ?? question.intent.title.backdrop, symbol: "play.rectangle")
                    .frame(width: 480, height: 270)
                    .clipShape(RoundedRectangle(cornerRadius: Layout.corner))
                VStack(alignment: .leading, spacing: 14) {
                    Text(phrases.player.stillWatching)
                        .font(.system(size: 46, weight: .heavy))
                        .lineLimit(2)
                        .accessibilityIdentifier("player.stillwatching")
                    Text(phrases.player.nextEpisode)
                        .font(.system(size: 27, weight: .semibold))
                        .foregroundStyle(Brand.accent)
                        .padding(.top, 6)
                    Text([question.intent.title.name, question.line].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.system(size: 29, weight: .medium))
                        .foregroundStyle(.white.opacity(0.85))
                        .lineLimit(2)
                    HStack(spacing: 24) {
                        AnswerButton(label: phrases.player.goOnWatching, symbol: "play.fill", hasFocus: question.focus == .goOn)
                        AnswerButton(label: phrases.player.stopWatching, symbol: "stop.fill", hasFocus: question.focus == .stop)
                    }
                    .padding(.top, 22)
                }
                .frame(maxWidth: 760, alignment: .leading)
            }
        }
    }
}

/// One of the question's buttons: bright and solid under the focus, as
/// the bar's buttons are. The next film's card has the same two.
struct AnswerButton: View {
    let label: String
    let symbol: String
    let hasFocus: Bool

    var body: some View {
        Label(label, systemImage: symbol)
            .font(.system(size: 30, weight: .semibold))
            .foregroundStyle(hasFocus ? Color.black : Color.white)
            .padding(.horizontal, 36)
            .frame(height: 76)
            .background(hasFocus ? Color.white : Color.white.opacity(0.16), in: RoundedRectangle(cornerRadius: 14))
            .scaleEffect(hasFocus ? 1.07 : 1)
            .shadow(color: .black.opacity(hasFocus ? 0.5 : 0), radius: 18, y: 10)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityAddTraits(hasFocus ? [.isButton, .isSelected] : .isButton)
            .animation(.easeOut(duration: 0.15), value: hasFocus)
    }
}
