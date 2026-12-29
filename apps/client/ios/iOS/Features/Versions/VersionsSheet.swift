import Domain
import Phrasebook
import Presentation
import SwiftUI

/// Every version the server has of a film or an episode, for whoever
/// wants to choose: how sharp, how big, where from. The app's own choice
/// is the first. A sheet from the screen's foot: over the library a tap
/// plays that version, and over a play it takes the place of the one
/// playing, which is marked.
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
                .padding(.horizontal, 20)
                .padding(.top, 18)
                .padding(.bottom, 12)
            Divider()
            list
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(.ultraThinMaterial)
        .presentationDragIndicator(.visible)
        .task { await model.loadIfNeeded() }
    }

    private var head: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(phrases.versions.versions)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(asked.title.name.isEmpty ? phrases.versions.thisTitle : asked.title.name)
                    .font(.title3.weight(.bold))
                    .lineLimit(2)
                    .accessibilityIdentifier("versions.title")
                if let episode = asked.episode {
                    Text([episode.place, episode.name].compactMap { $0 }.joined(separator: " · "))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Text(phrases.versions.firstIsPlays)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
            }
            Spacer(minLength: 0)
            Button(phrases.common.cancel, action: close)
                .font(.body.weight(.semibold))
                .frame(minHeight: 44, alignment: .top)
                .accessibilityIdentifier("versions.cancel")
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
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 20)
        case .failed(let why):
            ProblemNote(headline: phrases.versions.serverNotAsked, detail: why, retry: { Task { await model.load() } })
                .padding(.horizontal, 20)
        case .loaded(let rows) where rows.isEmpty:
            ProblemNote(headline: phrases.versions.nothingForThisYet, detail: phrases.versions.tryingAgainCanHelp,
                        retry: { Task { await model.load() } })
                .padding(.horizontal, 20)
        case .loaded(let rows):
            ScrollView(.vertical) {
                LazyVStack(spacing: 0) {
                    ForEach(rows) { row in
                        // A version is known by its release, from one of
                        // the server's lists to the next.
                        VersionRow(row: row, plays: playing.map { $0.release == row.release } ?? false) { choose(row) }
                        Divider().opacity(0.4).padding(.leading, 20)
                    }
                }
                .padding(.bottom, 12)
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

    var body: some View {
        Button(action: choose) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(VersionWords.quality(of: row, in: phrases.versions))
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(width: 76, alignment: .leading)
                VStack(alignment: .leading, spacing: 3) {
                    Text(VersionWords.details(of: row, in: phrases, separator: "  ·  "))
                        .font(.footnote)
                        .lineLimit(1)
                    Text(row.release)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer(minLength: 0)
                if plays {
                    Label(phrases.versions.playsNow, systemImage: "play.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Brand.accent)
                        .lineLimit(1)
                        .fixedSize()
                }
            }
            .padding(.horizontal, 20)
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .lightensUnderThePointer()
        .accessibilityIdentifier("versions.row")
        .accessibilityLabel([VersionWords.summary(of: row, in: phrases), row.release].joined(separator: ", "))
        .accessibilityValue(plays ? phrases.versions.playsNow : "")
    }
}
