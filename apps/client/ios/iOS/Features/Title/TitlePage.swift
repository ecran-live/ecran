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
/// The page is pushed over the page it was opened from, with the way
/// back at its top, and moves up and down as one. Where it is narrow
/// its wide picture fills the width, the title's name over its foot,
/// and the buttons stand under one another, Play first and as wide as
/// the page; beside a side bar the picture keeps to the right and the
/// buttons stand in a row, as on a Mac.
///
/// **Everything a hold on a poster offers is a button here.**
struct TitlePage: View {
    @Environment(\.phrases) private var phrases
    @Environment(\.layout) private var layout
    @Environment(\.startPlay) private var startPlay
    @Environment(\.openVersions) private var openVersions
    @Environment(\.isUnderAPlay) private var isUnderAPlay
    @State private var model: TitleModel

    init(model: TitleModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        // The wide picture reaches under the clock and the way back at
        // the screen's top.
        GeometryReader { screen in
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 0) {
                    top(over: screen.safeAreaInsets.top)
                    below
                        .padding(.top, 8)
                        .padding(.bottom, 30)
                }
            }
            .ignoresSafeArea(edges: .top)
        }
        .background(Brand.ground.ignoresSafeArea())
        // The title's name is on the page as artwork, and not in the bar.
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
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

    @ViewBuilder
    private func top(over: CGFloat) -> some View {
        let face = model.face
        if layout.isBroad {
            // The words and the buttons over the picture's left.
            VStack(alignment: .leading, spacing: 10) {
                name(of: face, most: CGSize(width: 440, height: 130))
                words(of: face)
            }
            .padding(.horizontal, layout.gutter)
            .padding(.top, 30 + over)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity, minHeight: layout.titleTop + over, alignment: .bottomLeading)
            .background(alignment: .topTrailing) {
                picture(face.backdrop)
                    .frame(width: (layout.titleTop + over) * 16 / 9, height: layout.titleTop + over)
                    .mask {
                        LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.5)],
                                       startPoint: .leading, endPoint: .trailing)
                    }
                    .mask { foot }
            }
            .clipped()
        } else {
            // The picture, the name over its foot; everything else under it.
            VStack(alignment: .leading, spacing: 10) {
                Brand.ground
                    .overlay {
                        picture(face.backdrop)
                            .frame(maxWidth: .infinity)
                            .frame(height: layout.titleTop + over)
                            .mask { foot }
                    }
                    // The way back is read on any picture.
                    .overlay(alignment: .top) {
                        LinearGradient(colors: [Brand.ground.opacity(0.8), Brand.ground.opacity(0)], startPoint: .top, endPoint: .bottom)
                            .frame(height: over + 70)
                    }
                    .overlay(alignment: .bottomLeading) {
                        name(of: face, most: CGSize(width: 260, height: 84))
                            .padding(.horizontal, layout.gutter)
                    }
                    .frame(height: layout.titleTop + over)
                    .clipped()
                words(of: face)
                    .padding(.horizontal, layout.gutter)
            }
        }
    }

    private func picture(_ url: URL?) -> some View {
        RemoteImage(url: url, symbol: nil)
            .id(url)
            .transition(.opacity)
            .accessibilityHidden(true)
    }

    /// The picture goes into the ground where the words begin.
    private var foot: some View {
        LinearGradient(stops: [.init(color: .black, location: 0.45), .init(color: .clear, location: 1)],
                       startPoint: .top, endPoint: .bottom)
    }

    private func name(of face: TitleFace, most: CGSize) -> some View {
        TitleLogo(title: face.title, most: most)
            // The same title once its artwork is known.
            .id("\(face.title.id) \(face.title.logo?.absoluteString ?? "")")
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("title.name")
            .accessibilityLabel(face.title.name)
    }

    /// Under the name: the year and the length, the buttons, how far
    /// the play is, and what the title is about.
    private func words(of face: TitleFace) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            MetaLine(title: face.title, runtime: face.runtime)
            buttons
            footnote
            if let overview = face.overview {
                Text(overview)
                    .font(.callout)
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(layout.isBroad ? 4 : 6)
                    .frame(maxWidth: 560, alignment: .leading)
            }
            if let credits = model.credits {
                Text(credits)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .accessibilityIdentifier("title.credits")
            }
        }
    }

    @ViewBuilder
    private var buttons: some View {
        if layout.isBroad {
            // In one row where the page has room for them, as on a Mac;
            // in two where it has not, and no button breaks its words.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    play
                    if canPlayAgain { again }
                    list
                    if canChoose { versions }
                }
                VStack(alignment: .leading, spacing: 9) {
                    HStack(spacing: 10) {
                        play
                        if canPlayAgain { again }
                    }
                    HStack(spacing: 10) {
                        list
                        if canChoose { versions }
                    }
                }
            }
            .controlSize(.large)
        } else {
            VStack(spacing: 9) {
                play
                if canPlayAgain { again }
                HStack(spacing: 9) {
                    list
                    if canChoose { versions }
                }
            }
            .controlSize(.large)
        }
    }

    /// Something of it was left: it can be begun again too.
    private var canPlayAgain: Bool { !model.notHere && model.nextUp?.resumeAt != nil }

    private var play: some View {
        Button { play(fromStart: false) } label: {
            Label(model.playLabel, systemImage: "play.fill").lineLimit(1).fixedSize().frame(maxWidth: layout.isBroad ? nil : .infinity)
        }
        .buttonStyle(.borderedProminent)
        .tint(.white)
        .foregroundStyle(.black)
        .disabled(!model.canPlay || model.notHere)
        .accessibilityIdentifier("title.play")
    }

    private var again: some View {
        Button { play(fromStart: true) } label: {
            Label(phrases.title.fromTheBeginning, systemImage: "arrow.counterclockwise").lineLimit(1).fixedSize().frame(maxWidth: layout.isBroad ? nil : .infinity)
        }
        .buttonStyle(.bordered)
        .tint(.white)
        .accessibilityIdentifier("title.again")
    }

    private var list: some View {
        Button { model.toggleMyList() } label: {
            Label(phrases.title.myList, systemImage: model.isOnMyList ? "checkmark" : "plus").lineLimit(1).fixedSize().frame(maxWidth: layout.isBroad ? nil : .infinity)
        }
        .buttonStyle(.bordered)
        .tint(.white)
        .disabled(!model.canList)
        .accessibilityIdentifier("title.list")
        .accessibilityLabel(model.isOnMyList ? phrases.title.removeFromMyList : phrases.title.addToMyList)
    }

    private var versions: some View {
        Button { chooseVersion(of: model.nextUp?.episode) } label: {
            Label(phrases.title.versions, systemImage: "square.stack").lineLimit(1).fixedSize().frame(maxWidth: layout.isBroad ? nil : .infinity)
        }
        .buttonStyle(.bordered)
        .tint(.white)
        .accessibilityIdentifier("title.versions")
    }

    /// Under the buttons: how far the play is, or why there is none.
    @ViewBuilder
    private var footnote: some View {
        let fraction = model.notHere ? nil : model.nextUp?.fraction
        if model.playDetail != nil || (fraction ?? 0) > 0 {
            HStack(spacing: 10) {
                if let fraction, fraction > 0 {
                    ProgressLine(fraction: fraction).frame(width: 150)
                }
                Text(model.playDetail ?? "")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .accessibilityIdentifier("title.footnote")
            }
        }
    }

    // MARK: under it

    /// A series' episodes, the rows the page leads to, a film's facts.
    @ViewBuilder
    private var below: some View {
        if model.title.kind == .series { episodes.padding(.top, 8) }
        ForEach(model.rows) { row in
            ShelfRow(heading: row.heading, titles: row.titles, isNotHere: { model.isNotHere($0) }, opens: { model.opens($0) })
                .padding(.top, 14)
        }
        // Once it is known which rows the page has: not drawn and then
        // pushed down.
        if model.rowsSettled, !model.facts.isEmpty {
            TitleFactsGrid(facts: model.facts)
                .padding(.horizontal, layout.gutter)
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

    // MARK: what a tap does

    private func play(fromStart: Bool) {
        guard let intent = model.intent(fromStart: fromStart) else { return }
        startPlay(intent)
    }

    /// The versions of the film, or of one episode: listed in a sheet,
    /// to choose among.
    private func chooseVersion(of episode: Episode?) {
        openVersions(VersionsOf(title: model.known, episode: episode))
    }
}
