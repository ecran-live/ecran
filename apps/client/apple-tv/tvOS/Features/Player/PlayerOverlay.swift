import Presentation
import SwiftUI

/// What the player says over the picture. While a file simply plays:
/// nothing. Otherwise what the screen owes, said the way
/// somebody on the sofa would say it, with the exact words in small
/// print. The bar and its buttons are `PlayerControls`; what the corner
/// offers is `PlayerOffers`.
struct PlayerOverlay: View {
    @Environment(\.phrases) private var phrases
    let screen: PlayerScreen

    var body: some View {
        ZStack {
            switch screen.phase {
            case .opening, .startGate:
                LoadingCurtain(screen: screen)
            case .failed:
                FailureNote(screen: screen)
            case .stalled, .seeking:
                WaitingBadge(status: screen.status ?? phrases.player.loading)
            case .ended:
                if let question = screen.question, question.isAFilm {
                    NextFilmView(suggestion: question)
                } else if let question = screen.question {
                    StillWatchingView(question: question)
                } else if let next = screen.next {
                    NextCardView(next: next)
                }
            case .playing, .paused:
                EmptyView()
            }
        }
        .animation(.easeInOut(duration: 0.25), value: screen.phase)
        .allowsHitTesting(false)
    }
}

/// Before the file plays: its artwork, its name, and what the app is
/// doing about it (`StartCurtain`). The file's own first frame is held
/// under it, and shows where a play has no artwork.
private struct LoadingCurtain: View {
    let screen: PlayerScreen
    @Environment(Dependencies.self) private var dependencies

    var body: some View {
        StartCurtain(content: .init(title: screen.title, heading: screen.heading, episodeLine: screen.episodeLine,
                                    status: screen.status, patience: screen.patience, progress: screen.loading,
                                    connection: screen.connection),
                     showsConnection: dependencies.connection.shows)
    }
}

/// The play cannot go on: what to do about it, then why in the app's
/// exact words, where the start's own words stood.
private struct FailureNote: View {
    @Environment(\.phrases) private var phrases
    let screen: PlayerScreen

    var body: some View {
        StartCurtain(content: .init(title: screen.title, heading: screen.heading, episodeLine: screen.episodeLine,
                                    status: screen.status ?? phrases.player.couldNotBePlayed,
                                    patience: phrases.player.menuGoesBackToOtherVersions),
                     kind: .message, covers: true) {
            if let detail = screen.detail {
                Text(detail)
                    .font(.system(size: 20))
                    .foregroundStyle(.white.opacity(0.45))
                    .multilineTextAlignment(.leading)
                    .padding(.top, 8)
            }
        }
    }
}

/// A wait in the middle of a play: small, in a corner, over the picture.
private struct WaitingBadge: View {
    let status: String

    var body: some View {
        HStack(spacing: 20) {
            ProgressView()
            Text(status)
                .font(.system(size: 27, weight: .medium))
                .accessibilityIdentifier("player.status")
        }
        .padding(.horizontal, 32)
        .padding(.vertical, 20)
        .background(.black.opacity(0.75), in: RoundedRectangle(cornerRadius: Layout.corner))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(Layout.gutter)
    }
}

/// At the end of an episode: the one that follows, starting by itself
/// unless Menu is pressed.
private struct NextCardView: View {
    @Environment(\.phrases) private var phrases
    let next: PlayerScreen.NextCard

    var body: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            HStack(spacing: 40) {
                RemoteImage(url: next.intent.episode?.still ?? next.intent.title.backdrop, symbol: "play.rectangle")
                    .frame(width: 480, height: 270)
                    .clipShape(RoundedRectangle(cornerRadius: Layout.corner))
                VStack(alignment: .leading, spacing: 14) {
                    Text(phrases.player.nextEpisode)
                        .font(.system(size: 27, weight: .semibold))
                        .foregroundStyle(Brand.accent)
                    Text(next.intent.title.name)
                        .font(.system(size: 46, weight: .heavy))
                        .lineLimit(1)
                    Text(next.line)
                        .font(.system(size: 29, weight: .medium))
                        .foregroundStyle(.white.opacity(0.85))
                        .lineLimit(2)
                    Text(phrases.player.starts(in: next.startsIn ?? 0))
                        .font(.system(size: 29, weight: .semibold))
                        .monospacedDigit()
                        .padding(.top, 10)
                        .accessibilityIdentifier("player.next")
                    Text(phrases.player.playStartsItMenuStops)
                        .font(.system(size: 23))
                        .foregroundStyle(.white.opacity(0.6))
                }
                .frame(maxWidth: 760, alignment: .leading)
            }
        }
    }
}
