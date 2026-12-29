import Domain
import Phrasebook
import Presentation
import SwiftUI

/// "Play this", from the click to the picture: the app first finds a
/// version of the film or episode (nobody picks one), then the player
/// takes the window. A version that does not start is left for another
/// here: the player that waited on it goes, and the next one comes.
struct PlayPage: View {
    let link: ServerLink
    /// The play is over, or was left: the window is the library's again.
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
        .background(.black)
        .ignoresSafeArea()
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
        // A server that takes this Mac back meanwhile is told of once
        // the play is over, not over the picture.
        .onChange(of: parts != nil) { _, plays in
            if plays { dependencies.session.playBegan() } else { dependencies.session.playEnded() }
        }
        .onDisappear { dependencies.session.playEnded() }
    }

    /// Before the player: what the app is doing about the click, or why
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

    private func curtain(_ words: String) -> some View {
        Curtain(title: launch.intent.title, heading: launch.intent.heading, episodeLine: episodeLine, status: words)
            .onExitCommand(perform: leave)
    }

    private func message(_ headline: String, _ detail: String) -> some View {
        Curtain(title: launch.intent.title, heading: launch.intent.heading, episodeLine: episodeLine,
                status: headline, patience: detail, waits: false) {
            HStack(spacing: 10) {
                Button(phrases.common.tryAgain) { Task { await launch.retry() } }
                    .keyboardShortcut(.defaultAction)
                Button(phrases.player.goBack, action: leave)
                    .keyboardShortcut(.cancelAction)
            }
            .controlSize(.large)
            .padding(.top, 12)
        }
    }
}
