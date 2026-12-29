import Domain
import Phrasebook
import Presentation
import SwiftUI

/// A series' episodes, a season at a time: the seasons as chips to
/// choose from where there is more than one, moving sideways where
/// there are many, and under them the season's episodes one under
/// another, each with its picture, its name, what it is about, and how
/// much of it was watched. A tap plays one; **the button at a row's
/// end lists that episode's versions**, which a Mac has behind a
/// right-click: here nothing is behind a hold alone.
struct EpisodeList: View {
    @Environment(\.phrases) private var phrases
    @Environment(\.layout) private var layout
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
        VStack(alignment: .leading, spacing: 8) {
            if seasons.count > 1 {
                chips
            } else {
                Text(season.label(in: phrases.title))
                    .font(.headline)
                    .padding(.horizontal, layout.gutter)
            }
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(season.episodes) { episode in
                    EpisodeRow(episode: episode, played: marks[episode.id] ?? 0, isNext: episode.id == upNext?.id,
                               play: { play(episode) }, versions: { versions(episode) })
                }
            }
            .padding(.horizontal, layout.gutter)
        }
    }

    /// The seasons, the one that is looked at filled. A series can have
    /// thirty: the row moves sideways, and begins at the one looked at.
    private var chips: some View {
        ScrollViewReader { row in
            ScrollView(.horizontal) {
                HStack(spacing: 7) {
                    ForEach(seasons) { other in
                        let isOpen = other.number == season.number
                        Button { select(other.number) } label: {
                            Text(other.label(in: phrases.title))
                                .font(.footnote.weight(.semibold))
                                .padding(.horizontal, 13)
                                .frame(height: 32)
                                .foregroundStyle(isOpen ? Color.black : Color.white)
                                .background(isOpen ? AnyShapeStyle(Color.white) : AnyShapeStyle(Color.clear), in: Capsule())
                                .overlay { Capsule().strokeBorder(.white.opacity(isOpen ? 0 : 0.4)) }
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .id(other.number)
                        .accessibilityIdentifier("title.season")
                        .accessibilityAddTraits(isOpen ? .isSelected : [])
                    }
                }
                .padding(.horizontal, layout.gutter)
            }
            .scrollIndicators(.hidden)
            .onAppear { row.scrollTo(season.number, anchor: .center) }
        }
    }
}

private struct EpisodeRow: View {
    @Environment(\.phrases) private var phrases
    @Environment(\.layout) private var layout
    let episode: Episode
    let played: Double
    /// The one the page's main button plays: it stands out a little.
    let isNext: Bool
    let play: () -> Void
    let versions: () -> Void

    var body: some View {
        let aired = episode.hasAired(by: .now)
        HStack(alignment: .center, spacing: 4) {
            Button(action: play) {
                HStack(alignment: .top, spacing: 11) {
                    RemoteImage(url: episode.still, symbol: "play.rectangle")
                        .frame(width: layout.still.width, height: layout.still.height)
                        .overlay(alignment: .topTrailing) {
                            if played >= 1 {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.footnote)
                                    .foregroundStyle(.white, Brand.accent)
                                    .padding(5)
                            }
                        }
                        .overlay(alignment: .bottom) {
                            if played > 0, played < 1 { ProgressLine(fraction: played).padding(5) }
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    VStack(alignment: .leading, spacing: 3) {
                        Text("\(episode.number). \(episode.displayName(in: phrases.title))")
                            .font(.footnote.weight(.semibold))
                            .lineLimit(2)
                        if let day = episode.airedText(in: phrases) {
                            Text(day)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        if aired, let overview = episode.overview {
                            Text(overview)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(layout.isBroad ? 3 : 2)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // Still to air: the server may have nothing yet, but it decides.
            .opacity(aired ? (played >= 1 ? 0.7 : 1) : 0.45)
            .accessibilityIdentifier("title.episode")
            .accessibilityLabel(phrases.title.episode(episode.number, named: episode.displayName(in: phrases.title)))
            .accessibilityValue(played >= 1 ? phrases.title.watched : "")
            Button(action: versions) {
                Image(systemName: "square.stack")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("title.episode.versions")
            .accessibilityLabel(phrases.title.chooseAVersion)
        }
        .padding(.horizontal, isNext ? 8 : 0)
        .lightensUnderThePointer(from: isNext ? 0.05 : 0)
    }
}
