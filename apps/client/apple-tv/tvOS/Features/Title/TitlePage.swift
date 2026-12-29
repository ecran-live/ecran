import Domain
import Presentation
import SwiftUI

/// A film or a series: what it is, one button that plays it, one that
/// puts it on "My List", one for its trailer where the catalogue names
/// one, and for a series its episodes. Of a title that has nothing to
/// play yet the first button is "Tell me when it is here" instead, and
/// neither Play nor Versions is drawn.
///
/// Under those the page leads to other titles: the
/// other films of a film's collection, then one row of titles like it.
/// A film's page says what the catalogue knows of the film (who made
/// it, who is in it, when, where, what it won) under those rows.
///
/// The page's top keeps its place, and what is under it moves:
/// a series' episodes, the rows, a film's facts, one of them
/// whole at a time with the next one's heading under it, so that down
/// is seen to lead somewhere. While a card of a row has the focus the
/// top says that card's title, with its picture behind and, once the
/// focus has rested, its trailer without sound, as on a browse page;
/// the page's own buttons are not drawn meanwhile, and keep their
/// room. The focus back on anything of the page's own brings its own
/// title back.
struct TitlePage: View {
    @Environment(\.phrases) private var phrases
    @State private var model: TitleModel
    @State private var trailers: TrailerModel
    @Environment(\.openRoute) private var openRoute
    @FocusState private var playHasFocus: Bool
    /// How tall a series' episodes are, with its seasons over them,
    /// once they were drawn.
    @State private var episodesHeight: CGFloat?

    /// What the part under the page's top is scrolled to.
    private enum Place: Hashable {
        case start, row(TitleRow.Kind), facts
    }

    init(model: TitleModel, trailers: TrailerModel) {
        _model = State(initialValue: model)
        _trailers = State(initialValue: trailers)
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Backdrop(url: model.face.backdrop, clearUntil: 0.45) {
                if let trailer = trailers.playing, trailer.titleID == model.trailerTitle?.id {
                    TrailerPicture(trailer: trailer) { trailer, played in
                        trailers.ended(trailer, played ? .played : .failed)
                    }
                    .id(trailer)
                    .transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.4), value: trailers.playing)
            ScrollViewReader { scroll in
                VStack(alignment: .leading, spacing: 0) {
                    // A series' page is closer set: its episodes and the
                    // heading under them have to fit the screen as well.
                    // What room the top has to spare is the logo's.
                    about(scroll)
                        .padding(.top, isSeries ? 54 : 70)
                        .padding(.leading, Layout.gutter)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    below(scroll)
                        .frame(height: room)
                }
            }
        }
        .ignoresSafeArea()
        .task { await model.loadIfNeeded() }
        .onAppear {
            model.refreshProgress()
            playHasFocus = true
            trailers.show(model.trailerTitle)
            trailers.page(isOnScreen: true)
        }
        // A page over this one (a card's own page, a play): nothing
        // plays here meanwhile.
        .onDisappear { trailers.page(isOnScreen: false) }
        .onChange(of: model.trailerTitle) { _, title in trailers.show(title) }
        .toolbar(.hidden, for: .navigationBar)
    }

    /// How much of the screen's foot shows the heading of what comes
    /// after the first thing under the page's top.
    private static let peek: CGFloat = 70

    private var isSeries: Bool { model.title.kind == .series }

    /// How tall a row of posters is under its heading, with the room
    /// over it: a film's first thing under its top.
    private static let rowHeight: CGFloat = 414

    /// How tall the part under the page's top is: its first thing
    /// whole (a series' episodes, a film's first row), and the heading
    /// of the next. The same where nothing follows, and before
    /// anything is drawn there, so that the top does not move when a
    /// row comes.
    private var room: CGFloat {
        (isSeries ? episodesHeight ?? 440 : Self.rowHeight) + Self.peek
    }

    private func show(_ place: Place, _ scroll: ScrollViewProxy) {
        withAnimation(.easeInOut(duration: 0.3)) { scroll.scrollTo(place, anchor: .top) }
    }

    /// The focus is on something of the page's own title: its top is
    /// its own, and what is under it is at its beginning.
    private func own(_ scroll: ScrollViewProxy) {
        model.focusOnThePagesOwn()
        show(.start, scroll)
    }

    /// The page's top: what the title is (or the title of the card
    /// under the focus) and the page's own buttons.
    private func about(_ scroll: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            TitleHeader(face: model.face)
            // The page's own: not drawn under another title's name,
            // and where they were when the focus comes back up. The
            // buttons stand clear by their own style, so that up from
            // a row still finds them.
            if let credits = model.credits {
                Text(credits)
                    .font(.system(size: 23))
                    .foregroundStyle(.white.opacity(0.55))
                    .lineLimit(1)
                    .accessibilityIdentifier("title.credits")
                    .opacity(isOwn ? 1 : 0)
            }
            buttons(scroll)
                .padding(.top, 10)
                .environment(\.pillsStandClear, !isOwn)
            footnote
                .opacity(isOwn ? 1 : 0)
        }
        .animation(.easeInOut(duration: 0.25), value: isOwn)
    }

    /// The page's top says the page's own title.
    private var isOwn: Bool { model.face.isThePagesOwn }

    /// What moves under the page's top: a series' episodes, the rows
    /// the page leads to, a film's facts.
    private func below(_ scroll: ScrollViewProxy) -> some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 0) {
                Color.clear.frame(height: 0).id(Place.start)
                if isSeries {
                    lower(scroll)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { episodesHeight = $0 }
                }
                ForEach(model.rows) { row in
                    ShelfRow(heading: row.heading, titles: row.titles,
                             focus: { card in
                                 model.focus(onCard: card)
                                 show(.row(row.kind), scroll)
                             },
                             isNotHere: { model.isNotHere($0) },
                             mark: { model.mark(on: $0, in: row) },
                             caption: row.kind == .collection ? { model.caption(of: $0, in: row) } : nil,
                             opens: { model.opens($0) },
                             identifier: row.kind == .collection ? "title.row.collection" : "title.row.similar")
                        .padding(.top, 14)
                        .id(Place.row(row.kind))
                }
                if model.rowsSettled, !model.facts.isEmpty {
                    TitleFactsGrid(facts: model.facts) {
                        model.focusOnThePagesOwn()
                        show(.facts, scroll)
                    }
                    .padding(.top, model.rows.isEmpty ? 10 : 0)
                    .padding(.horizontal, Layout.gutter - TitleFactsGrid.inset)
                    .id(Place.facts)
                }
                // Room for the last thing to stand where the first
                // stood, right under the page's top, with nothing of
                // what is over it left in sight.
                Color.clear.frame(height: room)
            }
        }
    }

    private func buttons(_ scroll: ScrollViewProxy) -> some View {
        let toTheTop = { own(scroll) }
        return HStack(spacing: 22) {
            if model.notHere {
                Button { model.toggleWaiting() } label: {
                    Label(model.waitLabel, systemImage: model.isWaitedFor ? "bell.fill" : "bell")
                }
                .buttonStyle(PillButtonStyle(prominent: true, onFocus: toTheTop))
                .disabled(!model.canWait)
                .focused($playHasFocus)
                .accessibilityIdentifier("title.tellme")
                .accessibilityLabel(model.isWaitedFor ? phrases.title.stopWaitingForIt : phrases.title.tellMeWhenItIsHere)
                .accessibilityValue(model.isWaitedFor ? phrases.title.youWillBeTold : "")
            } else {
                Button { play(fromStart: false) } label: { Label(model.playLabel, systemImage: "play.fill") }
                    .buttonStyle(PillButtonStyle(prominent: true, onFocus: toTheTop))
                    .disabled(!model.canPlay)
                    .focused($playHasFocus)
            }
            if !model.notHere, model.nextUp?.resumeAt != nil {
                Button { play(fromStart: true) } label: { Label(phrases.title.fromTheBeginning, systemImage: "arrow.counterclockwise") }
                    .buttonStyle(PillButtonStyle(onFocus: toTheTop))
            }
            Button { model.toggleMyList() } label: { Label(phrases.title.myList, systemImage: model.isOnMyList ? "checkmark" : "plus") }
                .buttonStyle(PillButtonStyle(onFocus: toTheTop))
                .disabled(!model.canList)
                .accessibilityLabel(model.isOnMyList ? phrases.title.removeFromMyList : phrases.title.addToMyList)
            if model.trailer != nil {
                Button {
                    if let trailer = model.openTrailer() { openRoute(.trailer(trailer, name: model.name)) }
                } label: { Label(phrases.title.trailer, systemImage: "play.rectangle") }
                    .buttonStyle(PillButtonStyle(onFocus: toTheTop))
            }
            if model.canPlay, !model.notHere {
                Button { openRoute(.versions(title: model.known, episode: model.nextUp?.episode)) } label: {
                    Label(phrases.title.versions, systemImage: "square.stack")
                }
                .buttonStyle(PillButtonStyle(onFocus: toTheTop))
            }
        }
        // As wide as the page: up from any poster of the row under the
        // buttons finds them, also from one further right than the
        // last button (the remote moves only to what is straight ahead).
        .frame(maxWidth: .infinity, alignment: .leading)
        .focusSection()
    }

    /// Under the buttons: how far the play is.
    private var footnote: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !model.notHere, let fraction = model.nextUp?.fraction, fraction > 0 {
                ProgressLine(fraction: fraction).frame(width: 340)
            }
            Text(model.playDetail ?? " ")
                .accessibilityIdentifier("title.footnote")
                .font(.system(size: 23))
                .foregroundStyle(.white.opacity(0.6))
                .lineLimit(1)
                .frame(height: 30, alignment: .leading)
        }
    }

    /// A series' episodes.
    @ViewBuilder
    private func lower(_ scroll: ScrollViewProxy) -> some View {
        switch model.state {
        case .idle, .loading:
            StatusNote(kind: .waiting, headline: phrases.title.lookingUpTheEpisodes).frame(height: 380)
        case .failed(let why):
            StatusNote(kind: .message, headline: phrases.title.episodesNotListed, detail: why,
                       retry: { Task { await model.load() } }).frame(height: 380)
        case .loaded:
            if let season = model.season {
                VStack(alignment: .leading, spacing: 0) {
                    SeasonPicker(seasons: model.seasons, selected: season.number, select: { model.select(season: $0) },
                                 onFocus: { own(scroll) })
                    EpisodeRail(season: season, marks: model.marks, upNext: model.nextUp?.episode,
                                play: { openRoute(.play(model.intent(for: $0))) },
                                versions: { openRoute(.versions(title: model.known, episode: $0)) },
                                onFocus: { own(scroll) })
                }
                // No taller than they are: what room the page's first
                // part has to spare is the logo's.
                .fixedSize(horizontal: false, vertical: true)
            } else {
                StatusNote(kind: .message, headline: phrases.title.catalogueListsNoEpisodes).frame(height: 380)
            }
        }
    }

    private func play(fromStart: Bool) {
        guard let intent = model.intent(fromStart: fromStart) else { return }
        openRoute(.play(intent))
    }
}
