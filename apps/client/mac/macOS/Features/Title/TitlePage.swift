import Domain
import Phrasebook
import Presentation
import SwiftUI

/// A film or a series: what it is, one button that plays it, one that
/// puts it on "My List", one that lists its versions, and for a series
/// its episodes. Under those the titles the page leads to, where the
/// server names any, and of a film what the catalogue knows of it (who
/// made it, who is in it, when, where, what it won).
///
/// The page opens in the library's place and moves up and down as one,
/// as a page to browse does. Its top stays its own title's: a pointer
/// that crosses a row of posters changes nothing of it.
struct TitlePage: View {
    @Environment(\.phrases) private var phrases
    @Environment(\.startPlay) private var startPlay
    @Environment(\.openVersions) private var openVersions
    @Environment(\.isUnderAPlay) private var isUnderAPlay
    @State private var model: TitleModel
    /// The menu bar asked for the versions of what this page's Play plays.
    @State private var asksForVersions = false

    init(model: TitleModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 0) {
                top
                below
                    .padding(.top, 8)
                    .padding(.bottom, 30)
            }
        }
        .background(Brand.ground)
        .navigationTitle(model.name)
        // The way back is the library's: under a play it has no place
        // in the window's bar.
        .navigationBarBackButtonHidden(isUnderAPlay)
        // The menu bar's "Versions…" is this page's while it has the
        // window, and the play's while one has it.
        .focusedSceneValue(\.asksForVersions, canChoose && !isUnderAPlay ? $asksForVersions : nil)
        .onChange(of: asksForVersions) { _, asked in
            guard asked else { return }
            asksForVersions = false
            chooseVersion(of: model.nextUp?.episode)
        }
        .task { await model.loadIfNeeded() }
        .onAppear { model.refreshProgress() }
        // The page stays as it was under a play: what its button plays
        // next, and what was watched, are read again when the play is over.
        .onChange(of: isUnderAPlay) { _, under in
            if !under { model.refreshProgress() }
        }
    }

    /// There is something to choose a version of: not while a series'
    /// episodes are unknown, nor of a title that has nothing to play yet.
    private var canChoose: Bool { model.canPlay && !model.notHere }

    // MARK: the page's top

    /// What the title is, and the page's buttons, over its wide picture.
    private var top: some View {
        let face = model.face
        return VStack(alignment: .leading, spacing: 10) {
            TitleLogo(title: face.title, most: CGSize(width: 440, height: 130))
                // The same title once its artwork is known.
                .id("\(face.title.id) \(face.title.logo?.absoluteString ?? "")")
                .accessibilityIdentifier("title.name")
            MetaLine(title: face.title, runtime: face.runtime)
            if let overview = face.overview {
                Text(overview)
                    .font(.callout)
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(4)
                    .frame(maxWidth: 560, alignment: .leading)
            }
            if let credits = model.credits {
                Text(credits)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .accessibilityIdentifier("title.credits")
            }
            buttons
                .padding(.top, 8)
            footnote
        }
        .padding(.horizontal, Layout.gutter)
        .padding(.top, 30)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, minHeight: Layout.titleTop, alignment: .bottomLeading)
        .background(alignment: .topTrailing) { WidePicture(url: face.backdrop, height: Layout.titleTop) }
        .clipped()
    }

    private var buttons: some View {
        HStack(spacing: 10) {
            Button { play(fromStart: false) } label: { Label(model.playLabel, systemImage: "play.fill") }
                .buttonStyle(.borderedProminent)
                .disabled(!model.canPlay || model.notHere)
                .accessibilityIdentifier("title.play")
            if !model.notHere, model.nextUp?.resumeAt != nil {
                Button { play(fromStart: true) } label: {
                    Label(phrases.title.fromTheBeginning, systemImage: "arrow.counterclockwise")
                }
                .accessibilityIdentifier("title.again")
            }
            Button { model.toggleMyList() } label: {
                Label(phrases.title.myList, systemImage: model.isOnMyList ? "checkmark" : "plus")
            }
            .disabled(!model.canList)
            .accessibilityIdentifier("title.list")
            .accessibilityLabel(model.isOnMyList ? phrases.title.removeFromMyList : phrases.title.addToMyList)
            if canChoose {
                Button { chooseVersion(of: model.nextUp?.episode) } label: {
                    Label(phrases.title.versions, systemImage: "square.stack")
                }
                .accessibilityIdentifier("title.versions")
            }
        }
        .controlSize(.large)
    }

    /// Under the buttons: how far the play is, or why there is none.
    private var footnote: some View {
        HStack(spacing: 10) {
            if !model.notHere, let fraction = model.nextUp?.fraction, fraction > 0 {
                ProgressLine(fraction: fraction).frame(width: 180)
            }
            Text(model.playDetail ?? " ")
                .font(.callout)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .accessibilityIdentifier("title.footnote")
        }
        .frame(height: 18, alignment: .leading)
    }

    // MARK: under it

    /// A series' episodes, the rows the page leads to, a film's facts.
    @ViewBuilder
    private var below: some View {
        if model.title.kind == .series { episodes }
        ForEach(model.rows) { row in
            ShelfRow(heading: row.heading, titles: row.titles, isNotHere: { model.isNotHere($0) }, opens: { model.opens($0) })
                .padding(.top, 14)
        }
        // Once it is known which rows the page has: not drawn and then
        // pushed down.
        if model.rowsSettled, !model.facts.isEmpty {
            TitleFactsGrid(facts: model.facts)
                .padding(.horizontal, Layout.gutter)
                .padding(.top, 18)
        }
    }

    @ViewBuilder
    private var episodes: some View {
        switch model.state {
        case .idle, .loading:
            HStack(spacing: 10) {
                ProgressView().controlSize(.small)
                Text(phrases.title.lookingUpTheEpisodes).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 40)
        case .failed(let why):
            ProblemNote(headline: phrases.title.episodesNotListed, detail: why, retry: { Task { await model.load() } })
        case .loaded:
            if let season = model.season {
                EpisodeList(seasons: model.seasons, season: season, marks: model.marks, upNext: model.nextUp?.episode,
                            select: { model.select(season: $0) },
                            play: { startPlay(model.intent(for: $0)) },
                            versions: { chooseVersion(of: $0) })
            } else {
                ProblemNote(headline: phrases.title.catalogueListsNoEpisodes)
            }
        }
    }

    // MARK: what a click does

    private func play(fromStart: Bool) {
        guard let intent = model.intent(fromStart: fromStart) else { return }
        startPlay(intent)
    }

    /// The versions of the film, or of one episode: listed over the
    /// window, to choose among.
    private func chooseVersion(of episode: Episode?) {
        openVersions(VersionsOf(title: model.known, episode: episode))
    }
}
