import Domain
import Phrasebook
import Presentation
import SwiftUI

/// A series' episodes, a season at a time: the season to choose where
/// there is more than one, and under it its episodes one under another,
/// each with its picture, its name, what it is about, and how much of
/// it was watched. A click plays one; a right-click offers its versions.
struct EpisodeList: View {
    @Environment(\.phrases) private var phrases
    let seasons: [Season]
    /// The season that is looked at.
    let season: Season
    /// Per episode, how much of it has played: 1 is watched.
    let marks: [String: Double]
    /// The episode the page's main button plays.
    let upNext: Episode?
    let select: (Int) -> Void
    let play: (Episode) -> Void
    let versions: (Episode) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // A series can have thirty: the Mac's own list to choose from.
            if seasons.count > 1 {
                Picker(season.label(in: phrases.title), selection: Binding(get: { season.number }, set: { select($0) })) {
                    ForEach(seasons) { season in
                        Text(season.label(in: phrases.title)).tag(season.number)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .fixedSize()
                .accessibilityIdentifier("title.season")
            } else {
                Text(season.label(in: phrases.title))
                    .font(.headline)
            }
            LazyVStack(alignment: .leading, spacing: 2) {
                ForEach(season.episodes) { episode in
                    EpisodeRow(episode: episode, played: marks[episode.id] ?? 0, isNext: episode.id == upNext?.id,
                               play: { play(episode) }, versions: { versions(episode) })
                }
            }
        }
        .padding(.horizontal, Layout.gutter)
    }
}

private struct EpisodeRow: View {
    @Environment(\.phrases) private var phrases
    let episode: Episode
    let played: Double
    /// The one the page's main button plays: it stands out a little.
    let isNext: Bool
    let play: () -> Void
    let versions: () -> Void
    @State private var hasThePointer = false

    var body: some View {
        let aired = episode.hasAired(by: .now)
        Button(action: play) {
            HStack(alignment: .top, spacing: 14) {
                RemoteImage(url: episode.still, symbol: "play.rectangle")
                    .frame(width: Layout.still.width, height: Layout.still.height)
                    .overlay(alignment: .topTrailing) {
                        if played >= 1 {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.body)
                                .foregroundStyle(.white, Brand.accent)
                                .padding(6)
                        }
                    }
                    .overlay(alignment: .bottom) {
                        if played > 0, played < 1 { ProgressLine(fraction: played).padding(6) }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(episode.number). \(episode.displayName(in: phrases.title))")
                        .font(.callout.weight(.semibold))
                        .lineLimit(1)
                    if let day = episode.airedText(in: phrases) {
                        Text(day)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if aired, let overview = episode.overview {
                        Text(overview)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .lineLimit(3)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(8)
            .background(.white.opacity(hasThePointer ? 0.08 : isNext ? 0.04 : 0), in: RoundedRectangle(cornerRadius: Layout.corner))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // Still to air: the server may have nothing yet, but it decides.
        .opacity(aired ? (played >= 1 ? 0.7 : 1) : 0.45)
        .onHover { hasThePointer = $0 }
        .contextMenu {
            Button(phrases.title.chooseAVersion, action: versions)
        }
        .accessibilityIdentifier("title.episode")
        .accessibilityLabel(phrases.title.episode(episode.number, named: episode.displayName(in: phrases.title)))
        .accessibilityValue(played >= 1 ? phrases.title.watched : "")
    }
}
