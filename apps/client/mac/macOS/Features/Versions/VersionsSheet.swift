import Domain
import Phrasebook
import Presentation
import SwiftUI

/// Every version the server has of a film or an episode, for whoever
/// wants to choose: how sharp, how big, where from. The app's own choice
/// is the first. A sheet over the window: over the library a click plays
/// that version, and over a play it takes the place of the one playing,
/// which is marked.
struct VersionsSheet: View {
    @Environment(\.phrases) private var phrases
    private let asked: VersionsOf
    /// The version that plays, where the sheet is over a play.
    private let playing: StreamRow?
    private let close: () -> Void
    private let choose: (StreamRow) -> Void
    @State private var model: StreamsModel

    init(of asked: VersionsOf, model: StreamsModel, playing: StreamRow? = nil,
         close: @escaping () -> Void, choose: @escaping (StreamRow) -> Void) {
        self.asked = asked
        self.playing = playing
        self.close = close
        self.choose = choose
        _model = State(initialValue: model)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            head
                .padding(20)
            Divider()
            list
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            Divider()
            HStack {
                Spacer()
                Button(phrases.common.cancel, action: close)
                    .keyboardShortcut(.cancelAction)
            }
            .padding(14)
        }
        .frame(width: 580, height: 460)
        .task { await model.loadIfNeeded() }
    }

    private var head: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(phrases.versions.versions)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(asked.title.name.isEmpty ? phrases.versions.thisTitle : asked.title.name)
                .font(.title2.weight(.bold))
                .lineLimit(2)
                .accessibilityIdentifier("versions.title")
            if let episode = asked.episode {
                Text([episode.place, episode.name].compactMap { $0 }.joined(separator: " · "))
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Text(phrases.versions.firstIsPlays)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6)
        }
    }

    @ViewBuilder
    private var list: some View {
        switch model.state {
        case .idle, .loading:
            VStack(spacing: 10) {
                ProgressView().controlSize(.small)
                Text(phrases.versions.askingTheServer)
                    .font(.headline)
                Text(phrases.versions.firstSearchTakesAMinute)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        case .failed(let why):
            ProblemNote(headline: phrases.versions.serverNotAsked, detail: why, retry: { Task { await model.load() } })
        case .loaded(let rows) where rows.isEmpty:
            ProblemNote(headline: phrases.versions.nothingForThisYet, detail: phrases.versions.tryingAgainCanHelp,
                        retry: { Task { await model.load() } })
        case .loaded(let rows):
            ScrollView(.vertical) {
                LazyVStack(spacing: 0) {
                    ForEach(rows) { row in
                        // A version is known by its release, from one of
                        // the server's lists to the next.
                        VersionRow(row: row, plays: playing.map { $0.release == row.release } ?? false) { choose(row) }
                    }
                }
                .padding(.vertical, 6)
            }
        }
    }
}

private struct VersionRow: View {
    @Environment(\.phrases) private var phrases
    let row: StreamRow
    /// It is the one that plays now.
    let plays: Bool
    let choose: () -> Void
    @State private var hasThePointer = false

    var body: some View {
        Button(action: choose) {
            HStack(alignment: .firstTextBaseline, spacing: 14) {
                Text(VersionWords.quality(of: row, in: phrases.versions))
                    .font(.headline)
                    .frame(width: 84, alignment: .leading)
                VStack(alignment: .leading, spacing: 3) {
                    Text(VersionWords.details(of: row, in: phrases, separator: "  ·  "))
                        .font(.callout)
                        .lineLimit(1)
                    Text(row.release)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer(minLength: 0)
                if plays {
                    Label(phrases.versions.playsNow, systemImage: "play.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Brand.accent)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
            .background(.white.opacity(hasThePointer ? 0.08 : 0))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hasThePointer = $0 }
        .accessibilityIdentifier("versions.row")
        .accessibilityLabel([VersionWords.summary(of: row, in: phrases), row.release].joined(separator: ", "))
        .accessibilityValue(plays ? phrases.versions.playsNow : "")
    }
}
