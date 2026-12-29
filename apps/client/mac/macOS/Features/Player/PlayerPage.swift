import Domain
import Phrasebook
import Presentation
import SwiftUI

/// A film or an episode, playing. The picture has the window whole and
/// nothing is over it while it plays. The bar comes when the pointer
/// moves, and goes by itself; a click on the picture pauses and plays,
/// and a double click is full screen; Esc leaves full screen, else
/// takes the bar away, then leaves. The other keys are `PlayerKeys`.
/// What each of them means, and when the bar shows, is the model's.
///
/// The menu bar's "Versions…" lists the other versions of what plays,
/// over the picture: one that is chosen takes the place of the one
/// playing, from where that one was.
struct PlayerPage: View {
    @State private var parts: PlayerParts
    /// The versions of what plays are listed over the picture.
    @State private var choosesAVersion = false
    /// When the pointer last brought the bar up: a moving pointer says
    /// so many times a second, and the model is told a few.
    @State private var pointerSaid = Date.distantPast
    @Environment(\.phrases) private var phrases
    @FocusState private var hasTheKeys: Bool

    private let leave: () -> Void
    private let follow: (PlayIntent) -> Void
    /// What lists the versions of what plays.
    private let versions: () -> StreamsModel
    /// The version got nothing in its time: the page that owns the play
    /// may find another.
    private let didNotStart: (PlaybackRequest) -> Void

    init(parts: PlayerParts, leave: @escaping () -> Void, follow: @escaping (PlayIntent) -> Void,
         versions: @escaping () -> StreamsModel, didNotStart: @escaping (PlaybackRequest) -> Void) {
        _parts = State(initialValue: parts)
        self.leave = leave
        self.follow = follow
        self.versions = versions
        self.didNotStart = didNotStart
    }

    var body: some View {
        let model = parts.model
        let screen = model.screen
        ZStack {
            SurfaceHost(surface: parts.surface)
                .accessibilityHidden(true)
            // The picture, to a click and to whoever cannot see it: what
            // plays, and where it is or what it waits for. A view of the
            // page's own over the surface, which is AppKit's and mpv's.
            // All of it is the element's name: macOS hands on no value
            // of an element that is neither words nor a control. An
            // episode is named between the two, as the bar names it.
            Color.clear
                .contentShape(Rectangle())
                // A click answers at once, so a double click pauses and
                // plays on its way to full screen.
                .onTapGesture { model.togglePause() }
                .simultaneousGesture(TapGesture(count: 2).onEnded { TheWindow.toggleFullScreen(by: "a double click on the picture") })
                .accessibilityElement()
                .accessibilityIdentifier("player.picture")
                .accessibilityLabel([screen.title?.name ?? screen.heading, screen.episodeLine ?? "", place(of: screen)]
                    .filter { !$0.isEmpty }.joined(separator: ", "))
            PlayerOverlay(screen: screen, model: model, leave: end)
            JumpMarkView(mark: screen.jump)
            if screen.showsBar {
                PlayerBar(screen: screen, model: model, leave: end)
                    .transition(.opacity)
            }
            PlayerOffers(screen: screen, model: model)
            if screen.showsTracks, let menu = screen.tracks {
                TracksPanel(menu: menu, look: screen.subtitleLook, model: model)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black)
        .animation(.easeInOut(duration: 0.2), value: screen.showsBar)
        .animation(.easeInOut(duration: 0.2), value: screen.showsTracks)
        .onContinuousHover { phase in
            if case .active = phase { pointerMoved() }
        }
        .focusable()
        .focusEffectDisabled()
        .focused($hasTheKeys)
        .onAppear { hasTheKeys = true }
        .modifier(PlayerKeys(model: model))
        // Out of full screen first; then the model's, while it has a
        // use for it; else the way out.
        .onExitCommand {
            if TheWindow.isFullScreen {
                TheWindow.toggleFullScreen(by: "Esc")
            } else if !model.menu() {
                end()
            }
        }
        // The menu bar's Playback acts on this play.
        .focusedSceneValue(\.player, model)
        // A play of something the catalogue knows has versions to list.
        .focusedSceneValue(\.asksForVersions, parts.request.title == nil ? nil : $choosesAVersion)
        .sheet(isPresented: $choosesAVersion) {
            if let title = parts.request.title {
                VersionsSheet(of: VersionsOf(title: title, episode: parts.request.episode), model: versions(),
                              playing: parts.request.row, close: { choosesAVersion = false }) { row in
                    choosesAVersion = false
                    change(to: row, of: title)
                }
            }
        }
        // While the film plays with nothing over it, the pointer and
        // the window's three buttons are gone with the bar, and come
        // back with it: the pointer's first move brings the bar. The
        // pointer is hidden until it next moves, which the system undoes
        // by itself (`TheWindow`): hidden for as long as a view says so,
        // it stays hidden outside the window too, over everything, while
        // the app is in front.
        .onChange(of: barely(screen), initial: true) { _, bare in
            TheWindow.showButtons(!bare)
            if bare { TheWindow.hidePointerUntilItMoves() }
        }
        // The window keeps the film's shape while it plays.
        .onChange(of: screen.pictureShape, initial: true) { _, shape in TheWindow.hold(to: shape) }
        .task { await model.run() }
        .onChange(of: model.isOver) { _, isOver in
            if isOver { end() }
        }
        .onChange(of: model.handOver) { _, next in
            if let next {
                model.close()
                follow(next)
            }
        }
        .onChange(of: model.didNotStart) { _, itDidNot in
            if itDidNot { didNotStart(parts.request) }
        }
        .onDisappear {
            model.close()
            TheWindow.hold(to: nil)
            TheWindow.showButtons(true)
        }
    }

    /// The film plays and nothing is over its picture: no bar, no
    /// panel, no list of its versions, nothing the page says.
    private func barely(_ screen: PlayerScreen) -> Bool {
        screen.phase == .playing && !screen.showsBar && !screen.showsTracks && !choosesAVersion
    }

    /// Another version was chosen for what plays: this play writes where
    /// it stopped, and the other takes its place, from there. The one
    /// that plays, chosen again, goes on.
    private func change(to row: StreamRow, of title: Title) {
        guard row.release != parts.request.row.release else { return }
        parts.model.close()
        follow(PlayIntent(title: title, episode: parts.request.episode, row: row))
    }

    /// "0:41", "Paused, 0:41", or the sentence the page owes before
    /// the picture is there.
    private func place(of screen: PlayerScreen) -> String {
        guard screen.phase.hasPicture else { return screen.status ?? "" }
        return screen.phase == .paused ? "\(phrases.player.paused), \(screen.positionText)" : screen.positionText
    }

    /// The play is left. What it leaves behind (where it stopped, for
    /// "Continue watching") is written first, and the window handed back
    /// after: the library under it looks again the moment it has the
    /// window, and this page itself goes a moment later.
    private func end() {
        parts.model.close()
        leave()
    }

    private func pointerMoved() {
        let now = Date()
        guard now.timeIntervalSince(pointerSaid) > 0.5 else { return }
        pointerSaid = now
        parts.model.showControls()
    }
}
