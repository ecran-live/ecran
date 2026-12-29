import Domain
import Presentation
import SwiftUI

/// A season's episodes side by side. Choosing one plays it; holding the
/// button offers its versions.
struct EpisodeRail: View {
    @Environment(\.phrases) private var phrases
    let season: Season
    /// Per episode, how much of it has played: 1 is watched.
    let marks: [String: Double]
    /// The episode the page's main button plays: the rail opens on it.
    let upNext: Episode?
    let play: (Episode) -> Void
    let versions: (Episode) -> Void
    /// An episode took the focus.
    var onFocus: () -> Void = {}

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: 26) {
                    ForEach(season.episodes) { episode in
                        Button { play(episode) } label: {
                            EpisodeCard(episode: episode, played: marks[episode.id] ?? 0)
                        }
                        .buttonStyle(CardButtonStyle(onFocus: onFocus))
                        .contextMenu {
                            Button(phrases.title.chooseAVersion) { versions(episode) }
                        }
                        .accessibilityLabel(phrases.title.episode(episode.number, named: episode.displayName(in: phrases.title)))
                        .id(episode.id)
                    }
                }
                .padding(.vertical, 22)
                .padding(.horizontal, Layout.gutter)
            }
            .scrollClipDisabled()
            // Another season is another rail: start it at its top, or at
            // the episode being watched.
            .id(season.number)
            .onAppear {
                // Its leading edge at the gutter, like the rail's first card.
                if let upNext, upNext.season == season.number, upNext.id != season.episodes.first?.id {
                    proxy.scrollTo(upNext.id, anchor: UnitPoint(x: 0.05, y: 0.5))
                }
            }
        }
        .focusSection()
    }
}

private struct EpisodeCard: View {
    @Environment(\.phrases) private var phrases
    let episode: Episode
    let played: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            RemoteImage(url: episode.still, symbol: "play.rectangle")
                .frame(width: Layout.still.width, height: Layout.still.height)
                .overlay(alignment: .topTrailing) {
                    if played >= 1 {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 30))
                            .foregroundStyle(.white, Brand.accent)
                            .padding(12)
                    }
                }
                .overlay(alignment: .bottom) {
                    if played > 0, played < 1 { ProgressLine(fraction: played).padding(12) }
                }
            VStack(alignment: .leading, spacing: 6) {
                Text("\(episode.number). \(episode.displayName(in: phrases.title))")
                    .font(.system(size: 24, weight: .semibold))
                    .lineLimit(1)
                Text(episode.hasAired(by: .now) ? (episode.overview ?? episode.airedText(in: phrases) ?? " ") : (episode.airedText(in: phrases) ?? " "))
                    .font(.system(size: 20))
                    .foregroundStyle(.white.opacity(0.6))
                    .lineLimit(2, reservesSpace: true)
            }
            .padding(14)
            .frame(width: Layout.still.width, alignment: .leading)
            .background(.white.opacity(0.08))
        }
        // Still to air: the server may have nothing yet, but it decides.
        .opacity(episode.hasAired(by: .now) ? (played >= 1 ? 0.7 : 1) : 0.45)
    }
}
