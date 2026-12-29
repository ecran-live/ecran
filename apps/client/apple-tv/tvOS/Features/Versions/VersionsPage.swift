import Domain
import Presentation
import SwiftUI

/// Every version the server has of a film or an episode, for whoever
/// wants to choose: how sharp, how big, where from. The app's own choice
/// is the first.
struct VersionsPage: View {
    @Environment(\.phrases) private var phrases
    let title: Title
    let episode: Episode?
    @State private var model: StreamsModel
    @Environment(\.openRoute) private var openRoute

    init(title: Title, episode: Episode?, model: StreamsModel) {
        self.title = title
        self.episode = episode
        _model = State(initialValue: model)
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Backdrop(url: title.backdrop, clearUntil: 0.5)
            HStack(alignment: .top, spacing: 60) {
                VStack(alignment: .leading, spacing: 16) {
                    Text(phrases.versions.versions)
                        .font(.system(size: 27, weight: .semibold))
                        .foregroundStyle(Brand.accent)
                    Text(title.name.isEmpty ? phrases.versions.thisTitle : title.name)
                        .font(.system(size: 54, weight: .heavy))
                        .lineLimit(3)
                    if let episode {
                        Text([episode.place, episode.name].compactMap { $0 }.joined(separator: " · "))
                            .font(.system(size: 27))
                            .foregroundStyle(.white.opacity(0.75))
                    }
                    Text(phrases.versions.firstIsPlays)
                        .font(.system(size: 23))
                        .foregroundStyle(.white.opacity(0.55))
                        .padding(.top, 12)
                }
                .frame(width: 520, alignment: .topLeading)
                .padding(.top, 20)
                list
            }
        }
        .task { await model.loadIfNeeded() }
        .toolbar(.hidden, for: .navigationBar)
    }

    @ViewBuilder
    private var list: some View {
        switch model.state {
        case .idle, .loading:
            StatusNote(kind: .waiting, headline: phrases.versions.askingTheServer, detail: phrases.versions.firstSearchTakesAMinute)
        case .failed(let why):
            StatusNote(kind: .message, headline: phrases.versions.serverNotAsked, detail: why,
                       retry: { Task { await model.load() } })
        case .loaded(let rows) where rows.isEmpty:
            StatusNote(kind: .message, headline: phrases.versions.nothingForThisYet, detail: phrases.versions.tryingAgainCanHelp,
                       retry: { Task { await model.load() } })
        case .loaded(let rows):
            List(rows) { row in
                Button { openRoute(.play(PlayIntent(title: title, episode: episode, row: row))) } label: {
                    VersionRow(row: row)
                }
                .accessibilityLabel([VersionWords.summary(of: row, in: phrases), row.release].joined(separator: ", "))
            }
        }
    }
}

private struct VersionRow: View {
    @Environment(\.phrases) private var phrases
    let row: StreamRow

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 24) {
            Text(VersionWords.quality(of: row, in: phrases.versions))
                .font(.system(size: 31, weight: .bold))
                .frame(width: 150, alignment: .leading)
            VStack(alignment: .leading, spacing: 6) {
                Text(VersionWords.details(of: row, in: phrases, separator: "  ·  "))
                    .font(.system(size: 26, weight: .medium))
                    .lineLimit(1)
                Text(row.release)
                    .font(.system(size: 19))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
    }
}
