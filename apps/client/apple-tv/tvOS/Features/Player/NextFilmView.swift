import Presentation
import SwiftUI

/// At the end of a film that has a next one in its collection:
/// that film, with its picture and its facts, and two
/// buttons, "Play" and "Back". It is a suggestion: nothing starts by
/// itself and nothing leaves by itself. Where the focus is between the
/// buttons is the model's, as at the question after a long sitting:
/// left and right move it, the centre takes the button it is on.
struct NextFilmView: View {
    @Environment(\.phrases) private var phrases
    let suggestion: PlayerScreen.StillWatching

    var body: some View {
        let film = suggestion.intent.title
        ZStack {
            Color.black.opacity(0.7).ignoresSafeArea()
            HStack(spacing: 40) {
                RemoteImage(url: film.backdrop ?? film.poster, symbol: "film")
                    .frame(width: 560, height: 315)
                    .clipShape(RoundedRectangle(cornerRadius: Layout.corner))
                VStack(alignment: .leading, spacing: 12) {
                    Text(suggestion.collection.flatMap { $0.isEmpty ? nil : phrases.player.next(in: $0) } ?? phrases.player.nextFilm)
                        .font(.system(size: 27, weight: .semibold))
                        .foregroundStyle(Brand.accent)
                    Text(film.name)
                        .font(.system(size: 46, weight: .heavy))
                        .lineLimit(2)
                        .accessibilityIdentifier("player.nextfilm")
                    MetaLine(title: film)
                    if let overview = film.overview {
                        Text(overview)
                            .font(.system(size: 25))
                            .foregroundStyle(.white.opacity(0.8))
                            .lineLimit(3)
                    }
                    HStack(spacing: 24) {
                        AnswerButton(label: phrases.player.playTheNextFilm, symbol: "play.fill", hasFocus: suggestion.focus == .goOn)
                        AnswerButton(label: phrases.player.backFromTheNextFilm, symbol: "chevron.backward", hasFocus: suggestion.focus == .stop)
                    }
                    .padding(.top, 20)
                }
                .frame(maxWidth: 760, alignment: .leading)
            }
        }
    }
}
