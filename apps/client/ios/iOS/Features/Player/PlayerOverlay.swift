import Domain
import Phrasebook
import Presentation
import SwiftUI

/// What the player says over the picture. While a file simply plays:
/// nothing. Otherwise what the page owes, in plain words. The bar is
/// `PlayerBar`; what the corner offers is `PlayerOffers`.
struct PlayerOverlay: View {
    @Environment(\.phrases) private var phrases
    let screen: PlayerScreen
    let model: PlayerModel
    let leave: () -> Void

    var body: some View {
        ZStack {
            switch screen.phase {
            case .opening, .startGate:
                Curtain(title: screen.title, heading: screen.heading, episodeLine: screen.episodeLine,
                        status: screen.status, patience: screen.patience, progress: screen.loading)
                    .allowsHitTesting(false)
            case .failed:
                // The play cannot go on: what to do about it, then why in
                // the app's exact words.
                Curtain(title: screen.title, heading: screen.heading, episodeLine: screen.episodeLine,
                        status: screen.status ?? phrases.player.couldNotBePlayed, patience: screen.detail, waits: false) {
                    Button(phrases.player.goBack, action: leave)
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .padding(.top, 10)
                        .accessibilityIdentifier("player.goback")
                }
            case .stalled, .seeking:
                waiting(screen.status ?? phrases.player.loading)
                    .allowsHitTesting(false)
            case .ended:
                if let question = screen.question {
                    ask(question)
                } else if let next = screen.next {
                    offer(next)
                }
            case .playing, .paused:
                EmptyView()
            }
        }
        .animation(.easeInOut(duration: 0.25), value: screen.phase)
    }

    /// A wait in the middle of a play: small, under the bar's top, over
    /// the picture.
    private func waiting(_ status: String) -> some View {
        HStack(spacing: 10) {
            ProgressView().controlSize(.small).tint(.white)
            Text(status)
                .font(.footnote.weight(.medium))
                .accessibilityIdentifier("player.status")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(.black.opacity(0.75), in: RoundedRectangle(cornerRadius: Layout.corner))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.top, 64)
        .padding(.leading, 14)
    }

    /// At the end of an episode: the one that follows, which starts by
    /// itself when its seconds are over.
    private func offer(_ next: PlayerScreen.NextCard) -> some View {
        card(picture: next.intent.episode?.still ?? next.intent.title.backdrop, over: phrases.player.nextEpisode,
             name: next.intent.title.name, line: next.line) {
            if let seconds = next.startsIn {
                Text(phrases.player.starts(in: seconds))
                    .font(.footnote.weight(.semibold))
                    .monospacedDigit()
                    .accessibilityIdentifier("player.next")
            }
            HStack(spacing: 10) {
                Button(phrases.player.nextEpisode) { model.playNext() }
                    .buttonStyle(.borderedProminent)
                Button(phrases.player.goBack, action: leave)
                    .buttonStyle(.bordered)
            }
        }
    }

    /// A long sitting ends in a question, and a film's end may suggest
    /// the next film of its collection: two buttons either way.
    private func ask(_ question: PlayerScreen.StillWatching) -> some View {
        card(picture: question.intent.episode?.still ?? question.intent.title.backdrop,
             over: question.isAFilm ? question.collection.map(phrases.player.next(in:)) ?? phrases.player.nextFilm : phrases.player.stillWatching,
             name: question.intent.title.name, line: question.isAFilm ? question.intent.title.year ?? "" : question.line) {
            HStack(spacing: 10) {
                // The model's two answers stand side by side: the first, then the other.
                Button(question.isAFilm ? phrases.player.playTheNextFilm : phrases.player.goOnWatching) {
                    model.move(.left)
                    model.select()
                }
                .buttonStyle(.borderedProminent)
                Button(question.isAFilm ? phrases.player.backFromTheNextFilm : phrases.player.stopWatching) {
                    model.move(.right)
                    model.select()
                }
                .buttonStyle(.bordered)
            }
        }
    }

    private func card(picture: URL?, over: String, name: String, line: String,
                      @ViewBuilder below: () -> some View) -> some View {
        ZStack {
            Color.black.opacity(0.6).ignoresSafeArea()
            // Beside its picture where there is room for both, and
            // without it in a window that is narrow.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 18) {
                    still(picture)
                    words(over: over, name: name, line: line, below: below)
                        .frame(width: 300, alignment: .leading)
                }
                words(over: over, name: name, line: line, below: below)
            }
            .padding(20)
        }
    }

    private func still(_ picture: URL?) -> some View {
        RemoteImage(url: picture, symbol: "play.rectangle")
            .frame(width: 224, height: 126)
            .clipShape(RoundedRectangle(cornerRadius: Layout.corner))
    }

    private func words(over: String, name: String, line: String, @ViewBuilder below: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(over)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Brand.accent)
            Text(name)
                .font(.title3.weight(.heavy))
                .lineLimit(1)
            if !line.isEmpty {
                Text(line)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(2)
            }
            below()
        }
    }
}
