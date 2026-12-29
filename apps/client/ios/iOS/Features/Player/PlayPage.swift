import Domain
import Phrasebook
import Presentation
import SwiftUI

/// "Play this", from the tap to the picture: the app first finds a
/// version of the film or episode (nobody picks one), then the player
/// takes the screen. A version that does not start is left for another
/// here: the player that waited on it goes, and the next one comes.
///
/// **While this page has the screen an iPhone shows it on its side**
/// (`TheScreen`), and the clock's line and the bar under the picture are
/// out of sight.
struct PlayPage: View {
    let link: ServerLink
    /// The play is over, or was left: the screen is the library's again.
    let leave: () -> Void
    /// Another film or episode follows this one, in its place.
    let follow: (PlayIntent) -> Void
    @State private var launch: LaunchModel
    @State private var parts: PlayerParts?
    @Environment(Dependencies.self) private var dependencies
    @Environment(\.phrases) private var phrases

    init(launch: LaunchModel, link: ServerLink, leave: @escaping () -> Void, follow: @escaping (PlayIntent) -> Void) {
        self.link = link
        self.leave = leave
        self.follow = follow
        _launch = State(initialValue: launch)
    }

    var body: some View {
        ZStack {
            if let parts {
                PlayerPage(parts: parts, leave: leave, follow: follow,
                           versions: { dependencies.streamsModel(for: parts.request.playable, on: link) }) { request in
                    Task { await launch.tryAnother(than: request) }
                }
            } else {
                finding
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.ignoresSafeArea())
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .task { await launch.run() }
        .onChange(of: launch.state, initial: true) { _, state in
            if case .ready(let request) = state {
                if parts == nil { parts = dependencies.player(for: request, on: link) }
            } else {
                // Another version is being found: the play that waited
                // on the one before it is over.
                parts = nil
            }
        }
        // A server that takes this device back meanwhile is told of
        // once the play is over, not over the picture.
        .onChange(of: parts != nil) { _, plays in
            if plays { dependencies.session.playBegan() } else { dependencies.session.playEnded() }
        }
        .onAppear { TheScreen.isForAPlay(true, log: Dependencies.eventLog) }
        .onDisappear {
            dependencies.session.playEnded()
            TheScreen.isForAPlay(false, log: Dependencies.eventLog)
        }
    }

    /// Before the player: what the app is doing about the tap, or why
    /// there is nothing to play, with what can be done.
    @ViewBuilder
    private var finding: some View {
        switch launch.state {
        case .finding, .ready:
            curtain(phrases.player.findingTheBestVersion)
        case .findingAnother:
            curtain(phrases.player.tryingAnother)
        case .nothing:
            message(phrases.player.nothingToPlayYet, phrases.player.serverHasNoVersion)
        case .noneStarted(let tried):
            message(phrases.player.thisIsNotStarting,
                    tried == 1 ? phrases.player.theOneVersionDidNotStart : phrases.player.noneStarted(of: tried))
        case .failed(let why):
            message(phrases.player.serverNotAsked, why)
        }
    }

    private var episodeLine: String? {
        launch.intent.episode.map { [$0.place, $0.name].compactMap { $0 }.joined(separator: " · ") }
    }

    /// The app looks for a version: the way out stands at the top, where
    /// the player's bar will have it.
    private func curtain(_ words: String) -> some View {
        Curtain(title: launch.intent.title, heading: launch.intent.heading, episodeLine: episodeLine, status: words)
            .overlay(alignment: .topLeading) {
                RoundButton(symbol: "chevron.down", name: phrases.player.goBack, action: leave)
                    .accessibilityIdentifier("player.leave")
                    .padding(.leading, 14)
                    .padding(.top, 10)
            }
    }

    private func message(_ headline: String, _ detail: String) -> some View {
        Curtain(title: launch.intent.title, heading: launch.intent.heading, episodeLine: episodeLine,
                status: headline, patience: detail, waits: false) {
            HStack(spacing: 10) {
                Button(phrases.common.tryAgain) { Task { await launch.retry() } }
                    .buttonStyle(.borderedProminent)
                Button(phrases.player.goBack, action: leave)
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("player.goback")
            }
            .controlSize(.large)
            .padding(.top, 10)
        }
    }
}
