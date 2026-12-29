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
                        .controlSize(.large)
                        .keyboardShortcut(.defaultAction)
                        .padding(.top, 12)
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

    /// A wait in the middle of a play: small, in a corner, over the picture.
    private func waiting(_ status: String) -> some View {
        HStack(spacing: 10) {
            ProgressView().controlSize(.small)
            Text(status)
                .font(.callout.weight(.medium))
                .accessibilityIdentifier("player.status")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(.black.opacity(0.75), in: RoundedRectangle(cornerRadius: Layout.corner))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.top, 40)
        .padding(.leading, 26)
    }

    /// At the end of an episode: the one that follows, which starts by
    /// itself when its seconds are over.
    private func offer(_ next: PlayerScreen.NextCard) -> some View {
        card(picture: next.intent.episode?.still ?? next.intent.title.backdrop, over: phrases.player.nextEpisode,
             name: next.intent.title.name, line: next.line) {
            if let seconds = next.startsIn {
                Text(phrases.player.starts(in: seconds))
                    .font(.callout.weight(.semibold))
                    .monospacedDigit()
                    .accessibilityIdentifier("player.next")
            }
            HStack(spacing: 10) {
                Button(phrases.player.nextEpisode) { model.playNext() }
                    .keyboardShortcut(.defaultAction)
                Button(phrases.player.goBack, action: leave)
            }
            .controlSize(.large)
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
                .keyboardShortcut(.defaultAction)
                Button(question.isAFilm ? phrases.player.backFromTheNextFilm : phrases.player.stopWatching) {
                    model.move(.right)
                    model.select()
                }
            }
            .controlSize(.large)
        }
    }

    private func card(picture: URL?, over: String, name: String, line: String,
                      @ViewBuilder below: () -> some View) -> some View {
        ZStack {
            Color.black.opacity(0.6)
            HStack(spacing: 22) {
                RemoteImage(url: picture, symbol: "play.rectangle")
                    .frame(width: 288, height: 162)
                    .clipShape(RoundedRectangle(cornerRadius: Layout.corner))
                VStack(alignment: .leading, spacing: 8) {
                    Text(over)
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(Brand.accent)
                    Text(name)
                        .font(.title.weight(.heavy))
                        .lineLimit(1)
                    if !line.isEmpty {
                        Text(line)
                            .font(.title3.weight(.medium))
                            .foregroundStyle(.white.opacity(0.85))
                            .lineLimit(2)
                    }
                    below()
                }
                .frame(maxWidth: 460, alignment: .leading)
            }
            .padding(30)
        }
    }
}
