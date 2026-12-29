import Domain
import Phrasebook
import Presentation
import SwiftUI

/// A film or an episode, playing. The picture has the screen whole and
/// nothing is over it while it plays. A tap on the picture brings the
/// bar, and a tap takes it away; it goes by itself after a few seconds,
/// and stays for as long as the play is paused.
///
/// **Two gestures and no more, each with a button that does the same**:
/// a double tap at a side of the picture goes ten seconds back or
/// forward, as the two buttons beside play and pause do; a pinch has
/// the film fill the screen or shows it whole, as the button in the
/// bar's corner does. What each of them means, and when the bar shows,
/// is the model's.
struct PlayerPage: View {
    @State private var parts: PlayerParts
    /// The film covers the screen, and loses its edges. A play begins
    /// with the film whole: nothing keeps this from one play to the next.
    @State private var fills = false
    /// The versions of what plays are listed over it.
    @State private var choosesAVersion = false
    /// A menu's "Leave" was chosen: the page takes the word as Esc.
    @State private var asksToLeave = false
    /// Where a pointer was last heard of: one that moved says "the bar".
    @State private var pointerAt: CGPoint?
    @State private var pointerSaid = Date.distantPast
    @Environment(\.phrases) private var phrases
    @Environment(Dependencies.self) private var dependencies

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
                .ignoresSafeArea()
                .accessibilityHidden(true)
            picture(of: screen)
            PlayerOverlay(screen: screen, model: model, leave: end)
            JumpMarkView(mark: screen.jump)
            if screen.showsBar {
                PlayerBar(screen: screen, model: model, fills: fills, toggleFill: { fill(!fills) },
                          versions: { choosesAVersion = true }, leave: end)
                    .transition(.opacity)
            }
            PlayerOffers(screen: screen, model: model)
            // Before the picture there is no bar: the way out stands
            // alone, where the bar will have it.
            if screen.phase == .opening || screen.phase == .startGate {
                RoundButton(symbol: "chevron.down", name: phrases.player.goBack, action: end)
                    .accessibilityIdentifier("player.leave")
                    .padding(.leading, 14)
                    .padding(.top, 10)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.ignoresSafeArea())
        // A keyboard's held arrow and Esc, and the pointer that goes
        // with the bar: UIKit's (`PlayKeys`). Every other key is a
        // menu's (`EcranCommands`).
        .background {
            PlayKeys(hasTheKeys: !screen.showsTracks && !choosesAVersion, hidesThePointer: barely(screen),
                     pressed: { model.seek(by: $0 == .left ? -PlayerModel.step : PlayerModel.step) },
                     held: { model.hold($0 == .left ? .left : .right, onTheLine: true) },
                     letGo: { model.release() }, escaped: escape)
                .accessibilityHidden(true)
        }
        // A pointer that moves brings the bar, as a tap does.
        .onContinuousHover { phase in
            if case .active(let place) = phase { pointerMoved(to: place) }
        }
        // The menus' Playback acts on this play.
        .handsTheMenus(\.player, model)
        .handsTheMenus(\.asksForVersions, parts.request.title == nil ? nil : $choosesAVersion)
        .handsTheMenus(\.fillsTheScreen, $fills)
        .handsTheMenus(\.asksToLeave, $asksToLeave)
        .onChange(of: fills) { _, fills in
            parts.fill(fills)
            dependencies.onTheScreen.changed()
        }
        // What the play's menu offers, said when it changes.
        .onChange(of: PlayMenu(of: screen, in: phrases), initial: true) { _, menu in dependencies.onTheScreen.offers(menu) }
        .onChange(of: asksToLeave) { _, asked in
            guard asked else { return }
            asksToLeave = false
            escape()
        }
        .animation(.easeInOut(duration: 0.2), value: screen.showsBar)
        // The sound and the subtitles, to choose from, while the play goes on.
        .sheet(isPresented: Binding(get: { screen.showsTracks && screen.tracks != nil },
                                    set: { if !$0 { model.closeTracks() } })) {
            if let menu = screen.tracks {
                TracksSheet(menu: menu, look: screen.subtitleLook, model: model)
            }
        }
        // The versions of what plays, the one that plays marked: one
        // that is chosen takes its place, and the play goes on meanwhile.
        .sheet(isPresented: $choosesAVersion) {
            if let title = parts.request.title {
                VersionsSheet(of: VersionsOf(title: title, episode: parts.request.episode), model: versions(),
                              playing: parts.request.row, close: { choosesAVersion = false }) { row in
                    choosesAVersion = false
                    change(to: row, of: title)
                }
            }
        }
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
        .onDisappear { model.close() }
    }

    /// The picture, to a finger and to whoever cannot see it: what
    /// plays, and where it is or what it waits for. A view of the page's
    /// own over the surface, which is UIKit's and mpv's.
    private func picture(of screen: PlayerScreen) -> some View {
        GeometryReader { geometry in
            Color.clear
                .contentShape(Rectangle())
                // A second tap is waited for before a first one means
                // anything: the bar does not come and go under a double tap.
                .gesture(SpatialTapGesture(count: 2).exclusively(before: SpatialTapGesture(count: 1)).onEnded { taps in
                    switch taps {
                    case .first(let double):
                        parts.model.seek(by: double.location.x < geometry.size.width / 2 ? -PlayerModel.step : PlayerModel.step)
                    case .second:
                        if screen.showsBar { parts.model.hideControls() } else { parts.model.showControls() }
                    }
                })
                .simultaneousGesture(MagnifyGesture().onEnded { pinch in
                    // Fingers drawn apart fill the screen; drawn together, the film is whole.
                    if abs(pinch.magnification - 1) > 0.08 { fill(pinch.magnification > 1) }
                })
                .accessibilityElement()
                .accessibilityIdentifier("player.picture")
                .accessibilityLabel([screen.title?.name ?? screen.heading, screen.episodeLine ?? "", place(of: screen)]
                    .filter { !$0.isEmpty }.joined(separator: ", "))
        }
        .ignoresSafeArea()
    }

    /// Another version was chosen for what plays: this play writes where
    /// it stopped, and the other takes its place, from there. The one
    /// that plays, chosen again, goes on.
    private func change(to row: StreamRow, of title: Title) {
        guard row.release != parts.request.row.release else { return }
        parts.model.close()
        follow(PlayIntent(title: title, episode: parts.request.episode, row: row))
    }

    /// The film covers the screen, or is whole: the surface is told
    /// where the word changes, whoever said it (a pinch, the bar's
    /// button, a menu).
    private func fill(_ fills: Bool) {
        self.fills = fills
    }

    /// The film plays with nothing over it: the pointer goes too, and
    /// comes back with the bar.
    private func barely(_ screen: PlayerScreen) -> Bool {
        screen.phase == .playing && !screen.showsBar && !screen.showsTracks && !choosesAVersion
    }

    /// A pointer that moved brings the bar; one that is where it was
    /// (a click is heard as a pointer too) says nothing, so that a
    /// click on the picture takes the bar away as a tap does.
    private func pointerMoved(to place: CGPoint) {
        defer { pointerAt = place }
        guard let before = pointerAt, abs(before.x - place.x) + abs(before.y - place.y) > 2 else { return }
        let now = Date()
        guard now.timeIntervalSince(pointerSaid) > 0.5 else { return }
        pointerSaid = now
        parts.model.showControls()
    }

    /// Esc, and a menu's "Leave": the model's while it has a use for it
    /// (the sheet of tracks closed, the credits let play, the bar taken
    /// off a picture that plays); else the way out.
    private func escape() {
        if !parts.model.menu() { end() }
    }

    /// "0:41", "Paused, 0:41", or the sentence the page owes before
    /// the picture is there.
    private func place(of screen: PlayerScreen) -> String {
        guard screen.phase.hasPicture else { return screen.status ?? "" }
        return screen.phase == .paused ? "\(phrases.player.paused), \(screen.positionText)" : screen.positionText
    }

    /// The play is left. What it leaves behind (where it stopped, for
    /// "Continue watching") is written first, and the screen handed back
    /// after: the library under it looks again the moment it has the
    /// screen, and this page itself goes a moment later.
    private func end() {
        parts.model.close()
        leave()
    }
}
