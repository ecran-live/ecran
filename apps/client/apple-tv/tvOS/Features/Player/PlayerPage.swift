import Domain
import Presentation
import SwiftUI

/// A row, playing. Everything the remote can do is on the screen: the
/// centre, up or down bring up the bar, with a button for each thing
/// (play or pause, the next episode, the subtitles, the sound); left and
/// right go 10 s back and forward, and over the bare picture bring
/// no bar up, only a small "+10 s" at the side for a moment; held down
/// on the bar's line they run along it until they are let go. While the
/// corner offers something over the bare picture (past
/// the file's intro, or on to the next episode), the centre takes that.
/// Menu closes the panel, or lets the credits play when the next episode
/// counts down in them, or takes the bar away, or leaves. What each
/// press means, and when the bar shows, is the model's.
struct PlayerPage: View {
    @State private var parts: PlayerParts
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openRoute) private var openRoute
    @Environment(Dependencies.self) private var dependencies
    @FocusState private var hasFocus: Bool

    /// From the launch arguments: the remote, pressed without a remote.
    private let script: [TimedPress]
    /// The version got nothing in its time: the page that owns the play
    /// may find another.
    private let didNotStart: (PlaybackRequest) -> Void

    init(parts: PlayerParts, script: [TimedPress] = [], didNotStart: @escaping (PlaybackRequest) -> Void = { _ in }) {
        _parts = State(initialValue: parts)
        self.script = script
        self.didNotStart = didNotStart
    }

    var body: some View {
        let model = parts.model
        let screen = model.screen
        ZStack {
            SurfaceHost(surface: parts.surface)
                .ignoresSafeArea()
                .overlay { PlayerOverlay(screen: screen) }
                // The picture keeps the remote, under the bar too: where
                // the focus is in the bar is the model's. While the panel
                // is up the focus is the panel's.
                .focusable(!screen.showsTracks)
                .focused($hasFocus)
                .onMoveCommand { direction in
                    switch direction {
                    case .left: model.move(.left)
                    case .right: model.move(.right)
                    case .up: model.move(.up)
                    case .down: model.move(.down)
                    @unknown default: break
                    }
                }
                .onTapGesture { press(.select) }
                .onExitCommand { press(.menu) }
            if screen.showsBar {
                PlayerControls(screen: screen, showsConnection: dependencies.connection.shows)
                    .transition(.opacity)
            }
            PlayerOffers(screen: screen)
            JumpMarkView(mark: screen.jump)
            if screen.showsTracks, let menu = screen.tracks {
                TracksPanel(menu: menu, look: screen.subtitleLook, startsOn: screen.tracksFocus,
                            chooseSubtitles: { press(.subtitles($0)) }, chooseAudio: { press(.audio($0)) }, draw: { press(.look($0)) })
                    .onExitCommand { press(.menu) }
                    .transition(.opacity)
            }
        }
            // An arrow held down, and let go: what it means is the model's.
            .background {
                ArrowHolds(after: PlayerModel.holdBegins, began: { model.hold($0) }, ended: { model.release() })
                    .frame(width: 0, height: 0)
            }
            .animation(.easeInOut(duration: 0.2), value: screen.showsBar)
            .animation(.easeInOut(duration: 0.2), value: model.screen.showsTracks)
            .onAppear { hasFocus = true }
            // The panel went: the remote is the picture's again.
            .onChange(of: screen.showsTracks) { _, shows in
                if !shows { hasFocus = true }
            }
            .onPlayPauseCommand { press(.playPause) }
            .task { await model.run() }
            .task {
                let appeared = ContinuousClock.now
                for step in script {
                    try? await Task.sleep(until: appeared + .seconds(step.after))
                    if Task.isCancelled { return }
                    press(step.press)
                }
            }
            .onChange(of: model.isOver) { _, isOver in
                if isOver { dismiss() }
            }
            .onChange(of: model.handOver) { _, next in
                if let next { openRoute.replace(.play(next)) }
            }
            .onChange(of: model.didNotStart) { _, itDidNot in
                if itDidNot { didNotStart(parts.request) }
            }
            .onDisappear { model.close() }
            .toolbar(.hidden, for: .navigationBar)
    }

    private func press(_ press: TimedPress.Press) {
        let model = parts.model
        switch press {
        case .playPause: model.togglePause()
        case .select: model.select()
        case .move(let direction): model.move(direction)
        case .hold(let direction, let seconds):
            model.hold(direction)
            Task {
                try? await Task.sleep(for: .seconds(seconds))
                model.release()
            }
        case .seek(let seconds): model.seek(by: seconds)
        case .menu:
            // The model's, while it has a use for it; else the way out.
            if !model.menu() { dismiss() }
        case .tracks:
            if model.screen.showsTracks { model.closeTracks() } else { model.openTracks() }
        case .subtitles(let track): model.chooseSubtitles(track)
        case .audio(let track): model.chooseAudio(track)
        case .look(let look): model.drawSubtitles(look)
        case .size(let size):
            var look = model.screen.subtitleLook
            look.size = size
            model.drawSubtitles(look)
        case .background(let on):
            var look = model.screen.subtitleLook
            look.hasBackground = on
            model.drawSubtitles(look)
        }
    }
}
